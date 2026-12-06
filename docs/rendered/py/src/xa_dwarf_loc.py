# [Alien pure view (python) | 34 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Name of one parameter spec (a symbol, or `(name type ...)`), or nil for `&`-markers and destructuring patterns.
def xa_dwl_param_name(p):
    if symbolp(p):
        n = symbol_to_string(p)
        if (al_num_eq(al_len(n), 0) or al_num_eq(al_at(n, 0), 38)):
            return None
        else:
            return n
    elif (pairp(p) and symbolp(head(p))):
        return xa_dwl_param_name(head(p))
    else:
        return None

# True when a type-table parameter type is `f64` (aliases are already resolved there; a refinement keeps the base
# type at its head).
def xa_dwl_f64_type_p(ty):
    if stringp(ty):
        return al_equal(ty, "f64")
    elif symbolp(ty):
        return al_equal(symbol_to_string(ty), "f64")
    elif pairp(ty):
        return xa_dwl_f64_type_p(head(ty))
    else:
        return None

# True when function `name` has an `f64` parameter according to the type table `ftypes` (name -> `(ptypes . rtype)`).
def xa_dwl_f64_fn_p(name, ftypes):
    hit = (None if (ftypes is None) else xa_sb_get(name, ftypes))
    return ((xa_dwl_any_f64_p(head(tail(hit))) if pairp(tail(hit)) else None) if pairp(hit) else None)

# True when a parameter type list holds an `f64`.
def xa_dwl_any_f64_p(tys):
    if (not pairp(tys)):
        return None
    elif al_truthy(xa_dwl_f64_type_p(head(tys))):
        return True
    else:
        return xa_dwl_any_f64_p(tail(tys))

# Parameter names of the function table entry `rec`, or nil (none, or not describable).
def xa_dwl_params(rec):
    if (pairp(rec) and pairp(tail(rec)) and pairp(tail(tail(rec)))):
        return xa_dwl_params_loop(nth(2, rec), None)
    else:
        return None

# Collect the names of the parameter specs `ps`; nil as soon as one cannot be described.
def xa_dwl_params_loop(ps, acc):
    if (ps is None):
        return reverse(acc)
    elif (not pairp(ps)):
        return None
    else:
        n = xa_dwl_param_name(head(ps))
        if (n is None):
            return None
        else:
            return xa_dwl_params_loop(tail(ps), cons(n, acc))

# Mask of the registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are preserved,
# r12, r13, rbp and rsp pinned).
def xa_dwl_call_mask():
    return 4039

# Bit of hardware register `r`.
def xa_dwl_bit(r):
    return al_wrap((1 << (r & 63)))

# ModRM reg field extended by REX.R.
def xa_dwl_reg(m, rex):
    return (((m >> 3) & 7) | (0 if al_num_eq((rex & 4), 0) else 8))

# ModRM rm field extended by REX.B.
def xa_dwl_rm(m, rex):
    return ((m & 7) | (0 if al_num_eq((rex & 1), 0) else 8))

# Register in the low three opcode bits, extended by REX.B.
def xa_dwl_opreg(op, rex):
    return ((op & 7) | (0 if al_num_eq((rex & 1), 0) else 8))

# Write effect on the rm operand: its register when the operand is a register (mod 3), nothing for memory.
def xa_dwl_rm_write(m, rex):
    return [1, (xa_dwl_bit(xa_dwl_rm(m, rex)) if al_num_eq((m >> 6), 3) else 0)]

# Effect of the instruction `[i, end)` of `s` (decoded length known).
def xa_dwl_effect(s, i, end):
    return xa_dwl_eff_pfx(s, i, end)

# Skip legacy prefixes, then a REX byte, and classify the opcode.
def xa_dwl_eff_pfx(s, i, end):
    if (i >= end):
        return [4]
    else:
        b = al_at(s, i)
        if al_truthy(xa_dwc_legacy_pfx_p(b)):
            return xa_dwl_eff_pfx(s, al_wrap((i + 1)), end)
        elif ((b >= 64) and (b <= 79)):
            return xa_dwl_eff_op(s, al_wrap((i + 1)), end, b)
        else:
            return xa_dwl_eff_op(s, i, end, 0)

# ALU block `00`-`3F`: rows 0-6 write their destination, `cmp` (row 7) writes nothing.
def xa_dwl_eff_alu(op, m, rex):
    lo = (op & 7)
    if (lo >= 6):
        return [4]
    elif al_num_eq((op & 56), 56):
        return [1, 0]
    elif (lo < 2):
        return xa_dwl_rm_write(m, rex)
    elif (lo < 4):
        return [1, xa_dwl_bit(xa_dwl_reg(m, rex))]
    else:
        return [1, 1]

# Groups `F6`/`F7` (test, not, neg, mul/imul/div/idiv) and `FE`/`FF` (inc, dec, call, jmp, push) by ModRM reg `g`.
def xa_dwl_eff_grp(op, g, m, rex):
    if (op < 254):
        if (g < 2):
            return [1, 0]
        elif (g < 4):
            return xa_dwl_rm_write(m, rex)
        else:
            return [1, 5]
    elif (g < 2):
        return xa_dwl_rm_write(m, rex)
    elif (g < 4):
        return [3]
    elif (g < 6):
        return [0]
    elif al_num_eq(g, 6):
        return [1, 0]
    else:
        return [4]

# One-byte opcodes `40`-`FF`.
def xa_dwl_eff_1b(op, m, rex):
    w = al_bool((not al_num_eq((rex & 8), 0)))
    mod3 = al_bool(al_num_eq((m >> 6), 3))
    reg = xa_dwl_reg(m, rex)
    if ((op >= 80) and (op <= 87)):
        return [1, 0]
    elif ((op >= 88) and (op <= 95)):
        return [1, xa_dwl_bit(xa_dwl_opreg(op, rex))]
    elif (al_num_eq(op, 104) or
        al_num_eq(op, 106) or
        al_num_eq(op, 132) or
        al_num_eq(op, 133) or
        al_num_eq(op, 168) or
        al_num_eq(op, 169)):
        return [1, 0]
    elif (al_num_eq(op, 105) or al_num_eq(op, 107) or al_num_eq(op, 138) or al_num_eq(op, 141)):
        return [1, xa_dwl_bit(reg)]
    elif ((op >= 112) and (op <= 127)):
        return [1, 0]
    elif ((op >= 128) and (op <= 131)):
        if al_num_eq(((m >> 3) & 7), 7):
            return [1, 0]
        else:
            return xa_dwl_rm_write(m, rex)
    elif (al_num_eq(op, 134) or al_num_eq(op, 135)):
        return [1, (xa_dwl_bit(reg) | (xa_dwl_bit(xa_dwl_rm(m, rex)) if al_truthy(mod3) else 0))]
    elif al_num_eq(op, 136):
        return xa_dwl_rm_write(m, rex)
    elif al_num_eq(op, 137):
        if (al_truthy(mod3) and al_truthy(w)):
            return [2, xa_dwl_rm(m, rex), reg]
        else:
            return xa_dwl_rm_write(m, rex)
    elif al_num_eq(op, 139):
        if (al_truthy(mod3) and al_truthy(w)):
            return [2, reg, xa_dwl_rm(m, rex)]
        else:
            return [1, xa_dwl_bit(reg)]
    elif ((op >= 144) and (op <= 151)):
        r = xa_dwl_opreg(op, rex)
        if al_num_eq(r, 0):
            return [1, 0]
        else:
            return [1, (1 | xa_dwl_bit(r))]
    elif al_num_eq(op, 152):
        return [1, 1]
    elif al_num_eq(op, 153):
        return [1, 4]
    elif ((op >= 176) and (op <= 191)):
        return [1, xa_dwl_bit(xa_dwl_opreg(op, rex))]
    elif (al_num_eq(op, 192) or
        al_num_eq(op, 193) or
        ((op >= 208) and (op <= 211)) or
        al_num_eq(op, 198) or
        al_num_eq(op, 199)):
        return xa_dwl_rm_write(m, rex)
    elif (al_num_eq(op, 194) or
        al_num_eq(op, 195) or
        al_num_eq(op, 204) or
        al_num_eq(op, 205) or
        al_num_eq(op, 233) or
        al_num_eq(op, 235)):
        return [0]
    elif al_num_eq(op, 201):
        return [1, 48]
    elif al_num_eq(op, 232):
        return [3]
    elif (al_num_eq(op, 246) or al_num_eq(op, 247) or al_num_eq(op, 254) or al_num_eq(op, 255)):
        return xa_dwl_eff_grp(op, ((m >> 3) & 7), m, rex)
    else:
        return [4]

# Opcode at `i` (after prefixes and REX `rex`).
def xa_dwl_eff_op(s, i, end, rex):
    if (i >= end):
        return [4]
    else:
        op = al_at(s, i)
        m = (al_at(s, al_wrap((i + 1))) if (al_wrap((i + 1)) < end) else 0)
        if al_num_eq(op, 15):
            return xa_dwl_eff_0f(s, al_wrap((i + 1)), end, rex)
        elif (op < 64):
            return xa_dwl_eff_alu(op, m, rex)
        else:
            return xa_dwl_eff_1b(op, m, rex)

# Two-byte opcodes `0F xx`: the general-register forms used by the code generator and the SSE forms whose only
# destination is a vector register (or memory or flags).
def xa_dwl_eff_0f(s, i, end, rex):
    if (i >= end):
        return [4]
    else:
        op = al_at(s, i)
        m = (al_at(s, al_wrap((i + 1))) if (al_wrap((i + 1)) < end) else 0)
        reg = xa_dwl_reg(m, rex)
        if al_num_eq(op, 5):
            return [1, 2051]
        elif al_num_eq(op, 11):
            return [0]
        elif (al_num_eq(op, 31) or al_num_eq(op, 163) or ((op >= 128) and (op <= 143))):
            return [1, 0]
        elif al_num_eq(op, 49):
            return [1, 5]
        elif al_num_eq(op, 162):
            return [1, 15]
        elif (((op >= 64) and (op <= 79)) or
            al_num_eq(op, 175) or
            al_num_eq(op, 182) or
            al_num_eq(op, 183) or
            al_num_eq(op, 190) or
            al_num_eq(op, 191) or
            al_num_eq(op, 188) or
            al_num_eq(op, 189) or
            al_num_eq(op, 184) or
            al_num_eq(op, 44) or
            al_num_eq(op, 45) or
            al_num_eq(op, 80) or
            al_num_eq(op, 197) or
            al_num_eq(op, 215)):
            return [1, xa_dwl_bit(reg)]
        elif (((op >= 144) and (op <= 159)) or
            al_num_eq(op, 171) or
            al_num_eq(op, 179) or
            al_num_eq(op, 187) or
            al_num_eq(op, 164) or
            al_num_eq(op, 165) or
            al_num_eq(op, 172) or
            al_num_eq(op, 173) or
            al_num_eq(op, 126)):
            return xa_dwl_rm_write(m, rex)
        elif al_num_eq(op, 186):
            if al_num_eq(((m >> 3) & 7), 4):
                return [1, 0]
            else:
                return xa_dwl_rm_write(m, rex)
        elif ((op >= 200) and (op <= 207)):
            return [1, xa_dwl_bit(xa_dwl_opreg(op, rex))]
        elif (al_num_eq(op, 16) or
            al_num_eq(op, 17) or
            al_num_eq(op, 40) or
            al_num_eq(op, 41) or
            al_num_eq(op, 46) or
            al_num_eq(op, 47) or
            ((op >= 81) and (op <= 95)) or
            al_num_eq(op, 110) or
            al_num_eq(op, 194) or
            al_num_eq(op, 198) or
            al_num_eq(op, 214) or
            al_num_eq(op, 127) or
            al_num_eq(op, 111)):
            return [1, 0]
        else:
            return [4]

# Initial states of `n` parameters: parameter k in the k-th argument register when k < 6.
def xa_dwl_init(k, n, acc):
    if (k >= n):
        return reverse(acc)
    else:
        r = (nth(k, [7, 6, 2, 1, 8, 9]) if (k < 6) else -1)
        return xa_dwl_init(al_wrap((k + 1)), n, cons([(0 if (r < 0) else xa_dwl_bit(r)), r, 0, None], acc))

# Lowest register of a non-zero mask.
def xa_dwl_low(mask, r):
    if al_num_eq((mask & xa_dwl_bit(r)), 0):
        return xa_dwl_low(mask, al_wrap((r + 1)))
    else:
        return r

# One parameter state after effect `eff` of the instruction `[i, nxt)`. A register that loses the value ends its
# range at `nxt`, except across a call, where it ends at `i`: a debugger looks a caller frame up at its return
# address - 1, inside the call, where the caller-saved registers already hold the callee's values. A surviving copy
# (after a call, a callee-saved one) takes over from the same point.
def xa_dwl_step(p, eff, i, nxt):
    mask = al_at(p, 0)
    k = head(eff)
    m2 = ((mask & xa_dwl_not(head(tail(eff)))) if al_num_eq(k, 1) else ((
        (mask & xa_dwl_not(xa_dwl_bit(head(tail(eff)))))
        if al_num_eq((mask & xa_dwl_bit(nth(2, eff))), 0)
        else ((mask & xa_dwl_not(xa_dwl_bit(head(tail(eff))))) | xa_dwl_bit(head(tail(eff))))
    ) if al_num_eq(k, 2) else ((mask & xa_dwl_not(xa_dwl_call_mask())) if al_num_eq(k, 3) else (0 if al_num_eq(k, 4) else mask))))
    prim = al_at(p, 1)
    cut = (i if al_num_eq(k, 3) else nxt)
    if ((prim >= 0) and (not al_num_eq((m2 & xa_dwl_bit(prim)), 0))):
        return [m2, prim, al_at(p, 2), al_at(p, 3)]
    else:
        return [
            m2,
            (-1 if al_num_eq(m2, 0) else xa_dwl_low(m2, 0)),
            cut,
            (
                cons([al_at(p, 2), cut, prim], al_at(p, 3))
                if ((prim >= 0) and (al_at(p, 2) < cut))
                else al_at(p, 3)
            )
        ]

# Complement of `x` within the 16 register bits.
def xa_dwl_not(x):
    return ((x ^ 65535) & 65535)

# States of all parameters after effect `eff` of the instruction `[i, nxt)`.
def xa_dwl_step_all(ps, eff, i, nxt, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_dwl_step_all(tail(ps), eff, i, nxt, cons(xa_dwl_step(head(ps), eff, i, nxt), acc))

# Ranges of all parameters, closing every open range at `e`; each list ascending.
def xa_dwl_close(ps, e, acc):
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        rs = (
            cons([al_at(p, 2), e, al_at(p, 1)], al_at(p, 3))
            if ((al_at(p, 1) >= 0) and (al_at(p, 2) < e))
            else al_at(p, 3)
        )
        return xa_dwl_close(tail(ps), e, cons(reverse(rs), acc))

# True when conditional branch `pk` at `[i, nxt)` targets an out-of-line single-call stub `(call; jmp nxt)`
# that is the sole internal branch to `nxt` (tcnt[nxt] == 1, tcnt[ctgt] == 1), as emitted by ACR inline polls.
def xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt):
    if (al_num_eq(xa_dwc_pk_kind(pk), 10) and al_equal(tcnt.get(nxt), 1)):
        ctgt = al_wrap((nxt + xa_dwc_pk_arg(pk)))
        if ((ctgt >= 0) and (ctgt < fnlen) and al_equal(tcnt.get(ctgt), 1)):
            pk1 = xa_dwc_decode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)))
            if ((not al_num_eq(pk1, 0)) and al_num_eq(xa_dwc_pk_kind(pk1), 18)):
                c2 = al_wrap((ctgt + xa_dwc_pk_len(pk1)))
                pk2 = xa_dwc_decode(s, al_wrap((off + c2)), al_wrap((off + fnlen)))
                return (
                    al_bool((not al_num_eq(pk2, 0))) and
                    (
                        al_bool(al_num_eq(xa_dwc_pk_kind(pk2), 9)) and
                        al_bool(al_num_eq(al_wrap((al_wrap((c2 + xa_dwc_pk_len(pk2))) + xa_dwc_pk_arg(pk2))), nxt))
                    )
                )
            else:
                return None
        else:
            return None
    else:
        return None

# Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
# `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub.
def xa_dwl_walk(s, off, fnlen, i, tcnt, skip_p, ps):
    if ((i >= fnlen) or ((not al_truthy(skip_p)) and (i > 0) and (i in tcnt))):
        return xa_dwl_close(ps, i, None)
    else:
        pk = xa_dwc_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
        if al_num_eq(pk, 0):
            return xa_dwl_close(ps, i, None)
        else:
            nxt = al_wrap((i + xa_dwc_pk_len(pk)))
            stub_p = xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt)
            eff = ([3] if al_truthy(stub_p) else xa_dwl_effect(s, al_wrap((off + i)), al_wrap((off + nxt))))
            ps2 = xa_dwl_step_all(ps, eff, i, nxt, None)
            if al_num_eq(head(eff), 0):
                return xa_dwl_close(ps2, nxt, None)
            else:
                return xa_dwl_walk(s, off, fnlen, nxt, tcnt, stub_p, ps2)

# Count occurrences of each internal branch target offset in `xs`.
def xa_dwl_target_counts(xs, m):
    if (xs is None):
        return m
    else:
        k = head(xs)
        c = m.get(k)
        return xa_dwl_target_counts(tail(xs), map_put(m, k, (1 if (c is None) else al_wrap((c + 1)))))

# Per-parameter ascending `(begin end hardware-register)` ranges (offsets in the function) of `n` parameters of the
# function `[off, off+fnlen)` of `s`, or nil when its code does not decode.
def xa_dwl_fn_locs(s, off, fnlen, n):
    dec = xa_dwc_fn_decode(s, off, al_wrap((off + fnlen)), off, None, None)
    if (not al_truthy(head(dec))):
        return None
    else:
        return xa_dwl_walk(s, off, fnlen, 0, xa_dwl_target_counts(xa_dwc_fn_targets(reverse(tail(dec)), fnlen, None), {}), None, xa_dwl_init(0, n, None))

# DWARF number of x86-64 hardware register `r` (rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15).
def xa_dwl_dwreg(r):
    if (r >= 8):
        return r
    else:
        return nth(r, [0, 2, 1, 3, 7, 6, 4, 5])

# Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
# (low three bits clear), as a computed value.
def xa_dwl_expr(r):
    return xa_dwc_bytes(reverse([al_wrap((112 + xa_dwl_dwreg(r))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159]))

# Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
def xa_dwl_loclist(rs, base, acc):
    if (rs is None):
        return xa_dw_join(reverse(cons(xa_dw_join([xa_dw_u64(0), xa_dw_u64(0)]), acc)))
    else:
        r = head(rs)
        e = xa_dwl_expr(nth(2, r))
        return xa_dwl_loclist(tail(rs), base, cons(
            xa_dw_join(
                [
                    xa_dw_u64(al_wrap((base + nth(0, r)))),
                    xa_dw_u64(al_wrap((base + nth(1, r)))),
                    xa_dw_u16(al_len(e)),
                    e
                ]
            ),
            acc
        ))

# Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
# strings, `pos` bytes so far); returns `(entries pos . loc)`.
def xa_dwl_fn_params(names, ranges, base, pos, loc, acc):
    if (names is None):
        return cons(reverse(acc), cons(pos, loc))
    else:
        rs = (head(ranges) if pairp(ranges) else None)
        if (rs is None):
            return xa_dwl_fn_params(tail(names), (tail(ranges) if pairp(ranges) else None), base, pos, loc, cons(cons(head(names), None), acc))
        else:
            ll = xa_dwl_loclist(rs, base, None)
            return xa_dwl_fn_params(tail(names), tail(ranges), base, al_wrap((pos + al_len(ll))), cons(ll, loc), cons(cons(head(names), pos), acc))

# Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
# and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
def xa_dwl_cu_params(fs, funs, ftypes, img, vb, m, pos, loc):
    if (fs is None):
        return cons(m, xa_dw_join(reverse(loc)))
    else:
        f = head(fs)
        names = (
            xa_dwl_params(xa_sb_get_val(al_at(f, 2), funs))
            if (al_truthy(al_at(f, 3)) and
                al_num_eq(al_at(f, 6), 0) and
                (not al_truthy(xa_dwl_f64_fn_p(al_at(f, 2), ftypes))))
            else None
        )
        if (names is None):
            return xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, m, pos, loc)
        else:
            rngs = xa_dwl_fn_locs(img, al_wrap((al_at(f, 0) - vb)), al_wrap((al_at(f, 1) - al_at(f, 0))), al_len(names))
            r = xa_dwl_fn_params(names, rngs, al_at(f, 0), pos, loc, None)
            return xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, map_put(m, al_at(f, 0), head(r)), head(tail(r)), tail(tail(r)))

