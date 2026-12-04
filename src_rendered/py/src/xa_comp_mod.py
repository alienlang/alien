# [Alien pure view (python) | 950 fns, 0 structs | 142 effectful]
# effects: sys-exec=2, xa-jit-call=2, io=8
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

# List of strings used across compiler-driver symbol, export, and path tables.
type XaCompStrList = list[str]

# Pair of strings used for compiler-driver name/label mappings.
type XaCompStrPair = tuple[str, str]

# Map from string labels or symbols to 64-bit offsets or indices.
type XaCompU64Map = dict[str, int]

# Generic association list mapping keys of type `k` to values of type `v`.
type XaCompAlist[K, V] = list[tuple[K, V]]

# String-keyed association list alias for compiler-driver tables.
type XaCompStrAlist[V] = list[tuple[str, V]]

# Fixnum-keyed association list alias for compiler-driver tables.
type XaCompFxAlist[V] = list[tuple[int, V]]

# Checked unary predicate function type used by compiler-driver filters.
type XaCompPred[A] = Callable[[A], bool]

# Assign function parameters to available GPRs or frame spill slots (always spilling boxed parameters).
def xa_assign_params(params, regs, boxed, slot, env, locs):
    if (params is None):
        return [env, reverse(locs), slot, regs]
    else:
        pname = str(head(params))
        isbox = al_bool((al_bool((xa_avl_get(pname, boxed) is None)) is None))
        if ((isbox is None) and (al_bool((regs is None)) is None)):
            return xa_assign_param_reg(pname, head(regs), tail(params), tail(regs), boxed, slot, env, locs)
        else:
            boxflag = 0
            if al_truthy(isbox):
                return xa_assign_param_slot(pname, 1, tail(params), regs, boxed, slot, env, locs)
            else:
                return xa_assign_param_slot(pname, 0, tail(params), regs, boxed, slot, env, locs)

# Bind one parameter to a GPR location (`kind 0`) and recurse on the remaining parameters.
def xa_assign_param_reg(pname, reg, rem, rregs, boxed, slot, env, locs):
    loc = [0, reg, 0]
    nenv = cons(cons(pname, loc), env)
    return xa_assign_params(rem, rregs, boxed, slot, nenv, cons(loc, locs))

# Bind one parameter to a stack frame slot (`kind 1`, recording its boxed flag) and advance the slot counter.
def xa_assign_param_slot(pname, bflag, rem, regs, boxed, slot, env, locs):
    loc = [1, slot, bflag]
    nenv = cons(cons(pname, loc), env)
    return xa_assign_params(rem, regs, boxed, (slot + 1), nenv, cons(loc, locs))

# Populate a lambda's initial lexical environment with closure-captured free-variable slots (`kind 2`).
def xa_add_fvar_env(fspecs, idx, env):
    if (fspecs is None):
        return env
    else:
        sp = head(fspecs)
        nm = head(sp)
        box = tail(sp)
        loc = [2, idx, box]
        return xa_add_fvar_env(tail(fspecs), (idx + 1), cons(cons(nm, loc), env))

# Emit a 3-bit low-tag runtime type check on `reg`, jumping to `rt_err_type` on mismatch.
def xa_emit_tg_tag(reg, scr, tag, acc):
    return xa_asm(acc, lea_rm(scr, reg, (0 - tag)), test_ri(scr, 7), jcc("ne", "rt_err_type"))

# Emit a tag-5 heap object + header subtag type check on `reg`, jumping to `rt_err_type` on mismatch.
def xa_emit_tg_box_sub(reg, scr, sub, acc):
    return xa_asm(
        acc,
        xa_emit_tg_tag(reg, scr, 5),
        mov_rm(scr, reg, -5),
        and_ri(scr, 248),
        cmp_ri(scr, sub),
        jcc("ne", "rt_err_type")
    )

# Map a `struct:<name>` type string to its runtime tag symbol name (`__struct_<name>`).
def xa_struct_tag_sym_name(pt):
    low = string_downcase(pt)
    if ((al_len(low) >= 7) and al_equal(al_sub(low, 0, 7), "struct:")):
        return ("__struct_" + al_sub(low, 7, al_len(low)))
    else:
        return ("__struct_" + low)

# Emit a struct-tag symbol pointer comparison at `off` against the interned `__struct_*` global slot.
def xa_emit_tg_struct_tag(reg, scr, scr2, off, pt, mod, acc):
    symnm = xa_struct_tag_sym_name(pt)
    hit = xa_sb_get(symnm, xa_cmod_xcmsyms(mod))
    if (hit is None):
        return acc
    else:
        slbl = xa_obj_sym("xsym_", tail(hit), mod)
        return xa_asm(
            acc,
            mov_rm(scr, reg, off),
            mov_rrip(scr2, slbl),
            cmp_rr(scr, scr2),
            jcc("ne", "rt_err_type")
        )

# Emit a runtime type guard for persistent vectors (`vec` subtag 104, length 5, slot 0 == `'__pvec`) that also
# enforces the `xa-pvec-ok-p` invariants (N-10): a forged pvec never passes a `(pvec T)` parameter/return guard.
def xa_emit_tg_pvec(reg, scr, scr2, lok, mod, acc):
    hit = (None if (mod is None) else xa_sb_get("__pvec", xa_cmod_xcmsyms(mod)))
    b1 = xa_asm(
        acc,
        xa_emit_tg_box_sub(reg, scr, 104),
        mov_rm(scr, reg, 3),
        cmp_ri(scr, 5),
        jcc("ne", "rt_err_type")
    )
    b2 = (
        (
            lambda slbl:
                xa_asm(b1, mov_rm(scr, reg, 11), mov_rrip(scr2, slbl), cmp_rr(scr, scr2), jcc("ne", "rt_err_type"))
        )(xa_obj_sym("xsym_", tail(hit), mod))
        if (not (hit is None))
        else xa_asm(
            b1,
            mov_rm(scr, reg, 11),
            lea_rm(scr2, scr, -3),
            test_ri(scr2, 7),
            jcc("ne", "rt_err_type"),
            mov_rm(scr, scr, 5),
            mov_rm(scr2, scr, 6),
            cmp_ri(scr2, 6),
            jcc("ne", "rt_err_type"),
            mov_rm(scr2, scr, 14),
            shl_ri(scr2, 16),
            shr_ri(scr2, 16),
            mov_ri(scr, 109287429922655),
            cmp_rr(scr2, scr),
            jcc("ne", "rt_err_type")
        )
    )
    return xa_emit_tg_pvec_fields(reg, scr, scr2, lok, b2)

# Emit a heap vector check (tag 5, vec subtag 104/120/152, like the `vec` guard) on `reg` using scratch `scr`.
def xa_emit_tg_anyvec(reg, scr, lok, acc):
    return xa_asm(
        acc,
        xa_emit_tg_tag(reg, scr, 5),
        mov_rm(scr, reg, -5),
        and_ri(scr, 248),
        cmp_ri(scr, 104),
        jcc("e", lok),
        cmp_ri(scr, 120),
        jcc("e", lok),
        cmp_ri(scr, 152),
        jcc("ne", "rt_err_type"),
        label(lok)
    )

# Emit the pvec field checks: `cnt` a non-negative fixnum, `shift` one of 5,10,...,60 (tagged 40..480), `tail` a
# 32-slot vector and `root` nil or a 32-slot vector; any violation jumps to `rt_err_type`. Local labels derive from
# the guard's unique label `lok` (a string or a numeric label id).
def xa_emit_tg_pvec_fields(reg, scr, scr2, lok, acc):
    base = (".Lpv" + str(lok))
    ls = (base + "s")
    lt = (base + "t")
    lr = (base + "r")
    lr1 = (base + "q")
    b1 = xa_asm(
        acc,
        mov_rm(scr, reg, 19),
        test_ri(scr, 7),
        jcc("ne", "rt_err_type"),
        test_rr(scr, scr),
        jcc("s", "rt_err_type"),
        mov_rm(scr, reg, 27)
    )
    b2 = xa_emit_tg_pvec_shift_loop(scr, 40, ls, b1)
    return xa_asm(
        b2,
        jmp("rt_err_type"),
        label(ls),
        mov_rm(scr, reg, 43),
        xa_emit_tg_anyvec(scr, scr2, lt),
        mov_rm(scr2, scr, 3),
        cmp_ri(scr2, 32),
        jcc("ne", "rt_err_type"),
        mov_rm(scr, reg, 35),
        cmp_ri(scr, 7),
        jcc("e", lr),
        xa_emit_tg_anyvec(scr, scr2, lr1),
        mov_rm(scr2, scr, 3),
        cmp_ri(scr2, 32),
        jcc("ne", "rt_err_type"),
        label(lr)
    )

# Emit `cmp scr, v; je ls` for every tagged shift value v = 40, 80, ..., 480 (shift 5..60 in steps of 5).
def xa_emit_tg_pvec_shift_loop(scr, v, ls, acc):
    if (v > 480):
        return acc
    else:
        return xa_emit_tg_pvec_shift_loop(scr, (v + 40), ls, xa_asm(acc, cmp_ri(scr, v), jcc("e", ls)))

# Emit runtime type guards for raw `f64`/`i64` structs, boxed structs (length + tag symbol), and ADTs (variant tag range).
def xa_emit_tg_struct(reg, scr, scr2, pt, mod, acc):
    nf = xa_typ_struct_nf(pt, mod)
    if numberp(nf):
        if al_truthy(xa_raw_f64_struct_p(pt, mod)):
            return xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 120),
                mov_rm(scr, reg, -5),
                shr_ri(scr, 8),
                cmp_ri(scr, (16 + (nf * 8))),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(reg, scr, scr2, 3, pt, mod)
            )
        elif al_truthy(xa_raw_i64_struct_p(pt, mod)):
            return xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 152),
                mov_rm(scr, reg, -5),
                shr_ri(scr, 8),
                cmp_ri(scr, (16 + (nf * 8))),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(reg, scr, scr2, 3, pt, mod)
            )
        else:
            return xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 104),
                mov_rm(scr, reg, 3),
                cmp_ri(scr, (nf + 1)),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(reg, scr, scr2, 11, pt, mod)
            )
    elif al_truthy(xa_adt_type_p(pt, mod)):
        b1 = xa_emit_tg_box_sub(reg, scr, 104, acc)
        b2 = xa_asm(b1, mov_rm(scr, reg, 3))
        b3 = xa_asm(b2, cmp_ri(scr, 1))
        b4 = xa_asm(b3, jcc("b", "rt_err_type"))
        drec = xa_typ_data_rec(pt, mod)
        base = head(drec)
        nvars = xa_list_len(nth(1, drec))
        return xa_asm(
            b4,
            mov_rm(scr, reg, 11),
            test_ri(scr, 7),
            jcc("ne", "rt_err_type"),
            cmp_ri(scr, (base * 8)),
            jcc("l", "rt_err_type"),
            cmp_ri(scr, ((base + nvars) * 8)),
            jcc("ge", "rt_err_type")
        )
    else:
        return acc

# Parameter guard of a raw all-i64 struct constructor / -with- updater: the value must be a fixnum or a bignum that fits
# in 64 bits. A non-integer raises the same "Type error: expected i64, got <type>" as every other typed i64 field
# (rt_err_i64_r<reg>); a bignum outside the 64-bit range raises one "i64 overflow" message from every entry point.
def xa_emit_raw_i64_guard(reg, scr, scr2, lok, acc):
    errn = ("rt_err_i64_r" + str(reg))
    lneg = (lok + "n")
    return xa_asm(
        acc,
        test_ri(reg, 7),
        jcc("e", lok),
        lea_rm(scr, reg, -6),
        test_ri(scr, 7),
        jcc("ne", errn),
        mov_rm(scr, reg, 10),
        cmp_ri(scr, 2),
        jcc("a", "rt_err_i64raw_ovf"),
        jcc("b", lok),
        mov_rm(scr, reg, 18),
        mov_rm(scr2, reg, 2),
        cmp_ri(scr2, 0),
        jcc("l", lneg),
        test_rr(scr, scr),
        jcc("s", "rt_err_i64raw_ovf"),
        jmp(lok),
        label(lneg),
        mov_ri(scr2, -9223372036854775808),
        cmp_rr(scr, scr2),
        jcc("a", "rt_err_i64raw_ovf"),
        label(lok)
    )

# Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
def xa_tg_parse_uint_loop(s, i, n, acc):
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            return xa_tg_parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        else:
            return None

# Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
def xa_tg_parse_uint(s):
    if (stringp(s) and (al_len(s) > 0)):
        return xa_tg_parse_uint_loop(s, 0, al_len(s), 0)
    else:
        return None

# Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
def xa_tg_strip_opt_pfx(s):
    if (stringp(s) and (al_len(s) >= 5) and al_equal(al_sub(s, 0, 4), "opt:")):
        return xa_tg_strip_opt_pfx(al_sub(s, 4, al_len(s)))
    else:
        return s

# Non-optional runtime type guard emitter for fixnums, raw i64s, primitives, futures, tuples, vectors, structs, and ADTs.
def xa_emit_type_guard_nonopt(pt, reg, scr, scr2, lok, allowbig, mod, acc):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return acc
    elif al_equal(pt, 1):
        if al_truthy(allowbig):
            return xa_emit_raw_i64_guard(reg, scr, scr2, lok, acc)
        else:
            b1 = xa_asm(acc, test_ri(reg, 7))
            return xa_asm(b1, jcc("ne", ("rt_err_i64_r" + str(reg))))
    elif al_equal(pt, "f64"):
        return xa_emit_tg_box_sub(reg, scr, 216, acc)
    elif al_equal(pt, "str"):
        return xa_emit_tg_tag(reg, scr, 2, acc)
    elif al_equal(pt, "sym"):
        return xa_emit_tg_tag(reg, scr, 3, acc)
    elif al_equal(pt, "pair"):
        return xa_emit_tg_tag(reg, scr, 1, acc)
    elif al_equal(pt, "fn"):
        return xa_emit_tg_tag(reg, scr, 4, acc)
    elif al_equal(pt, "list"):
        return xa_asm(acc, cmp_ri(reg, 7), jcc("e", lok), xa_emit_tg_tag(reg, scr, 1), label(lok))
    elif al_equal(pt, "f64-vec"):
        return xa_emit_tg_box_sub(reg, scr, 56, acc)
    elif al_equal(pt, "i64-vec"):
        return xa_emit_tg_box_sub(reg, scr, 136, acc)
    elif al_equal(pt, "f32-vec"):
        return xa_emit_tg_box_sub(reg, scr, 88, acc)
    elif al_equal(pt, "i32-vec"):
        return xa_emit_tg_box_sub(reg, scr, 184, acc)
    elif al_equal(pt, "u8-vec"):
        return xa_emit_tg_box_sub(reg, scr, 248, acc)
    elif al_equal(pt, "map"):
        return xa_emit_tg_box_sub(reg, scr, 168, acc)
    elif al_equal(pt, "slice"):
        return xa_emit_tg_box_sub(reg, scr, 200, acc)
    elif al_equal(pt, "pid"):
        return xa_emit_tg_box_sub(reg, scr, 72, acc)
    elif al_equal(pt, "future"):
        return xa_emit_tg_box_sub(reg, scr, 176, acc)
    elif al_equal(pt, "vec"):
        return xa_asm(
            acc,
            xa_emit_tg_tag(reg, scr, 5),
            mov_rm(scr, reg, -5),
            and_ri(scr, 248),
            cmp_ri(scr, 104),
            jcc("e", lok),
            cmp_ri(scr, 120),
            jcc("e", lok),
            cmp_ri(scr, 152),
            jcc("ne", "rt_err_type"),
            label(lok)
        )
    elif al_equal(pt, "pvec"):
        return xa_emit_tg_pvec(reg, scr, scr2, lok, mod, acc)
    elif (stringp(pt) and (al_len(pt) >= 5) and al_equal(al_sub(pt, 0, 4), "tup:")):
        n = xa_tg_parse_uint(al_sub(pt, 4, al_len(pt)))
        if (n is None):
            return acc
        else:
            return xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 104),
                mov_rm(scr, reg, 3),
                cmp_ri(scr, n),
                jcc("ne", "rt_err_type")
            )
    elif stringp(pt):
        return xa_emit_tg_struct(reg, scr, scr2, pt, mod, acc)
    else:
        return acc

# Core emitter for declared parameter/return runtime type guards across fixnums, raw i64s, primitives, futures, tuples, optionals, vectors, structs, and ADTs.
def xa_emit_type_guard_core(pt, reg, scr, scr2, lok, allowbig, mod, acc):
    if (stringp(pt) and (al_len(pt) >= 5) and al_equal(al_sub(pt, 0, 4), "opt:")):
        inner = xa_tg_strip_opt_pfx(pt)
        if (al_equal(inner, "") or al_equal(inner, "any") or al_equal(inner, "bool")):
            return acc
        else:
            inner_pt = (1 if al_equal(inner, "i64") else inner)
            inner_lok = ((lok + "o") if stringp(lok) else al_wrap((lok + 536870912)))
            b1 = xa_asm(acc, cmp_ri(reg, 7), jcc("e", lok))
            b2 = xa_emit_type_guard_nonopt(inner_pt, reg, scr, scr2, inner_lok, None, mod, b1)
            return xa_asm(b2, label(lok))
    else:
        return xa_emit_type_guard_nonopt(pt, reg, scr, scr2, lok, allowbig, mod, acc)

# Emit a labeled runtime type guard for a single function parameter at entry, choosing non-clobbering scratch registers.
def xa_emit_param_type_guard(pt, reg, idx, flbl, allowbig, mod, acc):
    if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")):
        return acc
    else:
        scr = (11 if al_equal(reg, 0) else 0)
        scr2 = (7 if al_equal(reg, 0) else 11)
        lok = xa_cat3(flbl, "_tg", str(idx))
        return xa_emit_type_guard_core(pt, reg, scr, scr2, lok, allowbig, mod, acc)

# Detect whether a call-free `-O2` self-TCO function allocates parameters into caller-saved `r8`/`r9`/`r11` (and not leaf `r10`).
def xa_parlocs_has_ext_nonleaf_p(parlocs, hasext, has10):
    if (parlocs is None):
        return (al_bool((has10 is None)) if al_truthy(hasext) else None)
    else:
        loc = head(parlocs)
        if al_equal(head(loc), 0):
            r = nth(1, loc)
            nh10 = (has10 if al_truthy(has10) else al_equal(r, 10))
            nhext = (hasext if al_truthy(hasext) else (al_equal(r, 8) or (al_equal(r, 9) or al_equal(r, 11))))
            return xa_parlocs_has_ext_nonleaf_p(tail(parlocs), nhext, nh10)
        else:
            return xa_parlocs_has_ext_nonleaf_p(tail(parlocs), hasext, has10)

# Run all parameter entry type guards on System V argument registers before moving arguments into their home locations.
def xa_emit_param_guards_pass(ptypes, idx, flbl, allowbig, mod, acc, arity):
    if (idx >= arity):
        return acc
    else:
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        reg = xa_arg_reg(idx)
        b1 = xa_emit_param_type_guard(pt, reg, idx, flbl, allowbig, mod, acc)
        return xa_emit_param_guards_pass(rpt, (idx + 1), flbl, allowbig, mod, b1, arity)

# Map parameter index to its staged source register (`r10` for arg 4, `rax` for arg 5) when `r8`/`r9` are used as parameter homes.
def xa_cf_src_reg(idx):
    if al_equal(idx, 4):
        return 10
    elif al_equal(idx, 5):
        return 0
    else:
        return xa_arg_reg(idx)

# Move staged arguments into their call-free extended parameter homes after preserving `r8`/`r9`.
def xa_emit_param_stores_cf(parlocs, idx, acc):
    if (parlocs is None):
        return acc
    else:
        b1 = xa_emit_store_loc_acc(head(parlocs), xa_cf_src_reg(idx), acc)
        return xa_emit_param_stores_cf(tail(parlocs), (idx + 1), b1)

# Emit function-entry parameter type guards and stores from System V regs (0..5) and thread-local extra-arg slots (`gs:[512+]`).
def xa_emit_param_entry_typed(parlocs, ptypes, idx, flbl, allowbig, mod, acc):
    if (al_equal(idx, 0) and
        (xa_list_len(parlocs) <= 6) and
        al_truthy(xa_parlocs_has_ext_nonleaf_p(parlocs, None, None))):
        arity = xa_list_len(parlocs)
        b1 = xa_emit_param_guards_pass(ptypes, 0, flbl, allowbig, mod, acc, arity)
        b2 = (xa_asm(b1, mov_rr(10, 8)) if (arity >= 5) else b1)
        b3 = (xa_asm(b2, mov_rr(0, 9)) if (arity >= 6) else b2)
        return xa_emit_param_stores_cf(parlocs, 0, b3)
    elif (parlocs is None):
        return acc
    else:
        loc = head(parlocs)
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if (idx < 6):
            reg = xa_arg_reg(idx)
            __th_1 = acc
            __th_2 = xa_emit_param_type_guard(pt, reg, idx, flbl, allowbig, mod, __th_1)
            __th_3 = xa_emit_store_loc_acc(loc, reg, __th_2)
            return xa_emit_param_entry_typed(tail(parlocs), rpt, (idx + 1), flbl, allowbig, mod, __th_3)
        else:
            xidx = (idx - 6)
            if (xidx >= 1024):
                raise RuntimeError("Too many function parameters (max 1030)")
            else:
                x8 = (xidx * 8)
                xoff = (512 + x8)
                return xa_asm(
                    acc,
                    mov_rgs(11, 0),
                    mov_rm(0, 11, xoff),
                    xa_emit_param_type_guard(pt, 0, idx, flbl, allowbig, mod),
                    xa_emit_store_loc_acc(loc, 0),
                    xa_emit_param_entry_typed(tail(parlocs), rpt, (idx + 1), flbl, allowbig, mod)
                )

# Emit unchecked function-entry parameter stores (used by `$u` unchecked entries after guards already ran).
def xa_emit_param_entry(parlocs, idx, acc):
    return xa_emit_param_entry_typed(parlocs, None, idx, "", None, None, acc)

# Append a single parameter-entry move into a GPR, unboxed XMM (`movsd [reg+3]`), `rsp`-relative slot, or `rbp` frame slot.
def xa_emit_store_loc_acc(loc, reg, acc):
    kind = head(loc)
    idx = nth(1, loc)
    if al_equal(kind, 0):
        return xa_asm(acc, mov_rr(idx, reg))
    elif al_equal(kind, 3):
        return cons([95, idx, reg, 3], acc)
    elif al_equal(kind, 4):
        return xa_asm(acc, mov_mr(4, (idx * 8), reg))
    else:
        return xa_asm(acc, mov_mr(5, xa_slot_off(idx), reg))

# Clear the thread-local extra-argument count (`gs:[200]`) after copying arguments beyond index 5.
def xa_emit_reset_extra(arity, acc):
    if (arity <= 6):
        return acc
    else:
        buf = xa_asm(acc, mov_ri(0, 0))
        return xa_asm(buf, mov_gsr(200, 0))

# Look up a function's original uninstrumented body in the module table (used when `--trace` wraps the compiled body).
def xa_orig_fn_body(fname, body, mod):
    if al_equal(al_len(fname), 0):
        return body
    else:
        fhit = xa_sb_get(fname, xa_cmod_xcmfuns(mod))
        if (fhit is None):
            return body
        else:
            return nth(3, tail(fhit))

# Check whether a single-expression body is an internal `__xa_raw_i64_ref` getter (which may return a bignum outside fixnum range).
def xa_body_is_raw_i64_ref_p(body):
    if (pairp(body) and (tail(body) is None)):
        e = head(body)
        return (pairp(e) and (symbolp(head(e)) and al_equal(str(head(e)), "__xa_raw_i64_ref")))
    else:
        return None

# Check whether a named function is a raw `i64` struct field getter whose return value can promote to a bignum.
def xa_fn_returns_raw_i64_p(fname, mod):
    fhit = xa_sb_get(fname, xa_cmod_xcmfuns(mod))
    if (fhit is None):
        return None
    else:
        return xa_body_is_raw_i64_ref_p(nth(3, tail(fhit)))

# Identify generated raw `i64` struct constructors and `-with-` updaters whose `i64` parameters accept 64-bit bignums.
def xa_body_is_raw_i64_ctor_p(fname, body, mod):
    if (xa_raw_i64_struct_p(xa_typ_fn_ret(fname, mod), mod) is None):
        return None
    elif (pairp(body) and (tail(body) is None)):
        e = head(body)
        if (pairp(e) and symbolp(head(e))):
            hn = str(head(e))
            if al_equal(hn, "__xa_raw_i64_struct"):
                return True
            elif al_equal(hn, "vec-set"):
                return (
                    al_equal(xa_list_len(tail(e)), 3) and
                    (symbolp(nth(1, e)) and (numberp(nth(2, e)) and symbolp(nth(3, e))))
                )
            else:
                return None
        else:
            return None
    else:
        return None

# Seed the initial static type/fixnum table for function parameters from inferred fixnum flags and declared parameter types.
def xa_seed_param_fix_loop(pnames, flags, typs, mset, allowbig, acc):
    if (pnames is None):
        return acc
    else:
        pn = head(pnames)
        fp_flag = (0 if (flags is None) else head(flags))
        decl_type = (None if (typs is None) else head(typs))
        rem_flags = (None if (flags is None) else tail(flags))
        rem_typs = (None if (typs is None) else tail(typs))
        ismut = al_bool((not (xa_avl_get(pn, mset) is None)))
        val = (0 if al_truthy(ismut) else ((0 if (al_truthy(allowbig) and al_equal(decl_type, 1)) else decl_type) if ((not (decl_type is None)) and (not al_equal(decl_type, 0))) else (1 if (al_equal(fp_flag, 1) and (allowbig is None)) else 0)))
        ent = cons(pn, val)
        return xa_seed_param_fix_loop(tail(pnames), rem_flags, rem_typs, mset, allowbig, cons(ent, acc))

# Seed initial FBIP unique-ownership entries (`__u:<param>`) at arena depth 0 for immutable `!`-annotated parameters.
def xa_seed_uniq_param_fix_loop(pnames, puniqs, mset, acc):
    if ((pnames is None) or (puniqs is None)):
        return acc
    else:
        pn = head(pnames)
        ub = head(puniqs)
        nacc = (
            cons(cons(("__u:" + pn), cons(ub, 0)), acc)
            if ((not (ub is None)) and (xa_avl_get(pn, mset) is None))
            else acc
        )
        return xa_seed_uniq_param_fix_loop(tail(pnames), tail(puniqs), mset, nacc)

# Look up a function's uniqueness signature in `utbl` and add its unique-parameter entries to the initial fix map.
def xa_seed_uniq_param_fix(fname, pnames, mset, mod, acc):
    uhit = xa_uq_utbl_get(fname, xa_cmod_utbl(mod))
    if ((uhit is None) or (tail(uhit) is None)):
        return acc
    else:
        return xa_seed_uniq_param_fix_loop(pnames, head(tail(uhit)), mset, acc)

# Build the complete initial flow-sensitive type and uniqueness fact table for compiling a function body.
def xa_seed_param_fix(fname, pnames, mset, allowbig, mod):
    if al_equal(al_len(fname), 0):
        return None
    else:
        hit = xa_sb_get(fname, xa_cmod_xcmfixparams(mod))
        flags = (None if (hit is None) else tail(hit))
        typs = xa_typ_fn_params(fname, mod)
        base = (
            None
            if ((flags is None) and (typs is None))
            else xa_seed_param_fix_loop(pnames, flags, typs, mset, allowbig, None)
        )
        return xa_seed_uniq_param_fix(fname, pnames, mset, mod, base)

# Construct a placeholder lexical environment for a parameter list to support static return-type and call-free pre-checks.
def xa_mk_dummy_env(pnames, acc):
    if (pnames is None):
        return acc
    else:
        return xa_mk_dummy_env(tail(pnames), cons(cons(head(pnames), [0, 0, 0]), acc))

# Determine whether a function needs a runtime return-type guard or whether static inference already proves its declared return type.
def xa_fn_ret_guard_type(fname, params, body, origbody, mset, allowbig, mod):
    if (al_equal(al_len(fname), 0) or (body is None)):
        return None
    else:
        rt = xa_typ_fn_ret(fname, mod)
        if ((rt is None) or al_equal(rt, 0) or al_equal(rt, "bool")):
            return None
        elif (al_equal(rt, 1) and al_truthy(xa_body_is_raw_i64_ref_p(origbody))):
            return None
        else:
            pnames = xa_param_names_list(params, None)
            pfix = xa_seed_param_fix(fname, pnames, mset, allowbig, mod)
            env = xa_mk_dummy_env(pnames, None)
            tctx = make_xa_fnctx(fname, "", env, None, 0, 0, None, None, pnames, mset, None, None, 0, pfix)
            bty = xa_expr_type(xa_type_last_expr(body), tctx, mod)
            if al_equal(bty, rt):
                return None
            else:
                return rt

# Predicate checking whether calling/inlining a function requires enforcing a runtime return-type guard.
def xa_fn_needs_ret_guard_p(fname, mod):
    rt = xa_typ_fn_ret(fname, mod)
    if ((rt is None) or al_equal(rt, 0) or al_equal(rt, "bool")):
        return None
    else:
        fhit = xa_sb_get(fname, xa_cmod_xcmfuns(mod))
        if (fhit is None):
            return None
        else:
            frec = tail(fhit)
            params = nth(2, frec)
            body = nth(3, frec)
            mset = nth(2, xa_analyze_fn_body_with(params, body))
            allowbig = xa_body_is_raw_i64_ctor_p(fname, body, mod)
            return al_bool((not (xa_fn_ret_guard_type(fname, params, body, body, mset, allowbig, mod) is None)))

# Emit function-entry profiling instrumentation incrementing the call counter and recording entry RDTSC at `[rsp]`.
def xa_emit_prof_entry(fname, mod, acc):
    if (xa_cmod_xcmprof(mod) is None):
        return acc
    elif al_equal(al_len(fname), 0):
        return acc
    else:
        hit = xa_sb_get(fname, xa_cmod_xcmfuns(mod))
        if (hit is None):
            return acc
        else:
            fid = head(tail(hit))
            clbl = xa_cat3("xpc_", str(fid), "_c")
            return xa_asm(
                acc,
                mov_rrip(10, clbl),
                add_ri(10, 1),
                mov_ripr(clbl, 10),
                rdtsc(),
                shl_ri(2, 32),
                or_rr(0, 2),
                mov_mr(4, 0, 0)
            )

# Emit function-entry sandbox fuel decrement and stack-limit check into an accumulator.
def xa_emit_sandbox_fuel(mod, acc):
    if (xa_cmod_sandbox_p(mod) is None):
        return acc
    else:
        return xa_asm(
            acc,
            mov_rgs(0, 328),
            sub_ri(0, 1),
            mov_gsr(328, 0),
            jcc("l", "rt_sandbox_fuel_err"),
            mov_rgs(0, 504),
            cmp_rr(4, 0),
            jcc("be", "rt_sb_stack_err")
        )

# Emit a non-sandbox stack-overflow check comparing `rsp` against `gs:[504]` at function entry.
def xa_emit_prologue_stack_guard(mod, acc):
    if al_truthy(xa_cmod_sandbox_p(mod)):
        return acc
    else:
        return xa_asm(acc, mov_rgs(11, 504), cmp_rr(4, 11), jcc("be", "rt_sb_stack_err"))

# Sandbox stack budget: reject huge frames (> 4096 slots) at compile time and before the frame
# is built check that rsp minus the frame size stays above gs:[65472] (the 16 MiB sandbox stack
# limit published by rt_b_xa_jit_sandbox); r11 is dead at function entry.
def xa_emit_sandbox_stackchk(mod, nslots, acc):
    if (xa_cmod_sandbox_p(mod) is None):
        return acc
    elif (nslots > 4096):
        raise RuntimeError("Sandbox frame size limit exceeded")
    else:
        return xa_asm(
            acc,
            mov_rgs(11, 65472),
            add_ri(11, (8 * (nslots + 4))),
            cmp_rr(4, 11),
            jcc("be", "rt_sb_stack_err")
        )

# Dispatch a non-leaf function or lambda to `xa-compile-fn-setup` (reserving frame slot 0 for a lambda's closure pointer).
def xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod):
    if al_truthy(islam):
        return xa_compile_fn_setup(flbl, fname, params, body, fspecs, True, boxed, cset, mset, 1, mod)
    else:
        return xa_compile_fn_setup(flbl, fname, params, body, fspecs, None, boxed, cset, mset, 0, mod)

# Extract the list of captured free-variable names from a lambda's `(name . boxed)` free-variable spec list.
def xa_fspecs_names(fspecs, acc):
    if (fspecs is None):
        return reverse(acc)
    else:
        return xa_fspecs_names(tail(fspecs), cons(head(head(fspecs)), acc))

# Partition a `$f64` ABI function's parameters into GPR parameters and unboxed XMM `f64` parameters with their ABI indices.
def xa_f64abi_split_params(params, ptypes, idx, gidx, fidx, gprs, f64s):
    if (params is None):
        return cons(reverse(gprs), reverse(f64s))
    else:
        pn = str(head(params))
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if al_equal(pt, "f64"):
            return xa_f64abi_split_params(tail(params), rpt, (idx + 1), gidx, (fidx + 1), gprs, cons([pn, idx, fidx], f64s))
        else:
            return xa_f64abi_split_params(tail(params), rpt, (idx + 1), (gidx + 1), fidx, cons([pn, pt, idx, gidx], gprs), f64s)

# Allocate `rsp`-relative slots for unboxed `f64` parameters and emit entry stores from `xmm0..k-1`.
def xa_f64abi_bind_f64s(f64s, slot, env, fix, acc):
    if (f64s is None):
        return [env, fix, slot, acc]
    else:
        it = head(f64s)
        pn = nth(0, it)
        fidx = nth(2, it)
        loc = [4, slot, 0]
        nacc = xa_asm(acc, movsd_mx(4, (slot * 8), fidx))
        return xa_f64abi_bind_f64s(tail(f64s), (slot + 1), cons(cons(pn, loc), env), cons(cons(pn, "f64"), fix), nacc)

# Allocate `rsp`-relative slots for GPR parameters of a `$f64` ABI function and emit entry stores from System V regs.
def xa_f64abi_bind_gprs(gprs, slot, env, fix, acc):
    if (gprs is None):
        return [env, fix, slot, acc]
    else:
        it = head(gprs)
        pn = nth(0, it)
        pt = nth(1, it)
        gidx = nth(3, it)
        loc = [4, slot, 0]
        ft = (0 if ((pt is None) or al_equal(pt, 0) or al_equal(pt, "bool")) else pt)
        nacc = xa_asm(acc, mov_mr(4, (slot * 8), xa_arg_reg(gidx)))
        return xa_f64abi_bind_gprs(tail(gprs), (slot + 1), cons(cons(pn, loc), env), cons(cons(pn, ft), fix), nacc)

# Build the parameter-location vector in source parameter order from a `$f64` ABI lexical environment.
def xa_f64abi_order_parlocs(params, env, acc):
    if (params is None):
        return reverse(acc)
    else:
        loc = xa_lex_lookup(str(head(params)), env)
        return xa_f64abi_order_parlocs(tail(params), env, cons(loc, acc))

# Emit the boxed-wrapper stub instructions unboxing tagged `f64` arguments into `xmm0..k-1` before calling `$f64`.
def xa_f64abi_emit_unbox_f64s(f64s, acc):
    if (f64s is None):
        return acc
    else:
        it = head(f64s)
        oidx = nth(1, it)
        fidx = nth(2, it)
        return xa_f64abi_emit_unbox_f64s(tail(f64s), xa_asm(acc, movsd_xm(fidx, xa_arg_reg(oidx), 3)))

# Compact remaining GPR arguments into contiguous System V registers for the boxed-to-`$f64` wrapper stub.
def xa_f64abi_emit_pack_gprs(gprs, acc):
    if (gprs is None):
        return acc
    else:
        it = head(gprs)
        oidx = nth(2, it)
        gidx = nth(3, it)
        nacc = (acc if al_equal(oidx, gidx) else xa_asm(acc, mov_rr(xa_arg_reg(gidx), xa_arg_reg(oidx))))
        return xa_f64abi_emit_pack_gprs(tail(gprs), nacc)

# Scan compiled `$f64` ABI IR for `call` instructions (opcode 9) to decide whether 16-byte stack alignment padding is needed.
def xa_f64abi_ir_has_calls_p(insts):
    if (insts is None):
        return None
    elif al_equal(head(head(insts)), 9):
        return True
    else:
        return xa_f64abi_ir_has_calls_p(tail(insts))

# Emit deferred tail-call trampolines that deallocate the frameless `$f64` stack frame before jumping to callee `$f64` entries.
def xa_f64abi_emit_thunks(thunks, framesz, acc):
    if (thunks is None):
        return acc
    else:
        it = head(thunks)
        b1 = xa_asm(acc, label(head(it)))
        return xa_asm(
            (xa_asm(b1, add_ri(4, framesz)) if (framesz > 0) else b1),
            jmp(tail(it)),
            xa_f64abi_emit_thunks(tail(thunks), framesz)
        )

# Compile an `-O2` dual-entry `$f64` function: guarded boxed wrapper (`flbl`/`flbl$u`) plus unboxed XMM body (`flbl$f64`).
def xa_compile_f64abi_fn(flbl, fname, params, body, mod):
    ptypes = xa_typ_fn_params(fname, mod)
    arity = xa_list_len(params)
    pnames = xa_param_names_list(params, None)
    sp = xa_f64abi_split_params(params, ptypes, 0, 0, 0, None, None)
    gprs = head(sp)
    f64s = tail(sp)
    bf = xa_f64abi_bind_f64s(f64s, 0, None, None, None)
    bg = xa_f64abi_bind_gprs(gprs, nth(2, bf), nth(0, bf), nth(1, bf), nth(3, bf))
    env1 = nth(0, bg)
    pfix = xa_seed_uniq_param_fix(fname, pnames, None, mod, nth(1, bg))
    nslot0 = nth(2, bg)
    psavecode = reverse(nth(3, bg))
    parlocs = xa_f64abi_order_parlocs(params, env1, None)
    bodylbl = (flbl + "$f64_body")
    retlbl = (flbl + "$f64_ret")
    ctx0 = make_xa_fnctx(
        fname,
        bodylbl,
        env1,
        parlocs,
        nslot0,
        nslot0,
        None,
        None,
        pnames,
        None,
        None,
        None,
        0,
        pfix
    )
    savedcode = xa_cmod_xcmcode(mod)
    savedcold = xa_cmod_xcmcold(mod)
    bmod0 = xa_cmod_upd(mod, _code, None, _cold, None)
    res = xa_cg_f64abi_fn(body, retlbl, ctx0, bmod0)
    ctxf = head(res)
    thunks = nth(1, res)
    bmod1 = nth(2, res)
    bodycode = reverse(xa_cmod_xcmcode(bmod1))
    coldcode = reverse(xa_cmod_xcmcold(bmod1))
    mx = xa_fnctx_xfcmaxslot(ctxf)
    hascalls = al_or(xa_f64abi_ir_has_calls_p(bodycode), lambda: xa_f64abi_ir_has_calls_p(coldcode))
    slots = ((mx + 1) if (al_truthy(hascalls) and al_equal((mx % 2), 0)) else mx)
    framesz = (slots * 8)
    f64lbl = (flbl + "$f64")
    buf = xa_asm(savedcode, label(flbl))
    buf_2 = xa_emit_param_guards_pass(ptypes, 0, flbl, None, bmod1, buf, arity)
    buf_3 = xa_asm(buf_2, label((flbl + "$u")))
    buf_4 = xa_f64abi_emit_unbox_f64s(f64s, buf_3)
    buf_5 = xa_f64abi_emit_pack_gprs(gprs, buf_4)
    buf_6 = xa_asm(buf_5, sub_ri(4, 8))
    buf_7 = xa_asm(buf_6, call(f64lbl))
    buf_8 = xa_asm(buf_7, add_ri(4, 8))
    buf_9 = xa_asm(buf_8, jmp("rt_f64_box"))
    buf_10 = xa_asm(buf_9, align16())
    buf_11 = xa_asm(buf_10, label(f64lbl))
    buf_12 = xa_emit_prologue_stack_guard(bmod1, buf_11)
    buf_13 = (xa_asm(buf_12, sub_ri(4, framesz)) if (framesz > 0) else buf_12)
    buf_14 = xa_rev_prepend(psavecode, buf_13)
    buf_15 = xa_asm(buf_14, label(bodylbl))
    buf_16 = xa_rev_prepend(bodycode, buf_15)
    buf_17 = xa_asm(buf_16, label(retlbl))
    buf_18 = (xa_asm(buf_17, add_ri(4, framesz)) if (framesz > 0) else buf_17)
    buf_19 = xa_asm(buf_18, ret())
    buf_20 = xa_f64abi_emit_thunks(reverse(thunks), framesz, buf_19)
    buf_21 = xa_rev_prepend(coldcode, buf_20)
    return xa_cmod_upd(bmod1, _code, buf_21, _cold, savedcold, _o2, xa_cmod_xcmo2(mod))

# Top-level function/lambda compiler routing to charstr stubs, `$f64` dual-entry, leaf (`-O1`/`-O2`), or full frame setup.
def xa_compile_fn_common(flbl, fname, params, body, fspecs, islam, mod):
    if al_equal(fname, "xa-std-lparen"):
        return xa_emit_charstr_fn(flbl, 33600, mod)
    elif al_equal(fname, "xa-std-rparen"):
        return xa_emit_charstr_fn(flbl, 33608, mod)
    else:
        fres = xa_analyze_fn_body_with(xa_append_fast(params, xa_fspecs_names(fspecs, None)), body)
        boxed = head(fres)
        cset = nth(1, fres)
        mset = nth(2, fres)
        if (al_bool((boxed is None)) is None):
            raise RuntimeError("Pure error: TAG_CELL mutable closure box is not supported")
        elif al_truthy(xa_cmod_sandbox_p(mod)):
            return xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod)
        else:
            profon = (al_bool((al_len(fname) > 0)) if al_truthy(xa_cmod_xcmprof(mod)) else None)
            if ((profon is None) and
                al_truthy(xa_cmod_o2_p(mod)) and
                (islam is None) and
                (boxed is None) and
                (cset is None) and
                al_equal(al_len(xa_cmod_xcmobjpfx(mod)), 0) and
                (xa_cmod_retguard(mod) is None) and
                (xa_cmod_contracts_p(mod) is None) and
                al_truthy(xa_o2_fn_f64abi_p(fname, mod))):
                return xa_compile_f64abi_fn(flbl, fname, params, body, mod)
            else:
                isxmm = xa_xmm_tco_eligible_p(fname, params, body, mset, boxed, mod)
                if ((profon is None) and al_truthy(xa_cmod_o2_p(mod))):
                    if ((isxmm is None) and
                        al_truthy(xa_is_leaf_fn_o2_p(fname, params, body, mset, cset, islam, xa_cmod_xcmfuns(mod)))):
                        return xa_compile_leaf_fn_o2(flbl, fname, params, body, mod)
                    else:
                        return xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod)
                else:
                    isleaf = (
                        (
                            xa_is_leaf_fn_p(params, body, mset, cset, islam, xa_cmod_xcmfuns(mod))
                            if (isxmm is None)
                            else None
                        )
                        if (profon is None)
                        else None
                    )
                    if al_truthy(isleaf):
                        return xa_compile_leaf_fn(flbl, fname, params, body, mod)
                    else:
                        return xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod)

# Encode an optional return-type guard into the module's `o2` metadata word for expression codegen.
def xa_o2_retguard_o2val(rg, mod):
    if (rg is None):
        return xa_cmod_xcmo2(mod)
    else:
        return xa_cmod_xcmo2(xa_cmod_set_retguard(mod, rg))

# Compile a frameless `-O1` leaf function using scratch registers `r9`/`r10`/`r11` without building an `rbp` stack frame.
def xa_compile_leaf_fn(flbl, fname, params, body, mod):
    lregs = [9, 10, 11]
    pas = xa_assign_params(params, lregs, None, 0, None, None)
    env1 = head(pas)
    parlocs = nth(1, pas)
    pnames = xa_param_names_list(params, None)
    origbody = xa_orig_fn_body(fname, body, mod)
    allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod)
    pfix = xa_seed_param_fix(fname, pnames, None, allowbig, mod)
    rg = xa_fn_ret_guard_type(fname, params, body, origbody, None, allowbig, mod)
    ctx0 = make_xa_fnctx(fname, "", env1, parlocs, 0, 0, None, None, pnames, None, True, None, 0, pfix)
    savedcode = xa_cmod_xcmcode(mod)
    savedcold = xa_cmod_xcmcold(mod)
    bo2 = xa_o2_retguard_o2val(rg, mod)
    bmod0 = xa_cmod_upd(mod, _code, None, _cold, None, _o2, bo2)
    rb = xa_cg_seq(body, True, ctx0, bmod0)
    bmod1 = tail(rb)
    bodycode = reverse(xa_cmod_xcmcode(bmod1))
    coldcode = reverse(xa_cmod_xcmcold(bmod1))
    buf = xa_asm(savedcode, label(flbl))
    buf_2 = xa_emit_param_entry_typed(parlocs, xa_typ_fn_params(fname, bmod1), 0, flbl, allowbig, bmod1, buf)
    buf_3 = xa_rev_prepend(bodycode, buf_2)
    buf_4 = xa_rev_prepend(coldcode, buf_3)
    return xa_cmod_upd(bmod1, _code, buf_4, _cold, savedcold, _o2, xa_cmod_xcmo2(mod))

# Decide whether to emit a dual unchecked `$u` entry point bypassing parameter type guards at `-O2`.
def xa_fn_emit_u_entry_p(ptypes, arity, islam, mod):
    return (
        (
            (
                (
                    (
                        (xa_ptypes_has_guard_p(ptypes) if (xa_trace_active_p(mod) is None) else None)
                        if (xa_cmod_sandbox_p(mod) is None)
                        else None
                    )
                    if (xa_cmod_xcmprof(mod) is None)
                    else None
                )
                if (arity <= 6)
                else None
            )
            if (islam is None)
            else None
        )
        if al_truthy(xa_cmod_o2_p(mod))
        else None
    )

# Seed interprocedural `-O2` non-negativity (`>= 0`) BCE facts onto function parameters at function entry.
def xa_seed_bce_ge0_loop(ge0s, fix, ctx):
    if (ge0s is None):
        return fix
    else:
        return xa_seed_bce_ge0_loop(tail(ge0s), xa_bce_add_ge0(head(ge0s), fix, ctx), ctx)

# Seed interprocedural `-O2` `n <= len v` BCE facts onto function parameters at function entry.
def xa_seed_bce_lelen_loop(pairs, fix, ctx):
    if (pairs is None):
        return fix
    else:
        p = head(pairs)
        nnm = head(p)
        vnm = tail(p)
        nst = xa_bce_var_stamp(nnm, ctx)
        nf = xa_bce_add_lelen(nnm, vnm, nst, fix, ctx)
        return xa_seed_bce_lelen_loop(tail(pairs), nf, ctx)

# Enrich a function's initial context with module-inferred interprocedural BCE parameter facts at `-O2`.
def xa_seed_o2_bce_facts(fname, ctx, mod):
    if ((xa_cmod_o2_p(mod) is None) or al_equal(al_len(fname), 0)):
        return ctx
    else:
        facts = xa_o2_fn_bce_facts(fname, mod)
        if (facts is None):
            return ctx
        else:
            fix1 = xa_seed_bce_ge0_loop(head(facts), xa_fnctx_xfcfix(ctx), ctx)
            fix2 = xa_seed_bce_lelen_loop(tail(facts), fix1, ctx)
            return xa_ctx_with_fix(ctx, fix2)

# Construct the self-TCO loop-target label (`<flbl>_body` or `xbody:<flbl>` in XAO object mode).
def xa_fn_body_label(flbl, mod):
    if al_equal(al_len(xa_cmod_xcmobjpfx(mod)), 0):
        return (flbl + "_body")
    else:
        return ("xbody:" + flbl)

# Compile a frameless `-O2` leaf function with scratch regs `r8..r11`, `$u` entry, interprocedural BCE, and tight-TCO unrolling.
def xa_compile_leaf_fn_o2(flbl, fname, params, body, mod):
    lregs = [8, 9, 10, 11]
    pas = xa_assign_params(params, lregs, None, 0, None, None)
    env1 = head(pas)
    parlocs = nth(1, pas)
    freeregs = nth(3, pas)
    pnames = xa_param_names_list(params, None)
    origbody = xa_orig_fn_body(fname, body, mod)
    allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod)
    pfix = xa_seed_param_fix(fname, pnames, None, allowbig, mod)
    rg = xa_fn_ret_guard_type(fname, params, body, origbody, None, allowbig, mod)
    bodylbl = (xa_fn_body_label(flbl, mod) if (al_len(fname) > 0) else "")
    ctx00 = make_xa_fnctx(
        fname,
        bodylbl,
        env1,
        parlocs,
        0,
        0,
        None,
        None,
        pnames,
        None,
        True,
        freeregs,
        0,
        pfix
    )
    ctx0 = xa_seed_o2_bce_facts(fname, ctx00, mod)
    savedcode = xa_cmod_xcmcode(mod)
    savedcold = xa_cmod_xcmcold(mod)
    bo2 = xa_o2_retguard_o2val(rg, mod)
    bmod0 = xa_cmod_upd(mod, _code, None, _cold, None, _o2, bo2)
    rb = xa_cg_tight_tco_seq(body, True, ctx0, bmod0)
    bmod1 = tail(rb)
    bodycode = reverse(xa_cmod_xcmcode(bmod1))
    coldcode = reverse(xa_cmod_xcmcold(bmod1))
    ptypes = xa_typ_fn_params(fname, bmod1)
    arity = xa_list_len(params)
    hasu = xa_fn_emit_u_entry_p(ptypes, arity, None, bmod1)
    buf = xa_asm(savedcode, label(flbl))
    buf_2 = (
        xa_asm(
            xa_emit_param_guards_pass(ptypes, 0, flbl, allowbig, bmod1, buf, arity),
            label((flbl + "$u"))
        )
        if al_truthy(hasu)
        else buf
    )
    buf_3 = (
        xa_emit_param_entry(parlocs, 0, buf_2)
        if al_truthy(hasu)
        else xa_emit_param_entry_typed(parlocs, ptypes, 0, flbl, allowbig, bmod1, buf_2)
    )
    buf_4 = xa_emit_opt_label(bodylbl, buf_3)
    buf_5 = xa_rev_prepend(bodycode, buf_4)
    buf_6 = xa_rev_prepend(coldcode, buf_5)
    return xa_cmod_upd(bmod1, _code, buf_6, _cold, savedcold, _o2, xa_cmod_xcmo2(mod))

# Emit a tiny 3-instruction stub function returning the preallocated singleton `(` or `)` string from `xa_bss_base`.
def xa_emit_charstr_fn(flbl, bssoff, mod):
    return xa_emit(mod, label(flbl), lea_rip(0, "xa_bss_base"), mov_rm(0, 0, bssoff), ret())

# Look up a parameter name in the `-O2` register-assignment alist.
def xa_o2_alist_get(k, al):
    if (al is None):
        return None
    elif al_equal(k, head(head(al))):
        return head(al)
    else:
        return xa_o2_alist_get(k, tail(al))

# Pair priority-ordered parameter names with available registers, returning the assignment alist and leftover registers.
def xa_o2_build_regmap[A, B](names: list[A], regs: list[B], rmap: XaCompAlist[A, B]) -> tuple[XaCompAlist[A, B], list[B]]:
    if ((names is None) or (regs is None)):
        return cons(rmap, regs)
    else:
        return xa_o2_build_regmap(tail(names), tail(regs), cons(cons(head(names), head(regs)), rmap))

# Assign parameters using the `-O2` hotness-ordered register map, spilling remaining or boxed parameters to frame slots.
def xa_assign_params_o2(params, rmap, boxed, slot, env, locs, remregs):
    if (params is None):
        return [env, reverse(locs), slot, remregs]
    else:
        pname = str(head(params))
        isbox = al_bool((al_bool((xa_avl_get(pname, boxed) is None)) is None))
        hit = (None if al_truthy(isbox) else xa_o2_alist_get(pname, rmap))
        if (al_bool((hit is None)) is None):
            loc = [0, tail(hit), 0]
            return xa_assign_params_o2(tail(params), rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), remregs)
        else:
            bflag = (1 if al_truthy(isbox) else 0)
            loc = [1, slot, bflag]
            return xa_assign_params_o2(tail(params), rmap, boxed, (slot + 1), cons(cons(pname, loc), env), cons(loc, locs), remregs)

# Order function parameters by `-O2` hotness/usage frequency and assign the hottest ones to available registers.
def xa_assign_params_o2_entry(fname, params, body, regs, boxed, startslot, env0):
    ordered = xa_o2_order_params(fname, params, body, boxed)
    mp = xa_o2_build_regmap(ordered, regs, None)
    return xa_assign_params_o2(params, head(mp), boxed, startslot, env0, None, tail(mp))

# Filter out `f64`-typed parameters so GPR register prioritization runs only on non-`f64` parameters.
def xa_filter_nonf64_params(params, ptypes, acc):
    if (params is None):
        return reverse(acc)
    else:
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if al_equal(pt, "f64"):
            return xa_filter_nonf64_params(tail(params), rpt, acc)
        else:
            return xa_filter_nonf64_params(tail(params), rpt, cons(head(params), acc))

# Collect parameter names that do not require heap boxing for linear register assignment.
def xa_filter_unboxed_names(params, boxed, acc):
    if (params is None):
        return reverse(acc)
    else:
        pn = str(head(params))
        if (xa_avl_get(pn, boxed) is None):
            return xa_filter_unboxed_names(tail(params), boxed, cons(pn, acc))
        else:
            return xa_filter_unboxed_names(tail(params), boxed, acc)

# Assign `f64` parameters to unboxed `xmm8+` registers (`kind 3`) and remaining parameters to GPRs or frame slots.
def xa_assign_params_xmm_loop(params, ptypes, rmap, boxed, slot, env, locs, xmmreg, remregs):
    if (params is None):
        return [env, reverse(locs), slot, remregs]
    else:
        pname = str(head(params))
        pt = (0 if (ptypes is None) else head(ptypes))
        rpt = (None if (ptypes is None) else tail(ptypes))
        if al_equal(pt, "f64"):
            loc = [3, xmmreg, 0]
            return xa_assign_params_xmm_loop(tail(params), rpt, rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), (xmmreg + 1), remregs)
        else:
            isbox = al_bool((al_bool((xa_avl_get(pname, boxed) is None)) is None))
            hit = (None if al_truthy(isbox) else xa_o2_alist_get(pname, rmap))
            if (al_bool((hit is None)) is None):
                loc = [0, tail(hit), 0]
                return xa_assign_params_xmm_loop(tail(params), rpt, rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), xmmreg, remregs)
            else:
                bflag = (1 if al_truthy(isbox) else 0)
                loc = [1, slot, bflag]
                return xa_assign_params_xmm_loop(tail(params), rpt, rmap, boxed, (slot + 1), cons(cons(pname, loc), env), cons(loc, locs), xmmreg, remregs)

# Entry point assigning mixed XMM (`f64`) and GPR/slot parameter locations for XMM-TCO functions.
def xa_assign_params_xmm(fname, params, body, ptypes, regs, boxed, startslot, env0, mod):
    nonf64 = xa_filter_nonf64_params(params, ptypes, None)
    mp = (
        xa_o2_build_regmap(xa_o2_order_params(fname, nonf64, body, boxed), regs, None)
        if (al_truthy(xa_cmod_o2_p(mod)) and (xa_list_len(nonf64) > 3))
        else xa_o2_build_regmap(xa_filter_unboxed_names(nonf64, boxed, None), regs, None)
    )
    return xa_assign_params_xmm_loop(params, ptypes, head(mp), boxed, startslot, env0, None, 8, tail(mp))

# Determine whether a 4-6 arg self-TCO function is call-free and can safely use caller-saved `r11`/`r9`/`r8` as parameter homes.
def xa_o2_cf_loop_regs(fname, params, body, mset, mod):
    pnames = xa_param_names_list(params, None)
    origbody = xa_orig_fn_body(fname, body, mod)
    allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod)
    pfix = xa_seed_param_fix(fname, pnames, mset, allowbig, mod)
    env = xa_mk_dummy_env(pnames, None)
    ctx0 = make_xa_fnctx(fname, "", env, None, 0, 0, None, None, pnames, mset, None, None, 0, pfix)
    return xa_o2_cf_loop_ext_regs(fname, body, ctx0, mod)

# Run `-O2` self-TCO LICM on a function body: collect hoistable candidates, emit preheader code, and rewrite the body.
def xa_maybe_licm_fn(body, bodylbl, pnames, mset, boxed, ctx0, bmod0):
    if ((xa_cmod_o2_p(bmod0) is None) or al_equal(al_len(bodylbl), 0)):
        return [body, ctx0, None, None, bmod0]
    elif (al_truthy(xa_str_is_licm_p(xa_fnctx_xfcfn(ctx0))) or
        al_truthy(xa_str_list_mentions_licm_p(pnames)) or
        al_truthy(xa_expr_mentions_licm_p(body))):
        return [body, ctx0, None, None, bmod0]
    else:
        invset = xa_licm_inv_params(xa_fnctx_xfcfn(ctx0), pnames, mset, boxed, body)
        if (invset is None):
            return [body, ctx0, None, None, bmod0]
        else:
            cands = xa_licm_collect_cands(body, invset, ctx0, bmod0)
            if (cands is None):
                return [body, ctx0, None, None, bmod0]
            else:
                al = xa_licm_assign_locs(cands, 0, ctx0, None)
                acands = head(al)
                ctxa = tail(al)
                pr = xa_licm_emit_preheader(acands, xa_fnctx_xfcslot(ctxa), ctxa, bmod0)
                bm = tail(pr)
                licmcode = reverse(xa_cmod_xcmcode(bm))
                licmcold = reverse(xa_cmod_xcmcold(bm))
                bmod1 = xa_cmod_upd(bm, _code, None, _cold, None)
                ctx1 = xa_licm_bind_ctx(acands, 0, head(pr), bmod1)
                compbody = xa_licm_subst_seq(body, xa_licm_extract_exprs(acands, None))
                return [compbody, ctx1, licmcode, licmcold, bmod1]

# Choose parameter register strategy (XMM-TCO, call-free extended regs, `-O2` hotness ordering, or default) and invoke body compilation.
def xa_compile_fn_setup(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, startslot, mod):
    env0 = xa_add_fvar_env(fspecs, 0, None)
    isxmm = xa_xmm_tco_eligible_p(fname, params, body, mset, boxed, mod)
    arity = xa_list_len(params)
    cfregs = (
        xa_o2_cf_loop_regs(fname, params, body, mset, mod)
        if (al_truthy(xa_cmod_o2_p(mod)) and
            (islam is None) and
            (cset is None) and
            (mset is None) and
            (boxed is None) and
            (xa_cmod_xcmprof(mod) is None) and
            (xa_cmod_sandbox_p(mod) is None) and
            al_equal(xa_cmod_trace_fn(mod), None) and
            (al_len(fname) > 0) and
            (isxmm is None) and
            (arity >= 4) and
            (arity <= 6) and
            al_truthy(xa_fn_has_self_tco(fname, arity, body)))
        else None
    )
    regs = ([3, 14, 15] if (cfregs is None) else cfregs)
    pas = (xa_assign_params_xmm(fname, params, body, xa_typ_fn_params(fname, mod), regs, boxed, startslot, env0, mod) if al_truthy(isxmm) else (xa_assign_params_o2_entry(fname, params, body, regs, boxed, startslot, env0) if (al_truthy(xa_cmod_o2_p(mod)) and (arity > 3)) else xa_assign_params(params, regs, boxed, startslot, env0, None)))
    env1 = head(pas)
    parlocs = nth(1, pas)
    nextslot = nth(2, pas)
    freeregs = nth(3, pas)
    canself = (al_bool((islam is None)) and al_bool((cset is None)))
    if al_truthy(canself):
        return xa_compile_fn_body(flbl, fname, xa_fn_body_label(flbl, mod), params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod)
    else:
        return xa_compile_fn_body(flbl, fname, "", params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod)

# Emit a streamlined `-O2` function prologue for proven non-allocating functions without zero-initializing GC spill slots.
def xa_rt_pro_noalloc(nslots, acc):
    buf = xa_asm(acc, push(5))
    buf_2 = xa_asm(buf, mov_rr(5, 4))
    buf_3 = xa_asm(buf_2, push_i(0))
    buf_4 = xa_asm(buf_3, push(3))
    buf_5 = xa_asm(buf_4, push(14))
    buf_6 = xa_asm(buf_5, push(15))
    extra = (nslots - 3)
    if (extra > 0):
        return xa_asm(buf_6, sub_ri(4, (extra * 8)))
    else:
        return buf_6

# Check that a form or builtin name is not shadowed by function parameters, module functions, or globals for shrink-wrapping.
def xa_sw_unshad_p(hn, pnames, mod):
    low = string_downcase(hn)
    return (
        al_bool((xa_pnames_find_idx(hn, pnames, 0) is None)) and
        (
            al_bool((xa_pnames_find_idx(low, pnames, 0) is None)) and
            (
                al_bool((xa_sb_get(hn, xa_cmod_xcmfuns(mod)) is None)) and
                (
                    al_bool((xa_sb_get(low, xa_cmod_xcmfuns(mod)) is None)) and
                    al_bool((xa_sb_get(low, xa_cmod_xcmglobs(mod)) is None))
                )
            )
        )
    )

# Classify a quoted datum (`nil`, fixnum, or symbol) as a shrink-wrap fast-return atom descriptor.
def xa_sw_qval_atom(qv):
    if (qv is None):
        return [sym("imm"), 7]
    elif (numberp(qv) and al_truthy(xa_fixnum_fits(qv))):
        return [sym("imm"), (qv * 8)]
    elif symbolp(qv):
        low = string_downcase(str(qv))
        if al_equal(low, "t"):
            return [sym("rt-t")]
        else:
            return [sym("sym"), low]
    else:
        return None

# Classify a trivial expression (parameter register, `nil`, `t`, fixnum, or quoted atom) returnable without building a frame.
def xa_sw_leaf_val(expr, pnames, mod):
    if (expr is None):
        return [sym("imm"), 7]
    elif (numberp(expr) and al_truthy(xa_fixnum_fits(expr))):
        return [sym("imm"), (expr * 8)]
    elif symbolp(expr):
        nm = str(expr)
        pidx = xa_pnames_find_idx(nm, pnames, 0)
        if (al_bool((pidx is None)) is None):
            return [sym("reg"), xa_arg_reg(pidx)]
        elif (al_equal(nm, "nil") and (xa_sb_get("nil", xa_cmod_xcmglobs(mod)) is None)):
            return [sym("imm"), 7]
        elif (al_equal(nm, "t") and (xa_sb_get("t", xa_cmod_xcmglobs(mod)) is None)):
            return [sym("rt-t")]
        else:
            return None
    elif (pairp(expr) and
        symbolp(head(expr)) and
        al_equal(str(head(expr)), "quote") and
        pairp(tail(expr)) and
        (tail(tail(expr)) is None)):
        return xa_sw_qval_atom(nth(1, expr))
    else:
        return None

# Match a shrink-wrap fixnum comparison operand (literal or unboxed fixnum-typed parameter register).
def xa_sw_fx_operand(e, pnames, ctx, allowbig):
    if (numberp(e) and al_truthy(xa_fixnum_fits(e))):
        return [sym("imm"), (e * 8)]
    elif symbolp(e):
        nm = str(e)
        pidx = xa_pnames_find_idx(nm, pnames, 0)
        if ((al_bool((pidx is None)) is None) and
            (allowbig is None) and
            al_equal(xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)), 1)):
            return [sym("reg"), xa_arg_reg(pidx)]
        else:
            return None
    elif (pairp(e) and
        symbolp(head(e)) and
        al_equal(str(head(e)), "quote") and
        pairp(tail(e)) and
        (tail(tail(e)) is None) and
        numberp(nth(1, e)) and
        al_truthy(xa_fixnum_fits(nth(1, e)))):
        return [sym("imm"), (nth(1, e) * 8)]
    else:
        return None

# Match both operands of an `(eq a b)` shrink-wrap guard as register/immediate/symbol atoms.
def xa_sw_match_eq_args(e1, e2, pnames, mod):
    v1 = xa_sw_leaf_val(e1, pnames, mod)
    if (v1 is None):
        return None
    else:
        v2 = xa_sw_leaf_val(e2, pnames, mod)
        if (v2 is None):
            return None
        else:
            return cons(v1, v2)

# Match both operands of a fixnum comparison shrink-wrap guard as fixnum literals or fixnum-typed parameters.
def xa_sw_match_fx_args(e1, e2, pnames, ctx, allowbig):
    v1 = xa_sw_fx_operand(e1, pnames, ctx, allowbig)
    if (v1 is None):
        return None
    else:
        v2 = xa_sw_fx_operand(e2, pnames, ctx, allowbig)
        if (v2 is None):
            return None
        else:
            return cons(v1, v2)

# Map a low-tag predicate name (`pairp`/`stringp`/`symbolp`/`functionp`) to its 3-bit runtime tag for shrink-wrapping.
def xa_sw_tag_of_pred(hn):
    if al_equal(hn, "pairp"):
        return 1
    elif al_equal(hn, "stringp"):
        return 2
    elif al_equal(hn, "symbolp"):
        return 3
    elif al_equal(hn, "functionp"):
        return 4
    else:
        return None

# Map a fixnum comparison builtin name to its x86-64 condition code string for shrink-wrapping.
def xa_sw_fxcmp_cc(hn):
    if al_equal(hn, "fx<"):
        return "l"
    elif al_equal(hn, "fx<="):
        return "le"
    elif al_equal(hn, "fx>"):
        return "g"
    elif al_equal(hn, "fx>="):
        return "ge"
    elif al_equal(hn, "fx="):
        return "e"
    else:
        return None

# Push sub-conditions of `and`/`or` with incremented nesting depth onto the shrink-wrap guard validator worklist.
def xa_sw_push_args_depth(args, depth, wl):
    if (args is None):
        return wl
    else:
        return xa_sw_push_args_depth(tail(args), depth, cons(cons(head(args), depth), wl))

# Validate that an entry branch condition (up to depth 4) can execute framelessly using only argument registers and `r10`.
def xa_sw_test_loop(wl, pnames, ctx, allowbig, mod):
    if (wl is None):
        return True
    else:
        it = head(wl)
        rem = tail(wl)
        expr = head(it)
        depth = tail(it)
        if (depth > 4):
            return None
        elif ((expr is None) or (numberp(expr) and al_truthy(xa_fixnum_fits(expr)))):
            return xa_sw_test_loop(rem, pnames, ctx, allowbig, mod)
        elif symbolp(expr):
            nm = str(expr)
            if ((al_bool((xa_pnames_find_idx(nm, pnames, 0) is None)) is None) or
                ((al_equal(nm, "t") or al_equal(nm, "nil")) and
                    (xa_sb_get(string_downcase(nm), xa_cmod_xcmglobs(mod)) is None))):
                return xa_sw_test_loop(rem, pnames, ctx, allowbig, mod)
            else:
                return None
        elif ((pairp(expr) is None) or (symbolp(head(expr)) is None)):
            return None
        else:
            hn = str(head(expr))
            args = tail(expr)
            argc = xa_list_len(args)
            if (xa_sw_unshad_p(hn, pnames, mod) is None):
                return None
            elif (al_equal(hn, "and") or al_equal(hn, "or")):
                return xa_sw_test_loop(xa_sw_push_args_depth(args, (depth + 1), rem), pnames, ctx, allowbig, mod)
            elif (al_equal(argc, 1) and (al_equal(hn, "null") or al_equal(hn, "not"))):
                return xa_sw_test_loop(cons(cons(head(args), (depth + 1)), rem), pnames, ctx, allowbig, mod)
            elif (al_equal(argc, 1) and (not (xa_sw_tag_of_pred(hn) is None))):
                if (symbolp(head(args)) and (not (xa_pnames_find_idx(str(head(args)), pnames, 0) is None))):
                    return xa_sw_test_loop(rem, pnames, ctx, allowbig, mod)
                else:
                    return None
            elif (al_equal(argc, 1) and al_equal(hn, "numberp")):
                if (symbolp(head(args)) and (not (xa_pnames_find_idx(str(head(args)), pnames, 0) is None))):
                    return xa_sw_test_loop(rem, pnames, ctx, allowbig, mod)
                else:
                    return None
            elif (al_equal(argc, 2) and al_equal(hn, "eq")):
                if (al_bool((xa_sw_match_eq_args(head(args), nth(1, args), pnames, mod) is None)) is None):
                    return xa_sw_test_loop(rem, pnames, ctx, allowbig, mod)
                else:
                    return None
            elif (al_equal(argc, 2) and
                (not (xa_sw_fxcmp_cc(hn) is None)) and
                (al_bool((xa_sw_match_fx_args(head(args), nth(1, args), pnames, ctx, allowbig) is None)) is None)):
                return xa_sw_test_loop(rem, pnames, ctx, allowbig, mod)
            else:
                return None

# Recognize an unshadowed 3-argument `(if test then else)` form for shrink-wrap analysis.
def xa_sw_is_if3_p(expr, pnames, mod):
    return (
        (
            (
                (xa_sw_unshad_p("if", pnames, mod) if al_equal(xa_list_len(tail(expr)), 3) else None)
                if al_equal(str(head(expr)), "if")
                else None
            )
            if symbolp(head(expr))
            else None
        )
        if pairp(expr)
        else None
    )

# Recognize a frameless leaf return or 1-level nested `(if ...)` with at least one frameless leaf arm for shrink-wrapping.
def xa_sw_branch1(e, pnames, ctx, allowbig, mod):
    lv = xa_sw_leaf_val(e, pnames, mod)
    if (al_bool((lv is None)) is None):
        return [sym("leaf"), lv]
    elif al_truthy(xa_sw_is_if3_p(e, pnames, mod)):
        tst = nth(1, e)
        if (xa_sw_test_loop([cons(tst, 0)], pnames, ctx, allowbig, mod) is None):
            return None
        else:
            l1 = xa_sw_leaf_val(nth(2, e), pnames, mod)
            l2 = xa_sw_leaf_val(nth(3, e), pnames, mod)
            if ((l1 is None) and (l2 is None)):
                return None
            else:
                p1 = (None if (l1 is None) else [sym("leaf"), l1])
                p2 = (None if (l2 is None) else [sym("leaf"), l2])
                return [sym("if"), tst, p1, p2]
    else:
        return None

# Analyze a function body for `-O2` shrink-wrapping: detect an entry `(if ...)` whose fast path returns without a stack frame.
def xa_sw_analyze(body, pnames, ctx, allowbig, mod):
    if ((pairp(body) is None) or (not (tail(body) is None))):
        return None
    else:
        e0 = head(body)
        if (xa_sw_is_if3_p(e0, pnames, mod) is None):
            return None
        else:
            tst = nth(1, e0)
            if (xa_sw_test_loop([cons(tst, 0)], pnames, ctx, allowbig, mod) is None):
                return None
            else:
                tp = xa_sw_branch1(nth(2, e0), pnames, ctx, allowbig, mod)
                ep = xa_sw_branch1(nth(3, e0), pnames, ctx, allowbig, mod)
                if ((tp is None) and (ep is None)):
                    return None
                else:
                    return [sym("if"), tst, tp, ep]

# Emit frameless shrink-wrap code loading an atom descriptor (`reg`/`imm`/`rt-t`/`sym`) into a register.
def xa_sw_emit_val_into(val, reg, mod):
    k = head(val)
    if al_eq(k, sym("reg")):
        if al_equal(nth(1, val), reg):
            return mod
        else:
            return xa_emit(mod, mov_rr(reg, nth(1, val)))
    elif al_eq(k, sym("imm")):
        return xa_emit(mod, mov_ri(reg, nth(1, val)))
    elif al_eq(k, sym("rt-t")):
        return xa_emit(mod, mov_rrip(reg, "rt_val_t"))
    else:
        pair = xa_cmod_intern_sym(nth(1, val), mod)
        slbl = xa_obj_sym("xsym_", head(pair), tail(pair))
        return xa_emit(tail(pair), mov_rrip(reg, slbl))

# Swap `<`/`>` and `<=`/`>=` condition codes when commuting operands of a shrink-wrap comparison.
def xa_sw_flip_cmp_cc(cc):
    if al_equal(cc, "l"):
        return "g"
    elif al_equal(cc, "g"):
        return "l"
    elif al_equal(cc, "le"):
        return "ge"
    elif al_equal(cc, "ge"):
        return "le"
    else:
        return cc

# Emit a shrink-wrap comparison between an argument register and a register/immediate/symbol value followed by `jcc`.
def xa_sw_emit_cmp_reg_val(reg, val, cc, lbl, mod):
    k = head(val)
    if al_eq(k, sym("reg")):
        m1 = xa_emit(mod, cmp_rr(reg, nth(1, val)))
        return xa_emit(m1, jcc(cc, lbl))
    elif (al_eq(k, sym("imm")) and al_truthy(xa_i32_fits(nth(1, val)))):
        m1 = xa_emit(mod, cmp_ri(reg, nth(1, val)))
        return xa_emit(m1, jcc(cc, lbl))
    else:
        return xa_emit(mod, xa_sw_emit_val_into(val, 10), cmp_rr(reg, 10), jcc(cc, lbl))

# Emit a frameless `(eq a b)` shrink-wrap conditional branch.
def xa_sw_emit_eq(v1, v2, wanttrue, lbl, mod):
    cc = ("e" if al_truthy(wanttrue) else "ne")
    if al_eq(head(v1), sym("reg")):
        return xa_sw_emit_cmp_reg_val(nth(1, v1), v2, cc, lbl, mod)
    elif al_eq(head(v2), sym("reg")):
        return xa_sw_emit_cmp_reg_val(nth(1, v2), v1, cc, lbl, mod)
    else:
        return xa_emit(mod, xa_sw_emit_val_into(v1, 0), xa_sw_emit_val_into(v2, 10), cmp_rr(0, 10), jcc(cc, lbl))

# Emit a frameless fixnum comparison shrink-wrap conditional branch.
def xa_sw_emit_fxcmp(v1, v2, cc, wanttrue, lbl, mod):
    jcc = (cc if al_truthy(wanttrue) else xa_inv_cc(cc))
    if al_eq(head(v1), sym("reg")):
        return xa_sw_emit_cmp_reg_val(nth(1, v1), v2, jcc, lbl, mod)
    elif al_eq(head(v2), sym("reg")):
        return xa_sw_emit_cmp_reg_val(nth(1, v2), v1, xa_sw_flip_cmp_cc(jcc), lbl, mod)
    else:
        return xa_emit(mod, xa_sw_emit_val_into(v1, 0), xa_sw_emit_val_into(v2, 10), cmp_rr(0, 10), jcc(jcc, lbl))

# Emit a frameless `numberp` (fixnum tag 0 or bignum tag 6) shrink-wrap conditional branch.
def xa_sw_emit_nump(reg, wanttrue, lbl, mod):
    if al_truthy(wanttrue):
        return xa_emit(mod, test_ri(reg, 7), jcc("e", lbl), lea_rm(10, reg, -6), test_ri(10, 7), jcc("e", lbl))
    else:
        lp = xa_cmod_label(".Lsn", mod)
        lok = head(lp)
        return xa_emit(
            xa_emit(tail(lp), test_ri(reg, 7)),
            jcc("e", lok),
            lea_rm(10, reg, -6),
            test_ri(10, 7),
            jcc("ne", lbl),
            label(lok)
        )

# Push a sequence of short-circuit branch items onto the shrink-wrap branch emission stack.
def xa_sw_push_chain_brs(revargs, lastwt, lastlbl, midwt, midlbl, rem):
    if (revargs is None):
        return rem
    else:
        it = [
            sym("br"),
            head(revargs),
            (lastwt if (rem is None) else midwt),
            (lastlbl if (rem is None) else midlbl)
        ]
        return xa_sw_push_chain_brs(tail(revargs), lastwt, lastlbl, midwt, midlbl, cons(it, rem))

# Expand `and`/`or` into short-circuit branch items and optional skip labels for shrink-wrap emission.
def xa_sw_push_andor(isand, args, wanttrue, lbl, rem, mod):
    if (args is None):
        hits = (wanttrue if al_truthy(isand) else al_bool((wanttrue is None)))
        return cons((xa_emit(mod, jmp(lbl)) if al_truthy(hits) else mod), rem)
    elif (tail(args) is None):
        return cons(mod, cons([sym("br"), head(args), wanttrue, lbl], rem))
    elif al_truthy((al_bool((wanttrue is None)) if al_truthy(isand) else wanttrue)):
        return cons(mod, xa_sw_push_chain_brs(reverse(args), wanttrue, lbl, wanttrue, lbl, rem))
    else:
        lp = xa_cmod_label(".Lsws", mod)
        lskip = head(lp)
        nrem = cons([sym("lbl"), lskip], rem)
        midwt = (None if al_truthy(isand) else True)
        s1 = cons([sym("br"), head(reverse(args)), wanttrue, lbl], nrem)
        return cons(tail(lp), xa_sw_push_chain_brs(tail(reverse(args)), midwt, lskip, midwt, lskip, s1))

# Emit frameless shrink-wrap branch instructions for `and`/`or`/`not`/tag-pred/`numberp`/`eq`/`fx*` comparisons.
def xa_sw_emit_br_head(expr, wanttrue, lbl, rem, pnames, ctx, allowbig, mod):
    hn = str(head(expr))
    args = tail(expr)
    if al_equal(hn, "and"):
        ar = xa_sw_push_andor(True, args, wanttrue, lbl, rem, mod)
        return xa_sw_br_loop(tail(ar), pnames, ctx, allowbig, head(ar))
    elif al_equal(hn, "or"):
        ar = xa_sw_push_andor(None, args, wanttrue, lbl, rem, mod)
        return xa_sw_br_loop(tail(ar), pnames, ctx, allowbig, head(ar))
    elif (al_equal(hn, "null") or al_equal(hn, "not")):
        return xa_sw_br_loop(cons([sym("br"), head(args), al_bool((wanttrue is None)), lbl], rem), pnames, ctx, allowbig, mod)
    else:
        tag = xa_sw_tag_of_pred(hn)
        if (al_bool((tag is None)) is None):
            reg = xa_arg_reg(xa_pnames_find_idx(str(head(args)), pnames, 0))
            return xa_emit(
                mod,
                lea_rm(10, reg, (0 - tag)),
                test_ri(10, 7),
                jcc(("e" if al_truthy(wanttrue) else "ne"), lbl),
                xa_sw_br_loop(rem, pnames, ctx, allowbig)
            )
        elif al_equal(hn, "numberp"):
            reg = xa_arg_reg(xa_pnames_find_idx(str(head(args)), pnames, 0))
            return xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_sw_emit_nump(reg, wanttrue, lbl, mod))
        elif al_equal(hn, "eq"):
            ep = xa_sw_match_eq_args(head(args), nth(1, args), pnames, mod)
            return xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_sw_emit_eq(head(ep), tail(ep), wanttrue, lbl, mod))
        else:
            cc = xa_sw_fxcmp_cc(hn)
            fp = xa_sw_match_fx_args(head(args), nth(1, args), pnames, ctx, allowbig)
            return xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_sw_emit_fxcmp(head(fp), tail(fp), cc, wanttrue, lbl, mod))

# Worklist emitter lowering validated shrink-wrap test expressions into conditional branches without clobbering arg regs.
def xa_sw_br_loop(stk, pnames, ctx, allowbig, mod):
    if (stk is None):
        return mod
    else:
        it = head(stk)
        rem = tail(stk)
        if al_eq(head(it), sym("lbl")):
            return xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_emit(mod, label(nth(1, it))))
        else:
            expr = nth(1, it)
            wanttrue = nth(2, it)
            lbl = nth(3, it)
            if (expr is None):
                m1 = (xa_emit(mod, jmp(lbl)) if (wanttrue is None) else mod)
                return xa_sw_br_loop(rem, pnames, ctx, allowbig, m1)
            elif numberp(expr):
                m1 = (xa_emit(mod, jmp(lbl)) if al_truthy(wanttrue) else mod)
                return xa_sw_br_loop(rem, pnames, ctx, allowbig, m1)
            elif symbolp(expr):
                nm = str(expr)
                pidx = xa_pnames_find_idx(nm, pnames, 0)
                if (al_bool((pidx is None)) is None):
                    return xa_emit(
                        mod,
                        cmp_ri(xa_arg_reg(pidx), 7),
                        jcc(("ne" if al_truthy(wanttrue) else "e"), lbl),
                        xa_sw_br_loop(rem, pnames, ctx, allowbig)
                    )
                else:
                    truthy = al_equal(nm, "t")
                    m1 = (xa_emit(mod, jmp(lbl)) if al_equal(truthy, wanttrue) else mod)
                    return xa_sw_br_loop(rem, pnames, ctx, allowbig, m1)
            else:
                return xa_sw_emit_br_head(expr, wanttrue, lbl, rem, pnames, ctx, allowbig, mod)

# Lower a shrink-wrap decision tree into frameless fast-return `ret` paths and jumps to the heavy prologue label `lheavy`.
def xa_sw_plan_loop(stk, lheavy, pnames, ctx, allowbig, mod):
    if (stk is None):
        return mod
    else:
        it = head(stk)
        rem = tail(stk)
        if al_eq(head(it), sym("lbl")):
            return xa_sw_plan_loop(rem, lheavy, pnames, ctx, allowbig, xa_emit(mod, label(nth(1, it))))
        else:
            p = nth(1, it)
            if (p is None):
                return xa_sw_plan_loop(rem, lheavy, pnames, ctx, allowbig, xa_emit(mod, jmp(lheavy)))
            elif al_eq(head(p), sym("leaf")):
                m1 = xa_sw_emit_val_into(nth(1, p), 0, mod)
                return xa_sw_plan_loop(rem, lheavy, pnames, ctx, allowbig, xa_emit(m1, ret()))
            else:
                tst = nth(1, p)
                tp = nth(2, p)
                ep = nth(3, p)
                if (tp is None):
                    m1 = xa_sw_br_loop([[sym("br"), tst, True, lheavy]], pnames, ctx, allowbig, mod)
                    return xa_sw_plan_loop(cons([sym("plan"), ep], rem), lheavy, pnames, ctx, allowbig, m1)
                elif (ep is None):
                    m1 = xa_sw_br_loop([[sym("br"), tst, None, lheavy]], pnames, ctx, allowbig, mod)
                    return xa_sw_plan_loop(cons([sym("plan"), tp], rem), lheavy, pnames, ctx, allowbig, m1)
                else:
                    lp = xa_cmod_label(".Lswe", mod)
                    lels = head(lp)
                    m1 = xa_sw_br_loop([[sym("br"), tst, None, lels]], pnames, ctx, allowbig, tail(lp))
                    s1 = cons([sym("plan"), tp], cons([sym("lbl"), lels], cons([sym("plan"), ep], rem)))
                    return xa_sw_plan_loop(s1, lheavy, pnames, ctx, allowbig, m1)

# Attempt `-O2` shrink-wrapping on a function body, returning `(lheavy . swmod)` when a frameless fast path is emitted.
def xa_maybe_emit_shrinkwrap(compbody, pnames, ctx0, allowbig, mod):
    plan = xa_sw_analyze(compbody, pnames, ctx0, allowbig, mod)
    if (plan is None):
        return None
    else:
        swmod0 = xa_cmod_upd(mod, _code, None, _cold, None)
        lp = xa_cmod_label(".LswH", swmod0)
        lheavy = head(lp)
        swmod1 = xa_sw_plan_loop([[sym("plan"), plan]], lheavy, pnames, ctx0, allowbig, tail(lp))
        return cons(lheavy, swmod1)

# Compile a full non-leaf function: LICM preheader, body + cold paths, `$u` entry, shrink-wrap prefix, prologue, and entry guards.
def xa_compile_fn_body(flbl, fname, bodylbl, params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod):
    pnames = xa_param_names_list(params, None)
    origbody = xa_orig_fn_body(fname, body, mod)
    allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod)
    pfix = xa_seed_param_fix(fname, pnames, mset, allowbig, mod)
    rg = xa_fn_ret_guard_type(fname, params, body, origbody, mset, allowbig, mod)
    ctx00 = make_xa_fnctx(
        fname,
        bodylbl,
        env1,
        parlocs,
        nextslot,
        nextslot,
        boxed,
        cset,
        pnames,
        mset,
        None,
        freeregs,
        0,
        pfix
    )
    ctx0 = xa_seed_o2_bce_facts(fname, ctx00, mod)
    savedcode = xa_cmod_xcmcode(mod)
    savedcold = xa_cmod_xcmcold(mod)
    bo2 = xa_o2_retguard_o2val(rg, mod)
    bmod0 = xa_cmod_upd(mod, _code, None, _cold, None, _o2, bo2)
    lr = xa_maybe_licm_fn(body, bodylbl, pnames, mset, boxed, ctx0, bmod0)
    compbody = head(lr)
    ctx_in = nth(1, lr)
    licmcode = nth(2, lr)
    licmcold = nth(3, lr)
    bmod_in = nth(4, lr)
    rb = xa_cg_tight_tco_seq(compbody, True, ctx_in, bmod_in)
    ctxf = head(rb)
    bmod1 = tail(rb)
    bodycode = reverse(xa_cmod_xcmcode(bmod1))
    coldcode = reverse(xa_cmod_xcmcold(bmod1))
    nslots = (3 + xa_fnctx_xfcmaxslot(ctxf))
    arity = xa_list_len(params)
    profraw = xa_prof_raw_bytes(fname, bmod1)
    ptypes = xa_typ_fn_params(fname, bmod1)
    hasu = xa_fn_emit_u_entry_p(ptypes, arity, islam, bmod1)
    cansw = (
        (
            al_bool((xa_cmod_xcmprof(bmod1) is None)) and
            (
                al_bool((xa_cmod_sandbox_p(bmod1) is None)) and
                (
                    al_bool((xa_trace_active_p(bmod1) is None)) and
                    (
                        al_bool((islam is None)) and
                        (
                            al_bool((boxed is None)) and
                            (
                                al_bool((cset is None)) and
                                (
                                    al_bool((xa_parlocs_has_kind3_p(parlocs) is None)) and
                                    (al_bool((rg is None)) and al_bool((arity <= 6)))
                                )
                            )
                        )
                    )
                )
            )
        )
        if al_truthy(xa_cmod_o2_p(bmod1))
        else None
    )
    swres = (
        xa_maybe_emit_shrinkwrap(compbody, pnames, ctx0, allowbig, bmod1)
        if al_truthy(cansw)
        else None
    )
    bmod2 = (bmod1 if (swres is None) else tail(swres))
    buf = xa_asm(savedcode, label(flbl))
    buf_2 = (
        xa_asm(
            xa_emit_param_guards_pass(ptypes, 0, flbl, allowbig, bmod2, buf, arity),
            label((flbl + "$u"))
        )
        if al_truthy(hasu)
        else buf
    )
    buf_3 = (
        buf_2
        if (swres is None)
        else xa_asm(xa_rev_prepend(reverse(xa_cmod_xcmcode(bmod2)), buf_2), label(head(swres)))
    )
    isnoalloc = (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xa_o2_fn_noalloc_p(fname, bmod2)
                                    if (not al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(bmod2), fname)))
                                    else None
                                )
                                if (xa_parlocs_has_kind3_p(parlocs) is None)
                                else None
                            )
                            if (cset is None)
                            else None
                        )
                        if (boxed is None)
                        else None
                    )
                    if (islam is None)
                    else None
                )
                if (xa_cmod_sandbox_p(bmod2) is None)
                else None
            )
            if (xa_cmod_xcmprof(bmod2) is None)
            else None
        )
        if al_truthy(xa_cmod_o2_p(bmod2))
        else None
    )
    pfx = xa_emit_prologue_stack_guard(bmod2, None)
    pfx_2 = xa_emit_lam_clo_save(islam, pfx)
    pfx_3 = (
        xa_emit_param_entry(parlocs, 0, pfx_2)
        if al_truthy(hasu)
        else xa_emit_param_entry_typed(parlocs, ptypes, 0, flbl, allowbig, bmod2, pfx_2)
    )
    pfx_4 = xa_emit_reset_extra(arity, pfx_3)
    pfx_5 = xa_emit_prof_entry(fname, bmod2, pfx_4)
    pfx_6 = xa_rev_prepend(licmcode, pfx_5)
    pfx_7 = xa_emit_opt_label(bodylbl, pfx_6)
    pfx_8 = xa_emit_sandbox_fuel(bmod2, pfx_7)
    chunks = [reverse(pfx_8), bodycode, coldcode, licmcold]
    dyn = (
        None
        if (al_truthy(isnoalloc) or (not al_truthy(xa_cmod_o2_p(bmod2))))
        else xa_gcd_run(
            chunks,
            nslots,
            3,
            xa_cmod_xcmdata(bmod2),
            xa_cmod_xcmdata(mod),
            {},
            al_wrap((al_len(head(chunks)) + al_len(bodycode)))
        )
    )
    buf_4 = (xa_rt_pro_noalloc(nslots, buf_3) if al_truthy(isnoalloc) else (xa_rt_pro_with(nslots, profraw, xa_emit_sandbox_stackchk(bmod2, nslots, buf_3)) if (dyn is None) else xa_rt_pro_dyn(nslots, profraw, nth(2, dyn), head(dyn), xa_emit_sandbox_stackchk(bmod2, nslots, buf_3))))
    buf_5 = (
        xa_gcd_push_chunks(chunks, buf_4)
        if (dyn is None)
        else xa_gcd_rewrite(head(chunks), tail(chunks), 0, nth(1, dyn), buf_4)
    )
    return xa_cmod_upd(bmod2, _code, buf_5, _cold, savedcold, _o2, xa_cmod_xcmo2(mod))

# Emit the counted-frame prologue of xa-gcd-run: push rbp, the initial count (3 = rbx/r14/r15 in running mode, the
# largest needed count in static mode) and rbx/r14/r15, then reserve the other GC slots and raw scratch without
# nil-filling them, nil-filling only the slots in INITMASK.
def xa_rt_pro_dyn(nslots, rawb, count, initmask, acc):
    buf = xa_asm(acc, push(5))
    buf_2 = xa_asm(buf, mov_rr(5, 4))
    buf_3 = xa_asm(buf_2, push_i(count))
    buf_4 = xa_asm(buf_3, push(3))
    buf_5 = xa_asm(buf_4, push(14))
    buf_6 = xa_asm(buf_5, push(15))
    sub = ((8 * (nslots - 3)) + rawb)
    buf_7 = (xa_asm(buf_6, sub_ri(4, sub)) if (sub > 0) else buf_6)
    return xa_gcd_emit_fills(initmask, 0, buf_7)

# Reserve 8 raw stack bytes for the entry RDTSC timestamp when profiling a named function.
def xa_prof_raw_bytes(fname, mod):
    if (al_truthy(xa_cmod_xcmprof(mod)) and (al_len(fname) > 0)):
        return 8
    else:
        return 0

# Store a lambda's incoming closure pointer (`r10`) into frame slot 0 (`[rbp-40]`) at lambda entry.
def xa_emit_lam_clo_save(islam, acc):
    if (islam is None):
        return acc
    else:
        return xa_asm(acc, mov_mr(5, -40, 10))

# Emit a 16-byte-aligned label when non-empty (used for self-TCO loop headers).
def xa_emit_opt_label(lbl, acc):
    if al_equal(al_len(lbl), 0):
        return acc
    else:
        buf = xa_asm(acc, align16())
        return xa_asm(buf, label(lbl))

# Convert a 0..15 nibble to its lowercase hexadecimal character for JSON string escaping.
def xa_hex_digit(d):
    return al_sub("0123456789abcdef", d, (d + 1))

# Format a control character code (`< 32`) as a JSON `\u00xx` escape sequence.
def xa_json_u00(c):
    hi = al_div(c, 16)
    lo = (c % 16)
    return ("\\u00" + (xa_hex_digit(hi) + xa_hex_digit(lo)))

# Iteratively escape quotes, backslashes, and control characters for `--trace` JSON output.
def xa_json_esc_loop(s, i, n, acc):
    if (i >= n):
        return xa_join_rev(acc)
    else:
        c = al_at(s, i)
        p = ("\\\"" if al_equal(c, 34) else ("\\\\" if al_equal(c, 92) else ("\\n" if al_equal(c, 10) else ("\\r" if al_equal(c, 13) else ("\\t" if al_equal(c, 9) else (xa_json_u00(c) if (c < 32) else al_sub(s, i, (i + 1))))))))
        return xa_json_esc_loop(s, (i + 1), n, cons(p, acc))

# Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
def xa_json_esc_str(s):
    return xa_std_jx_loop(s, 0, al_len(s), None)

# Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
def xa_trace_fresh_params(params, idx, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_trace_fresh_params(tail(params), (idx + 1), cons(string_to_symbol(("__xa_tr_p" + str(idx))), acc))

# Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
def xa_trace_param_bnds(params, tparams, acc):
    if (params is None):
        return reverse(acc)
    else:
        return xa_trace_param_bnds(tail(params), tail(tparams), cons([head(params), head(tparams)], acc))

# Reuse AIR's return-arity analysis on the uninstrumented functions. A
# dynamic tail call reserves all result slots so its caller can still bind
# any of the values, including the nils supplied for unavailable slots.
def xa_trace_retcnt_defs(names, funs, declarations, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        fn = xa_sb_get_val(name, funs)
        body = nth(3, fn)
        extern_p = al_bool((body is None))
        params = xa_param_names_list(nth(2, fn), None)
        scalar_p = al_equal(xa_sb_get_val(name, declarations), 1)
        arity = (-1 if (al_truthy(extern_p) and (not al_truthy(scalar_p))) else 1)
        item = [
            name,
            None,
            arity,
            0,
            body,
            None,
            None,
            None,
            (extern_p if al_truthy(extern_p) else scalar_p),
            params
        ]
        return xa_trace_retcnt_defs(tail(names), funs, declarations, cons(item, acc))

# Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
def xa_trace_retcounts(mod):
    funs = xa_cmod_xcmfuns(mod)
    declarations = xa_nth_safe(5, xa_cmod_cflags(mod))
    defs = xa_trace_retcnt_defs((None if (funs is None) else map_keys(funs)), funs, declarations, None)
    seed = xa_air_l_fnsigs_to_retmap_defs(defs, {})
    return xa_air_l_retcnt_fp_loop(defs, seed, al_wrap((xa_list_len(defs) + 2)))

# Test whether a compiler runtime flag consumes the following argv element as its value.
def xa_cli_val_flag_p(a):
    return xa_str_in(
        a,
        "--call",
        "--args",
        "--arg",
        "--int-arg",
        "--file-arg",
        "--file-arg2",
        "--aln-file-arg",
        "--aln-manifest",
        "--out",
        "--out-elf",
        "--out-elf-hex",
        "--out-elf-raw",
        "--jit-aln",
        "--gc-size",
        "--gc-thresh",
        "-s",
        "--bench",
        "--repl-init",
        "--repl-step",
        "--repl-reply",
        "--turn-sep",
        "--script-file"
    )

# Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
def xa_cli_no_typecheck_loop(argv):
    if (pairp(argv) is None):
        return None
    else:
        a = head(argv)
        if al_equal(a, "--"):
            return None
        elif al_equal(a, "--no-typecheck"):
            return True
        elif al_truthy(xa_cli_val_flag_p(a)):
            rest = tail(argv)
            if pairp(rest):
                return xa_cli_no_typecheck_loop(tail(rest))
            else:
                return None
        else:
            return xa_cli_no_typecheck_loop(tail(argv))

# Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
# !caps: !io
def xa_cli_no_typecheck_direct_p():
    av = sys_argv()
    if pairp(av):
        return xa_cli_no_typecheck_loop(tail(av))
    else:
        return None

# Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
# !caps: (!io !try)
def xa_cli_no_typecheck_p():
    r = xa_try((lambda : sys_argv()))
    if (al_eq(r[0], sym("ok")) and pairp(r[1])):
        return xa_cli_no_typecheck_loop(tail(r[1]))
    else:
        return None

# Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
def xa_cli_strict_types_loop(argv):
    if (pairp(argv) is None):
        return None
    else:
        a = head(argv)
        if al_equal(a, "--"):
            return None
        elif al_equal(a, "--strict-types"):
            return True
        elif al_truthy(xa_cli_val_flag_p(a)):
            rest = tail(argv)
            if pairp(rest):
                return xa_cli_strict_types_loop(tail(rest))
            else:
                return None
        else:
            return xa_cli_strict_types_loop(tail(argv))

# Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
# !caps: !io
def xa_cli_strict_types_direct_p():
    av = sys_argv()
    if pairp(av):
        return xa_cli_strict_types_loop(tail(av))
    else:
        return None

# Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
# !caps: (!io !try)
def xa_cli_strict_types_p():
    r = xa_try((lambda : sys_argv()))
    if (al_eq(r[0], sym("ok")) and pairp(r[1])):
        return xa_cli_strict_types_loop(tail(r[1]))
    else:
        return None

# Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5 and slot 7 (`pend`).
def xa_cflags_with_tc(cflags, no_tc, strict_tc):
    pend = xa_nth_safe(7, cflags)
    if ((no_tc is None) and (strict_tc is None)):
        return cflags
    elif (strict_tc is None):
        if (pend is None):
            return [
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                True
            ]
        else:
            return [
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                True,
                pend
            ]
    else:
        return [
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            al_bool((not (no_tc is None))),
            pend,
            True
        ]

# Return `cflags` with slot 6 (`no-tc`) set to `t` when `no-tc` is truthy, preserving slots 0..5, slot 7 (`pend`), and slot 8 (`strict-tc`).
def xa_cflags_with_no_tc(cflags, no_tc):
    if (no_tc is None):
        return cflags
    else:
        return xa_cflags_with_tc(cflags, True, xa_nth_safe(8, cflags))

# Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
def xa_cmod_no_typecheck_p(mod):
    return al_bool((not (xa_nth_safe(6, xa_cmod_cflags(mod)) is None)))

# Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
def xa_cmod_strict_types_p(mod):
    cf = xa_cmod_cflags(mod)
    return (al_bool((xa_nth_safe(6, cf) is None)) and al_bool((not (xa_nth_safe(8, cf) is None))))

# Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
def xa_trace_cache_retcounts(mod):
    if (xa_cmod_trace_fn(mod) is None):
        return mod
    else:
        cf = xa_cmod_cflags(mod)
        return xa_cmod_set_cflags(
            mod,
            xa_cflags_with_tc([
                nth(0, cf),
                nth(1, cf),
                nth(2, cf),
                nth(3, cf),
                xa_trace_retcounts(mod),
                xa_nth_safe(5, cf),
                None,
                xa_nth_safe(7, cf)
            ], xa_nth_safe(6, cf), xa_nth_safe(8, cf))
        )

# Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
def xa_trace_retcnt(name, params, body, mod):
    if al_equal(xa_cmod_declared_retcnt(name, mod), 1):
        return 1
    else:
        cached = xa_nth_safe(4, xa_cmod_cflags(mod))
        counts = (xa_trace_retcounts(mod) if (cached is None) else cached)
        return xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(body, xa_param_names_list(params, None), counts))

# Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
def xa_trace_result_names(n, idx, acc):
    if (idx >= n):
        return reverse(acc)
    else:
        return xa_trace_result_names(n, al_wrap((idx + 1)), cons(string_to_symbol(("__xa_tr_r" + str(idx))), acc))

# Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
def xa_wrap_trace_body(fname, params, tparams, body, retcnt):
    pbnds = xa_trace_param_bnds(params, tparams, None)
    body_expr = ((None if (body is None) else (head(body) if (tail(body) is None) else cons(sym("let"), cons(None, body)))) if (pbnds is None) else ([sym("let"), pbnds, None] if (body is None) else cons(sym("let"), cons(pbnds, body))))
    efn = xa_json_esc_str(fname)
    results = xa_trace_result_names(retcnt, 0, None)
    primary = head(results)
    emit = [
        sym("print-err"),
        [
            sym("cat"),
            ("TRACE {\"fn\":\"" + (efn + "\",\"args\":")),
            [
                sym("cat"),
                sym("__xa_tr_args"),
                [
                    sym("cat"),
                    ",\"ret\":",
                    [
                        sym("cat"),
                        [sym("xa-std-json-str"), [sym("format-sexp"), primary]],
                        [
                            sym("cat"),
                            ",\"ns\":",
                            [sym("cat"), [sym("str"), [sym("-"), [sym("sys-time-ns")], sym("__xa_tr_t0")]], "}"]
                        ]
                    ]
                ]
            ]
        ]
    ]
    result_expr = (
        [sym("let"), [[primary, body_expr]], emit, primary]
        if al_num_eq(retcnt, 1)
        else [sym("mv-let"), results, body_expr, emit, cons(sym("values"), results)]
    )
    return [
        [
            sym("let"),
            [[sym("__xa_tr_args"), [sym("xa-std-json-str"), [sym("format-sexp"), cons(sym("list"), tparams)]]]],
            [sym("let"), [[sym("__xa_tr_t0"), [sym("sys-time-ns")]]], result_expr]
        ]
    ]

# Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
def xa_maybe_trace_fn(fname, params, body, mod):
    if al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(mod), fname)):
        tparams = xa_trace_fresh_params(params, 0, None)
        retcnt = xa_trace_retcnt(fname, params, body, mod)
        return cons(tparams, xa_wrap_trace_body(fname, params, tparams, body, retcnt))
    else:
        return cons(params, body)

# Compile every top-level function and its immediate lifted lambdas in module order into the module's IR buffer.
def xa_compile_defuns_loop(names, mod):
    if (names is None):
        return mod
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        params = nth(2, frec)
        body = nth(3, frec)
        flbl = xa_fn_lbl_of(fid, fname, mod)
        tr = xa_maybe_trace_fn(fname, params, body, mod)
        __th_1 = mod
        __th_2 = xa_compile_fn_common(flbl, fname, head(tr), tail(tr), None, None, __th_1)
        __th_3 = xa_compile_lambdas_loop(__th_2)
        return xa_compile_defuns_loop(tail(names), __th_3)

# Drain and compile all lifted lambda bodies (including nested lambdas discovered during lambda compilation) until empty.
def xa_compile_lambdas_loop(mod):
    lams = xa_cmod_xcmlams(mod)
    if (lams is None):
        return mod
    else:
        __th_1 = xa_cmod_upd(mod, _lams, None)
        __th_2 = xa_compile_lam_batch(reverse(lams), __th_1)
        return xa_compile_lambdas_loop(__th_2)

# Compile one batch of lifted `(lid params body fspecs)` lambda records into `xlam_*` functions.
def xa_compile_lam_batch(lams, mod):
    if (lams is None):
        return mod
    else:
        lr = head(lams)
        lid = head(lr)
        ps = nth(1, lr)
        body = nth(2, lr)
        fspecs = nth(3, lr)
        llbl = xa_obj_sym("xlam_", lid, mod)
        mod2 = xa_compile_fn_common(llbl, "", ps, body, fspecs, True, mod)
        return xa_compile_lam_batch(tail(lams), mod2)

# Emit a fixed runtime-hook trampoline (`xfn___xa_*`) jumping to the stdlib implementation or `rt_err_type` if shaken out.
def xa_emit_hook_alias(hlbl, fname, mod):
    if al_truthy(xa_str_in_list_p(fname, xa_cmod_xcmfunord(mod))):
        hit = xa_sb_get(fname, xa_cmod_xcmfuns(mod))
        fid = head(tail(hit))
        flbl = xa_fn_lbl_of(fid, fname, mod)
        m1 = xa_emit(mod, label(hlbl))
        return xa_emit(m1, jmp(flbl))
    else:
        m1 = xa_emit(mod, label(hlbl))
        return xa_emit(m1, jmp("rt_err_type"))

# Emit all fixed runtime-to-stdlib bridge hooks (`parse-lisp`, `format-sexp`, `format-program`, `sort-keys`, `f64-parse`).
def xa_emit_stdlib_hooks_in(mod):
    __th_1 = mod
    __th_2 = xa_emit_hook_alias("xfn___xa_parse_lisp", "xa-std-parse-lisp", __th_1)
    __th_3 = xa_emit_hook_alias("xfn___xa_format_sexp", "xa-std-format-sexp", __th_2)
    __th_4 = xa_emit_hook_alias("xfn___xa_format_program", "xa-std-format-program", __th_3)
    __th_5 = xa_emit_hook_alias("xfn___xa_sort_keys", "xa-std-sort-keys", __th_4)
    return xa_emit_hook_alias("xfn___xa_f64_parse", "xa-std-f64-parse", __th_5)

# Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
def xa_obj_sym(pfx, id, mod):
    op = xa_cmod_xcmobjpfx(mod)
    if al_equal(al_len(op), 0):
        return (pfx + str(id))
    else:
        return xa_cat3(op, pfx, str(id))

# Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
def xa_is_local_fn_p(fname, mod):
    hit = xa_sb_get(fname, xa_cmod_xcmlocals(mod))
    if (hit is None):
        return None
    else:
        return tail(hit)

# Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
def xa_fn_lbl_of(fid, fname, mod):
    op = xa_cmod_xcmobjpfx(mod)
    if al_equal(al_len(op), 0):
        return ("xfn_" + str(fid))
    elif al_truthy(xa_is_local_fn_p(fname, mod)):
        return xa_cat3(op, "xfn:", fname)
    else:
        return ("xfn:" + fname)

# Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
def xa_clo_lbl_of(fid, fname, mod):
    op = xa_cmod_xcmobjpfx(mod)
    if al_equal(al_len(op), 0):
        return ("xclo_" + str(fid))
    elif al_truthy(xa_is_local_fn_p(fname, mod)):
        return xa_cat3(op, "xclo:", fname)
    else:
        return ("xclo:" + fname)

# Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
def xa_ctx_alloc_slot(ctx):
    s = xa_fnctx_xfcslot(ctx)
    ns = (s + 1)
    mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns)
    nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx)
    return cons(s, nctx)

# Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
def xa_ctx_alloc_slots(cnt, ctx):
    s = xa_fnctx_xfcslot(ctx)
    ns = (s + cnt)
    mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns)
    nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx)
    return cons(s, nctx)

# Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
def xa_ctx_restore_slot(saved, ctx):
    return xa_fnctx_upd(ctx, _slot, saved)

# Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
def xa_cg_int_into(n, reg, mod):
    if al_truthy(xa_fixnum_fits(n)):
        return xa_cg_int_fix_into(n, reg, mod)
    else:
        pair = xa_cmod_intern_big(str(n), mod)
        bid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xbig_", bid, mod2)
        return xa_emit(mod2, mov_rrip(reg, lbl))

# Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
def xa_cg_int_fix_into(n, reg, mod):
    n8 = (n * 8)
    return xa_emit(mod, mov_ri(reg, n8))

# Materialize an integer literal into the primary result register rax.
def xa_cg_int(n, mod):
    return xa_cg_int_into(n, 0, mod)

# Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
def xa_cg_str_into(s, reg, mod):
    if al_equal(al_len(s), 0):
        return xa_emit(mod, mov_rrip(reg, "rt_val_empty_str"))
    else:
        pair = xa_cmod_intern_str(s, mod)
        sid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xstr_", sid, mod2)
        mod3 = xa_emit(mod2, lea_rip(reg, lbl))
        return xa_emit(mod3, add_ri(reg, 2))

# Materialize a string literal into rax.
def xa_cg_str(s, mod):
    return xa_cg_str_into(s, 0, mod)

# Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
def xa_cg_sym_lit_into(sname, reg, mod):
    low = string_downcase(sname)
    if al_equal(low, "t"):
        return xa_emit(mod, mov_rrip(reg, "rt_val_t"))
    else:
        pair = xa_cmod_intern_sym(low, mod)
        sid = head(pair)
        mod2 = tail(pair)
        lbl = xa_obj_sym("xsym_", sid, mod2)
        return xa_emit(mod2, mov_rrip(reg, lbl))

# Materialize a symbol literal into rax.
def xa_cg_sym_lit(sname, mod):
    return xa_cg_sym_lit_into(sname, 0, mod)

# Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
def xa_init_syms_buf(symord, objpfx, buf):
    if (symord is None):
        return buf
    else:
        ent = head(symord)
        sid = head(ent)
        nm = tail(ent)
        idstr = str(sid)
        slbl = (("xsym_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xsym_", idstr))
        nlbl = (("xsymn_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xsymn_", idstr))
        b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, al_len(nm)), call("rt_intern_buf"), mov_ripr(slbl, 0))
        return xa_init_syms_buf(tail(symord), objpfx, b1)

# Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
def xa_init_bigs_buf(bigord, objpfx, buf):
    if (bigord is None):
        return buf
    else:
        ent = head(bigord)
        bid = head(ent)
        dec = tail(ent)
        idstr = str(bid)
        blbl = (("xbig_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xbig_", idstr))
        nlbl = (("xbign_" + idstr) if al_num_eq(al_len(objpfx), 0) else xa_cat3(objpfx, "xbign_", idstr))
        b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, al_len(dec)), call("rt_cstr_to_num"), mov_ripr(blbl, 0))
        return xa_init_bigs_buf(tail(bigord), objpfx, b1)

# Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
def xa_init_qenv_lbl(pfx, id, objpfx):
    if al_num_eq(al_len(objpfx), 0):
        return (pfx + str(id))
    else:
        return xa_cat3(objpfx, pfx, str(id))

# Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
def xa_init_preintern_qelems(xs, slot, maxs, w, mod):
    if (xs is None):
        return [maxs, w, mod]
    else:
        r = xa_init_preintern_qval(head(xs), slot, maxs, w, mod)
        return xa_init_preintern_qelems(tail(xs), slot, nth(0, r), nth(1, r), nth(2, r))

# Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
def xa_init_preintern_qmap(pairs, slot, maxs, w, mod):
    return xa_init_preintern_qval(pairs, slot, maxs, al_wrap((w + 2)), mod)

# Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark.
def xa_init_preintern_qvec(elems, slot, maxs, w, mod):
    if (xa_chk_plen(elems, 0) < 0):
        raise RuntimeError("Malformed vector literal: improper argument list")
    else:
        n = xa_list_len(elems)
        if al_num_eq(n, 0):
            return [maxs, al_wrap((w + 3)), mod]
        else:
            slot1 = al_wrap((slot + n))
            max1 = (slot1 if (slot1 > maxs) else maxs)
            return xa_init_preintern_qelems(elems, slot1, max1, al_wrap((w + 3)), mod)

# Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
def xa_init_preintern_qlist(qv, slot, maxs, w, mod):
    sp = xa_qpair_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    slot1 = al_wrap((slot + 1))
    max1 = (slot1 if (slot1 > maxs) else maxs)
    rt = xa_init_preintern_qval(tail_2, slot1, max1, al_wrap((w + 1)), mod)
    return xa_init_preintern_qelems(revs, slot1, nth(0, rt), nth(1, rt), nth(2, rt))

# Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
def xa_init_preintern_qval(qv, slot, maxs, w, mod):
    if (qv is None):
        return [maxs, al_wrap((w + 1)), mod]
    elif numberp(qv):
        return [
            maxs,
            al_wrap((w + 1)),
            (mod if al_truthy(xa_fixnum_fits(qv)) else tail(xa_cmod_intern_big(str(qv), mod)))
        ]
    elif stringp(qv):
        return [maxs, al_wrap((w + 1)), (mod if al_num_eq(al_len(qv), 0) else tail(xa_cmod_intern_str(qv, mod)))]
    elif symbolp(qv):
        low = string_downcase(str(qv))
        return [maxs, al_wrap((w + 1)), (mod if al_equal(low, "t") else tail(xa_cmod_intern_sym(low, mod)))]
    elif f64p(qv):
        fs = f64_to_str(qv)
        return [maxs, al_wrap((w + 2)), (mod if al_num_eq(al_len(fs), 0) else tail(xa_cmod_intern_str(fs, mod)))]
    elif (pairp(qv) is None):
        raise RuntimeError(("Unsupported quoted literal value: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        return xa_init_preintern_qvec(tail(qv), slot, maxs, w, mod)
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        return xa_init_preintern_qmap(tail(qv), slot, maxs, w, mod)
    else:
        return xa_init_preintern_qlist(qv, slot, maxs, w, mod)

# Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
def xa_init_preintern_quotes(quos, slot, maxs, totw, wacc, mod):
    if (quos is None):
        return [maxs, totw, reverse(wacc), mod]
    else:
        ent = head(quos)
        r = xa_init_preintern_qval(tail(ent), slot, maxs, 0, mod)
        nmax = nth(0, r)
        qw = nth(1, r)
        nmod = nth(2, r)
        return xa_init_preintern_quotes(tail(quos), slot, nmax, al_wrap((totw + qw)), cons(cons(qw, ent), wacc), nmod)

# Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_str_buf(s, reg, qenv, acc):
    if al_num_eq(al_len(s), 0):
        return cons([16, reg, "rt_val_empty_str"], acc)
    else:
        lbl = xa_init_qenv_lbl("xstr_", (al_at(qenv, 1)).get(s), al_at(qenv, 3))
        return cons([11, reg, 2], cons([15, reg, lbl], acc))

# Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
def xa_init_qval_atom_p(qv):
    return (
        al_bool((qv is None)) or
        ((numberp(qv) and al_bool((not f64p(qv)))) or (stringp(qv) or symbolp(qv)))
    )

# Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_qmap_buf(pairs, slot, qenv, acc):
    a1 = xa_init_emit_qval_dst(pairs, 7, slot, qenv, acc)
    return cons([9, "rt_b_map_from_pairs"], a1)

# Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_qvec_loop_buf(elems, sl, slot1, qenv, acc):
    if (elems is None):
        return acc
    else:
        __th_1 = acc
        __th_2 = xa_init_emit_qval_dst(head(elems), 0, slot1, qenv, __th_1)
        __th_3 = cons([3, 5, xa_slot_off(sl), 0], __th_2)
        return xa_init_emit_qvec_loop_buf(tail(elems), al_wrap((sl - 1)), slot1, qenv, __th_3)

# Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator.
def xa_init_emit_qvec_buf(elems, slot, qenv, acc):
    n = xa_list_len(elems)
    if al_num_eq(n, 0):
        return cons([9, "rt_b_vec"], cons([4, 6, 0], cons([4, 7, 0], acc)))
    else:
        slot1 = al_wrap((slot + n))
        topsl = al_wrap((slot1 - 1))
        a1 = xa_init_emit_qvec_loop_buf(elems, topsl, slot1, qenv, acc)
        return cons([9, "rt_b_vec"], cons([14, 6, 5, xa_slot_off(topsl)], cons([4, 7, n], a1)))

# Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
# steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
def xa_init_emit_qlist_cons_buf(revs, toff, slot1, qenv, acc):
    if (revs is None):
        return acc
    else:
        el = head(revs)
        if al_truthy(xa_init_qval_atom_p(el)):
            __th_1 = acc
            __th_2 = cons([1, 6, 0], __th_1)
            __th_3 = xa_init_emit_qval_dst(el, 7, slot1, qenv, __th_2)
            __th_4 = cons([9, "rt_b_cons"], __th_3)
            return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
        else:
            a1 = cons([3, 5, toff, 0], acc)
            a2 = xa_init_emit_qval_dst(el, 7, slot1, qenv, a1)
            a3 = cons([9, "rt_b_cons"], cons([2, 6, 5, toff], a2))
            return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a3)

# Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
def xa_init_emit_qlist_buf(qv, slot, qenv, acc):
    sp = xa_qpair_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    toff = xa_slot_off(slot)
    slot1 = al_wrap((slot + 1))
    el0 = head(revs)
    if al_truthy(xa_init_qval_atom_p(el0)):
        __th_1 = acc
        __th_2 = xa_init_emit_qval_dst(tail_2, 6, slot1, qenv, __th_1)
        __th_3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, __th_2)
        __th_4 = cons([9, "rt_b_cons"], __th_3)
        return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
    else:
        a1 = xa_init_emit_qval_dst(tail_2, 0, slot1, qenv, acc)
        a2 = cons([3, 5, toff, 0], a1)
        a3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, a2)
        a4 = cons([9, "rt_b_cons"], cons([2, 6, 5, toff], a3))
        return xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a4)

# Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
def xa_init_emit_qval_dst(qv, dst, slot, qenv, acc):
    if (qv is None):
        return cons([4, dst, 7], acc)
    elif (numberp(qv) and (not f64p(qv))):
        if al_truthy(xa_fixnum_fits(qv)):
            return cons([4, dst, (qv * 8)], acc)
        else:
            lbl = xa_init_qenv_lbl("xbig_", (al_at(qenv, 2)).get(str(qv)), al_at(qenv, 3))
            return cons([16, dst, lbl], acc)
    elif stringp(qv):
        return xa_init_emit_str_buf(qv, dst, qenv, acc)
    elif symbolp(qv):
        low = string_downcase(str(qv))
        if al_equal(low, "t"):
            return cons([16, dst, "rt_val_t"], acc)
        else:
            lbl = xa_init_qenv_lbl("xsym_", (al_at(qenv, 0)).get(low), al_at(qenv, 3))
            return cons([16, dst, lbl], acc)
    elif f64p(qv):
        a1 = cons([9, "rt_b_f64"], xa_init_emit_str_buf(f64_to_str(qv), 7, qenv, acc))
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)
    elif (pairp(qv) is None):
        raise RuntimeError(("Unsupported quoted literal value: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        a1 = xa_init_emit_qvec_buf(tail(qv), slot, qenv, acc)
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        a1 = xa_init_emit_qmap_buf(tail(qv), slot, qenv, acc)
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)
    else:
        a1 = xa_init_emit_qlist_buf(qv, slot, qenv, acc)
        if al_num_eq(dst, 0):
            return a1
        else:
            return cons([1, dst, 0], a1)

# Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
def xa_init_emit_qval_buf(qv, slot, qenv, acc):
    return xa_init_emit_qval_dst(qv, 0, slot, qenv, acc)

# Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
def xa_init_par_quotes_loop(quos, slot, o2p, qenv, csst):
    if (quos is None):
        return csst
    else:
        ent = head(quos)
        qid = head(ent)
        qv = tail(ent)
        qlbl = xa_init_qenv_lbl("xq_", qid, al_at(qenv, 3))
        a1 = xa_init_emit_qval_dst(qv, 0, slot, qenv, None)
        a2 = cons([17, qlbl, 0], a1)
        ir = reverse(a2)
        nsst = xa_stream_add_fn_ir_norm(ir, head(csst), 0, nth(1, csst), nth(2, csst))
        return xa_init_par_quotes_loop(tail(quos), slot, o2p, qenv, nsst)

# `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
def xa_init_par_quote_chunk(task):
    quos = nth(0, task)
    slot = nth(1, task)
    o2p = nth(2, task)
    qenv = nth(3, task)
    csst = xa_init_par_quotes_loop(quos, slot, o2p, qenv, xa_stream_new(0, None))
    cpos = head(csst)
    packed = xa_par_pack_cacc(nth(2, csst), 0, None, None)
    return [cpos, nth(0, packed), nth(1, packed), nth(2, packed)]

# Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
def xa_init_split_wquos(wquos, remk, target, cur, curw, acc):
    if (wquos is None):
        return reverse((acc if (cur is None) else cons(reverse(cur), acc)))
    elif (remk <= 1):
        return xa_init_split_wquos(tail(wquos), 1, target, cons(tail(head(wquos)), cur), curw, acc)
    else:
        it = head(wquos)
        w = head(it)
        ent = tail(it)
        nw = al_wrap((curw + w))
        if ((not (cur is None)) and (nw >= target)):
            return xa_init_split_wquos(tail(wquos), al_wrap((remk - 1)), target, [ent], w, cons(reverse(cur), acc))
        else:
            return xa_init_split_wquos(tail(wquos), remk, target, cons(ent, cur), nw, acc)

# Build a vector of parallel quote-worker tasks from partitioned quote chunks.
def xa_init_mk_qtasks(chunks, slot, o2p, qenv, acc):
    if (chunks is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_init_mk_qtasks(tail(chunks), slot, o2p, qenv, cons([head(chunks), slot, o2p, qenv], acc))

# Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
def xa_init_merge_qchunks(res_vec, idx, n, vbase, pos, gtbl, acc):
    if (idx >= n):
        return [pos, gtbl, acc]
    else:
        ch = al_at(res_vec, idx)
        cpos = nth(0, ch)
        plen = nth(1, ch)
        pvec = nth(2, ch)
        rels = nth(3, ch)
        cvbase = al_wrap((vbase + pos))
        nacc = (acc if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc))
        return xa_init_merge_qchunks(res_vec, al_wrap((idx + 1)), n, vbase, al_wrap((pos + cpos)), gtbl, nacc)

# Compile pre-interned weighted quotes in parallel chunks and stream their packed byte chunks onto `sst`.
def xa_init_stream_par_quotes(wquos, totw, slot, o2p, mod, vbase, sst):
    nw = (8 if (totw >= 4000) else 4)
    target = (lambda t0: (1 if (t0 < 1) else t0))(al_wrap((al_wrap((totw + al_wrap((nw - 1)))) // nw)))
    chunks = xa_init_split_wquos(wquos, nw, target, None, 0, None)
    qenv = [xa_cmod_xcmsyms(mod), xa_cmod_xcmstrs(mod), xa_cmod_xcmbigs(mod), xa_cmod_xcmobjpfx(mod)]
    tasks = xa_init_mk_qtasks(chunks, slot, o2p, qenv, None)
    res_vec = pmap_vec(xa_init_par_quote_chunk, tasks)
    return xa_init_merge_qchunks(res_vec, 0, al_len(res_vec), vbase, head(sst), nth(1, sst), nth(2, sst))

# Emit startup code interning every module symbol literal via `rt_intern_buf` into its `xsym_*` global slot.
def xa_init_syms_loop(symord, mod):
    if (symord is None):
        return mod
    else:
        ent = head(symord)
        sid = head(ent)
        nm = tail(ent)
        slbl = xa_obj_sym("xsym_", sid, mod)
        nlbl = xa_obj_sym("xsymn_", sid, mod)
        return xa_emit(
            mod,
            lea_rip(7, nlbl),
            mov_ri(6, al_len(nm)),
            call("rt_intern_buf"),
            mov_ripr(slbl, 0),
            xa_init_syms_loop(tail(symord))
        )

# Emit startup code parsing every module bignum literal via `rt_cstr_to_num` into its `xbig_*` global slot.
def xa_init_bigs_loop(bigord, mod):
    if (bigord is None):
        return mod
    else:
        ent = head(bigord)
        bid = head(ent)
        dec = tail(ent)
        blbl = xa_obj_sym("xbig_", bid, mod)
        nlbl = xa_obj_sym("xbign_", bid, mod)
        return xa_emit(
            mod,
            lea_rip(7, nlbl),
            mov_ri(6, al_len(dec)),
            call("rt_cstr_to_num"),
            mov_ripr(blbl, 0),
            xa_init_bigs_loop(tail(bigord))
        )

# Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
# An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
def xa_init_build_qval(qv, ctx, mod):
    if (qv is None):
        return cons(ctx, xa_emit(mod, mov_ri(0, 7)))
    elif numberp(qv):
        return cons(ctx, xa_cg_int(qv, mod))
    elif stringp(qv):
        return cons(ctx, xa_cg_str(qv, mod))
    elif symbolp(qv):
        return cons(ctx, xa_cg_sym_lit(str(qv), mod))
    elif f64p(qv):
        return cons(ctx, xa_emit(xa_cg_str_into(f64_to_str(qv), 7, mod), call("rt_b_f64")))
    elif (pairp(qv) is None):
        raise RuntimeError(("Unsupported quoted literal value: " + format_sexp(qv)))
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_vec_lit")):
        return xa_init_build_qvec(tail(qv), ctx, mod)
    elif (symbolp(head(qv)) and al_equal(str(head(qv)), "__xa_map_lit")):
        return xa_init_build_qmap(tail(qv), ctx, mod)
    else:
        return xa_init_build_qlist_spine(qv, ctx, mod)

# Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
def xa_init_build_qmap(pairs, ctx, mod):
    saved = xa_fnctx_xfcslot(ctx)
    rr = xa_init_build_qval(pairs, ctx, mod)
    ctx1 = xa_ctx_restore_slot(saved, head(rr))
    m1 = xa_emit(tail(rr), mov_rr(7, 0), call("rt_b_map_from_pairs"))
    return cons(ctx1, m1)

# Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
def xa_init_build_qvec_loop(elems, sl, ctx, mod):
    if (elems is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_init_build_qval(head(elems), ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(rr))
        m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0))
        return xa_init_build_qvec_loop(tail(elems), (sl - 1), ctx1, m1)

# Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`.
def xa_init_build_qvec(elems, ctx, mod):
    if (xa_chk_plen(elems, 0) < 0):
        raise RuntimeError("Malformed vector literal: improper argument list")
    else:
        n = xa_list_len(elems)
        if al_equal(n, 0):
            return xa_init_build_qvec0_in(ctx, mod)
        else:
            saved = xa_fnctx_xfcslot(ctx)
            sp = xa_ctx_alloc_slots(n, ctx)
            base = head(sp)
            ctx1 = tail(sp)
            topsl = ((base + n) - 1)
            ev = xa_init_build_qvec_loop(elems, topsl, ctx1, mod)
            ctx2 = xa_ctx_restore_slot(saved, head(ev))
            return cons(
                ctx2,
                xa_emit(xa_emit(tail(ev), mov_ri(7, n)), lea_rm(6, 5, xa_slot_off(topsl)), call("rt_b_vec"))
            )

# Fast path emitting startup construction of an empty quoted vector `#()`.
def xa_init_build_qvec0_in(ctx, mod):
    return cons(ctx, xa_emit(mod, mov_ri(7, 0), mov_ri(6, 0), call("rt_b_vec")))

# Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
def xa_qpair_split(xs, acc):
    if (pairp(xs) is None):
        return cons(acc, xs)
    elif (symbolp(head(xs)) and
        (al_equal(str(head(xs)), "__xa_vec_lit") or al_equal(str(head(xs)), "__xa_map_lit"))):
        return cons(acc, xs)
    else:
        return xa_qpair_split(tail(xs), cons(head(xs), acc))

# Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
def xa_init_qlist_cons_loop(revs, stail, ctx, mod):
    if (revs is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        r1 = xa_init_build_qval(head(revs), ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(r1))
        m1 = xa_emit(tail(r1), mov_rr(7, 0))
        m2 = xa_emit(m1, mov_rm(6, 5, xa_slot_off(stail)))
        m3 = xa_emit(m2, call("rt_b_cons"))
        if (tail(revs) is None):
            return cons(ctx1, m3)
        else:
            m4 = xa_emit(m3, mov_mr(5, xa_slot_off(stail), 0))
            return xa_init_qlist_cons_loop(tail(revs), stail, ctx1, m4)

# Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
def xa_init_build_qlist_spine(qv, ctx, mod):
    sp = xa_qpair_split(qv, None)
    revs = head(sp)
    tail_2 = tail(sp)
    saved = xa_fnctx_xfcslot(ctx)
    slp = xa_ctx_alloc_slot(ctx)
    stail = head(slp)
    ctx1 = tail(slp)
    rt = xa_init_build_qval(tail_2, ctx1, mod)
    ctx2 = xa_ctx_restore_slot(xa_fnctx_xfcslot(ctx1), head(rt))
    m1 = xa_emit(tail(rt), mov_mr(5, xa_slot_off(stail), 0))
    rl = xa_init_qlist_cons_loop(revs, stail, ctx2, m1)
    return cons(xa_ctx_restore_slot(saved, head(rl)), tail(rl))

# Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
def xa_init_quotes_loop(quos, ctx, mod):
    if (quos is None):
        return cons(ctx, mod)
    else:
        ent = head(quos)
        qid = head(ent)
        qv = tail(ent)
        saved = xa_fnctx_xfcslot(ctx)
        rr = xa_init_build_qval(qv, ctx, mod)
        ctx1 = xa_ctx_restore_slot(saved, head(rr))
        qlbl = xa_obj_sym("xq_", qid, tail(rr))
        m1 = xa_emit(tail(rr), mov_ripr(qlbl, 0))
        return xa_init_quotes_loop(tail(quos), ctx1, m1)

# Emit startup code executing top-level expressions in source order (with sandbox fuel checks when sandboxed).
def xa_init_tops_loop(tops, ctx, mod):
    if (tops is None):
        return cons(ctx, mod)
    else:
        saved = xa_fnctx_xfcslot(ctx)
        m0 = xa_cg_emit_sandbox_fuel(mod)
        rr = xa_cg_expr(head(tops), None, ctx, m0)
        ctx1 = xa_ctx_restore_slot(saved, head(rr))
        return xa_init_tops_loop(tail(tops), ctx1, tail(rr))

# Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
def xa_emit_init_topcode(topcode, allowskip, mod, buf):
    if (topcode is None):
        return cons(buf, mod)
    elif (allowskip is None):
        return cons(xa_rev_prepend(topcode, buf), mod)
    else:
        lp = xa_cmod_label(".Lst", mod)
        skiplbl = head(lp)
        mod2 = tail(lp)
        b1 = cons([16, 0, "rt_opt_sbworker"], buf)
        b2 = cons([10, 0, 0], b1)
        b3 = cons([5, "ne", skiplbl], b2)
        b4 = xa_rev_prepend(topcode, b3)
        return cons(cons([0, skiplbl], b4), mod2)

# Compile module initialization under `initlbl`; for XAO units, split top-level exprs into `xa_top_<objid>` so the linker freezes all units' constants first.
def xa_compile_init_program_as(initlbl, mod):
    fres = xa_analyze_fn_body_with(None, xa_cmod_xcmtops(mod))
    boxed = head(fres)
    cset = nth(1, fres)
    mset = nth(2, fres)
    if (al_truthy(xa_cmod_xcmpure(mod)) and (al_bool((boxed is None)) is None)):
        raise RuntimeError("Pure mode forbids captured mutable cell")
    else:
        initregs = [3, 14, 15]
        ctx0 = make_xa_fnctx("", "", None, None, 0, 0, boxed, cset, None, mset, None, initregs, 0, None)
        savedcode = xa_cmod_xcmcode(mod)
        tmod0 = xa_cmod_upd(mod, _code, None, _cold, None)
        rtop = xa_init_tops_loop(xa_cmod_xcmtops(tmod0), ctx0, tmod0)
        ctx1 = head(rtop)
        tmod1 = tail(rtop)
        topcode = reverse(xa_cmod_xcmcode(tmod1))
        topcold = reverse(xa_cmod_xcmcold(tmod1))
        has_tlam = (al_equal(initlbl, "xa_init_program") and al_bool((not (xa_cmod_xcmlams(tmod1) is None))))
        tmod2 = xa_cmod_upd(
            tmod1,
            _code,
            (cons([0, "xa_bt_top_bar"], savedcode) if al_truthy(has_tlam) else savedcode),
            _cold,
            None
        )
        tmod2b = (xa_cmod_emit_data([0, "xa_bt_top_bar_mark"], tmod2) if al_truthy(has_tlam) else tmod2)
        tmod3 = xa_compile_lambdas_loop(tmod2b)
        savedcode2 = xa_cmod_xcmcode(tmod3)
        qmod0 = xa_cmod_upd(tmod3, _code, None)
        rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx1, qmod0)
        ctx2 = head(rq)
        qmod1 = tail(rq)
        quocode = reverse(xa_cmod_xcmcode(qmod1))
        smod0 = xa_cmod_upd(qmod1, _code, None)
        smod1 = xa_init_syms_loop(reverse(xa_cmod_xcmsymord(smod0)), smod0)
        smod2 = xa_init_bigs_loop(reverse(xa_cmod_xcmbigord(smod1)), smod1)
        symbigcode = reverse(xa_cmod_xcmcode(smod2))
        nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        split_xao = (
            al_bool((xa_cmod_sandbox_p(smod2) is None)) and
            al_bool((not al_equal(initlbl, "xa_init_program")))
        )
        buf = xa_asm(savedcode2, label(initlbl))
        buf_2 = xa_emit_sandbox_stackchk(smod2, nslots, buf)
        buf_3 = xa_rt_pro_with(nslots, 0, buf_2)
        buf_4 = xa_rev_prepend(symbigcode, buf_3)
        buf_5 = xa_rev_prepend(quocode, buf_4)
        if al_truthy(split_xao):
            buf1 = xa_rt_epi_onto(buf_5)
            if (topcode is None):
                return xa_cmod_upd(smod2, _code, buf1)
            else:
                toplbl = ("xa_top_" + xa_cmod_xcmobjpfx(smod2))
                buf2 = xa_rt_pro_with(nslots, 0, xa_asm(buf1, label(toplbl)))
                tpr = xa_emit_init_topcode(topcode, True, smod2, buf2)
                smod2b = tail(tpr)
                buf3 = xa_rev_prepend(topcold, xa_rt_epi_onto(head(tpr)))
                return xa_cmod_upd(smod2b, _code, buf3)
        else:
            buf1 = (
                xa_asm(buf_5, call("rt_freeze_const_globals"))
                if ((xa_cmod_sandbox_p(smod2) is None) and al_equal(initlbl, "xa_init_program"))
                else buf_5
            )
            tpr = xa_emit_init_topcode(topcode, al_bool((xa_cmod_sandbox_p(smod2) is None)), smod2, buf1)
            smod2b = tail(tpr)
            buf2 = xa_rev_prepend(topcold, xa_rt_epi_onto(head(tpr)))
            return xa_cmod_upd(smod2b, _code, buf2)

# Compile the standard standalone program entry initializer `xa_init_program`.
def xa_compile_init_program(mod):
    return xa_compile_init_program_as("xa_init_program", mod)

# Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
def xa_emit_data_globs(globord, mod, acc):
    if (globord is None):
        return acc
    else:
        raise RuntimeError(("Pure error: mutable globals are not supported: " + tail(head(globord))))

# Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
def xa_emit_data_bigslots(bigord, mod, acc):
    if (bigord is None):
        return acc
    else:
        bid = head(head(bigord))
        lbl = xa_obj_sym("xbig_", bid, mod)
        return xa_asm(acc, label(lbl), quad_data(0), xa_emit_data_bigslots(tail(bigord), mod))

# Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
def xa_emit_data_quoslots(quos, mod, acc):
    if (quos is None):
        return acc
    else:
        qid = head(head(quos))
        lbl = xa_obj_sym("xq_", qid, mod)
        return xa_asm(acc, label(lbl), quad_data(7), xa_emit_data_quoslots(tail(quos), mod))

# Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
def xa_emit_data_symslots(symord, mod, acc):
    if (symord is None):
        return acc
    else:
        ent = head(symord)
        sid = head(ent)
        slbl = xa_obj_sym("xsym_", sid, mod)
        return xa_asm(acc, label(slbl), quad_data(7), xa_emit_data_symslots(tail(symord), mod))

# Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
def xa_emit_data_symstrs(symord, mod, acc):
    if (symord is None):
        return acc
    else:
        ent = head(symord)
        sid = head(ent)
        nm = tail(ent)
        nlbl = xa_obj_sym("xsymn_", sid, mod)
        buf = xa_rt_data_cstr(nlbl, nm, acc)
        return xa_emit_data_symstrs(tail(symord), mod, buf)

# Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
def xa_emit_data_bigstrs(bigord, mod, acc):
    if (bigord is None):
        return acc
    else:
        ent = head(bigord)
        bid = head(ent)
        dec = tail(ent)
        nlbl = xa_obj_sym("xbign_", bid, mod)
        buf = xa_rt_data_cstr(nlbl, dec, acc)
        return xa_emit_data_bigstrs(tail(bigord), mod, buf)

# Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
def xa_emit_data_strs(strord, mod, acc):
    if (strord is None):
        return acc
    else:
        ent = head(strord)
        sid = head(ent)
        sval = tail(ent)
        slen = al_len(sval)
        rawlen = (17 + slen)
        pad8 = xa_align8_pad(rawlen)
        aligned = (rawlen + pad8)
        hshift = (aligned * 256)
        hdr = (hshift + 16)
        zpad = (1 + pad8)
        lbl = xa_obj_sym("xstr_", sid, mod)
        return xa_asm(
            acc,
            label(lbl),
            quad_data(hdr),
            quad_data(slen),
            ascii(sval),
            zero_bytes(zpad),
            xa_emit_data_strs(tail(strord), mod)
        )

# Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
def xa_emit_data_fnclos(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        flbl = xa_fn_lbl_of(fid, fname, mod)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        __th_1 = acc
        __th_2 = xa_rt_data_cstr(elbl, fname, __th_1)
        __th_3 = xa_rt_data_bclo(clbl, flbl, arity, __th_2)
        return xa_emit_data_fnclos(tail(names), mod, __th_3)

# Convert a list of exported function names into an AVL string set for O(log n) filtering.
def xa_build_name_set(names, tbl):
    if (names is None):
        return tbl
    else:
        return xa_build_name_set(tail(names), xa_sb_put(head(names), True, tbl))

# Filter the module's function order down to names present in the explicit `(export ...)` set.
def xa_filter_export_names(names, eset, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        if (al_bool((xa_sb_get(nm, eset) is None)) is None):
            return xa_filter_export_names(tail(names), eset, cons(nm, acc))
        else:
            return xa_filter_export_names(tail(names), eset, acc)

# Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
def xa_export_names_for(mod):
    exps = xa_cmod_xcmexports(mod)
    if (al_bool((exps is None)) is None):
        return xa_filter_export_names(xa_cmod_xcmfunord(mod), xa_build_name_set(exps, None), None)
    else:
        return xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)

# Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
def xa_jit_export_uniq_loop(names, utbl):
    if (names is None):
        return True
    else:
        uhit = xa_uq_utbl_get(head(names), utbl)
        if ((not (uhit is None)) and
            (not (tail(uhit) is None)) and
            al_truthy(xa_uq_any_nonnull_p(head(tail(uhit))))):
            raise RuntimeError(("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: " + (head(names) + " (host-provided arguments are shared; use def- for helpers that take unique parameters)")))
        else:
            return xa_jit_export_uniq_loop(tail(names), utbl)

# JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
# check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
# updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
# xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
def xa_check_jit_export_uniq(mod):
    _ok = xa_jit_export_uniq_loop(xa_export_names_for(mod), xa_cmod_utbl(mod))
    return mod

# Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
def xa_emit_data_exports_body(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        return xa_asm(
            acc,
            quad_label(elbl),
            quad_label(clbl),
            quad_data(arity),
            xa_emit_data_exports_body(tail(names), mod)
        )

# Emit the function exports table entries followed by the three-qword zero terminator.
def xa_emit_data_exports(names, mod, acc):
    return xa_emit_exports_term_onto(xa_emit_data_exports_body(names, mod, acc))

# Emit the three-qword zero terminator closing an exports or profiling table.
def xa_emit_exports_term_onto(acc):
    return xa_asm(acc, quad_data(0), quad_data(0), quad_data(0))

# Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
def xa_emit_exports_btbl_term_onto(acc):
    return xa_asm(acc, quad_data(0), quad_data(1112817986), quad_data(0))

# Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
def xa_parse_uint_until(s, i, n, end_ch, acc, got_p):
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if al_equal(c, end_ch):
            if al_truthy(got_p):
                return acc
            else:
                return None
        elif ((c >= 48) and (c <= 57)):
            return xa_parse_uint_until(s, al_wrap((i + 1)), n, end_ch, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))), True)
        else:
            return None

# Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
def xa_parse_lam_btbl_fid(lbl, objpfx):
    pl = al_len(objpfx)
    n = al_len(lbl)
    if ((n >= al_wrap((pl + 12))) and
        (al_num_eq(pl, 0) or al_truthy(string_eq_at(lbl, 0, objpfx))) and
        al_truthy(string_eq_at(lbl, pl, "xclo_lam_f"))):
        return xa_parse_uint_until(lbl, al_wrap((pl + 10)), n, 95, 0, None)
    else:
        return None

# Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
# plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
def xa_emit_data_lam_btbl_loop(items, mod, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(head(it), 0) and pairp(tail(it)) and stringp(nth(1, it))):
            clbl = nth(1, it)
            if al_equal(clbl, "xa_bt_top_bar_mark"):
                return xa_asm(
                    acc,
                    quad_data(1),
                    quad_data(0),
                    quad_label("xa_bt_top_bar"),
                    xa_emit_data_lam_btbl_loop(tail(items), mod)
                )
            else:
                fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod))
                if (fid is None):
                    return xa_emit_data_lam_btbl_loop(tail(items), mod, acc)
                else:
                    elbl = xa_obj_sym("xen_", fid, mod)
                    return xa_asm(
                        acc,
                        quad_label(elbl),
                        quad_label(clbl),
                        quad_data(0),
                        xa_emit_data_lam_btbl_loop(tail(items), mod)
                    )
        else:
            return xa_emit_data_lam_btbl_loop(tail(items), mod, acc)

# Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
def xa_emit_data_prof_loop(names, mod, acc):
    if (names is None):
        return xa_emit_exports_term_onto(acc)
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        elbl = xa_obj_sym("xen_", fid, mod)
        clbl = xa_cat3("xpc_", str(fid), "_c")
        tlbl = xa_cat3("xpc_", str(fid), "_t")
        return xa_asm(
            acc,
            quad_label(elbl),
            label(clbl),
            quad_data(0),
            label(tlbl),
            quad_data(0),
            xa_emit_data_prof_loop(tail(names), mod)
        )

# Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
def xa_emit_data_prof_table(mod, acc):
    b0 = xa_asm(acc, align8())
    b1 = xa_asm(b0, label("xa_prof_table"))
    if (xa_cmod_xcmprof(mod) is None):
        return xa_asm(b1, quad_data(0))
    else:
        return xa_emit_data_prof_loop(xa_cmod_xcmfunord(mod), mod, b1)

# Assemble the entire user `.data` IR section: GC-root global ranges, strings, jump tables, closures, exports, and prof table.
def xa_build_user_data(mod):
    d0 = xa_asm(None, label("xa_user_globals_start"))
    d1 = xa_asm(d0, label("xa_const_globals_start"))
    d2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod)), mod, d1)
    d3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod)), mod, d2)
    d4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod)), mod, d3)
    d4b = xa_asm(d4, label("xa_const_globals_end"))
    d4c = xa_asm(d4b, label("xa_mut_globals_start"))
    d4d = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod)), mod, d4c)
    d4e = xa_asm(d4d, label("xa_mut_globals_end"))
    d5 = xa_asm(d4e, label("xa_user_globals_end"))
    d6 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod)), mod, d5)
    d7 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod)), mod, d6)
    d8 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod)), mod, d7)
    d8b = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod)), d8)
    d9 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod), mod, d8b)
    d10 = xa_asm(d9, label("xa_exports_table"))
    expnames = xa_export_names_for(mod)
    __th_1 = d10
    __th_2 = xa_emit_data_exports_body(expnames, mod, __th_1)
    __th_3 = xa_emit_exports_btbl_term_onto(__th_2)
    __th_4 = xa_emit_data_exports_body(xa_cmod_xcmfunord(mod), mod, __th_3)
    __th_5 = xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(mod), mod, __th_4)
    __th_6 = xa_emit_exports_term_onto(__th_5)
    __th_7 = xa_emit_data_prof_table(mod, __th_6)
    return reverse(__th_7)

# Pre-emit and relax the shared runtime code and data prefix once at virtual base `0x400000` for fast repeated compiles.
def xa_rt_build_prefix():
    rtcode = reverse(xa_rt_emit_all_code_onto(None))
    rel = xa_relax_code_chunk(rtcode, 176, 4194304, None)
    rtend = head(rel)
    rttbl = nth(1, rel)
    rtrcode = nth(2, rel)
    rtdata = reverse(xa_rt_emit_all_data_onto(None))
    return [rtrcode, rtend, rttbl, rtdata]

# Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
def xa_peephole_for_mod(insts, mod):
    if al_truthy(xa_cmod_o2_p(mod)):
        return xa_peephole_o2(insts)
    else:
        return xa_peephole(insts)

# Exclude functions matched by `--trace` from the inline table so traced calls are never silently inlined away.
def xa_filter_untraced_names(names, tfn, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        if al_truthy(xa_trace_matches_p(tfn, nm)):
            return xa_filter_untraced_names(tail(names), tfn, acc)
        else:
            return xa_filter_untraced_names(tail(names), tfn, cons(nm, acc))

# Build the module's function-inlining table (`-O1` or `-O2`), excluding traced functions.
def xa_build_inline_tbl_mod(mod, o2):
    tfn = xa_cmod_trace_fn(mod)
    names = (
        xa_cmod_xcmfunord(mod)
        if ((tfn is None) or al_equal(al_len(tfn), 0))
        else xa_filter_untraced_names(xa_cmod_xcmfunord(mod), tfn, None)
    )
    if al_truthy(o2):
        return xa_build_inline_tbl_o2(names, xa_cmod_xcmfuns(mod), None)
    else:
        return xa_build_inline_tbl_loop(names, xa_cmod_xcmfuns(mod), None)

# Compile user S-expression forms into `(code-ir . data-ir)` without tree-shaking.
# !caps: (!jit !io !try)
def xa_build_user_ir(forms):
    return xa_build_user_ir_shk(forms, None)

# Full non-streaming frontend+codegen pipeline compiling user forms (with optional tree-shaking) into `(code-ir . data-ir)`.
# !caps: (!jit !io !try)
def xa_build_user_ir_shk(forms, shk):
    uforms = xa_expand_user_macros(forms)
    pforms = xa_prep_forms(uforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0 = (
        xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod1 = xa_scan_top_loop_pre(pforms, mod0)
    mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None)), shk)
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    inltbl = xa_build_inline_tbl_mod(mod1ty, None)
    mod1b = xa_cmod_upd(mod1ty, _inline, inltbl)
    mod2 = xa_compile_defuns_loop(xa_cmod_xcmfunord(mod1b), mod1b)
    mod3 = xa_compile_lambdas_loop(mod2)
    mod4 = xa_emit_stdlib_hooks_in(mod3)
    mod5 = xa_compile_init_program(mod4)
    optuser = xa_peephole_for_mod(reverse(xa_cmod_xcmcode(mod5)), mod5)
    udata = xa_build_user_data(mod5)
    return cons(optuser, udata)

# Combine user-compiled IR with the full runtime code and data IR into a standalone `(fullcode . fulldata)` pair.
# !caps: (!jit !io !try)
def xa_build_module_ir(forms):
    uir = xa_build_user_ir(forms)
    rtcode = xa_rt_emit_all_code_onto(None)
    fullcode = xa_rev_prepend(rtcode, head(uir))
    rtdata = xa_rt_emit_all_data_onto(None)
    fulldata = xa_rev_prepend(rtdata, tail(uir))
    return cons(fullcode, fulldata)

# Pre-stream the runtime code IR into a reusable streaming-assembler state paired with runtime data IR.
def xa_rt_stream_prefix():
    rtcode = reverse(xa_rt_emit_all_code_onto(None))
    sst0 = xa_stream_new(176, None)
    sst1 = xa_stream_add_ir(rtcode, 4194304, sst0)
    rtdata = reverse(xa_rt_emit_all_data_onto(None))
    return cons(sst1, rtdata)

# Peephole-optimize and feed the module's accumulated code IR into the streaming assembler, then clear the buffer.
def xa_stream_flush_mod(mod, vbase, sst):
    raw = xa_cmod_xcmcode(mod)
    if (raw is None):
        return cons(mod, sst)
    else:
        opt = xa_peephole_for_mod(reverse(raw), mod)
        nsst = xa_stream_add_ir(opt, vbase, sst)
        mod2 = xa_cmod_upd(mod, _code, None)
        return cons(mod2, nsst)

# Compile and stream all lifted lambda bodies (including nested ones) into the streaming assembler.
def xa_stream_compile_lambdas(mod, vbase, sst):
    lams = xa_cmod_xcmlams(mod)
    if (lams is None):
        return cons(mod, sst)
    else:
        mod0 = xa_cmod_upd(mod, _lams, None)
        pr = xa_stream_lam_batch(reverse(lams), mod0, vbase, sst)
        return xa_stream_compile_lambdas(head(pr), vbase, tail(pr))

# Compile and flush one batch of lifted lambda bodies into the streaming assembler.
def xa_stream_lam_batch(lams, mod, vbase, sst):
    if (lams is None):
        return cons(mod, sst)
    else:
        lr = head(lams)
        lid = head(lr)
        ps = nth(1, lr)
        body = nth(2, lr)
        fspecs = nth(3, lr)
        llbl = xa_obj_sym("xlam_", lid, mod)
        m0 = xa_cmod_upd(mod, _code, None)
        m1 = xa_compile_fn_common(llbl, "", ps, body, fspecs, True, m0)
        fl = xa_stream_flush_mod(m1, vbase, sst)
        return xa_stream_lam_batch(tail(lams), head(fl), vbase, tail(fl))

# Compile each top-level function and its nested lambdas one at a time, streaming bytes incrementally to bound memory.
def xa_stream_compile_defuns(names, mod, vbase, sst):
    if (names is None):
        return cons(mod, sst)
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        params = nth(2, frec)
        body = nth(3, frec)
        flbl = xa_fn_lbl_of(fid, fname, mod)
        m0 = xa_cmod_upd(mod, _code, None)
        tr = xa_maybe_trace_fn(fname, params, body, m0)
        m1 = xa_compile_fn_common(flbl, fname, head(tr), tail(tr), None, None, m0)
        fl = xa_stream_flush_mod(m1, vbase, sst)
        lm = xa_stream_compile_lambdas(head(fl), vbase, tail(fl))
        return xa_stream_compile_defuns(tail(names), head(lm), vbase, tail(lm))

# Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
def xa_take_drop(xs, k, acc):
    if ((k <= 0) or (xs is None)):
        return cons(reverse(acc), xs)
    else:
        return xa_take_drop(tail(xs), (k - 1), cons(head(xs), acc))

# Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
def xa_par_reset_code(mod):
    return cons(None, tail(mod))

# Clear the pending lambda list in `cmod` slot 5 during parallel chunk compilation.
def xa_par_clear_lams(mod):
    v = tail(tail(tail(mod)))
    return xa_cmod_with_v(mod, map_put(v, 5, None))

# Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
def xa_par_collect_str_defs(insts, tbl, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        if al_num_eq(head(ins), 0):
            lbl = nth(1, ins)
            if stringp(lbl):
                addr = xa_sb_get_val(lbl, tbl)
                if (addr is None):
                    return xa_par_collect_str_defs(tail(insts), tbl, acc)
                else:
                    return xa_par_collect_str_defs(tail(insts), tbl, cons(cons(lbl, addr), acc))
            else:
                return xa_par_collect_str_defs(tail(insts), tbl, acc)
        else:
            return xa_par_collect_str_defs(tail(insts), tbl, acc)

# Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
def xa_par_stream_fn(insts, sst, sdefs):
    pos = head(sst)
    gtbl = nth(1, sst)
    acc = nth(2, sst)
    p1 = xa_stream_pass1_align_fn(insts, pos, 0, None, 0)
    if (p1 is None):
        out = xa_stream_add_fn_ir(insts, 0, sst)
        return cons(out, xa_par_collect_str_defs(insts, nth(1, out), sdefs))
    else:
        nlbls = nth(3, p1)
        if al_num_eq(nlbls, 0):
            return cons([head(p1), gtbl, xa_stream_fn_pass2_loop(insts, pos, gtbl, None, None, acc)], sdefs)
        else:
            evts = reverse(nth(2, p1))
            usemap = al_bool((nlbls > 8))
            ltbl = ({} if al_truthy(usemap) else None)
            lay = (
                (
                    lambda tbla:
                        (
                            lambda rel:
                                cons(al_wrap((head(rel) + nth(1, p1))), tail(rel))
                        )(xa_relax_fn_events(evts, pos, 0, tbla, usemap, gtbl, ltbl, None))
                )((xa_build_tbla_map(evts, {}) if al_truthy(usemap) else xa_build_tbla_alist(evts, None)))
                if al_truthy(nth(4, p1))
                else (
                    lambda tp:
                        [head(p1), head(tp), tail(tp), None]
                )(xa_apply_evts_nobr(evts, 0, usemap, gtbl, ltbl))
            )
            g1 = nth(1, lay)
            a1 = xa_stream_fn_pass2_loop(insts, pos, g1, nth(2, lay), nth(3, lay), acc)
            return cons([head(lay), g1, a1], xa_par_add_event_defs(evts, g1, sdefs))

# Export only named labels, in reverse definition order matching the worker's original IR walk.
def xa_par_add_event_defs(evts, tbl, acc):
    if (evts is None):
        return acc
    else:
        ev = head(evts)
        if (pairp(ev) and al_num_eq((head(ev) & 63), 0)):
            lbl = tail(tail(ev))
            if stringp(lbl):
                return xa_par_add_event_defs(tail(evts), tbl, cons(cons(lbl, tbl.get(lbl)), acc))
            else:
                return xa_par_add_event_defs(tail(evts), tbl, acc)
        else:
            return xa_par_add_event_defs(tail(evts), tbl, acc)

# Peephole-optimize and assemble one function into a parallel worker's chunk stream, recording exported string label offsets.
def xa_par_flush_ir(mod, sst, sdefs):
    raw = xa_cmod_xcmcode(mod)
    if (raw is None):
        return [mod, sst, sdefs]
    else:
        opt = xa_peephole_for_mod(reverse(raw), mod)
        out = xa_par_stream_fn(opt, sst, sdefs)
        return [xa_par_reset_code(mod), head(out), tail(out)]

# Compile and flush a batch of lifted lambdas inside a parallel chunk worker.
def xa_par_lam_batch(lams, mod, sst, sdefs):
    if (lams is None):
        return [mod, sst, sdefs]
    else:
        lr = head(lams)
        lid = head(lr)
        ps = nth(1, lr)
        body = nth(2, lr)
        fspecs = nth(3, lr)
        llbl = xa_obj_sym("xlam_", lid, mod)
        m0 = xa_par_reset_code(mod)
        m1 = xa_compile_fn_common(llbl, "", ps, body, fspecs, True, m0)
        fl = xa_par_flush_ir(m1, sst, sdefs)
        return xa_par_lam_batch(tail(lams), head(fl), nth(1, fl), nth(2, fl))

# Drain and compile all lifted lambdas generated inside a parallel chunk worker.
def xa_par_compile_lambdas(mod, sst, sdefs):
    lams = xa_cmod_xcmlams(mod)
    if (lams is None):
        return [mod, sst, sdefs]
    else:
        mod0 = xa_par_clear_lams(mod)
        pr = xa_par_lam_batch(reverse(lams), mod0, sst, sdefs)
        return xa_par_compile_lambdas(head(pr), nth(1, pr), nth(2, pr))

# Compile a worker's assigned slice of top-level functions and their lambdas into a relocatable chunk byte stream.
def xa_par_compile_defuns_loop(names, mod, sst, sdefs):
    if (names is None):
        return [mod, sst, sdefs]
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        params = nth(2, frec)
        body = nth(3, frec)
        flbl = xa_fn_lbl_of(fid, fname, mod)
        m0 = xa_par_reset_code(mod)
        tr = xa_maybe_trace_fn(fname, params, body, m0)
        m1 = xa_compile_fn_common(flbl, fname, head(tr), tail(tr), None, None, m0)
        fl = xa_par_flush_ir(m1, sst, sdefs)
        lm = xa_par_compile_lambdas(head(fl), nth(1, fl), nth(2, fl))
        return xa_par_compile_defuns_loop(tail(names), head(lm), nth(1, lm), nth(2, lm))

# Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
def xa_par_pack_cacc(cacc, rev_idx, pk_fwd, rels_fwd):
    if (cacc is None):
        return [rev_idx, list(pk_fwd), rels_fwd]
    else:
        el = head(cacc)
        if pairp(el):
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
        else:
            return xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(el, pk_fwd), rels_fwd)

# Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
def xa_push_nops(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_push_nops(al_wrap((n - 1)), cons(xa_pk1(144), acc))

# Parallel worker entry point compiling one slice of defuns into packed code bytes, relocations, label offsets, and interned tables.
def xa_par_compile_chunk(task):
    base_id = head(task)
    chunk_names = nth(1, task)
    mod1b = nth(2, task)
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    res = xa_par_compile_defuns_loop(chunk_names, m0, xa_stream_new(0, None), None)
    mf = head(res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]

# Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
def xa_par_shift_defs(sdefs, chunk_vbase, gtbl):
    if (sdefs is None):
        return gtbl
    else:
        d = head(sdefs)
        return xa_par_shift_defs(tail(sdefs), chunk_vbase, xa_lbl_put(head(d), al_wrap((chunk_vbase + tail(d))), gtbl))

# Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
def xa_par_unpack_pvec(pvec, idx, plen, last, rels, chunk_vbase, acc):
    if (idx >= plen):
        return acc
    elif ((not (rels is None)) and al_num_eq(idx, al_wrap((last - head(head(rels)))))):
        el = tail(head(rels))
        ref = cons(head(el), al_wrap((chunk_vbase + tail(el))))
        return xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, tail(rels), chunk_vbase, cons(ref, acc))
    else:
        return xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, rels, chunk_vbase, cons(al_vec_ref(pvec, idx), acc))

# Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
def xa_par_merge_intern_map(ord, tbl):
    if (ord is None):
        return tbl
    else:
        it = head(ord)
        if (xa_sb_get(tail(it), tbl) is None):
            return xa_par_merge_intern_map(tail(ord), xa_sb_put(tail(it), head(it), tbl))
        else:
            return xa_par_merge_intern_map(tail(ord), tbl)

# Push all elements of a vector onto the pre-interning traversal stack.
def xa_par_push_vec(v, idx, acc):
    if (idx < 0):
        return acc
    else:
        return xa_par_push_vec(v, (idx - 1), cons(al_at(v, idx), acc))

# Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
def xa_par_preintern_case_key(k, mod):
    if (k is None):
        return mod
    elif stringp(k):
        return tail(xa_cmod_intern_str(k, mod))
    elif numberp(k):
        if al_truthy(xa_fixnum_fits(k)):
            return mod
        else:
            return tail(xa_cmod_intern_big(str(k), mod))
    elif symbolp(k):
        low = string_downcase(str(k))
        if (al_eq(k, True) or
            al_equal(low, "else") or
            al_equal(low, "otherwise") or
            al_equal(low, "default")):
            return mod
        else:
            return tail(xa_cmod_intern_sym(low, mod))
    else:
        return mod

# Pre-intern a list of `case` datums before parallel compilation.
def xa_par_preintern_case_keys(ks, mod):
    if (pairp(ks) is None):
        return mod
    else:
        return xa_par_preintern_case_keys(tail(ks), xa_par_preintern_case_key(head(ks), mod))

# Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
def xa_par_preintern_case_cls(cls, mod, stk):
    if (pairp(cls) is None):
        return cons(mod, stk)
    else:
        cl = head(cls)
        if pairp(cl):
            kh = head(cl)
            m1 = (xa_par_preintern_case_keys(kh, mod) if pairp(kh) else xa_par_preintern_case_key(kh, mod))
            return xa_par_preintern_case_cls(tail(cls), m1, cons(tail(cl), stk))
        else:
            return xa_par_preintern_case_cls(tail(cls), mod, stk)

# Read a pair head only when its length could match a special literal form.
def xa_par_preintern_head(hd):
    if symbolp(hd):
        s = str(hd)
        n = al_len(s)
        if (al_num_eq(n, 4) or al_num_eq(n, 5)):
            return string_downcase(s)
        else:
            return ""
    else:
        return ""

# Pre-intern one node; descend into its left child without consing it onto the traversal stack.
def xa_par_preintern_node(cur, rem, mod):
    if stringp(cur):
        return xa_par_preintern_loop(rem, tail(xa_cmod_intern_str(cur, mod)))
    elif numberp(cur):
        if al_truthy(xa_fixnum_fits(cur)):
            return xa_par_preintern_loop(rem, mod)
        else:
            return xa_par_preintern_loop(rem, tail(xa_cmod_intern_big(str(cur), mod)))
    elif pairp(cur):
        hd = head(cur)
        tl = tail(cur)
        name = xa_par_preintern_head(hd)
        if al_equal(name, "quote"):
            return xa_par_preintern_loop(rem, (
                (
                    lambda qv:
                        (tail(xa_cmod_intern_str(qv, mod)) if stringp(qv) else ((mod if al_truthy(xa_fixnum_fits(qv)) else tail(xa_cmod_intern_big(str(qv), mod))) if numberp(qv) else (tail(xa_cmod_intern_sym(str(qv), mod)) if (symbolp(qv) and (not (qv is None)) and (not al_eq(qv, True))) else mod)))
                )(head(tl))
                if pairp(tl)
                else mod
            ))
        elif (al_equal(name, "case") and pairp(tl)):
            pr = xa_par_preintern_case_cls(tail(tl), mod, cons(head(tl), rem))
            return xa_par_preintern_loop(tail(pr), head(pr))
        elif symbolp(hd):
            return xa_par_preintern_node(tl, rem, mod)
        else:
            return xa_par_preintern_node(hd, cons(tl, rem), mod)
    elif vecp(cur):
        return xa_par_preintern_loop(xa_par_push_vec(cur, (al_len(cur) - 1), rem), mod)
    else:
        return xa_par_preintern_loop(rem, mod)

# Visit literals in source order so parallel workers share the same pre-assigned IDs.
def xa_par_preintern_loop(stk, mod):
    if (stk is None):
        return mod
    else:
        return xa_par_preintern_node(head(stk), tail(stk), mod)

# Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
def xa_par_preintern_defuns(names, mod):
    if (names is None):
        return mod
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        tr = xa_maybe_trace_fn(fname, nth(2, frec), nth(3, frec), mod)
        return xa_par_preintern_defuns(tail(names), xa_par_preintern_loop([tail(tr)], mod))

# Merge 4 parallel worker chunk outputs (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
def xa_par_merge_chunks_opts(res_vec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, keep_vec_p):
    if (idx >= al_len(res_vec)):
        mod2 = xa_cmod_upd(
            mod1b,
            _code,
            None,
            _cold,
            cold,
            _id,
            (xa_cmod_xcmid(mod1b) + ((al_len(res_vec) + 1) * 10000000)),
            _lams,
            None,
            _syms,
            syms,
            _symord,
            symord,
            _strs,
            strs,
            _strord,
            strord,
            _bigs,
            bigs,
            _bigord,
            bigord,
            _quos,
            quos,
            _data,
            data
        )
        return cons(mod2, [pos, gtbl, acc])
    else:
        cres = al_at(res_vec, idx)
        cpos = nth(0, cres)
        plen = nth(1, cres)
        pvec = nth(2, cres)
        rels = nth(3, cres)
        sdefs = nth(4, cres)
        cvbase = al_wrap((vbase + pos))
        gtbl1 = xa_par_shift_defs(sdefs, cvbase, gtbl)
        acc1 = (
            (acc if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc))
            if al_truthy(keep_vec_p)
            else xa_par_unpack_pvec(pvec, 0, plen, al_wrap((plen - 1)), rels, cvbase, acc)
        )
        cold1 = xa_append_fast(nth(5, cres), cold)
        csyms = nth(6, cres)
        cstrs = nth(7, cres)
        cbigs = nth(8, cres)
        syms1 = xa_par_merge_intern_map(csyms, syms)
        symord1 = xa_append_fast(csyms, symord)
        strs1 = xa_par_merge_intern_map(cstrs, strs)
        strord1 = xa_append_fast(cstrs, strord)
        bigs1 = xa_par_merge_intern_map(cbigs, bigs)
        bigord1 = xa_append_fast(cbigs, bigord)
        quos1 = xa_append_fast(nth(9, cres), quos)
        data1 = xa_append_fast(nth(10, cres), data)
        return xa_par_merge_chunks_opts(res_vec, (idx + 1), mod1b, vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)

# Merge parallel worker chunks unpacking each chunk's `i64-vec` directly into the streaming code accumulator.
def xa_par_merge_chunks(res_vec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data):
    return xa_par_merge_chunks_opts(res_vec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, None)

# Partition top-level function names into `nw` contiguous parallel codegen tasks with disjoint label ID ranges.
def xa_par_mk_defun_tasks(names, idx, nw, q, r, id0, mod1p, acc):
    if (idx >= nw):
        return xa_air_list_to_vec(reverse(acc))
    else:
        sz = al_wrap((q + (1 if (idx < r) else 0)))
        sp = xa_take_drop(names, sz, None)
        base_id = (id0 + ((idx + 1) * 10000000))
        return xa_par_mk_defun_tasks(tail(sp), al_wrap((idx + 1)), nw, q, r, id0, mod1p, cons([base_id, head(sp), mod1p], acc))

# Compile top-level functions via parallel `pmap-vec` workers (16-way work-stealing for >=640 defs, 8-way for >=320, 4-way for >=160) when non-sandbox, else stream sequentially.
def xa_par_compile_defuns(names, mod1b, vbase, sst0):
    n_defuns = xa_list_len(names)
    if ((n_defuns >= 160) and (xa_cmod_sandbox_p(mod1b) is None)):
        mod1p = xa_par_preintern_defuns(names, mod1b)
        nw = (16 if (n_defuns >= 640) else (8 if (n_defuns >= 320) else 4))
        q = al_wrap((n_defuns // nw))
        r = (n_defuns % nw)
        tasks = xa_par_mk_defun_tasks(names, 0, nw, q, r, xa_cmod_xcmid(mod1p), mod1p, None)
        res_vec = pmap_vec(xa_par_compile_chunk, tasks)
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        return xa_par_merge_chunks_opts(res_vec, 0, mod1p, vbase, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(mod1p), xa_cmod_xcmsyms(mod1p), xa_cmod_xcmsymord(mod1p), xa_cmod_xcmstrs(mod1p), xa_cmod_xcmstrord(mod1p), xa_cmod_xcmbigs(mod1p), xa_cmod_xcmbigord(mod1p), xa_cmod_xcmquos(mod1p), xa_cmod_xcmdata(mod1p), True)
    else:
        return xa_stream_compile_defuns(names, mod1b, vbase, sst0)

# Emit startup code setting `rt_flag_pure_binary = 1` in standalone `--pure` ELF binaries.
def xa_emit_pure_flag(initlbl, vbase, mod, acc):
    if (al_truthy(xa_cmod_xcmpure(mod)) and
        (xa_cmod_sandbox_p(mod) is None) and
        al_equal(initlbl, "xa_init_program") and
        al_equal(vbase, 4194304)):
        return xa_asm(acc, mov_ri(0, 1), mov_ripr("rt_flag_pure_binary", 0))
    else:
        return acc

# Install the compiled `xa-std-sort-keys` function pointer into the sandbox TLS hook slot at sandbox unit initialization.
def xa_emit_sb_sort_hook(mod, acc):
    if (xa_cmod_sandbox_p(mod) is None):
        return acc
    else:
        hit = xa_sb_get("xa-std-sort-keys", xa_cmod_xcmfuns(mod))
        if (hit is None):
            return acc
        else:
            flbl = xa_fn_lbl_of(head(tail(hit)), "xa-std-sort-keys", mod)
            return xa_asm(acc, lea_rip(0, flbl), mov_gsr(xa_rt_tls_sortkeys_off(), 0))

# Compile and stream the module init routine (`initlbl`) along with its lambdas, quotes, symbols, bignums, and top-level forms.
def xa_stream_compile_init_as(initlbl, mod, vbase, sst):
    fres = xa_analyze_fn_body_with(None, xa_cmod_xcmtops(mod))
    boxed = head(fres)
    cset = nth(1, fres)
    mset = nth(2, fres)
    if (al_truthy(xa_cmod_xcmpure(mod)) and (al_bool((boxed is None)) is None)):
        raise RuntimeError("Pure mode forbids captured mutable cell")
    else:
        initregs = [3, 14, 15]
        ctx0 = make_xa_fnctx("", "", None, None, 0, 0, boxed, cset, None, mset, None, initregs, 0, None)
        tmod0 = xa_cmod_upd(mod, _code, None, _cold, None)
        rtop = xa_init_tops_loop(xa_cmod_xcmtops(tmod0), ctx0, tmod0)
        ctx1 = head(rtop)
        tmod1 = tail(rtop)
        topcode = reverse(xa_cmod_xcmcode(tmod1))
        topcold = reverse(xa_cmod_xcmcold(tmod1))
        tmod2 = xa_cmod_upd(tmod1, _code, None, _cold, None)
        has_tlam = (al_equal(initlbl, "xa_init_program") and al_bool((not (xa_cmod_xcmlams(tmod2) is None))))
        sst0b = (xa_stream_add_ir([[0, "xa_bt_top_bar"]], vbase, sst) if al_truthy(has_tlam) else sst)
        tmod2b = (xa_cmod_emit_data([0, "xa_bt_top_bar_mark"], tmod2) if al_truthy(has_tlam) else tmod2)
        lpr = xa_stream_compile_lambdas(tmod2b, vbase, sst0b)
        tmod3 = head(lpr)
        sst1 = tail(lpr)
        qmod0 = xa_cmod_upd(tmod3, _code, None)
        rquos = reverse(xa_cmod_xcmquos(qmod0))
        allowskip = (
            al_bool((xa_cmod_sandbox_p(qmod0) is None)) and
            (al_equal(initlbl, "xa_init_program") and al_equal(vbase, 4194304))
        )
        if ((xa_cmod_sandbox_p(qmod0) is None) and al_equal(vbase, 4194304) and (xa_list_len(rquos) >= 16)):
            pi = xa_init_preintern_quotes(rquos, xa_fnctx_xfcslot(ctx1), xa_fnctx_xfcmaxslot(ctx1), 0, None, qmod0)
            maxs = nth(0, pi)
            totw = nth(1, pi)
            wquos = nth(2, pi)
            smod2 = nth(3, pi)
            nslots0 = (3 + maxs)
            nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
            objpfx = xa_cmod_xcmobjpfx(smod2)
            pbuf0 = xa_asm(None, label(initlbl))
            pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0)
            pbuf2 = xa_emit_sb_sort_hook(smod2, xa_emit_pure_flag(initlbl, vbase, smod2, pbuf1))
            pbuf3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, pbuf2)
            pbuf4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf3)
            sst2 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf4), smod2), vbase, sst1)
            sst3 = xa_init_stream_par_quotes(wquos, totw, xa_fnctx_xfcslot(ctx1), xa_cmod_o2_p(smod2), smod2, vbase, sst2)
            fbuf = (xa_asm(None, call("rt_freeze_const_globals")) if al_truthy(allowskip) else None)
            tpr = xa_emit_init_topcode(topcode, allowskip, smod2, fbuf)
            smod2b = tail(tpr)
            tbuf = xa_rev_prepend(topcold, xa_rt_epi_onto(head(tpr)))
            sst4 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), vbase, sst3)
            smod3 = xa_cmod_upd(smod2b, _code, None)
            return cons(smod3, sst4)
        else:
            rq = xa_init_quotes_loop(rquos, ctx1, qmod0)
            ctx2 = head(rq)
            qmod1 = tail(rq)
            quocode = reverse(xa_cmod_xcmcode(qmod1))
            smod2 = xa_cmod_upd(qmod1, _code, None)
            objpfx = xa_cmod_xcmobjpfx(smod2)
            nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
            nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
            buf = xa_asm(None, label(initlbl))
            buf_2 = xa_emit_sandbox_stackchk(smod2, nslots, buf)
            buf_3 = xa_rt_pro_with(nslots, 0, buf_2)
            buf_4 = xa_emit_sb_sort_hook(smod2, xa_emit_pure_flag(initlbl, vbase, smod2, buf_3))
            buf_5 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_4)
            buf_6 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_5)
            buf_7 = xa_rev_prepend(quocode, buf_6)
            buf_8 = (xa_asm(buf_7, call("rt_freeze_const_globals")) if al_truthy(allowskip) else buf_7)
            tpr = xa_emit_init_topcode(topcode, allowskip, smod2, buf_8)
            smod2b = tail(tpr)
            buf_9 = xa_rt_epi_onto(head(tpr))
            buf_10 = xa_rev_prepend(topcold, buf_9)
            opt = xa_peephole_for_mod(reverse(buf_10), smod2b)
            sst2 = xa_stream_add_ir(opt, vbase, sst1)
            smod3 = xa_cmod_upd(smod2b, _code, None)
            return cons(smod3, sst2)

# Expand user macros and compile forms into a streaming ELF/JIT image with full option flags (`pfx`, `shk`, `prof`, `pure`, `o2`, `cflags`).
# !caps: (!jit !io !try)
def xa_compile_stream_opts3(forms, pfx, shk, prof, pure, o2, cflags):
    cf = xa_cflags_with_tc(cflags, al_or(xa_nth_safe(6, cflags), lambda: xa_cli_no_typecheck_p()), al_or(xa_nth_safe(8, cflags), lambda: xa_cli_strict_types_p()))
    return xa_compile_stream_opts3_core(xa_expand_user_macros(forms), pfx, shk, prof, pure, o2, cf)

# Compile pre-macro-expanded forms into a streaming ELF/JIT image with full option flags.
def xa_compile_stream_opts3_pre(forms, pfx, shk, prof, pure, o2, cflags):
    return xa_compile_stream_opts3_core(forms, pfx, shk, prof, pure, o2, cflags)

# Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
# reusing precomputed `mres-tbl` entries during fixparam inference.
def xa_o2_precheck_types_with(mod, mres_tbl):
    if (al_truthy(xa_cmod_no_typecheck_p(mod)) or al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(mod)))):
        return None
    else:
        return xa_infer_types_mod_opts(xa_infer_fixparams_with(mod, mres_tbl), True, None)

# Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away.
def xa_o2_precheck_types(mod):
    return xa_o2_precheck_types_with(mod, None)

# Transfer precomputed fixparams and inferred types from `prety` onto an unchanged `-O2` module and attach `$f64` ABI.
def xa_o2_reuse_prety(mod1t, prety):
    v = tail(tail(tail(mod1t)))
    mod1f = xa_cmod_with_v(mod1t, map_put(v, 17, xa_cmod_xcmfixparams(prety)))
    mod1ty = xa_cmod_set_typtbl(mod1f, xa_cmod_typtbl(prety))
    return xa_o2_attach_f64abi(mod1ty)

# Core streaming compilation pipeline: scan, uniqueness/caps/shake, `-O2` transforms, type/fixnum inference,
# parallel codegen, and ELF finish (optionally allowing host stash ops in trusted evaluator builds).
def xa_compile_stream_opts3_core_opts(forms, pfx, shk, prof, pure, o2, cflags, allow_stash):
    pforms = xa_prep_forms_opts(forms, True, allow_stash)
    mod0a = xa_cmod_new()
    xcmo2 = ([o2, None, None, cflags] if (al_truthy(o2) or (not (cflags is None))) else None)
    mod0 = xa_cmod_upd(mod0a, _prof, prof, _pure, True, _o2, xcmo2)
    mod1 = xa_scan_top_loop_pre(pforms, mod0)
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, al_bool((shk is None))))
    mod1s = xa_shake_mod(mod1u, shk)
    mod1c = xa_check_caps_mod(
        (
            mod1s
            if ((shk is None) or (xa_cmod_caps(mod1s) is None))
            else xa_check_fn_caps_mod(mod1s, True)
        )
    )
    mres0 = (
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
        if al_truthy(o2)
        else None
    )
    prety = (xa_o2_precheck_types_with(mod1c, mres0) if al_truthy(o2) else None)
    mod1pre = (xa_o2_precheck_mod_with(mod1c, mres0) if al_truthy(o2) else mod1c)
    tr = (
        xa_o2_transform_mod_mres_opts(mod1pre, mres0, al_bool((not (prety is None))))
        if al_truthy(o2)
        else [mod1pre, True, None]
    )
    mod1t = nth(0, tr)
    rwchg = nth(1, tr)
    mres1 = nth(2, tr)
    mod1ty = (
        xa_o2_reuse_prety(mod1t, prety)
        if (al_truthy(o2) and (not (prety is None)) and (rwchg is None))
        else xa_infer_types_mod_opts(xa_infer_fixparams_with(mod1t, mres1), al_bool((prety is None)), True)
    )
    inltbl = xa_build_inline_tbl_mod(mod1ty, o2)
    mod1b = xa_cmod_upd(mod1ty, _inline, inltbl)
    sst0 = head(pfx)
    rtdata = tail(pfx)
    dpr = xa_par_compile_defuns(xa_cmod_xcmfunord(mod1b), xa_trace_cache_retcounts(mod1b), 4194304, sst0)
    mod2 = head(dpr)
    sst1 = tail(dpr)
    mod2c = xa_cmod_upd(mod2, _code, None)
    hmod = xa_emit_stdlib_hooks_in(mod2c)
    hpr = xa_stream_flush_mod(hmod, 4194304, sst1)
    ipr = xa_stream_compile_init_as("xa_init_program", head(hpr), 4194304, tail(hpr))
    modf = head(ipr)
    sstf = tail(ipr)
    udata = xa_build_user_data(modf)
    return xa_stream_finish_elf(sstf, rtdata, udata, 180224)

# Compile forms into a streaming ELF image with optional shaking, profiling, purity, and `-O2` (no extra `cflags`).
# !caps: (!jit !io !try)
def xa_compile_stream_opts2(forms, pfx, shk, prof, pure, o2):
    return xa_compile_stream_opts3(forms, pfx, shk, prof, pure, o2, None)

# Compile forms into a streaming ELF image at `-O1` with shaking, profiling, and purity options.
# !caps: (!jit !io !try)
def xa_compile_stream_opts(forms, pfx, shk, prof, pure):
    return xa_compile_stream_opts2(forms, pfx, shk, prof, pure, None)

# Compile forms into a pure streaming ELF image at `-O1` using a pre-built runtime stream prefix.
# !caps: (!jit !io !try)
def xa_compile_stream_core(forms, pfx, shk, prof):
    return xa_compile_stream_opts(forms, pfx, shk, prof, True)

# Compile forms at `-O1` without shaking or profiling against a pre-built runtime stream prefix.
# !caps: (!jit !io !try)
def xa_stream_compile_pfx(forms, pfx):
    return xa_compile_stream_core(forms, pfx, None, None)

# Compile forms into GNU assembler (`.s`) text using the non-streaming full module IR builder.
# !caps: (!jit !io !try)
def xa_compile_to_gas(forms):
    ir = xa_build_module_ir(forms)
    code = head(ir)
    data = tail(ir)
    return xa_emit_gas(code, data, 180224)

# Compile forms into a hex-encoded ELF64 binary string via the non-streaming module IR path.
# !caps: (!jit !io !try)
def xa_compile_to_elf_res(forms):
    ir = xa_build_module_ir(forms)
    code = head(ir)
    data = tail(ir)
    return xa_emit_elf_hex(code, data, 180224)

# Core streaming compilation pipeline for normal user code (strict internal-op checks).
def xa_compile_stream_opts3_core(forms, pfx, shk, prof, pure, o2, cflags):
    return xa_compile_stream_opts3_core_opts(forms, pfx, shk, prof, pure, o2, cflags, None)

# Compile forms at `-O1` into a packed `(size . byte-chunks)` ELF64 image with a fresh runtime stream prefix.
# !caps: (!jit !io !try)
def xa_compile_to_elf_packed(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_core(forms, pfx, None, None)

# Compile trusted `tools/xa_eval_ext.aln` into a packed ELF64 image with host `TLS[65480]` stash ops enabled.
# !caps: (!jit !io !try)
def xa_compile_to_elf_eval(forms):
    pfx = xa_rt_stream_prefix()
    cf = xa_cflags_with_tc(None, xa_cli_no_typecheck_p(), xa_cli_strict_types_p())
    return xa_compile_stream_opts3_core_opts(xa_expand_user_macros_opts(forms, True), pfx, None, None, None, None, cf, True)

# Compile forms at `-O1` with tree-shaking enabled into a packed ELF64 image.
# !caps: (!jit !io !try)
def xa_compile_to_elf_shaken(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_core(forms, pfx, True, None)

# Compile forms at `-O2` without tree-shaking into a packed ELF64 image.
# !caps: (!jit !io !try)
def xa_compile_to_elf_o2(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_opts2(forms, pfx, None, None, None, True)

# Compile forms at `-O2` with tree-shaking enabled into a packed ELF64 image.
# !caps: (!jit !io !try)
def xa_compile_to_elf_shaken_o2(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_opts2(forms, pfx, True, None, None, True)

# Compile forms at `-O1` with `--profile` RDTSC instrumentation into a packed ELF64 image.
# !caps: (!jit !io !try)
def xa_compile_to_elf_profiled(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_core(forms, pfx, None, True)

# Compile forms at `-O1` with both tree-shaking and `--profile` enabled into a packed ELF64 image.
# !caps: (!jit !io !try)
def xa_compile_to_elf_shaken_profiled(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_core(forms, pfx, True, True)

# Compile forms at `-O1` with runtime `requires`/`ensures` contract checks enabled.
# !caps: (!jit !io !try)
def xa_compile_to_elf_contracts(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_opts3(forms, pfx, None, None, None, None, [True, None, None])

# Compile forms at `-O2` with runtime `requires`/`ensures` contract checks enabled.
# !caps: (!jit !io !try)
def xa_compile_to_elf_contracts_o2(forms):
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_opts3(forms, pfx, None, None, None, True, [True, None, None])

# Full-featured ELF64 entrypoint accepting capability specs, shaking, profiling, purity, `-O2`, contracts, and `--trace`.
# !caps: (!jit !io !try)
def xa_compile_to_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    cspec = xa_parse_caps_spec(caps_str)
    tfn = (trace_fn if (stringp(trace_fn) and (al_len(trace_fn) > 0)) else None)
    cflags = (
        [contracts, cspec, None, tfn]
        if (al_truthy(contracts) or (not (cspec is None)) or (not (tfn is None)))
        else None
    )
    pfx = xa_rt_stream_prefix()
    return xa_compile_stream_opts3(forms, pfx, shk, prof, pure, o2, cflags)

# ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, contracts, and `--trace` flags (profiling off).
# !caps: (!jit !io !try)
def xa_compile_to_elf_full(forms, caps_str, shk, pure, o2, contracts, trace_fn):
    return xa_compile_to_elf_full_prof(forms, caps_str, shk, None, pure, o2, contracts, trace_fn)

# ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, and contracts flags (profiling and tracing off).
# !caps: (!jit !io !try)
def xa_compile_to_elf_caps(forms, caps_str, shk, pure, o2, contracts):
    return xa_compile_to_elf_full(forms, caps_str, shk, pure, o2, contracts, None)

# Compile forms at `-O1` and serialize the resulting ELF64 image to a lowercase hex string.
# !caps: (!jit !io !try)
def xa_compile_to_elf_hex_str(forms):
    packed = xa_compile_to_elf_packed(forms)
    return xa_chunks_to_hex_loop(tail(packed), None)

# Compile forms via non-streaming user IR against a pre-relaxed runtime prefix into an ELF64 image.
# !caps: (!jit !io !try)
def xa_compile_pfx(forms, pfx):
    uir = xa_build_user_ir(forms)
    return xa_emit_elf_pfx(pfx, head(uir), tail(uir), 180224)

# Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_jit(forms, symalist, jitvbase):
    return xa_be_a64_compile_jit(forms, symalist, jitvbase)

# Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
# !caps: !io
def xa_compile_air_a64_to_jit_sandbox(forms0, symalist, jitvbase, caps):
    return xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)

# Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
# !caps: (!jit !io !try)
def xa_compile_air_x64_to_jit(forms, symalist, jitvbase):
    return xa_be_x64_compile_jit(forms, symalist, jitvbase)

# Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
# !caps: !io
def xa_compile_air_x64_to_jit_sandbox(forms0, symalist, jitvbase, caps):
    return xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)

# Find the two runtime architecture markers without building a throwaway assembler label map.
# AArch64 takes precedence if both markers are present, just as in the legacy table lookup.
def xa_jit_host_kind(symalist, air_x64_p):
    if (symalist is None):
        if al_truthy(air_x64_p):
            return sym("air-x64")
        else:
            return sym("legacy")
    else:
        nm = head(head(symalist))
        if al_equal(nm, "__xa_arch_a64"):
            return sym("air-a64")
        elif al_equal(nm, "__xa_arch_x64_air"):
            return xa_jit_host_kind(tail(symalist), True)
        else:
            return xa_jit_host_kind(tail(symalist), air_x64_p)

# Compile user forms into a relocatable W^X JIT code/data payload at `jitvbase`, routed by the host runtime's
# `rt_jit_symtab` marker. Only the legacy path needs an assembler label map here.
# !caps: (!jit !io !try)
def xa_jit_compile(forms, symalist, jitvbase):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit(forms, symalist, jitvbase)
    elif al_equal(__xar_case_k, sym("air-x64")):
        return xa_be_x64_compile_jit(forms, symalist, jitvbase)
    else:
        seedtbl = xa_build_sym_tbl_loop(symalist, None)
        uforms = xa_expand_user_macros(forms)
        mforms = xa_prep_forms_with(uforms, xa_forms_use_std_p([uforms]))
        no_tc = xa_cli_no_typecheck_p()
        strict_tc = xa_cli_strict_types_p()
        mod0a = xa_cmod_new()
        mod0 = (
            xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
            if (al_truthy(no_tc) or al_truthy(strict_tc))
            else mod0a
        )
        mod1 = xa_scan_top_loop_pre(mforms, mod0)
        mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None)
        mod1f = xa_infer_fixparams(mod1s)
        mod1ty = xa_infer_types_mod(mod1f)
        inltbl = xa_build_inline_tbl_mod(mod1ty, None)
        mod1b = xa_cmod_upd(mod1ty, _inline, inltbl)
        sst0 = xa_stream_new(0, seedtbl)
        dpr = xa_stream_compile_defuns(xa_cmod_xcmfunord(mod1b), mod1b, jitvbase, sst0)
        ipr = xa_stream_compile_init_as("xa_init_program", head(dpr), jitvbase, tail(dpr))
        modf = head(ipr)
        sstf = tail(ipr)
        udata = xa_build_user_data(modf)
        return xa_stream_finish_jit(sstf, udata, jitvbase)

# Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
# source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
# deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
# minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
# nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
# capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
# Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
# list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
# total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
# form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
# captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
# the captured references). Worst-case compile time at the limits is
# ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
def xa_sbx_push_kids(x, d, ld, inq, wlim, n, syms, stk):
    if pairp(x):
        if (n >= wlim):
            return "wide"
        else:
            stk1 = (cons([head(x), d, ld, inq], stk) if pairp(head(x)) else stk)
            syms1 = ((syms + 1) if symbolp(head(x)) else syms)
            return xa_sbx_push_kids(tail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
    else:
        return [stk, n, syms]

# Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
def xa_sbx_head_is(form, nm):
    if pairp(form):
        hd = head(form)
        if symbolp(hd):
            return al_equal(str(hd), nm)
        else:
            return None
    else:
        return None

# Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
def xa_sbx_arith_head_p(form):
    if al_truthy(xa_sbx_head_is(form, "+")):
        return True
    elif al_truthy(xa_sbx_head_is(form, "-")):
        return True
    else:
        return xa_sbx_head_is(form, "*")

# Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
def xa_sbx_msg_shape():
    return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"

# Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
def xa_sbx_msg_cost():
    return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"

# Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
def xa_sbx_step(r, form, ld, tot, wtot, lw, maxd):
    tot2 = (tot + nth(1, r))
    if (tot2 > 10000):
        return xa_sbx_msg_shape()
    else:
        argc = (nth(1, r) - 1)
        w2 = ((wtot + (argc * argc)) if al_truthy(xa_sbx_arith_head_p(form)) else wtot)
        lw2 = (lw + (ld * nth(2, r)))
        if (w2 > 131072):
            return xa_sbx_msg_cost()
        elif (lw2 > 1500):
            return xa_sbx_msg_cost()
        else:
            return xa_sbx_depth_loop(head(r), maxd, tot2, w2, lw2)

# Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
def xa_sbx_depth_loop(stk, maxd, tot, wtot, lw):
    if (stk is None):
        return True
    else:
        top = head(stk)
        form = head(top)
        d = nth(1, top)
        ld = (nth(2, top) + (1 if al_truthy(xa_sbx_head_is(form, "lambda")) else 0))
        inq = al_or(nth(3, top), lambda: xa_sbx_head_is(form, "quote"))
        if (d > maxd):
            return xa_sbx_msg_shape()
        elif (ld > 24):
            return xa_sbx_msg_cost()
        else:
            r = xa_sbx_push_kids(form, (d + 1), ld, inq, (4096 if al_truthy(inq) else 2048), 0, 0, tail(stk))
            if stringp(r):
                return xa_sbx_msg_shape()
            else:
                return xa_sbx_step(r, form, ld, tot, wtot, lw, maxd)

# Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
def xa_sbx_check_depth(forms):
    r = xa_sbx_depth_loop([[forms, 0, 0, None]], 256, 0, 0, 0)
    if stringp(r):
        raise RuntimeError(r)
    else:
        return True

# Hardened sandbox JIT compiler enforcing AST shape/cost limits, purity, capability isolation, fuel checks, and
# no-defmacro rules, routed like `xa-jit-compile` (AIR AArch64, AIR x86-64 on air-m4b hosts, else legacy x86-64).
# !caps: !io
def xa_jit_compile_sandbox(forms0, symalist, jitvbase, caps):
    __xar_case_k = xa_jit_host_kind(symalist, None)
    if al_equal(__xar_case_k, sym("air-a64")):
        return xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    elif al_equal(__xar_case_k, sym("air-x64")):
        return xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    else:
        seedtbl = xa_build_sym_tbl_loop(symalist, None)
        forms = xa_norm_vec_lits(forms0)
        _dchk = xa_sbx_check_depth(forms)
        _chk = xa_check_no_internal_ops(forms)
        _pchk = xa_check_pure_syntax(forms)
        _sbok = xa_sb_validate_ast(forms)
        _nchk = xa_mod_chk_nested_modimp(forms)
        mforms = (xa_expand_modules(forms) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
        _nomac = (
            raise_err("defmacro is not supported inside xa-jit-sandbox; pre-expand macros first")
            if al_truthy(xa_umac_has_defmacro_p(mforms))
            else True
        )
        expanded = xa_expand_macros_lim(mforms, 20000)
        _dchk2 = xa_sbx_check_depth(expanded)
        _nstd = xa_sb_check_no_std_redef(expanded)
        pforms = xa_append_fast(xa_prep_std_forms(expanded), expanded)
        cspec = xa_sandbox_caps_spec(caps)
        cf = xa_cflags_with_tc([None, cspec, True], xa_cli_no_typecheck_direct_p(), xa_cli_strict_types_direct_p())
        mod0a = xa_cmod_new()
        mod0 = xa_cmod_upd(mod0a, _pure, True, _o2, [None, None, None, cf])
        mod1 = xa_scan_top_loop(pforms, mod0)
        mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), True))
        mod1s = xa_shake_mod(mod1u, None)
        mod1c = xa_check_caps_mod(mod1s)
        mod1f = xa_infer_fixparams(mod1c)
        mod1ty = xa_infer_types_mod(mod1f)
        inltbl = None
        mod1b = xa_cmod_upd(mod1ty, _inline, inltbl)
        sst0 = xa_stream_new(0, seedtbl)
        dpr = xa_stream_compile_defuns(xa_cmod_xcmfunord(mod1b), mod1b, jitvbase, sst0)
        ipr = xa_stream_compile_init_as("xa_init_program", head(dpr), jitvbase, tail(dpr))
        modf = head(ipr)
        sstf = tail(ipr)
        udata = xa_build_user_data(modf)
        return xa_stream_finish_jit(sstf, udata, jitvbase)

# Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
def xa_xao_text_rel5(opc, lbl, pos, rem, tbl, chs, defs, rels):
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_loop(rem, (pos + 5), tbl, cons(xa_pk1_u32(opc, 0), chs), defs, cons(cons((pos + 1), lbl), rels))
    else:
        return xa_xao_text_loop(rem, (pos + 5), tbl, xa_enc_rel5_raw(opc, lbl, pos, tbl, chs), defs, rels)

# Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
def xa_xao_text_jcc(cc, lbl, pos, rem, tbl, chs, defs, rels):
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_jcc_ext(cc, lbl, pos, rem, tbl, chs, defs, rels)
    else:
        return xa_xao_text_loop(rem, (pos + 6), tbl, xa_enc_jcc_raw(cc, lbl, pos, tbl, chs), defs, rels)

# Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
def xa_xao_text_jcc_ext(cc, lbl, pos, rem, tbl, chs, defs, rels):
    ccnum = xa_cc_code(cc)
    opc2 = (128 + ccnum)
    pk = xa_pk2_u32(15, opc2, 0)
    return xa_xao_text_loop(rem, (pos + 6), tbl, cons(pk, chs), defs, cons(cons((pos + 2), lbl), rels))

# Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
def xa_xao_text_ripop(opc, r, lbl, pos, rem, tbl, chs, defs, rels):
    if (not al_truthy(xa_sb_has_p(lbl, tbl))):
        return xa_xao_text_ripop_ext(opc, r, lbl, pos, rem, tbl, chs, defs, rels)
    else:
        return xa_xao_text_loop(rem, (pos + 7), tbl, xa_enc_ripop_raw(opc, r, lbl, pos, tbl, chs), defs, rels)

# Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
def xa_xao_text_ripop_ext(opc, r, lbl, pos, rem, tbl, chs, defs, rels):
    rex = xa_rex(1, xa_reg_hi(r), 0, 0)
    mrm = xa_modrm(0, xa_reg_lo(r), 5)
    pk = xa_pk3_u32(rex, opc, mrm, 0)
    return xa_xao_text_loop(rem, (pos + 7), tbl, cons(pk, chs), defs, cons(cons((pos + 3), lbl), rels))

# Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
def xa_xao_text_loop(insts, pos, tbl, chs, defs, rels):
    if (insts is None):
        return [pos, reverse(chs), reverse(defs), reverse(rels)]
    else:
        ins = head(insts)
        rem = tail(insts)
        op = head(ins)
        if al_equal(op, 0):
            return xa_xao_text_lbl(nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 7):
            return xa_xao_text_rel5(233, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 9):
            return xa_xao_text_rel5(232, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 5):
            return xa_xao_text_jcc(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 15):
            return xa_xao_text_ripop(141, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 16):
            return xa_xao_text_ripop(139, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        elif al_equal(op, 17):
            return xa_xao_text_ripop(137, nth(2, ins), nth(1, ins), pos, rem, tbl, chs, defs, rels)
        else:
            sz = xa_inst_size(ins, pos)
            nchs = xa_enc_inst_raw(ins, pos, tbl, chs)
            return xa_xao_text_loop(rem, (pos + sz), tbl, nchs, defs, rels)

# Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
def xa_xao_text_lbl(lbl, pos, rem, tbl, chs, defs, rels):
    if stringp(lbl):
        return xa_xao_text_loop(rem, pos, tbl, chs, cons(cons(lbl, pos), defs), rels)
    else:
        return xa_xao_text_loop(rem, pos, tbl, chs, defs, rels)

# Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
def xa_xao_enc_text_chs(codeinsts):
    rel = xa_relax_code_chunk(codeinsts, 0, 0, None)
    tbl = nth(1, rel)
    rcode = nth(2, rel)
    return xa_xao_text_loop(rcode, 0, tbl, None, None, None)

# Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
def xa_xao_enc_text(codeinsts):
    r = xa_xao_enc_text_chs(codeinsts)
    return [nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]

# Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
def xa_xao_enc_text_bin(codeinsts):
    r = xa_xao_enc_text_chs(codeinsts)
    return [nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]

# Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
def xa_xao_data_loop(insts, pos, chs, defs, rels):
    if (insts is None):
        return [pos, reverse(chs), reverse(defs), reverse(rels)]
    else:
        ins = head(insts)
        rem = tail(insts)
        op = head(ins)
        if al_equal(op, 0):
            return xa_xao_data_lbl(nth(1, ins), pos, rem, chs, defs, rels)
        elif al_equal(op, 47):
            return xa_xao_data_loop(rem, (pos + 8), cons(-8, chs), defs, cons(cons(pos, nth(1, ins)), rels))
        else:
            sz = xa_inst_size(ins, pos)
            nchs = xa_enc_inst_raw(ins, pos, None, chs)
            return xa_xao_data_loop(rem, (pos + sz), nchs, defs, rels)

# Record a string-named label's data-section byte offset into the XAO symbol-definition list.
def xa_xao_data_lbl(lbl, pos, rem, chs, defs, rels):
    if stringp(lbl):
        return xa_xao_data_loop(rem, pos, chs, cons(cons(lbl, pos), defs), rels)
    else:
        return xa_xao_data_loop(rem, pos, chs, defs, rels)

# Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
def xa_xao_enc_data_chs(datainsts):
    dnorm = xa_norm_insts(datainsts)
    return xa_xao_data_loop(dnorm, 0, None, None, None)

# Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
def xa_xao_enc_data(datainsts):
    r = xa_xao_enc_data_chs(datainsts)
    return [nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]

# Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
def xa_xao_enc_data_bin(datainsts):
    r = xa_xao_enc_data_chs(datainsts)
    return [nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]

# XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
# (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
def xa_xao_esc_rep(c):
    if al_equal(c, 92):
        return "\\\\"
    elif al_equal(c, 32):
        return "\\s"
    elif al_equal(c, 9):
        return "\\t"
    elif al_equal(c, 10):
        return "\\n"
    elif al_equal(c, 13):
        return "\\r"
    else:
        return None

# Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
def xa_xao_esc_loop(s, i, n, start, acc):
    if (i >= n):
        return xa_join_rev(cons(al_sub(s, start, n), acc))
    else:
        r = xa_xao_esc_rep(al_at(s, i))
        if (r is None):
            return xa_xao_esc_loop(s, (i + 1), n, start, acc)
        else:
            return xa_xao_esc_loop(s, (i + 1), n, (i + 1), cons(r, cons(al_sub(s, start, i), acc)))

# Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
def xa_xao_esc(s):
    if al_equal(al_len(s), 0):
        return "\\e"
    else:
        return xa_xao_esc_loop(s, 0, al_len(s), 0, None)

# Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
def xa_xao_fmt_defs(tag, defs, acc):
    if (defs is None):
        return acc
    else:
        d = head(defs)
        ln = xa_cat5(tag, " ", xa_xao_esc(head(d)), " ", (str(tail(d)) + "\n"))
        return xa_xao_fmt_defs(tag, tail(defs), cons(ln, acc))

# Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
def xa_xao_fmt_rels(tag, rels, acc):
    if (rels is None):
        return acc
    else:
        r = head(rels)
        ln = xa_cat5(tag, " ", str(head(r)), " ", (xa_xao_esc(tail(r)) + "\n"))
        return xa_xao_fmt_rels(tag, tail(rels), cons(ln, acc))

# Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
def xa_xao_fmt_exports(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        arity = nth(1, frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        p1 = xa_cat4("EXPORT ", xa_xao_esc(fname), " ", xa_xao_esc(clbl))
        p2 = xa_cat5(" ", xa_xao_esc(elbl), " ", str(arity), "\n")
        return xa_xao_fmt_exports(tail(names), mod, cons((p1 + p2), acc))

# Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
def xa_xao_extract_user_text_end(defs, lbl, acc):
    if (defs is None):
        return cons(None, reverse(acc))
    else:
        d = head(defs)
        if al_equal(head(d), lbl):
            return cons(tail(d), xa_rev_prepend(acc, tail(defs)))
        else:
            return xa_xao_extract_user_text_end(tail(defs), lbl, cons(d, acc))

# Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
def xa_xao_fmt_btbl_funs(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n")
        return xa_xao_fmt_btbl_funs(tail(names), mod, cons(ln, acc))

# Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
def xa_xao_fmt_btbl_lams(items, mod, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(head(it), 0) and pairp(tail(it)) and stringp(nth(1, it))):
            clbl = nth(1, it)
            fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod))
            if (fid is None):
                return xa_xao_fmt_btbl_lams(tail(items), mod, acc)
            else:
                elbl = xa_obj_sym("xen_", fid, mod)
                ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n")
                return xa_xao_fmt_btbl_lams(tail(items), mod, cons(ln, acc))
        else:
            return xa_xao_fmt_btbl_lams(tail(items), mod, acc)

# Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
def xa_xao_fmt_user_text_end(ute, acc):
    if (ute is None):
        return acc
    else:
        return cons(xa_cat3("USER_TEXT_END ", str(ute), "\n"), acc)

# Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
def xa_xao_pu_mask(pu, idx, acc):
    if (pu is None):
        return acc
    else:
        nacc = ((acc | al_wrap((1 << (idx & 63)))) if ((idx < 60) and (not (head(pu) is None))) else acc)
        return xa_xao_pu_mask(tail(pu), (idx + 1), nacc)

# Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
def xa_xao_fmt_uniq_exports(names, utbl, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        uhit = (
            None
            if (utbl is None)
            else (
                lambda h1:
                    (xa_sb_get(string_downcase(fname), utbl) if (h1 is None) else h1)
            )(xa_sb_get(fname, utbl))
        )
        if ((uhit is None) or (tail(uhit) is None)):
            return xa_xao_fmt_uniq_exports(tail(names), utbl, acc)
        else:
            umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0)
            if (umask > 0):
                ln = xa_cat5("UNIQ_EXPORT ", xa_xao_esc(string_downcase(fname)), " ", str(umask), "\n")
                return xa_xao_fmt_uniq_exports(tail(names), utbl, cons(ln, acc))
            else:
                return xa_xao_fmt_uniq_exports(tail(names), utbl, acc)

# Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
def xa_xao_ins_pair_loop[V](p: tuple[str, V], xs: XaCompStrAlist[V], revpfx: XaCompStrAlist[V]) -> XaCompStrAlist[V]:
    if ((xs is None) or (xa_str_cmp(head(p), head(head(xs))) <= 0)):
        return xa_rev_prepend(revpfx, cons(p, xs))
    else:
        return xa_xao_ins_pair_loop(p, tail(xs), cons(head(xs), revpfx))

# Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
def xa_xao_sort_pairs[V](xs: XaCompStrAlist[V], acc: XaCompStrAlist[V]) -> XaCompStrAlist[V]:
    if (xs is None):
        return acc
    else:
        return xa_xao_sort_pairs(tail(xs), xa_xao_ins_pair_loop(head(xs), acc, None))

# Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
def xa_xao_collect_checked_uniq(ks, globs, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if ((al_len(k) >= 6) and al_equal(al_sub(k, 0, 5), " ?xu ")):
            vhit = xa_sb_get(k, globs)
            umask = (0 if (vhit is None) else tail(vhit))
            if (numberp(umask) and (umask > 0)):
                return xa_xao_collect_checked_uniq(tail(ks), globs, cons(cons(al_sub(k, 5, al_len(k)), umask), acc))
            else:
                return xa_xao_collect_checked_uniq(tail(ks), globs, acc)
        else:
            return xa_xao_collect_checked_uniq(tail(ks), globs, acc)

# Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
def xa_xao_emit_uniq_checked(pairs, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        ln = xa_cat5("UNIQ_CHECKED ", xa_xao_esc(head(p)), " ", str(tail(p)), "\n")
        return xa_xao_emit_uniq_checked(tail(pairs), cons(ln, acc))

# Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
def xa_xao_fmt_uniq_checked(mod, acc):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return acc
    else:
        pairs = xa_xao_collect_checked_uniq(map_keys(globs), globs, None)
        if (pairs is None):
            return acc
        else:
            return xa_xao_emit_uniq_checked(xa_xao_sort_pairs(pairs, None), acc)

# Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
def xa_xao_fmt_cap_exports(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        low = string_downcase(fname)
        globs = xa_cmod_xcmglobs(mod)
        xhit = (None if (globs is None) else xa_sb_get((" ?xf " + low), globs))
        xmask = (0 if (xhit is None) else tail(xhit))
        fchit = xa_sb_get(fname, xa_cmod_fncaps(mod))
        dcaps = (None if ((fchit is None) or (tail(fchit) is None)) else head(tail(fchit)))
        cmask = (xmask | xa_caps_to_mask(dcaps))
        if (cmask > 0):
            ln = xa_cat5("CAP_EXPORT ", xa_xao_esc(low), " ", str(cmask), "\n")
            return xa_xao_fmt_cap_exports(tail(names), mod, cons(ln, acc))
        else:
            return xa_xao_fmt_cap_exports(tail(names), mod, acc)

# Collect `?xc <name>` cross-module capability masks checked against external callees.
def xa_xao_collect_checked_caps(ks, globs, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if ((al_len(k) >= 6) and al_equal(al_sub(k, 0, 5), " ?xc ")):
            vhit = xa_sb_get(k, globs)
            cmask = (0 if (vhit is None) else tail(vhit))
            if (numberp(cmask) and (cmask > 0)):
                return xa_xao_collect_checked_caps(tail(ks), globs, cons(cons(al_sub(k, 5, al_len(k)), cmask), acc))
            else:
                return xa_xao_collect_checked_caps(tail(ks), globs, acc)
        else:
            return xa_xao_collect_checked_caps(tail(ks), globs, acc)

# Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
def xa_xao_emit_cap_checked(pairs, acc):
    if (pairs is None):
        return acc
    else:
        p = head(pairs)
        ln = xa_cat5("CAP_CHECKED ", xa_xao_esc(head(p)), " ", str(tail(p)), "\n")
        return xa_xao_emit_cap_checked(tail(pairs), cons(ln, acc))

# Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
def xa_xao_fmt_cap_checked(mod, acc):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return acc
    else:
        pairs = xa_xao_collect_checked_caps(map_keys(globs), globs, None)
        if (pairs is None):
            return acc
        else:
            return xa_xao_emit_cap_checked(xa_xao_sort_pairs(pairs, None), acc)

# Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
def xa_xao_fmt_glob_flag(mod, key, line, acc):
    globs = xa_cmod_xcmglobs(mod)
    hit = (None if (globs is None) else xa_sb_get(key, globs))
    if ((not (hit is None)) and al_equal(tail(hit), 1)):
        return cons(line, acc)
    else:
        return acc

# Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
def xa_xao_format(objid, initsym, tres, gres, mres, cres, expnames, mod, user_text_end):
    a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None)
    a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0)
    a2 = cons(xa_cat3("TEXT_LEN ", str(head(tres)), "\n"), a1)
    a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
    a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3)
    a5 = xa_xao_fmt_rels("TEXT_REL32", nth(3, tres), a4)
    a6 = cons(xa_cat3("GDATA_LEN ", str(head(gres)), "\n"), a5)
    a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
    a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7)
    a8b = cons(xa_cat3("MDATA_LEN ", str(head(mres)), "\n"), a8)
    a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
    a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c)
    a9 = cons(xa_cat3("CDATA_LEN ", str(head(cres)), "\n"), a8d)
    a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
    a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10)
    a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11)
    a13 = xa_xao_fmt_exports(expnames, mod, a12)
    a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod), mod, a13)
    a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod), mod, a13b)
    a13d = xa_xao_fmt_user_text_end(user_text_end, a13c)
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    __th_1 = a13d
    __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod), __th_1)
    __th_3 = xa_xao_fmt_uniq_checked(mod, __th_2)
    __th_4 = xa_xao_fmt_cap_exports(pubs, mod, __th_3)
    __th_5 = xa_xao_fmt_cap_checked(mod, __th_4)
    __th_6 = xa_xao_fmt_glob_flag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
    __th_7 = xa_xao_fmt_glob_flag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
    __th_8 = cons("END\n", __th_7)
    return xa_join_rev(__th_8)

# Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
def xa_xao_seed_externs(extlist, mod):
    if (extlist is None):
        return mod
    else:
        ent = head(extlist)
        sym_2 = head(ent)
        raw = tail(ent)
        ar = (head(raw) if pairp(raw) else raw)
        rest = (tail(raw) if pairp(raw) else 0)
        umask = (head(rest) if pairp(rest) else rest)
        cmask0 = (tail(rest) if pairp(rest) else 0)
        cmask = (cmask0 if numberp(cmask0) else 0)
        nm = xa_xao_ext_name(sym_2)
        if al_equal(ar, -2):
            raise RuntimeError(("Pure error: extern mutable globals are not supported: " + nm))
        else:
            rec = [0, ar, None, None]
            nfuns = xa_sb_put(nm, rec, xa_cmod_xcmfuns(mod))
            nglobs0 = (
                xa_sb_put((" ?xu " + nm), umask, xa_cmod_xcmglobs(mod))
                if ((ar > 0) and numberp(umask) and (umask > 0))
                else xa_cmod_xcmglobs(mod)
            )
            nglobs = xa_sb_put((" ?xc " + nm), cmask, nglobs0)
            mod2 = xa_cmod_upd(mod, _funs, nfuns, _globs, nglobs)
            return xa_xao_seed_externs(tail(extlist), mod2)

# Normalize an external symbol or string name to lowercase for XAO extern table lookup.
def xa_xao_ext_name(sym_2):
    if symbolp(sym_2):
        return string_downcase(str(sym_2))
    else:
        return string_downcase(sym_2)

# Emit stdlib runtime-bridge hooks into an XAO unit when forced or when the unit defines `xa-std-parse-lisp`.
def xa_xao_opt_hooks(mod, force_2):
    if al_truthy(force_2):
        return xa_emit_stdlib_hooks_in(mod)
    else:
        hit = xa_sb_get("xa-std-parse-lisp", xa_cmod_xcmfuns(mod))
        if (hit is None):
            return mod
        elif (head(tail(hit)) > 0):
            return xa_emit_stdlib_hooks_in(mod)
        else:
            return mod

# Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
def xa_zero_bytes_loop(n, acc):
    if (n <= 0):
        return acc
    elif (n >= 8):
        return xa_zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
    elif (n >= 4):
        return xa_zero_bytes_loop(al_wrap((n - 4)), cons(bytes_u32(0), acc))
    else:
        return xa_zero_bytes_loop(al_wrap((n - 1)), cons(bytes_byte(0), acc))

# Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
def xa_pk_bytes_loop(val, cnt, acc):
    if (cnt <= 0):
        return acc
    elif (cnt >= 4):
        return xa_pk_bytes_loop((val >> 32), al_wrap((cnt - 4)), cons(bytes_u32((val & 4294967295)), acc))
    else:
        return xa_pk_bytes_loop((val >> 8), al_wrap((cnt - 1)), cons(bytes_byte((val & 255)), acc))

# Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
def xa_chunks_to_bytes_loop(xs, acc):
    if (xs is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        ch = head(xs)
        if stringp(ch):
            return xa_chunks_to_bytes_loop(tail(xs), cons(ch, acc))
        elif (ch < 0):
            return xa_chunks_to_bytes_loop(tail(xs), xa_zero_bytes_loop((0 - ch), acc))
        else:
            cnt = (ch >> 56)
            if al_num_eq(cnt, 4):
                return xa_chunks_to_bytes_loop(tail(xs), cons(bytes_u32((ch & 4294967295)), acc))
            else:
                return xa_chunks_to_bytes_loop(tail(xs), xa_pk_bytes_loop(ch, cnt, acc))

# Entry point materializing an assembler chunk list into a contiguous raw binary string.
def xa_chunks_to_bytes(xs):
    return xa_chunks_to_bytes_loop(xs, None)

# Decode one ASCII hexadecimal character into its 0..15 nibble value.
def xa_xao6_hex_nib(c):
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    else:
        raise RuntimeError("Invalid hex digit in XAO7")

# Decode the trailing `< 4` bytes of a hex string into raw bytes.
def xa_xao6_hex_dec_tail(s, i, end, acc):
    if (i >= end):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        hi = xa_xao6_hex_nib(al_at(s, i))
        lo = xa_xao6_hex_nib(al_at(s, al_wrap((i + 1))))
        return xa_xao6_hex_dec_tail(s, al_wrap((i + 2)), end, cons(bytes_byte((al_wrap((hi << 4)) | lo)), acc))

# Fast-path decode 8 hex characters at a time into little-endian 32-bit binary chunks.
def xa_xao6_hex_dec_u32(s, i, lim, end, acc):
    if (i > lim):
        return xa_xao6_hex_dec_tail(s, i, end, acc)
    else:
        b0 = (al_wrap((xa_xao6_hex_nib(al_at(s, i)) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 1)))))
        b1 = (al_wrap((xa_xao6_hex_nib(al_at(s, al_wrap((i + 2)))) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 3)))))
        b2 = (al_wrap((xa_xao6_hex_nib(al_at(s, al_wrap((i + 4)))) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 5)))))
        b3 = (al_wrap((xa_xao6_hex_nib(al_at(s, al_wrap((i + 6)))) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 7)))))
        w = (b0 | (al_wrap((b1 << 8)) | (al_wrap((b2 << 16)) | al_wrap((b3 << 24)))))
        return xa_xao6_hex_dec_u32(s, al_wrap((i + 8)), lim, end, cons(bytes_u32(w), acc))

# Decode an even-length hexadecimal string into a raw byte string.
def xa_xao6_hex_decode(s):
    n = al_len(s)
    if al_num_eq(n, 0):
        return ""
    else:
        return xa_xao6_hex_dec_u32(s, 0, al_wrap((n - 8)), n, None)

# Lexicographically compare two strings byte-by-byte up to `lim`.
def xa_xao6_str_cmp_loop(a, b, i, lim):
    if (i >= lim):
        return 0
    else:
        ca = al_at(a, i)
        cb = al_at(b, i)
        if al_num_eq(ca, cb):
            return xa_xao6_str_cmp_loop(a, b, al_wrap((i + 1)), lim)
        elif (ca < cb):
            return -1
        else:
            return 1

# Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
def xa_xao6_str_lt_(a, b):
    la = al_len(a)
    lb = al_len(b)
    lim = (la if (la < lb) else lb)
    c = xa_xao6_str_cmp_loop(a, b, 0, lim)
    if al_num_eq(c, 0):
        return al_bool((la < lb))
    else:
        return al_bool((c < 0))

# Merge two sorted lists of strings in ascending lexicographical order.
def xa_xao6_merge_str(a: XaCompStrList, b: XaCompStrList, acc: XaCompStrList) -> XaCompStrList:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif al_truthy(xa_xao6_str_lt_(head(b), head(a))):
        return xa_xao6_merge_str(a, tail(b), cons(head(b), acc))
    else:
        return xa_xao6_merge_str(tail(a), b, cons(head(a), acc))

# Perform one bottom-up natural merge-sort pass over sorted string runs.
def xa_xao6_merge_str_pass(runs: list[XaCompStrList], acc: list[XaCompStrList]) -> list[XaCompStrList]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_xao6_merge_str_pass(tail(tail(runs)), cons(xa_xao6_merge_str(head(runs), head(tail(runs)), None), acc))

# Partition a string list into ascending runs for bottom-up natural merge sort.
def xa_xao6_runs_str(xs: XaCompStrList, cur_rev: XaCompStrList, runs: list[XaCompStrList]) -> list[XaCompStrList]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (not al_truthy(xa_xao6_str_lt_(x, head(cur_rev))))):
            return xa_xao6_runs_str(tail(xs), cons(x, cur_rev), runs)
        else:
            return xa_xao6_runs_str(tail(xs), [x], cons(reverse(cur_rev), runs))

# Repeatedly merge string runs until a single sorted list remains.
def xa_xao6_msort_str_runs(runs: list[XaCompStrList]) -> XaCompStrList:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_xao6_msort_str_runs(xa_xao6_merge_str_pass(runs, None))

# Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
def xa_xao6_sort_str_list(xs: XaCompStrList) -> XaCompStrList:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_xao6_msort_str_runs(xa_xao6_runs_str(xs, None, None))

# Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
def xa_xao6_merge_fx[V](a: XaCompFxAlist[V], b: XaCompFxAlist[V], acc: XaCompFxAlist[V]) -> XaCompFxAlist[V]:
    if (a is None):
        return xa_rev_prepend(acc, b)
    elif (b is None):
        return xa_rev_prepend(acc, a)
    elif (head(head(b)) < head(head(a))):
        return xa_xao6_merge_fx(a, tail(b), cons(head(b), acc))
    else:
        return xa_xao6_merge_fx(tail(a), b, cons(head(a), acc))

# Perform one pairwise merge pass over sorted fixnum-keyed runs.
def xa_xao6_merge_fx_pass[V](runs: list[XaCompFxAlist[V]], acc: list[XaCompFxAlist[V]]) -> list[XaCompFxAlist[V]]:
    if (runs is None):
        return reverse(acc)
    elif (tail(runs) is None):
        return reverse(cons(head(runs), acc))
    else:
        return xa_xao6_merge_fx_pass(tail(tail(runs)), cons(xa_xao6_merge_fx(head(runs), head(tail(runs)), None), acc))

# Split a fixnum-keyed pair list into ascending runs for natural merge sort.
def xa_xao6_runs_fx[V](xs: XaCompFxAlist[V], cur_rev: XaCompFxAlist[V], runs: list[XaCompFxAlist[V]]) -> list[XaCompFxAlist[V]]:
    if (xs is None):
        return reverse((runs if (cur_rev is None) else cons(reverse(cur_rev), runs)))
    else:
        x = head(xs)
        if ((cur_rev is None) or (head(x) >= head(head(cur_rev)))):
            return xa_xao6_runs_fx(tail(xs), cons(x, cur_rev), runs)
        else:
            return xa_xao6_runs_fx(tail(xs), [x], cons(reverse(cur_rev), runs))

# Iteratively merge fixnum-keyed runs until one sorted list remains.
def xa_xao6_msort_fx_runs[V](runs: list[XaCompFxAlist[V]]) -> XaCompFxAlist[V]:
    if (runs is None):
        return None
    elif (tail(runs) is None):
        return head(runs)
    else:
        return xa_xao6_msort_fx_runs(xa_xao6_merge_fx_pass(runs, None))

# Sort relocation pairs ascending by byte offset via natural merge sort.
def xa_xao6_sort_by_car_fx[V](xs: XaCompFxAlist[V]) -> XaCompFxAlist[V]:
    if ((xs is None) or (tail(xs) is None)):
        return xs
    else:
        return xa_xao6_msort_fx_runs(xa_xao6_runs_fx(xs, None, None))

# Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
def xa_xao6_has_start_def(defs):
    if (defs is None):
        return None
    elif al_equal(head(head(defs)), "_start"):
        return True
    else:
        return xa_xao6_has_start_def(tail(defs))

# Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
def xa_xao6_obj_has_local_pfx(obj_id):
    n = al_len(obj_id)
    return (
        al_bool((n >= 3)) and
        (
            al_bool((not al_equal(obj_id, "_runtime"))) and
            (
                al_bool(al_num_eq(al_at(obj_id, 0), 111)) and
                al_bool(al_num_eq(al_at(obj_id, al_wrap((n - 1))), 95))
            )
        )
    )

# Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
def xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, is_text):
    return al_or(
        (string_eq_at(sym_2, 0, obj_id) if al_truthy(has_pfx) else None),
        lambda: (string_eq_at(sym_2, 0, "xbody:") if al_truthy(is_text) else None)
    )

# Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
def xa_xao6_split_defs_loop(defs, obj_id, has_pfx, sec, sec_len, loc_map, gacc):
    if (defs is None):
        return cons(("" if (gacc is None) else bytes_concat(reverse(gacc))), loc_map)
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or
            (off > sec_len) or
            (off >= 536870912) or
            ((al_num_eq(sec, 1) or al_num_eq(sec, 2)) and al_num_eq(sec_len, 0))):
            raise RuntimeError(("Object " + (obj_id + (": def " + (sym_2 + (" offset " + (str(off) + " out of range")))))))
        elif al_truthy(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, al_bool(al_num_eq(sec, 0)))):
            code = (2147483648 | (al_wrap((sec << 29)) | off))
            return xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, map_put(loc_map, sym_2, code), gacc)
        else:
            return xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, loc_map, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), gacc))))

# Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
def xa_xao6_split_cdata_defs_loop(defs, obj_id, has_pfx, clen, loc_map, xclo_map, gacc, xacc):
    if (defs is None):
        return [
            ("" if (gacc is None) else bytes_concat(reverse(gacc))),
            ("" if (xacc is None) else bytes_concat(reverse(xacc))),
            loc_map,
            xclo_map
        ]
    else:
        d = head(defs)
        sym_2 = head(d)
        off = tail(d)
        if ((off < 0) or (off > clen) or (off >= 536870912) or al_num_eq(clen, 0)):
            raise RuntimeError(("Object " + (obj_id + (": CDATA_DEF " + (sym_2 + (" offset " + (str(off) + " out of range")))))))
        elif al_truthy(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, None)):
            code = (2147483648 | (1610612736 | off))
            return xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, map_put(loc_map, sym_2, code), xclo_map, gacc, xacc)
        elif ((al_len(sym_2) >= 5) and al_truthy(string_eq_at(sym_2, 0, "xclo:"))):
            return xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, map_put(xclo_map, sym_2, off), gacc, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), xacc))))
        else:
            return xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, xclo_map, cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(off), gacc))), xacc)

# Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
def xa_xao6_a64_rel_kind(tag):
    if al_equal(tag, "TEXT_REL_A64_CALL26"):
        return 0
    elif al_equal(tag, "TEXT_REL_A64_JUMP26"):
        return 1
    elif al_equal(tag, "TEXT_REL_A64_ADR21"):
        return 2
    elif al_equal(tag, "TEXT_REL_A64_ABS64"):
        return 3
    else:
        raise RuntimeError(("Unknown AArch64 reloc tag: " + tag))

# Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
def xa_xao6_pack_a64_trels(rels, acc):
    if (rels is None):
        return reverse(acc)
    else:
        r = head(rels)
        kind = xa_xao6_a64_rel_kind(nth(0, r))
        off = nth(1, r)
        sym_2 = nth(2, r)
        if ((off >= 0) and (off < 536870912) and (al_num_eq(kind, 3) or al_num_eq((off & 3), 0))):
            return xa_xao6_pack_a64_trels(tail(rels), cons(cons((al_wrap((kind << 29)) | off), sym_2), acc))
        else:
            raise RuntimeError(("Malformed AArch64 XAO7 text reloc offset: " + str(off)))

# Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
def xa_xao6_intern_rels_loop(rels, loc_map, smap, srev, cnt, out):
    if (rels is None):
        return [reverse(out), smap, srev, cnt]
    else:
        r = head(rels)
        off = head(r)
        sym_2 = tail(r)
        lv = loc_map.get(sym_2)
        if al_truthy(lv):
            return xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, lv), out))
        else:
            sv = smap.get(sym_2)
            if al_truthy(sv):
                return xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, sv), out))
            else:
                return xa_xao6_intern_rels_loop(tail(rels), loc_map, map_put(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1)), cons(cons(off, cnt), out))

# Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
def xa_xao6_pack_rel_pairs_loop(rps, acc):
    if (rps is None):
        return bytes_concat(reverse(acc))
    else:
        p = head(rps)
        return xa_xao6_pack_rel_pairs_loop(tail(rps), cons(bytes_u32(tail(p)), cons(bytes_u32(head(p)), acc)))

# Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
def xa_xao6_pack_rel_pairs(rps):
    if (rps is None):
        return ""
    else:
        return xa_xao6_pack_rel_pairs_loop(xa_xao6_sort_by_car_fx(rps), None)

# Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
def xa_xao6_tag_off29(rps, acc):
    if (rps is None):
        return reverse(acc)
    else:
        p = head(rps)
        return xa_xao6_tag_off29(tail(rps), cons(cons((head(p) & 536870911), p), acc))

# Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
def xa_xao6_untag_rel_pairs(tagged, acc):
    if (tagged is None):
        return reverse(acc)
    else:
        return xa_xao6_untag_rel_pairs(tail(tagged), cons(tail(head(tagged)), acc))

# Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
def xa_xao6_pack_rel_pairs_a64(rps):
    if (rps is None):
        return ""
    else:
        return xa_xao6_pack_rel_pairs_loop(xa_xao6_untag_rel_pairs(xa_xao6_sort_by_car_fx(xa_xao6_tag_off29(rps, None)), None), None)

# Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
def xa_xao6_pack_syms_loop(syms, acc):
    if (syms is None):
        return bytes_concat(reverse(acc))
    else:
        s = head(syms)
        return xa_xao6_pack_syms_loop(tail(syms), cons(s, cons(bytes_u32(al_len(s)), acc)))

# Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
def xa_xao6_pack_exports_loop(names, mod, loc_map, xclo_map, acc):
    if (names is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        fn = head(names)
        frec = tail(xa_sb_get(fn, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        ar = nth(1, frec)
        clo = xa_clo_lbl_of(fid, fn, mod)
        cstr = xa_obj_sym("xen_", fid, mod)
        a0 = cons(fn, cons(bytes_u32(al_len(fn)), acc))
        xoff = xclo_map.get(clo)
        a1 = (
            cons(bytes_u32(xoff), a0)
            if al_truthy(xoff)
            else cons(clo, cons(bytes_u32(al_len(clo)), cons(bytes_u32(4294967295), a0)))
        )
        lv = loc_map.get(cstr)
        if (al_truthy(lv) and al_num_eq(((lv >> 29) & 3), 3)):
            coff = (lv & 536870911)
            return xa_xao6_pack_exports_loop(tail(names), mod, loc_map, xclo_map, cons(bytes_u32(ar), cons(bytes_u32(coff), a1)))
        else:
            return xa_xao6_pack_exports_loop(tail(names), mod, loc_map, xclo_map, cons(bytes_u32(ar), cons(cstr, cons(bytes_u32(al_len(cstr)), cons(bytes_u32(4294967295), a1)))))

# Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
def xa_xao6_pack_u64_map_loop(keys: XaCompStrList, mp: XaCompU64Map, acc: XaCompStrList) -> str:
    if (keys is None):
        if (acc is None):
            return ""
        else:
            return bytes_concat(reverse(acc))
    else:
        k = head(keys)
        return xa_xao6_pack_u64_map_loop(tail(keys), mp, cons(bytes_u64(mp.get(k)), cons(k, cons(bytes_u32(al_len(k)), acc))))

# Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
def xa_xao6_pack_u64_map(mp: XaCompU64Map) -> str:
    keys = map_keys(mp)
    if (keys is None):
        return ""
    else:
        return xa_xao6_pack_u64_map_loop(xa_xao6_sort_str_list(keys), mp, None)

# Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
def xa_xao6_collect_uexp(names, utbl, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        uhit = (
            None
            if (utbl is None)
            else (
                lambda h1:
                    (xa_sb_get(string_downcase(fname), utbl) if (h1 is None) else h1)
            )(xa_sb_get(fname, utbl))
        )
        if ((uhit is None) or (tail(uhit) is None)):
            return xa_xao6_collect_uexp(tail(names), utbl, acc)
        else:
            umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0)
            return xa_xao6_collect_uexp(tail(names), utbl, (map_put(acc, string_downcase(fname), umask) if (umask > 0) else acc))

# Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
def xa_xao6_pairs_to_map[V](pairs: XaCompStrAlist[V], mp: dict[str, V]) -> dict[str, V]:
    if (pairs is None):
        return mp
    else:
        p = head(pairs)
        return xa_xao6_pairs_to_map(tail(pairs), map_put(mp, string_downcase(head(p)), tail(p)))

# Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
def xa_xao6_collect_uchk(mod):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return {}
    else:
        return xa_xao6_pairs_to_map(xa_xao_collect_checked_uniq(map_keys(globs), globs, None), {})

# Collect exported functions' required capability bitmasks into a map for `XAO7`.
def xa_xao6_collect_cexp(names, mod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        low = string_downcase(fname)
        globs = xa_cmod_xcmglobs(mod)
        xhit = (None if (globs is None) else xa_sb_get((" ?xf " + low), globs))
        xmask = (0 if (xhit is None) else tail(xhit))
        fchit = xa_sb_get(fname, xa_cmod_fncaps(mod))
        dcaps = (None if ((fchit is None) or (tail(fchit) is None)) else head(tail(fchit)))
        cmask = (xmask | xa_caps_to_mask(dcaps))
        return xa_xao6_collect_cexp(tail(names), mod, (map_put(acc, low, cmask) if (cmask > 0) else acc))

# Collect caller-checked extern capability bitmasks into a map for `XAO7`.
def xa_xao6_collect_cchk(mod):
    globs = xa_cmod_xcmglobs(mod)
    if (globs is None):
        return {}
    else:
        return xa_xao6_pairs_to_map(xa_xao_collect_checked_caps(map_keys(globs), globs, None), {})

# Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
def xa_xao6_glob_flag_p(mod, key):
    globs = xa_cmod_xcmglobs(mod)
    hit = (None if (globs is None) else xa_sb_get(key, globs))
    return (al_bool((not (hit is None))) and al_equal(tail(hit), 1))

# Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
def xa_xao7_build_cdata_map(defs, mp):
    if (defs is None):
        return mp
    else:
        d = head(defs)
        return xa_xao7_build_cdata_map(tail(defs), map_put(mp, head(d), tail(d)))

# Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
def xa_xao7_pack_btbl_field(sym_2, cmap, clen, need, acc):
    off = cmap.get(sym_2)
    if (not (off is None)):
        if ((off >= 0) and (al_wrap((off + need)) <= clen)):
            return cons(bytes_u32(off), acc)
        else:
            raise RuntimeError(("Malformed XAO7 BTBL local .cdata offset: " + sym_2))
    else:
        return cons(sym_2, cons(bytes_u32(al_len(sym_2)), cons(bytes_u32(4294967295), acc)))

# Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
def xa_xao7_pack_btbl_funs(names, mod, cmap, clen, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod)))
        fid = head(frec)
        clbl = xa_clo_lbl_of(fid, fname, mod)
        elbl = xa_obj_sym("xen_", fid, mod)
        __th_1 = acc
        __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1)
        __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2)
        return xa_xao7_pack_btbl_funs(tail(names), mod, cmap, clen, __th_3)

# Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
def xa_xao7_pack_btbl_lams(items, mod, cmap, clen, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(head(it), 0) and pairp(tail(it)) and stringp(nth(1, it))):
            clbl = nth(1, it)
            fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod))
            if (fid is None):
                return xa_xao7_pack_btbl_lams(tail(items), mod, cmap, clen, acc)
            else:
                elbl = xa_obj_sym("xen_", fid, mod)
                __th_1 = acc
                __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1)
                __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2)
                return xa_xao7_pack_btbl_lams(tail(items), mod, cmap, clen, __th_3)
        else:
            return xa_xao7_pack_btbl_lams(tail(items), mod, cmap, clen, acc)

# Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
def xa_xao7_format(objid, initsym, is_rt, tres, gres, mres, cres, expnames, mod, is_a64, user_text_end):
    tb = nth(1, tres)
    tdefs = nth(2, tres)
    trels0 = nth(3, tres)
    gb = nth(1, gres)
    gdefs = nth(2, gres)
    mb = nth(1, mres)
    mdefs = nth(2, mres)
    cb = nth(1, cres)
    cdefs = nth(2, cres)
    crels = nth(3, cres)
    rt = (
        is_rt
        if al_truthy(is_rt)
        else (
            True
            if al_equal(objid, "_runtime")
            else (
                True
                if al_equal(objid, "rt")
                else (True if al_equal(objid, "runtime") else xa_xao6_has_start_def(tdefs))
            )
        )
    )
    has_pfx = (xa_xao6_obj_has_local_pfx(objid) if (not al_truthy(rt)) else None)
    td_pr = xa_xao6_split_defs_loop(tdefs, objid, has_pfx, 0, al_len(tb), {}, None)
    gd_pr = xa_xao6_split_defs_loop(gdefs, objid, has_pfx, 1, al_len(gb), tail(td_pr), None)
    md_pr = xa_xao6_split_defs_loop(mdefs, objid, has_pfx, 2, al_len(mb), tail(gd_pr), None)
    cd_res = xa_xao6_split_cdata_defs_loop(cdefs, objid, has_pfx, al_len(cb), tail(md_pr), {}, None, None)
    lm4 = nth(2, cd_res)
    xclo_map = nth(3, cd_res)
    trels = (xa_xao6_pack_a64_trels(trels0, None) if al_truthy(is_a64) else trels0)
    ir1 = xa_xao6_intern_rels_loop(trels, lm4, {}, None, 0, None)
    ir2 = xa_xao6_intern_rels_loop(crels, lm4, nth(1, ir1), nth(2, ir1), nth(3, ir1), None)
    tr_bin = (
        xa_xao6_pack_rel_pairs_a64(nth(0, ir1))
        if al_truthy(is_a64)
        else xa_xao6_pack_rel_pairs(nth(0, ir1))
    )
    cr_bin = xa_xao6_pack_rel_pairs(nth(0, ir2))
    srev2 = nth(2, ir2)
    rs_bin = ("" if (srev2 is None) else xa_xao6_pack_syms_loop(reverse(srev2), None))
    ex_bin = ("" if (expnames is None) else xa_xao6_pack_exports_loop(expnames, mod, lm4, xclo_map, None))
    cmap = xa_xao7_build_cdata_map(cdefs, {})
    bt_acc0 = xa_xao7_pack_btbl_funs(xa_cmod_xcmfunord(mod), mod, cmap, al_len(cb), None)
    bt_acc1 = xa_xao7_pack_btbl_lams(xa_cmod_xcmdata(mod), mod, cmap, al_len(cb), bt_acc0)
    bt_bin = ("" if (bt_acc1 is None) else bytes_concat(reverse(bt_acc1)))
    ute_u32 = (4294967295 if (user_text_end is None) else user_text_end)
    td_bin = head(td_pr)
    gd_bin = head(gd_pr)
    md_bin = head(md_pr)
    cd_bin = nth(0, cd_res)
    xc_bin = nth(1, cd_res)
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    ue_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uexp(pubs, xa_cmod_utbl(mod), {}))
    uc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uchk(mod))
    ce_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cexp(pubs, mod, {}))
    cc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cchk(mod))
    eff_esc = xa_xao6_glob_flag_p(mod, " ?xe ")
    pure_ind = xa_xao6_glob_flag_p(mod, " ?xi ")
    init_s = (initsym if al_truthy(initsym) else "")
    flags = ((1 if al_truthy(rt) else 0) | ((2 if al_truthy(initsym) else 0) | ((4 if al_truthy(eff_esc) else 0) | ((8 if al_truthy(pure_ind) else 0) | (16 if al_truthy(is_a64) else 0)))))
    return bytes_concat(
        [
            "XAO7",
            bytes_u32(flags),
            bytes_u32(al_len(objid)),
            bytes_u32(al_len(init_s)),
            bytes_u32(al_len(tb)),
            bytes_u32(al_len(gb)),
            bytes_u32(al_len(mb)),
            bytes_u32(al_len(cb)),
            bytes_u32(al_len(td_bin)),
            bytes_u32(al_len(gd_bin)),
            bytes_u32(al_len(md_bin)),
            bytes_u32(al_len(cd_bin)),
            bytes_u32(al_len(tr_bin)),
            bytes_u32(al_len(cr_bin)),
            bytes_u32(al_len(rs_bin)),
            bytes_u32(al_len(ex_bin)),
            bytes_u32(al_len(xc_bin)),
            bytes_u32(al_len(ue_bin)),
            bytes_u32(al_len(uc_bin)),
            bytes_u32(al_len(ce_bin)),
            bytes_u32(al_len(cc_bin)),
            bytes_u32(al_len(bt_bin)),
            bytes_u32(ute_u32),
            objid,
            init_s,
            tb,
            gb,
            mb,
            cb,
            td_bin,
            gd_bin,
            md_bin,
            cd_bin,
            tr_bin,
            cr_bin,
            rs_bin,
            ex_bin,
            xc_bin,
            ue_bin,
            uc_bin,
            ce_bin,
            cc_bin,
            bt_bin
        ]
    )

# Compile one x86-64 incremental module with externs and cross-module interface items into either `XAO1` text or `XAO7` binary.
# !caps: (!jit !io !try)
def xa_compile_xao_core_fmt(forms0, objid, extalist, forcehooks, ifitems, xao7_p):
    ifm = xa_xif_pick_item_metas(ifitems, None)
    mforms = xa_expand_program_if(forms0, ifm)
    _pchk = xa_check_pure_syntax(mforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0b = (
        xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod0 = xa_cmod_upd(mod0b, _objpfx, objid)
    mod0e = xa_xao_seed_externs(extalist, mod0)
    mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, mod0e)
    mod1 = (
        mod1a
        if (not (xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a)) is None))
        else xa_xao_seed_externs([cons("xa-std-proper-list-p", 1)], mod1a)
    )
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None))
    mod1s0 = xa_shake_mod(mod1u, None)
    mod1s = (
        mod1s0
        if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u))
        else xa_check_fn_caps_mod(mod1s0, None)
    )
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    inltbl = xa_build_inline_tbl_mod(mod1ty, None)
    mod1b = xa_cmod_upd(mod1ty, _inline, inltbl)
    mod2 = xa_compile_defuns_loop(xa_cmod_xcmfunord(mod1b), mod1b)
    mod3 = xa_compile_lambdas_loop(mod2)
    bt_end_lbl = (objid + "xbt_end")
    mod3b = xa_emit(mod3, label(bt_end_lbl))
    mod4 = xa_xao_opt_hooks(mod3b, forcehooks)
    initlbl = ("xa_init_" + objid)
    mod5 = xa_compile_init_program_as(initlbl, mod4)
    optcode = xa_peephole_for_mod(reverse(xa_cmod_xcmcode(mod5)), mod5)
    tres0 = (xa_xao_enc_text_bin(optcode) if al_truthy(xao7_p) else xa_xao_enc_text(optcode))
    ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None)
    user_text_end = head(ute_pr)
    tres = [nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)]
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3)
    gres = (xa_xao_enc_data_bin(reverse(g4)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(g4)))
    m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None)
    mres = (xa_xao_enc_data_bin(reverse(m1)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(m1)))
    c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None)
    c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1)
    c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2)
    c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3)
    c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4)
    cres = (xa_xao_enc_data_bin(reverse(c5)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(c5)))
    expnames = xa_export_names_for(mod5)
    if al_truthy(xao7_p):
        return xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, None, user_text_end)
    else:
        return xa_xao_format(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)

# Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
def xa_xao_std_conflict(std, defs):
    if (std is None):
        return None
    else:
        f = head(std)
        if (pairp(f) and pairp(tail(f)) and symbolp(nth(1, f))):
            nm = string_downcase(str(nth(1, f)))
            if (al_truthy(xa_prep_std_name_p(nm)) and al_truthy(xa_sb_has_p(nm, defs))):
                return nm
            else:
                return xa_xao_std_conflict(tail(std), defs)
        else:
            return xa_xao_std_conflict(tail(std), defs)

# Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
# self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
def xa_xao_chk_reserved_defs(forms):
    if (xa_xao_has_xa_def_p(forms) is None):
        return True
    else:
        defs = xa_prep_user_std_defs(forms, None)
        std = xa_std_embedded_forms()
        pdef = xa_prep_first_private_def(forms, xa_prep_std_private_names(std, None))
        conflict = (None if (defs is None) else xa_xao_std_conflict(std, defs))
        if al_truthy(pdef):
            raise RuntimeError(("Reserved internal name: " + pdef))
        elif (al_truthy(conflict) and al_truthy(xa_prep_std_missing(std, defs))):
            raise RuntimeError(("Reserved internal name: " + conflict))
        else:
            return True

# Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
def xa_xao_has_xa_def_p(forms):
    if (forms is None):
        return None
    else:
        f = head(forms)
        nm = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and
                symbolp(head(f)) and
                pairp(tail(f)) and
                al_truthy(xa_prep_def_head_p(string_downcase(str(head(f))))))
            else None
        )
        ns = ("" if (nm is None) else string_downcase(str(nm)))
        if ((al_len(ns) >= 3) and al_equal(al_sub(ns, 0, 3), "xa-")):
            return True
        else:
            return xa_xao_has_xa_def_p(tail(forms))

# Compile one x86-64 module into text-format `XAO1` object representation.
# !caps: (!jit !io !try)
def xa_compile_xao_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None)

# Compile one x86-64 module into compact binary `XAO7` object representation.
# !caps: (!jit !io !try)
def xa_compile_xao7_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_core_fmt(forms0, objid, extalist, forcehooks, ifitems, True)

# Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO1` text object.
def xa_compile_rt_xao():
    rtcode = reverse(xa_rt_emit_all_code_onto(None))
    rtdata = reverse(xa_rt_emit_all_data_onto(None))
    tres = xa_xao_enc_text(rtcode)
    gres = [0, "", None, None]
    mres = [0, "", None, None]
    cres = xa_xao_enc_data(rtdata)
    return xa_xao_format("_runtime", "NONE", tres, gres, mres, cres, None, xa_cmod_new(), 0)

# Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO7` binary object.
def xa_compile_rt_xao7():
    rtcode = reverse(xa_rt_emit_all_code_onto(None))
    rtdata = reverse(xa_rt_emit_all_data_onto(None))
    tres = xa_xao_enc_text_bin(rtcode)
    gres = [0, "", None, None]
    mres = [0, "", None, None]
    cres = xa_xao_enc_data_bin(rtdata)
    return xa_xao7_format("_runtime", None, True, tres, gres, mres, cres, None, xa_cmod_new(), None, 0)

# Compile the embedded standard library into a linkable `std_` `XAO1` text object with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao():
    return xa_compile_xao_core(xa_std_embedded_forms(), "std_", None, True, None)

# Compile the embedded standard library into a linkable `std_` `XAO7` binary object with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao7():
    return xa_compile_xao7_core(xa_std_embedded_forms(), "std_", None, True, None)

# Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
def xa_xao_chk_extalist(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        raise RuntimeError("Malformed XAO externs list")
    else:
        e = head(xs)
        if (not pairp(e)):
            raise RuntimeError("Malformed XAO externs entry")
        else:
            k = head(e)
            v = tail(e)
            kok = ((symbolp(k) and al_bool((not (k is None)))) or stringp(k))
            vok = (True if numberp(v) else ((lambda r: (numberp(r) or (pairp(r) and (numberp(head(r)) and numberp(tail(r))))))(tail(v)) if (pairp(v) and numberp(head(v))) else None))
            if (al_truthy(kok) and al_truthy(vok)):
                return xa_xao_chk_extalist(tail(xs))
            else:
                raise RuntimeError("Malformed XAO externs entry")

# Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
def xa_xao_chk_ifitems(xs):
    if (xs is None):
        return True
    elif (not pairp(xs)):
        raise RuntimeError("Malformed XAO interface items")
    else:
        it = head(xs)
        if al_truthy(xa_xif_item_kind_p(it, "xif-meta")):
            if (pairp(tail(it)) and
                (tail(tail(it)) is None) and
                al_truthy((
                    lambda m:
                        (
                            (
                                (
                                    lambda mh:
                                        (
                                            True
                                            if al_equal(mh, "__xa_struct_meta")
                                            else (
                                                True
                                                if al_equal(mh, "__xa_data_meta")
                                                else (xa_ta_valid_meta_p(m) if al_equal(mh, "__xa_type_meta") else None)
                                            )
                                        )
                                )(string_downcase(str(head(m))))
                                if symbolp(head(m))
                                else None
                            )
                            if pairp(m)
                            else None
                        )
                )(nth(1, it)))):
                return xa_xao_chk_ifitems(tail(xs))
            else:
                raise RuntimeError("Malformed XAO interface meta item")
        elif al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            if (pairp(tail(it)) and
                pairp(tail(tail(it))) and
                pairp(tail(tail(tail(it)))) and
                (tail(tail(tail(tail(it)))) is None) and
                stringp(nth(1, it)) and
                numberp(nth(2, it)) and
                al_truthy((
                    lambda st:
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                lambda hdn:
                                                    (symbolp(hdn) and al_equal(string_downcase(str(hdn)), string_downcase(nth(1, it))))
                                            )(xa_def_hdr_name(nth(1, st)))
                                            if pairp(tail(tail(st)))
                                            else None
                                        )
                                        if pairp(tail(st))
                                        else None
                                    )
                                    if al_truthy((lambda sh: (al_equal(sh, "def") or al_equal(sh, "defun")))(string_downcase(str(head(st)))))
                                    else None
                                )
                                if symbolp(head(st))
                                else None
                            )
                            if pairp(st)
                            else None
                        )
                )(nth(3, it)))):
                return xa_xao_chk_ifitems(tail(xs))
            else:
                raise RuntimeError("Malformed XAO interface sig item")
        elif al_truthy(xa_xif_item_kind_p(it, "xif-ustd")):
            if (pairp(tail(it)) and
                (tail(tail(it)) is None) and
                stringp(nth(1, it)) and
                (al_len(nth(1, it)) > 0)):
                return xa_xao_chk_ifitems(tail(xs))
            else:
                raise RuntimeError("Malformed XAO interface ustd item")
        else:
            raise RuntimeError("Unknown XAO interface item")

# Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
def xa_xao_unpack_extforms(extforms):
    if (extforms is None):
        return cons(None, None)
    elif (not pairp(extforms)):
        raise RuntimeError("Malformed XAO extforms")
    elif (tail(extforms) is None):
        _ok = xa_xao_chk_extalist(head(extforms))
        return cons(head(extforms), None)
    elif (pairp(tail(extforms)) and (tail(tail(extforms)) is None)):
        _ok1 = xa_xao_chk_extalist(head(extforms))
        _ok2 = xa_xao_chk_ifitems(head(tail(extforms)))
        return cons(head(extforms), head(tail(extforms)))
    else:
        raise RuntimeError("Malformed XAO extforms: unexpected trailing forms")

# Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO1` text object.
# !caps: (!jit !io !try)
def xa_compile_xao(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_core(forms, objid, head(u), None, tail(u))

# Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO7` binary object.
# !caps: (!jit !io !try)
def xa_compile_xao7(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao7_core(forms, objid, head(u), None, tail(u))

# Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
def xa_xao_fmt_rels_a64(rels, acc):
    if (rels is None):
        return acc
    else:
        r = head(rels)
        ln = xa_cat5(nth(0, r), " ", str(nth(1, r)), " ", (xa_xao_esc(nth(2, r)) + "\n"))
        return xa_xao_fmt_rels_a64(tail(rels), cons(ln, acc))

# Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
def xa_xao_format_a64(objid, initsym, tres, gres, mres, cres, expnames, mod, user_text_end):
    a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None)
    a0a = cons("ARCH aarch64\n", a0)
    a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0a)
    a2 = cons(xa_cat3("TEXT_LEN ", str(head(tres)), "\n"), a1)
    a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
    a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3)
    a5 = xa_xao_fmt_rels_a64(nth(3, tres), a4)
    a6 = cons(xa_cat3("GDATA_LEN ", str(head(gres)), "\n"), a5)
    a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
    a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7)
    a8b = cons(xa_cat3("MDATA_LEN ", str(head(mres)), "\n"), a8)
    a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
    a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c)
    a9 = cons(xa_cat3("CDATA_LEN ", str(head(cres)), "\n"), a8d)
    a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
    a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10)
    a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11)
    a13 = xa_xao_fmt_exports(expnames, mod, a12)
    a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod), mod, a13)
    a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod), mod, a13b)
    a13d = xa_xao_fmt_user_text_end(user_text_end, a13c)
    pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None)
    __th_1 = a13d
    __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod), __th_1)
    __th_3 = xa_xao_fmt_uniq_checked(mod, __th_2)
    __th_4 = xa_xao_fmt_cap_exports(pubs, mod, __th_3)
    __th_5 = xa_xao_fmt_cap_checked(mod, __th_4)
    __th_6 = xa_xao_fmt_glob_flag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
    __th_7 = xa_xao_fmt_glob_flag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
    __th_8 = cons("END\n", __th_7)
    return xa_join_rev(__th_8)

# Extract non-scalar return counts from sibling `xif-sig` interface stubs so AArch64 AIR lowering knows extern MV arities.
def xa_xao_a64_mv_ret_map(items, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            nm = string_downcase(nth(1, it))
            stub = nth(3, it)
            sig = xa_split_defun_sig(tail(tail(tail(stub))))
            rawret = (nth(1, sig) if al_truthy(head(sig)) else None)
            rc = (xa_air_l_ret_count_from_type(rawret) if al_truthy(head(sig)) else 1)
            sname = (string_downcase(str(nth(1, stub))) if (pairp(tail(stub)) and symbolp(nth(1, stub))) else nm)
            acc1 = (xa_sb_put(nm, rc, acc) if (not al_equal(rc, 1)) else acc)
            acc2 = (xa_sb_put(sname, rc, acc1) if ((not al_equal(rc, 1)) and (not al_equal(sname, nm))) else acc1)
            return xa_xao_a64_mv_ret_map(tail(items), acc2)
        else:
            return xa_xao_a64_mv_ret_map(tail(items), acc)

# Build the extern `(arity retcnt capmask)` signature table consumed by AArch64 AIR lowering.
def xa_xao_a64_ext_sigs_loop(extlist, local_set, mv_ret_map, acc):
    if (extlist is None):
        return acc
    else:
        ent = head(extlist)
        sym_2 = head(ent)
        raw = tail(ent)
        ar = (head(raw) if pairp(raw) else raw)
        rest = (tail(raw) if pairp(raw) else 0)
        cmask0 = (tail(rest) if pairp(rest) else 0)
        cmask = (cmask0 if numberp(cmask0) else 0)
        nm = xa_xao_ext_name(sym_2)
        if (not (xa_sb_get(nm, local_set) is None)):
            return xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, acc)
        else:
            mvh = xa_sb_get(nm, mv_ret_map)
            rc = (1 if (mvh is None) else tail(mvh))
            return xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, xa_sb_put(nm, [ar, rc, cmask], acc))

# Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
def xa_xao_a64_ext_lbls_loop(extlist, local_set, acc):
    if (extlist is None):
        return acc
    else:
        ent = head(extlist)
        sym_2 = head(ent)
        raw = tail(ent)
        ar = (head(raw) if pairp(raw) else raw)
        nm = xa_xao_ext_name(sym_2)
        if (not (xa_sb_get(nm, local_set) is None)):
            return xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, acc)
        else:
            return xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, xa_sb_put(nm, [("xfn:" + nm), ("xclo:" + nm), ar], acc))

# Overlay local module function labels on top of the extern label map so local definitions shadow externs.
def xa_xao_a64_overlay_map[Tk, Tv](keys: list[Tk], src: dict[Tk, Tv], dst: dict[Tk, Tv]) -> dict[Tk, Tv]:
    if (keys is None):
        return dst
    else:
        k = head(keys)
        h = xa_sb_get(k, src)
        return xa_xao_a64_overlay_map(tail(keys), src, (dst if (h is None) else xa_sb_put(k, tail(h), dst)))

# Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
def xa_xao_opt_hooks_a64(local_set, force_2):
    if (not (al_truthy(force_2) or (not (xa_sb_get("xa-std-parse-lisp", local_set) is None)))):
        return None
    else:
        return [
            [sym("lbl"), "xfn___xa_parse_lisp"],
            [sym("b"), "xfn:xa-std-parse-lisp"],
            [sym("lbl"), "xfn___xa_format_sexp"],
            [sym("b"), "xfn:xa-std-format-sexp"],
            [sym("lbl"), "xfn___xa_format_program"],
            [sym("b"), "xfn:xa-std-format-program"],
            [sym("lbl"), "xfn___xa_sort_keys"],
            [sym("b"), "xfn:xa-std-sort-keys"],
            [sym("lbl"), "xfn___xa_f64_parse"],
            [sym("b"), "xfn:xa-std-f64-parse"]
        ]

# Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
# !caps: (!jit !io !try)
def xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, xao7_p):
    ifm = xa_xif_pick_item_metas(ifitems, None)
    mforms = xa_expand_program_if(forms0, ifm)
    _pchk = xa_check_pure_syntax(mforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0b = (
        xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod0 = xa_cmod_upd(mod0b, _objpfx, objid)
    mod0e = xa_xao_seed_externs(extalist, mod0)
    mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, mod0e)
    mod1 = (
        mod1a
        if (not (xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a)) is None))
        else xa_xao_seed_externs([cons("xa-std-proper-list-p", 1)], mod1a)
    )
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None))
    mod1s0 = xa_shake_mod(mod1u, None)
    mod1s = (
        mod1s0
        if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u))
        else xa_check_fn_caps_mod(mod1s0, None)
    )
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None)
    extalist1 = (
        extalist
        if (not (xa_sb_get("xa-std-proper-list-p", local_set) is None))
        else cons(cons("xa-std-proper-list-p", 1), extalist)
    )
    mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, {})
    ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, {})
    fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, {})
    top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, ("xa_top_" + objid), 0)
    lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, [("xao_" + objid), True, ext_sigs])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn)
    fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext)
    fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0)
    lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(mod1ty), xa_cmod_xcmdata(mod1ty))
    cmod0b = xa_be_a64_cmod_set_data(mod1ty, lam_dacc)
    data_map = xa_be_a64_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    lfuncs = xa_air_mod_funcs(lmod)
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    u_res = xa_be_a64_compile_mod_loop_opts(head(f_sp), fn_lbl_map, data_map, cmod0b, None, None, None)
    u_pl = (raise_err(tail(u_res)) if al_truthy(xa_air_err_p(u_res)) else tail(u_res))
    u_irs = nth(0, u_pl)
    cmod0c1 = xa_be_a64_cmod_reset_code(nth(1, u_pl))
    t_res = (
        xa_air_ok([None, cmod0c1])
        if (tail(f_sp) is None)
        else xa_be_a64_compile_mod_loop_opts(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None, None)
    )
    t_pl = (raise_err(tail(t_res)) if al_truthy(xa_air_err_p(t_res)) else tail(t_res))
    t_irs = nth(0, t_pl)
    cmod0c = xa_be_a64_cmod_reset_code(nth(1, t_pl))
    hook_ir = xa_xao_opt_hooks_a64(local_set, forcehooks)
    initlbl = ("xa_init_" + objid)
    ipr = xa_be_a64_init_program_ir_as(initlbl, True, cmod0c, top_fn, fn_lbl_map)
    mod5 = head(ipr)
    init_ir = tail(ipr)
    bt_end_lbl = (objid + "xbt_end")
    code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_be_a64_flatten_irs(t_irs, cons([sym("lbl"), bt_end_lbl], xa_be_a64_flatten_irs(u_irs, None)))
            )
        )
    )
    tres0 = (
        xa_be_a64_enc_text_xao_bin(code_forms)
        if al_truthy(xao7_p)
        else xa_be_a64_enc_text_xao(code_forms)
    )
    ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None)
    user_text_end = head(ute_pr)
    tres = [nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)]
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3)
    ga = xa_be_a64_x86data_to_a64_loop(reverse(g4), None)
    gres = (xa_be_a64_enc_data_xao_bin(ga) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(ga))
    m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None)
    ma = xa_be_a64_x86data_to_a64_loop(reverse(m1), None)
    mres = (xa_be_a64_enc_data_xao_bin(ma) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(ma))
    c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None)
    c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1)
    c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2)
    c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3)
    c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4)
    ca = xa_be_a64_x86data_to_a64_loop(reverse(c5), None)
    cres = (xa_be_a64_enc_data_xao_bin(ca) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(ca))
    expnames = xa_export_names_for(mod5)
    if al_truthy(xao7_p):
        return xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, True, user_text_end)
    else:
        return xa_xao_format_a64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)

# Compile one AArch64 module into `XAO1` text format.
# !caps: (!jit !io !try)
def xa_compile_xao_a64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None)

# Compile one AArch64 module into `XAO7` binary format.
# !caps: (!jit !io !try)
def xa_compile_xao7_a64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, True)

# Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
def xa_compile_rt_xao_a64_fmt(xao7_p):
    rt_pr = xa_air_rt_full_mod_and_lbl_map("aarch64")
    rt_mod = head(rt_pr)
    rt_fn_lbl_map = tail(rt_pr)
    cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_")
    rt_res = xa_be_a64_compile_mod_par_opts(rt_mod, rt_fn_lbl_map, cmod0, None, True, None, None)
    rt_pl = (raise_err(tail(rt_res)) if al_truthy(xa_air_err_p(rt_res)) else tail(rt_res))
    rt_irs = nth(0, rt_pl)
    cmod1 = xa_be_a64_cmod_reset_code(nth(1, rt_pl))
    rt_code = reverse(xa_be_a64_flatten_irs(rt_irs, xa_rev_prepend(xa_be_a64_trampoline_ir(), None)))
    bclo_refs = map_keys(xa_air_rt_bclo_table())
    extra_c = xa_be_a64_x86data_to_a64_loop(
        reverse(
            xa_rev_prepend(
                reverse(xa_cmod_xcmdata(cmod1)),
                xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod1)), cmod1, None)
            )
        ),
        None
    )
    rt_data0 = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, None), extra_c)
    def_lbls = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_be_a64_collect_lbls_into(rt_data0, __th_2)
            )(xa_be_a64_collect_lbls_into(rt_code, __th_1))
    )(xa_sb_put("xa_bss_base", True, {}))
    jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
    rt_data = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms), extra_c)
    tres = (xa_be_a64_enc_text_xao_bin(rt_code) if al_truthy(xao7_p) else xa_be_a64_enc_text_xao(rt_code))
    gres = [0, "", None, None]
    mres = [0, "", None, None]
    cres = (xa_be_a64_enc_data_xao_bin(rt_data) if al_truthy(xao7_p) else xa_be_a64_enc_data_xao(rt_data))
    if al_truthy(xao7_p):
        return xa_xao7_format("_runtime", None, True, tres, gres, mres, cres, None, xa_cmod_new(), True, 0)
    else:
        return xa_xao_format_a64("_runtime", "NONE", tres, gres, mres, cres, None, xa_cmod_new(), 0)

# Compile the AArch64 runtime into `XAO1` text format.
def xa_compile_rt_xao_a64():
    return xa_compile_rt_xao_a64_fmt(None)

# Compile the AArch64 runtime into `XAO7` binary format.
def xa_compile_rt_xao7_a64():
    return xa_compile_rt_xao_a64_fmt(True)

# Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao_a64():
    return xa_compile_xao_a64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao7_a64():
    return xa_compile_xao7_a64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
# !caps: (!jit !io !try)
def xa_compile_xao_a64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_a64_core(forms, objid, head(u), None, tail(u))

# Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
# !caps: (!jit !io !try)
def xa_compile_xao7_a64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao7_a64_core(forms, objid, head(u), None, tail(u))

# Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
# when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
def xa_xao_opt_hooks_air_x64(local_set, force_2):
    if (not (al_truthy(force_2) or (not (xa_sb_get("xa-std-parse-lisp", local_set) is None)))):
        return None
    else:
        return reverse(
            xa_asm(
                None,
                label("xfn___xa_parse_lisp"),
                jmp("xfn:xa-std-parse-lisp"),
                label("xfn___xa_format_sexp"),
                jmp("xfn:xa-std-format-sexp"),
                label("xfn___xa_format_program"),
                jmp("xfn:xa-std-format-program"),
                label("xfn___xa_sort_keys"),
                jmp("xfn:xa-std-sort-keys"),
                label("xfn___xa_f64_parse"),
                jmp("xfn:xa-std-f64-parse")
            )
        )

# Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
def xa_air_xao_x64_flatten_irs(irs, mod, acc):
    if (irs is None):
        return acc
    else:
        opt = xa_peephole_for_mod(head(irs), mod)
        return xa_air_xao_x64_flatten_irs(tail(irs), mod, xa_rev_prepend(opt, acc))

# Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
# accumulator, using M4b's buffer-based quote emitter so AIR XAO7 init never reaches the legacy code generator.
def xa_air_xao_x64_quotes_buf(wquos, qenv, acc):
    if (wquos is None):
        return acc
    else:
        ent = tail(head(wquos))
        qlbl = xa_init_qenv_lbl("xq_", head(ent), al_at(qenv, 3))
        a1 = xa_init_emit_qval_buf(tail(ent), 0, qenv, acc)
        return xa_air_xao_x64_quotes_buf(tail(wquos), qenv, xa_asm(a1, mov_ripr(qlbl, 0)))

# Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
# a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
# the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
# any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
# 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
def xa_air_xao_x64_init_ir_as(initlbl, allowskip, cmod, top_fn, fn_lbl_map):
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    pi = xa_init_preintern_quotes(reverse(xa_cmod_xcmquos(qmod0)), 0, 0, 0, None, qmod0)
    smod2 = nth(3, pi)
    objpfx = xa_cmod_xcmobjpfx(smod2)
    qenv = [xa_cmod_xcmsyms(smod2), xa_cmod_xcmstrs(smod2), xa_cmod_xcmbigs(smod2), objpfx]
    nslots0 = (3 + nth(0, pi))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    buf = xa_asm(None, label(initlbl))
    buf_2 = xa_rt_pro_with(nslots, 0, buf)
    buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2)
    buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3)
    buf_5 = xa_air_xao_x64_quotes_buf(nth(2, pi), qenv, buf_4)
    has_top = (True if (not (xa_cmod_xcmtops(smod2) is None)) else xa_sb_has_p(top_fn, fn_lbl_map))
    topcode = (xa_asm(None, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map))) if al_truthy(has_top) else None)
    split_p = (al_bool((xa_cmod_sandbox_p(smod2) is None)) if al_truthy(allowskip) else None)
    tpr = (xa_emit_init_topcode(topcode, allowskip, smod2, buf_5) if (not al_truthy(split_p)) else (cons(buf_5, smod2) if (topcode is None) else xa_emit_init_topcode(topcode, True, smod2, xa_rt_pro_with(nslots, 0, xa_asm(xa_rt_epi_onto(buf_5), label(("xa_top_" + objpfx)))))))
    smod2b = tail(tpr)
    buf_6 = xa_rt_epi_onto(head(tpr))
    opt = xa_peephole_for_mod(reverse(buf_6), smod2b)
    smod3 = xa_cmod_upd(smod2b, _code, None)
    return cons(smod3, opt)

# Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
# the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
def xa_air_xao_x64_par_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    cmod = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    m0 = xa_cmod_upd(
        cmod,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    return xa_be_x64_compile_mod_loop_opts(chunk_funcs, fn_lbl_map, data_map, m0, None, None, None)

# Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
# symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
def xa_air_xao_x64_par_merge(res_vec, idx, nchunks, cmod, new_id, irs_rev, syms, symord, strs, strord, bigs, bigord, quos, data):
    if (idx >= nchunks):
        return xa_air_ok(
            [
                reverse(irs_rev),
                xa_cmod_upd(
                    cmod,
                    _code,
                    None,
                    _cold,
                    None,
                    _id,
                    new_id,
                    _syms,
                    syms,
                    _symord,
                    symord,
                    _strs,
                    strs,
                    _strord,
                    strord,
                    _bigs,
                    bigs,
                    _bigord,
                    bigord,
                    _quos,
                    quos,
                    _data,
                    data
                )
            ]
        )
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            return cr
        else:
            pl = tail(cr)
            cirs = nth(0, pl)
            cm = nth(1, pl)
            csymord = xa_cmod_xcmsymord(cm)
            cstrord = xa_cmod_xcmstrord(cm)
            cbigord = xa_cmod_xcmbigord(cm)
            return xa_air_xao_x64_par_merge(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, xa_rev_prepend(cirs, irs_rev), xa_par_merge_intern_map(csymord, syms), xa_append_fast(csymord, symord), xa_par_merge_intern_map(cstrord, strs), xa_append_fast(cstrord, strord), xa_par_merge_intern_map(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(xa_cmod_xcmquos(cm), quos), xa_append_fast(xa_cmod_xcmdata(cm), data))

# Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
# else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
def xa_air_xao_x64_compile_par(funcs, mod_data, fn_lbl_map, data_map, cmod):
    nfuncs = xa_list_len(funcs)
    if (nfuncs < 32):
        return xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, None, None, None)
    else:
        cmodp = (cmod if (mod_data is None) else xa_air_preintern_data_loop(mod_data, cmod))
        nworkers = 8
        q = al_div(nfuncs, nworkers)
        r = (nfuncs % nworkers)
        id0 = xa_cmod_xcmid(cmodp)
        tasks = xa_air_split_chunks_loop(funcs, 0, nworkers, q, r, id0, 10000000, cmodp, fn_lbl_map, data_map, None, None, None)
        res_vec = pmap_vec(xa_air_xao_x64_par_chunk, tasks)
        new_id = (id0 + ((nworkers + 1) * 10000000))
        return xa_air_xao_x64_par_merge(res_vec, 0, nworkers, cmodp, new_id, None, xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp))

# Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
# x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, xao7_p):
    ifm = xa_xif_pick_item_metas(ifitems, None)
    mforms = xa_expand_program_if(forms0, ifm)
    _pchk = xa_check_pure_syntax(mforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    mod0a = xa_cmod_new()
    mod0b = (
        xa_cmod_upd(mod0a, _o2, [None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        if (al_truthy(no_tc) or al_truthy(strict_tc))
        else mod0a
    )
    mod0 = xa_cmod_upd(mod0b, _objpfx, objid)
    mod0e = xa_xao_seed_externs(extalist, mod0)
    mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, mod0e)
    mod1 = (
        mod1a
        if (not (xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a)) is None))
        else xa_xao_seed_externs([cons("xa-std-proper-list-p", 1)], mod1a)
    )
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None))
    mod1s0 = xa_shake_mod(mod1u, None)
    mod1s = (
        mod1s0
        if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u))
        else xa_check_fn_caps_mod(mod1s0, None)
    )
    mod1f = xa_infer_fixparams(mod1s)
    mod1ty = xa_infer_types_mod(mod1f)
    local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None)
    extalist1 = (
        extalist
        if (not (xa_sb_get("xa-std-proper-list-p", local_set) is None))
        else cons(cons("xa-std-proper-list-p", 1), extalist)
    )
    mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, {})
    ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, {})
    fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, {})
    top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, ("xa_top_" + objid), 0)
    lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, [("xao_" + objid), True, ext_sigs])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn)
    fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext)
    fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, mod1ty)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    lfuncs = xa_air_mod_funcs(lmod)
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None)
    u_res = xa_air_xao_x64_compile_par(head(f_sp), mod_data, fn_lbl_map, data_map, cmod0b)
    u_pl = (raise_err(tail(u_res)) if al_truthy(xa_air_err_p(u_res)) else tail(u_res))
    u_irs = nth(0, u_pl)
    cmod0c1 = xa_cmod_upd(nth(1, u_pl), _code, None)
    t_res = (
        xa_air_ok([None, cmod0c1])
        if (tail(f_sp) is None)
        else xa_air_xao_x64_compile_par(tail(f_sp), mod_data, fn_lbl_map, data_map, cmod0c1)
    )
    t_pl = (raise_err(tail(t_res)) if al_truthy(xa_air_err_p(t_res)) else tail(t_res))
    t_irs = nth(0, t_pl)
    cmod0c = xa_cmod_upd(nth(1, t_pl), _code, None)
    hook_ir = xa_xao_opt_hooks_air_x64(local_set, forcehooks)
    initlbl = ("xa_init_" + objid)
    ipr = xa_air_xao_x64_init_ir_as(initlbl, True, cmod0c, top_fn, fn_lbl_map)
    mod5 = head(ipr)
    init_ir = tail(ipr)
    bt_end_lbl = (objid + "xbt_end")
    code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_air_xao_x64_flatten_irs(t_irs, mod5, xa_asm(xa_air_xao_x64_flatten_irs(u_irs, mod5, None), label(bt_end_lbl)))
            )
        )
    )
    tres0 = (xa_xao_enc_text_bin(code_forms) if al_truthy(xao7_p) else xa_xao_enc_text(code_forms))
    ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None)
    user_text_end = head(ute_pr)
    tres = [nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)]
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3)
    gres = (xa_xao_enc_data_bin(reverse(g4)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(g4)))
    m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None)
    mres = (xa_xao_enc_data_bin(reverse(m1)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(m1)))
    c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None)
    c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1)
    c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2)
    c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3)
    c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4)
    cres = (xa_xao_enc_data_bin(reverse(c5)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(c5)))
    expnames = xa_export_names_for(mod5)
    if al_truthy(xao7_p):
        return xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, None, user_text_end)
    else:
        return xa_xao_format(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)

# Compile one x86-64 AIR module into text-format `XAO1`.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None)

# Compile one x86-64 AIR module into binary `XAO7`.
# !caps: (!jit !io !try)
def xa_compile_xao7_air_x64_core(forms0, objid, extalist, forcehooks, ifitems):
    return xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, True)

# Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
# a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
def xa_compile_rt_xao_air_x64_fmt(xao7_p):
    rt_pr = xa_air_rt_full_mod_and_lbl_map("x86-64")
    rt_mod = head(rt_pr)
    rt_fn_lbl_map = tail(rt_pr)
    cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_")
    rt_dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(rt_mod), {})
    rt_res = xa_air_xao_x64_compile_par(xa_air_mod_funcs(rt_mod), xa_air_mod_data(rt_mod), rt_fn_lbl_map, rt_dm, cmod0)
    rt_pl = (raise_err(tail(rt_res)) if al_truthy(xa_air_err_p(rt_res)) else tail(rt_res))
    rt_irs = nth(0, rt_pl)
    cmod1 = xa_cmod_upd(nth(1, rt_pl), _code, None)
    need_init = (
        al_bool((not (xa_cmod_xcmquos(cmod1) is None))) or
        (
            al_bool((not (xa_cmod_xcmsymord(cmod1) is None))) or
            al_bool((not (xa_cmod_xcmbigord(cmod1) is None)))
        )
    )
    ipr = (
        xa_air_xao_x64_init_ir_as("xa_init__rt_", None, cmod1, "", {})
        if al_truthy(need_init)
        else cons(cmod1, None)
    )
    cmod2 = head(ipr)
    init_ir = tail(ipr)
    tramp_code = xa_append_fast(xa_air_m4b_trampoline_ir(), xa_air_m4b_jit_compat_ir())
    rt_code0 = xa_air_xao_x64_flatten_irs(rt_irs, cmod2, xa_rev_prepend(tramp_code, None))
    rt_code = reverse((xa_rev_prepend(init_ir, rt_code0) if al_truthy(need_init) else rt_code0))
    bclo_refs = map_keys(xa_air_rt_bclo_table())
    g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, None)
    g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(cmod2)), cmod2, g2)
    g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, g3)
    ec1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, None)
    ec2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, ec1)
    ec3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod2)), cmod2, ec2)
    extra_c = reverse(xa_rev_prepend(reverse(xa_cmod_xcmdata(cmod2)), ec3))
    rt_data0 = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), extra_c)
    def_lbls = xa_air_m4b_collect_data_lbls(rt_code, xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, None)))
    jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
    rt_data = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, jit_syms), extra_c)
    tres = (xa_xao_enc_text_bin(rt_code) if al_truthy(xao7_p) else xa_xao_enc_text(rt_code))
    gres = ([0, "", None, None] if (g4 is None) else (xa_xao_enc_data_bin(reverse(g4)) if al_truthy(xao7_p) else xa_xao_enc_data(reverse(g4))))
    mres = [0, "", None, None]
    cres = (xa_xao_enc_data_bin(rt_data) if al_truthy(xao7_p) else xa_xao_enc_data(rt_data))
    if al_truthy(xao7_p):
        return xa_xao7_format("_runtime", ("xa_init__rt_" if al_truthy(need_init) else None), True, tres, gres, mres, cres, None, xa_cmod_new(), None, 0)
    else:
        return xa_xao_format("_runtime", ("xa_init__rt_" if al_truthy(need_init) else "NONE"), tres, gres, mres, cres, None, xa_cmod_new(), 0)

# Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
def xa_compile_rt_xao_air_x64():
    return xa_compile_rt_xao_air_x64_fmt(None)

# Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
def xa_compile_rt_xao7_air_x64():
    return xa_compile_rt_xao_air_x64_fmt(True)

# Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao_air_x64():
    return xa_compile_xao_air_x64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_compile_stdlib_xao7_air_x64():
    return xa_compile_xao7_air_x64_core(xa_std_embedded_forms(), "std_", None, True, None)

# Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
# !caps: (!jit !io !try)
def xa_compile_xao_air_x64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao_air_x64_core(forms, objid, head(u), None, tail(u))

# Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
# !caps: (!jit !io !try)
def xa_compile_xao7_air_x64(forms, objid, extforms):
    u = xa_xao_unpack_extforms(extforms)
    return xa_compile_xao7_air_x64_core(forms, objid, head(u), None, tail(u))

# Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
def xa_xif_head_in_p(f, names):
    if (pairp(f) and symbolp(head(f))):
        hn = string_downcase(str(head(f)))
        return xa_xif_name_in_p(hn, names)
    else:
        return None

# Linear membership test for a lowercased string in a list of head names.
def xa_xif_name_in_p(hn, names):
    if (names is None):
        return None
    elif al_equal(hn, head(names)):
        return True
    else:
        return xa_xif_name_in_p(hn, tail(names))

# Filter a list of top-level forms down to those whose head symbol appears in `names`.
def xa_xif_pick(forms, names, acc):
    if (forms is None):
        return reverse(acc)
    else:
        return xa_xif_pick(tail(forms), names, (cons(head(forms), acc) if al_truthy(xa_xif_head_in_p(head(forms), names)) else acc))

# Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
def xa_xif_strip_params(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_xif_strip_params(tail(ps), cons(([head(p), nth(1, p)] if (pairp(p) and pairp(tail(p))) else p), acc))

# Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
def xa_xif_params_typed_p(ps):
    if (pairp(ps) is None):
        return None
    elif pairp(head(ps)):
        return True
    else:
        return xa_xif_params_typed_p(tail(ps))

# Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
def xa_xif_strip_ret_ref(rawret, fntpset):
    if (pairp(rawret) and
        al_truthy(xa_proper_list_p(rawret)) and
        pairp(tail(rawret)) and
        (tail(tail(rawret)) is None) and
        pairp(nth(1, rawret))):
        t0 = head(rawret)
        p0 = nth(1, rawret)
        res_is_tp = (al_bool((not (fntpset is None))) and al_bool((not (xa_sb_has_p("result", fntpset) is None))))
        ment_res = (xa_ret_mentions_result_p(p0) if (res_is_tp is None) else None)
        if (symbolp(t0) and
            (al_equal(string_downcase(str(t0)), "values") or
                al_equal(string_downcase(str(t0)), "fn") or
                al_equal(string_downcase(str(t0)), "struct") or
                al_equal(string_downcase(str(t0)), "?") or
                al_equal(string_downcase(str(t0)), "tuple") or
                al_equal(string_downcase(str(t0)), "future"))):
            return rawret
        elif (al_truthy(ment_res) or al_truthy(xa_ret_pred_head_p(p0))):
            return t0
        else:
            return rawret
    else:
        return rawret

# Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect vars.
def xa_xif_hdr_tpset(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        p = head(ps)
        if (symbolp(p) and (xa_sym_bang_p(p) is None)):
            return xa_xif_hdr_tpset(tail(ps), xa_avl_put(string_downcase(str(p)), True, acc))
        else:
            return xa_xif_hdr_tpset(tail(ps), acc)

# Test whether a generic function header tail declares any `!e` effect variable.
def xa_xif_hdr_has_effvar_p(ps):
    if (pairp(ps) is None):
        return None
    elif al_truthy(xa_sym_bang_p(head(ps))):
        return True
    else:
        return xa_xif_hdr_has_effvar_p(tail(ps))

# Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
def xa_xif_raw_has_fn_eff_p(stk):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) and
            symbolp(head(x)) and
            al_equal(string_downcase(str(head(x))), "fn") and
            pairp(tail(x)) and
            pairp(tail(tail(x))) and
            pairp(tail(tail(tail(x)))) and
            al_truthy((
                lambda ef:
                    al_or(xa_sym_bang_p(ef), lambda: (xa_sym_bang_p(head(ef)) if pairp(ef) else None))
            )(nth(3, x)))):
            return True
        elif pairp(x):
            return xa_xif_raw_has_fn_eff_p(cons(head(x), cons(tail(x), rem)))
        else:
            return xa_xif_raw_has_fn_eff_p(rem)

# Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
def xa_xif_esc_line_rep(c):
    if al_equal(c, 92):
        return "\\\\"
    elif al_equal(c, 10):
        return "\\n"
    elif al_equal(c, 13):
        return "\\r"
    else:
        return None

# Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
def xa_xif_esc_line_loop(s, i, n, start, acc):
    if (i >= n):
        return xa_join_rev(cons(al_sub(s, start, n), acc))
    else:
        r = xa_xif_esc_line_rep(al_at(s, i))
        if (r is None):
            return xa_xif_esc_line_loop(s, (i + 1), n, start, acc)
        else:
            return xa_xif_esc_line_loop(s, (i + 1), n, (i + 1), cons(r, cons(al_sub(s, start, i), acc)))

# Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
def xa_xif_esc_line(s):
    return xa_xif_esc_line_loop(s, 0, al_len(s), 0, None)

# Format a typed, generic, unique-annotated, effect-polymorphic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
# without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
def xa_xif_sig_line(f, stypes, isgen):
    hdr = nth(1, f)
    isgenfn = pairp(hdr)
    hdn = xa_def_hdr_name(hdr)
    fname = (string_downcase(str(hdn)) if symbolp(hdn) else string_downcase(str(hdr)))
    fntpset = (xa_xif_hdr_tpset(tail(hdr), None) if al_truthy(isgenfn) else None)
    params = nth(2, f)
    sig = xa_split_defun_sig(tail(tail(tail(f))))
    hasret = head(sig)
    rawret = (xa_xif_strip_ret_ref(nth(1, sig), fntpset) if al_truthy(hasret) else None)
    hascap = nth(2, sig)
    rawcap = nth(3, sig)
    if (al_truthy(isgen) or
        al_truthy(isgenfn) or
        al_truthy(hasret) or
        al_truthy(xa_xif_params_typed_p(params))):
        sp = xa_xif_strip_params(params, None)
        pts = xa_xif_param_raw_types(sp, None)
        rawtypes = (cons(rawret, pts) if al_truthy(hasret) else pts)
        keep_cap = (
            al_or(
                (xa_xif_hdr_has_effvar_p(tail(hdr)) if al_truthy(isgenfn) else None),
                lambda: xa_xif_raw_has_fn_eff_p(rawtypes)
            )
            if al_truthy(hascap)
            else None
        )
        stub = ([sym("def"), hdr, sp, sym("->"), rawret, rawcap, None] if (al_truthy(hasret) and al_truthy(keep_cap)) else ([sym("def"), hdr, sp, sym("->"), rawret, None] if al_truthy(hasret) else ([sym("def"), hdr, sp, rawcap, None] if al_truthy(keep_cap) else [sym("def"), hdr, sp, None])))
        return xa_cat5(
            "S ",
            xa_xao_esc(fname),
            " ",
            str(xa_list_len(params)),
            (" " + xa_xif_esc_line(xa_std_format_sexp(stub)) + "\n")
        )
    else:
        return None

# Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator.
def xa_xif_sig_lines(defs, stypes, isgen, seen, acc):
    if (defs is None):
        return cons(acc, seen)
    else:
        f = head(defs)
        nm = string_downcase(str(xa_def_hdr_name(nth(1, f))))
        if al_truthy(xa_sb_get(nm, seen)):
            return xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
        else:
            ln = xa_xif_sig_line(f, stypes, isgen)
            if (ln is None):
                return xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
            else:
                return xa_xif_sig_lines(tail(defs), stypes, isgen, xa_sb_put(nm, True, seen), cons(ln, acc))

# Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
def xa_xif_variant_names(vmeta, acc):
    if (vmeta is None):
        return acc
    else:
        return xa_xif_variant_names(tail(vmeta), cons(string_downcase(str(head(head(vmeta)))), acc))

# Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
def xa_xif_meta_triggers(metas, acc):
    if (metas is None):
        return acc
    else:
        m = head(metas)
        if al_equal(head(m), sym("__xa_data_meta")):
            return xa_xif_meta_triggers(tail(metas), xa_xif_variant_names(nth(3, m), cons(string_downcase(str(nth(1, m))), acc)))
        else:
            return xa_xif_meta_triggers(tail(metas), cons(string_downcase(str(nth(1, m))), acc))

# Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
def xa_xif_def_triggers(defs, acc):
    if (defs is None):
        return acc
    else:
        return xa_xif_def_triggers(tail(defs), cons(string_downcase(str(xa_def_hdr_name(nth(1, head(defs))))), acc))

# Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
def xa_xif_mod_triggers(forms, seen, acc):
    if (forms is None):
        return cons(seen, acc)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f))):
            mp = string_downcase(str(nth(1, f)))
            if (xa_avl_get(mp, seen) is None):
                return xa_xif_mod_triggers(tail(forms), xa_avl_put(mp, True, seen), cons(("mod:" + mp), acc))
            else:
                return xa_xif_mod_triggers(tail(forms), seen, acc)
        else:
            return xa_xif_mod_triggers(tail(forms), seen, acc)

# Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
def xa_xif_slash_mod_triggers(names, seen, acc):
    if (names is None):
        return acc
    else:
        nm = head(names)
        sl = string_find(nm, "/", 0)
        if ((sl > 0) and (xa_avl_get(al_sub(nm, 0, sl), seen) is None)):
            mp = al_sub(nm, 0, sl)
            return xa_xif_slash_mod_triggers(tail(names), xa_avl_put(mp, True, seen), cons(("mod:" + mp), acc))
        else:
            return xa_xif_slash_mod_triggers(tail(names), seen, acc)

# Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
def xa_xif_meta_lines(metas, acc):
    if (metas is None):
        return acc
    else:
        return xa_xif_meta_lines(tail(metas), cons(("M " + xa_xif_esc_line(xa_std_format_sexp(head(metas))) + "\n"), acc))

# Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
def xa_xif_join_names(ns: XaCompStrList, acc: XaCompStrList) -> XaCompStrList:
    if (ns is None):
        return acc
    else:
        return xa_xif_join_names(tail(ns), cons((" " + xa_xao_esc(head(ns))), acc))

# Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction.
def xa_xif_strip_forms(forms, acc):
    if (forms is None):
        return reverse(acc)
    else:
        return xa_xif_strip_forms(tail(forms), cons(xa_xif_strip_def(head(forms)), acc))

# Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
def xa_xif_strip_def(f):
    if (pairp(f) and symbolp(head(f))):
        hn = string_downcase(str(head(f)))
        if (al_equal(hn, "def") or al_equal(hn, "defun")):
            if (pairp(tail(f)) and pairp(tail(tail(f))) and pairp(tail(tail(tail(f))))):
                tail_2 = tail(tail(tail(f)))
                sig = xa_split_defun_sig(tail_2)
                if (al_truthy(head(sig)) and al_truthy(nth(2, sig))):
                    return [head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), nth(3, sig), None]
                elif al_truthy(head(sig)):
                    return [head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), None]
                elif al_truthy(nth(2, sig)):
                    return [head(f), nth(1, f), nth(2, f), nth(3, sig), None]
                else:
                    return [head(f), nth(1, f), nth(2, f), None]
            else:
                return f
        elif (al_equal(hn, "module") and pairp(tail(f))):
            return cons(head(f), cons(nth(1, f), xa_xif_strip_forms(tail(tail(f)), None)))
        else:
            return f
    else:
        return f

# Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
# !caps: !jit
def xa_xao_iface(forms0):
    return xa_xao_iface_core(forms0, None, True)

# Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
# unit's own compile will see, so its struct/data metas use cross-unit aliases and type names exactly as compiled.
# !caps: !jit
def xa_xao_iface_with(forms0, extforms):
    _shape = (
        True
        if ((extforms is None) or (pairp(extforms) and (tail(extforms) is None)))
        else raise_err("Malformed XAO extforms")
    )
    items = (head(extforms) if pairp(extforms) else None)
    _ok = xa_xao_chk_ifitems(items)
    return xa_xao_iface_core(forms0, xa_xif_pick_item_metas(items, None), None)

# Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table.
# !caps: !jit
def xa_xao_iface_core(forms0, ifm, partial):
    has_mac = xa_umac_has_defmacro_p(forms0)
    has_mod = (None if al_truthy(has_mac) else xa_mod_has_forms_p(forms0))
    mforms0 = (xa_expand_program_if(forms0, ifm) if al_truthy(has_mac) else (xa_expand_modules_if_opt(xa_xif_strip_forms(forms0, None), ifm, partial) if al_truthy(has_mod) else forms0))
    tares = xa_ta_xif_expand_if(mforms0, ifm)
    mforms = head(tares)
    tmetas = tail(tares)
    sd0 = xa_xif_pick(mforms, ["struct", "defstruct", "data"], None)
    sd = (sd0 if al_truthy(has_mac) else xa_norm_vec_lits(sd0))
    init = (xa_avl_put("__xif_partial_fields", True, None) if al_truthy(partial) else None)
    seed = xa_mac_seed_metas(ifm, init, None)
    alltp = tail(xa_avl_get("__all_tparams", seed))
    stbl = xa_mac_collect_bodies(sd, xa_mac_collect_hdrs(sd, seed, alltp))
    exp = xa_mac_expand_top_loop(sd, stbl, cons(1, None), None)
    sdmetas = xa_xif_pick(exp, ["__xa_struct_meta", "__xa_data_meta"], None)
    metas = xa_append_fast(tmetas, sdmetas)
    mod1 = xa_scan_pre_metas(sdmetas, xa_cmod_new())
    tt = xa_cmod_typtbl(mod1)
    stypes = (None if (tt is None) else head(tail(tt)))
    gdefs = xa_xif_pick(exp, ["defun"], None)
    _rsv = xa_xao_chk_reserved_defs(xa_append_fast(mforms, gdefs))
    udefs = xa_xif_pick(mforms, ["def", "defun"], None)
    r1 = xa_xif_sig_lines(gdefs, stypes, True, None, None)
    r2 = xa_xif_sig_lines(udefs, stypes, None, tail(r1), head(r1))
    trigs0 = xa_xif_def_triggers(gdefs, xa_xif_meta_triggers(metas, None))
    mtrig = xa_xif_mod_triggers(forms0, None, trigs0)
    trigs = xa_xif_slash_mod_triggers(trigs0, head(mtrig), tail(mtrig))
    tline = xa_join_rev(cons("\n", xa_xif_join_names(trigs, ["T"])))
    mlines = xa_xif_meta_lines(metas, None)
    return xa_join_rev(xa_rev_prepend(reverse(head(r2)), xa_rev_prepend(reverse(mlines), [tline, "XIF1\n"])))

# Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
# Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
def xa_xif_item_kind_p(it, kind):
    return (pairp(it) and (symbolp(head(it)) and al_equal(string_downcase(str(head(it))), kind)))

# Extract the list of raw `__xa_struct_meta`/`__xa_data_meta` forms from XIF interface items.
def xa_xif_pick_item_metas(items, acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        return xa_xif_pick_item_metas(tail(items), (cons(nth(1, it), acc) if al_truthy(xa_xif_item_kind_p(it, "xif-meta")) else acc))

# Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
def xa_xif_record_xu(name, pu, mod):
    umask = xa_xao_pu_mask(pu, 0, 0)
    if (umask > 0):
        k = (" ?xu " + string_downcase(name))
        nglobs = xa_sb_put(k, umask, xa_cmod_xcmglobs(mod))
        return xa_cmod_upd(mod, _globs, nglobs)
    else:
        return mod

# Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
def xa_xif_raw_has_param_p(stk, stypes):
    if (stk is None):
        return None
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) and symbolp(head(x)) and pairp(tail(x))):
            hs = string_downcase(str(head(x)))
            if (al_equal(hs, "vec") or
                al_equal(hs, "!vec") or
                al_equal(hs, "list") or
                al_equal(hs, "pvec") or
                al_equal(hs, "map") or
                al_equal(hs, "!map") or
                al_equal(hs, "pair") or
                al_equal(hs, "slice") or
                al_equal(hs, "fn") or
                al_equal(hs, "?") or
                al_equal(hs, "tuple") or
                al_equal(hs, "future") or
                al_equal(hs, "values")):
                return True
            elif al_equal(hs, "struct"):
                return xa_xif_raw_has_param_p(rem, stypes)
            else:
                tm = (None if (stypes is None) else xa_sb_get_val((" ?typmeta:" + hs), stypes))
                if ((not (tm is None)) and (nth(0, tm) > 0)):
                    return True
                else:
                    return xa_xif_raw_has_param_p(xa_rev_prepend(tail(x), rem), stypes)
        elif pairp(x):
            return xa_xif_raw_has_param_p(cons(head(x), cons(tail(x), rem)), stypes)
        else:
            return xa_xif_raw_has_param_p(rem, stypes)

# Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
def xa_xif_record_gfn(fname, rawptypes, rawret, hasret, fntps, need_gen, mod):
    tt = xa_cmod_typtbl(mod)
    ft = (None if (tt is None) else head(tt))
    st0 = (None if (tt is None) else head(tail(tt)))
    st1 = (
        xa_sb_put(" ?has_gen", True, st0)
        if ((al_truthy(need_gen) or (not (fntps is None))) and
            ((st0 is None) or (xa_sb_get(" ?has_gen", st0) is None)))
        else st0
    )
    if ((st1 is None) or (xa_sb_get(" ?has_gen", st1) is None)):
        return mod
    else:
        st2 = xa_sb_put((" ?gfn:" + fname), cons(rawptypes, (rawret if al_truthy(hasret) else None)), st1)
        st3 = (st2 if (fntps is None) else xa_sb_put((" ?gfntp:" + fname), fntps, st2))
        return xa_cmod_set_typtbl(mod, [ft, st3])

# Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
# (strictly: an unknown bare name is not assumed to be a struct).
def xa_xif_type_known_p(rawt, stypes, fntpset):
    return xa_is_type_expr_loop([cons(rawt, None)], stypes, True, fntpset, True, True)

# Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
# struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
# an alias name as a struct.
def xa_xif_chk_known_type(rawt, stypes, fntpset, name):
    if al_truthy(xa_xif_type_known_p(rawt, stypes, fntpset)):
        return True
    else:
        raise RuntimeError(("Link error: interface of " + (name + (" references unknown type " + xa_std_format_sexp(rawt)))))

# Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a legacy string-spelled type
# (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
def xa_xif_sanitize_params(ps, stypes, fntpset, name, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        if ((pairp(p) and pairp(tail(p))) is None):
            return xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))
        elif stringp(nth(1, p)):
            return xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(head(p), acc))
        else:
            _ok = xa_xif_chk_known_type(nth(1, p), stypes, fntpset, name)
            return xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))

# Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
def xa_xif_apply_sig_if(name, stub0, ifm, mod):
    stub = (
        stub0
        if (ifm is None)
        else (lambda ex: (head(ex) if pairp(ex) else stub0))(xa_expand_type_aliases_if([stub0], ifm))
    )
    tt0 = xa_cmod_typtbl(mod)
    stypes = (None if (tt0 is None) else head(tail(tt0)))
    hdr = (nth(1, stub) if pairp(tail(stub)) else None)
    isgenfn = pairp(hdr)
    hinfo = (xa_parse_fn_hdr(hdr, "Function error") if al_truthy(isgenfn) else None)
    fntps = (nth(2, hinfo) if al_truthy(isgenfn) else None)
    fneff = (nth(3, hinfo) if al_truthy(isgenfn) else None)
    fntpset = (None if (fntps is None) else xa_str_list_to_avl(fntps, None))
    effset = (None if (fneff is None) else xa_str_list_to_avl(fneff, None))
    rawparams = nth(2, stub)
    pu = xa_parse_param_uniques(rawparams, None, None)
    params = xa_xif_sanitize_params(rawparams, stypes, fntpset, name, None)
    pr = xa_parse_typed_params_tp(params, stypes, fntpset, None, None, None, None, None)
    sig = xa_split_defun_sig(tail(tail(tail(stub))))
    rawret0 = (
        head(xa_split_ret_refinement_tp(nth(1, sig), stypes, True, fntpset))
        if al_truthy(head(sig))
        else None
    )
    ret_ok = (
        (xa_xif_chk_known_type(rawret0, stypes, fntpset, name) if (not stringp(rawret0)) else None)
        if al_truthy(head(sig))
        else None
    )
    rawret = (rawret0 if al_truthy(ret_ok) else None)
    rtype = (xa_norm_type_val_in(rawret, stypes, True, fntpset, True) if al_truthy(ret_ok) else 0)
    runiq = (
        xa_type_unique_base(rawret0)
        if (al_truthy(head(sig)) and al_truthy(xa_type_is_unique_p(rawret0)))
        else None
    )
    sname = (str(head(hdr)) if al_truthy(isgenfn) else (str(hdr) if symbolp(hdr) else name))
    rawptypes = nth(4, pr)
    _effok = xa_validate_fn_type_effs((cons(rawret, rawptypes) if al_truthy(ret_ok) else rawptypes), effset)
    cres = (xa_parse_fn_cap_spec_in(nth(3, sig), effset) if al_truthy(nth(2, sig)) else None)
    fneffdecl = (None if (cres is None) else nth(1, cres))
    need_gen = (
        isgenfn
        if al_truthy(isgenfn)
        else (
            True
            if (not (fneff is None))
            else (
                True
                if (not (fneffdecl is None))
                else xa_xif_raw_has_param_p((cons(rawret, rawptypes) if al_truthy(ret_ok) else rawptypes), stypes)
            )
        )
    )
    mod1 = xa_xif_record_xu(name, head(pu), xa_scan_record_fnmeta(sname, cons(tail(pu), head(pu)), runiq, None, mod))
    mod2 = xa_xif_put_extft(name, nth(1, pr), rtype, nth(2, pr), mod1)
    mod3 = (
        mod2
        if al_equal(sname, name)
        else xa_xif_put_extft(sname, nth(1, pr), rtype, nth(2, pr), mod2)
    )
    mod4 = xa_xif_record_gfn(name, rawptypes, rawret, ret_ok, fntps, need_gen, mod3)
    mod5 = (
        mod4
        if al_equal(sname, name)
        else xa_xif_record_gfn(sname, rawptypes, rawret, ret_ok, fntps, need_gen, mod4)
    )
    mod6 = xa_scan_record_fneff(name, fneff, fneffdecl, mod5)
    if al_equal(sname, name):
        return mod6
    else:
        return xa_scan_record_fneff(sname, fneff, fneffdecl, mod6)

# Wrapper registering a single `xif-sig` stub without sibling type-alias metas.
def xa_xif_apply_sig(name, stub, mod):
    return xa_xif_apply_sig_if(name, stub, None, mod)

# Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
def xa_xif_put_extft(name, ptypes, rtype, hastyp, mod):
    if (al_truthy(hastyp) or (not al_equal(rtype, 0))):
        tt = xa_cmod_typtbl(mod)
        ft = (None if (tt is None) else head(tt))
        st = (None if (tt is None) else head(tail(tt)))
        old = (lambda h: (None if (h is None) else tail(h)))(xa_sb_get(" ?extft", st))
        return xa_cmod_set_typtbl(mod, [ft, xa_sb_put(" ?extft", cons(cons(name, cons(ptypes, rtype)), old), st)])
    else:
        return mod

# Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
# `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
def xa_xif_apply_sigs_loop(items, ifm, mod):
    if (items is None):
        return mod
    else:
        it = head(items)
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            return xa_xif_apply_sigs_loop(tail(items), ifm, xa_xif_apply_sig_if(nth(1, it), nth(3, it), ifm, mod))
        elif al_truthy(xa_xif_item_kind_p(it, "xif-ustd")):
            return xa_xif_apply_sigs_loop(tail(items), ifm, xa_scan_pre_mark_user_std(nth(1, it), mod))
        else:
            return xa_xif_apply_sigs_loop(tail(items), ifm, mod)

# Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
def xa_xif_stub_raw_types(stub):
    ps = (nth(2, stub) if pairp(tail(tail(stub))) else None)
    sig = xa_split_defun_sig((tail(tail(tail(stub))) if pairp(tail(tail(stub))) else None))
    pts = xa_xif_param_raw_types(ps, None)
    if (al_truthy(head(sig)) and (not stringp(nth(1, sig)))):
        return cons(nth(1, sig), pts)
    else:
        return pts

# Collects the declared raw types of a stub parameter list (non-string annotations only).
def xa_xif_param_raw_types(ps, acc):
    if (pairp(ps) is None):
        return acc
    elif (pairp(head(ps)) and pairp(tail(head(ps))) and (not stringp(nth(1, head(ps))))):
        return xa_xif_param_raw_types(tail(ps), cons(nth(1, head(ps)), acc))
    else:
        return xa_xif_param_raw_types(tail(ps), acc)

# Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
# whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
def xa_xif_sigs_need_gen_p(items, ifm, stypes):
    if (items is None):
        return None
    else:
        it = head(items)
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")):
            stub0 = nth(3, it)
            stub = (
                stub0
                if (ifm is None)
                else (lambda ex: (head(ex) if pairp(ex) else stub0))(xa_expand_type_aliases_if([stub0], ifm))
            )
            hdr = (nth(1, stub) if pairp(tail(stub)) else None)
            if (pairp(hdr) or al_truthy(xa_xif_raw_has_param_p(xa_xif_stub_raw_types(stub), stypes))):
                return True
            else:
                return xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)
        else:
            return xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)

# Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
# BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
def xa_xif_pre_mark_gen(items, ifm, mod):
    tt = xa_cmod_typtbl(mod)
    st = (None if (tt is None) else head(tail(tt)))
    if ((not (st is None)) and al_truthy(xa_sb_has_p(" ?has_gen", st))):
        return mod
    elif al_truthy(xa_xif_sigs_need_gen_p(items, ifm, st)):
        return xa_scan_pre_mark_gen(mod)
    else:
        return mod

# Apply all `xif-sig` items from sibling modules before scanning and type-checking the current XAO unit.
def xa_xif_apply_sigs(items, mod):
    return xa_xif_apply_sigs_loop(items, xa_xif_pick_item_metas(items, None), mod)

# Expand built-in macros (`struct`/`data`/type aliases) against sibling metas, enforce reserved stdlib names on
# expanded defs (unless compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
def xa_xif_scan_unit(forms, objid, items, ifm, mod):
    _pchk = xa_check_pure_syntax(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    mforms = (xa_expand_modules_if(forms, ifm) if al_truthy(xa_mod_has_forms_p(forms)) else forms)
    xforms = xa_expand_macros_seeded(mforms, ifm)
    _rsv = (True if al_equal(objid, "std_") else xa_xao_chk_reserved_defs(xforms))
    alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm))
    __th_1 = mod
    __th_2 = xa_scan_pre_metas(ifm, __th_1)
    __th_3 = xa_xif_pre_mark_gen(items, alias_metas, __th_2)
    __th_4 = xa_scan_pre_metas(xforms, __th_3)
    __th_5 = xa_scan_top_raw(xforms, __th_4)
    return xa_xif_apply_sigs_loop(items, alias_metas, __th_5)

# Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
def xa_uxd_ws_p(ch: int) -> bool:
    return (al_equal(ch, 32) or (al_equal(ch, 9) or al_equal(ch, 13)))

# Advance an index past leading horizontal whitespace in a daemon manifest line.
def xa_uxd_skip_ws_l(s: str, i: int, end: int) -> int:
    if (i >= end):
        return i
    elif al_truthy(xa_uxd_ws_p(al_at(s, i))):
        return xa_uxd_skip_ws_l(s, (i + 1), end)
    else:
        return i

# Trim trailing horizontal whitespace from a daemon manifest line.
def xa_uxd_trim_ws_r(s: str, l0: int, i: int) -> int:
    if (i <= l0):
        return i
    elif al_truthy(xa_uxd_ws_p(al_at(s, (i - 1)))):
        return xa_uxd_trim_ws_r(s, l0, (i - 1))
    else:
        return i

# Join a base directory and relative file path for daemon manifest resolution.
def xa_uxd_join_path(dir: str, rel: str) -> str:
    if al_equal(dir, "."):
        return rel
    elif al_equal(dir, "/"):
        return ("/" + rel)
    else:
        return (dir + ("/" + rel))

# Check via `sys-stat` whether a path exists and is a regular non-directory file.
# !caps: !fs-ro
def xa_uxd_regfile_p(p):
    st = sys_stat(p)
    if (st is None):
        return None
    else:
        return al_bool((nth(3, st) is None))

# Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
# !caps: !fs-ro
def xa_uxd_man_loop(text, pos, n, mdir, acc):
    if (pos >= n):
        return cons(True, reverse(acc))
    else:
        nl = string_find(text, "\n", pos)
        raw_end = (n if (nl < 0) else nl)
        nxt = (n if (nl < 0) else (nl + 1))
        l0 = xa_uxd_skip_ws_l(text, pos, raw_end)
        l1 = xa_uxd_trim_ws_r(text, l0, raw_end)
        if ((l0 >= l1) or al_equal(al_at(text, l0), 35)):
            return xa_uxd_man_loop(text, nxt, n, mdir, acc)
        else:
            entry = al_sub(text, l0, l1)
            fpath = (entry if al_equal(al_at(entry, 0), 47) else xa_uxd_join_path(mdir, entry))
            if (xa_uxd_regfile_p(fpath) is None):
                return cons(None, ("manifest entry not found: " + entry))
            else:
                pforms = xa_std_parse_lisp(read_file(fpath))
                return xa_uxd_man_loop(text, nxt, n, mdir, xa_rev_prepend(pforms, acc))

# Load and parse all source files listed in a compiler-daemon manifest file.
# !caps: !fs-ro
def xa_uxd_read_manifest(mpath, cwd):
    if (xa_uxd_regfile_p(mpath) is None):
        return cons(None, ("manifest file not found: " + mpath))
    else:
        text = read_file(mpath)
        return xa_uxd_man_loop(text, 0, al_len(text), cwd, None)

# Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
def xa_uxd_one_line_loop(s: str, i: int, n: int, acc: XaCompStrList) -> str:
    if (i >= n):
        return xa_join_rev(acc)
    else:
        c = al_at(s, i)
        p = (" " if (al_equal(c, 10) or al_equal(c, 13)) else al_sub(s, i, (i + 1)))
        return xa_uxd_one_line_loop(s, (i + 1), n, cons(p, acc))

# Sanitize an arbitrary message string into a single-line daemon response.
def xa_uxd_one_line(s: str) -> str:
    return xa_uxd_one_line_loop(s, 0, al_len(s), None)

# Write a bounded-timeout reply to a client Unix socket fd and close it.
# !caps: !net
def xa_uxd_reply_close(cfd, msg):
    _ = unix_write_bounded(cfd, msg, 2000)
    return unix_close(cfd)

# Verify a single capability token requested for daemon eval is empty or `none`.
def xa_uxd_eval_cap_safe_p(c: str) -> bool:
    return (al_equal(c, "") or al_equal(c, "none"))

# Verify every comma-separated capability token in a daemon eval request is safe (`none`).
def xa_uxd_eval_caps_list_ok_p(xs: XaCompStrList) -> bool:
    if (xs is None):
        return True
    elif al_truthy(xa_uxd_eval_cap_safe_p(head(xs))):
        return xa_uxd_eval_caps_list_ok_p(tail(xs))
    else:
        return None

# Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
def xa_uxd_eval_caps_ok_p(caps):
    if (caps is None):
        return True
    elif stringp(caps):
        if (al_equal(caps, "") or al_equal(caps, "none")):
            return True
        else:
            return xa_uxd_eval_caps_list_ok_p(xa_split_comma(caps))
    else:
        return None

# Check that a daemon compile request path is a non-empty absolute path starting with `/`.
def xa_uxd_absolute_path_p(path):
    return (stringp(path) and (al_bool((al_len(path) > 0)) and al_equal(al_at(path, 0), 47)))

# Backend a `compile-v2` request selects: its optional 15th element ("elf" or "air-m4b"), "elf" for the 13- and
# 14-element forms, or nil for any other value.
def xa_uxd_req_backend(req):
    b = xa_nth_safe(14, req)
    if ((b is None) or al_equal(b, "elf")):
        return "elf"
    elif al_equal(b, "air-m4b"):
        return "air-m4b"
    else:
        return None

# Validate a 13-, 14- or 15-element `compile-v2` daemon request (compiler binary fingerprint, a backend this daemon
# serves: `elf` needs the legacy daemon, `legacy-p`) and read/parse its source or manifest.
# !caps: !fs
def xa_uxd_read_compile_req(req, fingerprint, legacy_p):
    rlen = xa_list_len(req)
    backend = xa_uxd_req_backend(req)
    if (((not al_equal(rlen, 13)) and (not al_equal(rlen, 14)) and (not al_equal(rlen, 15))) or
        (not al_equal(nth(11, req), fingerprint))):
        return cons(None, "bad compile request or compiler identity mismatch")
    elif (backend is None):
        return cons(None, "unsupported compile backend")
    elif (al_equal(backend, "elf") and (not al_truthy(legacy_p))):
        return cons(None, "backend elf unavailable: this daemon serves --backend air-m4b only")
    else:
        src_path = nth(1, req)
        out_path = nth(2, req)
        is_man = nth(9, req)
        if ((xa_uxd_absolute_path_p(src_path) is None) or
            (xa_uxd_absolute_path_p(out_path) is None) or
            (xa_uxd_absolute_path_p(nth(12, req)) is None)):
            return cons(None, "bad compile paths")
        elif al_truthy(is_man):
            return xa_uxd_read_manifest(src_path, nth(12, req))
        elif (xa_uxd_regfile_p(src_path) is None):
            return cons(None, "file not found")
        else:
            return cons(True, xa_std_parse_lisp(read_file(src_path)))

# Compile pre-macro-expanded forms for a daemon `compile-v2` request against the cached runtime prefix and write the ELF output.
# !caps: !fs
def xa_uxd_handle_compile_pre(forms, req, pfx):
    out_path = nth(2, req)
    caps = nth(3, req)
    shk = nth(4, req)
    pure = nth(5, req)
    o2 = nth(6, req)
    contracts = nth(7, req)
    trace_fn = nth(8, req)
    prof = nth(10, req)
    tc_raw = xa_nth_safe(13, req)
    strict_tc = al_eq(tc_raw, sym("strict"))
    no_tc = (al_bool((not al_truthy(strict_tc))) and al_bool((not (tc_raw is None))))
    cspec = (None if (caps is None) else xa_parse_caps_spec(caps))
    tfn = (trace_fn if (stringp(trace_fn) and (al_len(trace_fn) > 0)) else None)
    cflags0 = (
        [contracts, cspec, None, tfn]
        if (al_truthy(contracts) or (not (cspec is None)) or (not (tfn is None)))
        else None
    )
    cflags = xa_cflags_with_tc(cflags0, no_tc, strict_tc)
    packed = xa_compile_stream_opts3_pre(forms, pfx, shk, prof, pure, o2, cflags)
    _ = xa_write_elf_raw(out_path, packed)
    return ("OK " + (str(head(packed)) + "\n"))

# Compile pre-macro-expanded forms for an `air-m4b` daemon request through the portable M4b pipeline (request caps,
# shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold `alien --backend air-m4b` build) and write the ELF.
# !caps: (!jit !try !fs)
def xa_uxd_handle_compile_air(forms, req):
    caps = nth(3, req)
    trace_fn = nth(8, req)
    tfn = (trace_fn if (stringp(trace_fn) and (al_len(trace_fn) > 0)) else None)
    tc_raw = xa_nth_safe(13, req)
    tc_mode = (sym("strict") if al_eq(tc_raw, sym("strict")) else (True if (not (tc_raw is None)) else None))
    cmod = xa_air_prep_cmod_tc(forms, ("all" if (caps is None) else caps), nth(4, req), nth(10, req), nth(5, req), nth(6, req), nth(7, req), tfn, True, tc_mode, True)
    packed = xa_compile_air_m4b_cmod_elf(cmod, nth(10, req))
    _ = xa_write_elf_raw(nth(2, req), packed)
    return ("OK " + (str(head(packed)) + "\n"))

# Error payload of a failed `xa-try` (or an error message) as text.
def xa_uxd_err_text(v):
    if stringp(v):
        return v
    else:
        return format_sexp(v)

# Single-line `ERR <msg>` daemon reply for an error payload.
def xa_uxd_err_line(v):
    return ("ERR " + (xa_uxd_one_line(xa_uxd_err_text(v)) + "\n"))

# Compile a prepared `air-m4b` request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
# !caps: (!jit !try !fs)
def xa_uxd_compile_air_reply(req, forms):
    res = xa_try((lambda : xa_uxd_handle_compile_air(forms, req)))
    if al_equal(al_at(res, 0), sym("ok")):
        return al_at(res, 1)
    else:
        return xa_uxd_err_line(al_at(res, 1))

# Compile a prepared `elf` request against the legacy runtime prefix `pfx` (built under `xa-try` on the first `elf`
# request), reply, and return the prefix boxed in a list so the daemon keeps it warm for later `elf` requests.
# !caps: (!try !fs !net)
def xa_uxd_compile_elf_reply(cfd, req, forms, pfx):
    pres = (xa_try((lambda : xa_rt_stream_prefix())) if (pfx is None) else [sym("ok"), pfx])
    if (not al_equal(al_at(pres, 0), sym("ok"))):
        _ = xa_uxd_reply_close(cfd, xa_uxd_err_line(al_at(pres, 1)))
        return [None]
    else:
        p = al_at(pres, 1)
        res = xa_try((lambda : xa_uxd_handle_compile_pre(forms, req, p)))
        _ = xa_uxd_reply_close(cfd, (al_at(res, 1) if al_equal(al_at(res, 0), sym("ok")) else xa_uxd_err_line(al_at(res, 1))))
        return [p]

# Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
def xa_uxd_eval_parse(req):
    rlen = xa_list_len(req)
    if ((not al_equal(rlen, 7)) and (not al_equal(rlen, 8))):
        return cons(None, "bad eval request")
    else:
        forms_raw = nth(1, req)
        fn_name = nth(2, req)
        args_raw = nth(3, req)
        caps = nth(4, req)
        mb_raw = nth(5, req)
        ms_raw = nth(6, req)
        tc_raw = xa_nth_safe(7, req)
        tc_mode = (sym("strict") if al_eq(tc_raw, sym("strict")) else (True if (not (tc_raw is None)) else None))
        if (stringp(fn_name) is None):
            return cons(None, "bad eval fn name")
        elif (xa_uxd_eval_caps_ok_p(caps) is None):
            return cons(None, "eval daemon forbids requested capability")
        else:
            max_bytes = (
                (67108864 if (mb_raw > 67108864) else mb_raw)
                if (numberp(mb_raw) and (mb_raw > 0))
                else 1048576
            )
            max_steps = (
                (10000000 if (ms_raw > 10000000) else ms_raw)
                if (numberp(ms_raw) and (ms_raw > 0))
                else 1000000
            )
            forms = (xa_std_parse_lisp(forms_raw) if stringp(forms_raw) else forms_raw)
            args = (
                (
                    None
                    if (al_equal(args_raw, "") or al_equal(args_raw, "()"))
                    else (lambda ap: (None if (ap is None) else head(ap)))(xa_std_parse_lisp(args_raw))
                )
                if stringp(args_raw)
                else args_raw
            )
            return cons(
                True,
                [forms, fn_name, args, ("none" if (caps is None) else caps), max_bytes, max_steps, tc_mode]
            )

# Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
# !caps: !jit
def xa_uxd_run_eval(line):
    parsed = xa_std_parse_lisp(line)
    if ((pairp(head(parsed)) is None) or
        al_truthy(tail(parsed)) or
        (not al_eq(head(head(parsed)), sym("eval")))):
        return "ERR bad eval request"
    else:
        p = xa_uxd_eval_parse(head(parsed))
        if (head(p) is None):
            return ("ERR " + tail(p))
        else:
            spec = tail(p)
            res = xa_jit_sandbox(nth(0, spec), nth(1, spec), nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec))
            if al_equal(al_at(res, 0), sym("ok")):
                return ("OK " + xa_uxd_one_line(format_sexp(al_at(res, 1))))
            else:
                value = al_at(res, 1)
                return ("ERR " + xa_uxd_one_line((value if stringp(value) else format_sexp(value))))

# Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
# !caps: (!io !jit)
def xa_uxd_eval_worker():
    return xa_uxd_run_eval(read_line())

# Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
def xa_uxd_eval_tc_mode(line: str):
    pres = xa_std_parse_lisp_try(line)
    if (not al_eq(al_at(pres, 0), sym("ok"))):
        return None
    else:
        parsed = al_at(pres, 1)
        if (pairp(head(parsed)) and (tail(parsed) is None) and al_eq(head(head(parsed)), sym("eval"))):
            v = xa_nth_safe(7, head(parsed))
            if al_eq(v, sym("strict")):
                return sym("strict")
            elif (not (v is None)):
                return True
            else:
                return None
        else:
            return None

# Inspect a raw daemon `(eval ...)` wire line to check whether its optional 8th element requests `--no-typecheck`.
def xa_uxd_eval_no_tc_p(line: str) -> bool:
    return al_eq(xa_uxd_eval_tc_mode(line), True)

# Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
# !caps: (!exec !net)
def xa_uxd_handle_eval(cfd, line: str):
    tcm = xa_uxd_eval_tc_mode(line)
    cmd = ("exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker" if al_eq(tcm, sym("strict")) else ("exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker" if (not (tcm is None)) else "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"))
    res = sys_exec(["/bin/sh", "-c", cmd], (line + "\n"))
    out = head(tail(res))
    if (al_equal(head(res), 0) and (al_len(out) > 0) and (al_len(out) <= 262144)):
        return xa_uxd_reply_close(cfd, (xa_uxd_one_line(out) + "\n"))
    else:
        return xa_uxd_reply_close(cfd, "ERR eval worker failed or exceeded a resource limit\n")

# Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try` (`legacy-p`: this
# daemon also serves `elf`), read its sources and expand user macros: `(t req . forms)` or `(nil . err-msg)`.
# !caps: (!try !fs !jit)
def xa_uxd_prep_compile(line: str, fingerprint, legacy_p):
    pres = xa_std_parse_lisp_try(line)
    if (not al_eq(al_at(pres, 0), sym("ok"))):
        return cons(None, "parse error")
    else:
        parsed = al_at(pres, 1)
        if (not (pairp(head(parsed)) and
            (tail(parsed) is None) and
            al_eq(head(head(parsed)), sym("compile-v2")))):
            return cons(None, "bad compile request")
        else:
            req = head(parsed)
            rres = xa_try((lambda : xa_uxd_read_compile_req(req, fingerprint, legacy_p)))
            if (not al_equal(al_at(rres, 0), sym("ok"))):
                return cons(None, xa_uxd_err_text(al_at(rres, 1)))
            elif (head(al_at(rres, 1)) is None):
                return cons(None, tail(al_at(rres, 1)))
            else:
                ures = xa_expand_user_macros_try(tail(al_at(rres, 1)))
                if (head(ures) is None):
                    return ures
                else:
                    return cons(True, cons(req, tail(ures)))

# Handle the backend-neutral daemon commands of one request line (`(ping)`, `(identity)`, `(flavor)` (the backend the
# daemon compiles: "elf" or "air-m4b"), `(eval ...)`, oversized and unknown requests reply and return t; `(quit)`
# replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
# !caps: (!exec !net)
def xa_uxd_dispatch_control(cfd, line, fingerprint, flavor):
    if al_equal(line, "(ping)"):
        _ = xa_uxd_reply_close(cfd, "PONG\n")
        return True
    elif al_equal(line, "(identity)"):
        _ = xa_uxd_reply_close(cfd, ("PONG " + (fingerprint + "\n")))
        return True
    elif al_equal(line, "(flavor)"):
        _ = xa_uxd_reply_close(cfd, ("FLAVOR " + (flavor + "\n")))
        return True
    elif al_equal(line, "(quit)"):
        _ = xa_uxd_reply_close(cfd, "BYE\n")
        return None
    elif (al_len(line) > 65535):
        _ = xa_uxd_reply_close(cfd, "ERR daemon request too large\n")
        return True
    elif al_truthy(string_eq_at(line, 0, "(eval ")):
        _ = xa_uxd_handle_eval(cfd, line)
        return True
    elif al_truthy(string_eq_at(line, 0, "(compile-v2 ")):
        return sym("compile")
    else:
        _ = xa_uxd_reply_close(cfd, "ERR unknown command\n")
        return True

# Route one portable-daemon request: control and eval commands plus `air-m4b` compiles (an `elf` compile is refused,
# so the client falls back to a cold compile); returns nil after `(quit)`.
# !caps: (!exec !net !try !fs !jit)
def xa_uxd_dispatch_air(cfd, line, fingerprint):
    ctl = xa_uxd_dispatch_control(cfd, line, fingerprint, "air-m4b")
    if (not al_eq(ctl, sym("compile"))):
        return ctl
    else:
        pr = xa_uxd_prep_compile(line, fingerprint, None)
        _ = xa_uxd_reply_close(cfd, (
            xa_uxd_compile_air_reply(head(tail(pr)), tail(tail(pr)))
            if al_truthy(head(pr))
            else xa_uxd_err_line(tail(pr))
        ))
        return True

# Route one legacy-daemon request like `xa-uxd-dispatch-air`, also serving `elf` compiles against the lazily built
# legacy runtime prefix `pfx`; returns nil after `(quit)`, else the (possibly new) prefix boxed in a list.
# !caps: (!exec !net !try !fs !jit)
def xa_uxd_dispatch(cfd, line, pfx, fingerprint):
    ctl = xa_uxd_dispatch_control(cfd, line, fingerprint, "elf")
    if (ctl is None):
        return None
    elif (not al_eq(ctl, sym("compile"))):
        return [pfx]
    else:
        pr = xa_uxd_prep_compile(line, fingerprint, True)
        if (head(pr) is None):
            _ = xa_uxd_reply_close(cfd, xa_uxd_err_line(tail(pr)))
            return [pfx]
        elif al_equal(xa_uxd_req_backend(head(tail(pr))), "air-m4b"):
            _ = xa_uxd_reply_close(cfd, xa_uxd_compile_air_reply(head(tail(pr)), tail(tail(pr))))
            return [pfx]
        else:
            return xa_uxd_compile_elf_reply(cfd, head(tail(pr)), tail(tail(pr)), pfx)

# Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
# !caps: (!net !fs)
def xa_uxd_shutdown(lfd, sock_path):
    _ = unix_close(lfd)
    _2 = sys_unlink(sock_path)
    return 0

# Accept loop of the portable warm daemon: serve one bounded request line per connection until `(quit)`.
# !caps: (!exec !net !try !fs !jit)
def xa_uxd_loop_air(lfd, sock_path, fingerprint):
    cfd = unix_accept(lfd)
    if (cfd is None):
        return xa_uxd_shutdown(lfd, sock_path)
    else:
        line = unix_read_line_bounded(cfd, 65535, 2000)
        if ((line is None) or al_equal(al_len(line), 0)):
            _ = unix_close(cfd)
            return xa_uxd_loop_air(lfd, sock_path, fingerprint)
        elif al_truthy(xa_uxd_dispatch_air(cfd, line, fingerprint)):
            return xa_uxd_loop_air(lfd, sock_path, fingerprint)
        else:
            return xa_uxd_shutdown(lfd, sock_path)

# Accept loop of the legacy warm daemon, threading the lazily built legacy runtime prefix `pfx` between requests.
# !caps: (!exec !net !try !fs !jit)
def xa_uxd_loop(lfd, sock_path, pfx, fingerprint):
    cfd = unix_accept(lfd)
    if (cfd is None):
        return xa_uxd_shutdown(lfd, sock_path)
    else:
        line = unix_read_line_bounded(cfd, 65535, 2000)
        if ((line is None) or al_equal(al_len(line), 0)):
            _ = unix_close(cfd)
            return xa_uxd_loop(lfd, sock_path, pfx, fingerprint)
        else:
            st = xa_uxd_dispatch(cfd, line, pfx, fingerprint)
            if (st is None):
                return xa_uxd_shutdown(lfd, sock_path)
            else:
                return xa_uxd_loop(lfd, sock_path, head(st), fingerprint)

# Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
# !caps: !exec
def xa_uxd_self_fingerprint():
    identity = sys_exec(["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], "")
    if (not al_equal(head(identity), 0)):
        raise RuntimeError("could not fingerprint running compiler")
    else:
        fp = head(tail(identity))
        return al_sub(fp, 0, (al_len(fp) - 1))

# Portable warm compiler daemon (`alien --backend air-m4b --daemon-start`): listens on `sock-path` and serves
# `air-m4b` compiles, evals and control requests with zero legacy x86-64 codegen.
# !caps: (!exec !net !try !fs !jit)
def xa_unix_daemon_serve_air(sock_path):
    fingerprint = xa_uxd_self_fingerprint()
    lfd = unix_listen(sock_path)
    if (lfd is None):
        raise RuntimeError(("unix-listen failed: " + sock_path))
    else:
        return xa_uxd_loop_air(lfd, sock_path, fingerprint)

# Legacy warm compiler daemon (`alien --daemon-start`): like `xa-unix-daemon-serve-air`, plus `elf` compiles against
# the legacy runtime prefix, built on the first `elf` request.
# !caps: (!exec !net !try !fs !jit)
def xa_unix_daemon_serve(sock_path):
    fingerprint = xa_uxd_self_fingerprint()
    lfd = unix_listen(sock_path)
    if (lfd is None):
        raise RuntimeError(("unix-listen failed: " + sock_path))
    else:
        return xa_uxd_loop(lfd, sock_path, None, fingerprint)

# Tail-recursive generic list filter retaining elements satisfying `pred` in original order.
def xa_comp_filter_list[A](pred: XaCompPred[A], xs: list[A], acc: list[A]) -> list[A]:
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if al_truthy(pred(x)):
            return xa_comp_filter_list(pred, tail(xs), cons(x, acc))
        else:
            return xa_comp_filter_list(pred, tail(xs), acc)

# Predicate recognizing embedded `xa-std-*` stdlib function names.
def xa_comp_std_funname_p(nm: str) -> bool:
    return (al_bool((al_len(nm) >= 7)) and al_equal(al_sub(nm, 0, 7), "xa-std-"))

# Predicate recognizing non-stdlib (user/compiler) function names.
def xa_comp_user_funname_p(nm: str) -> bool:
    return al_bool((not al_truthy(xa_comp_std_funname_p(nm))))

# Filter module function names to exclude embedded `xa-std-*` stdlib functions for Lean 4 IR export.
def xa_filter_user_funnames(names: XaCompStrList, acc: XaCompStrList) -> XaCompStrList:
    return xa_comp_filter_list(xa_comp_user_funname_p, names, acc)

# Filter module function names to keep only embedded `xa-std-*` stdlib functions for Lean 4 IR export.
def xa_filter_std_funnames(names: XaCompStrList, acc: XaCompStrList) -> XaCompStrList:
    return xa_comp_filter_list(xa_comp_std_funname_p, names, acc)

# Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
def xa_lean_nat(n):
    if (numberp(n) and (n >= 0)):
        return str(n)
    else:
        return "999"

# Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
def xa_lean_int(n):
    if (numberp(n) is None):
        return "18446744073709551616"
    elif (n < 0):
        return xa_cat3("(", str(n), ")")
    else:
        return str(n)

# Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
def xa_lean_push_invalid(op, acc):
    return cons((".invalidOp " + xa_lean_nat(op)), acc)

# Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
def xa_lean_push_br(op, lbl, nextva, tbl, acc):
    dst = xa_sb_get_val(lbl, tbl)
    if (dst is None):
        return xa_lean_push_invalid(op, acc)
    else:
        rel = (dst - nextva)
        return cons(xa_cat4(".branchRel ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)

# Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
def xa_lean_push_br8(op, lbl, nextva, tbl, acc):
    dst = xa_sb_get_val(lbl, tbl)
    if (dst is None):
        return xa_lean_push_invalid(op, acc)
    else:
        rel = (dst - nextva)
        return cons(xa_cat4(".branchRel8 ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)

# Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
def xa_lean_push_regreg(op, dst, src, acc):
    return cons(xa_cat5(".regReg ", xa_lean_nat(op), " ", xa_lean_nat(dst), (" " + xa_lean_nat(src))), acc)

# Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
def xa_lean_push_regmem(op, reg, base, disp, acc):
    p1 = xa_cat5(".regMem ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ")
    return cons(xa_cat4(p1, xa_lean_nat(base), " ", xa_lean_int(disp)), acc)

# Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
# `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
def xa_lean_push_memimm(op, base, disp, imm, acc):
    p1 = xa_cat5(".memImm32 ", xa_lean_nat(op), " ", xa_lean_nat(base), " ")
    return cons(xa_cat4(p1, xa_lean_int(disp), " ", xa_lean_int(imm)), acc)

# Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
def xa_lean_push_sib(op, reg, base, idx, scale, disp, acc):
    p1 = xa_cat5(".sibOp ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ")
    p2 = xa_cat5(xa_lean_nat(base), " ", xa_lean_nat(idx), " ", xa_lean_nat(scale))
    return cons(xa_cat4(p1, p2, " ", xa_lean_int(disp)), acc)

# Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
def xa_lean_push_vex(op, dst, src1, src2, acc):
    p1 = xa_cat5(".vexOp ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons(xa_cat4(p1, xa_lean_nat(src1), " ", xa_lean_nat(src2)), acc)

# Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
def xa_lean_push_veximm(op, dst, src, imm8, acc):
    p1 = xa_cat5(".vexImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons(xa_cat4(p1, xa_lean_nat(src), " ", xa_lean_nat(imm8)), acc)

# Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
def xa_lean_push_aluimm(op, dst, imm, acc):
    p1 = xa_cat5(".aluImm32 ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons((p1 + xa_lean_int(imm)), acc)

# Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
def xa_lean_push_shiftimm(op, dst, imm, acc):
    p1 = xa_cat5(".shiftImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ")
    return cons((p1 + xa_lean_int(imm)), acc)

# Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
def xa_lean_push_movimm(dst, imm, acc):
    return cons(xa_cat4(".movImm64 ", xa_lean_nat(dst), " ", xa_lean_int(imm)), acc)

# Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations.
def xa_lean_inst_checks(ins, va, tbl, acc):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55) or al_equal(__xar_case_k, 68) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 103) or al_equal(__xar_case_k, 104) or al_equal(__xar_case_k, 105):
        return acc
    elif al_equal(__xar_case_k, 47):
        if (not al_truthy(xa_sb_has_p(nth(1, ins), tbl))):
            return xa_lean_push_invalid(47, acc)
        else:
            return acc
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 163):
        return xa_lean_push_regreg(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 135):
        return xa_lean_push_regmem(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        return xa_lean_push_regmem(op, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 4):
        return xa_lean_push_movimm(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 142):
        return xa_lean_push_memimm(142, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 5):
        return xa_lean_push_br(5, nth(2, ins), (va + 6), tbl, acc)
    elif al_equal(__xar_case_k, 6):
        return xa_lean_push_br8(6, nth(2, ins), (va + 2), tbl, acc)
    elif al_equal(__xar_case_k, 7):
        return xa_lean_push_br(7, nth(1, ins), (va + 5), tbl, acc)
    elif al_equal(__xar_case_k, 8):
        return xa_lean_push_br8(8, nth(1, ins), (va + 2), tbl, acc)
    elif al_equal(__xar_case_k, 9):
        return xa_lean_push_br(9, nth(1, ins), (va + 5), tbl, acc)
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 70):
        return xa_lean_push_aluimm(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
        a1 = xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc)
        return xa_lean_push_br(op, nth(2, ins), (va + 7), tbl, a1)
    elif al_equal(__xar_case_k, 17):
        a1 = xa_lean_push_regreg(17, nth(2, ins), nth(2, ins), acc)
        return xa_lean_push_br(17, nth(1, ins), (va + 7), tbl, a1)
    elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 67):
        return xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 20):
        return xa_lean_push_aluimm(20, 0, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
        return xa_lean_push_shiftimm(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 40):
        return xa_lean_push_sib(40, nth(1, ins), nth(2, ins), nth(3, ins), 0, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 41):
        return xa_lean_push_sib(41, nth(3, ins), nth(1, ins), nth(2, ins), 0, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 42):
        return xa_lean_push_sib(42, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 120):
        return xa_lean_push_sib(120, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 43):
        return xa_lean_push_sib(43, nth(3, ins), nth(1, ins), nth(2, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 44):
        return xa_lean_push_sib(44, nth(1, ins), nth(2, ins), nth(3, ins), 3, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 45):
        return xa_lean_push_sib(45, nth(3, ins), nth(1, ins), nth(2, ins), 3, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 71):
        return xa_lean_push_aluimm(71, nth(2, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 76):
        return xa_lean_push_regreg(76, nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 77):
        a1 = xa_lean_push_regreg(77, nth(1, ins), nth(2, ins), acc)
        return xa_lean_push_aluimm(77, nth(1, ins), nth(3, ins), a1)
    elif al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162):
        return xa_lean_push_vex(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 157):
        return xa_lean_push_veximm(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    else:
        return xa_lean_push_invalid(op, acc)

# Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
def xa_lean_collect_ir_raw(insts, pos, vbase, tbl, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        va = al_wrap((vbase + pos))
        nacc = xa_lean_inst_checks(ins, va, tbl, acc)
        return xa_lean_collect_ir_raw(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)

# Collect Lean 4 `RawEncCheck` items for an IR stream in forward instruction order.
def xa_lean_collect_ir_loop(insts, pos, vbase, tbl, acc):
    return reverse(xa_lean_collect_ir_raw(insts, pos, vbase, tbl, acc))

# Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
def xa_lean_collect_rt_vex_loop(insts, pos, vbase, tbl, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        op = head(ins)
        if (((op >= 106) and (op <= 135)) or
            al_num_eq(op, 142) or
            ((op >= 151) and (op <= 163)) or
            ((op >= 40) and (op <= 45))):
            va = al_wrap((vbase + pos))
            nacc = xa_lean_inst_checks(ins, va, tbl, acc)
            return xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)
        else:
            return xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, acc)

# Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
def xa_lean_fmt_items_loop(items, first, acc):
    if (items is None):
        return xa_join_rev(cons("  ]\n", acc))
    else:
        pfx = ("  [ " if al_truthy(first) else "  , ")
        return xa_lean_fmt_items_loop(tail(items), None, cons(xa_cat3(pfx, head(items), "\n"), acc))

# Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
def xa_lean_fmt_checks(items):
    if (items is None):
        return "  []\n"
    else:
        return xa_lean_fmt_items_loop(items, True, None)

# Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
def xa_lean_format_live_ir(items):
    hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n"
    body = xa_lean_fmt_checks(items)
    ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n"
    return xa_cat3(hdr, body, ftr)

# Compile forms separating stdlib (`optstd`) and user (`optuser`) IR + `udata` for Lean 4 live-IR verification.
# !caps: (!jit !io !try)
def xa_build_user_ir_for_lean(forms, o2):
    uforms = xa_expand_user_macros(forms)
    pforms = xa_prep_forms(uforms)
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    cflags = xa_cflags_with_tc(None, no_tc, strict_tc)
    mod0a = xa_cmod_new()
    xcmo2 = ([o2, None, None, cflags] if (al_truthy(o2) or (not (cflags is None))) else None)
    mod0 = xa_cmod_upd(mod0a, _o2, xcmo2)
    mod1 = xa_scan_top_loop_pre(pforms, mod0)
    mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None)), None)
    _prety = (xa_o2_precheck_types(mod1s) if al_truthy(o2) else None)
    mod1t = (
        nth(0, xa_o2_transform_mod_mres_opts(mod1s, None, al_bool((not (_prety is None)))))
        if al_truthy(o2)
        else mod1s
    )
    mod1f = xa_infer_fixparams(mod1t)
    mod1ty = xa_infer_types_mod(mod1f)
    inltbl = xa_build_inline_tbl_mod(mod1ty, o2)
    mod1b = xa_cmod_upd(mod1ty, _inline, inltbl)
    allnames = xa_cmod_xcmfunord(mod1b)
    unames = xa_filter_user_funnames(allnames, None)
    snames = (None if (unames is None) else xa_filter_std_funnames(allnames, None))
    cnames = (allnames if (unames is None) else unames)
    mods1 = xa_compile_defuns_loop(snames, mod1b)
    mods2 = xa_compile_lambdas_loop(mods1)
    mods3 = (mods2 if (snames is None) else xa_emit_stdlib_hooks_in(mods2))
    rawstd = xa_append_fast(reverse(xa_cmod_xcmcode(mods3)), reverse(xa_cmod_xcmcold(mods3)))
    optstd = xa_peephole_for_mod(rawstd, mods3)
    modu0 = xa_cmod_upd(mods3, _code, None, _cold, None)
    mod2 = xa_compile_defuns_loop(cnames, modu0)
    mod3 = xa_compile_lambdas_loop(mod2)
    mod3h = (xa_emit_stdlib_hooks_in(mod3) if (snames is None) else mod3)
    mod4 = xa_compile_init_program(mod3h)
    rawuser = xa_append_fast(reverse(xa_cmod_xcmcode(mod4)), reverse(xa_cmod_xcmcold(mod4)))
    optuser = xa_peephole_for_mod(rawuser, mod4)
    udata = xa_build_user_data(mod4)
    return [optstd, optuser, udata]

# Relax full runtime, stdlib, user code, and data sections to compute exact VAs and emit a Lean 4 verification file.
# !caps: (!jit !io !try)
def xa_dump_ir_lean_core(forms, o2):
    pfx = xa_rt_build_prefix()
    rtrcode = head(pfx)
    rtend = nth(1, pfx)
    rttbl = nth(2, pfx)
    rtdata = nth(3, pfx)
    uir = xa_build_user_ir_for_lean(forms, o2)
    optstd = head(uir)
    optuser = nth(1, uir)
    udata = nth(2, uir)
    srel = xa_relax_code_chunk(optstd, rtend, 4194304, rttbl)
    stdend = head(srel)
    tbls = nth(1, srel)
    urel = xa_relax_code_chunk(optuser, stdend, 4194304, tbls)
    codeend = head(urel)
    tbl1 = nth(1, urel)
    rcode = nth(2, urel)
    rtnorm = xa_norm_insts(rtdata)
    unorm = xa_norm_insts(udata)
    dataoff = xa_page_align(codeend)
    datavaddr = (4194304 + dataoff)
    p1rd = xa_pass1_loop(rtnorm, 0, datavaddr, tbl1)
    rtdsz = head(p1rd)
    p1ud = xa_pass1_loop(unorm, rtdsz, datavaddr, tail(p1rd))
    datasz = head(p1ud)
    tbl2 = tail(p1ud)
    bsspad = xa_align8_pad(datasz)
    bssvaddr = ((datavaddr + datasz) + bsspad)
    fulltbl = xa_lbl_put("xa_bss_base", bssvaddr, tbl2)
    __th_1 = None
    __th_2 = xa_lean_collect_rt_vex_loop(rtrcode, 176, 4194304, fulltbl, __th_1)
    __th_3 = xa_lean_collect_ir_raw(rcode, stdend, 4194304, fulltbl, __th_2)
    __th_4 = xa_lean_collect_ir_raw(unorm, rtdsz, datavaddr, fulltbl, __th_3)
    __th_5 = reverse(__th_4)
    return xa_lean_format_live_ir(__th_5)

# Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O1`.
# !caps: (!jit !io !try)
def xa_dump_ir_lean(forms):
    return xa_dump_ir_lean_core(forms, None)

# Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O2`.
# !caps: (!jit !io !try)
def xa_dump_ir_lean_o2(forms):
    return xa_dump_ir_lean_core(forms, True)

# Compile forms at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_ir_lean_to(forms, out_path):
    src = xa_dump_ir_lean_core(forms, None)
    _ = write_file(out_path, src)
    return "OK"

# Compile forms at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_ir_lean_o2_to(forms, out_path):
    src = xa_dump_ir_lean_core(forms, True)
    _ = write_file(out_path, src)
    return "OK"

# Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
def xa_ir_sexp_esc_loop(s, i, start, n, acc):
    if (i >= n):
        if (acc is None):
            return xa_cat3("\"", s, "\"")
        else:
            tail_2 = (cons(al_sub(s, start, n), acc) if (start < n) else acc)
            return xa_join_rev(cons("\"", tail_2))
    else:
        c = al_at(s, i)
        esc = (lambda __xar_k: ("\\\\" if al_equal(__xar_k, 92) else ("\\\"" if al_equal(__xar_k, 34) else ("\\n" if al_equal(__xar_k, 10) else ("\\r" if al_equal(__xar_k, 13) else ("\\t" if al_equal(__xar_k, 9) else None))))))(c)
        if (esc is None):
            return xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), start, n, acc)
        else:
            a1 = (cons("\"", acc) if (acc is None) else acc)
            a2 = (cons(al_sub(s, start, i), a1) if (start < i) else a1)
            return xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), al_wrap((i + 1)), n, cons(esc, a2))

# Serialize a string as a double-quoted escaped S-expression literal.
def xa_ir_sexp_esc(s):
    return xa_ir_sexp_esc_loop(s, 0, 0, al_len(s), None)

# Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
def xa_ir_sexp_arg(v):
    if numberp(v):
        return str(v)
    elif stringp(v):
        return xa_ir_sexp_esc(v)
    elif (v is None):
        return "nil"
    elif al_eq(v, True):
        return "t"
    elif symbolp(v):
        return str(v)
    else:
        return xa_ir_sexp_esc(str(v))

# Format remaining operands of an instruction with 4+ arguments into an S-expression line.
def xa_ir_sexp_args_loop(args, acc):
    if (args is None):
        return xa_join_rev(cons(")\n", acc))
    else:
        return xa_ir_sexp_args_loop(tail(args), cons(xa_ir_sexp_arg(head(args)), cons(" ", acc)))

# Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
def xa_ir_sexp_inst(ins):
    op = head(ins)
    if al_num_eq(op, 48):
        arg = nth(1, ins)
        n = (al_len(arg) if stringp(arg) else (arg if numberp(arg) else 0))
        return xa_cat3("(48 ", str(n), ")\n")
    else:
        args = tail(ins)
        if (args is None):
            return xa_cat3("(", str(op), ")\n")
        else:
            a0 = xa_ir_sexp_arg(head(args))
            r1 = tail(args)
            if (r1 is None):
                return xa_cat5("(", str(op), " ", a0, ")\n")
            else:
                a1 = xa_ir_sexp_arg(head(r1))
                r2 = tail(r1)
                if (r2 is None):
                    return xa_cat4(xa_cat4("(", str(op), " ", a0), " ", a1, ")\n")
                else:
                    a2 = xa_ir_sexp_arg(head(r2))
                    r3 = tail(r2)
                    if (r3 is None):
                        return xa_cat4(xa_cat4("(", str(op), " ", a0), xa_cat3(" ", a1, " "), a2, ")\n")
                    else:
                        return xa_ir_sexp_args_loop(args, cons(str(op), cons("(", None)))

# Serialize a list of IR instructions into an S-expression list body.
def xa_ir_sexp_list_loop(insts, acc):
    if (insts is None):
        return xa_join_rev(cons(")", acc))
    else:
        return xa_ir_sexp_list_loop(tail(insts), cons(xa_ir_sexp_inst(head(insts)), acc))

# Serialize an IR instruction sequence as a parenthesized S-expression list.
def xa_ir_sexp_list(insts):
    if (insts is None):
        return "()"
    else:
        return xa_ir_sexp_list_loop(insts, cons("(\n", None))

# Build `(xa-ir-dump <o2?> <std-ir> <user-ir>)` S-expression text for differential and encoder tooling.
# !caps: (!jit !io !try)
def xa_dump_ir_sexp_core(forms, o2):
    uir = xa_build_user_ir_for_lean(forms, o2)
    optstd = xa_norm_insts(head(uir))
    optuser = xa_norm_insts(nth(1, uir))
    flag = ("t" if al_truthy(o2) else "nil")
    sstd = xa_ir_sexp_list(optstd)
    susr = xa_ir_sexp_list(optuser)
    return xa_cat5(xa_cat3("(xa-ir-dump ", flag, "\n"), sstd, "\n", susr, ")\n")

# Dump `-O1` compiled IR as S-expressions to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_ir_sexp_to(forms, out_path):
    src = xa_dump_ir_sexp_core(forms, None)
    _ = write_file(out_path, src)
    return "OK"

# Dump `-O2` compiled IR as S-expressions to `out-path`.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_ir_sexp_o2_to(forms, out_path):
    src = xa_dump_ir_sexp_core(forms, True)
    _ = write_file(out_path, src)
    return "OK"

# Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
def xa_assemble_raw_ir_elf(codeinsts):
    return xa_emit_elf_packed(codeinsts, None, 0)

# Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
# !caps: !fs-rw
def xa_emit_raw_ir_gas_to(codeinsts, out_path):
    txt = xa_emit_gas(codeinsts, None, 0)
    _ = write_file(out_path, txt)
    return "OK"

# Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
def xa_enc_chunk_len(ch):
    if stringp(ch):
        return al_len(ch)
    elif (ch < 0):
        return (0 - ch)
    else:
        return (ch >> 56)

# Sum the encoded byte lengths of all chunks produced for a single IR instruction.
def xa_enc_chunks_len(chs, acc):
    if (chs is None):
        return acc
    else:
        return xa_enc_chunks_len(tail(chs), (acc + xa_enc_chunk_len(head(chs))))

# Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
def xa_check_enc_sizes_loop(insts, pos, codeend, tbl, idx):
    if (insts is None):
        if (not al_equal(pos, codeend)):
            raise RuntimeError(xa_cat4("enc-size total mismatch: pos=", str(pos), " codeend=", str(codeend)))
        else:
            return ("OK:" + str(idx))
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        va = (4194304 + pos)
        chs = xa_enc_inst_raw(ins, va, tbl, None)
        actual = xa_enc_chunks_len(chs, 0)
        if (not al_equal(actual, sz)):
            raise RuntimeError(xa_cat5(
    xa_cat4("enc-size mismatch at idx=", str(idx), " op=", str(head(ins))),
    " expected=",
    str(sz),
    " actual=",
    str(actual)
))
        else:
            return xa_check_enc_sizes_loop(tail(insts), (pos + sz), codeend, tbl, (idx + 1))

# Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
def xa_check_enc_sizes(codeinsts):
    ninsts = xa_norm_insts(codeinsts)
    rel = xa_relax_code_chunk(ninsts, 176, 4194304, None)
    codeend = head(rel)
    tbl1 = nth(1, rel)
    rcode = nth(2, rel)
    return xa_check_enc_sizes_loop(rcode, 176, codeend, tbl1, 0)

# Check whether an S-expression form is a `(defmacro ...)` definition.
def xa_umac_form_is_defmacro_p(f):
    return (pairp(f) and (symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "defmacro")))

# Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
def xa_umac_has_defmacro_loop(stk):
    if (pairp(stk) is None):
        return None
    else:
        f = head(stk)
        rem = tail(stk)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            return True
        elif (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            pairp(tail(tail(f)))):
            return xa_umac_has_defmacro_loop(xa_mod_push_any(tail(tail(f)), rem))
        else:
            return xa_umac_has_defmacro_loop(rem)

# Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
def xa_umac_has_defmacro_p(forms):
    return xa_umac_has_defmacro_loop(forms)

# Push all elements of a vector literal onto a symbol-scanning worklist.
def xa_umac_push_vec(v, i, n, stk):
    if (i >= n):
        return stk
    else:
        return xa_umac_push_vec(v, (i + 1), n, cons(al_at(v, i), stk))

# Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
def xa_umac_xam_pfx_p(s):
    return (
        al_bool((al_len(s) >= 6)) and
        (
            al_bool(al_num_eq(al_at(s, 0), 95)) and
            (al_bool(al_num_eq(al_at(s, 1), 95)) and al_equal(al_sub(string_downcase(s), 0, 6), "__xam_"))
        )
    )

# Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
def xa_umac_xam_pre_digits_p(low, i, n):
    if (i >= n):
        return None
    else:
        c = al_at(low, i)
        if al_equal(c, 95):
            return (al_bool((i > 7)) and al_bool(((i + 1) < n)))
        elif ((c >= 48) and (c <= 57)):
            return xa_umac_xam_pre_digits_p(low, (i + 1), n)
        else:
            return None

# Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
def xa_umac_xam_pre_p(s):
    low = string_downcase(s)
    n = al_len(low)
    return (
        (xa_umac_xam_pre_digits_p(low, 7, n) if al_equal(al_sub(low, 0, 7), "__xam_p") else None)
        if (n >= 10)
        else None
    )

# Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
def xa_umac_xam_bad_p(s, allow_pre):
    return (
        (al_bool((allow_pre is None)) or al_bool((xa_umac_xam_pre_p(s) is None)))
        if al_truthy(xa_umac_xam_pfx_p(s))
        else None
    )

# Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
def xa_umac_chk_no_xam_in(stk, allow_pre):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_truthy(xa_umac_xam_bad_p(str(e), allow_pre)):
                raise RuntimeError(("Forbidden internal macro symbol in user code: " + str(e)))
            else:
                return xa_umac_chk_no_xam_in(rem, allow_pre)
        elif pairp(e):
            return xa_umac_chk_no_xam_in(cons(head(e), cons(tail(e), rem)), allow_pre)
        elif vecp(e):
            return xa_umac_chk_no_xam_in(xa_umac_push_vec(e, 0, al_len(e), rem), allow_pre)
        else:
            return xa_umac_chk_no_xam_in(rem, allow_pre)

# Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
def xa_umac_chk_no_xam_pre_only(stk):
    if (stk is None):
        return True
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            if al_truthy(xa_umac_xam_pre_p(str(e))):
                raise RuntimeError(("Forbidden internal macro symbol in user code: " + str(e)))
            else:
                return xa_umac_chk_no_xam_pre_only(rem)
        elif pairp(e):
            return xa_umac_chk_no_xam_pre_only(cons(head(e), cons(tail(e), rem)))
        elif vecp(e):
            return xa_umac_chk_no_xam_pre_only(xa_umac_push_vec(e, 0, al_len(e), rem))
        else:
            return xa_umac_chk_no_xam_pre_only(rem)

# Reject every `__xam_*` symbol anywhere in user source before macro expansion.
def xa_umac_chk_no_xam_loop(stk):
    return xa_umac_chk_no_xam_in(stk, None)

# Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
def xa_umac_cap_atom_p(x):
    return (symbolp(x) and (al_bool((al_len(str(x)) > 1)) and al_equal(al_at(str(x), 0), 33)))

# Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
def xa_umac_cap_spec_p(x):
    return al_or(xa_umac_cap_atom_p(x), lambda: (xa_umac_cap_atom_p(head(x)) if pairp(x) else None))

# Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
def xa_umac_reserved_p(hn):
    return (
        al_equal(hn, "nil") or
        (
            al_equal(hn, "t") or
            (
                al_equal(hn, "quote") or
                (
                    al_equal(hn, "quasiquote") or
                    (
                        al_equal(hn, "unquote") or
                        (
                            al_equal(hn, "unquote-splicing") or
                            (
                                al_equal(hn, "if") or
                                (
                                    al_equal(hn, "cond") or
                                    (
                                        al_equal(hn, "case") or
                                        (
                                            al_equal(hn, "match") or
                                            (
                                                al_equal(hn, "recv-match") or
                                                (
                                                    al_equal(hn, "let") or
                                                    (
                                                        al_equal(hn, "let*") or
                                                        (
                                                            al_equal(hn, "par-let") or
                                                            (
                                                                al_equal(hn, "mv-let") or
                                                                (
                                                                    al_equal(hn, "bind") or
                                                                    (
                                                                        al_equal(hn, "lambda") or
                                                                        (
                                                                            al_equal(hn, "progn") or
                                                                            (
                                                                                al_equal(hn, "and") or
                                                                                (
                                                                                    al_equal(hn, "or") or
                                                                                    (
                                                                                        al_equal(hn, "def") or
                                                                                        (
                                                                                            al_equal(hn, "defun") or
                                                                                            (
                                                                                                al_equal(hn, "def-") or
                                                                                                (
                                                                                                    al_equal(hn, "defun-local") or
                                                                                                    (
                                                                                                        al_equal(hn, "defmacro") or
                                                                                                        (
                                                                                                            al_equal(hn, "struct") or
                                                                                                            (
                                                                                                                al_equal(hn, "defstruct") or
                                                                                                                (
                                                                                                                    al_equal(hn, "data") or
                                                                                                                    (
                                                                                                                        al_equal(hn, "type") or
                                                                                                                        (
                                                                                                                            al_equal(hn, "module") or
                                                                                                                            (
                                                                                                                                al_equal(hn, "import") or
                                                                                                                                (
                                                                                                                                    al_equal(hn, "export") or
                                                                                                                                    (
                                                                                                                                        al_equal(hn, "law") or
                                                                                                                                        (
                                                                                                                                            al_equal(hn, "bidi-law") or
                                                                                                                                            (
                                                                                                                                                al_equal(hn, "verify-theorem") or
                                                                                                                                                (
                                                                                                                                                    al_equal(hn, "requires") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(hn, "ensures") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(hn, "decreases") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(hn, "setq") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(hn, "defvar") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(hn, "while") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(hn, "with-arena") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(hn, "catch-return") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(hn, "return-val") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(hn, "values") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(hn, "future") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(hn, "map") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(hn, "->>") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (al_bool((al_len(hn) >= 5)) and al_equal(al_sub(hn, 0, 5), "__xa_")) or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (al_bool((al_len(hn) >= 6)) and al_equal(al_sub(hn, 0, 6), "__xam_")) or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (al_bool((al_len(hn) >= 7)) and al_equal(al_sub(hn, 0, 7), "xa-std-")) or
                                                                                                                                                                                                                (al_bool((al_len(hn) >= 8)) and al_equal(al_sub(hn, 0, 8), "xa-pvec-"))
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

# Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
def xa_umac_parse_params_loop(ps, seen, fixed, mname):
    if (ps is None):
        return cons(reverse(fixed), None)
    elif symbolp(ps):
        pn = string_downcase(str(ps))
        if (al_equal(pn, "nil") or
            al_equal(pn, "t") or
            al_equal(pn, "&rest") or
            al_truthy(xa_umac_xam_pfx_p(pn)) or
            al_truthy(xa_chk_bad_bind_p(pn, None))):
            raise RuntimeError(("Invalid defmacro rest parameter in " + mname))
        elif (not (xa_avl_get(pn, seen) is None)):
            raise RuntimeError(("Duplicate defmacro parameter " + (pn + (" in " + mname))))
        else:
            return cons(reverse(fixed), ps)
    elif pairp(ps):
        p = head(ps)
        tl = tail(ps)
        if ((symbolp(p) is None) or (p is None) or al_eq(p, True)):
            raise RuntimeError(("Invalid defmacro parameter in " + mname))
        else:
            pn = string_downcase(str(p))
            if al_equal(pn, "&rest"):
                if ((pairp(tl) is None) or
                    (not (tail(tl) is None)) or
                    (symbolp(head(tl)) is None) or
                    (head(tl) is None) or
                    al_eq(head(tl), True)):
                    raise RuntimeError(("Malformed &rest parameter in defmacro " + mname))
                else:
                    rn = string_downcase(str(head(tl)))
                    if (al_equal(rn, "&rest") or
                        al_truthy(xa_umac_xam_pfx_p(rn)) or
                        al_truthy(xa_chk_bad_bind_p(rn, None))):
                        raise RuntimeError(("Invalid &rest parameter name in defmacro " + mname))
                    elif (not (xa_avl_get(rn, seen) is None)):
                        raise RuntimeError(("Duplicate defmacro parameter " + (rn + (" in " + mname))))
                    else:
                        return cons(reverse(fixed), head(tl))
            elif (al_truthy(xa_umac_xam_pfx_p(pn)) or al_truthy(xa_chk_bad_bind_p(pn, None))):
                raise RuntimeError(("Invalid defmacro parameter " + (pn + (" in " + mname))))
            elif (not (xa_avl_get(pn, seen) is None)):
                raise RuntimeError(("Duplicate defmacro parameter " + (pn + (" in " + mname))))
            else:
                return xa_umac_parse_params_loop(tl, xa_avl_put(pn, True, seen), cons(p, fixed), mname)
    else:
        raise RuntimeError(("Malformed parameter list in defmacro " + mname))

# Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
def xa_umac_gs_prefix(s):
    if (symbolp(s) is None):
        return None
    else:
        st = str(s)
        n = al_len(st)
        if ((n >= 2) and al_equal(al_at(st, (n - 1)), 35)):
            return al_sub(st, 0, (n - 1))
        else:
            return None

# CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
def xa_umac_rw_gs_eval(expr, qqmode, depth, kstk):
    if (pairp(expr) is None):
        if (al_truthy(qqmode) and al_equal(depth, 0)):
            pfx = xa_umac_gs_prefix(expr)
            if (pfx is None):
                return xa_umac_rw_gs_cont(expr, kstk)
            else:
                return xa_umac_rw_gs_cont([sym("unquote"), [sym("__xam_mg"), sym("__xam_mid"), pfx]], kstk)
        else:
            return xa_umac_rw_gs_cont(expr, kstk)
    elif al_truthy(qqmode):
        hd = head(expr)
        tl = tail(expr)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "unquote") or
                al_equal(string_downcase(str(hd)), "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_equal(depth, 0):
                return xa_umac_rw_gs_eval(head(tl), None, 0, cons([(3 if al_equal(string_downcase(str(hd)), "unquote-splicing") else 2), hd], kstk))
            else:
                return xa_umac_rw_gs_eval(head(tl), True, (depth - 1), cons([2, hd], kstk))
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_umac_rw_gs_eval(head(tl), True, (depth + 1), cons([2, hd], kstk))
        else:
            return xa_umac_rw_gs_eval(hd, True, depth, cons([0, tl, True, depth], kstk))
    else:
        hd = head(expr)
        tl = tail(expr)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "quote") or
                al_equal(string_downcase(str(hd)), "__xa_vec_lit"))):
            return xa_umac_rw_gs_cont(expr, kstk)
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_umac_rw_gs_eval(head(tl), True, 0, cons([2, hd], kstk))
        else:
            return xa_umac_rw_gs_eval(hd, None, 0, cons([0, tl, None, 0], kstk))

# Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
def xa_umac_rw_gs_cont(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        kind = head(fr)
        if al_equal(kind, 0):
            return xa_umac_rw_gs_eval(nth(1, fr), nth(2, fr), nth(3, fr), cons([1, val], rem))
        elif al_equal(kind, 1):
            return xa_umac_rw_gs_cont(cons(nth(1, fr), val), rem)
        elif al_equal(kind, 3):
            return xa_umac_rw_gs_cont([nth(1, fr), [sym("__xam_spl"), val]], rem)
        else:
            return xa_umac_rw_gs_cont([nth(1, fr), val], rem)

# Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
def xa_umac_parse_mg_id_loop(s, i, n, acc):
    if (i >= n):
        return -1
    else:
        c = al_at(s, i)
        if al_equal(c, 95):
            if (i > 5):
                return acc
            else:
                return -1
        elif ((c >= 48) and (c <= 57)):
            return xa_umac_parse_mg_id_loop(s, (i + 1), n, ((acc * 10) + (c - 48)))
        else:
            return -1

# Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
def xa_umac_max_mg_loop(stk, best):
    if (stk is None):
        return best
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            raw = str(x)
            n = al_len(raw)
            if ((n > 6) and al_num_eq(al_at(raw, 0), 95) and al_num_eq(al_at(raw, 1), 95)):
                s = string_downcase(raw)
                if al_equal(al_sub(s, 0, 5), "__mg_"):
                    v = xa_umac_parse_mg_id_loop(s, 5, n, 0)
                    return xa_umac_max_mg_loop(rem, (v if (v > best) else best))
                else:
                    return xa_umac_max_mg_loop(rem, best)
            else:
                return xa_umac_max_mg_loop(rem, best)
        elif pairp(x):
            return xa_umac_max_mg_loop(cons(head(x), cons(tail(x), rem)), best)
        elif vecp(x):
            return xa_umac_max_mg_loop(xa_umac_push_vec(x, 0, al_len(x), rem), best)
        else:
            return xa_umac_max_mg_loop(rem, best)

# Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
def xa_umac_mg_uniq_loop(stk, seen, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            raw = str(x)
            n = al_len(raw)
            if ((n > 6) and al_num_eq(al_at(raw, 0), 95) and al_num_eq(al_at(raw, 1), 95)):
                s = string_downcase(raw)
                v = (xa_umac_parse_mg_id_loop(s, 5, n, 0) if al_equal(al_sub(s, 0, 5), "__mg_") else -1)
                if ((v >= 0) and (xa_sb_has_p(s, seen) is None)):
                    return xa_umac_mg_uniq_loop(rem, xa_avl_put(s, True, seen), cons(s, acc))
                else:
                    return xa_umac_mg_uniq_loop(rem, seen, acc)
            else:
                return xa_umac_mg_uniq_loop(rem, seen, acc)
        elif pairp(x):
            return xa_umac_mg_uniq_loop(cons(head(x), cons(tail(x), rem)), seen, acc)
        elif vecp(x):
            return xa_umac_mg_uniq_loop(xa_umac_push_vec(x, 0, al_len(x), rem), seen, acc)
        else:
            return xa_umac_mg_uniq_loop(rem, seen, acc)

# Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
def xa_umac_list_to_avl(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_umac_list_to_avl(tail(xs), xa_avl_put(head(xs), True, acc))

# Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
def xa_umac_mg_ids_loop(stk, acc):
    if (stk is None):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if symbolp(x):
            raw = str(x)
            n = al_len(raw)
            if ((n > 6) and al_num_eq(al_at(raw, 0), 95) and al_num_eq(al_at(raw, 1), 95)):
                s = string_downcase(raw)
                v = (xa_umac_parse_mg_id_loop(s, 5, n, 0) if al_equal(al_sub(s, 0, 5), "__mg_") else -1)
                return xa_umac_mg_ids_loop(rem, (cons(s, acc) if (v >= 0) else acc))
            else:
                return xa_umac_mg_ids_loop(rem, acc)
        elif pairp(x):
            return xa_umac_mg_ids_loop(cons(head(x), cons(tail(x), rem)), acc)
        elif vecp(x):
            return xa_umac_mg_ids_loop(xa_umac_push_vec(x, 0, al_len(x), rem), acc)
        else:
            return xa_umac_mg_ids_loop(rem, acc)

# Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form.
def xa_umac_add_struct_ops(sname, fields, f, hmap):
    if (fields is None):
        return hmap
    else:
        fl = head(fields)
        fn = string_downcase(str((head(fl) if pairp(fl) else fl)))
        __th_1 = hmap
        __th_2 = xa_avl_put((sname + ("-" + fn)), f, __th_1)
        __th_3 = xa_avl_put((sname + ("-with-" + fn)), f, __th_2)
        return xa_umac_add_struct_ops(sname, tail(fields), f, __th_3)

# Index generated ADT constructor variant names back to their defining `data` form.
def xa_umac_add_data_ops(vars, f, hmap):
    if (vars is None):
        return hmap
    else:
        v = head(vars)
        vn = string_downcase(str((head(v) if pairp(v) else v)))
        h1 = xa_avl_put(vn, f, hmap)
        return xa_umac_add_data_ops(tail(vars), f, h1)

# Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
def xa_umac_index_helpers_in(forms, vmap, tmap, allow_pre):
    if (forms is None):
        return cons(vmap, tmap)
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (xa_list_len(f) >= 4) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                nm = string_downcase(str(xa_def_hdr_name(nth(1, f))))
                if (al_truthy(nth(2, sig)) or al_truthy(xa_umac_xam_bad_p(nm, allow_pre))):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    return xa_umac_index_helpers_in(tail(forms), xa_avl_put(nm, f, vmap), tmap, allow_pre)
            elif (al_equal(hn, "type") and
                al_equal(xa_list_len(f), 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tn = nth(0, hinfo)
                if al_truthy(xa_umac_xam_bad_p(tn, allow_pre)):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    return xa_umac_index_helpers_in(tail(forms), vmap, xa_avl_put(tn, f, tmap), allow_pre)
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sn = nth(0, hinfo)
                if al_truthy(xa_umac_xam_bad_p(sn, allow_pre)):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                    fields = xa_mac_struct_fields_in_with(f, None, tpset)
                    v1 = xa_avl_put(("make-" + sn), f, xa_avl_put((sn + "-p"), f, vmap))
                    v2 = xa_umac_add_struct_ops(sn, fields, f, v1)
                    t1 = xa_avl_put(sn, f, tmap)
                    return xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
            elif (al_equal(hn, "data") and
                (xa_list_len(f) >= 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tn = nth(0, hinfo)
                if al_truthy(xa_umac_xam_bad_p(tn, allow_pre)):
                    return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                else:
                    v1 = xa_avl_put((tn + "-p"), f, vmap)
                    v2 = xa_umac_add_data_ops(tail(tail(f)), f, v1)
                    t1 = xa_avl_put(tn, f, tmap)
                    return xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
            else:
                return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
        else:
            return xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)

# Wrapper around `xa-umac-index-helpers-in` disallowing `__xam_p*` placeholder names.
def xa_umac_index_helpers(forms, vmap):
    return xa_umac_index_helpers_in(forms, vmap, None, None)

# Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
def xa_umac_bind_one_avl(p, lex):
    s = (head(p) if pairp(p) else p)
    if (symbolp(s) and (not (s is None))):
        sn = string_downcase(str(s))
        if al_equal(sn, "&rest"):
            return lex
        else:
            return xa_avl_put(sn, True, lex)
    else:
        return lex

# Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
def xa_umac_bind_ps_avl(ps, lex):
    if (ps is None):
        return lex
    elif pairp(ps):
        return xa_umac_bind_ps_avl(tail(ps), xa_umac_bind_one_avl(head(ps), lex))
    else:
        return xa_umac_bind_one_avl(ps, lex)

# Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
# a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
def xa_umac_pat_lex_avl(stk, lex):
    if (stk is None):
        return lex
    else:
        p = head(stk)
        rem = tail(stk)
        if ((p is None) or al_eq(p, True) or numberp(p) or stringp(p)):
            return xa_umac_pat_lex_avl(rem, lex)
        elif symbolp(p):
            sn = string_downcase(str(p))
            if al_equal(sn, "_"):
                return xa_umac_pat_lex_avl(rem, lex)
            else:
                return xa_umac_pat_lex_avl(rem, xa_avl_put(sn, True, lex))
        elif pairp(p):
            if (symbolp(head(p)) and
                (al_equal(string_downcase(str(head(p))), "quote") or
                    al_equal(string_downcase(str(head(p))), "__xa_vec_lit"))):
                return xa_umac_pat_lex_avl(rem, lex)
            else:
                return xa_umac_pat_lex_avl(xa_mod_push_any(tail(p), rem), lex)
        else:
            return xa_umac_pat_lex_avl(rem, lex)

# Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
# `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
def xa_umac_clause_pat_lex_avl(pat, lex):
    if (symbolp(pat) and (not (pat is None)) and al_equal(string_downcase(str(pat)), "else")):
        return lex
    else:
        return xa_umac_pat_lex_avl([pat], lex)

# Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
def xa_umac_push_lex_list(xs, lex, stk):
    if (xs is None):
        return stk
    elif pairp(xs):
        return xa_umac_push_lex_list(tail(xs), lex, cons(cons(head(xs), lex), stk))
    else:
        return cons(cons(xs, lex), stk)

# Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
def xa_umac_push_qq_unq(stk, lex, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        d = tail(it)
        if (pairp(e) is None):
            return xa_umac_push_qq_unq(rem, lex, out)
        else:
            hd = head(e)
            tl = tail(e)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "unquote") or
                    al_equal(string_downcase(str(hd)), "unquote-splicing")) and
                pairp(tl) and
                (tail(tl) is None)):
                if al_equal(d, 0):
                    return xa_umac_push_qq_unq(rem, lex, cons(cons(head(tl), lex), out))
                else:
                    return xa_umac_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), lex, out)
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tl) and
                (tail(tl) is None)):
                return xa_umac_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), lex, out)
            else:
                return xa_umac_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out)

# Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
def xa_umac_scan_let_bnds(bnds, lex, blex, is_st, stk):
    if (pairp(bnds) is None):
        return cons(stk, blex)
    else:
        b = head(bnds)
        if (pairp(b) and pairp(tail(b)) and (tail(tail(b)) is None)):
            s1 = cons(cons(nth(1, b), (blex if al_truthy(is_st) else lex)), stk)
            nb = xa_umac_bind_one_avl(head(b), blex)
            return xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, s1)
        else:
            nb = (xa_umac_bind_one_avl(head(b), blex) if pairp(b) else xa_umac_bind_one_avl(b, blex))
            return xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, stk)

# Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
def xa_umac_scan_case_cls(cls, lex, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_umac_scan_case_cls(tail(cls), lex, xa_umac_push_lex_list(tail(cl), lex, stk))
        else:
            return xa_umac_scan_case_cls(tail(cls), lex, stk)

# Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
def xa_umac_push_pat_ctors(pstk, lex, stk):
    if (pstk is None):
        return stk
    else:
        p = head(pstk)
        rem = tail(pstk)
        if (pairp(p) is None):
            return xa_umac_push_pat_ctors(rem, lex, stk)
        else:
            hd = head(p)
            if (symbolp(hd) is None):
                return xa_umac_push_pat_ctors(rem, lex, stk)
            else:
                hn = string_downcase(str(hd))
                if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                    return xa_umac_push_pat_ctors(rem, lex, stk)
                elif (al_equal(hn, "or") or
                    al_equal(hn, "cons") or
                    al_equal(hn, "list") or
                    al_equal(hn, "vec") or
                    al_equal(hn, "and") or
                    al_equal(hn, "as")):
                    return xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, stk)
                else:
                    return xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, cons(cons(hd, lex), stk))

# Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
def xa_umac_scan_match_cls(cls, isrecv, lex, stk):
    if (pairp(cls) is None):
        return stk
    else:
        cl = head(cls)
        if (pairp(cl) is None):
            return xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk)
        else:
            pat = head(cl)
            crem = tail(cl)
            if (al_truthy(isrecv) and
                pairp(pat) and
                symbolp(head(pat)) and
                al_equal(string_downcase(str(head(pat))), ":after") and
                pairp(tail(pat))):
                return xa_umac_scan_match_cls(tail(cls), isrecv, lex, cons(cons(nth(1, pat), lex), xa_umac_push_lex_list(crem, lex, stk)))
            else:
                nlex = xa_umac_clause_pat_lex_avl(pat, lex)
                stk1 = xa_umac_push_pat_ctors([pat], lex, xa_umac_push_lex_list(crem, nlex, stk))
                return xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk1)

# Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
def xa_umac_scan_eval_syms(stk, out):
    if (stk is None):
        return out
    else:
        it = head(stk)
        rem = tail(stk)
        e = head(it)
        lex = tail(it)
        if symbolp(e):
            sn = string_downcase(str(e))
            if (not (xa_avl_get(sn, lex) is None)):
                return xa_umac_scan_eval_syms(rem, out)
            else:
                return xa_umac_scan_eval_syms(rem, cons(sn, out))
        elif (pairp(e) is None):
            return xa_umac_scan_eval_syms(rem, out)
        elif (symbolp(head(e)) is None):
            return xa_umac_scan_eval_syms(xa_umac_push_lex_list(e, lex, rem), out)
        else:
            hd = head(e)
            args = tail(e)
            hn = string_downcase(str(head(e)))
            if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
                return xa_umac_scan_eval_syms(rem, out)
            elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
                return xa_umac_scan_eval_syms(xa_umac_push_qq_unq([cons(head(args), 0)], lex, rem), out)
            elif ((al_equal(hn, "let") or al_equal(hn, "let*") or al_equal(hn, "par-let")) and pairp(args)):
                pr = xa_umac_scan_let_bnds(head(args), lex, lex, al_equal(hn, "let*"), rem)
                return xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), tail(pr), head(pr)), out)
            elif ((al_equal(hn, "mv-let") or al_equal(hn, "bind")) and pairp(args) and pairp(tail(args))):
                nlex = xa_umac_bind_ps_avl(head(args), lex)
                return xa_umac_scan_eval_syms(cons(cons(nth(1, args), lex), xa_umac_push_lex_list(tail(tail(args)), nlex, rem)), out)
            elif (al_equal(hn, "lambda") and pairp(args)):
                nlex = xa_umac_bind_ps_avl(head(args), lex)
                return xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), nlex, rem), out)
            elif (al_equal(hn, "case") and pairp(args)):
                return xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_case_cls(tail(args), lex, rem)), out)
            elif (al_equal(hn, "match") and pairp(args)):
                return xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_match_cls(tail(args), None, lex, rem)), out)
            elif al_equal(hn, "recv-match"):
                return xa_umac_scan_eval_syms(xa_umac_scan_match_cls(args, True, lex, rem), out)
            else:
                return xa_umac_scan_eval_syms(cons(cons(hd, lex), xa_umac_push_lex_list(args, lex, rem)), out)

# Check whether any symbol in a list matches an active macro name in `mset`.
def xa_umac_syms_hit_mset_p(syms, mset):
    if (syms is None):
        return None
    elif (not (xa_avl_get(head(syms), mset) is None)):
        return True
    else:
        return xa_umac_syms_hit_mset_p(tail(syms), mset)

# Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
def xa_umac_all_syms_loop(stk, out):
    if (stk is None):
        return out
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            return xa_umac_all_syms_loop(rem, cons(string_downcase(str(e)), out))
        elif pairp(e):
            return xa_umac_all_syms_loop(cons(head(e), cons(tail(e), rem)), out)
        elif vecp(e):
            return xa_umac_all_syms_loop(xa_umac_push_vec(e, 0, al_len(e), rem), out)
        else:
            return xa_umac_all_syms_loop(rem, out)

# Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
def xa_umac_tag_type_syms(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_umac_tag_type_syms(tail(syms), cons(cons(True, head(syms)), acc))

# Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
def xa_umac_tag_val_syms(syms, acc):
    if (syms is None):
        return acc
    else:
        return xa_umac_tag_val_syms(tail(syms), cons(cons(None, head(syms)), acc))

# Collect type-namespace symbols referenced in a `struct` definition's field annotations.
def xa_umac_struct_field_type_syms(fields, acc):
    if (pairp(fields) is None):
        return acc
    else:
        fl = head(fields)
        if (pairp(fl) and pairp(tail(fl))):
            return xa_umac_struct_field_type_syms(tail(fields), xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(1, fl)], None), acc))
        else:
            return xa_umac_struct_field_type_syms(tail(fields), acc)

# Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
def xa_umac_data_var_type_syms(vars, acc):
    if (pairp(vars) is None):
        return acc
    else:
        v = head(vars)
        if (pairp(v) and pairp(tail(v))):
            return xa_umac_data_var_type_syms(tail(vars), xa_umac_struct_field_type_syms(tail(v), acc))
        else:
            return xa_umac_data_var_type_syms(tail(vars), acc)

# Collect type-namespace symbols referenced in a function's parameter type annotations.
def xa_umac_param_type_syms(ps, acc):
    if (pairp(ps) is None):
        return acc
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p))):
            return xa_umac_param_type_syms(tail(ps), xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(1, p)], None), acc))
        else:
            return xa_umac_param_type_syms(tail(ps), acc)

# Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
def xa_umac_param_ref_evals(ps, lex, stk):
    if (pairp(ps) is None):
        return stk
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            return xa_umac_param_ref_evals(tail(ps), lex, cons(cons(nth(2, p), lex), stk))
        else:
            return xa_umac_param_ref_evals(tail(ps), lex, stk)

# Check whether a return type annotation carries a refinement predicate.
def xa_umac_ret_ref_p(rt):
    return al_bool((not (tail(xa_split_ret_refinement_in(rt, None, None)) is None)))

# Collect type-namespace symbols referenced inside a return-type annotation.
def xa_umac_ret_type_syms(rt, acc):
    return xa_umac_tag_type_syms(xa_umac_all_syms_loop([rt], None), acc)

# Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
def xa_umac_ret_ref_evals(rt, lex, stk):
    if al_truthy(xa_umac_ret_ref_p(rt)):
        return cons(cons(nth(1, rt), xa_avl_put("result", True, lex)), stk)
    else:
        return stk

# Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
def xa_umac_filter_data_syms(syms, vmap, acc):
    if (syms is None):
        return acc
    else:
        nm = head(syms)
        hit = xa_avl_get(nm, vmap)
        if ((not (hit is None)) and
            pairp(tail(hit)) and
            symbolp(head(tail(hit))) and
            al_equal(string_downcase(str(head(tail(hit)))), "data")):
            return xa_umac_filter_data_syms(tail(syms), vmap, cons(cons(None, nm), acc))
        else:
            return xa_umac_filter_data_syms(tail(syms), vmap, acc)

# Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
def xa_umac_helper_extra_syms(hf, vmap):
    hhd = string_downcase(str(head(hf)))
    if (al_equal(hhd, "struct") or al_equal(hhd, "defstruct")):
        return xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "data"):
        return xa_umac_data_var_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "type"):
        return xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(2, hf)], None), None)
    elif (al_equal(hhd, "def") or
        al_equal(hhd, "defun") or
        al_equal(hhd, "def-") or
        al_equal(hhd, "defun-local")):
        sig = xa_split_defun_sig(tail(tail(tail(hf))))
        hlex = xa_umac_bind_ps_avl(nth(2, hf), None)
        ts1 = xa_umac_param_type_syms(nth(2, hf), None)
        ts2 = (xa_umac_ret_type_syms(nth(1, sig), ts1) if al_truthy(head(sig)) else ts1)
        rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None)
        rstk = (xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) if al_truthy(head(sig)) else rstk0)
        rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2)
        hbody = nth(4, sig)
        return xa_umac_filter_data_syms(xa_umac_all_syms_loop([hbody], None), vmap, rsyms)
    else:
        return None

# Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
def xa_umac_reach_loop(todo, vmap, tmap, all_mset, vseen, tseen, forms_acc):
    if (todo is None):
        return cons(True, forms_acc)
    else:
        it = head(todo)
        is_treq = head(it)
        nm = tail(it)
        rem = tail(todo)
        if al_truthy(is_treq):
            if (not (xa_avl_get(nm, tseen) is None)):
                return xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
            else:
                hit = xa_avl_get(nm, tmap)
                if (hit is None):
                    return xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, xa_avl_put(nm, True, tseen), forms_acc)
                else:
                    hf = tail(hit)
                    hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                    already = al_bool((not (xa_avl_get(hnm0, tseen) is None)))
                    tseen1 = xa_avl_put(nm, True, xa_avl_put(hnm0, True, tseen))
                    facc1 = (forms_acc if al_truthy(already) else cons(hf, forms_acc))
                    hsyms = (None if al_truthy(already) else xa_umac_helper_extra_syms(hf, vmap))
                    return xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen, tseen1, facc1)
        elif (not (xa_avl_get(nm, all_mset) is None)):
            return cons(None, None)
        elif (not (xa_avl_get(nm, vseen) is None)):
            return xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
        else:
            hit = xa_avl_get(nm, vmap)
            if (hit is None):
                return xa_umac_reach_loop(rem, vmap, tmap, all_mset, xa_avl_put(nm, True, vseen), tseen, forms_acc)
            else:
                hf = tail(hit)
                hhd = string_downcase(str(head(hf)))
                is_type = (
                    al_equal(hhd, "struct") or
                    (al_equal(hhd, "defstruct") or (al_equal(hhd, "data") or al_equal(hhd, "type")))
                )
                hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                vseen1 = (
                    xa_avl_put(nm, True, vseen)
                    if al_truthy(is_type)
                    else xa_avl_put(nm, True, xa_avl_put(hnm0, True, vseen))
                )
                tseen1 = (xa_avl_put(hnm0, True, tseen) if al_truthy(is_type) else tseen)
                already = (
                    al_bool((not (xa_avl_get(hnm0, tseen) is None)))
                    if al_truthy(is_type)
                    else al_bool((not (xa_avl_get(hnm0, vseen) is None)))
                )
                facc1 = (forms_acc if al_truthy(already) else cons(hf, forms_acc))
                is_def = (
                    al_equal(hhd, "def") or
                    (al_equal(hhd, "defun") or (al_equal(hhd, "def-") or al_equal(hhd, "defun-local")))
                )
                hbody = (
                    nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                    if (al_truthy(is_def) and (already is None))
                    else None
                )
                hlex = (xa_umac_bind_ps_avl(nth(2, hf), None) if (al_truthy(is_def) and (already is None)) else None)
                hsyms0 = (
                    None
                    if al_truthy(already)
                    else xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                )
                hsyms1 = (
                    xa_umac_filter_type_syms(xa_umac_all_syms_loop([hbody], None), tmap, hsyms0)
                    if (al_truthy(is_def) and (already is None))
                    else hsyms0
                )
                hsyms = (None if al_truthy(already) else xa_rev_prepend(xa_umac_helper_extra_syms(hf, vmap), hsyms1))
                return xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen1, tseen1, facc1)

# Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
def xa_umac_merge_helpers(hfs, hseen, acc):
    if (hfs is None):
        return cons(hseen, acc)
    else:
        hf = head(hfs)
        hhd = string_downcase(str(head(hf)))
        is_type = (
            al_equal(hhd, "struct") or
            (al_equal(hhd, "defstruct") or (al_equal(hhd, "data") or al_equal(hhd, "type")))
        )
        hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
        vs = head(hseen)
        ts = tail(hseen)
        if al_truthy(is_type):
            if (not (xa_avl_get(hnm0, ts) is None)):
                return xa_umac_merge_helpers(tail(hfs), hseen, acc)
            else:
                return xa_umac_merge_helpers(tail(hfs), cons(vs, xa_avl_put(hnm0, True, ts)), cons(hf, acc))
        elif (not (xa_avl_get(hnm0, vs) is None)):
            return xa_umac_merge_helpers(tail(hfs), hseen, acc)
        else:
            return xa_umac_merge_helpers(tail(hfs), cons(xa_avl_put(hnm0, True, vs), ts), cons(hf, acc))

# Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
def xa_umac_collect_macros(forms, mset, macs):
    if (forms is None):
        return cons(mset, reverse(macs))
    else:
        f = head(forms)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
                raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
            else:
                mnm = string_downcase(str(nth(1, f)))
                body = tail(tail(tail(f)))
                if al_truthy(xa_umac_reserved_p(mnm)):
                    raise RuntimeError(("Cannot define defmacro with reserved name: " + mnm))
                elif (not (xa_avl_get(mnm, mset) is None)):
                    raise RuntimeError(("Duplicate defmacro: " + mnm))
                elif (pairp(tail(body)) and al_truthy(xa_umac_cap_spec_p(head(body)))):
                    raise RuntimeError(("defmacro must be pure; capability annotations are not allowed on " + mnm))
                else:
                    _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm)
                    return xa_umac_collect_macros(tail(forms), xa_avl_put(mnm, True, mset), cons(f, macs))
        else:
            return xa_umac_collect_macros(tail(forms), mset, macs)

# Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
def xa_umac_filter_type_syms(syms, tmap, acc):
    if (syms is None):
        return acc
    else:
        nm = head(syms)
        if (not (xa_avl_get(nm, tmap) is None)):
            return xa_umac_filter_type_syms(tail(syms), tmap, cons(cons(True, nm), acc))
        else:
            return xa_umac_filter_type_syms(tail(syms), tmap, acc)

# Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
def xa_umac_split_ready(macs, all_mset, vmap, tmap, ready, defer, hseen, hacc):
    if (macs is None):
        return [reverse(ready), reverse(defer), reverse(hacc)]
    else:
        mf = head(macs)
        body = tail(tail(tail(mf)))
        mlex = xa_umac_bind_ps_avl(nth(2, mf), None)
        all_s = xa_umac_all_syms_loop([body], None)
        bsyms0 = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None), None)
        bsyms1 = xa_umac_filter_data_syms(all_s, vmap, bsyms0)
        bsyms = xa_umac_filter_type_syms(all_s, tmap, bsyms1)
        rr = xa_umac_reach_loop(bsyms, vmap, tmap, all_mset, None, None, None)
        if (head(rr) is None):
            return xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, ready, cons(mf, defer), hseen, hacc)
        else:
            mg = xa_umac_merge_helpers(tail(rr), hseen, hacc)
            return xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, cons(mf, ready), defer, head(mg), tail(mg))

# Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
def xa_umac_build_bnds(fixed, rest_sym, idx, acc):
    if (fixed is None):
        return reverse(
            (
                acc
                if (rest_sym is None)
                else cons([rest_sym, [sym("__xam_drop"), idx, sym("__xam_args")]], acc)
            )
        )
    else:
        return xa_umac_build_bnds(tail(fixed), rest_sym, (idx + 1), cons([head(fixed), [sym("nth"), idx, sym("__xam_args")]], acc))

# Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
def xa_umac_compile_one(idx, mf):
    mname = string_downcase(str(nth(1, mf)))
    ps = xa_umac_parse_params_loop(nth(2, mf), None, None, mname)
    fixed = head(ps)
    rest_sym = tail(ps)
    nfix = xa_list_len(fixed)
    raw_body = tail(tail(tail(mf)))
    body0 = (head(raw_body) if (tail(raw_body) is None) else cons(sym("progn"), raw_body))
    body1 = xa_umac_rw_gs_eval(body0, None, 0, None)
    bnds = xa_umac_build_bnds(fixed, rest_sym, 0, None)
    inner = (body1 if (bnds is None) else [sym("let"), bnds, body1])
    chk = (
        [
            sym("if"),
            [sym("not"), [sym("fx="), [sym("__xam_len"), sym("__xam_args"), 0], nfix]],
            [sym("error"), ("Macro " + (mname + (" expects " + (str(nfix) + " arg(s)"))))],
            inner
        ]
        if (rest_sym is None)
        else [
            sym("if"),
            [sym("fx<"), [sym("__xam_len"), sym("__xam_args"), 0], nfix],
            [sym("error"), ("Macro " + (mname + (" expects at least " + (str(nfix) + " arg(s)"))))],
            inner
        ]
    )
    fn_sym = string_to_symbol(("__xam_m" + str(idx)))
    return [sym("def"), fn_sym, [sym("__xam_args"), sym("__xam_mid")], chk]

# Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, and `__xam_defids` dispatchers.
def xa_umac_compile_ready(ready, idx, fns_acc, disp_acc, is_acc, ids_acc):
    if (ready is None):
        is_fn = [sym("def"), sym("__xam_is"), [sym("h")], cons(sym("or"), reverse(is_acc))]
        disp_fn = [
            sym("def"),
            sym("__xam_call"),
            [sym("h"), sym("a"), sym("m")],
            cons(
                sym("cond"),
                reverse(cons([True, [sym("error"), [sym("cat"), "Unknown macro: ", sym("h")]]], disp_acc))
            )
        ]
        ids_fn = [
            sym("def"),
            sym("__xam_defids"),
            [sym("h")],
            cons(sym("cond"), reverse(cons([True, None], ids_acc)))
        ]
        return xa_append_fast(reverse(fns_acc), [is_fn, disp_fn, ids_fn])
    else:
        mf = head(ready)
        mname = string_downcase(str(nth(1, mf)))
        fn_sym = string_to_symbol(("__xam_m" + str(idx)))
        fdef = xa_umac_compile_one(idx, mf)
        dcl = [[sym("equal"), sym("h"), mname], [fn_sym, sym("a"), sym("m")]]
        icl = [sym("equal"), sym("h"), mname]
        mids = xa_umac_mg_ids_loop([tail(tail(tail(mf)))], None)
        idcl = [[sym("equal"), sym("h"), mname], [sym("quote"), mids]]
        return xa_umac_compile_ready(tail(ready), (idx + 1), cons(fdef, fns_acc), cons(dcl, disp_acc), cons(icl, is_acc), cons(idcl, ids_acc))

# Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
def xa_umac_walker_src():
    return xa_join_rev(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (
                                                                                                                    lambda __th_14:
                                                                                                                        (
                                                                                                                            lambda __th_15:
                                                                                                                                (
                                                                                                                                    lambda __th_16:
                                                                                                                                        (
                                                                                                                                            lambda __th_17:
                                                                                                                                                (
                                                                                                                                                    lambda __th_18:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_19:
                                                                                                                                                                (
                                                                                                                                                                    lambda __th_20:
                                                                                                                                                                        (
                                                                                                                                                                            lambda __th_21:
                                                                                                                                                                                (
                                                                                                                                                                                    lambda __th_22:
                                                                                                                                                                                        (
                                                                                                                                                                                            lambda __th_23:
                                                                                                                                                                                                (
                                                                                                                                                                                                    lambda __th_24:
                                                                                                                                                                                                        (
                                                                                                                                                                                                            lambda __th_25:
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    lambda __th_26:
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            lambda __th_27:
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    lambda __th_28:
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            lambda __th_29:
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    lambda __th_30:
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            lambda __th_31:
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    lambda __th_32:
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            lambda __th_33:
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    lambda __th_34:
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            lambda __th_35:
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    lambda __th_36:
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            lambda __th_37:
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    lambda __th_38:
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            lambda __th_39:
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    lambda __th_40:
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            lambda __th_41:
                                                                                                                                                                                                                                                                                                                                                cons(
                                                                                                                                                                                                                                                                                                                                                    "(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n",
                                                                                                                                                                                                                                                                                                                                                    __th_41
                                                                                                                                                                                                                                                                                                                                                )
                                                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                                                "(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n",
                                                                                                                                                                                                                                                                                                                                                __th_40
                                                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                                        "(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"export\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n",
                                                                                                                                                                                                                                                                                                                                        __th_39
                                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                                "(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n",
                                                                                                                                                                                                                                                                                                                                __th_38
                                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                                        "(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (symbolp t0) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"struct\")) nil) ((or (equal ts \"list\") (equal ts \"vec\")) (or (__xam_has_res_l (list p0)) (not (__xam_tctor_p p0)))) (t t))) t)) nil))\n",
                                                                                                                                                                                                                                                                                                                        __th_37
                                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                                "(def __xam_tctor_p (x) (and (pairp x) (symbolp (car x)) (let ((hn (string-downcase (str (car x))))) (or (equal hn \"vec\") (equal hn \"list\") (equal hn \"values\") (equal hn \"fn\") (equal hn \"struct\")))))\n",
                                                                                                                                                                                                                                                                                                                __th_36
                                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                                        "(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n",
                                                                                                                                                                                                                                                                                                        __th_35
                                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                                "(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n",
                                                                                                                                                                                                                                                                                                __th_34
                                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                                        "(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n",
                                                                                                                                                                                                                                                                                        __th_33
                                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                                "(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n",
                                                                                                                                                                                                                                                                                __th_32
                                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                                        "(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n",
                                                                                                                                                                                                                                                                        __th_31
                                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                                "(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (__xam_ev_list (cdr args) (__xam_bind_ps (car args) lex) mid tot (cons (list 1 (list hd (car args))) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n",
                                                                                                                                                                                                                                                                __th_30
                                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                                        "(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n",
                                                                                                                                                                                                                                                        __th_29
                                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                                "(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n",
                                                                                                                                                                                                                                                __th_28
                                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                                        "(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n",
                                                                                                                                                                                                                                        __th_27
                                                                                                                                                                                                                                    ))
                                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                                "(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                                                                                                                                                                                                                                __th_26
                                                                                                                                                                                                                            ))
                                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                                        "(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                                                                                                                                                                                                                        __th_25
                                                                                                                                                                                                                    ))
                                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                                "(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n",
                                                                                                                                                                                                                __th_24
                                                                                                                                                                                                            ))
                                                                                                                                                                                                )(cons(
                                                                                                                                                                                                        "(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n",
                                                                                                                                                                                                        __th_23
                                                                                                                                                                                                    ))
                                                                                                                                                                                        )(cons(
                                                                                                                                                                                                "(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n",
                                                                                                                                                                                                __th_22
                                                                                                                                                                                            ))
                                                                                                                                                                                )(cons(
                                                                                                                                                                                        "(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n",
                                                                                                                                                                                        __th_21
                                                                                                                                                                                    ))
                                                                                                                                                                        )(cons(
                                                                                                                                                                                "(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n",
                                                                                                                                                                                __th_20
                                                                                                                                                                            ))
                                                                                                                                                                )(cons(
                                                                                                                                                                        "(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n",
                                                                                                                                                                        __th_19
                                                                                                                                                                    ))
                                                                                                                                                        )(cons(
                                                                                                                                                                "(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n",
                                                                                                                                                                __th_18
                                                                                                                                                            ))
                                                                                                                                                )(cons(
                                                                                                                                                        "(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n",
                                                                                                                                                        __th_17
                                                                                                                                                    ))
                                                                                                                                        )(cons(
                                                                                                                                                "(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n",
                                                                                                                                                __th_16
                                                                                                                                            ))
                                                                                                                                )(cons(
                                                                                                                                        "(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n",
                                                                                                                                        __th_15
                                                                                                                                    ))
                                                                                                                        )(cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_14))
                                                                                                                )(cons(
                                                                                                                        "(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n",
                                                                                                                        __th_13
                                                                                                                    ))
                                                                                                        )(cons(
                                                                                                                "(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n",
                                                                                                                __th_12
                                                                                                            ))
                                                                                                )(cons(
                                                                                                        "(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) (t (__xam_chk_out_l rem args mid am hn gm))))))\n",
                                                                                                        __th_11
                                                                                                    ))
                                                                                        )(cons(
                                                                                                "(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n",
                                                                                                __th_10
                                                                                            ))
                                                                                )(cons(
                                                                                        "(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n",
                                                                                        __th_9
                                                                                    ))
                                                                        )(cons(
                                                                                "(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n",
                                                                                __th_8
                                                                            ))
                                                                )(cons(
                                                                        "(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n",
                                                                        __th_7
                                                                    ))
                                                        )(cons(
                                                                "(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n",
                                                                __th_6
                                                            ))
                                                )(cons(
                                                        "(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n",
                                                        __th_5
                                                    ))
                                        )(cons(
                                                "(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n",
                                                __th_4
                                            ))
                                )(cons(
                                        "(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n",
                                        __th_3
                                    ))
                        )(cons(
                                "(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n",
                                __th_2
                            ))
                )(cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1))
        )(None)
    )

# Build an AVL set of lowercase macro names ready to expand in the current wave.
def xa_umac_ready_set(ready, acc):
    if (ready is None):
        return acc
    else:
        mn = string_downcase(str(nth(1, head(ready))))
        return xa_umac_ready_set(tail(ready), xa_avl_put(mn, True, acc))

# Scan one cdr spine for macro name mentions, queuing only nested pairs.
def xa_umac_mentions_spine(x, rem, rset):
    if pairp(x):
        hd = head(x)
        if pairp(hd):
            return xa_umac_mentions_spine(hd, cons(tail(x), rem), rset)
        elif (symbolp(hd) and al_truthy(xa_sb_has_p(string_downcase(str(hd)), rset))):
            return True
        else:
            return xa_umac_mentions_spine(tail(x), rem, rset)
    elif (symbolp(x) and al_truthy(xa_sb_has_p(string_downcase(str(x)), rset))):
        return True
    else:
        return xa_umac_mentions_any(rem, rset)

# Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
def xa_umac_mentions_any(stk, rset):
    if (stk is None):
        return None
    else:
        return xa_umac_mentions_spine(head(stk), tail(stk), rset)

# Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
def xa_umac_partition(forms, rset, idx, skel, work):
    if (forms is None):
        return cons(reverse(skel), reverse(work))
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "defmacro") and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            (not (xa_avl_get(string_downcase(str(nth(1, f))), rset) is None))):
            return xa_umac_partition(tail(forms), rset, idx, skel, work)
        elif al_truthy(xa_umac_mentions_any([f], rset)):
            return xa_umac_partition(tail(forms), rset, (idx + 1), cons(cons(sym("slot"), idx), skel), cons(cons(idx, f), work))
        else:
            return xa_umac_partition(tail(forms), rset, idx, cons(cons(sym("keep"), f), skel), work)

# Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
def xa_umac_take_n(xs, n, acc):
    if ((xs is None) or (n <= 0)):
        return cons(reverse(acc), xs)
    else:
        return xa_umac_take_n(tail(xs), (n - 1), cons(head(xs), acc))

# Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
def xa_umac_put_batch(pairs, amap):
    if (pairs is None):
        return amap
    else:
        p = head(pairs)
        return xa_umac_put_batch(tail(pairs), xa_avl_put(str(head(p)), tail(p), amap))

# Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
def xa_umac_splice_skel(skel, amap, acc):
    if (skel is None):
        return reverse(acc)
    else:
        it = head(skel)
        if al_eq(head(it), sym("keep")):
            return xa_umac_splice_skel(tail(skel), amap, cons(tail(it), acc))
        else:
            hit = xa_avl_get(str(tail(it)), amap)
            return xa_umac_splice_skel(tail(skel), amap, xa_rev_prepend((None if (hit is None) else tail(hit)), acc))

# Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
def xa_umac_is_oom_err_p(msg):
    return (stringp(msg) and al_equal(msg, "Sandbox memory limit exceeded"))

# Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
# xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
# head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
# bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
# xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
# call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
def xa_umac_batch_fuel():
    return 50000000

# Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
def xa_umac_total_fuel():
    return 200000000

# Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
def xa_umac_site_fuel():
    return 1000000

# Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
def xa_umac_fuel_cap():
    return 1000000000

# Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
def xa_umac_pair_fuel():
    return 30000

# Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
def xa_umac_fuel_err_p(msg):
    return (stringp(msg) and al_equal(msg, "Sandbox fuel limit exceeded"))

# Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
def xa_umac_unq_forms(ents, acc):
    if (ents is None):
        return acc
    else:
        return xa_umac_unq_forms(tail(ents), cons(head(head(ents)), acc))

# (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
# operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
def xa_umac_count_sites(stk, rset, n, p):
    if (stk is None):
        return cons(n, p)
    else:
        x = head(stk)
        rem = tail(stk)
        if (pairp(x) is None):
            return xa_umac_count_sites(rem, rset, n, p)
        else:
            hd = head(x)
            if (symbolp(hd) and
                (al_equal(string_downcase(str(hd)), "quote") or
                    al_equal(string_downcase(str(hd)), "__xa_vec_lit"))):
                return xa_umac_count_sites(rem, rset, n, (p + 1))
            elif (symbolp(hd) and
                al_equal(string_downcase(str(hd)), "quasiquote") and
                pairp(tail(x)) and
                (tail(tail(x)) is None)):
                return xa_umac_count_sites(xa_umac_unq_forms(xa_umac_push_qq_unq([cons(nth(1, x), 0)], None, None), rem), rset, n, (p + 1))
            else:
                return xa_umac_count_sites(xa_mod_push_any(x, rem), rset, ((n + 1) if (symbolp(hd) and (not (xa_avl_get(string_downcase(str(hd)), rset) is None))) else n), (p + 1))

# Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
def xa_umac_allow(stk, rset):
    cp = xa_umac_count_sites(stk, rset, 0, 0)
    a = (xa_umac_site_fuel() * head(cp))
    b = (xa_umac_pair_fuel() * tail(cp))
    if (a < b):
        return a
    else:
        return b

# Run macro-expansion batches inside `--caps none` `xa-jit-sandbox-stats`, halving batch size on OOM and accounting fuel.
# !caps: !jit
def xa_umac_exec_batches(bundle, work, cur_id, cur_tot, amap, first_p, bsize, left, rset, seed_mgs):
    if ((work is None) and (first_p is None)):
        return cons(True, [amap, cur_id, cur_tot, left])
    else:
        tk = xa_umac_take_n(work, bsize, None)
        chunk = head(tk)
        rem = tail(tk)
        allow = xa_umac_allow([chunk], rset)
        avail = (lambda a: (a if (a < xa_umac_fuel_cap()) else xa_umac_fuel_cap()))((left + allow))
        blim = (xa_umac_batch_fuel() + allow)
        cap = (avail if (avail < blim) else blim)
        res = (
            [sym("err"), "Macro expansion step budget exceeded", 0, 0]
            if (cap <= 0)
            else xa_jit_sandbox_stats(bundle, "__xam_expand_batch", [chunk, cur_id, cur_tot, seed_mgs], "none", 67108864, cap)
        )
        used = (al_at(res, 2) if (vecp(res) and (al_len(res) > 2) and numberp(al_at(res, 2))) else 0)
        left2 = (avail - used)
        if (not al_equal(al_at(res, 0), sym("ok"))):
            emsg0 = (al_at(res, 1) if stringp(al_at(res, 1)) else format_sexp(al_at(res, 1)))
            emsg = (
                "Macro expansion step budget exceeded"
                if (al_truthy(xa_umac_fuel_err_p(emsg0)) and (avail < blim))
                else emsg0
            )
            clen = xa_list_len(chunk)
            if ((clen > 1) and al_truthy(xa_umac_is_oom_err_p(emsg))):
                return xa_umac_exec_batches(bundle, work, cur_id, cur_tot, amap, first_p, al_div(clen, 2), left2, rset, seed_mgs)
            else:
                return cons(None, emsg)
        else:
            out = al_at(res, 1)
            pairs = nth(0, out)
            nid = nth(1, out)
            ntot = nth(2, out)
            amap2 = xa_umac_put_batch(pairs, amap)
            seed2 = (
                seed_mgs
                if (rem is None)
                else xa_umac_mg_uniq_loop([pairs], xa_umac_list_to_avl(seed_mgs, None), seed_mgs)
            )
            return xa_umac_exec_batches(bundle, rem, nid, ntot, amap2, None, bsize, left2, rset, seed2)

# Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
def xa_umac_chk_no_xam_defs_loop(stk):
    if (pairp(stk) is None):
        return True
    else:
        f = head(stk)
        rem = tail(stk)
        if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def") or
                al_equal(hn, "defun") or
                al_equal(hn, "def-") or
                al_equal(hn, "defun-local")):
                fn = xa_def_hdr_name(nth(1, f))
                if ((not (fn is None)) and al_truthy(xa_umac_xam_pfx_p(str(fn)))):
                    raise RuntimeError(("Forbidden internal macro symbol in user code: " + str(fn)))
                else:
                    return xa_umac_chk_no_xam_defs_loop(rem)
            elif (al_equal(hn, "module") and pairp(tail(tail(f)))):
                return xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(tail(f)), rem))
            elif al_equal(hn, "progn"):
                return xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(f), rem))
            elif (al_equal(hn, "__xa_mod_top") and pairp(tail(tail(f)))):
                return xa_umac_chk_no_xam_defs_loop(cons(nth(2, f), rem))
            else:
                return xa_umac_chk_no_xam_defs_loop(rem)
        else:
            return xa_umac_chk_no_xam_defs_loop(rem)

# A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the
# sandbox walker's helpers); matches alien-eval's "Forbidden internal macro symbol in user code".
def xa_umac_chk_no_xam_defs(forms):
    return xa_umac_chk_no_xam_defs_loop(forms)

# Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
# check fn/macro clashes), optionally allowing host stash ops in trusted evaluator builds.
def xa_umac_prep_opts(forms0, allow_stash, ifm):
    forms = xa_norm_vec_lits(forms0)
    _chk = xa_check_no_internal_syms_only_opts(forms, allow_stash)
    _chkx = xa_umac_chk_no_xam_defs(forms)
    _nchk = xa_mod_chk_nested_modimp(forms)
    hasm = xa_mod_has_forms_p(forms)
    mforms = (xa_expand_modules_if(forms, ifm) if al_truthy(hasm) else forms)
    _pchk = (xa_mod_enforce_privs(mforms) if al_truthy(hasm) else None)
    _clash = xa_umac_chk_fn_macro_clash(mforms, xa_umac_top_macro_names(mforms, None))
    start_id = (xa_umac_max_mg_loop([mforms], 0) + 1)
    return [hasm, mforms, start_id]

# Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
def xa_umac_prep(forms0):
    return xa_umac_prep_opts(forms0, None, None)

# Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
def xa_umac_top_macro_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) and pairp(tail(f)) and symbolp(nth(1, f))):
            return xa_umac_top_macro_names(tail(forms), xa_avl_put(string_downcase(str(nth(1, f))), True, acc))
        else:
            return xa_umac_top_macro_names(tail(forms), acc)

# Reject programs that define the same name as both a function and a macro.
def xa_umac_chk_fn_macro_clash(forms, mset):
    if (forms is None):
        return True
    else:
        f = head(forms)
        fn = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
        if (not (fn is None)):
            hn = string_downcase(str(head(f)))
            nm = string_downcase(str(fn))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (not (xa_avl_get(nm, mset) is None))):
                raise RuntimeError(("Name defined as both a function and a macro: " + nm))
            else:
                return xa_umac_chk_fn_macro_clash(tail(forms), mset)
        else:
            return xa_umac_chk_fn_macro_clash(tail(forms), mset)

# Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
# pulled into a macro expansion wave and are unreferenced by surviving runtime code.
def xa_umac_priv_def_name(f):
    if (pairp(f) and
        symbolp(head(f)) and
        pairp(tail(f)) and
        pairp(tail(tail(f))) and
        pairp(tail(tail(tail(f))))):
        hd = string_downcase(str(head(f)))
        fn = xa_def_hdr_name(nth(1, f))
        if ((not (fn is None)) and (al_equal(hd, "def-") or al_equal(hd, "defun-local"))):
            return string_downcase(str(fn))
        else:
            return None
    else:
        return None

# Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
def xa_umac_any_def_name(f):
    if (pairp(f) and symbolp(head(f)) and pairp(tail(f))):
        hd = string_downcase(str(head(f)))
        fn = xa_def_hdr_name(nth(1, f))
        if ((not (fn is None)) and
            (al_equal(hd, "def") or
                al_equal(hd, "defun") or
                al_equal(hd, "def-") or
                al_equal(hd, "defun-local"))):
            return string_downcase(str(fn))
        else:
            return None
    else:
        return None

# a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
# the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
def xa_umac_mh_orig_name(nm):
    i = string_find(nm, "/__xa_mh_", 0)
    if (i < 0):
        return None
    else:
        return (al_sub(nm, 0, (i + 1)) + al_sub(nm, (i + 9), al_len(nm)))

# Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
def xa_umac_record_priv_helpers(helpers, hset):
    if (helpers is None):
        return hset
    else:
        nm = xa_umac_priv_def_name(head(helpers))
        if (nm is None):
            return xa_umac_record_priv_helpers(tail(helpers), hset)
        else:
            orig = xa_umac_mh_orig_name(nm)
            return xa_umac_record_priv_helpers(tail(helpers), xa_avl_put(nm, True, (hset if (orig is None) else xa_avl_put(orig, True, hset))))

# Check whether any parameter in a definition carries a refinement predicate.
def xa_umac_params_have_ref_p(ps):
    if (pairp(ps) is None):
        return None
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            return True
        else:
            return xa_umac_params_have_ref_p(tail(ps))

# Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
def xa_umac_def_has_spec_p(f):
    if ((pairp(f) is None) or
        (pairp(tail(f)) is None) or
        (pairp(tail(tail(f))) is None) or
        (pairp(tail(tail(tail(f)))) is None)):
        return None
    else:
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        cs = xa_split_defun_contracts(nth(4, sig), None, None, None)
        return al_or(
            xa_umac_params_have_ref_p(nth(2, f)),
            lambda: al_or(
                (xa_umac_ret_ref_p(nth(1, sig)) if al_truthy(head(sig)) else None),
                lambda: (
                    al_bool((not (nth(0, cs) is None))) or
                    (al_bool((not (nth(1, cs) is None))) or al_bool((not (nth(2, cs) is None))))
                )
            )
        )

# Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
def xa_umac_index_prune_cands(forms, hset, cmap, dups):
    if (forms is None):
        return cons(cmap, dups)
    else:
        f = head(forms)
        anm = xa_umac_any_def_name(f)
        if ((anm is None) or (xa_avl_get(anm, hset) is None)):
            return xa_umac_index_prune_cands(tail(forms), hset, cmap, dups)
        else:
            pnm = xa_umac_priv_def_name(f)
            if ((pnm is None) or
                al_truthy(xa_umac_def_has_spec_p(f)) or
                (not (xa_avl_get(anm, cmap) is None)) or
                (not (xa_avl_get(anm, dups) is None))):
                return xa_umac_index_prune_cands(tail(forms), hset, cmap, xa_avl_put(anm, True, dups))
            else:
                return xa_umac_index_prune_cands(tail(forms), hset, xa_avl_put(pnm, f, cmap), dups)

# Check whether a top-level form is a non-duplicate prunable private macro helper.
def xa_umac_is_prunable_cand_p(f, cmap, dups):
    nm = xa_umac_priv_def_name(f)
    return (
        al_bool((not (nm is None))) and
        (al_bool((not (xa_avl_get(nm, cmap) is None))) and al_bool((xa_avl_get(nm, dups) is None)))
    )

# Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
def xa_umac_all_syms_in_loop(stk, cmap, out):
    if (stk is None):
        return out
    else:
        e = head(stk)
        rem = tail(stk)
        if symbolp(e):
            s = string_downcase(str(e))
            if al_truthy(xa_sb_has_p(s, cmap)):
                return xa_umac_all_syms_in_loop(rem, cmap, cons(s, out))
            else:
                return xa_umac_all_syms_in_loop(rem, cmap, out)
        elif pairp(e):
            return xa_umac_all_syms_in_loop(cons(head(e), cons(tail(e), rem)), cmap, out)
        elif vecp(e):
            return xa_umac_all_syms_in_loop(xa_umac_push_vec(e, 0, al_len(e), rem), cmap, out)
        else:
            return xa_umac_all_syms_in_loop(rem, cmap, out)

# Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
def xa_umac_collect_noncand_syms(forms, cmap, dups, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)):
            return xa_umac_collect_noncand_syms(tail(forms), cmap, dups, acc)
        else:
            return xa_umac_collect_noncand_syms(tail(forms), cmap, dups, xa_umac_all_syms_in_loop([f], cmap, acc))

# Compute the transitive set of private macro helpers still referenced by surviving runtime code.
def xa_umac_live_priv_loop(todo, cmap, dups, live):
    if (todo is None):
        return live
    else:
        nm = head(todo)
        rem = tail(todo)
        hit = xa_avl_get(nm, cmap)
        if ((not (hit is None)) and (xa_avl_get(nm, dups) is None) and (xa_avl_get(nm, live) is None)):
            f = tail(hit)
            return xa_umac_live_priv_loop(xa_umac_all_syms_loop([tail(tail(f))], rem), cmap, dups, xa_avl_put(nm, True, live))
        else:
            return xa_umac_live_priv_loop(rem, cmap, dups, live)

# Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
def xa_umac_filter_live_privs(forms, cmap, dups, live, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)) and
            (xa_avl_get(xa_umac_priv_def_name(f), live) is None)):
            return xa_umac_filter_live_privs(tail(forms), cmap, dups, live, acc)
        else:
            return xa_umac_filter_live_privs(tail(forms), cmap, dups, live, cons(f, acc))

# Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
def xa_umac_prune_dead_helpers(forms, hset):
    if (hset is None):
        return forms
    else:
        idx = xa_umac_index_prune_cands(forms, hset, None, None)
        cmap = head(idx)
        dups = tail(idx)
        if (cmap is None):
            return forms
        else:
            seeds = xa_umac_collect_noncand_syms(forms, cmap, dups, None)
            live = xa_umac_live_priv_loop(seeds, cmap, dups, None)
            return xa_umac_filter_live_privs(forms, cmap, dups, live, None)

# Plan one macro-expansion wave: split ready macros, compile dispatchers+walker bundle, and partition forms into work batches.
def xa_umac_plan_pass_in(forms, allow_pre):
    col = xa_umac_collect_macros(forms, None, None)
    all_mset = head(col)
    macs = tail(col)
    hm = xa_umac_index_helpers_in(forms, None, None, allow_pre)
    sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None)
    ready = nth(0, sp)
    helpers = nth(2, sp)
    if (ready is None):
        return cons(
            None,
            "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
        )
    else:
        _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre)
        _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre)
        mac_fns = xa_umac_compile_ready(ready, 0, None, None, None, None)
        walker = xa_std_parse_lisp(xa_umac_walker_src())
        bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker))
        rset = xa_umac_ready_set(ready, None)
        part = xa_umac_partition(forms, rset, 0, None, None)
        return cons(True, [bundle, head(part), tail(part), rset, helpers])

# Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
def xa_umac_plan_pass(forms):
    return xa_umac_plan_pass_in(forms, None)

# Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, accumulating private macro helper candidates.
# !caps: !jit
def xa_umac_run_pass_h(forms, start_id, pass_num, allow_pre, hset, left):
    if (xa_umac_has_defmacro_p(forms) is None):
        return cons(True, cons(forms, hset))
    elif (pass_num >= 16):
        return cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    else:
        plan = xa_umac_plan_pass_in(forms, allow_pre)
        if (head(plan) is None):
            return plan
        else:
            pinfo = tail(plan)
            bundle = nth(0, pinfo)
            skel = nth(1, pinfo)
            work = nth(2, pinfo)
            hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset)
            smgs = xa_umac_mg_uniq_loop([forms], None, None)
            bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, True, 512, left, nth(3, pinfo), smgs)
            if (head(bres) is None):
                return bres
            else:
                bo = tail(bres)
                nforms = xa_umac_splice_skel(skel, nth(0, bo), None)
                nid = nth(1, bo)
                if al_truthy(xa_umac_has_defmacro_p(nforms)):
                    return xa_umac_run_pass_h(nforms, nid, (pass_num + 1), allow_pre, hset2, nth(3, bo))
                else:
                    return cons(True, cons(nforms, hset2))

# Run macro-expansion waves returning `(t . expanded-forms)` or `(nil . err-msg)` without exposing the helper set.
# !caps: !jit
def xa_umac_run_pass_in(forms, start_id, pass_num, allow_pre, left):
    r = xa_umac_run_pass_h(forms, start_id, pass_num, allow_pre, None, left)
    if al_truthy(head(r)):
        return cons(True, head(tail(r)))
    else:
        return r

# Standard macro-expansion wave driver starting with the full per-compilation fuel budget.
# !caps: !jit
def xa_umac_run_pass(forms, start_id, pass_num):
    return xa_umac_run_pass_in(forms, start_id, pass_num, None, xa_umac_total_fuel())

# Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
# !caps: (!try !jit)
def xa_umac_run_pass_try_h(forms, start_id, pass_num, hset, left):
    htry = xa_try((lambda : xa_umac_has_defmacro_p(forms)))
    if (not al_equal(al_at(htry, 0), sym("ok"))):
        return cons(None, (al_at(htry, 1) if stringp(al_at(htry, 1)) else format_sexp(al_at(htry, 1))))
    elif (al_at(htry, 1) is None):
        return cons(True, cons(forms, hset))
    elif (pass_num >= 16):
        return cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    else:
        ptry = xa_try((lambda : xa_umac_plan_pass(forms)))
        if (not al_equal(al_at(ptry, 0), sym("ok"))):
            return cons(None, (al_at(ptry, 1) if stringp(al_at(ptry, 1)) else format_sexp(al_at(ptry, 1))))
        else:
            plan = al_at(ptry, 1)
            if (head(plan) is None):
                return plan
            else:
                pinfo = tail(plan)
                bundle = nth(0, pinfo)
                skel = nth(1, pinfo)
                work = nth(2, pinfo)
                hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset)
                smgs = xa_umac_mg_uniq_loop([forms], None, None)
                bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, True, 512, left, nth(3, pinfo), smgs)
                if (head(bres) is None):
                    return bres
                else:
                    bo = tail(bres)
                    stry = xa_try((lambda : xa_umac_splice_skel(skel, nth(0, bo), None)))
                    if (not al_equal(al_at(stry, 0), sym("ok"))):
                        return cons(None, (al_at(stry, 1) if stringp(al_at(stry, 1)) else format_sexp(al_at(stry, 1))))
                    else:
                        nforms = al_at(stry, 1)
                        nid = nth(1, bo)
                        return xa_umac_run_pass_try_h(nforms, nid, (pass_num + 1), hset2, nth(3, bo))

# Exception-safe macro-expansion wave driver returning `(t . expanded-forms)` or `(nil . err-msg)`.
# !caps: (!try !jit)
def xa_umac_run_pass_try(forms, start_id, pass_num, left):
    r = xa_umac_run_pass_try_h(forms, start_id, pass_num, None, left)
    if al_truthy(head(r)):
        return cons(True, head(tail(r)))
    else:
        return r

# macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
# from the expanded program so the run-time code is exactly the module's own definitions
def xa_mh_copy_form_p(f):
    fn = (xa_def_hdr_name(nth(1, f)) if (pairp(f) and symbolp(head(f)) and pairp(tail(f))) else None)
    return (
        (
            al_bool((string_find(string_downcase(str(fn)), "/__xa_mh_", 0) >= 0))
            if al_truthy((
                lambda hn:
                    (
                        al_equal(hn, "def") or
                        (al_equal(hn, "defun") or (al_equal(hn, "def-") or al_equal(hn, "defun-local")))
                    )
            )(string_downcase(str(head(f)))))
            else None
        )
        if (not (fn is None))
        else None
    )

# Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
def xa_mh_strip_loop(forms, acc):
    if (forms is None):
        return reverse(acc)
    elif al_truthy(xa_mh_copy_form_p(head(forms))):
        return xa_mh_strip_loop(tail(forms), acc)
    else:
        return xa_mh_strip_loop(tail(forms), cons(head(forms), acc))

# Entry point removing module-internal macro-time helper copies after macro expansion finishes.
def xa_mh_strip(forms):
    return xa_mh_strip_loop(forms, None)

# Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
# dead private helpers (optionally allowing host stash ops in trusted evaluator builds).
# !caps: !jit
def xa_expand_user_macros_safe_opts(forms0, allow_stash, ifm):
    if (xa_umac_has_defmacro_p(forms0) is None):
        _chkx = xa_umac_chk_no_xam_defs(forms0)
        return cons(True, forms0)
    else:
        pr = xa_umac_prep_opts(forms0, allow_stash, ifm)
        hasm = nth(0, pr)
        mforms = nth(1, pr)
        start_id = nth(2, pr)
        res = xa_umac_run_pass_h(mforms, start_id, 0, None, None, xa_umac_total_fuel())
        if (head(res) is None):
            return res
        else:
            out0 = head(tail(res))
            hset = tail(tail(res))
            out1 = (xa_mod_enforce_privs(xa_mh_strip(out0)) if al_truthy(hasm) else out0)
            _chk = xa_check_no_internal_ops_opts(out1, allow_stash)
            out = xa_umac_prune_dead_helpers(out1, hset)
            return cons(True, out)

# Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune dead private helpers.
# !caps: !jit
def xa_expand_user_macros_safe(forms0):
    return xa_expand_user_macros_safe_opts(forms0, None, None)

# Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t . forms)` or `(nil . err-msg)`.
# !caps: (!try !jit)
def xa_expand_user_macros_try(forms0):
    htry = xa_try((lambda : xa_umac_has_defmacro_p(forms0)))
    if (not al_equal(al_at(htry, 0), sym("ok"))):
        return cons(None, (al_at(htry, 1) if stringp(al_at(htry, 1)) else format_sexp(al_at(htry, 1))))
    elif (al_at(htry, 1) is None):
        xtry = xa_try((lambda : xa_umac_chk_no_xam_defs(forms0)))
        if al_equal(al_at(xtry, 0), sym("ok")):
            return cons(True, forms0)
        else:
            return cons(None, (al_at(xtry, 1) if stringp(al_at(xtry, 1)) else format_sexp(al_at(xtry, 1))))
    else:
        ptry = xa_try((lambda : xa_umac_prep(forms0)))
        if (not al_equal(al_at(ptry, 0), sym("ok"))):
            return cons(None, (al_at(ptry, 1) if stringp(al_at(ptry, 1)) else format_sexp(al_at(ptry, 1))))
        else:
            pr = al_at(ptry, 1)
            hasm = nth(0, pr)
            mforms = nth(1, pr)
            start_id = nth(2, pr)
            res = xa_umac_run_pass_try_h(mforms, start_id, 0, None, xa_umac_total_fuel())
            if (head(res) is None):
                return res
            else:
                etry = xa_try(
                    (lambda : (
                        lambda out0:
                            (
                                lambda hset:
                                    (
                                        lambda out1:
                                            (lambda _chk: xa_umac_prune_dead_helpers(out1, hset))(xa_check_no_internal_ops(out1))
                                    )((xa_mod_enforce_privs(xa_mh_strip(out0)) if al_truthy(hasm) else out0))
                            )(tail(tail(res)))
                    )(head(tail(res))))
                )
                if al_equal(al_at(etry, 0), sym("ok")):
                    return cons(True, al_at(etry, 1))
                else:
                    return cons(None, (al_at(etry, 1) if stringp(al_at(etry, 1)) else format_sexp(al_at(etry, 1))))

# Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
# !caps: !jit
def xa_expand_user_macros_opts(forms0, allow_stash):
    return xa_expand_user_macros_if(forms0, allow_stash, None)

# Expand user macros after recognizing field type names supplied by sibling XIF metadata.
# !caps: !jit
def xa_expand_user_macros_if(forms0, allow_stash, ifm):
    if (xa_umac_has_defmacro_p(forms0) is None):
        _chkx = xa_umac_chk_no_xam_defs(forms0)
        return forms0
    else:
        r = xa_expand_user_macros_safe_opts(forms0, allow_stash, ifm)
        if al_truthy(head(r)):
            return tail(r)
        else:
            raise RuntimeError(("Macro expansion error: " + tail(r)))

# Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
# !caps: !jit
def xa_expand_user_macros(forms0):
    return xa_expand_user_macros_opts(forms0, None)

# Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
# !caps: !jit
def xa_expand_program(forms0):
    return xa_expand_program_if(forms0, None)

# Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
# !caps: !jit
def xa_expand_program_if(forms0, ifm):
    if al_truthy(xa_umac_has_defmacro_p(forms0)):
        return xa_expand_user_macros_if(forms0, None, ifm)
    else:
        forms = xa_norm_vec_lits(forms0)
        _chk = xa_check_no_internal_ops(forms)
        _chkx = xa_umac_chk_no_xam_defs(forms)
        _nchk = xa_mod_chk_nested_modimp(forms)
        hasm = xa_mod_has_forms_p(forms)
        if al_truthy(hasm):
            return xa_mod_enforce_privs(xa_expand_modules_if(forms, ifm))
        else:
            return forms

# Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
def xa_fmt_f64_has_dot_exp_p(s, i, n):
    if (i >= n):
        return None
    else:
        cc = al_at(s, i)
        if (al_equal(cc, 46) or al_equal(cc, 101) or al_equal(cc, 69)):
            return True
        else:
            return xa_fmt_f64_has_dot_exp_p(s, (i + 1), n)

# Format an `f64` value as valid readable Alien source (`(f64 "nan")`, `1e999`, `-1e999`, or decimal with `.0`).
def xa_fmt_src_f64(x):
    if (not al_num_eq(x, x)):
        return "(f64 \"nan\")"
    else:
        s = f64_to_str(x)
        if al_equal(s, "inf"):
            return "1e999"
        elif al_equal(s, "-inf"):
            return "-1e999"
        elif al_truthy(xa_fmt_f64_has_dot_exp_p(s, 0, al_len(s))):
            return s
        else:
            return (s + ".0")

# Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
def xa_fmt_src_is_veclit_p(v):
    if (pairp(v) is None):
        return None
    else:
        hd = head(v)
        return (
            (xa_std_proper_list_p(tail(v)) if al_equal(str(hd), "__xa_vec_lit") else None)
            if symbolp(hd)
            else None
        )

# Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
def xa_fmt_src_push_rev_elems(relems, mode, stk):
    if (relems is None):
        return stk
    else:
        itm = head(relems)
        nxt = tail(relems)
        s1 = cons(cons(1, cons(mode, itm)), stk)
        if (nxt is None):
            return s1
        else:
            s2 = cons(cons(0, " "), s1)
            return xa_fmt_src_push_rev_elems(nxt, mode, s2)

# Push vector elements separated by spaces onto the iterative source-printer worklist in quoted-datum mode.
def xa_fmt_src_push_vec_elems(v, i, stk):
    if (i < 0):
        return stk
    else:
        s1 = cons(cons(1, cons(4, al_vec_ref(v, i))), stk)
        s2 = (cons(cons(0, " "), s1) if (i > 0) else s1)
        return xa_fmt_src_push_vec_elems(v, (i - 1), s2)

# Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
def xa_fmt_src_pair_tail(tail_2, mode, stk):
    if (tail_2 is None):
        return stk
    else:
        s1 = cons(cons(1, cons(mode, tail_2)), stk)
        return cons(cons(0, " . "), s1)

# Collect a list spine in reverse order paired with its terminating tail, stopping before embedded `__xa_vec_lit` forms.
def xa_fmt_src_collect_list(cur, acc):
    if (pairp(cur) is None):
        return cons(acc, cur)
    elif al_truthy(xa_fmt_src_is_veclit_p(cur)):
        return cons(acc, cur)
    else:
        return xa_fmt_src_collect_list(tail(cur), cons(head(cur), acc))

# Render a pair form as `#(...)`, `'datum` (or unquoted f64 in code mode), or a proper/dotted parenthesized list.
def xa_fmt_src_pair(item, mode, stk, out, lp, rp):
    if al_truthy(xa_fmt_src_is_veclit_p(item)):
        elems = tail(item)
        if (elems is None):
            return xa_fmt_src_loop(stk, cons("#()", out), lp, rp)
        else:
            s1 = cons(cons(0, rp), stk)
            s2 = xa_fmt_src_push_rev_elems(reverse(elems), 4, s1)
            return xa_fmt_src_loop(s2, cons(("#" + lp), out), lp, rp)
    elif al_truthy(xa_std_is_quote_form(item)):
        qval = nth(1, item)
        if (al_equal(mode, 1) and f64p(qval)):
            return xa_fmt_src_loop(stk, cons(xa_fmt_src_f64(qval), out), lp, rp)
        else:
            return xa_fmt_src_loop(cons(cons(1, cons(4, qval)), stk), cons("'", out), lp, rp)
    else:
        col = xa_fmt_src_collect_list(item, None)
        relems = head(col)
        tail_2 = tail(col)
        s1 = cons(cons(0, rp), stk)
        s2 = xa_fmt_src_pair_tail(tail_2, mode, s1)
        s3 = xa_fmt_src_push_rev_elems(relems, mode, s2)
        return xa_fmt_src_loop(s3, cons(lp, out), lp, rp)

# Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
def xa_fmt_src_loop(stk, out, lp, rp):
    if (stk is None):
        return xa_std_join_rev(out)
    else:
        top = head(stk)
        rem = tail(stk)
        tag = head(top)
        if al_equal(tag, 0):
            return xa_fmt_src_loop(rem, cons(tail(top), out), lp, rp)
        else:
            payload = tail(top)
            mode = head(payload)
            item = tail(payload)
            if (item is None):
                return xa_fmt_src_loop(rem, cons("nil", out), lp, rp)
            elif symbolp(item):
                return xa_fmt_src_loop(rem, cons(xa_std_sym_repr(str(item)), out), lp, rp)
            elif f64p(item):
                return xa_fmt_src_loop(rem, cons(xa_fmt_src_f64(item), out), lp, rp)
            elif numberp(item):
                return xa_fmt_src_loop(rem, cons(str(item), out), lp, rp)
            elif stringp(item):
                return xa_fmt_src_loop(rem, cons(xa_std_escape_str(item), out), lp, rp)
            elif vecp(item):
                n = al_len(item)
                if al_equal(n, 0):
                    return xa_fmt_src_loop(rem, cons("#()", out), lp, rp)
                else:
                    s1 = cons(cons(0, rp), rem)
                    s2 = xa_fmt_src_push_vec_elems(item, (n - 1), s1)
                    return xa_fmt_src_loop(s2, cons(("#" + lp), out), lp, rp)
            elif pairp(item):
                return xa_fmt_src_pair(item, mode, rem, out, lp, rp)
            else:
                return xa_fmt_src_loop(rem, cons(format_sexp(item), out), lp, rp)

# Format a single expanded AST expression as Alien source text.
def xa_fmt_src_sexp(val):
    lp = xa_std_lparen()
    rp = xa_std_rparen()
    job = cons(1, cons(1, val))
    return xa_fmt_src_loop([job], None, lp, rp)

# Format a sequence of top-level expanded forms separated by blank lines into a source program string.
def xa_fmt_src_prog_loop(forms, acc, lp, rp):
    if (forms is None):
        return xa_std_join_rev(cons("\n", acc))
    else:
        job = cons(1, cons(1, head(forms)))
        fstr = xa_fmt_src_loop([job], None, lp, rp)
        nxt = tail(forms)
        if (nxt is None):
            return xa_fmt_src_prog_loop(nxt, cons(fstr, acc), lp, rp)
        else:
            return xa_fmt_src_prog_loop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp)

# Expand macros and modules in `forms0` and print the resulting canonical Alien source program.
# !caps: !jit
def xa_expand_program_source(forms0):
    forms = xa_expand_program(forms0)
    if (forms is None):
        return ""
    else:
        lp = xa_std_lparen()
        rp = xa_std_rparen()
        return xa_fmt_src_prog_loop(forms, None, lp, rp)

# Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
def xa_xao_add_mod_exps(mname, syms, acc):
    if (pairp(syms) is None):
        return acc
    else:
        s = head(syms)
        if symbolp(s):
            return xa_xao_add_mod_exps(mname, tail(syms), xa_avl_put((mname + ("/" + string_downcase(str(s)))), True, acc))
        else:
            return xa_xao_add_mod_exps(mname, tail(syms), acc)

# Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
def xa_xao_scan_mod_exps(mname, body, acc):
    if (pairp(body) is None):
        return acc
    else:
        f = head(body)
        if (pairp(f) and symbolp(head(f)) and al_equal(string_downcase(str(head(f))), "export")):
            return xa_xao_scan_mod_exps(mname, tail(body), xa_xao_add_mod_exps(mname, tail(f), acc))
        else:
            return xa_xao_scan_mod_exps(mname, tail(body), acc)

# Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
def xa_xao_unit_mod_exports(forms, acc):
    if (pairp(forms) is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "module") and
            pairp(tail(f)) and
            symbolp(nth(1, f))):
            return xa_xao_unit_mod_exports(tail(forms), xa_xao_scan_mod_exps(string_downcase(str(nth(1, f))), tail(tail(f)), acc))
        else:
            return xa_xao_unit_mod_exports(tail(forms), acc)

# Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
def xa_xao_collect_priv_rmap(forms, uid, rmap):
    if (pairp(forms) is None):
        return rmap
    else:
        f = head(forms)
        fn = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and (xa_list_len(f) >= 4))
            else None
        )
        if (not (fn is None)):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def-") or al_equal(hn, "defun-local")):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                nm = string_downcase(str(fn))
                if al_truthy(nth(2, sig)):
                    return xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
                else:
                    mangled = string_to_symbol(("__xam_p" + (str(uid) + ("_" + nm))))
                    return xa_xao_collect_priv_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
            else:
                return xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
        else:
            return xa_xao_collect_priv_rmap(tail(forms), uid, rmap)

# CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
def xa_xao_arw_list(xs, rmap, lex, kstk):
    if (xs is None):
        return xa_xao_arw_co(None, kstk)
    elif pairp(xs):
        return xa_xao_arw_ev(head(xs), rmap, lex, cons([0, None, tail(xs), rmap, lex], kstk))
    else:
        return xa_xao_arw_ev(xs, rmap, lex, kstk)

# CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
def xa_xao_arw_qq(form, depth, rmap, lex, kstk):
    if (pairp(form) is None):
        return xa_xao_arw_co(form, kstk)
    else:
        hd = head(form)
        tl = tail(form)
        if (symbolp(hd) and
            (al_equal(string_downcase(str(hd)), "unquote") or
                al_equal(string_downcase(str(hd)), "unquote-splicing")) and
            pairp(tl) and
            (tail(tl) is None)):
            if al_equal(depth, 0):
                return xa_xao_arw_ev(head(tl), rmap, lex, cons([5, hd], kstk))
            else:
                return xa_xao_arw_qq(head(tl), (depth - 1), rmap, lex, cons([5, hd], kstk))
        elif (symbolp(hd) and
            al_equal(string_downcase(str(hd)), "quasiquote") and
            pairp(tl) and
            (tail(tl) is None)):
            return xa_xao_arw_qq(head(tl), (depth + 1), rmap, lex, cons([5, hd], kstk))
        else:
            return xa_xao_arw_qq(hd, depth, rmap, lex, cons([3, tl, depth, rmap, lex], kstk))

# CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
def xa_xao_arw_let_step(hd, nd, td, body, blex, is_st, olex, rmap, kstk):
    if (td is None):
        return xa_xao_arw_list(body, rmap, blex, cons([1, [hd, reverse(nd)]], kstk))
    else:
        b0 = head(td)
        nlex = (blex if al_truthy(is_st) else olex)
        if (pairp(b0) and pairp(tail(b0)) and (tail(tail(b0)) is None)):
            return xa_xao_arw_ev(nth(1, b0), rmap, nlex, cons(
                [2, hd, nd, tail(td), body, head(b0), xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap],
                kstk
            ))
        elif (pairp(b0) and (tail(b0) is None)):
            return xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap, kstk)
        elif symbolp(b0):
            return xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(b0, blex), is_st, olex, rmap, kstk)
        else:
            return xa_xao_arw_list(body, rmap, blex, cons([1, [hd, xa_append_fast(reverse(nd), td)]], kstk))

# CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
def xa_xao_arw_case(cls, rmap, lex, kstk):
    if (pairp(cls) is None):
        return xa_xao_arw_co(cls, kstk)
    else:
        cl = head(cls)
        if pairp(cl):
            return xa_xao_arw_list(tail(cl), rmap, lex, cons([6, None, tail(cls), head(cl), rmap, lex], kstk))
        else:
            return xa_xao_arw_co(cls, kstk)

# CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
def xa_xao_arw_match_cl(cl, done, rest, isrecv, rmap, lex, kstk):
    if ((pairp(cl) is None) or (pairp(tail(cl)) is None)):
        return xa_xao_arw_co(cl, cons([8, done, rest, isrecv, rmap, lex], kstk))
    else:
        pat = head(cl)
        crem = tail(cl)
        if (al_truthy(isrecv) and
            pairp(pat) and
            symbolp(head(pat)) and
            al_equal(string_downcase(str(head(pat))), ":after") and
            pairp(tail(pat))):
            return xa_xao_arw_ev(nth(1, pat), rmap, lex, cons([9, done, rest, head(pat), crem, isrecv, rmap, lex], kstk))
        else:
            nlex = xa_umac_clause_pat_lex_avl(pat, lex)
            return xa_xao_arw_list(crem, rmap, nlex, cons([7, done, rest, pat, isrecv, rmap, lex], kstk))

# CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
def xa_xao_arw_ev(expr, rmap, lex, kstk):
    if symbolp(expr):
        sn = string_downcase(str(expr))
        if (xa_avl_get(sn, lex) is None):
            hit = xa_avl_get(sn, rmap)
            return xa_xao_arw_co((expr if (hit is None) else tail(hit)), kstk)
        else:
            return xa_xao_arw_co(expr, kstk)
    elif (pairp(expr) is None):
        return xa_xao_arw_co(expr, kstk)
    elif (symbolp(head(expr)) is None):
        return xa_xao_arw_list(expr, rmap, lex, kstk)
    else:
        hd = head(expr)
        args = tail(expr)
        hn = string_downcase(str(head(expr)))
        if (al_equal(hn, "quote") or al_equal(hn, "__xa_vec_lit")):
            return xa_xao_arw_co(expr, kstk)
        elif (al_equal(hn, "quasiquote") and pairp(args) and (tail(args) is None)):
            return xa_xao_arw_qq(head(args), 0, rmap, lex, cons([5, hd], kstk))
        elif ((al_equal(hn, "let") or al_equal(hn, "par-let") or al_equal(hn, "let*")) and pairp(args)):
            if pairp(head(args)):
                return xa_xao_arw_let_step(hd, None, head(args), tail(args), lex, al_equal(hn, "let*"), lex, rmap, kstk)
            else:
                return xa_xao_arw_list(tail(args), rmap, lex, cons([1, [hd, head(args)]], kstk))
        elif ((al_equal(hn, "bind") or al_equal(hn, "mv-let")) and pairp(args) and pairp(tail(args))):
            nlex = xa_umac_bind_ps_avl(head(args), lex)
            return xa_xao_arw_ev(nth(1, args), rmap, lex, cons([10, hd, head(args), tail(tail(args)), rmap, nlex], kstk))
        elif (al_equal(hn, "lambda") and pairp(args)):
            nlex = xa_umac_bind_ps_avl(head(args), lex)
            return xa_xao_arw_list(tail(args), rmap, nlex, cons([1, [hd, head(args)]], kstk))
        elif (al_equal(hn, "case") and pairp(args)):
            return xa_xao_arw_ev(head(args), rmap, lex, cons([11, hd, tail(args), rmap, lex], kstk))
        elif (al_equal(hn, "match") and pairp(args)):
            return xa_xao_arw_ev(head(args), rmap, lex, cons([12, hd, tail(args), rmap, lex], kstk))
        elif al_equal(hn, "recv-match"):
            if pairp(args):
                return xa_xao_arw_match_cl(head(args), None, tail(args), True, rmap, lex, cons([1, [hd]], kstk))
            else:
                return xa_xao_arw_co(expr, kstk)
        else:
            hit = (xa_avl_get(hn, rmap) if (xa_avl_get(hn, lex) is None) else None)
            nhd = (hd if (hit is None) else tail(hit))
            return xa_xao_arw_list(args, rmap, lex, cons([1, [nhd]], kstk))

# Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
def xa_xao_arw_co(val, kstk):
    if (kstk is None):
        return val
    else:
        fr = head(kstk)
        rem = tail(kstk)
        k = head(fr)
        if al_equal(k, 0):
            nd = cons(val, nth(1, fr))
            td = nth(2, fr)
            if (td is None):
                return xa_xao_arw_co(reverse(nd), rem)
            elif pairp(td):
                return xa_xao_arw_ev(head(td), nth(3, fr), nth(4, fr), cons([0, nd, tail(td), nth(3, fr), nth(4, fr)], rem))
            else:
                return xa_xao_arw_ev(td, nth(3, fr), nth(4, fr), cons([13, reverse(nd)], rem))
        elif al_equal(k, 1):
            return xa_xao_arw_co(xa_append_fast(nth(1, fr), val), rem)
        elif al_equal(k, 2):
            return xa_xao_arw_let_step(nth(1, fr), cons([nth(5, fr), val], nth(2, fr)), nth(3, fr), nth(4, fr), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), rem)
        elif al_equal(k, 3):
            return xa_xao_arw_qq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), cons([4, val], rem))
        elif al_equal(k, 4):
            return xa_xao_arw_co(cons(nth(1, fr), val), rem)
        elif al_equal(k, 5):
            return xa_xao_arw_co([nth(1, fr), val], rem)
        elif al_equal(k, 6):
            nd = cons(cons(nth(3, fr), val), nth(1, fr))
            td = nth(2, fr)
            if (pairp(td) is None):
                return xa_xao_arw_co(reverse(nd), rem)
            else:
                cl = head(td)
                if pairp(cl):
                    return xa_xao_arw_list(tail(cl), nth(4, fr), nth(5, fr), cons([6, nd, tail(td), head(cl), nth(4, fr), nth(5, fr)], rem))
                else:
                    return xa_xao_arw_co(xa_append_fast(reverse(nd), td), rem)
        elif al_equal(k, 7):
            nd = cons(cons(nth(3, fr), val), nth(1, fr))
            td = nth(2, fr)
            if (pairp(td) is None):
                return xa_xao_arw_co(reverse(nd), rem)
            else:
                return xa_xao_arw_match_cl(head(td), nd, tail(td), nth(4, fr), nth(5, fr), nth(6, fr), rem)
        elif al_equal(k, 8):
            nd = cons(val, nth(1, fr))
            td = nth(2, fr)
            if (pairp(td) is None):
                return xa_xao_arw_co(reverse(nd), rem)
            else:
                return xa_xao_arw_match_cl(head(td), nd, tail(td), nth(3, fr), nth(4, fr), nth(5, fr), rem)
        elif al_equal(k, 9):
            return xa_xao_arw_list(nth(4, fr), nth(6, fr), nth(7, fr), cons([7, nth(1, fr), nth(2, fr), [nth(3, fr), val], nth(5, fr), nth(6, fr), nth(7, fr)], rem))
        elif al_equal(k, 10):
            return xa_xao_arw_list(nth(3, fr), nth(4, fr), nth(5, fr), cons([1, [nth(1, fr), nth(2, fr), val]], rem))
        elif al_equal(k, 11):
            return xa_xao_arw_case(nth(2, fr), nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), val]], rem))
        elif al_equal(k, 12):
            cls = nth(2, fr)
            if pairp(cls):
                return xa_xao_arw_match_cl(head(cls), None, tail(cls), None, nth(3, fr), nth(4, fr), cons([1, [nth(1, fr), val]], rem))
            else:
                return xa_xao_arw_co([nth(1, fr), val], rem)
        else:
            return xa_xao_arw_co(xa_xao_append_dotted(nth(1, fr), val), rem)

# Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
def xa_xao_append_dotted(xs, tl):
    return xa_xao_rev_dotted(reverse(xs), tl)

# Tail-recursive helper reversing a prefix onto a possibly improper tail.
def xa_xao_rev_dotted(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_xao_rev_dotted(tail(rxs), cons(head(rxs), acc))

# Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
def xa_xao_arw_exprs(exprs, rmap, lex, acc):
    if (exprs is None):
        return reverse(acc)
    else:
        return xa_xao_arw_exprs(tail(exprs), rmap, lex, cons(xa_xao_arw_ev(head(exprs), rmap, lex, None), acc))

# Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
def xa_xao_arw_params_loop(ps, rmap, lex, acc):
    if (pairp(ps) is None):
        if (ps is None):
            return reverse(acc)
        else:
            return xa_xao_append_dotted(reverse(acc), ps)
    else:
        p = head(ps)
        if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
            np = [head(p), nth(1, p), xa_xao_arw_ev(nth(2, p), rmap, lex, None)]
            return xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(np, acc))
        else:
            return xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(p, acc))

# Alpha-rename a return-type refinement predicate (with `result` shadowed).
def xa_xao_arw_ret(rt, rmap, lex):
    if al_truthy(xa_umac_ret_ref_p(rt)):
        return [head(rt), xa_xao_arw_ev(nth(1, rt), rmap, xa_avl_put("result", True, lex), None)]
    else:
        return rt

# Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
def xa_xao_arw_def_form(f, rmap):
    if (rmap is None):
        return f
    else:
        hdr = nth(1, f)
        fn = xa_def_hdr_name(hdr)
        nm = string_downcase(str(fn))
        hit = xa_avl_get(nm, rmap)
        out_hd = (head(f) if (hit is None) else sym("def"))
        out_hdr = (hdr if (hit is None) else (cons(tail(hit), tail(hdr)) if pairp(hdr) else tail(hit)))
        ps = nth(2, f)
        lex = xa_umac_bind_ps_avl(ps, None)
        nps = xa_xao_arw_params_loop(ps, rmap, lex, None)
        sig = xa_split_defun_sig(tail(tail(tail(f))))
        nret = (xa_xao_arw_ret(nth(1, sig), rmap, lex) if al_truthy(head(sig)) else None)
        nbody = xa_xao_arw_exprs(nth(4, sig), rmap, lex, None)
        withcap = (cons(nth(3, sig), nbody) if al_truthy(nth(2, sig)) else nbody)
        nrest = (cons(sym("->"), cons(nret, withcap)) if al_truthy(head(sig)) else withcap)
        return cons(out_hd, cons(out_hdr, cons(nps, nrest)))

# Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
def xa_xao_arw_mac_form(mf, rmap):
    if (rmap is None):
        return mf
    else:
        ps = nth(2, mf)
        lex = xa_umac_bind_ps_avl(ps, None)
        nbody = xa_xao_arw_exprs(tail(tail(tail(mf))), rmap, lex, None)
        return cons(sym("defmacro"), cons(nth(1, mf), cons(ps, nbody)))

# Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
def xa_xao_mac_exported_p(mf, mod_exps):
    mnm = string_downcase(str(nth(1, mf)))
    sl = string_find(mnm, "/", 0)
    if (sl < 0):
        return True
    else:
        return al_bool((not (xa_avl_get(mnm, mod_exps) is None)))

# Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
def xa_xao_collect_pub_rmap(forms, uid, rmap):
    if (pairp(forms) is None):
        return rmap
    else:
        f = head(forms)
        fn = (
            xa_def_hdr_name(nth(1, f))
            if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and (xa_list_len(f) >= 4))
            else None
        )
        if (not (fn is None)):
            hn = string_downcase(str(head(f)))
            if (al_equal(hn, "def") or al_equal(hn, "defun")):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                nm = string_downcase(str(fn))
                if al_truthy(nth(2, sig)):
                    return xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
                else:
                    mangled = string_to_symbol(("__xam_p" + (str(uid) + ("_" + nm))))
                    return xa_xao_collect_pub_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
            else:
                return xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
        else:
            return xa_xao_collect_pub_rmap(tail(forms), uid, rmap)

# Copy entries for `ks` from one AVL map into another.
def xa_xao_merge_avl_keys(ks, src, dst):
    if (ks is None):
        return dst
    else:
        k = head(ks)
        hit = xa_avl_get(k, src)
        return xa_xao_merge_avl_keys(tail(ks), src, (dst if (hit is None) else xa_avl_put(k, tail(hit), dst)))

# Overlay a unit's private mangling map on top of the shared public mangling map.
def xa_xao_merge_avl(over, base):
    if (over is None):
        return base
    else:
        return xa_xao_merge_avl_keys(xa_avl_keys_stk([over], None), over, base)

# Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
def xa_xao_split_unit_macs(forms, mod_exps, priv_macs, exp_macs, other_forms):
    if (forms is None):
        return [reverse(priv_macs), reverse(exp_macs), reverse(other_forms)]
    else:
        f = head(forms)
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) and
            al_truthy(xa_proper_list_p(f)) and
            (xa_list_len(f) >= 4) and
            symbolp(nth(1, f))):
            if al_truthy(xa_xao_mac_exported_p(f, mod_exps)):
                return xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, cons(f, exp_macs), other_forms)
            else:
                return xa_xao_split_unit_macs(tail(forms), mod_exps, cons(f, priv_macs), exp_macs, other_forms)
        else:
            return xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, exp_macs, cons(f, other_forms))

# Filter a form list down to `defmacro` forms whose names appear in `mset`.
def xa_xao_pick_mset_macs(forms, mset, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) and
            pairp(tail(f)) and
            symbolp(nth(1, f)) and
            (not (xa_avl_get(string_downcase(str(nth(1, f))), mset) is None))):
            return xa_xao_pick_mset_macs(tail(forms), mset, cons(f, acc))
        else:
            return xa_xao_pick_mset_macs(tail(forms), mset, acc)

# Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
# !caps: !jit
def xa_xao_run_base_waves(forms, base_mset, start_id, pass_num, allow_pre, left):
    act_macs = xa_xao_pick_mset_macs(forms, base_mset, None)
    if (act_macs is None):
        return cons(True, forms)
    elif (pass_num >= 16):
        return cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    else:
        col = xa_umac_collect_macros(act_macs, None, None)
        all_mset = head(col)
        macs = tail(col)
        hm = xa_umac_index_helpers_in(forms, None, None, allow_pre)
        sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None)
        ready = nth(0, sp)
        helpers = nth(2, sp)
        if (ready is None):
            return cons(
                None,
                "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
            )
        else:
            _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre)
            _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre)
            mac_fns = xa_umac_compile_ready(ready, 0, None, None, None, None)
            walker = xa_std_parse_lisp(xa_umac_walker_src())
            bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker))
            rset = xa_umac_ready_set(ready, None)
            part = xa_umac_partition(forms, rset, 0, None, None)
            smgs = xa_umac_mg_uniq_loop([forms], None, None)
            bres = xa_umac_exec_batches(bundle, tail(part), start_id, 0, None, True, 512, left, rset, smgs)
            if (head(bres) is None):
                return bres
            else:
                bo = tail(bres)
                nforms = xa_umac_splice_skel(head(part), nth(0, bo), None)
                nid = nth(1, bo)
                return xa_xao_run_base_waves(nforms, base_mset, nid, (pass_num + 1), allow_pre, nth(3, bo))

# Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
# !caps: !jit
def xa_xao_expand_priv_mod_macs(um, mod_exps):
    sp = xa_xao_split_unit_macs(um, mod_exps, None, None, None)
    pmacs = nth(0, sp)
    emacs = nth(1, sp)
    others = nth(2, sp)
    if (pmacs is None):
        return um
    else:
        pmset = head(xa_umac_collect_macros(pmacs, None, None))
        if (al_or(xa_umac_mentions_any(emacs, pmset), lambda: xa_umac_mentions_any(others, pmset)) is None):
            return um
        else:
            start_id = (xa_umac_max_mg_loop([um], 0) + 1)
            comb = xa_append_fast(pmacs, cons([sym("__xa_xao_unit_sep__")], xa_append_fast(others, emacs)))
            res = xa_xao_run_base_waves(comb, pmset, start_id, 0, None, xa_umac_total_fuel())
            if (head(res) is None):
                raise RuntimeError(("Macro expansion error: " + tail(res)))
            else:
                new_after = xa_xao_after_sep(tail(res))
                return xa_append_fast(pmacs, new_after)

# Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
def xa_xao_index_unit_helpers(forms, uid, rmap, hmap, tmap, priv_raw, pub_raw):
    if (forms is None):
        return [hmap, tmap, cons(priv_raw, pub_raw)]
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (xa_list_len(f) >= 4) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                sig = xa_split_defun_sig(tail(tail(tail(f))))
                if al_truthy(nth(2, sig)):
                    return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
                else:
                    orig_nm = string_downcase(str(xa_def_hdr_name(nth(1, f))))
                    is_pub = (al_equal(hn, "def") or al_equal(hn, "defun"))
                    is_mod_priv = (al_bool((is_pub is None)) and al_bool((string_find(orig_nm, "/", 0) >= 0)))
                    nf = xa_xao_arw_def_form(f, rmap)
                    nfn = xa_def_hdr_name(nth(1, nf))
                    nm = string_downcase(str(nfn))
                    entry = [uid, orig_nm, nth(2, f), nfn]
                    pr1 = (
                        priv_raw
                        if (al_truthy(is_pub) or al_truthy(is_mod_priv))
                        else xa_avl_put((str(uid) + (":" + orig_nm)), entry, priv_raw)
                    )
                    pu1 = (xa_avl_put(orig_nm, entry, pub_raw) if al_truthy(is_pub) else pub_raw)
                    return xa_xao_index_unit_helpers(tail(forms), uid, rmap, xa_avl_put(nm, cons(uid, nf), hmap), tmap, pr1, pu1)
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sn = nth(0, hinfo)
                tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                fields = xa_mac_struct_fields_in_with(f, None, tpset)
                tagf = cons(uid, f)
                h1 = xa_avl_put(("make-" + sn), tagf, xa_avl_put((sn + "-p"), tagf, hmap))
                h2 = xa_umac_add_struct_ops(sn, fields, tagf, h1)
                t1 = xa_avl_put(sn, tagf, tmap)
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            elif (al_equal(hn, "data") and
                (xa_list_len(f) >= 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tn = nth(0, hinfo)
                tagf = cons(uid, f)
                h1 = xa_avl_put((tn + "-p"), tagf, hmap)
                h2 = xa_umac_add_data_ops(tail(tail(f)), tagf, h1)
                t1 = xa_avl_put(tn, tagf, tmap)
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            elif (al_equal(hn, "type") and
                al_equal(xa_list_len(f), 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Type error")
                tn = nth(0, hinfo)
                tagf = cons(uid, f)
                t1 = xa_avl_put(tn, tagf, tmap)
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, t1, priv_raw, pub_raw)
            else:
                return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
        else:
            return xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)

# Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
def xa_xao_collect_unit_macs(forms, uid, mod_exps, rmap, mset, macs_acc):
    if (forms is None):
        return cons(mset, macs_acc)
    else:
        f = head(forms)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
                raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
            else:
                mnm = string_downcase(str(nth(1, f)))
                body = tail(tail(tail(f)))
                if al_truthy(xa_umac_reserved_p(mnm)):
                    raise RuntimeError(("Cannot define defmacro with reserved name: " + mnm))
                elif (not (xa_avl_get(mnm, mset) is None)):
                    raise RuntimeError(("Duplicate defmacro: " + mnm))
                elif (pairp(tail(body)) and al_truthy(xa_umac_cap_spec_p(head(body)))):
                    raise RuntimeError(("defmacro must be pure; capability annotations are not allowed on " + mnm))
                else:
                    _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm)
                    if al_truthy(xa_xao_mac_exported_p(f, mod_exps)):
                        nf = xa_xao_arw_mac_form(f, rmap)
                        return xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, True, mset), cons(cons(uid, nf), macs_acc))
                    else:
                        return xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)
        else:
            return xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)

# Collect global type headers before the macro pass flattens any unit's modules.
def xa_xao_prescan_types(units, acc):
    if (units is None):
        return acc
    else:
        return xa_xao_prescan_types(tail(units), xa_mod_prescan_types(head(units), acc))

# Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
# !caps: !jit
def xa_xao_pass1_units(units, uid, pub_rmap, uinfo_acc, outer_types):
    if (units is None):
        return cons(pub_rmap, reverse(uinfo_acc))
    else:
        u0 = xa_norm_vec_lits(head(units))
        _chk1 = xa_check_no_internal_syms_only(u0)
        _chk2 = xa_mod_chk_nested_modimp(u0)
        _chk3 = xa_umac_chk_no_xam_pre_only(u0)
        hasm = xa_mod_has_forms_p(u0)
        mod_exps = (xa_xao_unit_mod_exports(u0, None) if al_truthy(hasm) else None)
        um0 = (xa_mod_enforce_privs(xa_expand_modules_with_types(u0, outer_types)) if al_truthy(hasm) else u0)
        um = (xa_xao_expand_priv_mod_macs(um0, mod_exps) if al_truthy(hasm) else um0)
        priv_rmap = xa_xao_collect_priv_rmap(um, uid, None)
        pub_rmap1 = xa_xao_collect_pub_rmap(um, uid, pub_rmap)
        return xa_xao_pass1_units(tail(units), (uid + 1), pub_rmap1, cons([uid, mod_exps, um, priv_rmap], uinfo_acc), outer_types)

# Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
def xa_xao_pass2_units(uinfos, pub_rmap, mset, macs_acc, hmap, tmap, raw_pair, rmaps_acc):
    if (uinfos is None):
        return [reverse(macs_acc), hmap, tmap, raw_pair, rmaps_acc]
    else:
        ui = head(uinfos)
        uid = nth(0, ui)
        mod_exps = nth(1, ui)
        um = nth(2, ui)
        priv_rmap = nth(3, ui)
        rmap = xa_xao_merge_avl(priv_rmap, pub_rmap)
        hr = xa_xao_index_unit_helpers(um, uid, rmap, hmap, tmap, head(raw_pair), tail(raw_pair))
        mr = xa_xao_collect_unit_macs(um, uid, mod_exps, rmap, mset, macs_acc)
        return xa_xao_pass2_units(tail(uinfos), pub_rmap, head(mr), tail(mr), nth(0, hr), nth(1, hr), nth(2, hr), xa_avl_put(str(uid), rmap, rmaps_acc))

# Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
def xa_xao_index_mac_map(tmacs, acc):
    if (tmacs is None):
        return acc
    else:
        mf = tail(head(tmacs))
        mnm = string_downcase(str(nth(1, mf)))
        return xa_xao_index_mac_map(tail(tmacs), xa_avl_put(mnm, mf, acc))

# Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
def xa_xao_sym_in_list_p(target: str, xs: XaCompStrList) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), target):
        return True
    else:
        return xa_xao_sym_in_list_p(target, tail(xs))

# Filter symbols down to ADT constructors registered in the unit-tagged helper map.
def xa_xao_filter_tagged_data_syms(syms, hmap, acc):
    if (syms is None):
        return acc
    else:
        nm = head(syms)
        hit = xa_avl_get(nm, hmap)
        if ((not (hit is None)) and
            pairp(tail(hit)) and
            pairp(tail(tail(hit))) and
            symbolp(head(tail(tail(hit)))) and
            al_equal(string_downcase(str(head(tail(tail(hit))))), "data")):
            return xa_xao_filter_tagged_data_syms(tail(syms), hmap, cons(cons(None, nm), acc))
        else:
            return xa_xao_filter_tagged_data_syms(tail(syms), hmap, acc)

# Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
def xa_xao_seed_mac_syms(tmacs, hmap, tmap, acc):
    if (tmacs is None):
        return acc
    else:
        mf = tail(head(tmacs))
        body = tail(tail(tail(mf)))
        mlex = xa_umac_bind_ps_avl(nth(2, mf), None)
        bsyms = xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None)
        all_s = xa_umac_all_syms_loop([body], None)
        acc0 = xa_umac_tag_val_syms(bsyms, acc)
        acc1 = xa_xao_filter_tagged_data_syms(all_s, hmap, acc0)
        acc1b = xa_umac_filter_type_syms(all_s, tmap, acc1)
        acc2 = (
            xa_umac_tag_val_syms(all_s, acc1b)
            if al_truthy(xa_xao_sym_in_list_p("defmacro", all_s))
            else acc1b
        )
        return xa_xao_seed_mac_syms(tail(tmacs), hmap, tmap, acc2)

# Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
def xa_xao_tagged_extra_syms(hf, hmap):
    hhd = string_downcase(str(head(hf)))
    if (al_equal(hhd, "struct") or al_equal(hhd, "defstruct")):
        return xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "data"):
        return xa_umac_data_var_type_syms(tail(tail(hf)), None)
    elif al_equal(hhd, "type"):
        return xa_umac_tag_type_syms(xa_umac_all_syms_loop([nth(2, hf)], None), None)
    elif (al_equal(hhd, "def") or
        al_equal(hhd, "defun") or
        al_equal(hhd, "def-") or
        al_equal(hhd, "defun-local")):
        sig = xa_split_defun_sig(tail(tail(tail(hf))))
        hlex = xa_umac_bind_ps_avl(nth(2, hf), None)
        ts1 = xa_umac_param_type_syms(nth(2, hf), None)
        ts2 = (xa_umac_ret_type_syms(nth(1, sig), ts1) if al_truthy(head(sig)) else ts1)
        rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None)
        rstk = (xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) if al_truthy(head(sig)) else rstk0)
        rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2)
        hbody = nth(4, sig)
        return xa_xao_filter_tagged_data_syms(xa_umac_all_syms_loop([hbody], None), hmap, rsyms)
    else:
        return None

# Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
def xa_xao_reach_all(todo, hmap, tmap, mmap, vseen, tseen, mseen, facc):
    if (todo is None):
        return reverse(facc)
    else:
        it = head(todo)
        is_treq = head(it)
        nm = tail(it)
        rem = tail(todo)
        if al_truthy(is_treq):
            tvis = head(tseen)
            temit = tail(tseen)
            if (not (xa_avl_get(nm, tvis) is None)):
                return xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            else:
                hit = xa_avl_get(nm, tmap)
                if (hit is None):
                    return xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, cons(xa_avl_put(nm, True, tvis), temit), mseen, facc)
                else:
                    tagf = tail(hit)
                    uid = head(tagf)
                    hf = tail(tagf)
                    hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                    tkey = (str(uid) + (":" + hnm0))
                    already = al_bool((not (xa_avl_get(tkey, temit) is None)))
                    tseen1 = cons(xa_avl_put(nm, True, tvis), xa_avl_put(tkey, True, temit))
                    facc1 = (facc if al_truthy(already) else cons(tagf, facc))
                    hsyms = (None if al_truthy(already) else xa_xao_tagged_extra_syms(hf, hmap))
                    return xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1)
        else:
            vvis = head(vseen)
            vemit = tail(vseen)
            if (not (xa_avl_get(nm, vvis) is None)):
                return xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            else:
                mhit = xa_avl_get(nm, mmap)
                if ((not (mhit is None)) and (xa_avl_get(nm, mseen) is None)):
                    mf = tail(mhit)
                    msyms = xa_umac_tag_val_syms(xa_umac_all_syms_loop([tail(tail(tail(mf)))], None), None)
                    return xa_xao_reach_all(xa_rev_prepend(msyms, rem), hmap, tmap, mmap, cons(xa_avl_put(nm, True, vvis), vemit), tseen, xa_avl_put(nm, True, mseen), facc)
                else:
                    hit = xa_avl_get(nm, hmap)
                    if (hit is None):
                        return xa_xao_reach_all(rem, hmap, tmap, mmap, cons(xa_avl_put(nm, True, vvis), vemit), tseen, mseen, facc)
                    else:
                        tagf = tail(hit)
                        uid = head(tagf)
                        hf = tail(tagf)
                        hhd = string_downcase(str(head(hf)))
                        is_type = (
                            al_equal(hhd, "struct") or
                            (al_equal(hhd, "defstruct") or (al_equal(hhd, "data") or al_equal(hhd, "type")))
                        )
                        hnm0 = string_downcase(str((head(nth(1, hf)) if pairp(nth(1, hf)) else nth(1, hf))))
                        fkey = (str(uid) + (":" + hnm0))
                        if al_truthy(is_type):
                            tvis = head(tseen)
                            temit = tail(tseen)
                            already = al_bool((not (xa_avl_get(fkey, temit) is None)))
                            vseen1 = cons(xa_avl_put(nm, True, vvis), vemit)
                            tseen1 = cons(tvis, xa_avl_put(fkey, True, temit))
                            facc1 = (facc if al_truthy(already) else cons(tagf, facc))
                            hsyms = (None if al_truthy(already) else xa_xao_tagged_extra_syms(hf, hmap))
                            return xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1)
                        else:
                            already = al_bool((not (xa_avl_get(fkey, vemit) is None)))
                            vseen1 = cons(xa_avl_put(nm, True, vvis), xa_avl_put(fkey, True, vemit))
                            facc1 = (facc if al_truthy(already) else cons(tagf, facc))
                            is_def = (
                                al_equal(hhd, "def") or
                                (al_equal(hhd, "defun") or (al_equal(hhd, "def-") or al_equal(hhd, "defun-local")))
                            )
                            hbody = (
                                nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                                if (al_truthy(is_def) and (already is None))
                                else None
                            )
                            hlex = (xa_umac_bind_ps_avl(nth(2, hf), None) if (al_truthy(is_def) and (already is None)) else None)
                            hsyms0 = (
                                None
                                if al_truthy(already)
                                else xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                            )
                            hsyms = (None if al_truthy(already) else xa_rev_prepend(xa_xao_tagged_extra_syms(hf, hmap), hsyms0))
                            return xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1)

# Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
def xa_xao_macgen_set(tmacs, acc):
    if (tmacs is None):
        return acc
    else:
        mf = tail(head(tmacs))
        mnm = string_downcase(str(nth(1, mf)))
        all_s = xa_umac_all_syms_loop([tail(tail(tail(mf)))], None)
        if al_truthy(xa_xao_sym_in_list_p("defmacro", all_s)):
            return xa_xao_macgen_set(tail(tmacs), xa_avl_put(mnm, True, acc))
        else:
            return xa_xao_macgen_set(tail(tmacs), acc)

# Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
def xa_xao_pick_top_calls(forms, mgset, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            (not (xa_avl_get(string_downcase(str(head(f))), mgset) is None))):
            return xa_xao_pick_top_calls(tail(forms), mgset, cons(f, acc))
        else:
            return xa_xao_pick_top_calls(tail(forms), mgset, acc)

# Strip leading unit-id tags from `(uid . form)` pairs.
def xa_xao_strip_tags(tforms, acc):
    if (tforms is None):
        return reverse(acc)
    else:
        return xa_xao_strip_tags(tail(tforms), cons(tail(head(tforms)), acc))

# Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
def xa_xao_pick_gen_macs(forms, uid, mod_exps, rmap, mset, acc):
    if (forms is None):
        return cons(mset, acc)
    else:
        f = head(forms)
        if al_truthy(xa_umac_form_is_defmacro_p(f)):
            if ((xa_proper_list_p(f) is None) or (xa_list_len(f) < 4) or (symbolp(nth(1, f)) is None)):
                raise RuntimeError("Malformed defmacro: expected (defmacro name (params...) body...)")
            else:
                mnm = string_downcase(str(nth(1, f)))
                body = tail(tail(tail(f)))
                if al_truthy(xa_umac_reserved_p(mnm)):
                    raise RuntimeError(("Cannot define defmacro with reserved name: " + mnm))
                elif (not (xa_avl_get(mnm, mset) is None)):
                    raise RuntimeError(("Duplicate defmacro: " + mnm))
                elif (pairp(tail(body)) and al_truthy(xa_umac_cap_spec_p(head(body)))):
                    raise RuntimeError(("defmacro must be pure; capability annotations are not allowed on " + mnm))
                else:
                    _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm)
                    if al_truthy(xa_xao_mac_exported_p(f, mod_exps)):
                        nf = xa_xao_arw_mac_form(f, rmap)
                        return xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, True, mset), cons(cons(uid, nf), acc))
                    else:
                        return xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)
        else:
            return xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)

# Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
# !caps: !jit
def xa_xao_harvest_macgen_units(uinfos, mgset, base_forms, base_mset, rmaps, mset, acc):
    if (uinfos is None):
        return acc
    else:
        ui = head(uinfos)
        uid = nth(0, ui)
        mod_exps = nth(1, ui)
        uforms = nth(2, ui)
        calls = xa_xao_pick_top_calls(uforms, mgset, None)
        if (calls is None):
            return xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, mset, acc)
        else:
            start_id = (xa_umac_max_mg_loop([base_forms, calls], 0) + 1)
            combined = xa_append_fast(base_forms, cons([sym("__xa_xao_unit_sep__")], calls))
            res = xa_xao_run_base_waves(combined, base_mset, start_id, 0, True, xa_umac_total_fuel())
            if (head(res) is None):
                raise RuntimeError(("Macro expansion error: " + tail(res)))
            else:
                out = xa_xao_after_sep(tail(res))
                rhit = xa_avl_get(str(uid), rmaps)
                urmap = (None if (rhit is None) else tail(rhit))
                pk = xa_xao_pick_gen_macs(out, uid, mod_exps, urmap, mset, acc)
                return xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, head(pk), tail(pk))

# Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
def xa_xao_param_names_only(ps, acc):
    if (pairp(ps) is None):
        return reverse(acc)
    else:
        p = head(ps)
        return xa_xao_param_names_only(tail(ps), cons((head(p) if pairp(p) else p), acc))

# Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
def xa_xao_collect_mg_pub_syms(syms, pub_raw, seen, extra_todo, aliases):
    if (syms is None):
        return [seen, extra_todo, aliases]
    else:
        nm = head(syms)
        if (not (xa_avl_get(nm, seen) is None)):
            return xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
        else:
            hit = xa_avl_get(nm, pub_raw)
            if (hit is None):
                return xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
            else:
                info = tail(hit)
                huid = nth(0, info)
                onm = nth(1, info)
                ps = xa_xao_param_names_only(nth(2, info), None)
                msym = nth(3, info)
                fdef = [sym("def"), string_to_symbol(onm), ps, cons(msym, ps)]
                aitem = [sym("xao-pre-alias"), huid, onm, fdef]
                return xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, xa_avl_put(nm, True, seen), cons(cons(None, string_downcase(str(msym))), extra_todo), cons(aitem, aliases))

# Collect public helper forwarding aliases across all macro-generating macros.
def xa_xao_collect_mg_pub(tmacs, mgset, pub_raw, seen, extra_todo, aliases):
    if (tmacs is None):
        return [seen, extra_todo, aliases]
    else:
        tm = head(tmacs)
        mf = tail(tm)
        mnm = string_downcase(str(nth(1, mf)))
        if (xa_avl_get(mnm, mgset) is None):
            return xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, seen, extra_todo, aliases)
        else:
            all_s = xa_umac_all_syms_loop([tail(tail(tail(mf)))], None)
            r = xa_xao_collect_mg_pub_syms(all_s, pub_raw, seen, extra_todo, aliases)
            return xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, nth(0, r), nth(1, r), nth(2, r))

# Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
def xa_xao_collect_mg_priv_syms(syms, muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases):
    if (syms is None):
        return [seen, priv_owners, extra_todo, aliases]
    else:
        nm = head(syms)
        phit = xa_avl_get((str(muid) + (":" + nm)), priv_raw)
        if ((phit is None) or (not (xa_avl_get(nm, pub_raw) is None))):
            return xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        else:
            info = tail(phit)
            huid = nth(0, info)
            ohit = xa_avl_get(nm, priv_owners)
            if ((not (ohit is None)) and (not al_equal(tail(ohit), huid))):
                raise RuntimeError(("Ambiguous cross-unit private macro-generator helper: " + nm))
            elif (not (xa_avl_get(nm, seen) is None)):
                return xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
            else:
                onm = nth(1, info)
                ps = xa_xao_param_names_only(nth(2, info), None)
                msym = nth(3, info)
                fdef = [sym("def"), string_to_symbol(onm), ps, cons(msym, ps)]
                aitem = [sym("xao-pre-alias"), huid, onm, fdef]
                return xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, xa_avl_put(nm, True, seen), xa_avl_put(nm, huid, priv_owners), cons(cons(None, string_downcase(str(msym))), extra_todo), cons(aitem, aliases))

# Collect private helper forwarding aliases across all macro-generating macros.
def xa_xao_collect_mg_priv(tmacs, mgset, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases):
    if (tmacs is None):
        return cons(extra_todo, reverse(aliases))
    else:
        tm = head(tmacs)
        muid = head(tm)
        mf = tail(tm)
        mnm = string_downcase(str(nth(1, mf)))
        if (xa_avl_get(mnm, mgset) is None):
            return xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        else:
            all_s = xa_umac_all_syms_loop([tail(tail(tail(mf)))], None)
            r = xa_xao_collect_mg_priv_syms(all_s, muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
            return xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, nth(0, r), nth(1, r), nth(2, r), nth(3, r))

# Collect both public and private forwarding aliases needed by macro-generating macros.
def xa_xao_collect_mg_aliases(tmacs, mgset, priv_raw, pub_raw):
    pr = xa_xao_collect_mg_pub(tmacs, mgset, pub_raw, None, None, None)
    return xa_xao_collect_mg_priv(tmacs, mgset, priv_raw, pub_raw, nth(0, pr), None, nth(1, pr), nth(2, pr))

# Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
def xa_xao_wrap_pre_items(tforms, acc):
    if (tforms is None):
        return reverse(acc)
    else:
        it = head(tforms)
        return xa_xao_wrap_pre_items(tail(tforms), cons([sym("xao-pre-item"), head(it), tail(it)], acc))

# Build an AVL set of lowercase macro names from unit-tagged macro records.
def xa_xao_mac_names_set(tmacs, acc):
    if (tmacs is None):
        return acc
    else:
        mnm = string_downcase(str(nth(1, tail(head(tmacs)))))
        return xa_xao_mac_names_set(tail(tmacs), xa_avl_put(mnm, True, acc))

# Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
def xa_xao_mangled_orig_name(s):
    low = string_downcase(s)
    n = al_len(low)
    if al_truthy(xa_umac_xam_pre_p(low)):
        us = string_find(low, "_", 7)
        if ((us > 7) and ((us + 1) < n)):
            return al_sub(low, (us + 1), n)
        else:
            return None
    else:
        return None

# Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
def xa_xao_collect_pub_aliases(helpers, pub_raw, seen, acc):
    if (helpers is None):
        return cons(seen, reverse(acc))
    else:
        it = head(helpers)
        hf = tail(it)
        if al_truthy(xa_xao_is_mangled_helper_p(hf)):
            onm = xa_xao_mangled_orig_name(str(xa_def_hdr_name(nth(1, hf))))
            if ((onm is None) or (not (xa_avl_get(onm, seen) is None))):
                return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
            else:
                hit = xa_avl_get(onm, pub_raw)
                if ((hit is None) or (not al_equal(nth(0, tail(hit)), head(it)))):
                    return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
                else:
                    info = tail(hit)
                    huid = nth(0, info)
                    ps = xa_xao_param_names_only(nth(2, info), None)
                    msym = nth(3, info)
                    fdef = [sym("def"), string_to_symbol(onm), ps, cons(msym, ps)]
                    aitem = [sym("xao-pre-alias"), huid, onm, fdef]
                    return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, xa_avl_put(onm, True, seen), cons(aitem, acc))
        else:
            return xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)

# Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
def xa_xao_pre_type_entries(keys, types, acc):
    if (keys is None):
        return reverse(acc)
    else:
        key = head(keys)
        return xa_xao_pre_type_entries(tail(keys), types, cons([key, tail(xa_avl_get(key, types))], acc))

# Include the header lookup in the prelude so its consumer uses the same struct field syntax as prelude extraction.
# !caps: !jit
def xa_xao_macro_prelude(units):
    outer_types = xa_xao_prescan_types(units, None)
    items = xa_xao_macro_prelude_with_types(units, outer_types)
    if (al_truthy(items) and al_truthy(outer_types)):
        return cons(
            [
                sym("xao-pre-types"),
                xa_xao_pre_type_entries(xa_avl_keys_stk([outer_types], None), outer_types, None)
            ],
            items
        )
    else:
        return items

# Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
# !caps: !jit
def xa_xao_macro_prelude_with_types(units, outer_types):
    p1 = xa_xao_pass1_units(units, 0, None, None, outer_types)
    pub_rmap = head(p1)
    uinfos = tail(p1)
    p2 = xa_xao_pass2_units(uinfos, pub_rmap, None, None, None, None, cons(None, None), None)
    tmacs0 = nth(0, p2)
    hmap = nth(1, p2)
    tmap = nth(2, p2)
    raw_pair = nth(3, p2)
    priv_raw = head(raw_pair)
    pub_raw = tail(raw_pair)
    rmaps = nth(4, p2)
    if (tmacs0 is None):
        return None
    else:
        mmap0 = xa_xao_index_mac_map(tmacs0, None)
        todo0 = xa_xao_seed_mac_syms(tmacs0, hmap, tmap, None)
        helpers0 = xa_xao_reach_all(todo0, hmap, tmap, mmap0, cons(None, None), cons(None, None), None, None)
        mgset = xa_xao_macgen_set(tmacs0, None)
        if (mgset is None):
            pal = xa_xao_collect_pub_aliases(helpers0, pub_raw, None, None)
            items = xa_xao_wrap_pre_items(xa_append_fast(helpers0, tmacs0), None)
            return xa_append_fast(items, tail(pal))
        else:
            alr = xa_xao_collect_mg_aliases(tmacs0, mgset, priv_raw, pub_raw)
            al_todo = head(alr)
            mg_aliases = tail(alr)
            base_forms = xa_append_fast(xa_xao_strip_tags(helpers0, None), xa_xao_strip_tags(tmacs0, None))
            mset0 = xa_xao_mac_names_set(tmacs0, None)
            extra_tmacs = xa_xao_harvest_macgen_units(uinfos, mgset, base_forms, mset0, rmaps, mset0, None)
            tmacs1 = (tmacs0 if (extra_tmacs is None) else xa_append_fast(tmacs0, reverse(extra_tmacs)))
            mmap1 = xa_xao_index_mac_map(tmacs1, None)
            todo1 = xa_rev_prepend(al_todo, xa_xao_seed_mac_syms(tmacs1, hmap, tmap, None))
            helpers1 = xa_xao_reach_all(todo1, hmap, tmap, mmap1, cons(None, None), cons(None, None), None, None)
            mg_seen = xa_xao_alias_names_set(mg_aliases, None)
            pal = xa_xao_collect_pub_aliases(helpers1, pub_raw, mg_seen, None)
            items = xa_xao_wrap_pre_items(xa_append_fast(helpers1, tmacs1), None)
            return xa_append_fast(items, xa_append_fast(mg_aliases, tail(pal)))

# Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
def xa_xao_check_unit_srcs(srcs, n):
    if (srcs is None):
        return n
    elif (pairp(srcs) is None):
        raise RuntimeError("Malformed XAO unit source entry")
    elif (stringp(head(srcs)) is None):
        raise RuntimeError("Malformed XAO unit source entry")
    else:
        return xa_xao_check_unit_srcs(tail(srcs), al_wrap((n + 1)))

# Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
def xa_xao_parse_unit_worker(s):
    parsed = xa_std_parse_lisp(s)
    if al_truthy(xa_ast_exceeds_depth_p(parsed, 200)):
        return sym("__xa_deep_unit")
    else:
        return parsed

# Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
def xa_xao_vec_to_list_rev(v, srcv, i, acc):
    if (i < 0):
        return acc
    else:
        it = al_at(v, i)
        val = (xa_std_parse_lisp(al_at(srcv, i)) if al_eq(it, sym("__xa_deep_unit")) else it)
        return xa_xao_vec_to_list_rev(v, srcv, al_wrap((i - 1)), cons(val, acc))

# Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
def xa_xao_parse_unit_srcs(srcs, acc):
    if ((acc is None) and pairp(srcs)):
        n = xa_xao_check_unit_srcs(srcs, 0)
        if (n >= 4):
            srcv = xa_air_list_to_vec(srcs)
            pv = pmap_vec(xa_xao_parse_unit_worker, srcv)
            return xa_xao_vec_to_list_rev(pv, srcv, al_wrap((al_len(pv) - 1)), None)
        else:
            return xa_xao_parse_unit_srcs_seq(srcs, None)
    else:
        return xa_xao_parse_unit_srcs_seq(srcs, acc)

# Sequential fallback parsing unit source strings into S-expression lists.
def xa_xao_parse_unit_srcs_seq(srcs, acc):
    if (srcs is None):
        return reverse(acc)
    elif (pairp(srcs) is None):
        raise RuntimeError("Malformed XAO unit source entry")
    else:
        s = head(srcs)
        if (stringp(s) is None):
            raise RuntimeError("Malformed XAO unit source entry")
        else:
            return xa_xao_parse_unit_srcs_seq(tail(srcs), cons(xa_std_parse_lisp(s), acc))

# Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
# !caps: !jit
def xa_xao_macro_prelude_srcs(unit_srcs):
    return xa_xao_macro_prelude(xa_xao_parse_unit_srcs(unit_srcs, None))

# Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
def xa_xao_alias_names_set(aliases, acc):
    if (aliases is None):
        return acc
    else:
        return xa_xao_alias_names_set(tail(aliases), xa_avl_put(nth(2, head(aliases)), True, acc))

# Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
def xa_xao_after_sep(forms):
    if (forms is None):
        raise RuntimeError("Internal error: XAO macro unit separator missing")
    else:
        f = head(forms)
        if (pairp(f) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "__xa_xao_unit_sep__")):
            return tail(forms)
        else:
            return xa_xao_after_sep(tail(forms))

# Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
def xa_xao_unit_fn_names(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        if (pairp(f) and al_truthy(xa_proper_list_p(f)) and symbolp(head(f)) and pairp(tail(f))):
            hn = string_downcase(str(head(f)))
            if ((al_equal(hn, "def") or
                    al_equal(hn, "defun") or
                    al_equal(hn, "def-") or
                    al_equal(hn, "defun-local")) and
                (not (xa_def_hdr_name(nth(1, f)) is None))):
                return xa_xao_unit_fn_names(tail(forms), xa_avl_put(string_downcase(str(xa_def_hdr_name(nth(1, f)))), True, acc))
            elif ((al_equal(hn, "struct") or al_equal(hn, "defstruct")) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Struct error")
                sn = nth(0, hinfo)
                tpset = xa_str_list_to_avl(nth(2, hinfo), None)
                fields = xa_mac_struct_fields_in_with(f, None, tpset)
                __th_1 = xa_avl_put(("make-" + sn), True, xa_avl_put((sn + "-p"), True, acc))
                __th_2 = xa_umac_add_struct_ops(sn, fields, True, __th_1)
                return xa_xao_unit_fn_names(tail(forms), __th_2)
            elif (al_equal(hn, "data") and
                (xa_list_len(f) >= 3) and
                (symbolp(nth(1, f)) or (pairp(nth(1, f)) and symbolp(head(nth(1, f)))))):
                hinfo = xa_parse_type_hdr(nth(1, f), "Data error")
                tn = nth(0, hinfo)
                __th_1 = acc
                __th_2 = xa_avl_put((tn + "-p"), True, __th_1)
                __th_3 = xa_umac_add_data_ops(tail(tail(f)), True, __th_2)
                return xa_xao_unit_fn_names(tail(forms), __th_3)
            else:
                return xa_xao_unit_fn_names(tail(forms), acc)
        else:
            return xa_xao_unit_fn_names(tail(forms), acc)

# Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
def xa_xao_is_mangled_helper_p(f):
    fn = (
        xa_def_hdr_name(nth(1, f))
        if (pairp(f) and
            symbolp(head(f)) and
            pairp(tail(f)) and
            al_equal(string_downcase(str(head(f))), "def"))
        else None
    )
    return (xa_umac_xam_pre_p(str(fn)) if (not (fn is None)) else None)

# Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
def xa_xao_extract_other_prelude(pitems, uid_str, ufn_names, acc):
    if (pitems is None):
        return reverse(acc)
    else:
        it = head(pitems)
        if (pairp(it) and al_truthy(xa_proper_list_p(it)) and symbolp(head(it))):
            tag = string_downcase(str(head(it)))
            if (al_equal(tag, "xao-pre-item") and al_equal(xa_list_len(it), 3)):
                form = nth(2, it)
                if (al_equal(str(nth(1, it)), uid_str) and (xa_xao_is_mangled_helper_p(form) is None)):
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                else:
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(form, acc))
            elif (al_equal(tag, "xao-pre-alias") and al_equal(xa_list_len(it), 4)):
                if (al_equal(str(nth(1, it)), uid_str) or
                    (not (xa_avl_get(string_downcase(str(nth(2, it))), ufn_names) is None))):
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                else:
                    return xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(nth(3, it), acc))
            else:
                raise RuntimeError("Malformed XAO macro prelude item")
        else:
            raise RuntimeError("Malformed XAO macro prelude item")

# Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
def xa_xao_read_pre_types(entries, acc):
    if (entries is None):
        return acc
    elif (not pairp(entries)):
        raise RuntimeError("Malformed XAO macro prelude type headers")
    else:
        e = head(entries)
        if (pairp(e) and
            stringp(head(e)) and
            pairp(tail(e)) and
            (tail(tail(e)) is None) and
            numberp(nth(1, e)) and
            al_truthy(xa_fixnum_fits(nth(1, e))) and
            (nth(1, e) >= 0)):
            return xa_xao_read_pre_types(tail(entries), xa_avl_put(string_downcase(head(e)), nth(1, e), acc))
        else:
            raise RuntimeError("Malformed XAO macro prelude type header")

# Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
# !caps: !jit
def xa_xao_expand_unit(unit_forms, prelude_items, unit_idx_str):
    uforms = xa_norm_vec_lits(unit_forms)
    prelude = xa_norm_vec_lits(prelude_items)
    _chk1 = xa_check_no_internal_syms_only(uforms)
    _chk2 = xa_check_no_internal_syms_only(prelude)
    has_types = (
        pairp(prelude) and
        (pairp(head(prelude)) and al_equal(head(head(prelude)), sym("xao-pre-types")))
    )
    _thdr = (
        raise_err("Malformed XAO macro prelude type headers")
        if (al_truthy(has_types) and
            (not (pairp(tail(head(prelude))) and (tail(tail(head(prelude))) is None))))
        else True
    )
    outer_types = (xa_xao_read_pre_types(nth(1, head(prelude)), None) if al_truthy(has_types) else None)
    pitems = (tail(prelude) if al_truthy(has_types) else prelude)
    _chk3 = xa_umac_chk_no_xam_pre_only(uforms)
    _chk3b = xa_umac_chk_no_xam_defs(uforms)
    _chk3p = xa_umac_chk_no_xam_in(pitems, True)
    _nchk = xa_mod_chk_nested_modimp(uforms)
    hasm = xa_mod_has_forms_p(uforms)
    umforms = (xa_expand_modules_with_types(uforms, outer_types) if al_truthy(hasm) else uforms)
    umchk = (xa_mod_enforce_privs(umforms) if al_truthy(hasm) else umforms)
    ufn_names = xa_xao_unit_fn_names(umchk, None)
    other_p = xa_xao_extract_other_prelude(pitems, unit_idx_str, ufn_names, None)
    pcol = xa_umac_collect_macros(other_p, None, None)
    pmset = head(pcol)
    if ((xa_umac_has_defmacro_p(uforms) is None) and
        (hasm is None) and
        (xa_umac_mentions_any(uforms, pmset) is None)):
        return uforms
    else:
        _clash0 = xa_umac_chk_fn_macro_clash(umforms, xa_umac_top_macro_names(umforms, None))
        start_id = (xa_umac_max_mg_loop([other_p, umforms], 0) + 1)
        combined = xa_append_fast(other_p, cons([sym("__xa_xao_unit_sep__")], umforms))
        res = xa_umac_run_pass_h(combined, start_id, 0, True, None, xa_umac_total_fuel())
        if (head(res) is None):
            raise RuntimeError(("Macro expansion error: " + tail(res)))
        else:
            uout0 = xa_xao_after_sep(head(tail(res)))
            hset = tail(tail(res))
            uout1 = (xa_mod_enforce_privs(xa_mh_strip(uout0)) if al_truthy(hasm) else uout0)
            _chk4 = xa_check_no_internal_ops(uout1)
            return xa_umac_prune_dead_helpers(uout1, hset)

# Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
def xa_air_drv_join_errs(errs, acc):
    if (errs is None):
        return acc
    elif pairp(errs):
        hd = head(errs)
        s = (hd if stringp(hd) else str(hd))
        nxt = (s if al_equal(acc, "") else xa_cat3(acc, "; ", s))
        return xa_air_drv_join_errs(tail(errs), nxt)
    else:
        s = (errs if stringp(errs) else str(errs))
        if al_equal(acc, ""):
            return s
        else:
            return xa_cat3(acc, "; ", s)

# Convert a legacy compiler type code (`1` -> `i64`, primitive string -> symbol; skip struct/adt/bool/pvec/future/tup/opt) for AIR def reconstruction.
def xa_air_type_code_to_sym(tc):
    if ((tc is None) or
        al_equal(tc, 0) or
        al_equal(tc, "bool") or
        al_equal(tc, "pvec") or
        al_equal(tc, "future")):
        return None
    elif al_equal(tc, 1):
        return sym("i64")
    elif stringp(tc):
        if (((al_len(tc) >= 7) and al_equal(al_sub(tc, 0, 7), "struct:")) or
            ((al_len(tc) >= 4) and al_equal(al_sub(tc, 0, 4), "adt:")) or
            ((al_len(tc) >= 5) and al_equal(al_sub(tc, 0, 4), "tup:")) or
            ((al_len(tc) >= 5) and al_equal(al_sub(tc, 0, 4), "opt:"))):
            return None
        else:
            return string_to_symbol(tc)
    else:
        return None

# Linear membership test for a string in a capability list.
def xa_air_in_str_list_p(s, xs):
    if (xs is None):
        return None
    elif al_equal(s, head(xs)):
        return True
    else:
        return xa_air_in_str_list_p(s, tail(xs))

# Synthesize an explicit S-expression runtime type-check predicate for a struct, ADT, or `pvec` annotation lowered to AIR.
def xa_air_struct_guard_expr(var_sym, pt, cmod):
    return xa_air_l_cmod_struct_guard_expr(var_sym, pt, cmod)

# Wrap a multi-expression function body list in `(progn ...)` (or return its single expression / `nil`).
def xa_air_body_expr(body):
    return xa_air_l_cmod_body_expr(body)

# Wrap a function body with an explicit runtime struct/ADT return-type check when lowering to AIR.
def xa_air_wrap_ret_guard(body, rtype, cmod):
    return xa_air_l_cmod_wrap_ret_guard(body, rtype, cmod)

# Pair and reverse parameter names with their declared types for nested guard wrapping.
def xa_air_rev_param_types(params, ptypes, pacc, tacc):
    return xa_air_l_cmod_rev_param_types(params, ptypes, pacc, tacc)

# Wrap a function body in nested `(if guard ... (__xa_b_error ...))` checks for struct/ADT parameter annotations in AIR.
def xa_air_wrap_param_guards_rev(rparams, rptypes, body, cmod):
    return xa_air_l_cmod_wrap_param_guards_rev(rparams, rptypes, body, cmod)

# Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
def xa_air_pick_top_fn(funs, idx):
    cand = ("__air_top_init" if al_num_eq(idx, 0) else ("__air_top_init_" + str(idx)))
    if (xa_sb_get(cand, funs) is None):
        return cand
    else:
        return xa_air_pick_top_fn(funs, al_wrap((idx + 1)))

# Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
# and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
def xa_air_pick_top_fn_pfx(funs, ext_map, pfx, idx):
    cand = (pfx if al_num_eq(idx, 0) else (pfx + ("_" + str(idx))))
    if ((xa_sb_get(cand, funs) is None) and ((ext_map is None) or (xa_sb_get(cand, ext_map) is None))):
        return cand
    else:
        return xa_air_pick_top_fn_pfx(funs, ext_map, pfx, al_wrap((idx + 1)))

# Reattach non-struct/non-ADT type annotations onto parameter names for AIR frontend reconstruction.
def xa_air_rebuild_params(params, ptypes, allowbig, acc):
    if (params is None):
        return reverse(acc)
    else:
        p = head(params)
        pt = (head(ptypes) if pairp(ptypes) else 0)
        tsym = (None if (al_truthy(allowbig) and al_equal(pt, 1)) else xa_air_type_code_to_sym(pt))
        item = (p if (tsym is None) else [p, tsym])
        npt = (tail(ptypes) if pairp(ptypes) else None)
        return xa_air_rebuild_params(tail(params), npt, allowbig, cons(item, acc))

# Format a list of capability names as `!cap` or `(!cap ...)` syntax for AIR def reconstruction.
def xa_air_caps_to_form(dcaps, acc):
    if (dcaps is None):
        cs = reverse(acc)
        if (tail(cs) is None):
            return head(cs)
        else:
            return cs
    else:
        return xa_air_caps_to_form(tail(dcaps), cons(string_to_symbol(("!" + head(dcaps))), acc))

# Check whether any parameter type in `ptypes` needs a reconstructed struct, ADT, or `pvec` runtime guard.
def xa_air_has_struct_param_p(ptypes, cmod):
    if (ptypes is None):
        return None
    else:
        pt = head(ptypes)
        if (stringp(pt) and (not (xa_air_struct_guard_expr(sym("p"), pt, cmod) is None))):
            return True
        else:
            return xa_air_has_struct_param_p(tail(ptypes), cmod)

# Reconstruct a standalone typed, capability-annotated, guard-wrapped, optionally traced `(def ...)` form for AIR lowering.
def xa_air_reconstruct_def(fname, frec, cmod):
    if al_equal(fname, "xa-std-lparen"):
        return [sym("def"), string_to_symbol(fname), None, xa_std_lparen()]
    elif al_equal(fname, "xa-std-rparen"):
        return [sym("def"), string_to_symbol(fname), None, xa_std_rparen()]
    else:
        oparams0 = nth(2, frec)
        body0 = nth(3, frec)
        obody1 = ([None] if (body0 is None) else body0)
        tt = xa_cmod_typtbl(cmod)
        ftypes = (None if (tt is None) else head(tt))
        fthit = (None if (ftypes is None) else xa_sb_get(fname, ftypes))
        ptypes = (None if (fthit is None) else head(tail(fthit)))
        rtype = (0 if (fthit is None) else tail(tail(fthit)))
        guard_p = al_or(
            xa_air_l_cmod_has_struct_param_p(ptypes, cmod),
            lambda: al_bool((not (xa_air_struct_guard_expr(sym("__air_ret"), rtype, cmod) is None)))
        )
        rename_p = (xa_air_l_cmod_any_reserved_param_p(oparams0) if al_truthy(guard_p) else None)
        params0 = (xa_air_l_cmod_guard_fresh_params(oparams0, 0, None) if al_truthy(rename_p) else oparams0)
        body1 = (
            [cons(sym("let"), cons(xa_trace_param_bnds(oparams0, params0, None), obody1))]
            if al_truthy(rename_p)
            else obody1
        )
        body2 = xa_air_wrap_ret_guard(body1, rtype, cmod)
        tfn = xa_cmod_trace_fn(cmod)
        traced_p = xa_trace_matches_p(tfn, fname)
        tr = (
            xa_maybe_trace_fn(fname, params0, body2, cmod)
            if al_truthy(traced_p)
            else cons(params0, body2)
        )
        use_params = head(tr)
        body3 = tail(tr)
        body = (
            body3
            if (xa_air_l_cmod_has_struct_param_p(ptypes, cmod) is None)
            else (
                lambda rp:
                    xa_air_wrap_param_guards_rev(head(rp), tail(rp), body3, cmod)
            )(xa_air_rev_param_types(use_params, ptypes, None, None))
        )
        allowbig = xa_body_is_raw_i64_ctor_p(fname, obody1, cmod)
        tparams = xa_air_rebuild_params(use_params, ptypes, allowbig, None)
        rsym = (None if (al_equal(rtype, 1) and al_truthy(xa_body_is_raw_i64_ref_p(obody1))) else (sym("any") if (al_equal(rtype, 0) and al_equal(xa_cmod_declared_retcnt(fname, cmod), 1)) else xa_air_type_code_to_sym(rtype)))
        fncaps = xa_cmod_fncaps(cmod)
        chit = (None if (fncaps is None) else xa_sb_get(fname, fncaps))
        cspec = (None if ((chit is None) or (tail(chit) is None)) else tail(chit))
        dcaps0 = (None if (cspec is None) else head(cspec))
        need_io = (
            (
                traced_p
                if al_truthy(traced_p)
                else (al_bool((al_len(fname) < 7)) or al_bool((not al_equal(al_sub(fname, 0, 7), "xa-std-"))))
            )
            if (not (tfn is None))
            else None
        )
        dcaps = (
            cons("io", dcaps0)
            if (al_truthy(need_io) and (xa_air_in_str_list_p("io", dcaps0) is None))
            else dcaps0
        )
        tail1 = (body if (dcaps is None) else cons(xa_air_caps_to_form(dcaps, None), body))
        tail2 = (tail1 if (rsym is None) else cons(sym("->"), cons(rsym, tail1)))
        return cons(sym("def"), cons(string_to_symbol(fname), cons(tparams, tail2)))

# Reconstruct all top-level function definitions from a scanned `cmod` in declaration order for AIR lowering.
def xa_air_reconstruct_defs_loop(names, cmod, acc):
    if (names is None):
        return reverse(acc)
    else:
        fname = head(names)
        fhit = xa_sb_get(fname, xa_cmod_xcmfuns(cmod))
        if (fhit is None):
            return xa_air_reconstruct_defs_loop(tail(names), cmod, acc)
        else:
            return xa_air_reconstruct_defs_loop(tail(names), cmod, cons(xa_air_reconstruct_def(fname, tail(fhit), cmod), acc))

# Reconstruct the full list of top-level defs and init expressions from a `cmod` for AIR lowering.
def xa_air_reconstruct_forms(cmod):
    return xa_append_fast(
        xa_air_reconstruct_defs_loop(xa_cmod_xcmfunord(cmod), cmod, None),
        xa_cmod_xcmtops(cmod)
    )

# Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
def xa_air_build_fn_lbl_map_loop(names, cmod, acc):
    if (names is None):
        return acc
    else:
        fname = head(names)
        fhit = xa_sb_get(fname, xa_cmod_xcmfuns(cmod))
        if (fhit is None):
            return xa_air_build_fn_lbl_map_loop(tail(names), cmod, acc)
        else:
            frec = tail(fhit)
            fid = head(frec)
            arity = nth(1, frec)
            flbl = xa_fn_lbl_of(fid, fname, cmod)
            clbl = xa_clo_lbl_of(fid, fname, cmod)
            return xa_air_build_fn_lbl_map_loop(tail(names), cmod, xa_sb_put(fname, [flbl, clbl, arity, fid], acc))

# Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
def xa_air_build_fn_lbl_map(cmod, top_fn):
    m0 = xa_air_build_fn_lbl_map_loop(xa_cmod_xcmfunord(cmod), cmod, {})
    if (xa_cmod_xcmtops(cmod) is None):
        return m0
    else:
        return xa_sb_put(top_fn, [("xfn_" + top_fn), ("xclo_" + top_fn), 0, None], m0)

# Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
def xa_air_build_data_map_loop(items, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        lbl = nth(0, it)
        kind = nth(1, it)
        payload = nth(2, it)
        return xa_air_build_data_map_loop(tail(items), xa_sb_put(lbl, [kind, payload], acc))

# Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
def xa_air_extra_pub_std_p(nm):
    return (
        al_equal(nm, "map-get-or") or
        (
            al_equal(nm, "get-or") or
            (
                al_equal(nm, "vec-get-or") or
                (
                    al_equal(nm, "pvec-get-or") or
                    (al_equal(nm, "list-head-or") or al_equal(nm, "try-parse-lisp"))
                )
            )
        )
    )

# Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
# functions vs user-defined roots.
def xa_air_embedded_std_fn_p(nm, locals):
    n = al_len(nm)
    return (
        True
        if ((n >= 7) and al_equal(al_sub(nm, 0, 7), "xa-std-"))
        else al_or(
            (
                (xa_sb_get_val(nm, locals) if al_equal(al_sub(nm, 0, 8), "xa-pvec-") else None)
                if (n >= 8)
                else None
            ),
            lambda: al_or(
                xa_std_twin_name_p(nm),
                lambda: al_or(xa_pub_std_name_p(nm), lambda: xa_air_extra_pub_std_p(nm))
            )
        )
    )

# Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
def xa_air_collect_user_roots(names, locals, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        return xa_air_collect_user_roots(tail(names), locals, (acc if al_truthy(xa_air_embedded_std_fn_p(nm, locals)) else cons(nm, acc)))

# Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a symbol needs.
def xa_air_hook_mask_sym(sn0, mask):
    sn = xa_bi_name(sn0)
    if al_equal(sn, "parse-lisp"):
        return (mask | 1)
    elif al_equal(sn, "format-program"):
        return (mask | 2)
    elif al_equal(sn, "map-keys"):
        return (mask | 4)
    elif (al_equal(sn, "eval") or ((al_len(sn) >= 7) and al_equal(al_sub(sn, 0, 7), "xa-jit-"))):
        return (mask | 16)
    elif (al_equal(sn, "try-parse-lisp") or al_equal(sn, "xa-std-parse-lisp-try")):
        return (mask | 33)
    elif al_truthy(xa_std_twin_name_p(sn)):
        return (mask | 32)
    elif (al_truthy(xa_pub_std_name_p(sn)) or
        al_truthy(xa_air_extra_pub_std_p(sn)) or
        al_equal(sn, "unquote-splicing")):
        return (mask | 32)
    else:
        return mask

# Walk expanded forms only until all requested hooks are found. Keep the active subtree out of the worklist.
def xa_air_hook_mask_walk(x, stk, mask, want):
    if al_num_eq((mask & want), want):
        return mask
    elif pairp(x):
        return xa_air_hook_mask_walk(head(x), cons(tail(x), stk), mask, want)
    else:
        next = (xa_air_hook_mask_sym(string_downcase(str(x)), mask) if symbolp(x) else mask)
        if (stk is None):
            return next
        else:
            return xa_air_hook_mask_walk(head(stk), tail(stk), next, want)

# Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
def xa_air_needed_hook_mask(forms, no_std_hooks_p, has_user_std):
    if al_truthy(has_user_std):
        return 0
    else:
        return xa_air_hook_mask_walk(forms, None, 0, (32 if al_truthy(no_std_hooks_p) else 53))

# Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
def xa_air_std_roots(no_std_hooks_p, mask, tfn):
    r0 = (["xa-std-json-str"] if ((not (tfn is None)) and (al_len(tfn) > 0)) else None)
    r1 = (
        cons("xa-std-sort-keys", r0)
        if ((no_std_hooks_p is None) and
            ((not al_num_eq((mask & 4), 0)) or (not al_num_eq((mask & 16), 0))))
        else r0
    )
    r2 = (cons("xa-std-format-program", r1) if (no_std_hooks_p is None) else r1)
    r3 = (
        cons("xa-std-parse-lisp", r2)
        if ((no_std_hooks_p is None) and
            ((not al_num_eq((mask & 1), 0)) or (not al_num_eq((mask & 16), 0))))
        else r2
    )
    r4 = (cons("xa-std-f64-parse", cons("xa-std-format-sexp", r3)) if (no_std_hooks_p is None) else r3)
    if (not al_num_eq((mask & 32), 0)):
        return cons(
            "pvec-empty",
            cons(
                "pvecp",
                cons(
                    "pvec-len",
                    cons(
                        "pvec-ref",
                        cons(
                            "pvec-set",
                            cons(
                                "pvec-push",
                                cons(
                                    "map-get-or",
                                    cons(
                                        "get-or",
                                        cons("vec-get-or", cons("pvec-get-or", cons("list-head-or", cons("try-parse-lisp", r4))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    else:
        return r4

# Seed and visit public roots, stopping when every definition is already proven reachable.
def xa_air_shake_all_loop(work, funs, vis, remaining):
    if al_num_eq(al_len(vis), remaining):
        return None
    elif (work is None):
        return vis
    else:
        frec = xa_sb_get_val(head(work), funs)
        res = xa_ref_scan_loop(nth(3, frec), funs, vis, tail(work))
        return xa_air_shake_all_loop(tail(res), funs, head(res), remaining)

# Use a saturated reachable set to retain the original function order without walking every public body.
def xa_air_shake_all_std(mod):
    names = xa_cmod_xcmfunord(mod)
    funs = xa_cmod_xcmfuns(mod)
    pubs = xa_shake_collect_pub(names, xa_cmod_xcmlocals(mod), None)
    stds = [
        "xa-std-parse-lisp",
        "xa-std-format-sexp",
        "xa-std-format-program",
        "xa-std-sort-keys",
        "xa-std-f64-parse"
    ]
    tfn = xa_cmod_trace_fn(mod)
    roots = (cons("xa-std-json-str", stds) if ((not (tfn is None)) and (al_len(tfn) > 0)) else stds)
    seeds = xa_shake_seed_names(roots, funs, {}, None)
    r1 = xa_shake_seed_names(pubs, funs, head(seeds), tail(seeds))
    r2 = xa_ref_scan_loop(xa_cmod_xcmtops(mod), funs, head(r1), tail(r1))
    vis = xa_air_shake_all_loop(tail(r2), funs, head(r2), al_len(funs))
    if (vis is None):
        return mod
    else:
        kept = xa_shake_filter_ord(names, vis, None)
        v = tail(tail(tail(mod)))
        return xa_cmod_with_v(mod, map_put(v, 1, kept))

# Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required stdlib hook roots.
def xa_air_shake_mod(mod, force_2, std_roots, keep_all_std_p):
    if al_truthy(keep_all_std_p):
        if (al_truthy(force_2) and
            (xa_cmod_xcmexports(mod) is None) and
            (not (xa_cmod_xcmfuns(mod) is None))):
            return xa_air_shake_all_std(mod)
        else:
            return xa_shake_mod_opts(mod, force_2, True)
    else:
        exps = xa_cmod_xcmexports(mod)
        funs = xa_cmod_xcmfuns(mod)
        r0 = xa_shake_seed_names(std_roots, funs, None, None)
        if ((exps is None) and (force_2 is None)):
            return xa_shake_mod_finish(
                mod,
                xa_air_collect_user_roots(xa_cmod_xcmfunord(mod), xa_cmod_xcmlocals(mod), None),
                r0
            )
        elif (exps is None):
            return xa_shake_mod_pub(mod, r0)
        else:
            return xa_shake_mod_finish(mod, exps, r0)

# Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
# !caps: (!jit !io !try)
def xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p):
    no_tc = xa_cli_no_typecheck_p()
    strict_tc = xa_cli_strict_types_p()
    tc_mode = (raise_err("CLI error: --strict-types cannot be combined with --no-typecheck") if (al_truthy(no_tc) and al_truthy(strict_tc)) else (True if al_truthy(no_tc) else (sym("strict") if al_truthy(strict_tc) else None)))
    return xa_air_prep_cmod_tc(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, None)

# `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
# instead of reading process argv (so it needs no `!io`), and `pre-p` for pre-macro-expanded forms.
# !caps: (!jit !try)
def xa_air_prep_cmod_tc(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, pre_p):
    cspec = xa_parse_caps_spec(caps_str)
    tfn = (trace_fn if (stringp(trace_fn) and (al_len(trace_fn) > 0)) else None)
    cflags0 = (
        [contracts, cspec, None, tfn]
        if (al_truthy(contracts) or (not (cspec is None)) or (not (tfn is None)))
        else None
    )
    strict_tc = al_eq(tc_mode, sym("strict"))
    no_tc = (al_bool((not al_truthy(strict_tc))) and al_bool((not (tc_mode is None))))
    cflags = xa_cflags_with_tc(cflags0, no_tc, strict_tc)
    uforms = (forms if al_truthy(pre_p) else xa_expand_user_macros(forms))
    has_user_std = al_bool((not (xa_prep_user_std_defs(uforms, None) is None)))
    hmask = xa_air_needed_hook_mask(uforms, no_std_hooks_p, has_user_std)
    need_embed = (
        True
        if (no_std_hooks_p is None)
        else (
            has_user_std
            if al_truthy(has_user_std)
            else (al_bool((not (tfn is None))) or al_bool((not al_num_eq((hmask & 32), 0))))
        )
    )
    pforms = xa_prep_forms_with(uforms, need_embed)
    std_roots = xa_air_std_roots(no_std_hooks_p, hmask, tfn)
    mod0a = xa_cmod_new()
    xcmo2 = ([o2, None, None, cflags] if (al_truthy(o2) or (not (cflags is None))) else None)
    mod0 = xa_cmod_upd(mod0a, _prof, prof, _pure, (True if al_truthy(pure) else True), _o2, xcmo2)
    mod1 = xa_scan_top_loop_pre(pforms, mod0)
    mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, al_bool((shk is None))))
    mod1s = xa_air_shake_mod(mod1u, shk, std_roots, has_user_std)
    mod1c = xa_check_caps_mod(
        (
            mod1s
            if ((shk is None) or (xa_cmod_caps(mod1s) is None))
            else xa_check_fn_caps_mod(mod1s, True)
        )
    )
    mres0 = (
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
        if al_truthy(o2)
        else None
    )
    prety = (xa_o2_precheck_types_with(mod1c, mres0) if al_truthy(o2) else None)
    mod1pre = (xa_o2_precheck_mod_with(mod1c, mres0) if al_truthy(o2) else mod1c)
    mod1t = (
        nth(0, xa_o2_transform_mod_mres_opts(mod1pre, mres0, al_bool((not (prety is None)))))
        if al_truthy(o2)
        else mod1pre
    )
    return xa_trace_cache_retcounts(xa_infer_types_mod_opts(mod1t, al_bool((prety is None)), True))

# Standard AIR frontend preparation wrapper with stdlib hooks enabled.
# !caps: (!jit !io !try)
def xa_air_prep_cmod(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    return xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, None)

# Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
# function's intermediate forms are live at a time (no materialized H-opt or H2L module).
def xa_air_opt_hl_fns_loop(fns, data_kinds, acc):
    if (fns is None):
        return reverse(acc)
    else:
        return xa_air_opt_hl_fns_loop(tail(fns), data_kinds, cons(xa_air_opt_l_fn(xa_air_h2l_fn_with_data(xa_air_opt_h_fn(head(fns)), data_kinds)), acc))

# Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
# The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
# final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
# before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
def xa_air_opt_compile_hmod_opts(fast_p, hmod, no_inline_p):
    if al_truthy(fast_p):
        hlr = xa_air_h2l_mod(hmod)
        if al_truthy(xa_air_err_p(hlr)):
            raise RuntimeError(tail(hlr))
        else:
            return tail(hlr)
    elif (not (pairp(hmod) and al_eq(head(hmod), sym("air-mod")))):
        raise RuntimeError("xa-air-opt-h-mod: expected air-mod record")
    else:
        hmod1 = (hmod if al_truthy(no_inline_p) else xa_air_opt_h_inline_mod(hmod))
        data_kinds = xa_air_h2l_build_data_kinds(xa_air_mod_data(hmod1), {})
        priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod1), "privileged")
        lfns = xa_air_l_fix_effects_opts(xa_air_opt_hl_fns_loop(xa_air_mod_funcs(hmod1), data_kinds, None), priv_p)
        return xa_air_mk_mod(xa_air_mod_name(hmod1), xa_air_mod_data(hmod1), lfns, xa_air_mod_attrs(hmod1))

# Optimize and lower an AIR-H module to AIR-L with inlining enabled.
def xa_air_opt_compile_hmod(fast_p, hmod):
    return xa_air_opt_compile_hmod_opts(fast_p, hmod, None)

# Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
def xa_air_opt_verify_hmod_opts(sb, hmod, no_inline_p):
    hor = (xa_air_ok(hmod) if al_truthy(sb) else xa_air_opt_h_mod_opts(hmod, no_inline_p))
    if al_truthy(xa_air_err_p(hor)):
        raise RuntimeError(tail(hor))
    else:
        hmod1 = tail(hor)
        vr1 = xa_air_verify_mod(hmod1)
        if (head(vr1) is None):
            raise RuntimeError(xa_air_drv_join_errs(nth(1, vr1), ""))
        else:
            hlr = xa_air_h2l_mod(hmod1)
            if al_truthy(xa_air_err_p(hlr)):
                raise RuntimeError(tail(hlr))
            else:
                lor = (hlr if al_truthy(sb) else xa_air_opt_l_mod(tail(hlr)))
                if al_truthy(xa_air_err_p(lor)):
                    raise RuntimeError(tail(lor))
                else:
                    lmod = tail(lor)
                    vr2 = xa_air_verify_mod(lmod)
                    if (head(vr2) is None):
                        raise RuntimeError(xa_air_drv_join_errs(nth(1, vr2), ""))
                    else:
                        return lmod

# Optimize, lower, and verify an AIR-H module with inlining enabled.
def xa_air_opt_verify_hmod(sb, hmod):
    return xa_air_opt_verify_hmod_opts(sb, hmod, None)

# Lower reconstructed forms into AIR-H and run verified H->L optimization for AIR text emission.
def xa_air_lower_and_opt(cmod, rforms, top_fn):
    lr = xa_air_lower_mod_forms_opts("module", rforms, top_fn, xa_air_l_cmod_pure_clo_p(cmod, True))
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        return xa_air_opt_verify_hmod(xa_cmod_sandbox_p(cmod), tail(lr))

# Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
def xa_str_last_byte(s, ch, i):
    if (i < 0):
        return -1
    elif al_equal(al_at(s, i), ch):
        return i
    else:
        return xa_str_last_byte(s, ch, (i - 1))

# Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
def xa_air_lam_owner(fname):
    n = al_len(fname)
    if ((n > 10) and al_equal(al_sub(fname, 0, 10), "__air_lam_")):
        us = xa_str_last_byte(fname, 95, al_wrap((n - 1)))
        if (us > 10):
            return al_sub(fname, 10, us)
        else:
            return None
    else:
        return None

# Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
def xa_air_reg_lifted_lams_pfx_loop(funcs, fn_lbl_map, objpfx, idx):
    if (funcs is None):
        return fn_lbl_map
    else:
        afn = head(funcs)
        fname = xa_air_fn_name(afn)
        if (xa_sb_get(fname, fn_lbl_map) is None):
            owner = xa_air_lam_owner(fname)
            ohit = (None if (owner is None) else xa_sb_get(owner, fn_lbl_map))
            ofid = (nth(3, tail(ohit)) if ((not (ohit is None)) and pairp(tail(tail(tail(tail(ohit)))))) else None)
            flbl = xa_cat3(objpfx, "xfn_lam_", str(idx))
            clbl = (
                xa_cat3(objpfx, "xclo_lam_t_", str(idx))
                if (ofid is None)
                else xa_cat4(objpfx, "xclo_lam_f", str(ofid), ("_" + str(idx)))
            )
            arity = xa_list_len(xa_air_fn_params(afn))
            return xa_air_reg_lifted_lams_pfx_loop(tail(funcs), xa_sb_put(fname, [flbl, clbl, arity], fn_lbl_map), objpfx, (idx + 1))
        else:
            return xa_air_reg_lifted_lams_pfx_loop(tail(funcs), fn_lbl_map, objpfx, idx)

# Register lifted AIR lambda labels with an empty object prefix.
def xa_air_reg_lifted_lams_loop(funcs, fn_lbl_map, idx):
    return xa_air_reg_lifted_lams_pfx_loop(funcs, fn_lbl_map, "", idx)

# Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
def xa_air_emit_lam_clos_loop(funcs, fn_lbl_map, top_fn, funs, dacc):
    if (funcs is None):
        return dacc
    else:
        afn = head(funcs)
        fname = xa_air_fn_name(afn)
        if ((xa_sb_get(fname, funs) is None) and (not al_equal(fname, top_fn))):
            hit = xa_sb_get(fname, fn_lbl_map)
            if (hit is None):
                return xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)
            else:
                spec = tail(hit)
                flbl = nth(0, spec)
                clbl = nth(1, spec)
                arity = nth(2, spec)
                return xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, xa_rt_data_bclo(clbl, flbl, arity, dacc))
        else:
            return xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)

# Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
def xa_air_emit_lam_clos(funcs, fn_lbl_map, top_fn, cmod):
    dacc = xa_air_emit_lam_clos_loop(funcs, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod), xa_cmod_xcmdata(cmod))
    return xa_cmod_upd(cmod, _data, dacc)

# Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
def xa_air_attach_prof_fid_one(afn, funs, top_fn):
    fname = xa_air_fn_name(afn)
    fhit = (None if al_equal(fname, top_fn) else xa_sb_get(fname, funs))
    if (fhit is None):
        return afn
    else:
        return xa_air_mk_fn(
            xa_air_fn_name(afn),
            xa_air_fn_params(afn),
            xa_air_fn_rets(afn),
            xa_air_fn_effects(afn),
            xa_air_fn_caps(afn),
            xa_air_fn_blocks(afn),
            xa_air_fn_valtbl(afn),
            xa_air_fn_valord(afn),
            xa_air_fn_blkidx(afn),
            cons(["prof-fid", head(tail(fhit))], xa_air_fn_attrs(afn))
        )

# Attach profiling function IDs across a list of AIR functions.
def xa_air_attach_prof_fids_loop(funcs, funs, top_fn, acc):
    if (funcs is None):
        return reverse(acc)
    else:
        return xa_air_attach_prof_fids_loop(tail(funcs), funs, top_fn, cons(xa_air_attach_prof_fid_one(head(funcs), funs, top_fn), acc))

# Pre-intern AIR module strings, symbols, and bignums into `cmod` before parallel x86-64 codegen workers fork.
def xa_air_preintern_data_loop(items, mod):
    if (items is None):
        return mod
    else:
        it = head(items)
        kind = nth(1, it)
        payload = nth(2, it)
        if (al_equal(kind, "string") or (al_equal(kind, "bytes") and stringp(payload))):
            if (al_len(payload) > 0):
                return xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_str(payload, mod)))
            else:
                return xa_air_preintern_data_loop(tail(items), mod)
        elif al_equal(kind, "symbol"):
            low = string_downcase(str(payload))
            if al_equal(low, "t"):
                return xa_air_preintern_data_loop(tail(items), mod)
            else:
                return xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_sym(low, mod)))
        elif al_equal(kind, "bigint"):
            dec = (payload if stringp(payload) else number_to_string(payload))
            return xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_big(dec, mod)))
        else:
            return xa_air_preintern_data_loop(tail(items), mod)

# Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
# !caps: (!jit !io !try)
def xa_emit_air_text(forms, caps_str, shk, o2):
    cmod = xa_air_prep_cmod(forms, caps_str, shk, None, True, o2, None, None)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, ["module", True, None])
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hmod = tail(lr)
        vr = xa_air_verify_mod(hmod)
        if (head(vr) is None):
            raise RuntimeError(xa_air_drv_join_errs(nth(1, vr), ""))
        else:
            return xa_air_print_mod(hmod)

# Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
# !caps: (!jit !io !try)
def xa_emit_air_l_text(forms, caps_str, shk, o2):
    cmod = xa_air_prep_cmod(forms, caps_str, shk, None, True, o2, None, None)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, ["module", True, None])
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        lmod = xa_air_opt_verify_hmod(xa_cmod_sandbox_p(cmod), tail(lr))
        return xa_air_print_mod(lmod)

# Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
def xa_air_h2l_text(src):
    pr = xa_air_parse_str(src)
    if (head(pr) is None):
        raise RuntimeError(tail(pr))
    else:
        hmod = tail(pr)
        vr1 = xa_air_verify_mod(hmod)
        if (head(vr1) is None):
            raise RuntimeError(xa_air_drv_join_errs(nth(1, vr1), ""))
        else:
            lr = xa_air_h2l_mod(hmod)
            if al_truthy(xa_air_err_p(lr)):
                raise RuntimeError(tail(lr))
            else:
                lmod = tail(lr)
                vr2 = xa_air_verify_mod(lmod)
                if (head(vr2) is None):
                    raise RuntimeError(xa_air_drv_join_errs(nth(1, vr2), ""))
                else:
                    return xa_air_print_mod(lmod)

# Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
def xa_air_lower_src_h_text(src):
    r = xa_air_lower_to_text("src_mod", src)
    if al_truthy(xa_air_err_p(r)):
        raise RuntimeError(tail(r))
    else:
        return tail(r)

# Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
def xa_air_lower_src_l_text(src):
    r = xa_air_lower_to_l_text("src_mod", src)
    if al_truthy(xa_air_err_p(r)):
        raise RuntimeError(tail(r))
    else:
        return tail(r)

# Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --air).
# Format:
#   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts>) ...))
def xa_dump_air_mir_fns_loop(funcs, fn_lbl_map, data_map, cmod, acc):
    if (funcs is None):
        return xa_join_rev(cons(")", acc))
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, True)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            meta = nth(2, payload)
            n_gc_slots = nth(1, meta)
            tot_bytes = nth(2, meta)
            noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "noguard")
            opt = xa_peephole_for_mod(ir_list, new_cmod)
            ninsts = xa_norm_insts(opt)
            flbl = xa_be_x64_fn_lbl(xa_air_fn_name(afn), fn_lbl_map)
            entry = xa_cat5(
                xa_cat5("(", xa_ir_sexp_esc(flbl), " ", str(n_gc_slots), " "),
                str(tot_bytes),
                (" t\n" if al_truthy(noguard_p) else " nil\n"),
                xa_ir_sexp_list(ninsts),
                ")\n"
            )
            return xa_dump_air_mir_fns_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(entry, acc))

# Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
# stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
# !caps: (!jit !io !try)
def xa_dump_air_mir_sexp_core(forms, m4b_p, o2):
    cmod0 = (
        xa_air_prep_cmod_opts(forms, "all", True, None, True, o2, None, None, True)
        if al_truthy(m4b_p)
        else xa_air_prep_cmod(forms, "all", None, None, True, o2, None, None)
    )
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    lmod = xa_air_opt_compile_hmod(None, hmod)
    sh = xa_air_print_mod(hmod)
    sl = xa_air_print_mod(lmod)
    smir = xa_dump_air_mir_fns_loop(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0b, cons("(\n", None))
    mode_str = (("\"air-m4b-o2\"" if al_truthy(o2) else "\"air-m4b\"") if al_truthy(m4b_p) else ("\"air-o2\"" if al_truthy(o2) else "\"air\""))
    return xa_cat5(xa_cat4("(xa-air-mir-dump ", mode_str, "\n", sh), "\n", sl, "\n", (smir + ")\n"))

# Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_mir_to(forms, out_path):
    src = xa_dump_air_mir_sexp_core(forms, None, None)
    _ = write_file(out_path, src)
    return "OK"

# Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_mir_o2_to(forms, out_path):
    src = xa_dump_air_mir_sexp_core(forms, None, True)
    _ = write_file(out_path, src)
    return "OK"

# Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
# !caps: (!fs-rw !jit !io !try)
def xa_dump_air_m4b_mir_to(forms, out_path):
    src = xa_dump_air_mir_sexp_core(forms, True, None)
    _ = write_file(out_path, src)
    return "OK"

# Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
def xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, target):
    if (funcs is None):
        return cons(cmod, sst)
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(cmod) is None))),
            target
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            opt = xa_peephole_for_mod(ir_list, new_cmod)
            nsst = xa_stream_add_fn_ir(opt, 4194304, sst)
            return xa_air_compile_fns_tgt_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, fast_ra_p, nsst, target)

# Sequentially compile AIR-L functions using the default x86-64 RA target.
def xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst):
    return xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, xa_air_ra_target_x64())

# Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
def xa_air_par_compile_chunk_loop(funcs, fn_lbl_map, data_map, mod, fast_ra_p, sst, sdefs, target):
    if (funcs is None):
        return [mod, sst, sdefs]
    else:
        afn = head(funcs)
        res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            mod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(mod) is None))),
            target
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt = (
                xa_peephole_for_mod(ir_list, new_mod)
                if al_truthy(xa_cmod_sandbox_p(new_mod))
                else xa_peephole_o2(ir_list)
            )
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_par_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target)

# Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
def xa_air_par_compile_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    fast_ra_p = nth(5, task)
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, xa_stream_new(0, None), None, target)
    mf = head(res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]

# Deterministic round-robin bucket distributor for balanced parallel compilation chunks
def xa_air_rr_deal_loop(items, k, nworkers, bmap):
    if (items is None):
        return bmap
    else:
        cur = xa_sb_get_val(k, bmap)
        nbmap = xa_sb_put(k, cons(head(items), cur), bmap)
        nk = al_wrap((k + 1))
        nk2 = (0 if (nk >= nworkers) else nk)
        return xa_air_rr_deal_loop(tail(items), nk2, nworkers, nbmap)

# Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
def xa_air_rr_build_chunks_loop(bmap, k, nworkers, id0, id_step, a1, a2, a3, a4, a5, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        task = [(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), a1, a2, a3, a4, a5]
        return xa_air_rr_build_chunks_loop(bmap, al_wrap((k + 1)), nworkers, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))

# Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
def xa_air_split_chunks_rr(items, nworkers, id0, id_step, a1, a2, a3, a4, a5):
    bmap = xa_air_rr_deal_loop(items, 0, nworkers, {})
    return xa_air_rr_build_chunks_loop(bmap, 0, nworkers, id0, id_step, a1, a2, a3, a4, a5, None)

# Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
def xa_air_strip_cmod_worker(cmodp, prof):
    if (prof is None):
        m1 = xa_cmod_upd(cmodp, _funs, None, _tops, None)
        if (xa_cmod_typtbl(m1) is None):
            return m1
        else:
            return xa_cmod_set_typtbl(m1, None)
    else:
        return cmodp

# Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
def xa_air_par_compile_fns(funcs, mod_data, fn_lbl_map, data_map, cmod, fast_ra_p, sst0):
    n_air_fns = xa_list_len(funcs)
    if ((n_air_fns >= 48) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_air_preintern_data_loop(mod_data, cmod)
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = 8
        id0 = xa_cmod_xcmid(cmodp)
        tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, fast_ra_p, None)
        res_vec = pmap_vec(xa_air_par_compile_chunk, tasks)
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        return xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True)
    else:
        return xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst0)

# Compile one native runtime routine on the live path, retaining any module data it emits.
def xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod, target):
    afn = xa_air_rt_lower_routine_sigs(form, target_s, sigs)
    res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        mod,
        None,
        al_bool((not (xa_cmod_sandbox_p(mod) is None))),
        target
    )
    if al_truthy(xa_air_err_p(res)):
        raise RuntimeError(tail(res))
    else:
        payload = tail(res)
        new_mod = nth(1, payload)
        ir = head(payload)
        opt = (
            xa_peephole_for_mod(ir, new_mod)
            if al_truthy(xa_cmod_sandbox_p(new_mod))
            else xa_peephole_o2(ir)
        )
        return [opt, xa_par_reset_code(new_mod), afn]

# Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
# has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
# boundary, so a single template layout reproduces the live bytes at any chunk position.
def xa_air_par_rt_lower_compile_loop(rforms, target_s, sigs, bclo_tbl, fn_lbl_map, data_map, mod, sst, sdefs, target, bacc, tmpl):
    if (rforms is None):
        return [mod, sst, sdefs, reverse(bacc)]
    else:
        form = head(rforms)
        start = xa_air_m4b_tmpl_find(tmpl, xa_air_rt_routine_name(form), mod)
        if (start is None):
            res = xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod, target)
            opt = head(res)
            sst1 = (xa_air_m4b_tmpl_align(sst) if al_truthy(xa_air_m4b_tmpl_align_p(opt)) else sst)
            nsst = xa_stream_add_fn_ir(opt, 0, sst1)
            nsdefs = xa_par_collect_str_defs(opt, nth(1, nsst), sdefs)
            nbacc = (bacc if (bclo_tbl is None) else cons(xa_air_rt_fn_bclo_list(nth(2, res), bclo_tbl), bacc))
            return xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, nth(1, res), nsst, nsdefs, target, nbacc, tmpl)
        else:
            res = xa_air_m4b_tmpl_link(tmpl, start, mod, sst, sdefs)
            return xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, head(res), nth(1, res), nth(2, res), target, (bacc if (bclo_tbl is None) else cons(nth(3, res), bacc)), tmpl)

# Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
# record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
def xa_air_par_rt_lower_compile_chunk(task):
    base_id = nth(0, task)
    chunk_rforms = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    sigs = nth(5, task)
    opts = nth(6, task)
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_rt_lower_compile_loop(chunk_rforms, nth(0, opts), sigs, nth(1, opts), fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target, None, nth(2, opts))
    mf = nth(0, res)
    csst = nth(1, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        nth(3, res)
    ]

# Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
def xa_air_rr_unchunk_loop(cvecs, j, n, nworkers, acc):
    if (j >= n):
        return reverse(acc)
    else:
        return xa_air_rr_unchunk_loop(cvecs, al_wrap((j + 1)), n, nworkers, cons(al_at(al_at(cvecs, (j % nworkers)), al_div(j, nworkers)), acc))

# Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
def xa_air_rr_chunk_vecs_loop(res_vec, idx, acc):
    if (idx >= al_len(res_vec)):
        return xa_air_list_to_vec(reverse(acc))
    else:
        return xa_air_rr_chunk_vecs_loop(res_vec, al_wrap((idx + 1)), cons(xa_air_list_to_vec(nth(11, al_at(res_vec, idx))), acc))

# Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
# but with lowering fused into the parallel workers instead of serialized on the main thread.
# Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
def xa_air_par_lower_compile_rt(rforms, target_s, sigs, bclo_tbl, mod_data, fn_lbl_map, data_map, cmod, sst0):
    n = xa_list_len(rforms)
    if ((n >= 48) and (xa_cmod_sandbox_p(cmod) is None)):
        cmodp = xa_air_preintern_data_loop(mod_data, cmod)
        cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp))
        nworkers = 8
        id0 = xa_cmod_xcmid(cmodp)
        tmpl = xa_air_m4b_tmpl_index(xa_air_m4b_tmpl_text())
        tasks = xa_air_split_chunks_rr(rforms, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, sigs, [target_s, bclo_tbl, tmpl])
        res_vec = pmap_vec(xa_air_par_rt_lower_compile_chunk, tasks)
        pos0 = head(sst0)
        pad0 = xa_align16_pad(pos0)
        pos0a = al_wrap((pos0 + pad0))
        acc0a = xa_push_nops(pad0, nth(2, sst0))
        mpr = xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True)
        return [
            head(mpr),
            tail(mpr),
            (
                None
                if (bclo_tbl is None)
                else xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(res_vec, 0, None), 0, n, nworkers, None)
            )
        ]
    else:
        fns = xa_air_rt_lower_routines(rforms, target_s, sigs)
        cpr = xa_air_compile_fns_loop(fns, fn_lbl_map, data_map, cmod, None, sst0)
        return [
            head(cpr),
            tail(cpr),
            (None if (bclo_tbl is None) else xa_air_rt_fns_bclo_lists(fns, bclo_tbl, None))
        ]

# Compile the AIR ELF `xa_init_program` routine initializing symbols, bignums, quotes, pure/sandbox hooks, and calling `top-fn`.
def xa_air_compile_init_program(cmod, top_fn, sst):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0)
    ctx2 = head(rq)
    qmod1 = tail(rq)
    quocode = reverse(xa_cmod_xcmcode(qmod1))
    smod0 = xa_cmod_upd(qmod1, _code, None)
    smod1 = xa_init_syms_loop(reverse(xa_cmod_xcmsymord(smod0)), smod0)
    smod2 = xa_init_bigs_loop(reverse(xa_cmod_xcmbigord(smod1)), smod1)
    symbigcode = reverse(xa_cmod_xcmcode(smod2))
    nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    buf = xa_asm(None, label("xa_init_program"))
    buf_2 = xa_emit_sandbox_stackchk(smod2, nslots, buf)
    buf_3 = xa_rt_pro_with(nslots, 0, buf_2)
    buf_4 = xa_emit_sb_sort_hook(smod2, xa_emit_pure_flag("xa_init_program", 4194304, smod2, buf_3))
    buf_5 = xa_rev_prepend(symbigcode, buf_4)
    buf_6 = xa_rev_prepend(quocode, buf_5)
    allowskip = al_bool((xa_cmod_sandbox_p(smod2) is None))
    buf_7 = (xa_asm(buf_6, call("rt_freeze_const_globals")) if al_truthy(allowskip) else buf_6)
    topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
    tpr = xa_emit_init_topcode(topcode, allowskip, smod2, buf_7)
    smod2b = tail(tpr)
    buf_8 = xa_rt_epi_onto(head(tpr))
    opt = xa_peephole_for_mod(reverse(buf_8), smod2b)
    sst2 = xa_stream_add_ir(opt, 4194304, sst)
    smod3 = xa_cmod_upd(smod2b, _code, None)
    return cons(smod3, sst2)

# Build a signature-only function header map (checking for duplicate names) for parallel per-function AIR verification.
def xa_air_build_fn_hdr_map_loop(fns, fm, errs):
    if (fns is None):
        return cons(fm, errs)
    else:
        f = head(fns)
        nm = xa_air_fn_name(f)
        stub = xa_air_mk_fn(
            nm,
            xa_air_fn_params(f),
            xa_air_fn_rets(f),
            xa_air_fn_effects(f),
            xa_air_fn_caps(f),
            [],
            {},
            {},
            {},
            xa_air_fn_attrs(f)
        )
        if (not (xa_sb_get(nm, fm) is None)):
            return xa_air_build_fn_hdr_map_loop(tail(fns), fm, cons(("Duplicate AIR function: " + nm), errs))
        else:
            return xa_air_build_fn_hdr_map_loop(tail(fns), xa_sb_put(nm, stub, fm), errs)

# Concatenate a vector of worker-produced function lists back into a single flat list in chunk order.
def xa_air_par_flatten_vec(v, idx, acc_rev):
    if (idx >= al_len(v)):
        return reverse(acc_rev)
    else:
        return xa_air_par_flatten_vec(v, al_wrap((idx + 1)), xa_rev_prepend(al_at(v, idx), acc_rev))

# Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
def xa_air_par_vhl_list(fns, data_kinds, vctx, acc):
    if (fns is None):
        return reverse(acc)
    else:
        afn1 = xa_air_opt_h_fn(head(fns))
        _vr1 = (
            None
            if (vctx is None)
            else (
                lambda vr:
                    (raise_err(xa_air_drv_join_errs(nth(1, vr), "")) if (head(vr) is None) else None)
            )(xa_air_v_verify_fn_opts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), None))
        )
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        return xa_air_par_vhl_list(tail(fns), data_kinds, vctx, cons(afn3, acc))

# Parallel worker entrypoint running H-opt -> verify -> H2L -> L-opt on one slice of AIR functions.
def xa_air_par_vhl_chunk(task):
    fns = nth(1, task)
    data_kinds = nth(2, task)
    vctx = nth(3, task)
    return xa_air_par_vhl_list(fns, data_kinds, vctx, None)

# Worker inner loop verifying AIR-L functions (when `vctx` is set) and compiling them to x86-64 IR/bytes.
def xa_air_par_opt_compile_chunk_loop(funcs, fn_lbl_map, data_map, vctx, mod, fast_ra_p, sst, sdefs, target):
    if (funcs is None):
        return [mod, sst, sdefs]
    else:
        afn = head(funcs)
        _vr = (
            None
            if (vctx is None)
            else (
                lambda vr:
                    (raise_err(xa_air_drv_join_errs(nth(1, vr), "")) if (head(vr) is None) else None)
            )(xa_air_v_verify_fn_opts(afn, nth(0, vctx), nth(1, vctx), nth(2, vctx), None))
        )
        res = xa_be_x64_compile_fn_with_tgt(afn, fn_lbl_map, data_map, mod, fast_ra_p, None, target)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt = (
                xa_peephole_for_mod(ir_list, new_mod)
                if al_truthy(xa_cmod_sandbox_p(new_mod))
                else xa_peephole_o2(ir_list)
            )
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_par_opt_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, vctx, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target)

# Parallel worker entrypoint combining optional AIR-L verification with x86-64 backend compilation into a packed chunk.
def xa_air_par_opt_compile_chunk(task):
    base_id = nth(0, task)
    chunk_funcs = nth(1, task)
    mod1b = nth(2, task)
    fn_lbl_map = nth(3, task)
    data_map = nth(4, task)
    vctx = nth(5, task)
    fast_ra_p = nth(6, task)
    m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    )
    target = xa_air_ra_target_x64()
    res = xa_air_par_opt_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, vctx, m0, fast_ra_p, xa_stream_new(0, None), None, target)
    mf = head(res)
    csst = nth(1, res)
    sdefs = nth(2, res)
    cpos0 = head(csst)
    cpad = xa_align16_pad(cpos0)
    cpos = al_wrap((cpos0 + cpad))
    cacc = xa_push_nops(cpad, nth(2, csst))
    packed = xa_par_pack_cacc(cacc, 0, None, None)
    return [
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]

# Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
def xa_air_split_chunks_loop(items, k, nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        ck = (q + (1 if (k < r) else 0))
        pr = xa_take_drop(items, ck, None)
        task = [(id0 + ((k + 1) * id_step)), head(pr), a1, a2, a3, a4, a5]
        return xa_air_split_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))

# Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
def xa_air_par_lower_chunk(task):
    base_did = nth(0, task)
    chunk_defs = nth(1, task)
    fn_sigs = nth(2, task)
    top_fn = nth(3, task)
    pure_clo_p = nth(4, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, pure_clo_p, None, None, top_fn)
    return xa_air_l_lower_defs_loop(chunk_defs, st0a, None)

# Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
def xa_air_merge_lower_chunks(res_vec, idx, facc_rev, dacc_rev):
    if (idx >= al_len(res_vec)):
        return cons(reverse(facc_rev), reverse(dacc_rev))
    else:
        cr = al_at(res_vec, idx)
        if al_truthy(xa_air_err_p(cr)):
            raise RuntimeError(tail(cr))
        else:
            payload = tail(cr)
            return xa_air_merge_lower_chunks(res_vec, al_wrap((idx + 1)), xa_rev_prepend(head(payload), facc_rev), xa_rev_prepend(tail(payload), dacc_rev))

# Scan top-level forms and lower definitions in 8-way parallel into AIR-H, optionally running cross-function effect fixpoint.
def xa_air_par_lower_mod_opts(rforms, top_fn, fix_eff_p):
    sr = xa_air_l_scan_top_loop(rforms, {}, None, None, top_fn)
    if al_truthy(xa_air_err_p(sr)):
        raise RuntimeError(tail(sr))
    else:
        fn_sigs = nth(0, tail(sr))
        defs = nth(1, tail(sr))
        n_defs = xa_list_len(defs)
        nworkers = 8
        qd = al_div(n_defs, nworkers)
        rd = (n_defs % nworkers)
        tasks = xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, None, None, None, None)
        res_vec = pmap_vec(xa_air_par_lower_chunk, tasks)
        mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None)
        return cons((xa_air_l_fix_effects(head(mpr)) if al_truthy(fix_eff_p) else head(mpr)), tail(mpr))

# Scan a compiled module (`cmod0`) directly and lower definitions in 8-way parallel into AIR-H with optional effect fixpoint.
def xa_air_par_lower_cmod_opts(cmod0, top_fn, fix_eff_p):
    sr = xa_air_l_scan_cmod(cmod0, top_fn, None)
    if al_truthy(xa_air_err_p(sr)):
        raise RuntimeError(tail(sr))
    else:
        fn_sigs = nth(0, tail(sr))
        defs = nth(1, tail(sr))
        pure_clo_p = xa_air_l_cmod_pure_clo_p(cmod0, True)
        n_defs = xa_list_len(defs)
        nworkers = 8
        qd = al_div(n_defs, nworkers)
        rd = (n_defs % nworkers)
        tasks = xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, pure_clo_p, None, None, None)
        res_vec = pmap_vec(xa_air_par_lower_chunk, tasks)
        mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None)
        return cons((xa_air_l_fix_effects(head(mpr)) if al_truthy(fix_eff_p) else head(mpr)), tail(mpr))

# Parallel AIR-H module lowering wrapper with cross-function effect fixpoint enabled.
def xa_air_par_lower_mod(rforms, top_fn):
    return xa_air_par_lower_mod_opts(rforms, top_fn, True)

# Partition definitions into 8 fused worker tasks carrying disjoint code IDs and data-label ID ranges.
def xa_air_rr_build_fused_loop(bmap, k, nworkers, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, acc):
    if (k >= nworkers):
        return xa_air_list_to_vec(reverse(acc))
    else:
        task = [
            k,
            (id0 + ((k + 1) * 10000000)),
            ((k + 1) * 1000000),
            reverse(xa_sb_get_val(k, bmap)),
            cmodp,
            fn_sigs,
            fn_lbl_map0,
            top_fn,
            prof
        ]
        return xa_air_rr_build_fused_loop(bmap, al_wrap((k + 1)), nworkers, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, cons(task, acc))

# Partition definitions round-robin into fused parallel worker tasks with disjoint ID ranges.
def xa_air_split_fused_chunks_loop(items, k, nworkers, q, r, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, acc):
    bmap = xa_air_rr_deal_loop(items, 0, nworkers, {})
    return xa_air_rr_build_fused_loop(bmap, 0, nworkers, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, None)

# Inner loop of a fused worker: H-opt -> H2L -> L-opt -> optional prof-fid -> x86-64 codegen -> peephole -> stream.
def xa_air_par_fused_chunk_loop(hfuncs, data_kinds, funs, top_fn, prof, fn_lbl_map, data_map, mod, sst, sdefs, target):
    if (hfuncs is None):
        return [mod, sst, sdefs]
    else:
        afn1 = xa_air_opt_h_fn(head(hfuncs))
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        afn4 = (afn3 if (prof is None) else xa_air_attach_prof_fid_one(afn3, funs, top_fn))
        res = xa_be_x64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod, None, None, target)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt = (
                xa_peephole_for_mod(ir_list, new_mod)
                if al_truthy(xa_cmod_sandbox_p(new_mod))
                else xa_peephole_o2(ir_list)
            )
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_par_fused_chunk_loop(tail(hfuncs), data_kinds, funs, top_fn, prof, fn_lbl_map, data_map, xa_par_reset_code(new_mod), nsst, nsdefs, target)

# Fused 8-way worker performing lowering, lifted-lambda registration, H/L optimization, and x86-64 codegen in one pass.
def xa_air_par_fused_chunk(task):
    k = nth(0, task)
    base_id = nth(1, task)
    base_did = nth(2, task)
    chunk_defs = nth(3, task)
    cmodp = nth(4, task)
    fn_sigs = nth(5, task)
    fn_lbl_map0 = nth(6, task)
    top_fn = nth(7, task)
    prof = nth(8, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, xa_air_l_cmod_pure_clo_p(cmodp, True), None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_map = xa_air_build_data_map_loop(chunk_data, {})
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        objpfx = xa_cat3("_c", str(k), "_")
        fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs, fn_lbl_map0, objpfx, 0)
        m0a = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            None
        )
        m0 = xa_cmod_upd(
            m0a,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        )
        target = xa_air_ra_target_x64()
        res = xa_air_par_fused_chunk_loop(hfuncs, data_kinds, xa_cmod_xcmfuns(m0), top_fn, prof, fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target)
        mf = head(res)
        csst = nth(1, res)
        sdefs = nth(2, res)
        cpos0 = head(csst)
        cpad = xa_align16_pad(cpos0)
        cpos = al_wrap((cpos0 + cpad))
        cacc = xa_push_nops(cpad, nth(2, csst))
        packed = xa_par_pack_cacc(cacc, 0, None, None)
        return [
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            xa_cmod_xcmquos(mf),
            xa_cmod_xcmdata(mf)
        ]

# Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
def xa_air_top_fn_p(fname, top_fn, funs):
    return (
        True
        if al_equal(fname, top_fn)
        else (
            (
                lambda pfx:
                    (
                        lambda pl:
                            (al_bool((al_len(fname) >= pl)) and al_equal(al_sub(fname, 0, pl), pfx))
                    )(al_len(pfx))
            )(("__air_lam_" + (top_fn + "_")))
            if (xa_sb_get(fname, funs) is None)
            else None
        )
    )

# Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
def xa_air_split_top_fn(funcs, top_fn, funs, non_acc, top_acc):
    if (funcs is None):
        return cons(reverse(non_acc), reverse(top_acc))
    else:
        afn = head(funcs)
        if al_truthy(xa_air_top_fn_p(xa_air_fn_name(afn), top_fn, funs)):
            return xa_air_split_top_fn(tail(funcs), top_fn, funs, non_acc, cons(afn, top_acc))
        else:
            return xa_air_split_top_fn(tail(funcs), top_fn, funs, cons(afn, non_acc), top_acc)

# Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
def xa_air_split_top_defs(defs, top_fn, non_acc, top_acc):
    if (defs is None):
        return cons(reverse(non_acc), reverse(top_acc))
    else:
        d = head(defs)
        if al_equal(nth(0, d), top_fn):
            return xa_air_split_top_defs(tail(defs), top_fn, non_acc, cons(d, top_acc))
        else:
            return xa_air_split_top_defs(tail(defs), top_fn, cons(d, non_acc), top_acc)

# Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
def xa_air_compile_top_irs(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, acc):
    if (funcs is None):
        return cons(cmod, reverse(acc))
    else:
        res = xa_be_x64_compile_fn_opts(
            head(funcs),
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            al_bool((not (xa_cmod_sandbox_p(cmod) is None)))
        )
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_cmod = nth(1, payload)
            return xa_air_compile_top_irs(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), fast_ra_p, cons(xa_peephole_for_mod(ir_list, new_cmod), acc))

# Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
def xa_air_stream_irs(irs, sst):
    if (irs is None):
        return sst
    else:
        return xa_air_stream_irs(tail(irs), xa_stream_add_fn_ir(head(irs), 4194304, sst))

# Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
def xa_air_merge_chunk_cmod(cres, mod):
    csyms = nth(6, cres)
    cstrs = nth(7, cres)
    cbigs = nth(8, cres)
    return xa_cmod_upd(
        mod,
        _code,
        None,
        _cold,
        xa_append_fast(nth(5, cres), xa_cmod_xcmcold(mod)),
        _id,
        (xa_cmod_xcmid(mod) + 10000000),
        _syms,
        xa_par_merge_intern_map(csyms, xa_cmod_xcmsyms(mod)),
        _symord,
        xa_append_fast(csyms, xa_cmod_xcmsymord(mod)),
        _strs,
        xa_par_merge_intern_map(cstrs, xa_cmod_xcmstrs(mod)),
        _strord,
        xa_append_fast(cstrs, xa_cmod_xcmstrord(mod)),
        _bigs,
        xa_par_merge_intern_map(cbigs, xa_cmod_xcmbigs(mod)),
        _bigord,
        xa_append_fast(cbigs, xa_cmod_xcmbigord(mod)),
        _quos,
        xa_append_fast(nth(9, cres), xa_cmod_xcmquos(mod)),
        _data,
        xa_append_fast(nth(10, cres), xa_cmod_xcmdata(mod))
    )

# Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
def xa_air_append_chunk_code(cres, vbase, sst):
    pos0 = head(sst)
    pad0 = xa_align16_pad(pos0)
    pos0a = al_wrap((pos0 + pad0))
    acc0a = xa_push_nops(pad0, nth(2, sst))
    cpos = nth(0, cres)
    plen = nth(1, cres)
    pvec = nth(2, cres)
    rels = nth(3, cres)
    sdefs = nth(4, cres)
    cvbase = al_wrap((vbase + pos0a))
    gtbl1 = xa_par_shift_defs(sdefs, cvbase, nth(1, sst))
    acc1 = (acc0a if al_num_eq(plen, 0) else cons([pvec, plen, rels, cvbase], acc0a))
    return [al_wrap((pos0a + cpos)), gtbl1, acc1]

# Full x86-64 AIR-to-ELF64 compiler choosing fused parallel, split parallel-verified, or sequential pipelines with full flags.
# !caps: (!jit !io !try)
def xa_compile_air_to_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    cmod0 = xa_air_prep_cmod(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    sb = xa_cmod_sandbox_p(cmod0)
    verify_p = (sb if al_truthy(sb) else al_bool((not (xa_cmod_caps(cmod0) is None))))
    par_lower_p = (al_bool((sb is None)) and al_bool((n_f0 >= 160)))
    pfx = xa_rt_stream_prefix()
    sst0 = head(pfx)
    rtdata = tail(pfx)
    fast_ra_p = sb
    fpr = (
        (
            lambda sr:
                (
                    raise_err(tail(sr))
                    if al_truthy(xa_air_err_p(sr))
                    else (
                        lambda fn_sigs:
                            (
                                lambda d_sp:
                                    (
                                        lambda defs:
                                            (
                                                lambda top_defs:
                                                    (
                                                        lambda n_defs:
                                                            (
                                                                lambda nworkers:
                                                                    (
                                                                        lambda qd:
                                                                            (
                                                                                lambda rd:
                                                                                    (
                                                                                        lambda cmodp:
                                                                                            (
                                                                                                lambda cmodw:
                                                                                                    (
                                                                                                        lambda id0:
                                                                                                            (
                                                                                                                lambda tasks:
                                                                                                                    (
                                                                                                                        lambda res_vec:
                                                                                                                            (
                                                                                                                                lambda top_cres:
                                                                                                                                    (
                                                                                                                                        lambda pos0:
                                                                                                                                            (
                                                                                                                                                lambda pad0:
                                                                                                                                                    (
                                                                                                                                                        lambda pos0a:
                                                                                                                                                            (
                                                                                                                                                                lambda acc0a:
                                                                                                                                                                    (
                                                                                                                                                                        lambda mpr:
                                                                                                                                                                            (
                                                                                                                                                                                lambda cm1:
                                                                                                                                                                                    [cm1, tail(mpr), (None if (top_cres is None) else sym("chunk")), top_cres]
                                                                                                                                                                            )((head(mpr) if (top_cres is None) else xa_air_merge_chunk_cmod(top_cres, head(mpr))))
                                                                                                                                                                    )(xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True))
                                                                                                                                                            )(xa_push_nops(pad0, nth(2, sst0)))
                                                                                                                                                    )(al_wrap((pos0 + pad0)))
                                                                                                                                            )(xa_align16_pad(pos0))
                                                                                                                                    )(head(sst0))
                                                                                                                            )((
                                                                                                                                    None
                                                                                                                                    if (top_defs is None)
                                                                                                                                    else xa_air_par_fused_chunk([
                                                                                                                                        nworkers,
                                                                                                                                        (id0 + ((nworkers + 1) * 10000000)),
                                                                                                                                        ((nworkers + 1) * 1000000),
                                                                                                                                        top_defs,
                                                                                                                                        cmodw,
                                                                                                                                        fn_sigs,
                                                                                                                                        fn_lbl_map0,
                                                                                                                                        top_fn,
                                                                                                                                        prof
                                                                                                                                    ])
                                                                                                                                ))
                                                                                                                    )(pmap_vec(xa_air_par_fused_chunk, tasks))
                                                                                                            )(xa_air_split_fused_chunks_loop(defs, 0, nworkers, qd, rd, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, prof, None))
                                                                                                    )(xa_cmod_xcmid(cmodp))
                                                                                            )(xa_air_strip_cmod_worker(cmodp, prof))
                                                                                    )(xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0)))
                                                                            )((n_defs % nworkers))
                                                                    )(al_div(n_defs, nworkers))
                                                            )(8)
                                                    )(xa_list_len(defs))
                                            )(tail(d_sp))
                                    )(head(d_sp))
                            )(xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None))
                    )(nth(0, tail(sr)))
                )
        )(xa_air_l_scan_cmod(cmod0, top_fn, None))
        if (al_truthy(par_lower_p) and (verify_p is None))
        else (
            lambda lres:
                (
                    lambda hmod:
                        (
                            lambda hfuncs0:
                                (
                                    lambda mod_data:
                                        (
                                            lambda n_air_fns:
                                                (
                                                    lambda fn_lbl_map:
                                                        (
                                                            lambda cmod0b:
                                                                (
                                                                    lambda data_map:
                                                                        (
                                                                            (
                                                                                lambda mod_attrs:
                                                                                    (
                                                                                        lambda v_data_map:
                                                                                            (
                                                                                                lambda data_kinds:
                                                                                                    (
                                                                                                        lambda vctx_h:
                                                                                                            (
                                                                                                                lambda nworkers:
                                                                                                                    (
                                                                                                                        lambda q:
                                                                                                                            (
                                                                                                                                lambda r:
                                                                                                                                    (
                                                                                                                                        lambda t_vhl:
                                                                                                                                            (
                                                                                                                                                lambda lfuncs0:
                                                                                                                                                    (
                                                                                                                                                        lambda lfuncs:
                                                                                                                                                            (
                                                                                                                                                                lambda f_sp:
                                                                                                                                                                    (
                                                                                                                                                                        lambda vctx:
                                                                                                                                                                            (
                                                                                                                                                                                lambda cmodp:
                                                                                                                                                                                    (
                                                                                                                                                                                        lambda cmodw:
                                                                                                                                                                                            (
                                                                                                                                                                                                lambda id0:
                                                                                                                                                                                                    (
                                                                                                                                                                                                        lambda n_main:
                                                                                                                                                                                                            (
                                                                                                                                                                                                                lambda qm:
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        lambda rm:
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                lambda tasks:
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        lambda res_vec:
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                lambda top_cres:
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        lambda pos0:
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                lambda pad0:
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        lambda pos0a:
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                lambda acc0a:
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        lambda mpr:
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                lambda cm1:
                                                                                                                                                                                                                                                                                                    [cm1, tail(mpr), (None if (top_cres is None) else sym("chunk")), top_cres]
                                                                                                                                                                                                                                                                                            )((head(mpr) if (top_cres is None) else xa_air_merge_chunk_cmod(top_cres, head(mpr))))
                                                                                                                                                                                                                                                                                    )(xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), True))
                                                                                                                                                                                                                                                                            )(xa_push_nops(pad0, nth(2, sst0)))
                                                                                                                                                                                                                                                                    )(al_wrap((pos0 + pad0)))
                                                                                                                                                                                                                                                            )(xa_align16_pad(pos0))
                                                                                                                                                                                                                                                    )(head(sst0))
                                                                                                                                                                                                                                            )((
                                                                                                                                                                                                                                                    None
                                                                                                                                                                                                                                                    if (tail(f_sp) is None)
                                                                                                                                                                                                                                                    else xa_air_par_opt_compile_chunk([(id0 + ((nworkers + 1) * 10000000)), tail(f_sp), cmodw, fn_lbl_map, data_map, vctx, fast_ra_p])
                                                                                                                                                                                                                                                ))
                                                                                                                                                                                                                                    )(pmap_vec(xa_air_par_opt_compile_chunk, tasks))
                                                                                                                                                                                                                            )(xa_air_split_chunks_loop(head(f_sp), 0, nworkers, qm, rm, id0, 10000000, cmodw, fn_lbl_map, data_map, vctx, fast_ra_p, None))
                                                                                                                                                                                                                    )((n_main % nworkers))
                                                                                                                                                                                                            )(al_div(n_main, nworkers))
                                                                                                                                                                                                    )(xa_list_len(head(f_sp)))
                                                                                                                                                                                            )(xa_cmod_xcmid(cmodp))
                                                                                                                                                                                    )(xa_air_strip_cmod_worker(cmodp, prof))
                                                                                                                                                                            )(xa_air_preintern_data_loop(mod_data, cmod0b))
                                                                                                                                                                    )((
                                                                                                                                                                            (
                                                                                                                                                                                lambda lfm_res:
                                                                                                                                                                                    (
                                                                                                                                                                                        [mod_attrs, head(lfm_res), v_data_map]
                                                                                                                                                                                        if (tail(lfm_res) is None)
                                                                                                                                                                                        else raise_err(xa_air_drv_join_errs(reverse(tail(lfm_res)), ""))
                                                                                                                                                                                    )
                                                                                                                                                                            )(xa_air_build_fn_hdr_map_loop(lfuncs, {}, None))
                                                                                                                                                                            if al_truthy(verify_p)
                                                                                                                                                                            else None
                                                                                                                                                                        ))
                                                                                                                                                            )(xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None))
                                                                                                                                                    )((
                                                                                                                                                            lfuncs0
                                                                                                                                                            if (prof is None)
                                                                                                                                                            else xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, None)
                                                                                                                                                        ))
                                                                                                                                            )((
                                                                                                                                                    lambda lf0:
                                                                                                                                                        (xa_air_l_fix_effects(lf0) if al_truthy(verify_p) else lf0)
                                                                                                                                                )(xa_air_par_flatten_vec(pmap_vec(xa_air_par_vhl_chunk, t_vhl), 0, None)))
                                                                                                                                    )(xa_air_split_chunks_loop(hfuncs0, 0, nworkers, q, r, 0, 1, data_kinds, vctx_h, None, None, None, None))
                                                                                                                            )((n_air_fns % nworkers))
                                                                                                                    )(al_div(n_air_fns, nworkers))
                                                                                                            )(8)
                                                                                                    )((
                                                                                                            (
                                                                                                                lambda fm_res:
                                                                                                                    (
                                                                                                                        [mod_attrs, head(fm_res), v_data_map]
                                                                                                                        if (tail(fm_res) is None)
                                                                                                                        else raise_err(xa_air_drv_join_errs(reverse(tail(fm_res)), ""))
                                                                                                                    )
                                                                                                            )(xa_air_build_fn_hdr_map_loop(hfuncs0, {}, None))
                                                                                                            if al_truthy(verify_p)
                                                                                                            else None
                                                                                                        ))
                                                                                            )(xa_air_h2l_build_data_kinds(mod_data, {}))
                                                                                    )((
                                                                                            (
                                                                                                lambda dm_res:
                                                                                                    (
                                                                                                        head(dm_res)
                                                                                                        if (tail(dm_res) is None)
                                                                                                        else raise_err(xa_air_drv_join_errs(reverse(tail(dm_res)), ""))
                                                                                                    )
                                                                                            )(xa_air_v_build_data_map(mod_data, {}, None))
                                                                                            if al_truthy(verify_p)
                                                                                            else None
                                                                                        ))
                                                                            )((["target-independent"] if al_truthy(verify_p) else None))
                                                                            if ((sb is None) and (al_truthy(par_lower_p) or (n_air_fns >= 160)))
                                                                            else (
                                                                                lambda no_inl:
                                                                                    (
                                                                                        lambda lmod:
                                                                                            (
                                                                                                lambda lfuncs0:
                                                                                                    (
                                                                                                        lambda lfuncs:
                                                                                                            (
                                                                                                                lambda f_sp:
                                                                                                                    (
                                                                                                                        lambda mpr:
                                                                                                                            (
                                                                                                                                lambda tpr:
                                                                                                                                    [head(tpr), tail(mpr), (None if (tail(tpr) is None) else sym("irs")), tail(tpr)]
                                                                                                                            )(xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, head(mpr), fast_ra_p, None))
                                                                                                                    )(xa_air_compile_fns_loop(head(f_sp), fn_lbl_map, data_map, cmod0b, fast_ra_p, sst0))
                                                                                                            )(xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None))
                                                                                                    )((
                                                                                                            lfuncs0
                                                                                                            if (prof is None)
                                                                                                            else xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, None)
                                                                                                        ))
                                                                                            )(xa_air_mod_funcs(lmod))
                                                                                    )((
                                                                                            xa_air_opt_verify_hmod_opts(sb, hmod, no_inl)
                                                                                            if al_truthy(verify_p)
                                                                                            else xa_air_opt_compile_hmod_opts(None, hmod, no_inl)
                                                                                        ))
                                                                            )(al_bool((not (prof is None))))
                                                                        )
                                                                )(xa_air_build_data_map_loop(mod_data, {}))
                                                        )(xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0))
                                                )(xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0))
                                        )(xa_list_len(hfuncs0))
                                )(nth(2, lres))
                        )(nth(1, lres))
                )(nth(0, lres))
        )((
                (lambda pr: [None, head(pr), tail(pr)])(xa_air_par_lower_cmod_opts(cmod0, top_fn, verify_p))
                if al_truthy(par_lower_p)
                else (
                    lambda lr:
                        (
                            raise_err(tail(lr))
                            if al_truthy(xa_air_err_p(lr))
                            else (lambda hm: [hm, xa_air_mod_funcs(hm), xa_air_mod_data(hm)])(tail(lr))
                        )
                )(xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None]))
            ))
    )
    cmod1 = xa_cmod_upd(nth(0, fpr), _code, None)
    sst1 = nth(1, fpr)
    top_kind = nth(2, fpr)
    top_val = nth(3, fpr)
    hmod_ir = xa_emit_stdlib_hooks_in(cmod1)
    hpr = xa_stream_flush_mod(hmod_ir, 4194304, sst1)
    ipr = xa_air_compile_init_program(head(hpr), top_fn, tail(hpr))
    modf = head(ipr)
    sst_init = tail(ipr)
    sstf = (xa_air_append_chunk_code(top_val, 4194304, sst_init) if al_eq(top_kind, sym("chunk")) else (xa_air_stream_irs(top_val, sst_init) if al_eq(top_kind, sym("irs")) else sst_init))
    udata = xa_build_user_data(modf)
    return xa_stream_finish_elf(sstf, rtdata, udata, 180224)

# x86-64 AIR-to-ELF64 entrypoint with caps, shaking, purity, `-O2`, contracts, and `--trace` (profiling off).
# !caps: (!jit !io !try)
def xa_compile_air_to_elf_full(forms, caps_str, shk, pure, o2, contracts, trace_fn):
    return xa_compile_air_to_elf_full_prof(forms, caps_str, shk, None, pure, o2, contracts, trace_fn)

# Default x86-64 AIR-to-ELF64 packed-binary entrypoint (`--caps all`, pure, `-O1`).
# !caps: (!jit !io !try)
def xa_compile_air_to_elf_packed(forms):
    return xa_compile_air_to_elf_full(forms, "all", None, True, None, None, None)

# Emit minimal static runtime `.data` symbols (`rt_str_empty`, `rt_val_empty_str`, `rt_val_t`) for M4a ELF binaries.
def xa_air_m4a_rt_data():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (lambda __th_14: xa_asm_m4a_tail(__th_14))(xa_rt_data_q("m4a_opt_profjson", 0, __th_13))
                                                                                                        )(xa_rt_data_q("m4a_opt_profile", 0, __th_12))
                                                                                                )(xa_rt_data_q("m4a_opt_call_cstr", 0, __th_11))
                                                                                        )(xa_rt_data_q("rt_cli_envp", 0, __th_10))
                                                                                )(xa_air_m4b_data_tstr("m4a_msg_bad_cli", "Invalid CLI option\n", __th_9))
                                                                        )(xa_air_m4b_data_tstr("m4a_msg_bad_call", "Unknown exported function", __th_8))
                                                                )(xa_air_m4b_data_tstr("m4a_msg_nl", "\n", __th_7))
                                                        )(xa_rt_data_cstr("m4a_fl_profjson", "--profile-json", __th_6))
                                                )(xa_rt_data_cstr("m4a_fl_profile", "--profile", __th_5))
                                        )(xa_rt_data_cstr("m4a_fl_call", "--call", __th_4))
                                )(xa_rt_data_cstr("m4a_fl_gcs", "-s", __th_3))
                        )(xa_rt_data_cstr("m4a_fl_gcsize", "--gc-size", __th_2))
                )(xa_rt_data_cstr("m4a_fl_dashdash", "--", __th_1))
        )(xa_asm(None, align8(), label("m4a_str_t_raw"), ascii("t"), zero_bytes(7)))
    )

# Append the M4a static GC-root region (`rt_str_empty`, `rt_val_empty_str`, `m4a_static_roots_start`, `rt_val_t`).
def xa_asm_m4a_tail(acc):
    return xa_asm(
        acc,
        align8(),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("rt_val_empty_str"),
        quad_data(7),
        label("m4a_static_roots_start"),
        label("rt_val_t"),
        quad_data(7)
    )

# Emit the minimal M4a `_start` bootstrap (parsing `-s`/`--gc-size`, mmap TC+nursery, init, exit) and `rt_gc_entry`.
def xa_air_m4a_trampoline_ir():
    return reverse(
        xa_asm(
            None,
            label("_start"),
            mov_rm(14, 4, 0),
            lea_rm(15, 4, 8),
            mov_rr(2, 14),
            add_ri(2, 1),
            shl_ri(2, 3),
            add_rr(2, 15),
            mov_ripr("rt_cli_envp", 2),
            and_ri(4, -16),
            mov_ri(3, 4194304),
            mov_ri(8, 1),
            label(".Lm4a_arg_lp"),
            cmp_rr(8, 14),
            jcc("ge", ".Lm4a_arg_dn"),
            mov_rx64(9, 15, 8),
            cmp_ri(9, 0),
            jcc("e", ".Lm4a_arg_dn"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_dashdash"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("ne", ".Lm4a_arg_dn"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_profile"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_pj"),
            mov_ri(0, 1),
            mov_ripr("m4a_opt_profile", 0),
            jmp(".Lm4a_arg_nx"),
            label(".Lm4a_arg_pj"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_profjson"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_cl"),
            mov_ri(0, 1),
            mov_ripr("m4a_opt_profile", 0),
            mov_ripr("m4a_opt_profjson", 0),
            jmp(".Lm4a_arg_nx"),
            label(".Lm4a_arg_cl"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_call"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_gc"),
            add_ri(8, 1),
            cmp_rr(8, 14),
            jcc("ge", ".Lm4a_bad_cli"),
            mov_rx64(0, 15, 8),
            mov_ripr("m4a_opt_call_cstr", 0),
            jmp(".Lm4a_arg_nx"),
            label(".Lm4a_arg_gc"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_gcsize"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("ne", ".Lm4a_arg_sz"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_gcs"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_nx"),
            label(".Lm4a_arg_sz"),
            add_ri(8, 1),
            cmp_rr(8, 14),
            jcc("ge", ".Lm4a_bad_cli"),
            mov_rx64(9, 15, 8),
            cmp_ri(9, 0),
            jcc("e", ".Lm4a_arg_dn"),
            mov_ri(0, 0),
            mov_ri(1, 0),
            label(".Lm4a_num_lp"),
            movzx_rx8(2, 9, 1),
            sub_ri(2, 48),
            cmp_ri(2, 0),
            jcc("l", ".Lm4a_num_dn"),
            cmp_ri(2, 9),
            jcc("g", ".Lm4a_num_dn"),
            imul_rri(0, 0, 10),
            add_rr(0, 2),
            cmp_ri(0, 1073741824),
            jcc("le", ".Lm4a_num_nx"),
            mov_ri(0, 1073741824),
            label(".Lm4a_num_nx"),
            add_ri(1, 1),
            jmp(".Lm4a_num_lp"),
            label(".Lm4a_num_dn"),
            cmp_ri(1, 0),
            jcc("e", ".Lm4a_arg_nx"),
            cmp_ri(0, 65536),
            jcc("ae", ".Lm4a_num_ok"),
            mov_ri(0, 65536),
            label(".Lm4a_num_ok"),
            add_ri(0, 4095),
            and_ri(0, -4096),
            mov_rr(3, 0),
            label(".Lm4a_arg_nx"),
            add_ri(8, 1),
            jmp(".Lm4a_arg_lp"),
            label(".Lm4a_arg_dn"),
            mov_ri(7, 0),
            mov_ri(6, 131072),
            mov_ri(2, 3),
            mov_ri(10, 34),
            mov_ri(8, -1),
            mov_ri(9, 0),
            mov_ri(0, 9),
            syscall(),
            cmp_ri(0, 0),
            jcc("le", ".Lm4a_oom"),
            mov_rr(14, 0),
            mov_ri(7, 4097),
            mov_rr(6, 14),
            mov_ri(0, 158),
            syscall(),
            cmp_ri(0, 0),
            jcc("l", ".Lm4a_oom"),
            mov_gsr(0, 14),
            mov_ri(7, 0),
            mov_rr(6, 3),
            mov_ri(2, 3),
            mov_ri(10, 34),
            mov_ri(8, -1),
            mov_ri(9, 0),
            mov_ri(0, 9),
            syscall(),
            cmp_ri(0, 0),
            jcc("le", ".Lm4a_oom"),
            mov_rr(2, 0),
            add_rr(2, 3),
            mov_gsr(16, 0),
            mov_gsr(24, 2),
            mov_gsr(32, 3),
            mov_rr(12, 0),
            mov_rr(13, 2),
            mov_rr(0, 4),
            sub_ri(0, 6291456),
            mov_gsr(504, 0),
            lea_rip(0, "m4a_static_roots_start"),
            mov_gsr(280, 0),
            lea_rip(0, "xa_const_globals_end"),
            mov_gsr(288, 0),
            lea_rip(0, "rt_str_empty"),
            add_ri(0, 2),
            mov_ripr("rt_val_empty_str", 0),
            mov_ri(5, 0),
            mov_ri(3, 7),
            mov_ri(14, 7),
            mov_ri(15, 7),
            call("rt_cli_env_telemetry"),
            test_ri(0, 2),
            jcc("e", ".Lm4a_env_noprof"),
            mov_ri(1, 1),
            mov_ripr("m4a_opt_profile", 1),
            mov_ripr("m4a_opt_profjson", 1),
            label(".Lm4a_env_noprof"),
            lea_rip(7, "m4a_str_t_raw"),
            mov_ri(6, 1),
            call("rt_intern_buf"),
            mov_ripr("rt_val_t", 0),
            call("xa_init_program"),
            mov_rrip(0, "m4a_opt_call_cstr"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_after_call"),
            call("m4a_run_call"),
            label(".Lm4a_after_call"),
            mov_rrip(0, "m4a_opt_profile"),
            mov_rrip(1, "m4a_opt_profjson"),
            or_rr(0, 1),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_exit0"),
            mov_rr(7, 1),
            call("rt_print_profile"),
            label(".Lm4a_exit0"),
            mov_ri(7, 0),
            mov_ri(0, 231),
            syscall(),
            label(".Lm4a_bad_cli"),
            mov_ri(7, 2),
            lea_rip(6, "m4a_msg_bad_cli"),
            add_ri(6, 16),
            mov_ri(2, 19),
            mov_ri(0, 1),
            syscall(),
            mov_ri(7, 2),
            mov_ri(0, 231),
            syscall(),
            label(".Lm4a_oom"),
            mov_ri(7, 1),
            mov_ri(0, 231),
            syscall(),
            label("m4a_cstr_eq"),
            mov_ri(2, 0),
            label(".Lm4a_ce_lp"),
            movzx_rx8(0, 7, 2),
            movzx_rx8(1, 6, 2),
            cmp_rr(0, 1),
            jcc("ne", ".Lm4a_ce_no"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_ce_yes"),
            add_ri(2, 1),
            jmp(".Lm4a_ce_lp"),
            label(".Lm4a_ce_yes"),
            mov_ri(0, 1),
            ret(),
            label(".Lm4a_ce_no"),
            mov_ri(0, 0),
            ret(),
            label("m4a_run_call"),
            push(5),
            mov_rr(5, 4),
            push_i(0),
            sub_ri(4, 8),
            lea_rip(8, "xa_exports_table"),
            label(".Lm4a_fe_lp"),
            mov_rm(7, 8, 0),
            cmp_ri(7, 0),
            jcc("e", ".Lm4a_fe_miss"),
            mov_rrip(6, "m4a_opt_call_cstr"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("ne", ".Lm4a_fe_hit"),
            add_ri(8, 24),
            jmp(".Lm4a_fe_lp"),
            label(".Lm4a_fe_miss"),
            lea_rip(7, "m4a_msg_bad_call"),
            add_ri(7, 2),
            call("rt_fatal_str"),
            label(".Lm4a_fe_hit"),
            mov_rm(0, 8, 16),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_fe_ar_ok"),
            call("rt_err_arity"),
            label(".Lm4a_fe_ar_ok"),
            mov_rm(10, 8, 8),
            mov_rm(11, 10, 8),
            add_ri(10, 4),
            call_r(11),
            mov_rr(7, 0),
            call("rt_b_format_sexp"),
            mov_ri(7, 1),
            mov_rr(6, 0),
            call("rt_write_cstr"),
            mov_ri(7, 1),
            lea_rip(6, "m4a_msg_nl"),
            add_ri(6, 2),
            call("rt_write_cstr"),
            mov_rr(4, 5),
            pop(5),
            ret(),
            label("rt_gc_entry"),
            push(5),
            mov_rr(5, 4),
            push_i(3),
            push(3),
            push(14),
            push(15),
            call("rt_gc_run"),
            pop(15),
            pop(14),
            pop(3),
            add_ri(4, 8),
            pop(5),
            ret(),
            xa_air_rt_emit_tail_guard_x64_onto
        )
    )

# Peephole-optimize and stream compiled M4a AIR core-runtime IR lists into the streaming assembler.
def xa_air_m4a_stream_rt_irs(irs, cmod, sst):
    if (irs is None):
        return cons(cmod, sst)
    else:
        opt = xa_peephole_for_mod(head(irs), cmod)
        nsst = xa_stream_add_ir(opt, 4194304, sst)
        return xa_air_m4a_stream_rt_irs(tail(irs), cmod, nsst)

# Compile `xa_init_program` for M4a standalone AIR-runtime ELF binaries with odd-slot 16-byte stack alignment.
def xa_air_m4a_compile_init_program(cmod, top_fn, sst):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0)
    ctx2 = head(rq)
    qmod1 = tail(rq)
    quocode = reverse(xa_cmod_xcmcode(qmod1))
    smod0 = xa_cmod_upd(qmod1, _code, None)
    smod1 = xa_init_syms_loop(reverse(xa_cmod_xcmsymord(smod0)), smod0)
    smod2 = xa_init_bigs_loop(reverse(xa_cmod_xcmbigord(smod1)), smod1)
    symbigcode = reverse(xa_cmod_xcmcode(smod2))
    nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
    nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
    buf = xa_asm(None, label("xa_init_program"))
    buf_2 = xa_rt_pro_with(nslots, 0, buf)
    buf_3 = xa_rev_prepend(symbigcode, buf_2)
    buf_4 = xa_rev_prepend(quocode, buf_3)
    topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
    tpr = xa_emit_init_topcode(topcode, None, smod2, buf_4)
    smod2b = tail(tpr)
    buf_5 = xa_rt_epi_onto(head(tpr))
    opt = xa_peephole_for_mod(reverse(buf_5), smod2b)
    sst2 = xa_stream_add_ir(opt, 4194304, sst)
    smod3 = xa_cmod_upd(smod2b, _code, None)
    return cons(smod3, sst2)

# True if a relocation names a runtime symbol that the minimal M4a image does not define.
def xa_air_m4a_missing_rt_label_p(lbl, tbl):
    return (
        stringp(lbl) and
        (
            al_bool((al_len(lbl) >= 3)) and
            (al_equal(al_sub(lbl, 0, 3), "rt_") and al_bool((xa_lbl_get_val(lbl, tbl) is None)))
        )
    )

# Scan the serial M4a code stream's deferred rel32/RIP-relative references.
def xa_air_m4a_missing_code_rt_p(rev_code, tbl):
    if (rev_code is None):
        return None
    else:
        chunk = head(rev_code)
        if (pairp(chunk) and al_truthy(xa_air_m4a_missing_rt_label_p(head(chunk), tbl))):
            return True
        else:
            return xa_air_m4a_missing_code_rt_p(tail(rev_code), tbl)

# Include absolute runtime relocations in static closure and export data.
def xa_air_m4a_missing_data_rt_p(data, tbl):
    if (data is None):
        return None
    else:
        ins = head(data)
        if (al_equal(head(ins), 47) and al_truthy(xa_air_m4a_missing_rt_label_p(nth(1, ins), tbl))):
            return True
        else:
            return xa_air_m4a_missing_data_rt_p(tail(data), tbl)

# Keep the historical small runtime for core-only binaries; link the shared full runtime on demand.
# Inspect emitted relocations rather than maintaining a separate list of AIR-lowering dependencies.
# !caps: (!jit !try)
def xa_air_m4a_finish_elf(sst, rtdata, udata, cmod, prof):
    rt = xa_norm_insts(rtdata)
    user = xa_norm_insts(udata)
    tbl = xa_air_m4b_collect_data_lbls(user, xa_air_m4b_collect_data_lbls(rt, nth(1, sst)))
    if (al_truthy(xa_air_m4a_missing_code_rt_p(nth(2, sst), tbl)) or
        al_truthy(xa_air_m4a_missing_data_rt_p(rt, tbl)) or
        al_truthy(xa_air_m4a_missing_data_rt_p(user, tbl))):
        return xa_compile_air_m4b_cmod_elf(cmod, prof)
    else:
        return xa_stream_finish_elf(sst, rt, user, 0)

# Compile forms into a self-contained M4a x86-64 ELF64 binary, honoring
# `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
# !caps: (!jit !io !try)
def xa_compile_air_m4a_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    cmod0 = xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, True)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
    hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    sst0 = xa_stream_new(176, None)
    sst1 = xa_stream_add_ir(xa_air_m4a_trampoline_ir(), 4194304, sst0)
    rt_mod = xa_air_rt_core_mod("x86-64")
    rt_fn_lbl_map = xa_air_rt_core_fn_lbl_map()
    rt_res = xa_be_x64_compile_mod_full_opts(rt_mod, rt_fn_lbl_map, cmod0b, None, True, None, None)
    rt_pl = (raise_err(tail(rt_res)) if al_truthy(xa_air_err_p(rt_res)) else tail(rt_res))
    rt_irs = nth(0, rt_pl)
    cmod0c = nth(1, rt_pl)
    rpr = xa_air_m4a_stream_rt_irs(rt_irs, cmod0c, sst1)
    cmod0d = head(rpr)
    sst2 = tail(rpr)
    rtdata = xa_air_m4a_rt_data()
    no_inl = (al_bool((not (prof is None))) or al_bool((not (xa_cmod_trace_fn(cmod0) is None))))
    lmod = xa_air_opt_compile_hmod_opts(None, hmod, no_inl)
    lfuncs0 = xa_air_mod_funcs(lmod)
    lfuncs = (
        lfuncs0
        if (prof is None)
        else xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0d), top_fn, None)
    )
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None)
    fpr = xa_air_compile_fns_loop(head(f_sp), fn_lbl_map, data_map, cmod0d, None, sst2)
    cmod1 = xa_cmod_upd(head(fpr), _code, None)
    sst3 = tail(fpr)
    tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None)
    ipr = xa_air_m4a_compile_init_program(head(tpr), top_fn, sst3)
    modf = head(ipr)
    sstf = xa_air_stream_irs(tail(tpr), tail(ipr))
    udata = xa_build_user_data(modf)
    return xa_air_m4a_finish_elf(sstf, rtdata, udata, cmod0, prof)

# Default-option M4a build (no profiling, contracts, or tracing).
# !caps: (!jit !io !try)
def xa_compile_air_m4a_elf_full(forms, caps_str, shk, pure, o2):
    return xa_compile_air_m4a_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)

# Compile forms into a packed shaken M4a AIR-runtime ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_m4a_elf_packed(forms):
    return xa_compile_air_m4a_elf_full(forms, "all", True, True, None)

# Compile forms into a hex-encoded M4a AIR-runtime ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_m4a_elf(forms):
    packed = xa_compile_air_m4a_elf_packed(forms)
    return xa_chunks_to_hex_loop(tail(packed), None)

# Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    return xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)

# Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_full(forms, caps_str, shk, pure, o2):
    return xa_be_a64_build_elf_from_air(forms, caps_str, shk, pure, o2)

# Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf_packed(forms):
    return xa_be_a64_compile_elf_packed(forms)

# Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
# !caps: (!jit !io !try)
def xa_compile_air_a64_to_elf(forms):
    packed = xa_compile_air_a64_to_elf_packed(forms)
    return xa_chunks_to_hex_loop(tail(packed), None)

# Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
def xa_air_m4b_data_tstr(lbl, sval, acc):
    slen = al_len(sval)
    rawlen = (17 + slen)
    pad8 = xa_align8_pad(rawlen)
    aligned = (rawlen + pad8)
    hdr = ((aligned * 256) + 16)
    zpad = (1 + pad8)
    return xa_asm(acc, align8(), label(lbl), quad_data(hdr), quad_data(slen), ascii(sval), zero_bytes(zpad))

# Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
def xa_air_m4b_data_bclos(refs, tbl, acc):
    if (refs is None):
        return acc
    else:
        clbl = head(refs)
        hit = xa_sb_get(clbl, tbl)
        if (hit is None):
            return xa_air_m4b_data_bclos(tail(refs), tbl, acc)
        else:
            spec = tail(hit)
            flbl = nth(0, spec)
            arity = nth(1, spec)
            return xa_air_m4b_data_bclos(tail(refs), tbl, xa_rt_data_bclo(clbl, flbl, arity, acc))

# Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
def xa_air_m4b_data_z(lbl, n, acc):
    return xa_asm(acc, label(lbl), zero_bytes(n))

# Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
def xa_air_m4b_rt_data_scalars(acc):
    __th_1 = acc
    __th_2 = xa_rt_data_q("rt_cli_argc", 0, __th_1)
    __th_3 = xa_rt_data_q("rt_cli_argv", 0, __th_2)
    __th_4 = xa_rt_data_q("rt_cli_envp", 0, __th_3)
    __th_5 = xa_rt_data_q("rt_main_stk_limit", 0, __th_4)
    __th_6 = xa_rt_data_q("rt_const_frozen", 0, __th_5)
    __th_7 = xa_rt_data_q("rt_perm_lock", 0, __th_6)
    __th_8 = xa_rt_data_q("rt_perm_ptr", 0, __th_7)
    __th_9 = xa_rt_data_q("rt_perm_end", 0, __th_8)
    __th_10 = xa_rt_data_q("rt_sym_lock", 0, __th_9)
    __th_11 = xa_rt_data_q("rt_hash_seed", 0, __th_10)
    __th_12 = xa_rt_data_q("rt_semi_size", 33554432, __th_11)
    __th_13 = xa_rt_data_q("rt_multicore_active", 0, __th_12)
    __th_14 = xa_rt_data_q("rt_weak_swept", 0, __th_13)
    __th_15 = xa_rt_data_q("rt_node_id", 0, __th_14)
    __th_16 = xa_rt_data_q("rt_next_local_id", 2, __th_15)
    __th_17 = xa_rt_data_q("rt_actor_lock", 0, __th_16)
    __th_18 = xa_rt_data_q("rt_mon_fl_lock", 0, __th_17)
    __th_19 = xa_rt_data_q("rt_mon_freelist", 0, __th_18)
    __th_20 = xa_rt_data_q("rt_msg_slab_lock", 0, __th_19)
    __th_21 = xa_rt_data_q("rt_msg_slab_head", 0, __th_20)
    __th_22 = xa_rt_data_q("rt_msg_slab_cnt", 0, __th_21)
    __th_23 = xa_rt_data_q("rt_xf_blk_lock", 0, __th_22)
    __th_24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, __th_23)
    __th_25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, __th_24)
    __th_26 = xa_rt_data_q("rt_dead_thr_lock", 0, __th_25)
    __th_27 = xa_rt_data_q("rt_dead_thr_head", 0, __th_26)
    __th_28 = xa_rt_data_q("rt_pool_lock", 0, __th_27)
    __th_29 = xa_rt_data_q("rt_pool_inited", 0, __th_28)
    __th_30 = xa_rt_data_q("rt_pool_nworkers", 0, __th_29)
    __th_31 = xa_rt_data_q("rt_pool_wake_seq", 0, __th_30)
    __th_32 = xa_rt_data_q("rt_pool_l0_lock", 0, __th_31)
    __th_33 = xa_rt_data_q("rt_pool_l0_job", 0, __th_32)
    __th_34 = xa_rt_data_q("rt_pool_l0_gen", 0, __th_33)
    __th_35 = xa_rt_data_q("rt_pool_l0_done", 0, __th_34)
    __th_36 = xa_rt_data_q("rt_pool_l0_scratch", 0, __th_35)
    __th_37 = xa_rt_data_q("rt_pool_l1_lock", 0, __th_36)
    __th_38 = xa_rt_data_q("rt_pool_l1_job", 0, __th_37)
    __th_39 = xa_rt_data_q("rt_pool_l1_done", 0, __th_38)
    __th_40 = xa_rt_data_q("rt_pool_l1_helpers", 0, __th_39)
    __th_41 = xa_rt_data_q("rt_pool_fut_lock", 0, __th_40)
    __th_42 = xa_rt_data_q("rt_pool_fut_ring", 0, __th_41)
    __th_43 = xa_rt_data_q("rt_pool_fut_head", 0, __th_42)
    __th_44 = xa_rt_data_q("rt_pool_fut_tail", 0, __th_43)
    __th_45 = xa_rt_data_q("rt_peer_lock", 0, __th_44)
    __th_46 = xa_rt_data_q("rt_listen_fd", -1, __th_45)
    __th_47 = xa_rt_data_q("rt_listen_port", 0, __th_46)
    __th_48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, __th_47)
    __th_49 = xa_rt_data_q("rt_remote_pend", 0, __th_48)
    __th_50 = xa_rt_data_q("rt_cpend_next", 0, __th_49)
    __th_51 = xa_rt_data_q("rt_hs_next", 0, __th_50)
    __th_52 = xa_rt_data_q("rt_ux_fd_lock", 0, __th_51)
    __th_53 = xa_rt_data_q("rt_ux_fd_generation", 0, __th_52)
    __th_54 = xa_rt_data_q("rt_proc_lock", 0, __th_53)
    __th_55 = xa_rt_data_q("rt_proc_generation", 0, __th_54)
    __th_56 = xa_rt_data_q("rt_rl_stdin_poison", 0, __th_55)
    __th_57 = xa_rt_data_q("rt_opt_sbworker", 0, __th_56)
    __th_58 = xa_rt_data_q("m4b_opt_call_cstr", 0, __th_57)
    __th_59 = xa_rt_data_q("m4b_opt_out_cstr", 0, __th_58)
    __th_60 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, __th_59)
    __th_61 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, __th_60)
    __th_62 = xa_rt_data_q("m4b_opt_jit_cstr", 0, __th_61)
    __th_63 = xa_rt_data_q("m4b_opt_bench", 0, __th_62)
    __th_64 = xa_rt_data_q("m4b_opt_gcstats", 0, __th_63)
    __th_65 = xa_rt_data_q("m4b_opt_raw", 0, __th_64)
    __th_66 = xa_rt_data_q("m4b_opt_fmtprog", 0, __th_65)
    __th_67 = xa_rt_data_q("m4b_opt_profile", 0, __th_66)
    __th_68 = xa_rt_data_q("m4b_opt_profjson", 0, __th_67)
    __th_69 = xa_rt_data_q("m4b_opt_compd", 0, __th_68)
    __th_70 = xa_rt_data_q("m4b_opt_rinit", 0, __th_69)
    __th_71 = xa_rt_data_q("m4b_opt_rstep", 0, __th_70)
    __th_72 = xa_rt_data_q("m4b_opt_rreply", 0, __th_71)
    __th_73 = xa_rt_data_q("m4b_opt_tsep", 0, __th_72)
    __th_74 = xa_rt_data_q("m4b_opt_sfile", 0, __th_73)
    __th_75 = xa_rt_data_q("rt_has_avx2_fma", 0, __th_74)
    __th_76 = xa_rt_data_q("rt_has_sha_ni", 0, __th_75)
    __th_77 = xa_rt_data_q("rt_nur_rsv_base", 0, __th_76)
    return xa_rt_data_q("rt_nur_rsv_end", 0, __th_77)

# Emit CLI flag C-strings and tagged runtime error/bench/GC-stats messages for M4b.
def xa_air_m4b_rt_data_cstrs(acc):
    __th_1 = acc
    __th_2 = xa_rt_data_cstr("m4b_str_t_raw", "t", __th_1)
    __th_3 = xa_rt_data_cstr("m4b_str_ok_raw", "ok", __th_2)
    __th_4 = xa_rt_data_cstr("m4b_str_err_raw", "err", __th_3)
    __th_5 = xa_rt_data_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4)
    __th_6 = xa_rt_data_cstr("m4b_fl_dashdash", "--", __th_5)
    __th_7 = xa_rt_data_cstr("m4b_fl_gcsize", "--gc-size", __th_6)
    __th_8 = xa_rt_data_cstr("m4b_fl_gcthresh", "--gc-thresh", __th_7)
    __th_9 = xa_rt_data_cstr("m4b_fl_gcs", "-s", __th_8)
    __th_10 = xa_rt_data_cstr("m4b_fl_sbworker", "--sandbox-worker", __th_9)
    __th_11 = xa_rt_data_cstr("m4b_fl_call", "--call", __th_10)
    __th_12 = xa_rt_data_cstr("m4b_fl_arg", "--arg", __th_11)
    __th_13 = xa_rt_data_cstr("m4b_fl_intarg", "--int-arg", __th_12)
    __th_14 = xa_rt_data_cstr("m4b_fl_args", "--args", __th_13)
    __th_15 = xa_rt_data_cstr("m4b_fl_filearg", "--file-arg", __th_14)
    __th_16 = xa_rt_data_cstr("m4b_fl_filearg2", "--file-arg2", __th_15)
    __th_17 = xa_rt_data_cstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_16)
    __th_18 = xa_rt_data_cstr("m4b_fl_alnmanifest", "--aln-manifest", __th_17)
    __th_19 = xa_rt_data_cstr("m4b_fl_out", "--out", __th_18)
    __th_20 = xa_rt_data_cstr("m4b_fl_outelf", "--out-elf", __th_19)
    __th_21 = xa_rt_data_cstr("m4b_fl_outelfhex", "--out-elf-hex", __th_20)
    __th_22 = xa_rt_data_cstr("m4b_fl_jitaln", "--jit-aln", __th_21)
    __th_23 = xa_rt_data_cstr("m4b_fl_bench", "--bench", __th_22)
    __th_24 = xa_rt_data_cstr("m4b_fl_gcstats", "--gc-stats", __th_23)
    __th_25 = xa_rt_data_cstr("m4b_fl_raw", "--raw", __th_24)
    __th_26 = xa_rt_data_cstr("m4b_fl_fmtprog", "--format-program", __th_25)
    __th_27 = xa_rt_data_cstr("m4b_fl_profile", "--profile", __th_26)
    __th_28 = xa_rt_data_cstr("m4b_fl_profjson", "--profile-json", __th_27)
    __th_29 = xa_rt_data_cstr("m4b_fl_compd", "--compile-daemon", __th_28)
    __th_30 = xa_rt_data_cstr("m4b_fl_rinit", "--repl-init", __th_29)
    __th_31 = xa_rt_data_cstr("m4b_fl_rstep", "--repl-step", __th_30)
    __th_32 = xa_rt_data_cstr("m4b_fl_rreply", "--repl-reply", __th_31)
    __th_33 = xa_rt_data_cstr("m4b_fl_tsep", "--turn-sep", __th_32)
    __th_34 = xa_rt_data_cstr("m4b_fl_sfile", "--script-file", __th_33)
    __th_35 = xa_rt_data_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_34)
    __th_36 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_35)
    __th_37 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_36)
    __th_38 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_37)
    __th_39 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", __th_38)
    __th_40 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_39)
    __th_41 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", __th_40)
    __th_42 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", __th_41)
    __th_43 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_42)
    __th_44 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_43)
    __th_45 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_44)
    __th_46 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_45)
    __th_47 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", __th_46)
    __th_48 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", __th_47)
    return xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_48)

# Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
def xa_air_m4b_rt_jsym_strs(syms, idx, acc):
    if (syms is None):
        return acc
    else:
        return xa_air_m4b_rt_jsym_strs(tail(syms), (idx + 1), xa_rt_data_cstr(("rt_js_" + str(idx)), head(syms), acc))

# Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
def xa_air_m4b_rt_jsym_ents(syms, idx, acc):
    if (syms is None):
        return xa_asm(acc, quad_data(0), quad_data(0))
    else:
        lbl = ("rt_js_" + str(idx))
        return xa_asm(acc, quad_label(lbl), quad_label(head(syms)), xa_air_m4b_rt_jsym_ents(tail(syms), (idx + 1)))

# Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
# AIR x86-64 JIT, never the legacy codegen) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
def xa_air_m4b_rt_symtab_onto(jit_syms, acc):
    if (jit_syms is None):
        return xa_asm(acc, label("rt_jit_symtab"), quad_data(0), quad_data(0))
    else:
        acc1 = xa_asm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8())
        __th_1 = acc1
        __th_2 = xa_air_m4b_rt_jsym_strs(jit_syms, 0, __th_1)
        __th_3 = xa_asm_lbl("rt_jit_symtab", __th_2)
        __th_4 = xa_op1("quad-label", "rt_js_arch", __th_3)
        __th_5 = xa_op1("quad-data", 1, __th_4)
        return xa_air_m4b_rt_jsym_ents(jit_syms, 0, __th_5)

# Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
def xa_asm_lbl(nm, acc):
    return cons([0, nm], acc)

# Record all string-named label definitions from an IR data list into an assembler label table.
def xa_air_m4b_collect_data_lbls(xs, tbl):
    if (xs is None):
        return tbl
    else:
        f = head(xs)
        if (pairp(f) and al_equal(head(f), 0) and stringp(nth(1, f))):
            return xa_air_m4b_collect_data_lbls(tail(xs), xa_lbl_put(nth(1, f), True, tbl))
        else:
            return xa_air_m4b_collect_data_lbls(tail(xs), tbl)

# Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
def xa_air_m4b_rt_data_opts(bclo_refs, jit_syms):
    __th_1 = xa_asm(
        None,
        align8(),
        label("rt_static_roots_start"),
        label("rt_val_t"),
        quad_data(7),
        label("rt_val_empty_str"),
        quad_data(7),
        label("rt_user_cli_list"),
        quad_data(7),
        label("rt_cli_call_args"),
        quad_data(7),
        label("rt_static_roots_end"),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("m4b_bench_ts0"),
        zero_bytes(16),
        label("m4b_bench_ts1"),
        zero_bytes(16),
        label("rt_sym_buckets"),
        zero_bytes(8),
        label("rt_actor_buckets"),
        zero_bytes(8192),
        label("rt_pool_l0_inline_job"),
        zero_bytes(2112),
        label("rt_pool_l1_inline_job"),
        zero_bytes(320),
        label("rt_peer_buckets"),
        zero_bytes(2048),
        label("rt_conn_pend"),
        zero_bytes(2048),
        label("rt_hs_slots"),
        zero_bytes(256),
        label("rt_unix_fd_tab"),
        zero_bytes(32768),
        label("rt_proc_tab"),
        zero_bytes(2048),
        align8(),
        label("m4b_shani_shuf"),
        xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    )
    __th_2 = xa_air_m4b_rt_data_scalars(__th_1)
    __th_3 = xa_air_m4b_rt_data_cstrs(__th_2)
    __th_4 = xa_air_m4b_data_bclos(bclo_refs, xa_air_rt_bclo_table(), __th_3)
    __th_5 = xa_air_m4b_rt_symtab_onto(jit_syms, __th_4)
    return reverse(__th_5)

# Assemble M4b runtime `.data` without a JIT symbol table.
def xa_air_m4b_rt_data(bclo_refs):
    return xa_air_m4b_rt_data_opts(bclo_refs, None)

# Emit the M4b `_start` entry: pre-scan GC/worker flags, mmap TC+nursery, detect CPU features, run init, dispatch `xa-cli-main` or `--call`.
def xa_air_m4b_tramp_start_ir(acc):
    return xa_asm(
        acc,
        label("_start"),
        mov_rm(7, 4, 0),
        lea_rm(6, 4, 8),
        mov_ripr("rt_cli_argc", 7),
        mov_ripr("rt_cli_argv", 6),
        mov_rr(2, 7),
        add_ri(2, 1),
        shl_ri(2, 3),
        add_rr(2, 6),
        mov_ripr("rt_cli_envp", 2),
        and_ri(4, -16),
        mov_ri(15, 1),
        label(".Lm4b_pre_lp"),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_sbworker"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_gc"),
        mov_ri(0, 1),
        mov_ripr("rt_opt_sbworker", 0),
        jmp(".Lm4b_pre_nx"),
        label(".Lm4b_pre_gc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_nx"),
        label(".Lm4b_pre_gcsz"),
        add_ri(15, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_num_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_num_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_pre_nx"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_pre_nx"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        cmp_ri(0, 1073741824),
        jcc("le", ".Lm4b_num_nx"),
        mov_ri(0, 1073741824),
        label(".Lm4b_num_nx"),
        add_ri(1, 1),
        jmp(".Lm4b_num_lp"),
        label(".Lm4b_num_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_pre_nx"),
        cmp_ri(0, 65536),
        jcc("ae", ".Lm4b_num_ok"),
        mov_ri(0, 65536),
        label(".Lm4b_num_ok"),
        add_ri(0, 4095),
        and_ri(0, -4096),
        mov_ripr("rt_semi_size", 0),
        label(".Lm4b_pre_nx"),
        add_ri(15, 1),
        jmp(".Lm4b_pre_lp"),
        label(".Lm4b_pre_dn"),
        mov_ri(7, 0),
        mov_ri(6, 131072),
        mov_ri(2, 3),
        mov_ri(10, 34),
        mov_ri(8, -1),
        mov_ri(9, 0),
        mov_ri(0, 9),
        syscall(),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(14, 0),
        mov_ri(7, 4097),
        mov_rr(6, 14),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_oom"),
        mov_gsr(0, 14),
        mov_ri(11, 7),
        mov_gsr(65480, 11),
        mov_rrip(3, "rt_semi_size"),
        mov_rr(7, 3),
        call("rt_w1s_init_heap"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(2, 0),
        add_rr(2, 3),
        mov_gsr(16, 0),
        mov_gsr(24, 2),
        mov_gsr(32, 3),
        mov_rr(12, 0),
        mov_rr(13, 2),
        mov_rr(0, 4),
        sub_ri(0, 6291456),
        mov_gsr(504, 0),
        lea_rip(0, "rt_str_empty"),
        add_ri(0, 2),
        mov_ripr("rt_val_empty_str", 0),
        mov_ri(5, 0),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call("rt_sigaction_ign_pipe"),
        call("rt_init_main_stk"),
        call("m4b_detect_cpu_features"),
        call("rt_cli_env_telemetry"),
        test_ri(0, 1),
        jcc("e", ".Lm4b_env_nogc"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_gcstats", 1),
        label(".Lm4b_env_nogc"),
        test_ri(0, 2),
        jcc("e", ".Lm4b_env_noprof"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_profile", 1),
        mov_ripr("m4b_opt_profjson", 1),
        label(".Lm4b_env_noprof"),
        lea_rip(7, "m4b_str_t_raw"),
        mov_ri(6, 1),
        call("rt_intern_buf"),
        mov_ripr("rt_val_t", 0),
        call("m4b_parse_cli_dashdash"),
        call("xa_init_program"),
        call("rt_freeze_const_globals"),
        mov_rrip(0, "rt_opt_sbworker"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_chk_climain"),
        jmp("rt_sandbox_worker_main"),
        label(".Lm4b_chk_climain"),
        lea_rip(7, "xa_exports_table"),
        lea_rip(6, "m4b_cstr_xa_cli_main"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli"),
        mov_rr(7, 0),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_rr(14, 0),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_climain_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_exit"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_climain_exit"),
        mov_ri(7, 0),
        test_ri(14, 7),
        jcc("ne", ".Lm4b_do_exit"),
        mov_rr(7, 14),
        sar_ri(7, 3),
        jmp(".Lm4b_do_exit"),
        label(".Lm4b_nocli"),
        call("rt_cli_validate_flags"),
        call("m4b_run_cli_call"),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_nocli_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_exit0"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_exit0"),
        mov_ri(7, 0),
        label(".Lm4b_do_exit"),
        mov_ri(0, 231),
        syscall(),
        label(".Lm4b_oom"),
        mov_ri(7, 1),
        mov_ri(0, 231),
        syscall()
    )

# Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
def xa_air_m4b_tramp_cli_helpers_ir(acc):
    return xa_asm(
        acc,
        label("m4b_detect_cpu_features"),
        push(3),
        mov_ri(0, 0),
        mov_ripr("rt_has_avx2_fma", 0),
        mov_ripr("rt_has_sha_ni", 0),
        cpuid(),
        mov_rr(8, 0),
        cmp_ri(8, 7),
        jcc("b", ".Lm4b_cpu_done"),
        mov_ri(0, 1),
        cpuid(),
        mov_rr(9, 1),
        mov_rr(10, 9),
        and_ri(10, 402657280),
        cmp_ri(10, 402657280),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        xor_rr(1, 1),
        xgetbv(),
        and_ri(0, 6),
        cmp_ri(0, 6),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 32),
        jcc("e", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_avx2_fma", 0),
        label(".Lm4b_cpu_chk_shani"),
        mov_rr(10, 9),
        and_ri(10, 524800),
        cmp_ri(10, 524800),
        jcc("ne", ".Lm4b_cpu_done"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 536870912),
        jcc("e", ".Lm4b_cpu_done"),
        mov_rrip(8, "rt_cli_envp"),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        label(".Lm4b_shani_env_lp"),
        mov_rm(9, 8, 0),
        cmp_ri(9, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        add_ri(8, 8),
        lea_rip(10, "m4b_env_no_shani"),
        mov_ri(11, 16),
        label(".Lm4b_shani_env_cmp"),
        cmp_ri(11, 0),
        jcc("e", ".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        movzx_rm8(2, 10, 0),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_shani_env_lp"),
        add_ri(9, 1),
        add_ri(10, 1),
        sub_ri(11, 1),
        jmp(".Lm4b_shani_env_cmp"),
        label(".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("ne", ".Lm4b_cpu_set_shani"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cpu_done"),
        label(".Lm4b_cpu_set_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_sha_ni", 0),
        label(".Lm4b_cpu_done"),
        pop(3),
        ret(),
        label("m4b_cstr_eq"),
        mov_ri(2, 0),
        label(".Lm4b_ce_lp"),
        movzx_rx8(0, 7, 2),
        movzx_rx8(1, 6, 2),
        cmp_rr(0, 1),
        jcc("ne", ".Lm4b_ce_no"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ce_yes"),
        add_ri(2, 1),
        jmp(".Lm4b_ce_lp"),
        label(".Lm4b_ce_yes"),
        mov_ri(0, 1),
        ret(),
        label(".Lm4b_ce_no"),
        mov_ri(0, 0),
        ret(),
        label("m4b_cstr_len"),
        mov_ri(0, 0),
        label(".Lm4b_cl_lp"),
        movzx_rx8(1, 7, 0),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cl_dn"),
        add_ri(0, 1),
        jmp(".Lm4b_cl_lp"),
        label(".Lm4b_cl_dn"),
        ret(),
        label("m4b_write_u64"),
        push(5),
        mov_rr(5, 4),
        sub_ri(4, 32),
        mov_mr(5, -32, 7),
        mov_rr(0, 6),
        mov_rr(8, 5),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_wu_lp"),
        sub_ri(8, 1),
        mov_ri(2, 48),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_wr"),
        label(".Lm4b_wu_lp"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_wu_wr"),
        mov_ri(2, 0),
        mov_ri(1, 10),
        div_r(1),
        add_ri(2, 48),
        sub_ri(8, 1),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_lp"),
        label(".Lm4b_wu_wr"),
        mov_rm(7, 5, -32),
        mov_rr(6, 8),
        mov_rr(2, 5),
        sub_rr(2, 8),
        call("rt_write_all"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("m4b_print_gc_stats"),
        push(5),
        mov_rr(5, 4),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        mov_rgs(0, 152),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_peak"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 168),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_alloc"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 160),
        mov_rr(0, 12),
        mov_rgs(1, 16),
        sub_rr(0, 1),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_minor"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_major"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 152),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_wswept"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rrip(6, "rt_weak_swept"),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        pop(5),
        ret(),
        label("m4b_parse_cli_dashdash"),
        push(5),
        mov_rr(5, 4),
        push_i(1),
        push_i(7),
        sub_ri(4, 16),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_ri(10, 1),
        label(".Lm4b_dd_find"),
        cmp_rr(10, 8),
        jcc("ge", ".Lm4b_dd_dn"),
        mov_mr(5, -24, 10),
        mov_rx64(7, 9, 10),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        mov_rm(10, 5, -24),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_dd_build"),
        add_ri(10, 1),
        jmp(".Lm4b_dd_find"),
        label(".Lm4b_dd_build"),
        add_ri(10, 1),
        mov_mr(5, -24, 10),
        sub_ri(8, 1),
        mov_mr(5, -32, 8),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        label(".Lm4b_dd_lp"),
        mov_rm(1, 5, -32),
        mov_rm(2, 5, -24),
        cmp_rr(1, 2),
        jcc("l", ".Lm4b_dd_st"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        mov_rm(1, 5, -32),
        sub_ri(1, 1),
        mov_mr(5, -32, 1),
        jmp(".Lm4b_dd_lp"),
        label(".Lm4b_dd_st"),
        mov_rm(0, 5, -16),
        mov_ripr("rt_user_cli_list", 0),
        label(".Lm4b_dd_dn"),
        mov_rr(4, 5),
        pop(5),
        ret()
    )

# Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
def xa_air_m4b_tramp_cli_call_ir(acc):
    return xa_asm(
        acc,
        label("m4b_run_cli_call"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push_i(7),
        push_i(7),
        push_i(7),
        sub_ri(4, 48),
        mov_ri(0, 1),
        mov_mr(5, -40, 0),
        label(".Lm4b_cf_lp"),
        mov_rm(1, 5, -40),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_dn"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_call"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_call_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_arg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_intarg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_mr(5, -48, 7),
        call("m4b_cstr_len"),
        mov_rm(7, 5, -48),
        mov_rr(6, 0),
        call("rt_cstr_to_num"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_args"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        call("rt_b_parse_lisp"),
        mov_rr(7, 0),
        call("rt_cli_args_list"),
        mov_mr(5, -24, 0),
        label(".Lm4b_cfa_lp"),
        mov_rm(0, 5, -24),
        mov_rr(1, 0),
        and_ri(1, 7),
        cmp_ri(1, 1),
        jcc("ne", ".Lm4b_cf_nx"),
        mov_rm(7, 0, 7),
        mov_rm(2, 0, 15),
        mov_mr(5, -24, 2),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cfa_lp"),
        label(".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_bench"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_bn_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_bn_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_cf_bad"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_cf_bad"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        add_ri(1, 1),
        cmp_ri(1, 18),
        jcc("g", ".Lm4b_cf_bad"),
        jmp(".Lm4b_bn_lp"),
        label(".Lm4b_bn_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cf_bad"),
        mov_ripr("m4b_opt_bench", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcstats"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_raw"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_gcstats", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_raw"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_raw"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skipgc"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_raw", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skipgc"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg2"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnfilearg"),
        label(".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnfilearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnfilearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnmanifest"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_manifest"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_out"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_out_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelf"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelf_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelfhex"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelfhex_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_jitaln"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_jit_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_profj"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_profj"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profjson"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_fmtp"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        mov_ripr("m4b_opt_profjson", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_fmtp"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_fmtprog"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_compd"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_fmtprog", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_compd"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_compd"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rinit"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_compd", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rinit"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rinit"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rinit", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rstep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rstep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rreply"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rreply", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_tsep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_tsep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_sfile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_sfile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_nx"),
        label(".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        label(".Lm4b_cf_nx"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_mr(5, -40, 1),
        jmp(".Lm4b_cf_lp"),
        label(".Lm4b_cf_dn"),
        mov_rm(7, 5, -16),
        call("rt_b_reverse"),
        mov_ripr("rt_cli_call_args", 0),
        mov_rrip(0, "m4b_opt_compd"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_rc_chkrepl"),
        call("rt_cli_run_comp_daemon"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkrepl"),
        mov_rrip(7, "m4b_opt_rinit"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_chkjit"),
        mov_rrip(6, "m4b_opt_rstep"),
        mov_rrip(2, "m4b_opt_rreply"),
        mov_rrip(1, "m4b_opt_tsep"),
        mov_rrip(8, "m4b_opt_sfile"),
        mov_rrip(9, "m4b_opt_raw"),
        call("rt_cli_run_repl"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkjit"),
        mov_rrip(7, "m4b_opt_jit_cstr"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_nojit"),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        mov_rrip(2, "rt_cli_call_args"),
        call("rt_w2s_jit_cli_exec"),
        mov_mr(5, -32, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        jmp(".Lm4b_rc_out"),
        label(".Lm4b_rc_nojit"),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        lea_rip(7, "xa_exports_table"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_rc_found"),
        lea_rip(7, "m4b_msg_bad_call"),
        add_ri(7, 2),
        call("rt_fatal_str"),
        label(".Lm4b_rc_found"),
        mov_mr(5, -64, 0),
        mov_rrip(1, "m4b_opt_bench"),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_hi"),
        mov_ri(1, 1),
        label(".Lm4b_rc_hi"),
        mov_mr(5, -48, 1),
        mov_mr(5, -56, 1),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_blp"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts0"),
        syscall(),
        label(".Lm4b_rc_blp"),
        mov_rm(7, 5, -64),
        mov_rrip(6, "rt_cli_call_args"),
        call("rt_apply_list"),
        mov_mr(5, -32, 0),
        mov_rm(1, 5, -56),
        sub_ri(1, 1),
        mov_mr(5, -56, 1),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_blp"),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_out"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts1"),
        syscall(),
        mov_rrip(0, "m4b_bench_ts1"),
        mov_rrip(1, "m4b_bench_ts0"),
        sub_rr(0, 1),
        mov_ri(2, 1000000000),
        imul_rr(0, 2),
        lea_rip(8, "m4b_bench_ts1"),
        mov_rm(1, 8, 8),
        add_rr(0, 1),
        lea_rip(8, "m4b_bench_ts0"),
        mov_rm(1, 8, 8),
        sub_rr(0, 1),
        mov_rm(1, 5, -48),
        mov_ri(2, 1000),
        imul_rr(1, 2),
        mov_ri(2, 0),
        div_r(1),
        mov_ri(1, 1000),
        mov_ri(2, 0),
        div_r(1),
        mov_mr(5, -72, 0),
        mov_mr(5, -80, 2),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bench_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -72),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_dot"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -80),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        label(".Lm4b_rc_out"),
        mov_rm(7, 5, -32),
        mov_rrip(6, "m4b_opt_fmtprog"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_raw"),
        mov_ri(6, 2),
        jmp(".Lm4b_rc_emit"),
        label(".Lm4b_rc_raw"),
        mov_rrip(6, "m4b_opt_raw"),
        label(".Lm4b_rc_emit"),
        mov_rrip(2, "m4b_opt_out_cstr"),
        mov_rrip(1, "m4b_opt_outelf_cstr"),
        mov_rrip(8, "m4b_opt_outelfhex_cstr"),
        call("rt_cli_emit_result"),
        call("rt_w2s_jit_cli_cleanup"),
        label(".Lm4b_rc_ret"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_cf_bad"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bad_cli"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_ri(0, 231),
        syscall()
    )

# Emit M4b assembly trampolines `rt_gc_entry`, `rt_call_clo` (with 6+ arg unpacker), and `rt_call_clo_vec`.
def xa_air_m4b_tramp_clo_ir(acc):
    return xa_asm(
        acc,
        label("rt_gc_entry"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push(3),
        push(14),
        push(15),
        call("rt_gc_run"),
        pop(15),
        pop(14),
        pop(3),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("rt_call_clo"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        cmp_ri(0, -1),
        jcc("ne", ".Lm4b_cclo_chk"),
        mov_rr(7, 6),
        mov_rr(6, 2),
        jmp_r(11),
        label(".Lm4b_cclo_chk"),
        cmp_rr(0, 6),
        jcc("ne", "rt_err_arity_clo"),
        label(".Lm4b_cclo_unpack"),
        cmp_ri(6, 6),
        jcc("le", ".Lm4b_cclo_regs"),
        mov_rgs(8, 0),
        add_ri(8, 512),
        mov_rr(1, 6),
        sub_ri(1, 6),
        cmp_ri(1, 1024),
        jcc("a", "rt_err_arity"),
        mov_gsr(200, 1),
        mov_ri(9, 0),
        label(".Lm4b_cclo_xlp"),
        cmp_rr(9, 1),
        jcc("ae", ".Lm4b_cclo_regs"),
        mov_rr(0, 9),
        add_ri(0, 6),
        mov_rx64(7, 2, 0),
        mov_xr64(8, 9, 7),
        add_ri(9, 1),
        jmp(".Lm4b_cclo_xlp"),
        label(".Lm4b_cclo_regs"),
        mov_rr(0, 2),
        cmp_ri(6, 1),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(7, 0, 0),
        cmp_ri(6, 2),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rr(1, 6),
        mov_rm(6, 0, 8),
        cmp_ri(1, 3),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(2, 0, 16),
        cmp_ri(1, 4),
        jcc("l", ".Lm4b_cclo_go"),
        cmp_ri(1, 5),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(8, 0, 32),
        cmp_ri(1, 6),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(9, 0, 40),
        label(".Lm4b_cclo_4"),
        mov_rm(1, 0, 24),
        label(".Lm4b_cclo_go"),
        jmp_r(11),
        xa_air_rt_emit_tail_guard_x64_onto,
        label("rt_call_clo_vec"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(0, 6),
        and_ri(0, 7),
        cmp_ri(0, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(0, 6, -5),
        and_ri(0, 248),
        cmp_ri(0, 104),
        jcc("ne", "rt_err_type"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        mov_rm(2, 6, 3),
        lea_rm(6, 6, 11),
        cmp_ri(0, -1),
        jcc("e", ".Lm4b_ccv_var"),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_ccv_arerr"),
        mov_rr(0, 6),
        mov_rr(6, 2),
        mov_rr(2, 0),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_ccv_arerr"),
        mov_rr(6, 2),
        jmp("rt_err_arity_clo"),
        label(".Lm4b_ccv_var"),
        cmp_ri(2, 1030),
        jcc("a", "rt_prim_oob"),
        mov_rr(0, 2),
        shl_ri(0, 3),
        add_ri(0, 32),
        mov_rgs(8, 504),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_ccv_stk"),
        add_rr(8, 0),
        cmp_rr(4, 8),
        jcc("be", "rt_sb_stack_err"),
        label(".Lm4b_ccv_stk"),
        push(5),
        mov_rr(5, 4),
        mov_rr(1, 2),
        or_ri(1, 1),
        push(1),
        mov_rr(0, 1),
        shl_ri(0, 3),
        sub_rr(4, 0),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        mov_ri(8, 0),
        label(".Lm4b_ccv_cp"),
        cmp_rr(8, 2),
        jcc("ae", ".Lm4b_ccv_call"),
        mov_rx64(0, 6, 8),
        mov_xr64(4, 8, 0),
        add_ri(8, 1),
        jmp(".Lm4b_ccv_cp"),
        label(".Lm4b_ccv_call"),
        mov_rr(7, 2),
        mov_rr(6, 4),
        call_r(11),
        mov_rgs(11, 224),
        cmp_rr(11, 4),
        jcc("ne", ".Lm4b_ccv_nomv"),
        lea_rm(11, 5, 16),
        mov_gsr(224, 11),
        label(".Lm4b_ccv_nomv"),
        mov_rr(4, 5),
        pop(5),
        ret()
    )

# Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
def xa_air_m4b_tramp_try_unwind_ir(acc):
    return xa_asm(
        acc,
        label("rt_catch_barrier"),
        push(0),
        push(1),
        push(2),
        mov_rgs(1, 208),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cb_zero"),
        lea_rm(2, 1, 32),
        mov_rgs(0, 0),
        add_ri(0, 63392),
        cmp_rr(2, 0),
        jcc("ne", ".Lm4b_cb_nj"),
        mov_rgs(2, 0),
        add_ri(2, 66624),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_nj"),
        cmp_rr(2, 0),
        jcc("b", ".Lm4b_cb_push"),
        mov_rgs(0, 0),
        add_ri(0, 69632),
        cmp_rr(2, 0),
        jcc("ae", "rt_err_catch_depth"),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_zero"),
        mov_rgs(2, 0),
        add_ri(2, 8704),
        label(".Lm4b_cb_push"),
        mov_mr(2, 0, 1),
        mov_mr(2, 8, 5),
        lea_rm(0, 4, 32),
        mov_mr(2, 16, 0),
        lea_rip(0, "rt_bad_ret"),
        mov_mr(2, 24, 0),
        mov_gsr(208, 2),
        pop(2),
        pop(1),
        pop(0),
        ret(),
        label("rt_bad_ret"),
        lea_rip(7, "m4b_msg_bad_ret"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label("rt_unwind_return"),
        mov_rgs(9, 208),
        cmp_ri(9, 0),
        jcc("e", "rt_bad_ret"),
        mov_rgs(0, 65496),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ur_noar"),
        push(7),
        push(9),
        mov_rr(10, 4),
        and_ri(4, -16),
        push(10),
        sub_ri(4, 8),
        mov_rm(7, 9, 8),
        mov_rr(6, 9),
        call("rt_arena_unwind_to"),
        add_ri(4, 8),
        pop(10),
        mov_rr(4, 10),
        pop(9),
        pop(7),
        label(".Lm4b_ur_noar"),
        mov_rm(10, 9, 0),
        mov_gsr(208, 10),
        mov_rm(5, 9, 8),
        mov_rm(4, 9, 16),
        mov_ri(11, 0),
        mov_gsr(224, 11),
        mov_rm(11, 9, 24),
        mov_rr(0, 7),
        jmp_r(11),
        label("rt_b_xa_try"),
        mov_rgs(0, 320),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_try_mok"),
        cmp_ri(0, 3),
        jcc("ne", ".Lm4b_try_nested"),
        label(".Lm4b_try_mok"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", ".Lm4b_try_notfn"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push(7),
        push_i(7),
        sub_ri(4, 176),
        mov_rgs(8, 320),
        mov_mr(5, -56, 8),
        mov_rgs(8, 344),
        mov_mr(5, -64, 8),
        mov_rgs(8, 352),
        mov_mr(5, -72, 8),
        mov_rgs(8, 360),
        mov_mr(5, -80, 8),
        mov_rgs(8, 376),
        mov_mr(5, -88, 8),
        mov_rgs(8, 384),
        mov_mr(5, -96, 8),
        mov_rgs(8, 392),
        mov_mr(5, -104, 8),
        mov_rgs(8, 208),
        mov_mr(5, -112, 8),
        mov_rgs(8, 224),
        mov_mr(5, -120, 8),
        mov_rgs(8, 504),
        mov_mr(5, -128, 8),
        mov_rgs(8, 65496),
        mov_mr(5, -136, 8),
        mov_rgs(8, 496),
        mov_mr(5, -144, 8),
        mov_rgs(8, 63400),
        mov_mr(5, -152, 8),
        mov_rgs(8, 65528),
        mov_mr(5, -160, 8),
        mov_rgs(8, 69696),
        mov_mr(5, -168, 8),
        mov_rgs(8, 63408),
        mov_mr(5, -176, 8),
        mov_rgs(8, 69656),
        mov_mr(5, -184, 8),
        mov_rgs(8, 69664),
        mov_mr(5, -192, 8),
        mov_rgs(8, 69672),
        mov_mr(5, -200, 8),
        mov_rgs(8, 69680),
        mov_mr(5, -208, 8),
        mov_rgs(8, 69688),
        mov_mr(5, -216, 8),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_try_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_ri(0, 0),
        mov_gsr(69656, 0),
        mov_gsr(69664, 0),
        mov_gsr(69672, 0),
        mov_gsr(69680, 0),
        mov_gsr(69688, 0),
        mov_gsr(69696, 0),
        mov_rgs(0, 400),
        mov_gsr(63408, 0),
        mov_rr(0, 4),
        sub_ri(0, 1048576),
        cmp_rr(0, 4),
        jcc("b", ".Lm4b_try_nw"),
        mov_ri(0, 0),
        label(".Lm4b_try_nw"),
        mov_rgs(1, 504),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_try_fok"),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_try_fok"),
        mov_rr(0, 1),
        label(".Lm4b_try_fok"),
        mov_gsr(504, 0),
        mov_ri(0, 3),
        mov_gsr(320, 0),
        mov_rm(7, 5, -40),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_try_mkvec"),
        label("rt_try_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -136),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_try_noar"),
        mov_rr(7, 5),
        mov_ri(6, 0),
        call("rt_arena_unwind_to"),
        label(".Lm4b_try_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_try_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_try_notfn"),
        lea_rip(7, "m4b_msg_bad_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label(".Lm4b_try_nested"),
        lea_rip(7, "m4b_msg_sb_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str")
    )

# Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
def xa_air_m4b_tramp_par_sb_ir(acc):
    return xa_asm(
        acc,
        label("rt_clone_thread"),
        and_ri(2, -16),
        sub_ri(2, 32),
        mov_mr(2, 0, 7),
        mov_mr(2, 8, 6),
        mov_mr(2, 16, 1),
        mov_ri(0, 0),
        mov_mr(2, 24, 0),
        mov_ri(7, 331520),
        mov_rr(6, 2),
        mov_ri(2, 0),
        mov_ri(10, 0),
        mov_ri(8, 0),
        mov_ri(0, 56),
        syscall(),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_parent"),
        mov_rm(14, 4, 0),
        mov_rm(15, 4, 8),
        mov_rm(3, 4, 16),
        add_ri(4, 32),
        mov_ri(7, 4097),
        mov_rr(6, 3),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_ct_fail"),
        mov_gsr(0, 3),
        mov_ri(5, 0),
        mov_rgs(12, 16),
        mov_rgs(13, 24),
        mov_rgs(0, 504),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_slok"),
        mov_rr(0, 4),
        sub_ri(0, 262144),
        mov_gsr(504, 0),
        label(".Lm4b_ct_slok"),
        mov_rr(0, 14),
        mov_rr(7, 15),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call_r(0),
        xor_rr(7, 7),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_fail"),
        mov_ri(7, 1),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_parent"),
        ret(),
        label("rt_sb_longjmp"),
        mov_rr(0, 7),
        mov_rgs(5, 344),
        mov_rgs(4, 352),
        mov_rgs(3, 376),
        mov_rgs(14, 384),
        mov_rgs(15, 392),
        mov_rgs(11, 360),
        jmp_r(11),
        label("rt_jit_invoke_tramp"),
        mov_rgs(10, 512),
        mov_ri(0, 0),
        mov_gsr(200, 0),
        cmp_ri(1, 0),
        jcc("ne", ".Lm4b_jit_sb"),
        mov_rr(11, 7),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_jit_sb"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push_i(7),
        push_i(7),
        sub_ri(4, 192),
        mov_mr(5, -56, 7),
        mov_mr(5, -64, 6),
        mov_mr(5, -72, 2),
        mov_mr(5, -80, 1),
        mov_mr(5, -88, 8),
        mov_mr(5, -96, 9),
        mov_mr(5, -104, 10),
        mov_rgs(11, 320),
        mov_mr(5, -112, 11),
        mov_rgs(11, 344),
        mov_mr(5, -120, 11),
        mov_rgs(11, 352),
        mov_mr(5, -128, 11),
        mov_rgs(11, 360),
        mov_mr(5, -136, 11),
        mov_rgs(11, 376),
        mov_mr(5, -144, 11),
        mov_rgs(11, 384),
        mov_mr(5, -152, 11),
        mov_rgs(11, 392),
        mov_mr(5, -160, 11),
        mov_rgs(11, 208),
        mov_mr(5, -168, 11),
        mov_rgs(11, 224),
        mov_mr(5, -176, 11),
        mov_rgs(11, 496),
        mov_mr(5, -184, 11),
        mov_rgs(11, 504),
        mov_mr(5, -192, 11),
        mov_rgs(11, 65496),
        mov_mr(5, -200, 11),
        mov_rgs(11, 408),
        mov_mr(5, -208, 11),
        mov_rgs(11, 416),
        mov_mr(5, -216, 11),
        mov_rgs(11, 424),
        mov_mr(5, -224, 11),
        mov_rgs(11, 368),
        mov_mr(5, -232, 11),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_sb_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_rm(0, 5, -88),
        mov_gsr(328, 0),
        mov_rm(0, 5, -96),
        mov_gsr(336, 0),
        mov_rm(0, 5, -104),
        mov_gsr(496, 0),
        mov_rm(0, 5, -80),
        mov_gsr(320, 0),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_stk"),
        mov_gsr(408, 12),
        mov_gsr(368, 13),
        mov_ri(0, 0),
        mov_gsr(416, 0),
        mov_gsr(424, 0),
        mov_rr(0, 12),
        mov_rm(1, 5, -96),
        add_rr(0, 1),
        jcc("b", ".Lm4b_jit_stk"),
        cmp_rr(0, 13),
        jcc("ae", ".Lm4b_jit_stk"),
        mov_rr(13, 0),
        label(".Lm4b_jit_stk"),
        mov_rgs(0, 65472),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_hstk"),
        mov_gsr(504, 0),
        add_ri(0, 16646128),
        mov_rr(4, 0),
        jmp(".Lm4b_jit_invoke"),
        label(".Lm4b_jit_hstk"),
        mov_rr(0, 4),
        mov_ri(1, 1048576),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_jit_sub"),
        mov_ri(0, 0),
        jmp(".Lm4b_jit_max"),
        label(".Lm4b_jit_sub"),
        sub_rr(0, 1),
        label(".Lm4b_jit_max"),
        mov_rgs(1, 504),
        cmp_rr(1, 0),
        jcc("ae", ".Lm4b_jit_invoke"),
        mov_gsr(504, 0),
        label(".Lm4b_jit_invoke"),
        mov_rm(11, 5, -56),
        mov_rm(6, 5, -64),
        mov_rm(2, 5, -72),
        call(".Lm4b_cclo_unpack"),
        mov_rgs(4, 352),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jit_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jit_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jit_noar"),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_jit_mkvec"),
        label("rt_sb_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jcat_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jcat_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jcat_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jcat_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jcat_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_jit_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret()
    )

# Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
# Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
def xa_air_m4b_tramp_shani_ir(acc):
    return xa_asm(
        acc,
        label("rt_sha256_blocks_shani"),
        cmp_ri(2, 0),
        jcc("le", ".Lm4b_shani_ret"),
        movdqu_xm(4, 7, 0),
        movdqu_xm(5, 7, 16),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqa_xx(1, 5),
        punpckhqdq_xx(1, 4),
        movdqa_xx(2, 5),
        punpcklqdq_xx(2, 4),
        lea_rip(8, "m4b_shani_shuf"),
        movdqu_xm(8, 8, 0),
        lea_rip(8, "m4b_shani_k32"),
        label(".Lm4b_shani_blk_lp"),
        xa_rt_act_emit_shani_64rounds_onto,
        add_ri(6, 64),
        sub_ri(2, 1),
        jcc("ne", ".Lm4b_shani_blk_lp"),
        movdqa_xx(4, 2),
        punpckhqdq_xx(4, 1),
        movdqa_xx(5, 2),
        punpcklqdq_xx(5, 1),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqu_mx(7, 0, 4),
        movdqu_mx(7, 16, 5),
        label(".Lm4b_shani_ret"),
        ret()
    )

# Concatenate all seven M4b x86-64 assembly trampoline blocks into a single forward IR list.
def xa_air_m4b_trampoline_ir():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (lambda __th_7: xa_air_m4b_tramp_shani_ir(__th_7))(xa_air_m4b_tramp_par_sb_ir(__th_6))
                                                )(xa_air_m4b_tramp_try_unwind_ir(__th_5))
                                        )(xa_air_m4b_tramp_clo_ir(__th_4))
                                )(xa_air_m4b_tramp_cli_call_ir(__th_3))
                        )(xa_air_m4b_tramp_cli_helpers_ir(__th_2))
                )(xa_air_m4b_tramp_start_ir(__th_1))
        )(None)
    )

# Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
def xa_air_m4b_compile_init_program(cmod, top_fn, sst):
    initregs = [3, 14, 15]
    ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None)
    qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None)
    rquos = reverse(xa_cmod_xcmquos(qmod0))
    if (xa_list_len(rquos) >= 16):
        pi = xa_init_preintern_quotes(rquos, 0, 0, 0, None, qmod0)
        maxs = nth(0, pi)
        totw = nth(1, pi)
        wquos = nth(2, pi)
        smod2 = nth(3, pi)
        nslots0 = (3 + maxs)
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        objpfx = xa_cmod_xcmobjpfx(smod2)
        pbuf0 = xa_asm(None, label("xa_init_program"))
        pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0)
        pbuf2 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, pbuf1)
        pbuf3 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2)
        sst1 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf3), smod2), 4194304, sst)
        sst2 = xa_init_stream_par_quotes(wquos, totw, 0, xa_cmod_o2_p(smod2), smod2, 4194304, sst1)
        fbuf = xa_asm(None, call("rt_freeze_const_globals"))
        topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
        tpr = xa_emit_init_topcode(topcode, True, smod2, fbuf)
        smod2b = tail(tpr)
        tbuf = xa_rt_epi_onto(head(tpr))
        sst3 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), 4194304, sst2)
        smod3 = xa_cmod_upd(smod2b, _code, None)
        return cons(smod3, sst3)
    else:
        rq = xa_init_quotes_loop(rquos, ctx0, qmod0)
        ctx2 = head(rq)
        qmod1 = tail(rq)
        quocode = reverse(xa_cmod_xcmcode(qmod1))
        smod2 = xa_cmod_upd(qmod1, _code, None)
        objpfx = xa_cmod_xcmobjpfx(smod2)
        nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2))
        nslots = (al_wrap((nslots0 + 1)) if al_num_eq((nslots0 & 1), 0) else nslots0)
        buf = xa_asm(None, label("xa_init_program"))
        buf_2 = xa_rt_pro_with(nslots, 0, buf)
        buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2)
        buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3)
        buf_5 = xa_rev_prepend(quocode, buf_4)
        buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"))
        topcode = (None if (xa_cmod_xcmtops(smod2) is None) else xa_asm(None, call(("xfn_" + top_fn))))
        tpr = xa_emit_init_topcode(topcode, True, smod2, buf_6)
        smod2b = tail(tpr)
        buf_7 = xa_rt_epi_onto(head(tpr))
        opt = xa_peephole_for_mod(reverse(buf_7), smod2b)
        sst2 = xa_stream_add_ir(opt, 4194304, sst)
        smod3 = xa_cmod_upd(smod2b, _code, None)
        return cons(smod3, sst2)

# Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
def xa_air_m4b_bclo_target_fns(refs, tbl, acc):
    if (refs is None):
        return acc
    else:
        hit = xa_sb_get(head(refs), tbl)
        if (hit is None):
            return xa_air_m4b_bclo_target_fns(tail(refs), tbl, acc)
        else:
            return xa_air_m4b_bclo_target_fns(tail(refs), tbl, cons(nth(0, tail(hit)), acc))

# Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
def xa_air_m4b_merge_bclos_loop(xs, seen, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (xa_sb_get(x, seen) is None):
            return xa_air_m4b_merge_bclos_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_m4b_merge_bclos_loop(tail(xs), seen, acc)

# Merge two builtin-closure reference lists without duplicates.
def xa_air_m4b_merge_bclos(a, b):
    return xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), {}, None)

# Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
def xa_air_m4b_extra_roots_opts(cmod, bclo_refs, bclo_tbl, uses_jit_p):
    r0a = [
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_b_format_sexp",
        "rt_write_cstr",
        "rt_write_all",
        "rt_b_string_to_number",
        "rt_b_number_to_string",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_b_car",
        "rt_apply_list",
        "rt_cstr_to_num",
        "rt_w2s_cstr_len",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_env_telemetry",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result",
        "rt_print_profile"
    ]
    r0 = (
        cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
        if al_truthy(uses_jit_p)
        else r0a
    )
    r1 = (r0 if (xa_cmod_xcmbigord(cmod) is None) else cons("rt_cstr_to_num", r0))
    r2 = (
        r1
        if (xa_cmod_xcmquos(cmod) is None)
        else cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", r1))))
    )
    return xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, r2)

# Wrapper returning M4b non-JIT runtime tree-shaking roots.
def xa_air_m4b_extra_roots(cmod, bclo_refs, bclo_tbl):
    return xa_air_m4b_extra_roots_opts(cmod, bclo_refs, bclo_tbl, None)

# Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
# `rt-names` is the name -> t membership map of the kept runtime routines.
def xa_air_m4b_nonjit_stubs_ir(rt_names):
    a0 = None
    a1 = (
        xa_asm(a0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall())
        if (xa_sb_has_p("rt_sandbox_worker_main", rt_names) is None)
        else a0
    )
    a2 = (
        xa_asm(a1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall())
        if (xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names) is None)
        else a1
    )
    a3 = (
        xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
        if (xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names) is None)
        else a2
    )
    return reverse(a3)

# Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
def xa_air_m4b_jit_err_i64_stubs(i, acc):
    if (i > 15):
        return acc
    else:
        return xa_air_m4b_jit_err_i64_stubs((i + 1), xa_asm(acc, label(("rt_err_i64_r" + str(i))), jmp("rt_err_not_num")))

# Emit legacy-JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
def xa_air_m4b_jit_compat_ir():
    return reverse(
        xa_air_m4b_jit_err_i64_stubs(0, xa_asm(
            None,
            label("rt_bytes_notstr"),
            jmp("rt_err_not_str"),
            label("rt_f64_xmm0_to_int"),
            movq_rx(1, 0),
            shr_ri(1, 52),
            and_ri(1, 2047),
            cmp_ri(1, 2047),
            jcc("e", "rt_err_type"),
            cvttsd2si_rx(7, 0),
            mov_ri(1, 1),
            shl_ri(1, 63),
            cmp_rr(7, 1),
            jcc("ne", "rt_i64_to_val"),
            movq_rx(1, 0),
            mov_ri(2, 50144),
            shl_ri(2, 48),
            cmp_rr(1, 2),
            jcc("ne", "rt_err_type"),
            jmp("rt_i64_to_val")
        ))
    )

# Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
def xa_air_m4b_dedup_refs_loop(xs, seen, acc):
    if (xs is None):
        return cons(seen, acc)
    else:
        x = head(xs)
        if (stringp(x) and (xa_sb_get(x, seen) is None)):
            return xa_air_m4b_dedup_refs_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_m4b_dedup_refs_loop(tail(xs), seen, acc)

# Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
# -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
def xa_air_m4b_par_fused_chunk_loop(hfuncs, data_kinds, fn_lbl_map, data_map, bclo_tbl, mod, sst, sdefs, target, jit_p, bclo_seen, bclo_acc, rt_seen, rt_acc, pctx):
    if (hfuncs is None):
        return [mod, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc]
    else:
        afn1 = xa_air_opt_h_fn(head(hfuncs))
        afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds)
        afn3 = xa_air_opt_l_fn(afn2)
        afn4 = (afn3 if (pctx is None) else xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)))
        blks = xa_air_fn_blocks(afn3)
        nb = xa_air_v_nblks(blks)
        fn_refs = (None if al_truthy(jit_p) else xa_air_rt_shake_scan_blks(blks, 0, nb, None))
        br = (
            cons(bclo_seen, bclo_acc)
            if al_truthy(jit_p)
            else xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        )
        nb_seen = head(br)
        nb_acc = tail(br)
        jit1 = (
            jit_p
            if al_truthy(jit_p)
            else al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                lambda: al_or(xa_air_rt_any_jit_ref_p(fn_refs), lambda: xa_air_rt_any_jit_ref_p(nb_acc))
            )
        )
        rr = (
            cons(rt_seen, rt_acc)
            if al_truthy(jit1)
            else xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        )
        res = xa_be_x64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod, None, None, target)
        if al_truthy(xa_air_err_p(res)):
            raise RuntimeError(tail(res))
        else:
            payload = tail(res)
            ir_list = nth(0, payload)
            new_mod = nth(1, payload)
            opt = xa_peephole_o2(ir_list)
            streamed = xa_par_stream_fn(opt, sst, sdefs)
            nsst = head(streamed)
            nsdefs = tail(streamed)
            return xa_air_m4b_par_fused_chunk_loop(tail(hfuncs), data_kinds, fn_lbl_map, data_map, bclo_tbl, xa_par_reset_code(new_mod), nsst, nsdefs, target, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx)

# Whether source-level instrumentation requires preserving M4b calls as written.
def xa_air_m4b_no_inline_p(cmod, prof):
    return (prof if al_truthy(prof) else al_or(xa_cmod_trace_fn(cmod), lambda: xa_cmod_contracts_p(cmod)))

# Find private inlinees using the legacy 95-node AST screen, without admitting a self-recursive peel.
def xa_air_m4b_inline_candidates(names, funs, counts, utbl, acc):
    if (names is None):
        return acc
    else:
        name = head(names)
        count = xa_o2_cc_get(name, counts)
        rec = xa_sb_get_val(name, funs)
        body = nth(3, rec)
        uniq = tail(xa_uq_utbl_get(name, utbl))
        cost = (
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
            if ((count > 0) and
                (count <= 3) and
                (nth(1, rec) <= 6) and
                pairp(body) and
                (tail(body) is None) and
                (uniq is None))
            else None
        )
        return xa_air_m4b_inline_candidates(tail(names), funs, counts, utbl, (
            map_put(acc, name, count)
            if (al_truthy(cost) and al_num_eq(nth(1, cost), 0) and (al_num_eq(count, 1) or (head(cost) <= 35)))
            else acc
        ))

# Reuse the legacy call-site cost estimate. Dead-definition removal separately proves there are no references.
def xa_air_m4b_inline_plan(cmod):
    locals = xa_cmod_xcmlocals(cmod)
    names = xa_cmod_xcmfunord(cmod)
    exports = xa_build_name_set(xa_cmod_xcmexports(cmod), None)
    private = xa_air_m4b_inline_private(names, locals, exports, None)
    if (private is None):
        return {}
    else:
        funs = xa_cmod_xcmfuns(cmod)
        counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, {}))
        return xa_air_m4b_inline_candidates(private, funs, counts, xa_cmod_utbl(cmod), {})

# Collect only private definitions which are not named in an explicit export list.
def xa_air_m4b_inline_private(names, locals, exports, acc):
    if (names is None):
        return reverse(acc)
    else:
        name = head(names)
        return xa_air_m4b_inline_private(tail(names), locals, exports, (
            cons(name, acc)
            if (al_truthy(xa_sb_get_val(name, locals)) and (not al_truthy(xa_sb_has_p(name, exports))))
            else acc
        ))

# Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
def xa_air_m4b_inline_safe_insts(insts, i, n, vt, kinds):
    if (i >= n):
        return True
    else:
        ins = al_at(insts, i)
        op = xa_air_inst_op(ins)
        return (
            (
                (
                    (
                        (
                            xa_air_m4b_inline_safe_insts(insts, al_wrap((i + 1)), n, vt, kinds)
                            if al_truthy(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(ins), kinds))
                            else None
                        )
                        if (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))
                        else None
                    )
                    if (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))
                    else None
                )
                if (not al_truthy(xa_air_v_is_consuming_p(ins)))
                else None
            )
            if (not (al_equal(op, "h.catch.enter") or
                al_equal(op, "h.catch.exit") or
                al_equal(op, "h.arena.enter") or
                al_equal(op, "h.arena.exit") or
                al_equal(op, "h.clo.new") or
                al_equal(op, "h.case") or
                al_equal(op, "call.clo") or
                al_equal(op, "h.mv.call") or
                (al_equal(op, "call.rt") and
                    al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins)))))))
            else None
        )

# Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
def xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, used, next):
    term = xa_air_blk_term(blk)
    args = xa_air_term_args(term)
    op = xa_air_term_op(term)
    sig = (xa_sb_get_val(xa_air_v_callee_name(args), sigs) if al_equal(op, "tailcall") else None)
    tret = (
        tail(nth(5, sig))
        if (al_truthy(sig) and (xa_list_len(sig) > 5) and pairp(nth(5, sig)))
        else "val"
    )
    if (not al_truthy(xa_air_v_tailcall_op_p(op))):
        return cons(blk, next)
    elif (al_truthy(sig) and
        (xa_air_term_attrs(term) is None) and
        al_num_eq(nth(1, sig), nrets) and
        ((al_num_eq(nrets, 1) and al_equal(tret, head(rets))) or
            ((nrets > 1) and al_truthy(nth(4, sig))))):
        fr = xa_air_m4b_inline_results(rets, used, next, None)
        dsts = head(fr)
        c = xa_air_mk_inst(
            dsts,
            "call",
            args,
            None,
            xa_air_term_src(term),
            ([["mv-exact", True]] if (nrets > 1) else None)
        )
        insts = xa_air_blk_insts(blk)
        ni = xa_air_list_to_vec(reverse(cons(c, xa_air_opt_vec_to_rev_list(insts, 0, al_len(insts), None))))
        ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(dsts, None), xa_air_term_src(term), None)
        return cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                ret,
                xa_air_blk_attrs(blk)
            ),
            tail(fr)
        )
    else:
        return None

# Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
def xa_air_m4b_inline_results(rets, used, next, acc):
    if (rets is None):
        return cons(reverse(acc), next)
    else:
        fr = xa_air_opt_fresh_var("inlret", next, used)
        return xa_air_m4b_inline_results(tail(rets), used, tail(fr), cons([head(fr), head(rets)], acc))

# Project SSA variables from a fixed-width result list.
def xa_air_m4b_inline_result_ops(dsts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_result_ops(tail(dsts), cons([sym("var"), head(head(dsts))], acc))

# Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
def xa_air_m4b_inline_callee_blocks(blocks, i, n, vt, kinds, sigs, nrets, rets, next, acc):
    if (i >= n):
        return reverse(acc)
    else:
        blk = al_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        term = xa_air_blk_term(blk)
        op = xa_air_term_op(term)
        if ((not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler"))) and
            al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) and
            al_truthy(xa_air_m4b_inline_safe_insts(ins, 0, al_len(ins), vt, kinds)) and
            al_truthy((
                (
                    al_bool((xa_air_term_attrs(term) is None)) and
                    al_bool(al_num_eq(xa_list_len(xa_air_term_args(term)), nrets))
                )
                if al_equal(op, "ret")
                else (
                    True
                    if al_equal(op, "jump")
                    else (
                        True
                        if al_equal(op, "br")
                        else (
                            True
                            if al_equal(op, "switch")
                            else (True if al_equal(op, "trap") else xa_air_v_tailcall_op_p(op))
                        )
                    )
                )
            ))):
            r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next)
            if al_truthy(r):
                return xa_air_m4b_inline_callee_blocks(blocks, al_wrap((i + 1)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc))
            else:
                return None
        else:
            return None

# Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
def xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, acc):
    if (fns is None):
        return acc
    else:
        fn = head(fns)
        name = xa_air_fn_name(fn)
        sig = (xa_sb_get_val(name, sigs) if (name in plan) else None)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        rets = xa_air_fn_rets(fn)
        nrets = (nth(1, sig) if al_truthy(sig) else 0)
        new = (
            xa_air_m4b_inline_callee_blocks(blocks, 0, nb, xa_air_fn_valtbl(fn), kinds, sigs, nrets, rets, 0, None)
            if (al_truthy(sig) and
                (nrets > 0) and
                al_num_eq(xa_list_len(rets), nrets) and
                (al_num_eq(nrets, 1) or al_truthy(nth(4, sig))) and
                (nb <= 16) and
                al_num_eq(xa_air_fn_caps(fn), 0) and
                (not al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn))) and
                al_truthy(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn))))
            else None
        )
        return xa_air_m4b_inline_air_candidates(tail(fns), plan, sigs, kinds, (
            map_put(acc, name, xa_air_opt_rebuild_fn(fn, xa_air_list_to_vec(new)))
            if al_truthy(new)
            else acc
        ))

# Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
def xa_air_m4b_inline_call_candidate(ins, caller, candidates):
    args = xa_air_inst_args(ins)
    name = (xa_air_v_callee_name(args) if al_equal(xa_air_inst_op(ins), "call") else None)
    cand = (
        candidates.get(name)
        if (al_truthy(name) and (not al_equal(name, xa_air_fn_name(caller))))
        else None
    )
    attrs = xa_air_inst_attrs(ins)
    dsts = xa_air_inst_dsts(ins)
    vt = xa_air_fn_valtbl(caller)
    if (al_truthy(cand) and
        ((attrs is None) or al_equal(attrs, [["mv-exact", True]])) and
        (not al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique"))) and
        (not al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, vt))) and
        al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand))) and
        al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(cand), vt))):
        return cand
    else:
        return None

# Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
def xa_air_m4b_inline_block(ins, i, n, cur_name, params, attrs, term, caller, candidates, acc, ctx):
    if (i >= n):
        return [
            cons(xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(acc)), term, attrs), nth(4, ctx)),
            nth(0, ctx),
            nth(1, ctx),
            nth(2, ctx),
            nth(3, ctx),
            nth(5, ctx)
        ]
    else:
        site = al_at(ins, i)
        cand = (xa_air_m4b_inline_call_candidate(site, caller, candidates) if (nth(5, ctx) < 3) else None)
        if (cand is None):
            return xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, cur_name, params, attrs, term, caller, candidates, cons(site, acc), ctx)
        else:
            blocks = xa_air_fn_blocks(cand)
            src = xa_air_inst_src(site)
            abn = xa_air_opt_h_inline_alloc_bnames(blocks, 0, al_len(blocks), nth(2, ctx), nth(3, ctx), {})
            bmap = nth(2, abn)
            post = xa_air_opt_fresh_var("inljoin", nth(1, abn), nth(0, abn))
            entry = bmap.get(xa_air_blk_name(al_at(blocks, 0)))
            args = tail(xa_air_inst_args(site))
            bp = xa_air_opt_h_inline_bind_params(
                xa_air_fn_params(cand),
                args,
                src,
                nth(0, ctx),
                xa_air_fn_valtbl(caller),
                nth(1, ctx),
                {},
                acc,
                0
            )
            jmp = xa_air_mk_term("jump", [[sym("blk-ref"), entry, None]], src, None)
            pre = xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(nth(4, bp))), jmp, attrs)
            crpo = head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)))
            cl = xa_air_opt_h_inline_clone_blks_rpo(
                crpo,
                blocks,
                bmap,
                head(post),
                src,
                nth(0, bp),
                nth(1, bp),
                nth(2, bp),
                nth(3, bp),
                0,
                {}
            )
            out = xa_air_m4b_inline_clones(nth(5, cl), 0, nth(4, cl), cons(pre, nth(4, ctx)))
            post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), None)
            next = [
                nth(0, cl),
                nth(2, cl),
                map_put(nth(0, abn), head(post), True),
                tail(post),
                out,
                al_wrap((nth(5, ctx) + 1))
            ]
            return xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, head(post), post_params, None, term, caller, candidates, None, next)

# Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
def xa_air_m4b_inline_clones(blks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_m4b_inline_clones(blks, al_wrap((i + 1)), n, cons(blks.get(i), acc))

# Bind the original call result names, including all MV slots, on the continuation block.
def xa_air_m4b_inline_post_params(dsts, facts, acc):
    if (dsts is None):
        return reverse(acc)
    else:
        d = head(dsts)
        return xa_air_m4b_inline_post_params(tail(dsts), facts, cons([xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts], acc))

# Walk only original blocks and preserve the original function when no call was changed.
def xa_air_m4b_inline_blocks(blocks, i, n, caller, candidates, ctx):
    if (i >= n):
        if al_num_eq(nth(5, ctx), 0):
            return caller
        else:
            return xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(reverse(nth(4, ctx))))
    else:
        blk = al_at(blocks, i)
        ins = xa_air_blk_insts(blk)
        r = xa_air_m4b_inline_block(ins, 0, al_len(ins), xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), xa_air_blk_term(blk), caller, candidates, None, ctx)
        return xa_air_m4b_inline_blocks(blocks, al_wrap((i + 1)), n, caller, candidates, [nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(0, r), nth(5, r)])

# Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
def xa_air_m4b_inline_air_fns(fns, candidates, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        blocks = xa_air_fn_blocks(fn)
        nb = al_len(blocks)
        nf = xa_air_m4b_inline_blocks(blocks, 0, nb, fn, candidates, [xa_air_fn_valtbl(fn), 0, xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, {}), 0, None, 0])
        return xa_air_m4b_inline_air_fns(tail(fns), candidates, cons(nf, acc))

# Lower the whole module once to make cross-worker call replacement and dead-definition removal agree.
def xa_air_m4b_inline_module(cmod, top_fn, plan):
    sr = xa_air_l_scan_cmod(cmod, top_fn, None)
    sigs = (raise_err(tail(sr)) if al_truthy(xa_air_err_p(sr)) else nth(0, tail(sr)))
    defs = nth(1, tail(sr))
    n = xa_list_len(defs)
    pure_clo = xa_air_l_cmod_pure_clo_p(cmod, True)
    hd = (
        xa_air_merge_lower_chunks(pmap_vec(
            xa_air_par_lower_chunk,
            xa_air_split_chunks_loop(defs, 0, 8, al_wrap((n // 8)), (n % 8), 0, 1000000, sigs, top_fn, pure_clo, None, None, None)
        ), 0, None, None)
        if (n >= 64)
        else (
            lambda r:
                (raise_err(tail(r)) if al_truthy(xa_air_err_p(r)) else tail(r))
        )(xa_air_par_lower_chunk([0, defs, sigs, top_fn, pure_clo]))
    )
    fns = head(hd)
    data = tail(hd)
    kinds = xa_air_opt_h_inline_build_data_kinds(data, {})
    cands = xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, {})
    if al_num_eq(al_len(cands), 0):
        return None
    else:
        rw = xa_air_m4b_inline_air_fns(fns, cands, None)
        live = xa_air_m4b_inline_live_fns(rw, cands, {})
        shaken = xa_air_m4b_inline_shake_fns(rw, cands, live, {}, None)
        return cons(xa_air_mk_mod("module", data, head(shaken), ["target-independent"]), tail(shaken))

# Prove a private definition has no remaining direct call, tail call, or closure reference.
def xa_air_m4b_inline_live_name(op, args, candidates, live):
    if (al_truthy(xa_air_v_call_op_p(op)) or al_equal(op, "h.clo.new")):
        name = xa_air_v_callee_name(args)
        if (name in candidates):
            return map_put(live, name, True)
        else:
            return live
    else:
        return live

# Accumulate candidate references in one lowered instruction vector.
def xa_air_m4b_inline_live_insts(ins, i, n, candidates, live):
    if (i >= n):
        return live
    else:
        in_ = al_at(ins, i)
        return xa_air_m4b_inline_live_insts(ins, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_name(xa_air_inst_op(in_), xa_air_inst_args(in_), candidates, live))

# Include terminators so a surviving tail call keeps its target and closure metadata.
def xa_air_m4b_inline_live_blocks(blocks, i, n, candidates, live):
    if (i >= n):
        return live
    else:
        b = al_at(blocks, i)
        ins = xa_air_blk_insts(b)
        term = xa_air_blk_term(b)
        next = xa_air_m4b_inline_live_name(xa_air_term_op(term), xa_air_term_args(term), candidates, live)
        return xa_air_m4b_inline_live_blocks(blocks, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_insts(ins, 0, al_len(ins), candidates, next))

# Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
def xa_air_m4b_inline_live_fns(fns, candidates, live):
    if (fns is None):
        return live
    else:
        blocks = xa_air_fn_blocks(head(fns))
        return xa_air_m4b_inline_live_fns(tail(fns), candidates, xa_air_m4b_inline_live_blocks(blocks, 0, al_len(blocks), candidates, live))

# Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
def xa_air_m4b_inline_shake_fns(fns, candidates, live, dead, kept):
    if (fns is None):
        return cons(reverse(kept), dead)
    else:
        fn = head(fns)
        name = xa_air_fn_name(fn)
        if ((name in candidates) and
            (not (name in live)) and
            (not al_truthy(xa_fp_std_hook_p(name))) and
            (not al_truthy(xa_air_rt_jit_fn_name_p(name)))):
            return xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, map_put(dead, name, True), kept)
        else:
            return xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, dead, cons(fn, kept))

# Drop closure and backtrace data for the private definitions removed from codegen.
def xa_air_m4b_inline_keep_ord(names, dead, acc):
    if (names is None):
        return reverse(acc)
    else:
        return xa_air_m4b_inline_keep_ord(tail(names), dead, (acc if (head(names) in dead) else cons(head(names), acc)))

# Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
def xa_air_m4b_worker_cmod(mod, prof):
    return make_xa_cmod(
        None,
        None,
        xa_cmod_xcmid(mod),
        (xa_cmod_xcmfuns(mod) if al_truthy(prof) else None),
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmsyms(mod),
        None,
        xa_cmod_xcmstrs(mod),
        None,
        xa_cmod_xcmbigs(mod),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmprof(mod),
        xa_cmod_xcmobjpfx(mod),
        xa_cmod_xcmpure(mod),
        xa_cmod_o2_p(mod)
    )

# Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
# registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
def xa_air_m4b_par_fused_chunk(task):
    k = nth(0, task)
    base_id = nth(1, task)
    base_did = nth(2, task)
    chunk_defs = nth(3, task)
    cmodp = nth(4, task)
    fn_sigs = nth(5, task)
    fn_lbl_map0 = nth(6, task)
    top_fn = nth(7, task)
    wopts = nth(8, task)
    init_jit_p = nth(0, wopts)
    prof = nth(1, wopts)
    inline_p = nth(2, wopts)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, True, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        raise RuntimeError(tail(lr))
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_map = xa_air_build_data_map_loop(chunk_data, {})
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        hfuncs1 = (xa_air_opt_h_known_clo_local(hfuncs) if al_truthy(inline_p) else hfuncs)
        objpfx = xa_cat3("_c", str(k), "_")
        fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, 0)
        m0a = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            None
        )
        m0 = xa_cmod_upd(
            m0a,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        )
        bclo_tbl = ({} if al_truthy(init_jit_p) else xa_air_rt_bclo_table())
        target = xa_air_ra_target_x64()
        pctx = (None if (prof is None) else cons(xa_cmod_xcmfuns(m0), top_fn))
        res = xa_air_m4b_par_fused_chunk_loop(hfuncs1, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, {}, None, {}, None, pctx)
        mf = nth(0, res)
        csst = nth(1, res)
        sdefs = nth(2, res)
        jit0 = nth(3, res)
        bseen0 = nth(4, res)
        bacc0 = nth(5, res)
        rt_refs = nth(6, res)
        b1 = (
            cons(bseen0, bacc0)
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        )
        b2 = (
            b1
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1))
        )
        b3 = (
            b2
            if al_truthy(jit0)
            else xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
        )
        bclos = (None if al_truthy(jit0) else reverse(tail(b3)))
        jit_f = (jit0 if al_truthy(jit0) else xa_air_rt_any_jit_ref_p(bclos))
        cpos0 = head(csst)
        cpad = xa_align16_pad(cpos0)
        cpos = al_wrap((cpos0 + cpad))
        cacc = xa_push_nops(cpad, nth(2, csst))
        packed = xa_par_pack_cacc(cacc, 0, None, None)
        pchunk = [
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            xa_cmod_xcmquos(mf),
            xa_cmod_xcmdata(mf)
        ]
        return [pchunk, jit_f, bclos, (None if al_truthy(jit_f) else rt_refs)]

# Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
def xa_air_m4b_unpack_fused_loop(raw_vec, idx, n, chunks_rev, jit_p, bseen, bacc, rseen, racc, has_quos_p):
    if (idx >= n):
        return [xa_air_list_to_vec(reverse(chunks_rev)), jit_p, reverse(bacc), racc, has_quos_p]
    else:
        it = al_at(raw_vec, idx)
        pch = nth(0, it)
        cjit = nth(1, it)
        cbclos = nth(2, it)
        crefs = nth(3, it)
        njit = (jit_p if al_truthy(jit_p) else cjit)
        nhq = (has_quos_p if al_truthy(has_quos_p) else al_bool((not (nth(9, pch) is None))))
        br = (cons(bseen, bacc) if al_truthy(njit) else xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc))
        rr = (cons(rseen, racc) if al_truthy(njit) else xa_air_m4b_dedup_refs_loop(crefs, rseen, racc))
        return xa_air_m4b_unpack_fused_loop(raw_vec, al_wrap((idx + 1)), n, cons(pch, chunks_rev), njit, head(br), tail(br), head(rr), tail(rr), nhq)

# Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
# runtime when the program can JIT, else the routines its references reach plus element 4, the kept-name set.
def xa_air_m4b_select_rt_raw(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl):
    if al_truthy(uses_jit_p):
        return xa_air_rt_full_raw_and_lbl_map()
    else:
        er0 = xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, None)
        extra_roots = (
            cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", er0))))
            if al_truthy(has_quos_p)
            else er0
        )
        r1 = xa_air_rt_shaken_raw_from_refs("x86-64", u_refs, extra_roots)
        nm1 = xa_air_rt_rform_names_map(nth(1, r1), {})
        if (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", nm1)) and
            (not al_truthy(xa_sb_has_p("rt_sandbox_worker_main", nm1)))):
            r2 = xa_air_rt_shaken_raw_from_refs("x86-64", u_refs, cons("rt_sandbox_worker_main", extra_roots))
            return xa_append_fast(r2, [xa_air_rt_rform_names_map(nth(1, r2), {})])
        else:
            return xa_append_fast(r1, [nm1])

# M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
# stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
# collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
def xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p):
    bclo_tbl = xa_air_rt_bclo_table()
    raw = xa_air_m4b_select_rt_raw(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl)
    rt_data = nth(0, raw)
    rt_rforms = nth(1, raw)
    rt_fn_lbl_map = nth(3, raw)
    sst0 = xa_stream_new((xa_elf_air_jit_code_off() if al_truthy(jit_note_p) else 176), None)
    sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, sst0)
    sst1 = (
        xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
        if al_truthy(uses_jit_p)
        else (
            lambda stubs:
                (sst1a if (stubs is None) else xa_stream_add_ir(stubs, 4194304, sst1a))
        )(xa_air_m4b_nonjit_stubs_ir(nth(4, raw)))
    )
    rt_dm = xa_be_x64_build_data_map_loop(rt_data, {})
    rpr = xa_air_par_lower_compile_rt(rt_rforms, "x86-64", nth(2, raw), (None if al_truthy(uses_jit_p) else bclo_tbl), rt_data, rt_fn_lbl_map, rt_dm, cmod0b, sst1)
    cmod0d = nth(0, rpr)
    sst2 = nth(1, rpr)
    bclo_refs = (
        map_keys(bclo_tbl)
        if al_truthy(uses_jit_p)
        else xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), rt_data, cmod0b, bclo_tbl))
    )
    jit_syms = (
        (
            lambda rt_data0:
                (
                    lambda def_lbls:
                        xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
                )(xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", True, nth(1, sst2))))
        )(xa_air_m4b_rt_data_opts(bclo_refs, None))
        if al_truthy(uses_jit_p)
        else None
    )
    return [cmod0d, sst2, bclo_refs, jit_syms]

# Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
def xa_air_m4b_par_vhl_chunk(task):
    base_did = nth(0, task)
    chunk_defs = nth(1, task)
    fn_sigs = nth(2, task)
    top_fn = nth(3, task)
    st0 = xa_air_l_mk_st(fn_sigs, {}, None, base_did)
    st0a = xa_air_l_st_set_opts(st0, True, None, None, top_fn)
    lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
    if al_truthy(xa_air_err_p(lr)):
        return lr
    else:
        hfuncs = head(tail(lr))
        chunk_data = tail(tail(lr))
        data_kinds = xa_air_h2l_build_data_kinds(chunk_data, {})
        lfuncs = xa_air_par_vhl_list(hfuncs, data_kinds, None, None)
        return xa_air_ok(cons(lfuncs, chunk_data))

# M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
# !caps: (!jit !io !try)
def xa_air_m4b_stage1_user(forms, caps_str, shk, pure, o2):
    cmod0 = xa_air_prep_cmod_opts(forms, caps_str, shk, None, pure, o2, None, None, True)
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    sb = xa_cmod_sandbox_p(cmod0)
    verify_p = (sb if al_truthy(sb) else al_bool((not (xa_cmod_caps(cmod0) is None))))
    par_p = (al_bool((sb is None)) and (al_bool((verify_p is None)) and al_bool((n_f0 >= 160))))
    res_pr = (
        (
            lambda sr:
                (
                    raise_err(tail(sr))
                    if al_truthy(xa_air_err_p(sr))
                    else (
                        lambda fn_sigs:
                            (
                                lambda defs:
                                    (
                                        lambda n_defs:
                                            (
                                                lambda nworkers:
                                                    (
                                                        lambda qd:
                                                            (
                                                                lambda rd:
                                                                    (
                                                                        lambda tasks:
                                                                            (
                                                                                lambda res_vec:
                                                                                    (
                                                                                        lambda mpr:
                                                                                            (
                                                                                                lambda lfuncs:
                                                                                                    (
                                                                                                        lambda mod_data:
                                                                                                            (
                                                                                                                lambda fn_lbl_map:
                                                                                                                    (
                                                                                                                        lambda cmod0b:
                                                                                                                            (
                                                                                                                                lambda data_map:
                                                                                                                                    (
                                                                                                                                        lambda lmod:
                                                                                                                                            [fn_lbl_map, cmod0b, data_map, lmod]
                                                                                                                                    )(xa_air_mk_mod("module", mod_data, lfuncs, ["target-independent"]))
                                                                                                                            )(xa_air_build_data_map_loop(mod_data, {}))
                                                                                                                    )(xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0))
                                                                                                            )(xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0))
                                                                                                    )(tail(mpr))
                                                                                            )(head(mpr))
                                                                                    )(xa_air_merge_lower_chunks(res_vec, 0, None, None))
                                                                            )(pmap_vec(xa_air_m4b_par_vhl_chunk, tasks))
                                                                    )(xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, None, None, None, None))
                                                            )((n_defs % nworkers))
                                                    )(al_div(n_defs, nworkers))
                                            )(8)
                                    )(xa_list_len(defs))
                            )(nth(1, tail(sr)))
                    )(nth(0, tail(sr)))
                )
        )(xa_air_l_scan_cmod(cmod0, top_fn, None))
        if al_truthy(par_p)
        else (
            lambda lr:
                (
                    lambda hmod:
                        (
                            lambda hfuncs0:
                                (
                                    lambda mod_data:
                                        (
                                            lambda fn_lbl_map:
                                                (
                                                    lambda cmod0b:
                                                        (
                                                            lambda data_map:
                                                                (lambda lmod: [fn_lbl_map, cmod0b, data_map, lmod])(xa_air_opt_compile_hmod(None, hmod))
                                                        )(xa_air_build_data_map_loop(mod_data, {}))
                                                )(xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0))
                                        )(xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0))
                                )(xa_air_mod_data(hmod))
                        )(xa_air_mod_funcs(hmod))
                )((raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr)))
        )(xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None]))
    )
    fn_lbl_map = nth(0, res_pr)
    cmod0b = nth(1, res_pr)
    data_map = nth(2, res_pr)
    lmod = nth(3, res_pr)
    uses_jit_p = xa_air_rt_mod_uses_jit_p(lmod)
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    return [top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0]

# M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
# compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
def xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p):
    u_refs = (
        None
        if (al_truthy(uses_jit_p) or (lmod is None))
        else xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)
    )
    return xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, None, jit_note_p)

# M4b Stage 2: select full or shaken AIR runtime, emit trampolines + compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
def xa_air_m4b_stage2_rt(lmod, cmod0b, uses_jit_p, bclo_refs0):
    return xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, None)

# True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
# so it carries the `M4B_X64_JIT_V01` ELF note that `alien --backend air-m4b --jit-aln` requires.
# Get the named export's membership without rebuilding the full ordered exports list.
def xa_air_m4b_jit_note_p(uses_jit_p, cmod):
    return (
        (
            (
                (
                    lambda exports:
                        (
                            al_bool((xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(cmod)) is None))
                            if (exports is None)
                            else xa_str_in_list_p("xa-jit-compile", exports)
                        )
                )(xa_cmod_xcmexports(cmod))
                if al_truthy(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(cmod)))
                else None
            )
            if al_truthy(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(cmod)))
            else None
        )
        if al_truthy(uses_jit_p)
        else None
    )

# M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
def xa_air_m4b_stage3_compile(lfuncs, fn_lbl_map, data_map, cmod0d, top_fn, sst2):
    f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None)
    fpr = xa_air_par_compile_fns(head(f_sp), None, fn_lbl_map, data_map, cmod0d, None, sst2)
    cmod1 = xa_cmod_upd(head(fpr), _code, None)
    sst3 = tail(fpr)
    tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None)
    ipr = xa_air_m4b_compile_init_program(head(tpr), top_fn, sst3)
    modf = head(ipr)
    sstf = xa_air_stream_irs(tail(tpr), tail(ipr))
    return cons(modf, sstf)

# Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
# `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn):
    return xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, True), prof)

# Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
# it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
# Select the compiled image only when the inlining delta stays below 1% of the original ELF size.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf(cmod, prof):
    verify_p = al_or(xa_cmod_sandbox_p(cmod), lambda: al_bool((not (xa_cmod_caps(cmod) is None))))
    enabled = (
        (
            al_bool((not al_truthy(verify_p))) and
            al_bool((not al_truthy(xa_air_m4b_no_inline_p(cmod, prof))))
        )
        if al_truthy(xa_cmod_o2_p(cmod))
        else None
    )
    plan = (xa_air_m4b_inline_plan(cmod) if al_truthy(enabled) else {})
    baseline = xa_compile_air_m4b_cmod_elf_plan(cmod, prof)
    alt = (None if al_num_eq(al_len(plan), 0) else xa_air_m4b_inline_elf(cmod, plan))
    if (al_truthy(alt) and ((head(alt) * 100) <= (head(baseline) * 101))):
        return alt
    else:
        return baseline

# Compile the rewritten module with the normal M4b runtime and codegen stages.
def xa_air_m4b_inline_elf(cmod, plan):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0)
    rw = xa_air_m4b_inline_module(cmod, top_fn, plan)
    if (rw is None):
        return None
    else:
        ord = xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), tail(rw), None)
        next = xa_cmod_upd(cmod, _funord, ord)
        return xa_air_m4b_finish_hmod(next, top_fn, None, True, True, head(rw))

# Emit the unchanged M4b pipeline for normal builds and as the size-guard reference.
# !caps: (!jit !try)
def xa_compile_air_m4b_cmod_elf_plan(cmod0, prof):
    top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0)
    n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))))
    sb = xa_cmod_sandbox_p(cmod0)
    verify_p = (sb if al_truthy(sb) else al_bool((not (xa_cmod_caps(cmod0) is None))))
    no_inl = xa_air_m4b_no_inline_p(cmod0, prof)
    inline_p = (
        (al_bool((no_inl is None)) and al_bool((verify_p is None)))
        if al_truthy(xa_cmod_o2_p(cmod0))
        else None
    )
    par_fused_p = (al_bool((sb is None)) and (al_bool((verify_p is None)) and al_bool((n_f0 >= 64))))
    if al_truthy(par_fused_p):
        fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
        sr = xa_air_l_scan_cmod(cmod0, top_fn, None)
        if al_truthy(xa_air_err_p(sr)):
            raise RuntimeError(tail(sr))
        else:
            fn_sigs = nth(0, tail(sr))
            d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None)
            defs = head(d_sp)
            top_defs = tail(d_sp)
            funs0 = xa_cmod_xcmfuns(cmod0)
            pre_jit_p = (
                al_bool((not (xa_sb_get("xa-jit-compile", funs0) is None))) or
                (
                    al_bool((not (xa_sb_get("xa-jit-compile-sandbox", funs0) is None))) or
                    (
                        al_bool((not (xa_sb_get("xa_jit_compile", funs0) is None))) or
                        al_bool((not (xa_sb_get("xa_jit_compile_sandbox", funs0) is None)))
                    )
                )
            )
            nworkers = (8 if (n_f0 >= 160) else 4)
            cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0))
            cmodw = xa_air_m4b_worker_cmod(cmodp, prof)
            id0 = xa_cmod_xcmid(cmodp)
            wopts = [pre_jit_p, prof, inline_p]
            tasks = xa_air_split_fused_chunks_loop(defs, 0, nworkers, 0, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None)
            raw_vec = pmap_vec(xa_air_m4b_par_fused_chunk, tasks)
            top_raw = (
                None
                if (top_defs is None)
                else xa_air_m4b_par_fused_chunk([
                    nworkers,
                    (id0 + ((nworkers + 1) * 10000000)),
                    ((nworkers + 1) * 1000000),
                    top_defs,
                    cmodw,
                    fn_sigs,
                    fn_lbl_map0,
                    top_fn,
                    wopts
                ])
            )
            unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, al_len(raw_vec), None, pre_jit_p, {}, None, {}, None, None)
            unp = (
                unp0
                if (top_raw is None)
                else (
                    lambda t_unp:
                        (
                            lambda tj:
                                (
                                    lambda tb:
                                        (
                                            lambda tr:
                                                [nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
                                        )((None if al_truthy(tj) else xa_append_fast(nth(3, t_unp), nth(3, unp0))))
                                )((None if al_truthy(tj) else xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0))))
                        )(nth(1, t_unp))
                )(xa_air_m4b_unpack_fused_loop([top_raw], 0, 1, None, nth(1, unp0), {}, None, {}, None, nth(4, unp0)))
            )
            user_res_vec = nth(0, unp)
            top_cres = (None if (top_raw is None) else nth(0, top_raw))
            jit_chunks = nth(1, unp)
            chunk_bclos = nth(2, unp)
            u_refs = nth(3, unp)
            has_quos_p = nth(4, unp)
            cmod_bclos = (None if al_truthy(jit_chunks) else xa_air_rt_collect_bclo_refs(None, cmodp))
            bclo_refs0 = (None if al_truthy(jit_chunks) else xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos))
            uses_jit_p = (jit_chunks if al_truthy(jit_chunks) else xa_air_rt_any_jit_ref_p(bclo_refs0))
            jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp)
            cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + 100000000))
            s2 = xa_air_m4b_stage2_rt_from_refs(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p)
            cmod0d = nth(0, s2)
            sst2 = nth(1, s2)
            bclo_refs = nth(2, s2)
            jit_syms = nth(3, s2)
            pos0 = head(sst2)
            pad0 = xa_align16_pad(pos0)
            pos0a = al_wrap((pos0 + pad0))
            acc0a = xa_push_nops(pad0, nth(2, sst2))
            fpr = xa_par_merge_chunks_opts(user_res_vec, 0, cmod0d, 4194304, pos0a, nth(1, sst2), acc0a, xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), True)
            cmod1a = xa_cmod_upd(head(fpr), _code, None)
            cmod1 = (cmod1a if (top_cres is None) else xa_air_merge_chunk_cmod(top_cres, cmod1a))
            sst3 = tail(fpr)
            ipr = xa_air_m4b_compile_init_program(cmod1, top_fn, sst3)
            modf = head(ipr)
            sstf0 = tail(ipr)
            sstf = (sstf0 if (top_cres is None) else xa_air_append_chunk_code(top_cres, 4194304, sstf0))
            bclo_refs_f = (
                bclo_refs
                if al_truthy(uses_jit_p)
                else xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
            )
            rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms)
            udata = xa_build_user_data(modf)
            return xa_stream_finish_elf_opts(
                sstf,
                rtdata,
                udata,
                0,
                (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
            )
    else:
        lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, ["module", True, None])
        hmod = (raise_err(tail(lr)) if al_truthy(xa_air_err_p(lr)) else tail(lr))
        return xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod)

# Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
def xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod):
    fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn)
    hfuncs0 = xa_air_mod_funcs(hmod)
    mod_data = xa_air_mod_data(hmod)
    fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0)
    cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0)
    data_map = xa_air_build_data_map_loop(mod_data, {})
    hfuncs1 = (
        xa_air_opt_h_inline_m4b_fns(hfuncs0, xa_air_opt_h_inline_build_data_kinds(mod_data, {}))
        if al_truthy(inline_p)
        else hfuncs0
    )
    hmod1 = (
        xa_air_mk_mod(xa_air_mod_name(hmod), mod_data, hfuncs1, xa_air_mod_attrs(hmod))
        if al_truthy(inline_p)
        else hmod
    )
    lmod0 = xa_air_opt_compile_hmod_opts(None, hmod1, (inline_p if al_truthy(inline_p) else no_inl))
    lmod = (
        lmod0
        if (prof is None)
        else xa_air_mk_mod(
            xa_air_mod_name(lmod0),
            xa_air_mod_data(lmod0),
            xa_air_attach_prof_fids_loop(xa_air_mod_funcs(lmod0), xa_cmod_xcmfuns(cmod0b), top_fn, None),
            xa_air_mod_attrs(lmod0)
        )
    )
    uses_jit_p = xa_air_rt_mod_uses_jit_p(lmod)
    jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b)
    bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b)
    s2 = xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p)
    cmod0d = nth(0, s2)
    sst2 = nth(1, s2)
    bclo_refs = nth(2, s2)
    jit_syms = nth(3, s2)
    ipr = xa_air_m4b_stage3_compile(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2)
    modf = head(ipr)
    sstf = tail(ipr)
    bclo_refs_f = (
        bclo_refs
        if al_truthy(uses_jit_p)
        else xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
    )
    rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms)
    udata = xa_build_user_data(modf)
    return xa_stream_finish_elf_opts(
        sstf,
        rtdata,
        udata,
        0,
        (("M4B_X64_" + "JIT_V01") if al_truthy(jit_note_p) else None)
    )

# Default-option M4b build (no profiling, contracts, or tracing).
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_full(forms, caps_str, shk, pure, o2):
    return xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)

# Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf_packed(forms):
    return xa_compile_air_m4b_elf_full(forms, "all", True, True, None)

# Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
# !caps: (!jit !io !try)
def xa_compile_air_m4b_elf(forms):
    packed = xa_compile_air_m4b_elf_packed(forms)
    return xa_chunks_to_hex_loop(tail(packed), None)

# Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
# no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
def xa_daemon_prefix():
    return None

# Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
# prefix is unused), so a portable-runtime compiler's daemon never reaches the legacy x86-64 pipeline.
# !caps: (!jit !io !try)
def xa_daemon_compile(forms, _pfx):
    return xa_compile_air_m4b_elf_packed(forms)

