# [Alien pure view (python) | 44 fns, 0 structs | 0 effectful]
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

# True when a type-table parameter type is an FP/SIMD type (passed in xmm/v0..v7 rather than GPRs; aliases are
# already resolved there; a refinement keeps the base type at its head).
def xa_dwl_f64_type_p(ty):
    if stringp(ty):
        return (
            al_equal(ty, "f64") or
            (
                al_equal(ty, "f32") or
                (
                    al_equal(ty, "f64x2") or
                    (
                        al_equal(ty, "f32x4") or
                        (
                            al_equal(ty, "i64x2") or
                            (al_equal(ty, "i32x4") or (al_equal(ty, "i16x8") or al_equal(ty, "i8x16")))
                        )
                    )
                )
            )
        )
    elif symbolp(ty):
        return xa_dwl_f64_type_p(symbol_to_string(ty))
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

# Mask of the x86-64 registers a call may change: rax, rcx, rdx, rsi, rdi and r8-r11 (rbx, r14 and r15 are
# preserved, r12, r13, rbp and rsp pinned).
def xa_dwl_call_mask():
    return 4039

# Mask of the AArch64 registers a call may change: x0..x18, x26, x27 and x30 (x19..x25, x28 and x29 survive calls).
def xa_dwl_call_mask_a64():
    return 1275592703

# Bit of hardware register `r`.
def xa_dwl_bit(r):
    return al_wrap((1 << (r & 63)))

# Bit of AArch64 GPR `r` (0 for xzr/sp = 31).
def xa_dwl_a64_bit(r):
    if ((r < 0) or (r >= 31)):
        return 0
    else:
        return al_wrap((1 << (r & 63)))

# Write-mask effect for a single AArch64 destination GPR `r` (xzr/sp writes no tracked register).
def xa_dwl_a64_w1(r):
    return [1, xa_dwl_a64_bit(r)]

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

# AArch64 branch, exception and system register effects.
def xa_dwl_eff_a64_br(w):
    if al_num_eq((w & 4227858432), 335544320):
        return [0]
    elif al_num_eq((w & 4227858432), 2483027968):
        return [3]
    elif (al_num_eq((w & 4278190096), 1409286144) or
        al_num_eq((w & 2113929216), 872415232) or
        al_num_eq((w & 2113929216), 905969664)):
        return [1, 0]
    elif al_num_eq((w & 4294966303), 3592355840):
        return [0]
    elif al_num_eq((w & 4294966303), 3594452992):
        return [3]
    elif al_num_eq((w & 4294966303), 3596550144):
        return [0]
    elif (al_num_eq((w & 4292870175), 3558866944) or al_num_eq((w >> 16), 0)):
        return [0]
    elif ((al_num_eq((w & 4294967071), 3573751839) and (w <= 3573751999)) or
        al_num_eq((w & 4294967103), 3573752863) or
        al_num_eq(w, 3573752479) or
        al_num_eq((w & 4294963231), 3573755935)):
        return [1, 0]
    elif al_num_eq((w & 4293918720), 3576692736):
        return xa_dwl_a64_w1((w & 31))
    else:
        return [4]

# AArch64 data-processing immediate register effects.
def xa_dwl_eff_a64_imm(w):
    rd = (w & 31)
    rn = ((w >> 5) & 31)
    if (al_num_eq((w & 4294966272), 2432696320) and (rd < 31) and (rn < 31)):
        return [2, rd, rn]
    elif (al_num_eq((w & 520093696), 268435456) or
        al_num_eq((w & 520093696), 285212672) or
        al_num_eq((w & 528482304), 301989888) or
        al_num_eq((w & 528482304), 310378496) or
        al_num_eq((w & 528482304), 318767104) or
        al_num_eq((w & 528482304), 327155712)):
        return xa_dwl_a64_w1(rd)
    else:
        return [4]

# AArch64 data-processing register effects (GPR instructions).
def xa_dwl_eff_a64_reg(w):
    rd = (w & 31)
    rm = ((w >> 16) & 31)
    if al_num_eq((w & 4292935648), 2852127712):
        if ((rd < 31) and (rm < 31)):
            return [2, rd, rm]
        else:
            return xa_dwl_a64_w1(rd)
    elif al_num_eq((w & 534773760), 440401920):
        return [1, 0]
    else:
        return xa_dwl_a64_w1(rd)

# AArch64 load/store register effects (pairs, single-reg unscaled/scaled/reg-offset, literals).
def xa_dwl_eff_a64_ldst(w):
    rt = (w & 31)
    rn = ((w >> 5) & 31)
    rt2 = ((w >> 10) & 31)
    v = al_bool((not al_num_eq((w & 67108864), 0)))
    if al_num_eq((w & 973078528), 671088640):
        load = al_bool((not al_num_eq((w & 4194304), 0)))
        idx = ((w >> 23) & 3)
        wb = (al_bool(al_num_eq(idx, 1)) or al_bool(al_num_eq(idx, 3)))
        m0 = ((xa_dwl_a64_bit(rt) | xa_dwl_a64_bit(rt2)) if (al_truthy(load) and (not al_truthy(v))) else 0)
        return [1, ((m0 | xa_dwl_a64_bit(rn)) if al_truthy(wb) else m0)]
    elif (al_num_eq((w & 991952896), 941621248) and (not al_num_eq((w & 3072), 2048))):
        return [4]
    elif (al_num_eq((w & 989855744), 939524096) or al_num_eq((w & 989855744), 956301312)):
        opc = ((w >> 22) & 3)
        wb = al_bool(al_num_eq((w & 18875392), 1024))
        m0 = (xa_dwl_a64_bit(rt) if ((not al_truthy(v)) and (not al_num_eq(opc, 0))) else 0)
        return [1, ((m0 | xa_dwl_a64_bit(rn)) if al_truthy(wb) else m0)]
    elif al_num_eq((w & 989855744), 402653184):
        if al_truthy(v):
            return [1, 0]
        else:
            return xa_dwl_a64_w1(rt)
    else:
        return [4]

# AArch64 scalar FP and Advanced SIMD register effects (vector-only ops write no GPR; FP/SIMD-to-GPR writes Rd).
def xa_dwl_eff_a64_fp(w):
    if (al_num_eq((w & 1595935744), 505415680) or
        al_num_eq((w & 1595964416), 505430016) or
        al_num_eq((w & 1593835520), 520093696) or
        al_num_eq((w & 1595935744), 505416704) or
        al_num_eq((w & 1595939840), 505417728) or
        al_num_eq((w & 1595948032), 505421824)):
        return [1, 0]
    elif al_num_eq((w & 520093696), 234881024):
        if al_num_eq((w & 2682317824), 234892288):
            return xa_dwl_a64_w1((w & 31))
        else:
            return [1, 0]
    else:
        return xa_dwl_a64_w1((w & 31))

# General-register effect of one 32-bit AArch64 instruction word `w`.
def xa_dwl_effect_a64(w):
    op0 = ((w >> 25) & 15)
    if al_num_eq((op0 & 14), 10):
        return xa_dwl_eff_a64_br(w)
    elif al_num_eq((op0 & 14), 8):
        return xa_dwl_eff_a64_imm(w)
    elif al_num_eq((op0 & 5), 4):
        return xa_dwl_eff_a64_ldst(w)
    elif al_num_eq((op0 & 7), 5):
        return xa_dwl_eff_a64_reg(w)
    elif al_num_eq((op0 & 7), 7):
        return xa_dwl_eff_a64_fp(w)
    else:
        if al_num_eq((w >> 16), 0):
            return [0]
        else:
            return [4]

# Initial states of `n` parameters: parameter k in the k-th ABI argument register (k < 6 on x86-64, k < 8 on AArch64).
def xa_dwl_init(k, n, acc, a64):
    if (k >= n):
        return reverse(acc)
    else:
        r = ((k if (k < 8) else -1) if al_truthy(a64) else (nth(k, [7, 6, 2, 1, 8, 9]) if (k < 6) else -1))
        return xa_dwl_init(al_wrap((k + 1)), n, cons([(0 if (r < 0) else xa_dwl_bit(r)), r, 0, None], acc), a64)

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
def xa_dwl_step(p, eff, i, nxt, a64):
    mask = al_at(p, 0)
    k = head(eff)
    m2 = ((mask & xa_dwl_not(head(tail(eff)), a64)) if al_num_eq(k, 1) else ((
        (mask & xa_dwl_not(xa_dwl_bit(head(tail(eff))), a64))
        if al_num_eq((mask & xa_dwl_bit(nth(2, eff))), 0)
        else ((mask & xa_dwl_not(xa_dwl_bit(head(tail(eff))), a64)) | xa_dwl_bit(head(tail(eff))))
    ) if al_num_eq(k, 2) else ((mask & xa_dwl_not((xa_dwl_call_mask_a64() if al_truthy(a64) else xa_dwl_call_mask()), a64)) if al_num_eq(k, 3) else (0 if al_num_eq(k, 4) else mask))))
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

# Complement of `x` within the target's general-purpose register bits (16 on x86-64, 31 on AArch64).
def xa_dwl_not(x, a64):
    all = (2147483647 if al_truthy(a64) else 65535)
    return ((x ^ all) & all)

# States of all parameters after effect `eff` of the instruction `[i, nxt)`.
def xa_dwl_step_all(ps, eff, i, nxt, acc, a64):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_dwl_step_all(tail(ps), eff, i, nxt, cons(xa_dwl_step(head(ps), eff, i, nxt, a64), acc), a64)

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
def xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt, a64):
    if (al_num_eq(xa_dwc_pk_kind(pk), 10) and al_equal(tcnt.get(nxt), 1)):
        ctgt = al_wrap((nxt + xa_dwc_pk_arg(pk)))
        if ((ctgt >= 0) and (ctgt < fnlen) and al_equal(tcnt.get(ctgt), 1)):
            pk1 = (
                xa_dwa_decode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)))
                if al_truthy(a64)
                else xa_dwc_decode(s, al_wrap((off + ctgt)), al_wrap((off + fnlen)))
            )
            if ((not al_num_eq(pk1, 0)) and al_num_eq(xa_dwc_pk_kind(pk1), 18)):
                c2 = al_wrap((ctgt + xa_dwc_pk_len(pk1)))
                pk2 = (
                    xa_dwa_decode(s, al_wrap((off + c2)), al_wrap((off + fnlen)))
                    if al_truthy(a64)
                    else xa_dwc_decode(s, al_wrap((off + c2)), al_wrap((off + fnlen)))
                )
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

# True when an AArch64 conditional branch `pk` at `[i, nxt)` is a widened external branch `(b.cond i+8; b external)`
# whose resume offset `i+8` has no other internal predecessor (`tcnt[i+8] == 1`), as emitted by the stack guard.
def xa_dwl_a64_far_trap_p(s, off, fnlen, nxt, pk, tcnt, a64):
    if (al_truthy(a64) and
        al_num_eq(xa_dwc_pk_kind(pk), 10) and
        al_num_eq(xa_dwc_pk_arg(pk), 4) and
        (al_wrap((nxt + 4)) < fnlen) and
        al_equal(tcnt.get(al_wrap((nxt + 4))), 1)):
        pk1 = xa_dwa_decode(s, al_wrap((off + nxt)), al_wrap((off + fnlen)))
        return (
            (
                True
                if al_num_eq(xa_dwc_pk_kind(pk1), 12)
                else (
                    (
                        lambda tg:
                            (al_bool((tg < 0)) or al_bool((tg >= fnlen)))
                    )(al_wrap((al_wrap((nxt + 4)) + xa_dwc_pk_arg(pk1))))
                    if al_num_eq(xa_dwc_pk_kind(pk1), 9)
                    else None
                )
            )
            if (not al_num_eq(pk1, 0))
            else None
        )
    else:
        return None

# Walk the entry region of the function `[off, off+fnlen)` of `s` from offset `i` (`tcnt` = internal target counts).
# `skip-p` permits stepping into the single-predecessor resume offset of a verified out-of-line call stub or AArch64
# widened external trap branch.
def xa_dwl_walk(s, off, fnlen, i, tcnt, skip_p, ps, a64):
    if ((i >= fnlen) or ((not al_truthy(skip_p)) and (i > 0) and (i in tcnt))):
        return xa_dwl_close(ps, i, None)
    else:
        pk = (
            xa_dwa_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
            if al_truthy(a64)
            else xa_dwc_decode(s, al_wrap((off + i)), al_wrap((off + fnlen)))
        )
        if al_num_eq(pk, 0):
            return xa_dwl_close(ps, i, None)
        else:
            nxt = al_wrap((i + xa_dwc_pk_len(pk)))
            far_p = xa_dwl_a64_far_trap_p(s, off, fnlen, nxt, pk, tcnt, a64)
            if al_truthy(far_p):
                return xa_dwl_walk(s, off, fnlen, al_wrap((nxt + 4)), tcnt, True, ps, a64)
            else:
                stub_p = xa_dwl_call_stub_p(s, off, fnlen, nxt, pk, tcnt, a64)
                eff = ([3] if al_truthy(stub_p) else (xa_dwl_effect_a64(xa_dwa_word(s, al_wrap((off + i)))) if al_truthy(a64) else xa_dwl_effect(s, al_wrap((off + i)), al_wrap((off + nxt)))))
                ps2 = xa_dwl_step_all(ps, eff, i, nxt, None, a64)
                if al_num_eq(head(eff), 0):
                    return xa_dwl_close(ps2, nxt, None)
                else:
                    return xa_dwl_walk(s, off, fnlen, nxt, tcnt, stub_p, ps2, a64)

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
def xa_dwl_fn_locs(s, off, fnlen, n, a64):
    dec = xa_dwc_fn_decode(s, off, al_wrap((off + fnlen)), off, None, a64)
    if (not al_truthy(head(dec))):
        return None
    else:
        return xa_dwl_walk(s, off, fnlen, 0, xa_dwl_target_counts(xa_dwc_fn_targets(reverse(tail(dec)), fnlen, None, a64), {}), None, xa_dwl_init(0, n, None, a64), a64)

# DWARF register number of hardware register `r`: on AArch64 x0..x30 map directly to 0..30; on x86-64
# rax 0, rdx 1, rcx 2, rbx 3, rsi 4, rdi 5, rbp 6, rsp 7, r8-r15.
def xa_dwl_dwreg(r, a64):
    if al_truthy(a64):
        return r
    elif (r >= 8):
        return r
    else:
        return nth(r, [0, 2, 1, 3, 7, 6, 4, 5])

# Location expression of a value in register `r`: the tagged word, shown untagged (`word >> 3`) when it is a fixnum
# (low three bits clear), as a computed value.
def xa_dwl_expr(r, a64):
    return xa_dwc_bytes(reverse([al_wrap((112 + xa_dwl_dwreg(r, a64))), 0, 18, 55, 26, 40, 2, 0, 51, 38, 159]))

# Location-list bytes of ranges `rs` in a function at address `base`, terminated by the end-of-list entry.
def xa_dwl_loclist(rs, base, acc, a64):
    if (rs is None):
        return xa_dw_join(reverse(cons(xa_dw_join([xa_dw_u64(0), xa_dw_u64(0)]), acc)))
    else:
        r = head(rs)
        e = xa_dwl_expr(nth(2, r), a64)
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
        ), a64)

# Parameter entries `(name . loclist-offset-or-nil)` of one function, appending its lists to `loc` (reversed byte
# strings, `pos` bytes so far); returns `(entries pos . loc)`.
def xa_dwl_fn_params(names, ranges, base, pos, loc, acc, a64):
    if (names is None):
        return cons(reverse(acc), cons(pos, loc))
    else:
        rs = (head(ranges) if pairp(ranges) else None)
        if (rs is None):
            return xa_dwl_fn_params(tail(names), (tail(ranges) if pairp(ranges) else None), base, pos, loc, cons(cons(head(names), None), acc), a64)
        else:
            ll = xa_dwl_loclist(rs, base, None, a64)
            return xa_dwl_fn_params(tail(names), tail(ranges), base, al_wrap((pos + al_len(ll))), cons(ll, loc), cons(cons(head(names), pos), acc), a64)

# Parameter information of the user records `fs` over the image `img` (mapped at `vb`), the function table `funs`
# and the type table `ftypes`: `(start->entries . debug-loc-bytes)`.
def xa_dwl_cu_params(fs, funs, ftypes, img, vb, m, pos, loc, a64):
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
            return xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, m, pos, loc, a64)
        else:
            rngs = xa_dwl_fn_locs(img, al_wrap((al_at(f, 0) - vb)), al_wrap((al_at(f, 1) - al_at(f, 0))), al_len(names), a64)
            r = xa_dwl_fn_params(names, rngs, al_at(f, 0), pos, loc, None, a64)
            return xa_dwl_cu_params(tail(fs), funs, ftypes, img, vb, map_put(m, al_at(f, 0), head(r)), head(tail(r)), tail(tail(r)), a64)

