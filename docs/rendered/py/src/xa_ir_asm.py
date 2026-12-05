# [Alien pure view (python) | 411 fns, 0 structs | 0 effectful]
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

# List of string chunks, label names, or mnemonics used across IR and assembler passes.
type XaIrStrList = list[str]

# List of fixnum integers used for register indices, opcodes, and packed byte chunks.
type XaIrIntList = list[int]

# Pair of strings for two-part assembler and label records.
type XaIrStrPair = tuple[str, str]

# Pair of fixnum integers for offset/size and code/data records.
type XaIrIntPair = tuple[int, int]

# String-to-integer map alias for assembler label and symbol tables.
type XaIrIdMap = dict[str, int]

# String membership set alias for assembler label and routine tables.
type XaIrStrSet = dict[str, bool]

# Concatenate three strings using Stage-0-safe fixed-arity cat.
def xa_cat3(s1: str, s2: str, s3: str) -> str:
    return (s1 + s2 + s3)

# Concatenate four strings without variadic cat overhead in Stage-0.
def xa_cat4(s1: str, s2: str, s3: str, s4: str) -> str:
    return (s1 + (s2 + s3 + s4))

# Concatenate five strings via nested fixed-arity cat calls for Stage-0 compatibility.
def xa_cat5(s1: str, s2: str, s3: str, s4: str, s5: str) -> str:
    return (s1 + xa_cat4(s2, s3, s4, s5))

# Pairwise-merge adjacent strings in one O(n) pass so tree-joining avoids quadratic copying.
def xa_join_pass(xs: XaIrStrList, acc: XaIrStrList) -> XaIrStrList:
    if (xs is None):
        return reverse(acc)
    elif (tail(xs) is None):
        return reverse(cons(head(xs), acc))
    else:
        merged = (head(xs) + nth(1, xs))
        return xa_join_pass(tail(tail(xs)), cons(merged, acc))

# Concatenate a list of string chunks in O(n log n) via repeated pairwise merges.
def xa_join_chunks(xs: XaIrStrList) -> str:
    if (xs is None):
        return ""
    elif (tail(xs) is None):
        return head(xs)
    else:
        return xa_join_chunks(xa_join_pass(xs, None))

# Reverse an accumulated string-chunk list and join it via balanced pairwise concatenation.
def xa_join_rev(revxs: XaIrStrList) -> str:
    return xa_join_chunks(reverse(revxs))

# Prepend two cells at a time so the native compiler can combine their allocation checks.
# local
def xa_rev_prepend_pairs(xs, acc):
    if pairp(xs):
        rest = tail(xs)
        if pairp(rest):
            return xa_rev_prepend_pairs(tail(rest), cons(head(rest), cons(head(xs), acc)))
        elif (rest is None):
            return cons(head(xs), acc)
        else:
            raise RuntimeError("Expected a proper list")
    elif (xs is None):
        return acc
    else:
        raise RuntimeError("Expected a proper list")

# Reverse-prepend without copying the destination tail. An empty tail needs only the native reverse.
def xa_rev_prepend(xs: list[Any], acc):
    if (acc is None):
        return reverse(xs)
    else:
        return xa_rev_prepend_pairs(xs, acc)

# Append two lists, copying only the first rather than building and then copying its reversal.
def xa_append_fast(xs: list[Any], ys: list[Any]) -> list[Any]:
    return append(xs, ys)

# Count a proper compiler list using the native unrolled list traversal.
def xa_list_len(xs: list[Any]) -> int:
    return al_len(xs)

# Abort compilation with an explicit diagnostic when an unknown x86-64 IR mnemonic is encountered.
def xa_op_id_bad(op: str) -> int:
    raise RuntimeError(("Unknown IR opcode: " + op))

# Map 'a'-prefixed x86-64 IR mnemonics (add/and/adc/ascii/align/SSE add) to dense integer opcode IDs.
def xa_op_id_a(op: str) -> int:
    if al_equal(op, "add-ri"):
        return 11
    elif al_equal(op, "add-rr"):
        return 23
    elif al_equal(op, "and-ri"):
        return 31
    elif al_equal(op, "and-rr"):
        return 26
    elif al_equal(op, "adc-rr"):
        return 29
    elif al_equal(op, "ascii"):
        return 48
    elif al_equal(op, "align8"):
        return 50
    elif al_equal(op, "align16"):
        return 51
    elif al_equal(op, "addsd-xx"):
        return 86
    elif al_equal(op, "addpd-xx"):
        return 99
    elif al_equal(op, "addss-xx"):
        return 118
    elif al_equal(op, "addps-xx"):
        return 169
    else:
        return xa_op_id_bad(op)

# Map 'c'-prefixed x86-64 IR mnemonics (cmp/call/cpuid/cqo/cmovcc/FP conversions) to opcode IDs.
def xa_op_id_c(op: str) -> int:
    if al_equal(op, "cmp-ri"):
        return 10
    elif al_equal(op, "cmp-rr"):
        return 22
    elif al_equal(op, "call"):
        return 9
    elif al_equal(op, "call-r"):
        return 59
    elif al_equal(op, "cpuid"):
        return 103
    elif al_equal(op, "cqo"):
        return 52
    elif al_equal(op, "cmovcc"):
        return 76
    elif al_equal(op, "cvtsi2sd-xr"):
        return 92
    elif al_equal(op, "cvttsd2si-rx"):
        return 93
    elif al_equal(op, "cvtss2sd-xx"):
        return 116
    elif al_equal(op, "cvtsd2ss-xx"):
        return 117
    else:
        return xa_op_id_bad(op)

# Map the primary 'm'-prefixed x86-64 IR mov/movzx mnemonics to dense integer opcode IDs.
def xa_op_id_m(op: str) -> int:
    if al_equal(op, "mov-rr"):
        return 1
    elif al_equal(op, "mov-rm"):
        return 2
    elif al_equal(op, "mov-mr"):
        return 3
    elif al_equal(op, "mov-ri"):
        return 4
    elif al_equal(op, "mov-rrip"):
        return 16
    elif al_equal(op, "mov-ripr"):
        return 17
    elif al_equal(op, "mov-mr8"):
        return 39
    elif al_equal(op, "movzx-rm8"):
        return 38
    elif al_equal(op, "movzx-rx8"):
        return 40
    elif al_equal(op, "mov-xr8"):
        return 41
    elif al_equal(op, "mov-rx32"):
        return 42
    else:
        return xa_op_id_m2(op)

# Map extended 'm'-prefixed IR mnemonics (indexed/32-bit/16-bit/TLS/SSE/mul) to opcode IDs.
def xa_op_id_m2(op: str) -> int:
    if al_equal(op, "mov-xr32"):
        return 43
    elif al_equal(op, "mov-rx64"):
        return 44
    elif al_equal(op, "mov-xr64"):
        return 45
    elif al_equal(op, "mov-rr32"):
        return 56
    elif al_equal(op, "mov-rgs"):
        return 70
    elif al_equal(op, "mov-gsr"):
        return 71
    elif al_equal(op, "mul-r"):
        return 63
    elif al_equal(op, "movq-xr"):
        return 79
    elif al_equal(op, "movq-rx"):
        return 80
    elif al_equal(op, "movdqu-xm"):
        return 81
    elif al_equal(op, "mulsd-xx"):
        return 88
    elif al_equal(op, "mulpd-xx"):
        return 100
    elif al_equal(op, "movsd-xx"):
        return 94
    elif al_equal(op, "movsd-xm"):
        return 95
    elif al_equal(op, "movsd-mx"):
        return 96
    elif al_equal(op, "movupd-xm"):
        return 97
    elif al_equal(op, "movupd-mx"):
        return 98
    elif al_equal(op, "movss-xm"):
        return 114
    elif al_equal(op, "movss-mx"):
        return 115
    elif al_equal(op, "mulss-xx"):
        return 119
    elif al_equal(op, "mulps-xx"):
        return 170
    elif al_equal(op, "movsxd-rx32"):
        return 120
    elif al_equal(op, "mov-rm32"):
        return 135
    elif al_equal(op, "mov-mr32"):
        return 136
    elif al_equal(op, "movzx-rb"):
        return 141
    elif al_equal(op, "mov-mi64"):
        return 142
    elif al_equal(op, "movsx-rm16"):
        return 143
    elif al_equal(op, "mov-mr16"):
        return 144
    elif al_equal(op, "movsx-rr"):
        return 145
    elif al_equal(op, "mov-gsi64"):
        return 150
    elif al_equal(op, "movdqu-mx"):
        return 151
    elif al_equal(op, "movdqa-xx"):
        return 152
    else:
        return xa_op_id_bad(op)

# Map 'p'-prefixed IR mnemonics (push/pop/popcnt/pause/SSE/SSSE3 packed ops) to dense opcode IDs.
def xa_op_id_p(op: str) -> int:
    if al_equal(op, "push"):
        return 18
    elif al_equal(op, "pop"):
        return 19
    elif al_equal(op, "push-i"):
        return 20
    elif al_equal(op, "popcnt-rr"):
        return 69
    elif al_equal(op, "pause"):
        return 75
    elif al_equal(op, "pcmpeqb-xx"):
        return 82
    elif al_equal(op, "por-xx"):
        return 83
    elif al_equal(op, "pmovmskb-rx"):
        return 84
    elif al_equal(op, "punpcklqdq-xx"):
        return 85
    elif al_equal(op, "punpckhqdq-xx"):
        return 153
    elif al_equal(op, "paddd-xx"):
        return 154
    elif al_equal(op, "paddb-xx"):
        return 179
    elif al_equal(op, "pshufd-xxi"):
        return 155
    elif al_equal(op, "pshufb-xx"):
        return 156
    elif al_equal(op, "palignr-xxi"):
        return 157
    elif al_equal(op, "pxor-xx"):
        return 168
    else:
        return xa_op_id_bad(op)

# Map 's'-prefixed IR mnemonics (sub/sbb/shifts/syscall/SSE scalar/setcc/SHA-NI) to opcode IDs.
def xa_op_id_s(op: str) -> int:
    if al_equal(op, "sub-ri"):
        return 12
    elif al_equal(op, "sub-rr"):
        return 24
    elif al_equal(op, "sbb-rr"):
        return 30
    elif al_equal(op, "shl-ri"):
        return 34
    elif al_equal(op, "shr-ri"):
        return 35
    elif al_equal(op, "sar-ri"):
        return 36
    elif al_equal(op, "syscall"):
        return 53
    elif al_equal(op, "shl-rcl"):
        return 57
    elif al_equal(op, "shr-rcl"):
        return 58
    elif al_equal(op, "sar-rcl"):
        return 67
    elif al_equal(op, "subsd-xx"):
        return 87
    elif al_equal(op, "sqrtsd-xx"):
        return 90
    elif al_equal(op, "setcc"):
        return 140
    elif al_equal(op, "sha256rnds2-xx"):
        return 158
    elif al_equal(op, "sha256msg1-xx"):
        return 159
    elif al_equal(op, "sha256msg2-xx"):
        return 160
    else:
        return xa_op_id_bad(op)

# Map primary AVX/AVX2/FMA 'v'-prefixed f64 and vzeroupper IR mnemonics to opcode IDs.
def xa_op_id_v(op: str) -> int:
    if al_equal(op, "vzeroupper"):
        return 105
    elif al_equal(op, "vmovupd-ym"):
        return 106
    elif al_equal(op, "vmovupd-my"):
        return 107
    elif al_equal(op, "vaddpd-yyy"):
        return 108
    elif al_equal(op, "vmulpd-yyy"):
        return 109
    elif al_equal(op, "vfmadd231pd-yyy"):
        return 110
    elif al_equal(op, "vfmadd231sd-xxx"):
        return 161
    elif al_equal(op, "vbroadcastsd-ym"):
        return 111
    elif al_equal(op, "vextractf128-xyi"):
        return 112
    elif al_equal(op, "vpxor-yyy"):
        return 113
    else:
        return xa_op_id_v2(op)

# Map secondary AVX/AVX2/FMA 'v'-prefixed f32 and packed-integer IR mnemonics to opcode IDs.
def xa_op_id_v2(op: str) -> int:
    if al_equal(op, "vmovups-ym"):
        return 121
    elif al_equal(op, "vmovups-my"):
        return 122
    elif al_equal(op, "vaddps-yyy"):
        return 123
    elif al_equal(op, "vmulps-yyy"):
        return 124
    elif al_equal(op, "vfmadd231ps-yyy"):
        return 125
    elif al_equal(op, "vfmadd231ss-xxx"):
        return 162
    elif al_equal(op, "vbroadcastss-ym"):
        return 126
    elif al_equal(op, "vmovdqu-ym"):
        return 127
    elif al_equal(op, "vmovdqu-my"):
        return 128
    elif al_equal(op, "vpaddd-yyy"):
        return 129
    elif al_equal(op, "vpmulld-yyy"):
        return 130
    elif al_equal(op, "vpcmpeqb-yyy"):
        return 131
    elif al_equal(op, "vpmovmskb-ry"):
        return 132
    elif al_equal(op, "vpbroadcastb-yx"):
        return 133
    elif al_equal(op, "vcvtps2pd-ym"):
        return 134
    elif al_equal(op, "vmovapd-yy"):
        return 164
    elif al_equal(op, "vbroadcastsd-yx"):
        return 165
    elif al_equal(op, "vbroadcastss-yx"):
        return 166
    elif al_equal(op, "vcvtps2pd-yx"):
        return 167
    elif al_equal(op, "vpmovsxdq-ym"):
        return 171
    elif al_equal(op, "vpaddq-yyy"):
        return 172
    elif al_equal(op, "vpmovsxdq-yx"):
        return 173
    elif al_equal(op, "vpor-yyy"):
        return 174
    elif al_equal(op, "vfmadd213pd-yyy"):
        return 175
    elif al_equal(op, "vfmadd213ps-yyy"):
        return 176
    else:
        return xa_op_id_bad(op)

# Dispatch an IR mnemonic string (or passthrough integer ID) by first byte to its numeric opcode.
def xa_op_id(op) -> int:
    if numberp(op):
        return op
    elif al_num_eq(al_len(op), 0):
        raise RuntimeError("Empty IR opcode")
    else:
        __xar_case_k = al_at(op, 0)
        if al_equal(__xar_case_k, 97):
            return xa_op_id_a(op)
        elif al_equal(__xar_case_k, 98):
            if al_equal(op, "bsf-rr"):
                return 78
            elif al_equal(op, "bsr-rr"):
                return 139
            elif al_equal(op, "bswap32"):
                return 138
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 99):
            return xa_op_id_c(op)
        elif al_equal(__xar_case_k, 100):
            if al_equal(op, "div-r"):
                return 65
            elif al_equal(op, "divsd-xx"):
                return 89
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 105):
            if al_equal(op, "imul-rr"):
                return 37
            elif al_equal(op, "imul-r"):
                return 64
            elif al_equal(op, "idiv-r"):
                return 66
            elif al_equal(op, "imul-rri"):
                return 77
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 106):
            if al_equal(op, "jcc"):
                return 5
            elif al_equal(op, "jcc-s"):
                return 6
            elif al_equal(op, "jmp"):
                return 7
            elif al_equal(op, "jmp-s"):
                return 8
            elif al_equal(op, "jmp-r"):
                return 60
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 108):
            if al_equal(op, "label"):
                return 0
            elif al_equal(op, "lea-rm"):
                return 14
            elif al_equal(op, "lea-rip"):
                return 15
            elif al_equal(op, "lea-sib"):
                return 148
            elif al_equal(op, "lock-xadd-mr"):
                return 72
            elif al_equal(op, "lock-xchg-mr"):
                return 73
            elif al_equal(op, "lock-cmpxchg-mr"):
                return 74
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 109):
            return xa_op_id_m(op)
        elif al_equal(__xar_case_k, 110):
            if al_equal(op, "neg-r"):
                return 61
            elif al_equal(op, "not-r"):
                return 62
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 111):
            if al_equal(op, "or-rr"):
                return 25
            elif al_equal(op, "or-ri"):
                return 32
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 112):
            return xa_op_id_p(op)
        elif al_equal(__xar_case_k, 113):
            if al_equal(op, "quad-data"):
                return 46
            elif al_equal(op, "quad-label"):
                return 47
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 114):
            if al_equal(op, "ret"):
                return 21
            elif al_equal(op, "rep-movsb"):
                return 54
            elif al_equal(op, "rep-movsq"):
                return 55
            elif al_equal(op, "rdtsc"):
                return 68
            elif al_equal(op, "ror-ri32"):
                return 137
            elif al_equal(op, "rdgsbase"):
                return 177
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 115):
            return xa_op_id_s(op)
        elif al_equal(__xar_case_k, 116):
            if al_equal(op, "test-ri"):
                return 13
            elif al_equal(op, "test-rr"):
                return 28
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 117):
            if al_equal(op, "ucomisd-xx"):
                return 91
            elif al_equal(op, "unpcklpd-xx"):
                return 101
            elif al_equal(op, "unpckhpd-xx"):
                return 102
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 118):
            return xa_op_id_v(op)
        elif al_equal(__xar_case_k, 119):
            if al_equal(op, "wrgsbase"):
                return 178
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 120):
            if al_equal(op, "xor-rr"):
                return 27
            elif al_equal(op, "xor-rr32"):
                return 163
            elif al_equal(op, "xor-ri"):
                return 33
            elif al_equal(op, "xgetbv"):
                return 104
            else:
                return xa_op_id_bad(op)
        elif al_equal(__xar_case_k, 122):
            if al_equal(op, "zero-bytes"):
                return 49
            else:
                return xa_op_id_bad(op)
        else:
            return xa_op_id_bad(op)

# Tail-recursively convert any string-head IR instructions into dense numeric-opcode form.
def xa_norm_insts_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if numberp(op):
            return xa_norm_insts_loop(tail(xs), cons(ins, acc))
        else:
            nins = cons(xa_op_id(op), tail(ins))
            return xa_norm_insts_loop(tail(xs), cons(nins, acc))

# Fast-path scan checking whether an instruction list still contains string mnemonics needing normalization.
def xa_has_str_op_p(xs):
    if (xs is None):
        return None
    elif (numberp(head(head(xs))) is None):
        return True
    else:
        return xa_has_str_op_p(tail(xs))

# Normalize an IR stream to numeric opcodes only if any string mnemonics are present.
def xa_norm_insts(xs):
    if (xa_has_str_op_p(xs) is None):
        return xs
    else:
        return xa_norm_insts_loop(xs, None)

# Prepend a zero-operand x86-64 IR instruction onto a reverse instruction accumulator.
def xa_op0(op, acc):
    return cons([xa_op_id(op)], acc)

# Prepend a one-operand x86-64 IR instruction onto a reverse instruction accumulator.
def xa_op1(op, x, acc):
    return cons([xa_op_id(op), x], acc)

# Prepend a two-operand x86-64 IR instruction onto a reverse instruction accumulator.
def xa_op2(op, x, y, acc):
    return cons([xa_op_id(op), x, y], acc)

# Prepend a three-operand x86-64 IR instruction onto a reverse instruction accumulator.
def xa_op3(op, x, y, z, acc):
    return cons([xa_op_id(op), x, y, z], acc)

# Detect symbols with the 'xa-' prefix so xa-asm/xa-emit pass helper calls through unchanged.
def xa_asm_is_xa_sym_p(s):
    if (symbolp(s) is None):
        return None
    else:
        st = string_downcase(str(s))
        return (al_bool((al_len(st) >= 3)) and al_equal(al_sub(st, 0, 3), "xa-"))

# Reject nested xa-asm/xa-emit/xa-cmod-upd/xa-fnctx-upd macros inside instruction pipelines.
def xa_asm_forbid_nested_p(s):
    if (symbolp(s) is None):
        return None
    else:
        st = string_downcase(str(s))
        return (
            al_equal(st, "xa-asm") or
            (al_equal(st, "xa-emit") or (al_equal(st, "xa-cmod-upd") or al_equal(st, "xa-fnctx-upd")))
        )

# Verify an S-expression operand list is nil-terminated before macro-expanding IR steps.
def xa_asm_proper_list_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        return xa_asm_proper_list_p(tail(xs))
    else:
        return None

# Lower one xa-asm step into a threaded xa-op0..3 call or pass through a valid xa-* helper.
def xa_asm_step(op):
    if (symbolp(op) and (not (op is None)) and (not al_eq(op, True))):
        if al_truthy(xa_asm_forbid_nested_p(op)):
            raise RuntimeError(("xa-asm: nested macro step not allowed: " + str(op)))
        else:
            return op
    elif (pairp(op) and al_truthy(xa_asm_is_xa_sym_p(head(op)))):
        if al_truthy(xa_asm_forbid_nested_p(head(op))):
            raise RuntimeError(("xa-asm: nested macro step not allowed: " + str(head(op))))
        else:
            return op
    elif (pairp(op) and symbolp(head(op)) and al_truthy(xa_asm_proper_list_p(tail(op)))):
        mn = string_downcase(str(head(op)))
        id = xa_op_id(mn)
        args = tail(op)
        n = xa_list_len(args)
        if al_equal(n, 0):
            return [sym("xa-op0"), id]
        elif al_equal(n, 1):
            return [sym("xa-op1"), id, nth(0, args)]
        elif al_equal(n, 2):
            return [sym("xa-op2"), id, nth(0, args), nth(1, args)]
        elif al_equal(n, 3):
            return [sym("xa-op3"), id, nth(0, args), nth(1, args), nth(2, args)]
        else:
            raise RuntimeError(("xa-asm: invalid operand count for " + mn))
    else:
        raise RuntimeError("xa-asm: invalid instruction form")

# Tail-recursively expand every step in an xa-asm body into a list of ->> pipeline forms.
def xa_asm_steps_loop(ops, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_asm_steps_loop(tail(ops), cons(xa_asm_step(head(ops)), acc))

# Compile-time macro threading x86-64 IR instructions onto a reverse accumulator via ->>.
# macro
def xa_asm(acc, *ops):
    return cons(sym("->>"), cons(acc, xa_asm_steps_loop(ops, None)))

# Lower one xa-emit step into an xa-cmod-emit call or pass through a valid xa-* module helper.
def xa_emit_step(op):
    if (symbolp(op) and (not (op is None)) and (not al_eq(op, True))):
        if al_truthy(xa_asm_forbid_nested_p(op)):
            raise RuntimeError(("xa-emit: nested macro step not allowed: " + str(op)))
        else:
            return op
    elif (pairp(op) and al_truthy(xa_asm_is_xa_sym_p(head(op)))):
        if al_truthy(xa_asm_forbid_nested_p(head(op))):
            raise RuntimeError(("xa-emit: nested macro step not allowed: " + str(head(op))))
        else:
            return op
    elif (pairp(op) and symbolp(head(op)) and al_truthy(xa_asm_proper_list_p(tail(op)))):
        mn = string_downcase(str(head(op)))
        id = xa_op_id(mn)
        args = tail(op)
        n = xa_list_len(args)
        if (n > 4):
            raise RuntimeError(("xa-emit: invalid operand count for " + mn))
        else:
            return [sym("xa-cmod-emit"), cons(sym("list"), cons(id, args))]
    else:
        raise RuntimeError("xa-emit: invalid instruction form")

# Tail-recursively expand every step in an xa-emit body into a list of ->> pipeline forms.
def xa_emit_steps_loop(ops, acc):
    if (ops is None):
        return reverse(acc)
    else:
        return xa_emit_steps_loop(tail(ops), cons(xa_emit_step(head(ops)), acc))

# Compile-time macro threading x86-64 IR instructions directly onto a compiler module state via ->>.
# macro
def xa_emit(mod, *ops):
    return cons(sym("->>"), cons(mod, xa_emit_steps_loop(ops, None)))

# Linear membership test over small keyword, register, and label lists.
def xa_sys_memq[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), x):
        return True
    else:
        return xa_sys_memq(x, tail(xs))

# Emit cnt pushes of rax (= tag 7 nil) to zero-initialize large GC root frames.
def xa_rt_pro_loop(cnt, acc):
    if (cnt <= 0):
        return acc
    else:
        buf = xa_asm(acc, push(0))
        return xa_rt_pro_loop((cnt - 1), buf)

# Emit cnt compact push-imm 7 instructions to initialize small GC root slots to nil.
def xa_rt_pro_push7_loop(cnt, acc):
    if (cnt <= 0):
        return acc
    else:
        buf = xa_asm(acc, push_i(7))
        return xa_rt_pro_push7_loop((cnt - 1), buf)

# Initialize extra GC-traced stack frame slots with tagged nil (7) using inline pushes or rax.
def xa_rt_pro_slots(extra, acc):
    if (extra <= 0):
        return acc
    elif (extra <= 4):
        return xa_rt_pro_push7_loop(extra, acc)
    else:
        buf = xa_asm(acc, mov_ri(0, 7))
        return xa_rt_pro_loop(extra, buf)

# Emit the standard Alien runtime GC-scannable frame prologue: push rbp, nslots tag, rbx/r14/r15, nil slots, and raw scratch.
# A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
def xa_rt_pro_with(nslots, rawb, acc):
    _n = xa_frame_slots_check(nslots)
    buf = xa_asm(acc, push(5))
    buf_2 = xa_asm(buf, mov_rr(5, 4))
    buf_3 = xa_asm(buf_2, push_i(nslots))
    buf_4 = xa_asm(buf_3, push(3))
    buf_5 = xa_asm(buf_4, push(14))
    buf_6 = xa_asm(buf_5, push(15))
    extra = (nslots - 3)
    buf_7 = xa_rt_pro_slots(extra, buf_6)
    if (rawb > 0):
        return xa_asm(buf_7, sub_ri(4, rawb))
    else:
        return buf_7

# Emit the standard Alien runtime frame epilogue restoring r15/r14/rbx/rsp/rbp and returning.
def xa_rt_epi_onto(acc):
    return xa_asm(acc, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5), ret())

# Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the
# portable-runtime and AIR XAO data emitters).
def xa_rt_data_cstr(lbl, text, acc):
    return xa_asm(acc, label(lbl), ascii(text), zero_bytes(1), align8())

# Emit a labeled 64-bit integer scalar word into .data.
def xa_rt_data_q(lbl, val, acc):
    buf = xa_asm(acc, label(lbl))
    return xa_asm(buf, quad_data(val))

# Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
# (shared by the buffer-based init/quote emitters).
def xa_slot_off(slot: int) -> int:
    s8 = (slot * 8)
    return (-40 - s8)

# Largest GC slot count a counted frame may declare in its `[fp-8]` header: the runtime GC stack walkers scan a frame
# only while that header is below 65536, so the slots of a larger frame would never be traced or updated.
def xa_frame_max_slots() -> int:
    return 65535

# Return `nslots` when a counted frame of that many GC slots stays within `xa-frame-max-slots`; otherwise fail the
# compile, since the GC would silently skip the whole frame and leave its objects stale after the first collection.
def xa_frame_slots_check(nslots: int) -> int:
    if (nslots > xa_frame_max_slots()):
        raise RuntimeError(("Frame error: a counted GC frame needs " + (str(nslots) + " slots, above the 65535 the GC stack walkers scan (nest quoted literals less deeply or split the function)")))
    else:
        return nslots

# Highest init-frame GC slot a quoted `#(...)` literal may stage its elements in for one `rt_b_vec` call (16 KiB of
# slots, half the 4096-slot sandbox frame cap). A literal whose `n` staging slots would end past it is built in place in
# a heap vector instead (one slot), which keeps every startup init frame small and far below `xa-frame-max-slots`
# however wide its quoted vectors are.
def xa_init_qvec_slot_budget() -> int:
    return 2048

# True when a quoted vector literal of `n` elements whose staging slots start at init-frame slot `slot` evaluates its
# elements into consecutive GC slots for `rt_b_vec`; nil selects the in-place build (`rt_w2p_alloc_vec_nil`, then one
# `rt_rem_slot` barrier store per element). Every x86-64 and AArch64 quote emitter and slot counter uses this test.
def xa_init_qvec_staged_p(slot: int, n: int) -> bool:
    return al_bool((al_wrap((slot + n)) <= xa_init_qvec_slot_budget()))

# Emits one static 40-byte first-class builtin closure descriptor (header 10272, entry label, arity, nenv=0, self=nil),
# self-aligned to 8 bytes: its tagged value is address + 4, so an odd start after an unaligned record reads as tag 5.
def xa_rt_data_bclo(clbl, flbl, arity, acc):
    return xa_asm(acc, align8(), label(clbl), quad_data(10272), quad_label(flbl), quad_data(arity), quad_data(0), quad_data(7))

# Pack an even-length list of 32-bit unsigned constants into little-endian 64-bit .data quad words.
def xa_rt_act_emit_u32s_onto(xs, acc):
    if (xs is None):
        return acc
    else:
        w0 = head(xs)
        w1 = nth(1, xs)
        q = ((w1 * 4294967296) + w0)
        return xa_rt_act_emit_u32s_onto(tail(tail(xs)), xa_asm(acc, quad_data(q)))

# Return the 64 FIPS 180-4 SHA-256 round constants K[0..63].
def xa_rt_act_sha_k_list():
    return [
        1116352408,
        1899447441,
        3049323471,
        3921009573,
        961987163,
        1508970993,
        2453635748,
        2870763221,
        3624381080,
        310598401,
        607225278,
        1426881987,
        1925078388,
        2162078206,
        2614888103,
        3248222580,
        3835390401,
        4022224774,
        264347078,
        604807628,
        770255983,
        1249150122,
        1555081692,
        1996064986,
        2554220882,
        2821834349,
        2952996808,
        3210313671,
        3336571891,
        3584528711,
        113926993,
        338241895,
        666307205,
        773529912,
        1294757372,
        1396182291,
        1695183700,
        1986661051,
        2177026350,
        2456956037,
        2730485921,
        2820302411,
        3259730800,
        3345764771,
        3516065817,
        3600352804,
        4094571909,
        275423344,
        430227734,
        506948616,
        659060556,
        883997877,
        958139571,
        1322822218,
        1537002063,
        1747873779,
        1955562222,
        2024104815,
        2227730452,
        2361852424,
        2428436474,
        2756734187,
        3204031479,
        3329325298
    ]

# Emit one 4-round Intel SHA-NI group g (0..15) with interleaved message schedule expansion.
# Expects rsi=block64, r8=&K32[0], xmm1=STATE0[A,B,E,F], xmm2=STATE1[C,D,G,H], xmm8=SHUF_MASK.
def xa_rt_act_emit_shani_group_onto(g, acc):
    m0 = (3 + (g & 3))
    m1 = (3 + ((g + 1) & 3))
    m3 = (3 + ((g + 3) & 3))
    koff = (g * 16)
    a1 = (xa_asm(acc, movdqu_xm(m0, 6, koff), pshufb_xx(m0, 8)) if (g < 4) else acc)
    a2 = xa_asm(a1, movdqu_xm(0, 8, koff), paddd_xx(0, m0), sha256rnds2_xx(2, 1))
    a3 = (
        xa_asm(a2, movdqa_xx(7, m0), palignr_xxi(7, m3, 4), paddd_xx(m1, 7), sha256msg2_xx(m1, m0))
        if ((g >= 3) and (g <= 14))
        else a2
    )
    a4 = xa_asm(a3, pshufd_xxi(0, 0, 14), sha256rnds2_xx(1, 2))
    if ((g >= 1) and (g <= 12)):
        return xa_asm(a4, sha256msg1_xx(m3, m0))
    else:
        return a4

# Tail-recursively emit all 16 4-round SHA-NI groups (rounds 0..63).
def xa_rt_act_emit_shani_groups_loop(g, acc):
    if (g >= 16):
        return acc
    else:
        return xa_rt_act_emit_shani_groups_loop((g + 1), xa_rt_act_emit_shani_group_onto(g, acc))

# Emit the shared 64-round SHA-NI block compression core (saves initial STATE0/STATE1 in xmm9/xmm10 and adds back).
# Preserves all GPRs and xmm8; clobbers xmm0, xmm3..7, xmm9..10 and updates xmm1/xmm2 in place.
def xa_rt_act_emit_shani_64rounds_onto(acc):
    __th_1 = xa_asm(acc, movdqa_xx(9, 1), movdqa_xx(10, 2))
    __th_2 = xa_rt_act_emit_shani_groups_loop(0, __th_1)
    __th_3 = xa_op2("paddd-xx", 1, 9, __th_2)
    return xa_op2("paddd-xx", 2, 10, __th_3)

# Compare two equal-length strings right-to-left so label suffixes (e.g. .L123) diverge immediately.
def xa_str_cmp_rev(s1: str, s2: str, idx: int) -> int:
    if (idx < 0):
        return 0
    else:
        c1 = al_at(s1, idx)
        c2 = al_at(s2, idx)
        if (c1 < c2):
            return -1
        elif (c1 > c2):
            return 1
        else:
            return xa_str_cmp_rev(s1, s2, al_wrap((idx - 1)))

# Fast length-first, reverse-byte string comparator providing a total order for AVL symbol trees.
def xa_str_cmp(s1: str, s2: str) -> int:
    if al_equal(s1, s2):
        return 0
    else:
        l1 = al_len(s1)
        l2 = al_len(s2)
        if (l1 < l2):
            return -1
        elif (l1 > l2):
            return 1
        else:
            return xa_str_cmp_rev(s1, s2, al_wrap((l1 - 1)))

# Return the greater of two numbers (used for AVL subtree height maintenance).
def xa_max2(x, y):
    if (x > y):
        return x
    else:
        return y

# Insert or update a key-value entry in an immutable Stage-0 AVL map.
def xa_avl_put(k, v, tr):
    return map_put(({} if (tr is None) else tr), k, v)

# Look up a string key in an AVL tree, returning (t . val) if present or nil if absent.
def xa_avl_get(k, tr):
    if (tr is None):
        return None
    else:
        v = tr.get(k)
        if (v is None):
            if (k in tr):
                return cons(True, None)
            else:
                return None
        else:
            return cons(True, v)

# Look up a key in a hash-map symbol table, returning (t . val) to disambiguate stored nil from absent.
def xa_sb_get(s, sb):
    if (sb is None):
        return None
    else:
        v = sb.get(s)
        if (v is None):
            if (s in sb):
                return cons(True, None)
            else:
                return None
        else:
            return cons(True, v)

# Insert or update a key in a hash-map symbol table, lazily allocating the map when nil.
def xa_sb_put(s, v, sb):
    return map_put(({} if (sb is None) else sb), s, v)

# Non-consing lookup: returns the stored value directly (nil if absent).
# ONLY use on maps whose stored values are never nil (else absent vs nil is ambiguous).
def xa_sb_get_val(s, sb):
    if (sb is None):
        return None
    else:
        return sb.get(s)

# Non-consing membership test.
def xa_sb_has_p(s, sb):
    if (sb is None):
        return None
    else:
        return al_bool((s in sb))

# Record a label's address/entry in the assembler label map, lazily creating the map if nil.
def xa_lbl_put(lbl, v, ltbl):
    return map_put(({} if (ltbl is None) else ltbl), lbl, v)

# Map x86-64 GPR number 0..15 to its 64-bit Intel/GAS register name (rax..r15).
def xa_reg_name(r: int) -> str:
    __xar_case_k = r
    if al_equal(__xar_case_k, 0):
        return "rax"
    elif al_equal(__xar_case_k, 1):
        return "rcx"
    elif al_equal(__xar_case_k, 2):
        return "rdx"
    elif al_equal(__xar_case_k, 3):
        return "rbx"
    elif al_equal(__xar_case_k, 4):
        return "rsp"
    elif al_equal(__xar_case_k, 5):
        return "rbp"
    elif al_equal(__xar_case_k, 6):
        return "rsi"
    elif al_equal(__xar_case_k, 7):
        return "rdi"
    elif al_equal(__xar_case_k, 8):
        return "r8"
    elif al_equal(__xar_case_k, 9):
        return "r9"
    elif al_equal(__xar_case_k, 10):
        return "r10"
    elif al_equal(__xar_case_k, 11):
        return "r11"
    elif al_equal(__xar_case_k, 12):
        return "r12"
    elif al_equal(__xar_case_k, 13):
        return "r13"
    elif al_equal(__xar_case_k, 14):
        return "r14"
    else:
        return "r15"

# Map x86-64 GPR number 0..15 to its low 8-bit register name (al..r15b).
def xa_reg8_name(r: int) -> str:
    __xar_case_k = r
    if al_equal(__xar_case_k, 0):
        return "al"
    elif al_equal(__xar_case_k, 1):
        return "cl"
    elif al_equal(__xar_case_k, 2):
        return "dl"
    elif al_equal(__xar_case_k, 3):
        return "bl"
    elif al_equal(__xar_case_k, 4):
        return "spl"
    elif al_equal(__xar_case_k, 5):
        return "bpl"
    elif al_equal(__xar_case_k, 6):
        return "sil"
    elif al_equal(__xar_case_k, 7):
        return "dil"
    elif al_equal(__xar_case_k, 8):
        return "r8b"
    elif al_equal(__xar_case_k, 9):
        return "r9b"
    elif al_equal(__xar_case_k, 10):
        return "r10b"
    elif al_equal(__xar_case_k, 11):
        return "r11b"
    elif al_equal(__xar_case_k, 12):
        return "r12b"
    elif al_equal(__xar_case_k, 13):
        return "r13b"
    elif al_equal(__xar_case_k, 14):
        return "r14b"
    else:
        return "r15b"

# Map x86-64 GPR number 0..15 to its 32-bit register name (eax..r15d).
def xa_reg32_name(r: int) -> str:
    __xar_case_k = r
    if al_equal(__xar_case_k, 0):
        return "eax"
    elif al_equal(__xar_case_k, 1):
        return "ecx"
    elif al_equal(__xar_case_k, 2):
        return "edx"
    elif al_equal(__xar_case_k, 3):
        return "ebx"
    elif al_equal(__xar_case_k, 4):
        return "esp"
    elif al_equal(__xar_case_k, 5):
        return "ebp"
    elif al_equal(__xar_case_k, 6):
        return "esi"
    elif al_equal(__xar_case_k, 7):
        return "edi"
    elif al_equal(__xar_case_k, 8):
        return "r8d"
    elif al_equal(__xar_case_k, 9):
        return "r9d"
    elif al_equal(__xar_case_k, 10):
        return "r10d"
    elif al_equal(__xar_case_k, 11):
        return "r11d"
    elif al_equal(__xar_case_k, 12):
        return "r12d"
    elif al_equal(__xar_case_k, 13):
        return "r13d"
    elif al_equal(__xar_case_k, 14):
        return "r14d"
    else:
        return "r15d"

# Map x86-64 GPR number 0..15 to its 16-bit register name (ax..r15w).
def xa_reg16_name(r: int) -> str:
    __xar_case_k = r
    if al_equal(__xar_case_k, 0):
        return "ax"
    elif al_equal(__xar_case_k, 1):
        return "cx"
    elif al_equal(__xar_case_k, 2):
        return "dx"
    elif al_equal(__xar_case_k, 3):
        return "bx"
    elif al_equal(__xar_case_k, 4):
        return "sp"
    elif al_equal(__xar_case_k, 5):
        return "bp"
    elif al_equal(__xar_case_k, 6):
        return "si"
    elif al_equal(__xar_case_k, 7):
        return "di"
    elif al_equal(__xar_case_k, 8):
        return "r8w"
    elif al_equal(__xar_case_k, 9):
        return "r9w"
    elif al_equal(__xar_case_k, 10):
        return "r10w"
    elif al_equal(__xar_case_k, 11):
        return "r11w"
    elif al_equal(__xar_case_k, 12):
        return "r12w"
    elif al_equal(__xar_case_k, 13):
        return "r13w"
    elif al_equal(__xar_case_k, 14):
        return "r14w"
    else:
        return "r15w"

# Format an XMM vector register index as its Intel/GAS name (xmm0..xmm15).
def xa_xmm_name(r: int) -> str:
    return ("xmm" + str(r))

# Format a YMM AVX register index as its Intel/GAS name (ymm0..ymm15).
def xa_ymm_name(r: int) -> str:
    return ("ymm" + str(r))

# Map a condition-code mnemonic string (o/b/e/l/g/...) to its 4-bit x86-64 opcode nibble 0..15.
def xa_cc_code(cc: str) -> int:
    if al_num_eq(al_len(cc), 0):
        return 15
    else:
        __xar_case_k = al_at(cc, 0)
        if al_equal(__xar_case_k, 110):
            if al_equal(cc, "ne"):
                return 5
            elif al_equal(cc, "no"):
                return 1
            elif al_equal(cc, "ns"):
                return 9
            else:
                return 15
        elif al_equal(__xar_case_k, 101):
            if al_equal(cc, "e"):
                return 4
            else:
                return 15
        elif al_equal(__xar_case_k, 108):
            if al_equal(cc, "l"):
                return 12
            elif al_equal(cc, "le"):
                return 14
            else:
                return 15
        elif al_equal(__xar_case_k, 103):
            if al_equal(cc, "ge"):
                return 13
            else:
                return 15
        elif al_equal(__xar_case_k, 97):
            if al_equal(cc, "a"):
                return 7
            elif al_equal(cc, "ae"):
                return 3
            else:
                return 15
        elif al_equal(__xar_case_k, 98):
            if al_equal(cc, "b"):
                return 2
            elif al_equal(cc, "be"):
                return 6
            else:
                return 15
        elif al_equal(__xar_case_k, 111):
            if al_equal(cc, "o"):
                return 0
            else:
                return 15
        elif al_equal(__xar_case_k, 115):
            if al_equal(cc, "s"):
                return 8
            else:
                return 15
        else:
            return 15

# Format the low 8 bits of an integer as a two-character lowercase hex string via table slice.
def xa_hex_byte(b: int) -> str:
    u = (b & 255)
    off = al_wrap((u << 1))
    return al_sub("000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", off, al_wrap((off + 2)))

# Build a hex string of cnt zero bytes using 8-byte chunks for fast padding.
def xa_hex_zeros_loop(cnt: int, acc: XaIrStrList) -> str:
    if (cnt <= 0):
        return xa_join_rev(acc)
    elif (cnt >= 8):
        return xa_hex_zeros_loop(al_wrap((cnt - 8)), cons("0000000000000000", acc))
    else:
        return xa_hex_zeros_loop(al_wrap((cnt - 1)), cons("00", acc))

# Tail-recursively hex-encode bytes of an ASCII/raw string slice into a chunk accumulator.
def xa_hex_str_loop(s: str, idx: int, lim: int, acc: XaIrStrList) -> str:
    if (idx >= lim):
        return xa_join_rev(acc)
    else:
        cc = al_at(s, idx)
        return xa_hex_str_loop(s, al_wrap((idx + 1)), lim, cons(xa_hex_byte(cc), acc))

# Encode a raw byte string into lowercase hex for ELF hex output.
def xa_hex_ascii(s: str) -> str:
    return xa_hex_str_loop(s, 0, al_len(s), None)

# Pack 1 machine-code byte into a tagged fixnum chunk (byte count 1 in bits 56..63).
def xa_pk1(b0: int) -> int:
    return (72057594037927936 | (b0 & 255))

# Pack 2 machine-code bytes little-endian into a single fixnum chunk (length 2 in high byte).
def xa_pk2(b0: int, b1: int) -> int:
    return (144115188075855872 | ((b0 & 255) | al_wrap(((b1 & 255) << 8))))

# Pack 3 machine-code bytes little-endian into a single fixnum chunk (length 3 in high byte).
def xa_pk3(b0: int, b1: int, b2: int) -> int:
    return (216172782113783808 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | al_wrap(((b2 & 255) << 16)))))

# Pack 4 machine-code bytes little-endian into a single fixnum chunk (length 4 in high byte).
def xa_pk4(b0: int, b1: int, b2: int, b3: int) -> int:
    return (288230376151711744 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | al_wrap(((b3 & 255) << 24))))))

# Pack 5 machine-code bytes little-endian into a single fixnum chunk (length 5 in high byte).
def xa_pk5(b0: int, b1: int, b2: int, b3: int, b4: int) -> int:
    return (360287970189639680 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | (al_wrap(((b3 & 255) << 24)) | al_wrap(((b4 & 255) << 32)))))))

# Pack 6 machine-code bytes little-endian into a single fixnum chunk (length 6 in high byte).
def xa_pk6(b0: int, b1: int, b2: int, b3: int, b4: int, b5: int) -> int:
    return (432345564227567616 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | (al_wrap(((b3 & 255) << 24)) | (al_wrap(((b4 & 255) << 32)) | al_wrap(((b5 & 255) << 40))))))))

# Pack a little-endian 32-bit word into a 4-byte fixnum chunk (length 4 in bits 56..63).
def xa_pk_u32(n: int) -> int:
    return (288230376151711744 | (n & 4294967295))

# Pack 1 prefix/opcode byte followed by a little-endian 32-bit word into a 5-byte fixnum chunk.
def xa_pk1_u32(b0: int, n: int) -> int:
    return (360287970189639680 | ((b0 & 255) | al_wrap(((n & 4294967295) << 8))))

# Pack 2 prefix/opcode bytes followed by a little-endian 32-bit word into a 6-byte fixnum chunk.
def xa_pk2_u32(b0: int, b1: int, n: int) -> int:
    return (432345564227567616 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | al_wrap(((n & 4294967295) << 16)))))

# Pack 3 prefix/opcode/ModRM bytes followed by a little-endian 32-bit word into a 7-byte fixnum chunk.
def xa_pk3_u32(b0: int, b1: int, b2: int, n: int) -> int:
    return (504403158265495552 | ((b0 & 255) | (al_wrap(((b1 & 255) << 8)) | (al_wrap(((b2 & 255) << 16)) | al_wrap(((n & 4294967295) << 24))))))

# Emit a 64-bit little-endian integer as two 4-byte packed chunks onto the raw byte stream.
def xa_push_u64_raw(n, acc):
    if ((n >= 0) and (n <= 1152921504606846975)):
        lo = (n & 4294967295)
        hi = (n >> 32)
        return cons(xa_pk_u32(hi), cons(xa_pk_u32(lo), acc))
    else:
        lo = (n % 4294967296)
        diff = (n - lo)
        q = al_div(diff, 4294967296)
        hi = (q % 4294967296)
        a1 = cons(xa_pk_u32(lo), acc)
        return cons(xa_pk_u32(hi), a1)

# Emit cnt bytes of NOP alignment padding as few instructions using pre-packed 1..7-byte fixnum chunks: the
# recommended multi-byte forms 0F 1F /0 (3..7 bytes) and 90 / 90 90 for 1..2, so fall-through paths decode fast.
def xa_push_nops_raw(cnt, acc):
    if (cnt <= 0):
        return acc
    elif (cnt >= 7):
        return xa_push_nops_raw(al_wrap((cnt - 7)), cons(504403158273892111, acc))
    else:
        __xar_case_k = cnt
        if al_equal(__xar_case_k, 6):
            return cons(432345565370453862, acc)
        elif al_equal(__xar_case_k, 5):
            return cons(360287970194104079, acc)
        elif al_equal(__xar_case_k, 4):
            return cons(288230376155913999, acc)
        elif al_equal(__xar_case_k, 3):
            return cons(216172782113791759, acc)
        elif al_equal(__xar_case_k, 2):
            return cons(144115188075892880, acc)
        else:
            return cons(72057594037928080, acc)

# Test whether an integer fits in unsigned 32-bit range [0, 2^32 - 1] (enables shorter mov r32, imm32).
def xa_u32_fits(n):
    return (al_bool((n >= 0)) and al_bool((n <= 4294967295)))

# Test whether an integer fits in signed 32-bit range [-2^31, 2^31 - 1].
def xa_i32_fits(n):
    return (al_bool((n >= -2147483648)) and al_bool((n <= 2147483647)))

# Assert that a displacement, immediate, or branch offset fits in signed 32-bit range.
def xa_chk_i32(n, ctx):
    if al_truthy(xa_i32_fits(n)):
        return n
    else:
        raise RuntimeError(("32-bit immediate/disp/rel out of range: " + ctx))

# Verifies a signed 32-bit relocation fits in `i32`, formatting the label name only on overflow to keep the hot path allocation-free.
# local
def xa_chk_i32_lbl(n: int, lbl):
    if ((n >= -2147483648) and (n <= 2147483647)):
        return n
    else:
        raise RuntimeError(("32-bit immediate/disp/rel out of range: " + xa_gas_lbl(lbl)))

# Test whether a displacement, immediate, or short-branch offset fits in signed 8-bit [-128, 127].
def xa_i8_fits(n: int) -> bool:
    return (al_bool((n >= -128)) and al_bool((n <= 127)))

# Return 1 if register index is extended (r8..r15 / xmm8..xmm15), else 0 for REX/VEX encoding.
def xa_reg_hi(r: int) -> int:
    if (r >= 8):
        return 1
    else:
        return 0

# Extract the low 3-bit hardware register encoding field (0..7).
def xa_reg_lo(r: int) -> int:
    return (r & 7)

# Compose an x86-64 REX prefix byte (0x40 | W<<3 | R<<2 | X<<1 | B).
def xa_rex(w: int, r: int, x: int, b: int) -> int:
    return (64 | (al_wrap((w << 3)) | (al_wrap((r << 2)) | (al_wrap((x << 1)) | b))))

# Encodes a 64-bit x86-64 REX.W (`0x48`) prefix byte with `R` and `B` high-register bits and `X=0`.
def xa_rex_w1(rhi: int, bhi: int) -> int:
    return (72 | (al_wrap((rhi << 2)) | bhi))

# Encodes an x86-64 REX prefix byte with configurable `W`, `R`, and `B` bits and `X=0`.
def xa_rex_rb(w: int, rhi: int, bhi: int) -> int:
    return ((64 | al_wrap((w << 3))) | (al_wrap((rhi << 2)) | bhi))

# Encodes a 64-bit REX.W (`0x48`) prefix byte with only the `B` register-extension bit set.
def xa_rex_b(bhi: int) -> int:
    return (72 | bhi)

# Compose an x86-64 ModR/M byte (mod<<6 | reg<<3 | rm).
def xa_modrm(m: int, reg: int, rm: int) -> int:
    return (al_wrap((m << 6)) | (al_wrap((reg << 3)) | rm))

# O1 streaming peephole emitter: folds push/pop, jmp-to-next-label, redundant movs, and dead imm loads.
# It has no lookahead, so only flag-preserving shifts by 0 are dropped here (never `add/sub/or/xor r, 0`).
def xa_peep_emit(ins, acc):
    op2 = head(ins)
    if (acc is None):
        __xar_case_k = op2
        if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 94):
            if al_num_eq(head(tail(ins)), head(tail(tail(ins)))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
            if al_equal(head(tail(tail(ins))), 0):
                return acc
            else:
                return cons(ins, acc)
        else:
            return cons(ins, acc)
    else:
        prev = head(acc)
        op1 = head(prev)
        __xar_case_k = op2
        if al_equal(__xar_case_k, 0):
            if ((al_num_eq(op1, 7) or al_num_eq(op1, 8)) and al_equal(head(tail(prev)), head(tail(ins)))):
                return cons(ins, tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 1):
            if al_num_eq(head(tail(ins)), head(tail(tail(ins)))):
                return acc
            elif al_num_eq(op1, 1):
                return xa_peep_fold_movmov(prev, ins, acc)
            elif (al_num_eq(op1, 4) and al_num_eq(head(tail(prev)), head(tail(ins)))):
                return xa_peep_emit(ins, tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 2):
            if (al_num_eq(op1, 3) and
                al_num_eq(head(tail(prev)), 5) and
                al_num_eq(head(tail(tail(ins))), 5) and
                al_num_eq(head(tail(tail(prev))), head(tail(tail(tail(ins)))))):
                return xa_peep_fold_storeload(head(tail(tail(tail(prev)))), head(tail(ins)), acc)
            elif (al_num_eq(op1, 2) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_num_eq(head(tail(tail(prev))), head(tail(tail(ins)))) and
                al_num_eq(head(tail(tail(tail(prev)))), head(tail(tail(tail(ins))))) and
                (not al_num_eq(head(tail(prev)), head(tail(tail(prev)))))):
                return acc
            else:
                if al_num_eq(head(tail(tail(ins))), 5):
                    fw = xa_peep_fwd_storeload2(ins, acc)
                    if (fw is None):
                        return cons(ins, acc)
                    else:
                        return fw
                else:
                    return cons(ins, acc)
        elif al_equal(__xar_case_k, 4):
            if ((al_num_eq(op1, 4) or al_num_eq(op1, 1)) and al_num_eq(head(tail(prev)), head(tail(ins)))):
                return xa_peep_emit(ins, tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
            if al_equal(head(tail(tail(ins))), 0):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 19):
            if al_num_eq(op1, 18):
                return xa_peep_fold_pp(head(tail(prev)), head(tail(ins)), tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 79):
            if (al_num_eq(op1, 79) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_num_eq(head(tail(tail(prev))), head(tail(tail(ins))))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 80):
            if ((al_num_eq(op1, 79) and
                    al_num_eq(head(tail(prev)), head(tail(tail(ins)))) and
                    al_num_eq(head(tail(tail(prev))), head(tail(ins)))) or
                (al_num_eq(op1, 80) and
                    al_num_eq(head(tail(prev)), head(tail(ins))) and
                    al_num_eq(head(tail(tail(prev))), head(tail(tail(ins)))))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 94):
            if al_num_eq(head(tail(ins)), head(tail(tail(ins)))):
                return acc
            elif (al_num_eq(op1, 94) and
                ((al_num_eq(head(tail(prev)), head(tail(tail(ins)))) and
                        al_num_eq(head(tail(tail(prev))), head(tail(ins)))) or
                    (al_num_eq(head(tail(prev)), head(tail(ins))) and
                        al_num_eq(head(tail(tail(prev))), head(tail(tail(ins))))))):
                return acc
            else:
                return cons(ins, acc)
        else:
            return cons(ins, acc)

# O1 peephole rule canceling back-to-back inverse or overwritten mov-rr pairs.
def xa_peep_fold_movmov(prev, ins, acc):
    p1 = head(tail(prev))
    p2 = head(tail(tail(prev)))
    i1 = head(tail(ins))
    i2 = head(tail(tail(ins)))
    if (al_num_eq(p1, i2) and al_num_eq(p2, i1)):
        return acc
    elif al_num_eq(p1, i1):
        if al_num_eq(p2, i2):
            return acc
        elif (not al_num_eq(i2, i1)):
            return xa_peep_emit(ins, tail(acc))
        else:
            return cons(ins, acc)
    else:
        return cons(ins, acc)

# Fold push src; pop dst into nothing (same reg) or mov-rr dst, src during O1 peephole.
def xa_peep_fold_pp(src, dst, acc):
    if al_num_eq(src, dst):
        return acc
    else:
        return xa_peep_emit([1, dst, src], acc)

# Forward a value stored to [rbp+off] directly into an immediate reload from the same stack slot.
def xa_peep_fold_storeload(sreg, dreg, acc):
    if al_num_eq(sreg, dreg):
        return acc
    else:
        return xa_peep_emit([1, dreg, sreg], acc)

# Detect flag-preserving no-op IR instructions (self-moves, shifts by 0) to drop anywhere. `add/sub/or/xor r, 0`
# are NOT listed: they rewrite ZF/SF/PF/CF/OF, so they may only be elided when the next real instruction kills EFLAGS.
def xa_peep_nop_p(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 94):
        return al_bool(al_num_eq(nth(1, ins), nth(2, ins)))
    elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
        return al_equal(nth(2, ins), 0)
    else:
        return None

# Tail-recursively drive the O1 peephole pass over an IR stream; returns `'xa-need-norm` if symbolic opcodes appear.
def xa_peep_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        i1 = head(xs)
        r1 = tail(xs)
        op = head(i1)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 94):
            return xa_peep_loop(r1, xa_peep_emit(i1, acc))
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
            if al_equal(nth(2, i1), 0):
                return xa_peep_loop(r1, acc)
            else:
                return xa_peep_loop(r1, cons(i1, acc))
        elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            if (al_equal(nth(2, i1), 0) and al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(r1)))):
                return xa_peep_loop(r1, acc)
            else:
                return xa_peep_loop(r1, cons(i1, acc))
        else:
            if numberp(op):
                return xa_peep_loop(r1, cons(i1, acc))
            else:
                return sym("xa-need-norm")

# Run the O1 peephole optimizer over an instruction list, normalizing symbolic opcodes lazily on demand.
def xa_peephole(insts):
    res = xa_peep_loop(insts, None)
    if al_eq(res, sym("xa-need-norm")):
        return xa_peep_loop(xa_norm_insts_loop(insts, None), None)
    else:
        return res

# Test whether an instruction is a direct jmp or jcc targeting a specific label.
def xa_o2_branch_to_p(ins, lbl):
    op = head(ins)
    if (al_num_eq(op, 7) or al_num_eq(op, 8)):
        return al_equal(nth(1, ins), lbl)
    elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
        return al_equal(nth(2, ins), lbl)
    else:
        return None

# Test whether an instruction unconditionally overwrites a register without reading it first.
def xa_o2_overwrites_reg_p(ins, reg):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 16):
        return al_bool(al_num_eq(nth(1, ins), reg))
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
        return (al_bool(al_num_eq(nth(1, ins), reg)) and al_bool((not al_num_eq(nth(2, ins), reg))))
    else:
        return None

# Advance past consecutive numeric label definitions to inspect the first real instruction at that address.
def xa_o2_skip_labels(xs):
    if (xs is None):
        return None
    elif al_eq(head(head(xs)), 0):
        return xa_o2_skip_labels(tail(xs))
    else:
        return xs

# Promote a small jump-threading alist to a hash map when more than 8 labels are recorded.
def xa_o2_fwd_alist_to_map(xs, m):
    if (xs is None):
        return m
    else:
        e = head(xs)
        return xa_o2_fwd_alist_to_map(tail(xs), map_put(m, head(e), tail(e)))

# Insert a label -> forward-target entry into the O2 jump-threading table (alist for <=8 entries, hash map above).
def xa_o2_fwd_put(lbl, val, tbl, cnt):
    if (cnt < 8):
        return cons(cons(lbl, val), tbl)
    elif al_num_eq(cnt, 8):
        return map_put(xa_o2_fwd_alist_to_map(reverse(tbl), {}), lbl, val)
    else:
        return map_put(tbl, lbl, val)

# Build the O2 jump-threading table mapping labels that land directly on jmp or ret to their targets;
# returns `'xa-need-norm` if any symbolic (non-numeric) opcode is encountered.
def xa_o2_build_fwd_loop(xs, tbl, cnt):
    if (xs is None):
        return tbl
    else:
        ins = head(xs)
        op = head(ins)
        if al_eq(op, 0):
            nxt = xa_o2_skip_labels(tail(xs))
            if (nxt is None):
                return xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
            else:
                lbl = nth(1, ins)
                ni = head(nxt)
                nop = head(ni)
                if (not numberp(nop)):
                    return sym("xa-need-norm")
                elif (al_num_eq(nop, 7) or al_num_eq(nop, 8)):
                    dst = nth(1, ni)
                    if (not al_equal(lbl, dst)):
                        return xa_o2_build_fwd_loop(tail(xs), xa_o2_fwd_put(lbl, cons(1, dst), tbl, cnt), al_wrap((cnt + 1)))
                    else:
                        return xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
                elif al_num_eq(nop, 21):
                    return xa_o2_build_fwd_loop(tail(xs), xa_o2_fwd_put(lbl, cons(2, True), tbl, cnt), al_wrap((cnt + 1)))
                else:
                    return xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
        elif numberp(op):
            return xa_o2_build_fwd_loop(tail(xs), tbl, cnt)
        else:
            return sym("xa-need-norm")

# Chase up to hops entries in the O2 jump-threading table, collapsing jump chains and jmp-to-ret.
def xa_o2_resolve_lbl(lbl, ftbl, hops, isjmp):
    if (hops <= 0):
        return cons(1, lbl)
    else:
        ent = xa_lbl_get_val(lbl, ftbl)
        if (ent is None):
            return cons(1, lbl)
        elif al_num_eq(head(ent), 2):
            if al_truthy(isjmp):
                return cons(2, True)
            else:
                return cons(1, lbl)
        else:
            dst = tail(ent)
            if al_equal(dst, lbl):
                return cons(1, lbl)
            else:
                return xa_o2_resolve_lbl(dst, ftbl, al_wrap((hops - 1)), isjmp)

# Rewrite jmp/jcc targets through the O2 jump-threading table (converting jmp-to-ret into ret).
def xa_o2_thread_inst(ins, ftbl):
    if (ftbl is None):
        return ins
    else:
        op = head(ins)
        if (al_num_eq(op, 7) or al_num_eq(op, 8)):
            lbl = nth(1, ins)
            res = xa_o2_resolve_lbl(lbl, ftbl, 4, True)
            if al_num_eq(head(res), 2):
                return [21]
            elif (not al_equal(tail(res), lbl)):
                return [7, tail(res)]
            else:
                return ins
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            lbl = nth(2, ins)
            res = xa_o2_resolve_lbl(lbl, ftbl, 4, None)
            if (not al_equal(tail(res), lbl)):
                return [5, nth(1, ins), tail(res)]
            else:
                return ins
        else:
            return ins

# Register-only instruction (no store, call, branch, label or implicit register) that a stack-slot reload may be
# forwarded across: returns its destination register, -1 if it writes only flags, or nil if it is not such an op.
def xa_peep_fwd_dst(x):
    __xar_case_k = head(x)
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 163):
        return nth(1, x)
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
        return -1
    else:
        return None

# Walk back over at most `k` already-emitted instructions looking for a store `mov [rbp+off], S` or prior load
# `mov R, [rbp+off]` that a reload of [rbp+off] can be forwarded from; `wmask` accumulates registers written on the
# way. Only register-only ops, conditional branches (fall-through path), and 8-byte stores (`mov-mr`/`mov-mi64`) to
# OTHER, non-overlapping rbp slots may intervene; anything writing rbp is a blocker. Returns source reg, or nil.
def xa_peep_fwd_find(xs, off, k, wmask):
    if ((xs is None) or (k <= 0)):
        return None
    else:
        x = head(xs)
        op = head(x)
        if al_num_eq(op, 3):
            if (not al_num_eq(nth(1, x), 5)):
                return None
            elif al_num_eq(nth(2, x), off):
                sr = nth(3, x)
                if (al_num_eq(sr, 5) or
                    al_num_eq(sr, 4) or
                    (not al_num_eq((wmask & al_wrap((1 << (sr & 63)))), 0))):
                    return None
                else:
                    return sr
            elif ((al_wrap((nth(2, x) - off)) >= 8) or (al_wrap((off - nth(2, x))) >= 8)):
                return xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
            else:
                return None
        elif al_num_eq(op, 142):
            if (al_num_eq(nth(1, x), 5) and
                ((al_wrap((nth(2, x) - off)) >= 8) or (al_wrap((off - nth(2, x))) >= 8))):
                return xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
            else:
                return None
        elif al_num_eq(op, 2):
            xd = nth(1, x)
            if al_num_eq(xd, 5):
                return None
            elif (al_num_eq(nth(2, x), 5) and
                al_num_eq(nth(3, x), off) and
                (not al_num_eq(xd, 4)) and
                al_num_eq((wmask & al_wrap((1 << (xd & 63)))), 0)):
                return xd
            else:
                return xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), (wmask | al_wrap((1 << (xd & 63)))))
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            return xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
        else:
            xd = xa_peep_fwd_dst(x)
            if (xd is None):
                return None
            elif al_num_eq(xd, -1):
                return xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), wmask)
            elif al_num_eq(xd, 5):
                return None
            else:
                return xa_peep_fwd_find(tail(xs), off, al_wrap((k - 1)), (wmask | al_wrap((1 << (xd & 63)))))

# Store/load-to-load forwarding: `mov [rbp+off], S` or `mov S, [rbp+off]` followed by `mov D, [rbp+off]` becomes
# `mov D, S` (or drops the reload when D = S) when intervening instructions leave S and the slot intact (no GC).
# Returns the new accumulator, or nil when the pattern does not apply.
def xa_peep_fwd_storeload2(ins, acc):
    if ((acc is None) or (not al_num_eq(head(tail(tail(ins))), 5))):
        return None
    else:
        sr = xa_peep_fwd_find(acc, head(tail(tail(tail(ins)))), 8, 0)
        if (sr is None):
            return None
        elif al_num_eq(sr, head(tail(ins))):
            return acc
        else:
            return cons([1, head(tail(ins)), sr], acc)

# O2 peephole rule folding dead lea overwrites and combining lea + mov-rm/lea displacements within i32.
def xa_peep_o2_fold_lea(prev, ins, op2, acc, rem):
    if al_num_eq(nth(1, prev), nth(1, ins)):
        if al_num_eq(op2, 4):
            return xa_peep_o2_emit(ins, tail(acc), rem)
        elif (al_num_eq(op2, 1) and (not al_num_eq(nth(2, ins), nth(1, ins)))):
            return xa_peep_o2_emit(ins, tail(acc), rem)
        elif ((al_num_eq(op2, 2) or al_num_eq(op2, 14)) and al_num_eq(nth(1, prev), nth(2, ins))):
            sum_2 = (nth(3, prev) + nth(3, ins))
            if al_truthy(xa_i32_fits(sum_2)):
                return xa_peep_o2_emit([op2, nth(1, ins), nth(2, prev), sum_2], tail(acc), rem)
            else:
                return cons(ins, acc)
        else:
            return cons(ins, acc)
    else:
        return cons(ins, acc)

# Test whether an instruction writes a register or imposes a barrier to cross-instruction peephole copy tracking.
def xa_peep_op_modifies_reg_p(ins, reg):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 178) or al_equal(__xar_case_k, 179):
        return None
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 177):
        return al_bool(al_num_eq(nth(1, ins), reg))
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
        return al_bool(al_num_eq(nth(2, ins), reg))
    else:
        return True

# Test whether a single lookahead instruction is guaranteed to clobber EFLAGS without reading them.
def xa_peep_eflags_safe_next_p(ins):
    if (pairp(ins) is None):
        return None
    else:
        __xar_case_k = head(ins)
        if al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 163):
            return True
        else:
            return None

# Test whether EFLAGS is provably dead across at most `depth` straight-line non-flag-reading instructions before
# reaching an instruction that unconditionally kills EFLAGS without reading them.
def xa_peep_eflags_dead_p(xs, depth):
    if ((xs is None) or (depth <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if al_truthy(xa_peep_nop_p(ins)):
            return xa_peep_eflags_dead_p(tail(xs), depth)
        elif (al_num_eq(op, 50) or al_num_eq(op, 51)):
            return xa_peep_eflags_dead_p(tail(xs), depth)
        elif al_truthy(xa_peep_eflags_safe_next_p(ins)):
            return True
        else:
            __xar_case_k = op
            if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 150):
                return xa_peep_eflags_dead_p(tail(xs), al_wrap((depth - 1)))
            else:
                return None

# Scan lookahead instruction stream skipping nops and align directives to find the next real instruction.
def xa_peep_next_real_ins(xs):
    if (xs is None):
        return None
    elif al_truthy(xa_peep_nop_p(head(xs))):
        return xa_peep_next_real_ins(tail(xs))
    elif al_truthy((lambda op: (al_eq(op, 50) or al_eq(op, 51)))(head(head(xs)))):
        return xa_peep_next_real_ins(tail(xs))
    else:
        return head(xs)

# Drop a dead pure register producer `prev2` sitting immediately behind a non-reading `mov-mr`/`mov-mi64` store
# `prev` when `ins` unconditionally overwrites `prev2`'s destination register without reading it.
def xa_peep_o2_dead_before_store(prev, ins, acc, rem):
    if (tail(acc) is None):
        return None
    else:
        prev2 = head(tail(acc))
        op2a = head(prev2)
        if (al_num_eq(op2a, 1) or
            al_num_eq(op2a, 4) or
            al_num_eq(op2a, 14) or
            (al_num_eq(op2a, 2) and al_num_eq(head(tail(tail(prev2))), 5))):
            ra = head(tail(prev2))
            op1 = head(prev)
            if (al_truthy(xa_o2_overwrites_reg_p(ins, ra)) and
                (not al_num_eq(head(tail(prev)), ra)) and
                (al_num_eq(op1, 142) or (not al_num_eq(head(tail(tail(tail(prev)))), ra)))):
                return xa_peep_o2_emit(ins, cons(prev, tail(tail(acc))), rem)
            else:
                return None
        else:
            return None

# Process mov-rr against immediate previous instruction in O2 peephole pass.
# local
def xa_peep_o2_emit_mov(prev, op1, ins, acc, rem):
    if al_num_eq(op1, 1):
        return xa_peep_o2_fold_movmov(prev, ins, acc, rem)
    elif al_num_eq(op1, 14):
        return xa_peep_o2_fold_lea(prev, ins, 1, acc, rem)
    elif (al_num_eq(op1, 4) and
        al_num_eq(head(tail(prev)), head(tail(ins))) and
        (not al_num_eq(head(tail(tail(ins))), head(tail(ins))))):
        return xa_peep_o2_emit(ins, tail(acc), rem)
    elif (al_num_eq(op1, 2) and
        al_num_eq(head(tail(tail(prev))), 5) and
        al_num_eq(head(tail(prev)), head(tail(ins))) and
        (not al_num_eq(head(tail(tail(ins))), head(tail(ins))))):
        return xa_peep_o2_emit(ins, tail(acc), rem)
    elif (al_num_eq(op1, 3) or al_num_eq(op1, 142)):
        ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem)
        if (ds is None):
            return cons(ins, acc)
        else:
            return ds
    else:
        return cons(ins, acc)

# Fold `mov r, 0` into the shorter zero-latency `xor r64, r64` (`27`) when EFLAGS is provably dead and
# the next instruction does not immediately overwrite or copy-fold `r`.
def xa_peep_o2_zero_ri(ins, acc, rem):
    if (al_equal(head(tail(tail(ins))), 0) and
        (not (pairp(rem) and
            (al_truthy(xa_o2_overwrites_reg_p(head(rem), head(tail(ins)))) or
                (al_num_eq(head(head(rem)), 1) and al_num_eq(nth(2, head(rem)), head(tail(ins))))))) and
        al_truthy(xa_peep_eflags_dead_p(rem, 3))):
        return cons([27, head(tail(ins)), head(tail(ins))], acc)
    else:
        return cons(ins, acc)

# Primary O2 streaming peephole emitter adding label branch-fallthrough elimination, base forwarding, and lea folding.
# EFLAGS-visible rewrites (zero-imm ALU elision, add/sub/shl/sar folds) lazily inspect `rem` for a flag-killing next instruction.
def xa_peep_o2_emit(ins, acc, rem):
    op2 = head(ins)
    if (acc is None):
        if al_num_eq(op2, 4):
            return xa_peep_o2_zero_ri(ins, acc, rem)
        elif ((al_num_eq(op2, 11) or al_num_eq(op2, 12) or al_num_eq(op2, 32) or al_num_eq(op2, 33)) and
            al_equal(head(tail(tail(ins))), 0) and
            al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
            return acc
        else:
            return cons(ins, acc)
    else:
        prev = head(acc)
        op1 = head(prev)
        __xar_case_k = op2
        if al_equal(__xar_case_k, 0):
            return xa_peep_o2_emit_lbl(ins, acc, rem)
        elif al_equal(__xar_case_k, 1):
            if al_num_eq(head(tail(ins)), head(tail(tail(ins)))):
                return acc
            elif ((not (tail(acc) is None)) and al_num_eq(head(head(tail(acc))), 1)):
                prev2 = head(tail(acc))
                ra = head(tail(prev2))
                rb = head(tail(tail(prev2)))
                i1 = head(tail(ins))
                i2 = head(tail(tail(ins)))
                if (((al_num_eq(i1, rb) and al_num_eq(i2, ra)) or (al_num_eq(i1, ra) and al_num_eq(i2, rb))) and
                    (xa_peep_op_modifies_reg_p(prev, ra) is None) and
                    (xa_peep_op_modifies_reg_p(prev, rb) is None)):
                    return acc
                else:
                    return xa_peep_o2_emit_mov(prev, op1, ins, acc, rem)
            else:
                return xa_peep_o2_emit_mov(prev, op1, ins, acc, rem)
        elif al_equal(__xar_case_k, 2):
            if al_num_eq(op1, 1):
                if (al_num_eq(head(tail(prev)), head(tail(ins))) and
                    al_num_eq(head(tail(prev)), head(tail(tail(ins))))):
                    return xa_peep_o2_emit([2, head(tail(ins)), head(tail(tail(prev))), head(tail(tail(tail(ins))))], tail(acc), rem)
                else:
                    return xa_peep_o2_emit_copy3(prev, ins, acc, rem)
            elif al_num_eq(op1, 14):
                return xa_peep_o2_fold_lea(prev, ins, 2, acc, rem)
            elif (al_num_eq(op1, 3) and
                al_num_eq(head(tail(prev)), 5) and
                al_num_eq(head(tail(tail(ins))), 5) and
                al_num_eq(head(tail(tail(prev))), head(tail(tail(tail(ins)))))):
                return xa_peep_o2_fold_storeload(head(tail(tail(tail(prev)))), head(tail(ins)), acc, rem)
            elif (al_num_eq(op1, 2) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_num_eq(head(tail(tail(prev))), head(tail(tail(ins)))) and
                al_num_eq(head(tail(tail(tail(prev)))), head(tail(tail(tail(ins))))) and
                (not al_num_eq(head(tail(prev)), head(tail(tail(prev)))))):
                return acc
            else:
                ds = (
                    xa_peep_o2_dead_before_store(prev, ins, acc, rem)
                    if (al_num_eq(op1, 3) or al_num_eq(op1, 142))
                    else None
                )
                if (not (ds is None)):
                    return ds
                elif al_num_eq(head(tail(tail(ins))), 5):
                    fw = xa_peep_fwd_storeload2(ins, acc)
                    if (fw is None):
                        return cons(ins, acc)
                    else:
                        return fw
                else:
                    return cons(ins, acc)
        elif al_equal(__xar_case_k, 3):
            if (al_num_eq(op1, 1) and
                al_num_eq(head(tail(tail(tail(ins)))), head(tail(prev))) and
                (not al_num_eq(head(tail(prev)), head(tail(tail(prev)))))):
                return cons([3, head(tail(ins)), head(tail(tail(ins))), head(tail(tail(prev)))], acc)
            elif (al_num_eq(op1, 2) and
                al_num_eq(head(tail(tail(prev))), 5) and
                al_num_eq(head(tail(ins)), 5) and
                al_num_eq(head(tail(prev)), head(tail(tail(tail(ins))))) and
                al_num_eq(head(tail(tail(tail(prev)))), head(tail(tail(ins)))) and
                (not al_num_eq(head(tail(prev)), 5))):
                return acc
            elif (al_num_eq(op1, 3) and
                al_num_eq(head(tail(prev)), 5) and
                al_num_eq(head(tail(ins)), 5) and
                al_num_eq(head(tail(tail(prev))), head(tail(tail(ins))))):
                return xa_peep_o2_emit(ins, tail(acc), rem)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 4):
            if al_num_eq(op1, 14):
                return xa_peep_o2_fold_lea(prev, ins, 4, acc, rem)
            elif (al_num_eq(op1, 4) and al_num_eq(head(tail(prev)), head(tail(ins)))):
                return xa_peep_o2_emit(ins, tail(acc), rem)
            elif al_num_eq(op1, 1):
                if al_num_eq(head(tail(prev)), head(tail(ins))):
                    return xa_peep_o2_emit(ins, tail(acc), rem)
                else:
                    return xa_peep_o2_emit_copy3(prev, ins, acc, rem)
            elif (al_num_eq(op1, 2) and
                al_num_eq(head(tail(tail(prev))), 5) and
                al_num_eq(head(tail(prev)), head(tail(ins)))):
                return xa_peep_o2_emit(ins, tail(acc), rem)
            elif (al_num_eq(op1, 3) or al_num_eq(op1, 142)):
                ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem)
                if (not (ds is None)):
                    return ds
                else:
                    return xa_peep_o2_zero_ri(ins, acc, rem)
            else:
                return xa_peep_o2_zero_ri(ins, acc, rem)
        elif al_equal(__xar_case_k, 11):
            if (al_equal(head(tail(tail(ins))), 0) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                return acc
            elif (al_num_eq(op1, 11) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                sum_2 = (head(tail(tail(prev))) + head(tail(tail(ins))))
                if al_equal(sum_2, 0):
                    return tail(acc)
                elif al_truthy(xa_i32_fits(sum_2)):
                    return xa_peep_o2_emit([11, head(tail(ins)), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 12):
            if (al_equal(head(tail(tail(ins))), 0) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                return acc
            elif (al_num_eq(op1, 12) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                sum_2 = (head(tail(tail(prev))) + head(tail(tail(ins))))
                if al_equal(sum_2, 0):
                    return tail(acc)
                elif al_truthy(xa_i32_fits(sum_2)):
                    return xa_peep_o2_emit([12, head(tail(ins)), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 14):
            if al_num_eq(op1, 1):
                if (al_num_eq(head(tail(prev)), head(tail(ins))) and
                    al_num_eq(head(tail(prev)), head(tail(tail(ins))))):
                    return xa_peep_o2_emit([14, head(tail(ins)), head(tail(tail(prev))), head(tail(tail(tail(ins))))], tail(acc), rem)
                else:
                    return xa_peep_o2_emit_copy3(prev, ins, acc, rem)
            elif al_num_eq(op1, 14):
                return xa_peep_o2_fold_lea(prev, ins, 14, acc, rem)
            elif (al_num_eq(op1, 3) or al_num_eq(op1, 142)):
                ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem)
                if (ds is None):
                    return cons(ins, acc)
                else:
                    return ds
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 16):
            if al_num_eq(op1, 1):
                return xa_peep_o2_emit_copy3(prev, ins, acc, rem)
            elif (al_num_eq(op1, 3) or al_num_eq(op1, 142)):
                ds = xa_peep_o2_dead_before_store(prev, ins, acc, rem)
                if (ds is None):
                    return cons(ins, acc)
                else:
                    return ds
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 19):
            if al_num_eq(op1, 18):
                return xa_peep_o2_fold_pp(head(tail(prev)), head(tail(ins)), tail(acc), rem)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 31):
            if (al_num_eq(op1, 31) and al_num_eq(head(tail(prev)), head(tail(ins)))):
                k = (head(tail(tail(prev))) & head(tail(tail(ins))))
                return xa_peep_o2_emit([31, head(tail(ins)), k], tail(acc), rem)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 34):
            if al_equal(head(tail(tail(ins))), 0):
                return acc
            elif (al_num_eq(op1, 34) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                k1 = head(tail(tail(prev)))
                k2 = head(tail(tail(ins)))
                sum_2 = (k1 + k2)
                if ((k1 > 0) and (k1 < 64) and (k2 > 0) and (k2 < 64) and (sum_2 < 64)):
                    return xa_peep_o2_emit([34, head(tail(ins)), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 36):
            if al_equal(head(tail(tail(ins))), 0):
                return acc
            elif (al_num_eq(op1, 36) and
                al_num_eq(head(tail(prev)), head(tail(ins))) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                k1 = head(tail(tail(prev)))
                k2 = head(tail(tail(ins)))
                sum_2 = (k1 + k2)
                if ((k1 > 0) and (k1 < 64) and (k2 > 0) and (k2 < 64) and (sum_2 < 64)):
                    return xa_peep_o2_emit([36, head(tail(ins)), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 35):
            if al_equal(head(tail(tail(ins))), 0):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            if (al_equal(head(tail(tail(ins))), 0) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                return acc
            else:
                return cons(ins, acc)
        else:
            __xar_case_k_2 = op2
            if al_equal(__xar_case_k_2, 79):
                if (al_num_eq(op1, 79) and
                    al_num_eq(head(tail(prev)), head(tail(ins))) and
                    al_num_eq(head(tail(tail(prev))), head(tail(tail(ins))))):
                    return acc
                else:
                    return cons(ins, acc)
            elif al_equal(__xar_case_k_2, 80):
                if ((al_num_eq(op1, 79) and
                        al_num_eq(head(tail(prev)), head(tail(tail(ins)))) and
                        al_num_eq(head(tail(tail(prev))), head(tail(ins)))) or
                    (al_num_eq(op1, 80) and
                        al_num_eq(head(tail(prev)), head(tail(ins))) and
                        al_num_eq(head(tail(tail(prev))), head(tail(tail(ins)))))):
                    return acc
                else:
                    return cons(ins, acc)
            elif al_equal(__xar_case_k_2, 94):
                if (al_num_eq(op1, 94) and
                    ((al_num_eq(head(tail(prev)), head(tail(tail(ins)))) and
                            al_num_eq(head(tail(tail(prev))), head(tail(ins)))) or
                        (al_num_eq(head(tail(prev)), head(tail(ins))) and
                            al_num_eq(head(tail(tail(prev))), head(tail(tail(ins))))))):
                    return acc
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)

# Drop redundant jumps/conditional branches immediately preceding their target label (even across align16).
def xa_peep_o2_emit_lbl(ins, acc, rem):
    lbl = nth(1, ins)
    prev = head(acc)
    if al_truthy(xa_o2_branch_to_p(prev, lbl)):
        return xa_peep_o2_emit(ins, tail(acc), rem)
    elif (al_num_eq(head(prev), 51) and
        (not (tail(acc) is None)) and
        al_truthy(xa_o2_branch_to_p(head(tail(acc)), lbl))):
        return xa_peep_o2_emit(ins, cons(prev, tail(tail(acc))), rem)
    else:
        return cons(ins, acc)

# Identify single-destination producer ops (mov/lea/mov-rrip) eligible for O2 3-instruction copy retargeting.
def xa_peep_o2_copy3_src_p(op):
    return (
        al_bool(al_num_eq(op, 1)) or
        (
            al_bool(al_num_eq(op, 2)) or
            (al_bool(al_num_eq(op, 14)) or (al_bool(al_num_eq(op, 4)) or al_bool(al_num_eq(op, 16))))
        )
    )

# Retarget a producer instruction directly to the final destination register in O2 copy3 folding.
def xa_peep_o2_copy3_rewrite(prev2, rc):
    op2a = head(prev2)
    if (al_num_eq(op2a, 2) or al_num_eq(op2a, 14)):
        return [op2a, rc, nth(2, prev2), nth(3, prev2)]
    else:
        return [op2a, rc, nth(2, prev2)]

# Identify register-immediate ALU/shift opcodes eligible for O2 `mov rA,rB; op rA,imm; mov rB,rA; kill rA` folding.
def xa_peep_o2_alu_ri_p(op):
    return (
        al_bool(al_num_eq(op, 11)) or
        (
            al_bool(al_num_eq(op, 12)) or
            (
                al_bool(al_num_eq(op, 31)) or
                (
                    al_bool(al_num_eq(op, 32)) or
                    (
                        al_bool(al_num_eq(op, 33)) or
                        (al_bool(al_num_eq(op, 34)) or (al_bool(al_num_eq(op, 35)) or al_bool(al_num_eq(op, 36))))
                    )
                )
            )
        )
    )

# O2 3/4-instruction window collapsing `prod rB; mov rC, rB; kill rB` into `prod rC`, and collapsing
# `mov rA, rB; alu-ri rA, imm; mov rB, rA; kill rA` directly into `alu-ri rB, imm` (exact same EFLAGS).
def xa_peep_o2_emit_copy3(prev, ins, acc, rem):
    if ((not (tail(acc) is None)) and al_num_eq(head(prev), 1)):
        prev2 = head(tail(acc))
        op2a = head(prev2)
        if (al_truthy(xa_peep_o2_copy3_src_p(op2a)) and
            al_num_eq(head(tail(tail(prev))), head(tail(prev2))) and
            (not al_num_eq(head(tail(prev)), head(tail(tail(prev))))) and
            al_truthy(xa_o2_overwrites_reg_p(ins, head(tail(prev2))))):
            rc = head(tail(prev))
            if (al_num_eq(op2a, 1) and al_num_eq(rc, head(tail(tail(prev2))))):
                return xa_peep_o2_emit(ins, tail(tail(acc)), rem)
            else:
                return xa_peep_o2_emit(ins, cons(xa_peep_o2_copy3_rewrite(prev2, rc), tail(tail(acc))), rem)
        elif (al_truthy(xa_peep_o2_alu_ri_p(op2a)) and
            al_num_eq(head(tail(tail(prev))), head(tail(prev2))) and
            (not al_num_eq(head(tail(prev)), head(tail(tail(prev))))) and
            (not (tail(tail(acc)) is None)) and
            al_truthy(xa_o2_overwrites_reg_p(ins, head(tail(prev2))))):
            prev3 = head(tail(tail(acc)))
            if (al_num_eq(head(prev3), 1) and
                al_num_eq(nth(1, prev3), head(tail(prev2))) and
                al_num_eq(nth(2, prev3), head(tail(prev)))):
                return xa_peep_o2_emit(ins, cons([op2a, head(tail(prev)), head(tail(tail(prev2)))], tail(tail(tail(acc)))), rem)
            else:
                return cons(ins, acc)
        else:
            return cons(ins, acc)
    else:
        return cons(ins, acc)

# O2 peephole rule canceling redundant/inverse mov-rr pairs or delegating to 3-instruction copy folding.
def xa_peep_o2_fold_movmov(prev, ins, acc, rem):
    p1 = head(tail(prev))
    p2 = head(tail(tail(prev)))
    i1 = head(tail(ins))
    i2 = head(tail(tail(ins)))
    if (al_num_eq(p1, i2) and al_num_eq(p2, i1)):
        return acc
    elif al_num_eq(p1, i1):
        if al_num_eq(p2, i2):
            return acc
        elif (not al_num_eq(i2, i1)):
            return xa_peep_o2_emit(ins, tail(acc), rem)
        else:
            return cons(ins, acc)
    else:
        return xa_peep_o2_emit_copy3(prev, ins, acc, rem)

# Fold push src; pop dst into nothing or mov-rr dst, src during O2 peephole.
def xa_peep_o2_fold_pp(src, dst, acc, rem):
    if al_num_eq(src, dst):
        return acc
    else:
        return xa_peep_o2_emit([1, dst, src], acc, rem)

# Forward a stored rbp stack value directly into a subsequent reload during O2 peephole.
def xa_peep_o2_fold_storeload(sreg, dreg, acc, rem):
    if al_num_eq(sreg, dreg):
        return acc
    else:
        return xa_peep_o2_emit([1, dreg, sreg], acc, rem)

# Combine dead-code elimination, jump threading and folding. Return (insts . t) on change, else nil.
# local
def xa_peep_o2_loop(xs, acc, ftbl, dead, chg):
    if (xs is None):
        if al_truthy(chg):
            return cons(reverse(acc), True)
        else:
            return None
    else:
        orig = head(xs)
        r1 = tail(xs)
        op0 = head(orig)
        if al_truthy(dead):
            if al_num_eq(op0, 0):
                a1 = xa_peep_o2_emit(orig, acc, r1)
                return xa_peep_o2_loop(r1, a1, ftbl, None, (
                    chg
                    if al_truthy(chg)
                    else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                ))
            elif ((op0 >= 46) and (op0 <= 51)):
                return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, True, chg)
            else:
                return xa_peep_o2_loop(r1, acc, ftbl, True, True)
        else:
            __xar_case_k = op0
            if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
                a1 = xa_peep_o2_emit(orig, acc, r1)
                return xa_peep_o2_loop(r1, a1, ftbl, None, (
                    chg
                    if al_truthy(chg)
                    else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                ))
            elif al_equal(__xar_case_k, 1):
                if al_num_eq(head(tail(orig)), head(tail(tail(orig)))):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(orig, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 14):
                i0 = (
                    [1, head(tail(orig)), head(tail(tail(orig)))]
                    if al_num_eq(head(tail(tail(tail(orig)))), 0)
                    else orig
                )
                if (al_num_eq(head(i0), 1) and al_num_eq(head(tail(i0)), head(tail(tail(i0))))):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(i0, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (al_eq(i0, orig) and pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 36):
                if al_equal(head(tail(tail(orig))), 0):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(orig, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 35):
                if al_equal(head(tail(tail(orig))), 0):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, None, chg)
            elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
                ti = (orig if (ftbl is None) else xa_o2_thread_inst(orig, ftbl))
                nchg = (chg if al_truthy(chg) else al_bool((not al_eq(ti, orig))))
                return xa_peep_o2_loop(r1, cons(ti, acc), ftbl, True, nchg)
            elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
                ti = (orig if (ftbl is None) else xa_o2_thread_inst(orig, ftbl))
                nchg = (chg if al_truthy(chg) else al_bool((not al_eq(ti, orig))))
                return xa_peep_o2_loop(r1, cons(ti, acc), ftbl, None, nchg)
            elif al_equal(__xar_case_k, 21):
                return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, True, chg)
            else:
                __xar_case_k_2 = op0
                if al_equal(__xar_case_k_2, 60):
                    return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, True, chg)
                elif al_equal(__xar_case_k_2, 79) or al_equal(__xar_case_k_2, 80):
                    a1 = xa_peep_o2_emit(orig, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
                elif al_equal(__xar_case_k_2, 94):
                    if al_num_eq(head(tail(orig)), head(tail(tail(orig)))):
                        return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                    else:
                        a1 = xa_peep_o2_emit(orig, acc, r1)
                        return xa_peep_o2_loop(r1, a1, ftbl, None, (
                            chg
                            if al_truthy(chg)
                            else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                        ))
                else:
                    return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, None, chg)

# Reuse the original forward list if no rewrite changed any instruction or its position.
# local
def xa_peep_o2_run(insts, ftbl):
    res = xa_peep_o2_loop(insts, None, ftbl, None, None)
    if (res is None):
        return cons(insts, None)
    else:
        return res

# Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes.
def xa_peep_o2_pass_chg(insts):
    ftbl = xa_o2_build_fwd_loop(insts, None, 0)
    if al_eq(ftbl, sym("xa-need-norm")):
        n = xa_norm_insts_loop(insts, None)
        return xa_peep_o2_run(n, xa_o2_build_fwd_loop(n, None, 0))
    else:
        return xa_peep_o2_run(insts, ftbl)

# Build the jump-threading table and execute one full O2 optimization pass over an IR stream.
def xa_peep_o2_pass(insts):
    return head(xa_peep_o2_pass_chg(insts))

# Run two consecutive O2 peephole/threading/DCE passes so secondary simplifications converge.
def xa_peephole_o2(insts):
    p1 = xa_peep_o2_pass_chg(insts)
    if al_truthy(tail(p1)):
        return xa_peep_o2_pass(head(p1))
    else:
        return head(p1)

# Bitmask with bits 0..k-1 set: the GC slots a running count of k scans.
def xa_gcd_lowmask(k):
    if (k <= 0):
        return 0
    else:
        return al_wrap((al_wrap((1 << (k & 63))) - 1))

# Count of slots needed to cover a slot mask: one plus the index of its highest set bit (0 when empty).
def xa_gcd_hibit(m, i):
    if al_num_eq(m, 0):
        return i
    else:
        return xa_gcd_hibit((m >> 1), al_wrap((i + 1)))

# Memory operand of an IR instruction as (base disp width kind): kind 0 load, 1 validating 8-byte store,
# 2 other store, 3 read-modify-write, 4 lea, 5 indexed (disp/width unknown); nil when it has none.
def xa_gcd_memop(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 38):
        return [
            nth(2, ins),
            nth(3, ins),
            (lambda __xar_k: (8 if al_equal(__xar_k, 2) else (4 if al_equal(__xar_k, 135) else (2 if al_equal(__xar_k, 143) else 1))))(op),
            0
        ]
    elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 171):
        return [
            nth(2, ins),
            nth(3, ins),
            (lambda __xar_k: (32 if al_equal(__xar_k, 106) or al_equal(__xar_k, 121) or al_equal(__xar_k, 127) else (16 if al_equal(__xar_k, 81) or al_equal(__xar_k, 97) or al_equal(__xar_k, 134) or al_equal(__xar_k, 171) else (4 if al_equal(__xar_k, 114) or al_equal(__xar_k, 126) else 8))))(op),
            0
        ]
    elif al_equal(__xar_case_k, 3):
        return [nth(1, ins), nth(2, ins), 8, 1]
    elif al_equal(__xar_case_k, 142):
        return [
            nth(1, ins),
            nth(2, ins),
            8,
            (1 if (al_equal(nth(3, ins), 7) or al_num_eq((nth(3, ins) & 7), 0)) else 2)
        ]
    elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        return [
            nth(1, ins),
            nth(2, ins),
            (lambda __xar_k: (1 if al_equal(__xar_k, 39) else (2 if al_equal(__xar_k, 144) else (4 if al_equal(__xar_k, 136) or al_equal(__xar_k, 115) else (8 if al_equal(__xar_k, 96) else (16 if al_equal(__xar_k, 98) or al_equal(__xar_k, 151) else 32))))))(op),
            2
        ]
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        return [nth(1, ins), nth(2, ins), 8, 3]
    elif al_equal(__xar_case_k, 14):
        return [nth(2, ins), nth(3, ins), 0, 4]
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148):
        return [nth(2, ins), None, None, 5]
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45):
        return [nth(1, ins), None, None, 5]
    else:
        return None

# Register operand positions (excluding memory bases) of a known IR opcode, or 'unk for an opcode the pass does not model.
def xa_gcd_regpos(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55) or al_equal(__xar_case_k, 68) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 103) or al_equal(__xar_case_k, 104) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 150):
        return None
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 163):
        return [1, 2]
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 177) or al_equal(__xar_case_k, 178):
        return [1]
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143):
        return [1]
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        return [3]
    elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 140):
        return [2]
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148):
        return [1, 3]
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45):
        return [2, 3]
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 145):
        return [2, 3]
    elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 179):
        return None
    else:
        return sym("unk")

# True when register r occupies one of the given operand positions of ins.
def xa_gcd_reg_at_p(ins, poss, r):
    if (poss is None):
        return None
    elif al_equal(nth(head(poss), ins), r):
        return True
    else:
        return xa_gcd_reg_at_p(ins, tail(poss), r)

# Slot mask of the rbp-relative byte range [lo, lo+w) inside the GC area of an n-slot frame, or -1 when the range
# touches the count header or straddles the GC area boundary (0 when it lies wholly outside the area).
def xa_gcd_range_mask(lo, w, n):
    hi = al_wrap((lo + al_wrap(((1 if (w < 1) else w) - 1))))
    gclo = al_wrap((-8 - al_wrap((8 * n))))
    if (lo >= 0):
        return 0
    elif (hi < gclo):
        return 0
    elif (hi >= -8):
        return -1
    elif (lo < gclo):
        return -1
    else:
        ihi = (al_wrap((-9 - lo)) >> 3)
        ilo = (al_wrap((-9 - hi)) >> 3)
        return (xa_gcd_lowmask(al_wrap((ihi + 1))) & (xa_gcd_lowmask(ilo) ^ -1))

# True when ins may sit between a slot-address lea and the call that consumes it: a simple move/lea/store that
# neither reads nor overwrites any pending staged-pointer register.
def xa_gcd_window_ok_p(ins, regs):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 70):
        return al_bool((not al_truthy(xa_sys_memq(nth(1, ins), regs))))
    elif al_equal(__xar_case_k, 1):
        return (
            al_bool((not al_truthy(xa_sys_memq(nth(1, ins), regs)))) and
            al_bool((not al_truthy(xa_sys_memq(nth(2, ins), regs))))
        )
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
        return (
            al_bool((not al_truthy(xa_sys_memq(nth(1, ins), regs)))) and
            al_bool((not al_truthy(xa_sys_memq(nth(2, ins), regs))))
        )
    elif al_equal(__xar_case_k, 3):
        return (
            al_bool((not al_truthy(xa_sys_memq(nth(1, ins), regs)))) and
            al_bool((not al_truthy(xa_sys_memq(nth(3, ins), regs))))
        )
    elif al_equal(__xar_case_k, 142):
        return al_bool((not al_truthy(xa_sys_memq(nth(1, ins), regs))))
    else:
        return None

# Caller-saved registers that may carry a staged-argument slot pointer into the call that consumes it.
def xa_gcd_scratch_reg_p(r):
    return xa_sys_memq(r, [0, 1, 2, 6, 7, 8, 9, 10, 11])

# Jump tables emitted to the data section, as label -> list of target labels (data entries in forward order).
def xa_gcd_jtables(ds, cur, acc):
    if (ds is None):
        return acc
    elif al_num_eq(head(head(ds)), 0):
        return xa_gcd_jtables(tail(ds), nth(1, head(ds)), acc)
    elif (al_num_eq(head(head(ds)), 47) and (not (cur is None))):
        return xa_gcd_jtables(tail(ds), cur, map_put(acc, cur, cons(nth(1, head(ds)), (acc.get(cur) if (cur in acc) else None))))
    else:
        return xa_gcd_jtables(tail(ds), None, acc)

# Data entries a function added to the module data accumulator: the prefix of CUR before OLD, in forward order.
def xa_gcd_new_data(cur, old, acc):
    if ((cur is None) or al_eq(cur, old)):
        return acc
    else:
        return xa_gcd_new_data(tail(cur), old, cons(head(cur), acc))

# Label pre-pass over the instruction chunks: (ids leas jmpr-p count), IDS numbering the function's labels 0, 1,
# ... in order (map label -> id), LEAS the labels materialized by lea-rip, JMPR-P whether it has an indirect jump,
# COUNT the number of label definitions (more than the size of IDS only if a label is defined twice).
def xa_gcd_label_ids(xs, chunks, k, ids, leas, jr):
    if (xs is None):
        if (chunks is None):
            return [ids, leas, jr, k]
        else:
            return xa_gcd_label_ids(head(chunks), tail(chunks), k, ids, leas, jr)
    elif al_eq(head(head(xs)), 0):
        return xa_gcd_label_ids(tail(xs), chunks, al_wrap((k + 1)), map_put(ids, head(tail(head(xs))), k), leas, jr)
    elif al_eq(head(head(xs)), 15):
        return xa_gcd_label_ids(tail(xs), chunks, k, ids, cons(head(tail(tail(head(xs)))), leas), jr)
    elif al_eq(head(head(xs)), 60):
        return xa_gcd_label_ids(tail(xs), chunks, k, ids, leas, True)
    else:
        return xa_gcd_label_ids(tail(xs), chunks, k, ids, leas, jr)

# Ids of the labels of a list that the function defines (address-taken code labels = possible landing pads).
def xa_gcd_local_ids(ls, ids, acc):
    if (ls is None):
        return acc
    elif ((head(ls) in ids) and (not al_truthy(xa_sys_memq(ids.get(head(ls)), acc)))):
        return xa_gcd_local_ids(tail(ls), ids, cons(ids.get(head(ls)), acc))
    else:
        return xa_gcd_local_ids(tail(ls), ids, acc)

# True when ins may disturb a jump-table dispatch register rb between its table load and the jmp-r: control flow,
# an opcode the pass does not model, or any use of rb as a register operand or memory base.
def xa_gcd_jt_touch_p(ins, rb):
    op = head(ins)
    rp = xa_gcd_regpos(op)
    mo = xa_gcd_memop(ins)
    return al_or(
        xa_sys_memq(op, [0, 5, 6, 7, 8, 9, 21, 46, 47, 48, 49, 59, 60]),
        lambda: (
            True
            if al_eq(rp, sym("unk"))
            else al_or(
                xa_gcd_reg_at_p(ins, rp, rb),
                lambda: (al_bool((not (mo is None))) and al_equal(head(mo), rb))
            )
        )
    )

# True when the instructions after a table load, up to K of them, reach the jmp-r JINS itself without disturbing rb.
def xa_gcd_jt_gap_ok_p(xs, jins, rb, k):
    if (xs is None):
        return None
    elif al_eq(head(xs), jins):
        return True
    elif ((k <= 0) or al_truthy(xa_gcd_jt_touch_p(head(xs), rb))):
        return None
    else:
        return xa_gcd_jt_gap_ok_p(tail(xs), jins, rb, al_wrap((k - 1)))

# True when TAIL (the instruction list from a lea-rip of a jump table) is exactly a dispatch through it ending at the
# jmp-r JINS: lea-rip rA, table; mov rB, [rA + idx*8]; up to two instructions that leave rB alone; jmp-r rB.
def xa_gcd_jt_match_p(tail_2, jins):
    lea = head(tail_2)
    ld = (head(tail(tail_2)) if pairp(tail(tail_2)) else None)
    return (
        (
            (
                (
                    (
                        xa_gcd_jt_gap_ok_p(tail(tail(tail_2)), jins, nth(1, jins), 2)
                        if al_equal(nth(1, ld), nth(1, jins))
                        else None
                    )
                    if al_equal(nth(2, ld), nth(1, lea))
                    else None
                )
                if al_eq(head(ld), 44)
                else None
            )
            if al_eq(head(lea), 15)
            else None
        )
        if pairp(ld)
        else None
    )

# Ids of a jump table's targets, or 'all when a target is not a label of this function.
def xa_gcd_table_ids(ls, ids, acc):
    if (ls is None):
        return acc
    elif (head(ls) in ids):
        return xa_gcd_table_ids(tail(ls), ids, cons(ids.get(head(ls)), acc))
    else:
        return sym("all")

# Flush the pending GC slot effects as an event.
def xa_gcd_flush(gen, kill, evs):
    if (al_num_eq(gen, 0) and al_num_eq(kill, 0)):
        return evs
    else:
        return cons([0, gen, kill], evs)

# Effect of an rbp-based memory operand (base disp width kind) or 'bail: (gen kill st).
def xa_gcd_fwd_rbp(ins, i, mo, gen, kill, st):
    m = xa_gcd_range_mask(nth(1, mo), nth(2, mo), st[2])
    knd = nth(3, mo)
    pregs = st[5]
    if al_truthy(st[4]):
        return sym("bail")
    elif al_num_eq(knd, 5):
        return sym("bail")
    elif (m < 0):
        return sym("bail")
    elif al_num_eq(m, 0):
        return [gen, kill, st]
    elif ((not (pregs is None)) and (not al_num_eq(knd, 4))):
        return sym("bail")
    elif al_num_eq(knd, 0):
        return [(gen | (m & (kill ^ -1))), kill, st]
    elif (al_num_eq(knd, 1) and al_num_eq((nth(1, mo) & 7), 0) and al_num_eq(m, (m & al_wrap((0 - m))))):
        return [gen, (kill | m), st]
    elif (al_num_eq(knd, 4) and
        al_truthy(xa_gcd_scratch_reg_p(nth(1, ins))) and
        (not al_truthy(xa_sys_memq(nth(1, ins), pregs)))):
        return [
            gen,
            kill,
            map_put(map_put((map_put(st, 11, i) if (pregs is None) else st), 5, cons(nth(1, ins), pregs)), 6, (st[6] | xa_gcd_lowmask(xa_gcd_hibit(m, 0))))
        ]
    else:
        return sym("bail")

# Effect of any other instruction (register operands, memory operands, lea-rip) or 'bail: (gen kill st).
def xa_gcd_fwd_mem(ins, i, gen, kill, st):
    rp = xa_gcd_regpos(head(ins))
    pregs = st[5]
    if al_eq(rp, sym("unk")):
        return sym("bail")
    elif al_truthy(xa_gcd_reg_at_p(ins, rp, 5)):
        return sym("bail")
    elif ((not (pregs is None)) and (not al_truthy(xa_gcd_window_ok_p(ins, pregs)))):
        return sym("bail")
    elif al_eq(head(ins), 15):
        return [gen, kill, map_put(st, 7, nth(2, ins))]
    else:
        mo = xa_gcd_memop(ins)
        if (mo is None):
            return [gen, kill, st]
        elif al_eq(head(mo), 4):
            if (al_num_eq(nth(3, mo), 4) and al_truthy(st[4])):
                return [gen, kill, st]
            else:
                return sym("bail")
        elif al_eq(head(mo), 5):
            return xa_gcd_fwd_rbp(ins, i, mo, gen, kill, st)
        else:
            return [gen, kill, st]

# Generic forward step through xa-gcd-fwd-mem.
def xa_gcd_fwd_gen(xs, i, gen, kill, evs, st):
    r = xa_gcd_fwd_mem(head(xs), i, gen, kill, st)
    if al_eq(r, sym("bail")):
        return sym("bail")
    elif al_eq(head(head(xs)), 15):
        return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), nth(0, r), nth(1, r), evs, map_put(nth(2, r), 8, xs))
    else:
        return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), nth(0, r), nth(1, r), evs, nth(2, r))

# Close a block at an exit: flush, emit the exit event and leave frame-dead mode (no staged pointer may be pending).
def xa_gcd_fwd_exit(xs, i, gen, kill, evs, st):
    if (not (st[5] is None)):
        return sym("bail")
    else:
        return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([4], xa_gcd_flush(gen, kill, evs)), (map_put(st, 4, None) if al_truthy(st[4]) else st))

# Forward validation pass over the instruction chunks: checks every rbp use, records GC slot effects, labels,
# branches, calls and exits as reversed events. Returns (events . instruction-count) or 'bail. Code after the
# epilogue's mov rsp, rbp may only pop rbp, use non-rbp operands and leave the function.
def xa_gcd_fwd(xs, i, gen, kill, evs, st):
    if (xs is None):
        more = st[9]
        if (not (more is None)):
            return xa_gcd_fwd(head(more), i, gen, kill, evs, map_put(st, 9, tail(more)))
        elif ((not (st[5] is None)) or al_truthy(st[4])):
            return sym("bail")
        else:
            return cons(xa_gcd_flush(gen, kill, evs), i)
    else:
        ins = head(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138):
            if (al_eq(head(tail(ins)), 5) or (not (st[5] is None))):
                return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 163):
            if (al_eq(head(tail(ins)), 5) or al_eq(head(tail(tail(ins))), 5) or (not (st[5] is None))):
                return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
        elif al_equal(__xar_case_k, 2):
            b = head(tail(tail(ins)))
            if (al_eq(b, 5) and (st[5] is None) and (not al_truthy(st[4])) and (not al_eq(head(tail(ins)), 5))):
                m = xa_gcd_range_mask(nth(3, ins), 8, st[2])
                if al_num_eq(m, 0):
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                elif (m > 0):
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), (gen | (m & (kill ^ -1))), kill, evs, st)
                else:
                    return sym("bail")
            elif (al_eq(b, 5) or al_eq(b, 4) or al_eq(head(tail(ins)), 5) or (not (st[5] is None))):
                return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
        elif al_equal(__xar_case_k, 3):
            b = head(tail(ins))
            if (al_eq(b, 5) and (st[5] is None) and (not al_truthy(st[4])) and (not al_eq(nth(3, ins), 5))):
                m = xa_gcd_range_mask(nth(2, ins), 8, st[2])
                if al_num_eq(m, 0):
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                elif ((m > 0) and al_num_eq((nth(2, ins) & 7), 0)):
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, (kill | m), evs, st)
                else:
                    return sym("bail")
            elif (al_eq(b, 5) or al_eq(b, 4) or al_eq(nth(3, ins), 5) or (not (st[5] is None))):
                return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
        elif al_equal(__xar_case_k, 0):
            if (al_truthy(st[4]) or (not (st[5] is None))):
                return sym("bail")
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([1, st[0].get(head(tail(ins))), i], xa_gcd_flush(gen, kill, evs)), st)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            id = st[0].get(nth(2, ins))
            if (al_truthy(st[4]) or (not (st[5] is None))):
                return sym("bail")
            elif (not (id is None)):
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([2, id, i], xa_gcd_flush(gen, kill, evs)), st)
            elif al_truthy(st[1]):
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([7, i, 0], xa_gcd_flush(gen, kill, evs)), st)
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            id = st[0].get(head(tail(ins)))
            if (not (st[5] is None)):
                return sym("bail")
            elif (not (id is None)):
                if al_truthy(st[4]):
                    return sym("bail")
                else:
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([3, id, i], xa_gcd_flush(gen, kill, evs)), st)
            elif (al_truthy(st[1]) and (not al_truthy(st[4]))):
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([4], cons([7, i, 1], xa_gcd_flush(gen, kill, evs))), st)
            else:
                return xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
        elif al_equal(__xar_case_k, 60):
            if ((not (st[5] is None)) or al_eq(head(tail(ins)), 5)):
                return sym("bail")
            elif al_truthy(st[4]):
                return xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
            else:
                tl = st[7]
                jt = st[10]
                tids = (
                    xa_gcd_table_ids(jt.get(tl), st[0], None)
                    if ((not (tl is None)) and
                        pairp(st[8]) and
                        (tl in jt) and
                        al_truthy(xa_gcd_jt_match_p(st[8], ins)))
                    else sym("all")
                )
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([5, tids, i], xa_gcd_flush(gen, kill, evs)), st)
        elif al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 59):
            if al_truthy(st[4]):
                return sym("bail")
            elif (al_eq(op, 59) and al_eq(head(tail(ins)), 5)):
                return sym("bail")
            else:
                sp = (2 if (al_eq(op, 9) and (head(tail(ins)) in st[3])) else 1)
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([6, i, st[6], sp, (i if (st[5] is None) else st[11])], xa_gcd_flush(gen, kill, evs)), (st if (st[5] is None) else map_put(map_put(st, 5, None), 6, 0)))
        elif al_equal(__xar_case_k, 21):
            if al_truthy(st[4]):
                return xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
            else:
                return sym("bail")
        elif al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49):
            if al_truthy(st[4]):
                return sym("bail")
            else:
                return xa_gcd_fwd_exit(xs, i, gen, kill, evs, st)
        elif al_equal(__xar_case_k, 1):
            if (al_eq(head(tail(ins)), 4) and al_eq(head(tail(tail(ins))), 5)):
                if (al_truthy(st[4]) or (not (st[5] is None))):
                    return sym("bail")
                else:
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), 0, 0, cons([4], xa_gcd_flush(gen, kill, evs)), map_put(st, 4, True))
            elif (al_eq(head(tail(ins)), 5) or al_eq(head(tail(tail(ins))), 5) or (not (st[5] is None))):
                return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
            else:
                return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
        elif al_equal(__xar_case_k, 19):
            if al_eq(head(tail(ins)), 5):
                if al_truthy(st[4]):
                    return xa_gcd_fwd(tail(xs), al_wrap((i + 1)), gen, kill, evs, st)
                else:
                    return sym("bail")
            else:
                return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)
        else:
            return xa_gcd_fwd_gen(xs, i, gen, kill, evs, st)

# Live-in of label id t while walking backward: this pass's value when the label was already visited and is
# near (CUR lists the visited labels k, k+1, ... in order), else -1 - (the previous pass's value), flagging staleness.
def xa_gcd_lv(t1, k, cur, old):
    d = al_wrap((t1 - k))
    if ((d >= 0) and (d < 48)):
        return nth(d, cur)
    else:
        return al_wrap((-1 - al_vec_ref(old, t1)))

# Union of the live-ins of a list of label ids as (mask . stale-p).
def xa_gcd_lv_union(ts, k, cur, old, acc, stale):
    if (ts is None):
        return cons(acc, stale)
    else:
        v = xa_gcd_lv(head(ts), k, cur, old)
        if (v < 0):
            return xa_gcd_lv_union(tail(ts), k, cur, old, (acc | al_wrap((-1 - v))), True)
        else:
            return xa_gcd_lv_union(tail(ts), k, cur, old, (acc | v), stale)

# List of label ids 0..n-1.
def xa_gcd_iota(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_gcd_iota(al_wrap((n - 1)), cons(al_wrap((n - 1)), acc))

# Backward state vector: 0 old (previous pass values), 1 handler ids, 2 n labels, 3 changed-p, 4 stale-p.
# One backward liveness pass over the reversed events. LIVE is the GC slot set live at the current point, K the id
# of the nearest following label (its block region), CUR this pass's label values. Records every GC safepoint as
# (vec idx live-after region ins) in program order, INS the index its count store goes before. Returns (vec cur entry-live records changed-p stale-p).
def xa_gcd_bwd(evs, live, k, cur, recs, bs):
    if (evs is None):
        return [cur, live, recs, bs[3], bs[4]]
    else:
        e = head(evs)
        tag = e[0]
        __xar_case_k = tag
        if al_equal(__xar_case_k, 0):
            return xa_gcd_bwd(tail(evs), (e[1] | (live & (e[2] ^ -1))), k, cur, recs, bs)
        elif al_equal(__xar_case_k, 1):
            id = e[1]
            return xa_gcd_bwd(tail(evs), live, id, cons(live, cur), recs, (bs if (al_truthy(bs[3]) or al_num_eq(live, al_vec_ref(bs[0], id))) else map_put(bs, 3, True)))
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3):
            v = xa_gcd_lv(e[1], k, cur, bs[0])
            return xa_gcd_bwd(tail(evs), ((live if al_num_eq(tag, 2) else 0) | (al_wrap((-1 - v)) if (v < 0) else v)), k, cur, recs, (map_put(bs, 4, True) if ((v < 0) and (not al_truthy(bs[4]))) else bs))
        elif al_equal(__xar_case_k, 4):
            return xa_gcd_bwd(tail(evs), 0, k, cur, recs, bs)
        elif al_equal(__xar_case_k, 5):
            u = xa_gcd_lv_union((xa_gcd_iota(bs[2], None) if al_eq(e[1], sym("all")) else e[1]), k, cur, bs[0], 0, None)
            return xa_gcd_bwd(tail(evs), head(u), k, cur, recs, (map_put(bs, 4, True) if (al_truthy(tail(u)) and (not al_truthy(bs[4]))) else bs))
        elif al_equal(__xar_case_k, 6):
            hu = (cons(0, None) if (bs[1] is None) else xa_gcd_lv_union(bs[1], k, cur, bs[0], 0, None))
            la = ((live | e[2]) | head(hu))
            bs1 = (map_put(bs, 4, True) if (al_truthy(tail(hu)) and (not al_truthy(bs[4]))) else bs)
            return xa_gcd_bwd(tail(evs), la, k, cur, (cons([e[1], la, k, e[4]], recs) if al_eq(e[3], 1) else recs), bs1)
        elif al_equal(__xar_case_k, 7):
            hu = xa_gcd_lv_union(bs[1], k, cur, bs[0], 0, None)
            la = ((live if al_eq(e[2], 0) else 0) | head(hu))
            bs1 = (map_put(bs, 4, True) if (al_truthy(tail(hu)) and (not al_truthy(bs[4]))) else bs)
            return xa_gcd_bwd(tail(evs), la, k, cur, cons([e[1], la, k, e[1]], recs), bs1)
        else:
            return xa_gcd_bwd(tail(evs), live, k, cur, recs, bs)

# Iterate backward passes to a fixed point; returns (entry-live . records) or nil after 40 passes.
def xa_gcd_solve(evs, nl, hids, old, n):
    if (n > 40):
        return None
    else:
        r = xa_gcd_bwd(evs, 0, nl, None, None, [old, hids, nl, None, None])
        if (al_truthy(r[3]) and al_truthy(r[4])):
            return xa_gcd_solve(evs, nl, hids, vec(*r[0]), al_wrap((n + 1)))
        else:
            return cons(r[1], r[2])

# List of k zeros.
def xa_gcd_zeros(k, acc):
    if (k <= 0):
        return acc
    else:
        return xa_gcd_zeros(al_wrap((k - 1)), cons(0, acc))

# Decide the count stores over the GC safepoint records in program order. BASE here is the count floor F: the
# count in [rbp-8] never drops below it and slots below it stay valid (filled by the prologue, always scanned). The
# count known to be in [rbp-8] is F at every block region start (label) and the stored need after each store; a
# safepoint whose live slots reach past it stores its need (F or one past its highest live slot) after nil-filling
# every dead slot between F and the need. Returns the plan ((idx fills count) ...) in ascending instruction order.
def xa_gcd_decide(recs, l, rg, base, acc):
    if (recs is None):
        return reverse(acc)
    else:
        rc = head(recs)
        l1 = (l if al_eq(rc[2], rg) else base)
        le = rc[1]
        h = xa_gcd_hibit(le, 0)
        nd = (h if (h > base) else base)
        if (l1 >= nd):
            return xa_gcd_decide(tail(recs), l1, rc[2], base, acc)
        else:
            return xa_gcd_decide(tail(recs), nd, rc[2], base, cons([rc[3], (xa_gcd_lowmask(nd) & ((le | xa_gcd_lowmask(base)) ^ -1)), nd], acc))

# Prepend nil stores for every slot in mask m (slot i lives at [rbp-16-8i]) onto a reversed accumulator.
def xa_gcd_emit_fills(m, i, acc):
    if al_num_eq(m, 0):
        return acc
    elif al_num_eq((m & 1), 1):
        return xa_gcd_emit_fills((m >> 1), al_wrap((i + 1)), cons([142, 5, al_wrap((-16 - al_wrap((8 * i)))), 7], acc))
    else:
        return xa_gcd_emit_fills((m >> 1), al_wrap((i + 1)), acc)

# Instruction indices of the labels, in id order (label events arrive in reverse program order, highest id first).
def xa_gcd_label_pos(evs, acc):
    if (evs is None):
        return acc
    elif al_eq(head(evs)[0], 1):
        return xa_gcd_label_pos(tail(evs), cons(head(evs)[2], acc))
    else:
        return xa_gcd_label_pos(tail(evs), acc)

# Smallest index among label ids TS whose position is at or before instruction i, or -1.
def xa_gcd_min_back(ts, pos, i, acc):
    if (ts is None):
        return acc
    else:
        q = al_vec_ref(pos, head(ts))
        return xa_gcd_min_back(tail(ts), pos, i, (q if ((q <= i) and ((acc < 0) or (q < acc))) else acc))

# Back-edge intervals (start . end) of the event CFG: a local jump, jump-table jump (any label for 'all) or, with
# landing pads HIDS, a safepoint that may reach a label at or before it closes a possible cycle [start, end].
def xa_gcd_back_edges(evs, pos, hids, all, acc):
    if (evs is None):
        return acc
    else:
        e = head(evs)
        tag = e[0]
        b = (lambda __xar_k: ((al_vec_ref(pos, e[1]) if (al_vec_ref(pos, e[1]) <= e[2]) else -1) if al_equal(__xar_k, 2) or al_equal(__xar_k, 3) else (xa_gcd_min_back((all if al_eq(e[1], sym("all")) else e[1]), pos, e[2], -1) if al_equal(__xar_k, 5) else ((-1 if (hids is None) else xa_gcd_min_back(hids, pos, e[1], -1)) if al_equal(__xar_k, 6) or al_equal(__xar_k, 7) else -1))))(tag)
        return xa_gcd_back_edges(tail(evs), pos, hids, all, (acc if (b < 0) else cons(cons(b, (e[1] if (tag >= 6) else e[2])), acc)))

# True when position q starts a back-edge interval closed from hot code (before COLD): a loop head label. Jumps
# from the out-of-line slow paths back into the body are returns from rare paths, not loops.
def xa_gcd_loop_head_p(q, ivs, cold):
    if (ivs is None):
        return None
    elif (al_num_eq(head(head(ivs)), q) and (tail(head(ivs)) < cold)):
        return True
    else:
        return xa_gcd_loop_head_p(q, tail(ivs), cold)

# Largest count needed by a hot GC safepoint record (before instruction COLD) in a loop head's block region (the
# label opening its region is a back-edge target, so it runs on every iteration that passes the head), at least M.
# Those needs become the count floor set once by the prologue instead of count stores repeated per iteration;
# safepoints elsewhere in a loop (one arm of a dispatch, slow paths) keep count stores on their own paths.
def xa_gcd_loop_floor(recs, cold, ivs, pos, m):
    if (recs is None):
        return m
    else:
        rc = head(recs)
        h = xa_gcd_hibit(rc[1], 0)
        k = rc[2]
        return xa_gcd_loop_floor(tail(recs), cold, ivs, pos, (
            h
            if ((h > m) and
                (rc[0] < cold) and
                (k > 0) and
                al_truthy(xa_gcd_loop_head_p(al_vec_ref(pos, al_wrap((k - 1))), ivs, cold)))
            else m
        ))

# True when some GC safepoint record needs more than M slots.
def xa_gcd_needs_above_p(recs, m):
    if (recs is None):
        return None
    elif (xa_gcd_hibit(head(recs)[1], 0) > m):
        return True
    else:
        return xa_gcd_needs_above_p(tail(recs), m)

# Push the instruction chunks onto the reversed accumulator ACC (the caller's code buffer), each planned
# safepoint preceded by its nil fills and its count store.
def xa_gcd_rewrite(xs, chunks, i, plan, acc):
    if (xs is None):
        if (chunks is None):
            return acc
        else:
            return xa_gcd_rewrite(head(chunks), tail(chunks), i, plan, acc)
    elif (plan is None):
        return xa_gcd_rewrite(None, chunks, i, plan, xa_rev_prepend(xs, acc))
    elif al_num_eq(i, head(head(plan))):
        p = head(plan)
        return xa_gcd_rewrite(tail(xs), chunks, al_wrap((i + 1)), tail(plan), cons(head(xs), cons([142, 5, -8, nth(2, p)], xa_gcd_emit_fills(nth(1, p), 0, acc))))
    else:
        return xa_gcd_rewrite(tail(xs), chunks, al_wrap((i + 1)), plan, cons(head(xs), acc))

# Entry point. CHUNKS: a counted function's instructions after its prologue, as a list of forward instruction lists
# (numeric opcodes; anything else makes the pass decline); NS: its GC slot count (slot i at [rbp-16-8i]); BASE:
# slots 0..BASE-1 the prologue always fills (saved callee roots); DNEW/DOLD: the module data accumulator after and
# before the function was compiled (its jump tables are the data entries in between, read only when it has an
# indirect jump); NOGC: call targets that can neither collect nor unwind (map label -> t, nil = none); COLD: index of the first
# instruction of the out-of-line cold code (slow paths), or a huge number. Returns (initmask plan count) for
# xa-gcd-rewrite, or nil when the pass does not apply (keep the full nil-filling prologue). COUNT, the count the
# prologue pushes, is the floor F: the largest need of the hot-code safepoints that may repeat inside a loop (BASE
# when none). INITMASK = every non-base slot below F plus the slots read before written; PLAN = the count stores
# raising the count above F where needed. nil when F = NS (that is the full prologue). In a function that
# materializes the address of one of its own labels (a catch landing pad), every call and external jump may also
# enter every such label.
def xa_gcd_run(chunks, ns, base, dnew, dold, nogc, cold):
    if ((ns <= base) or (ns > 50) or (chunks is None)):
        return None
    else:
        lp = xa_gcd_label_ids(head(chunks), tail(chunks), 0, {}, None, None)
        ids = head(lp)
        hids = xa_gcd_local_ids(nth(1, lp), ids, None)
        jt = (xa_gcd_jtables(xa_gcd_new_data(dnew, dold, None), None, {}) if al_truthy(nth(2, lp)) else {})
        st0 = [
            ids,
            al_bool((not (hids is None))),
            ns,
            ({} if (nogc is None) else nogc),
            None,
            None,
            0,
            None,
            None,
            tail(chunks),
            jt,
            0
        ]
        fw = xa_gcd_fwd(head(chunks), 0, 0, 0, None, st0)
        if (al_eq(fw, sym("bail")) or (not al_num_eq(nth(3, lp), al_len(ids)))):
            return None
        else:
            nl = al_len(ids)
            sol = xa_gcd_solve(head(fw), nl, hids, vec(*(xa_gcd_zeros(nl, None))), 0)
            fl = (ns if (sol is None) else (base if (not al_truthy(xa_gcd_needs_above_p(tail(sol), base))) else (
                lambda pos:
                    xa_gcd_loop_floor(tail(sol), cold, xa_gcd_back_edges(head(fw), pos, hids, xa_gcd_iota(nl, None), None), pos, base)
            )(vec(*(xa_gcd_label_pos(head(fw), None))))))
            if (fl >= ns):
                return None
            else:
                return [
                    ((xa_gcd_lowmask(fl) | head(sol)) & (xa_gcd_lowmask(base) ^ -1)),
                    xa_gcd_decide(tail(sol), fl, -1, fl, None),
                    fl
                ]

# Format a [base +/- disp] memory operand in Intel-syntax GAS assembly.
def xa_gas_mem(base: int, disp: int) -> str:
    bn = xa_reg_name(base)
    if al_equal(disp, 0):
        return xa_cat3("[", bn, "]")
    elif (disp > 0):
        return xa_cat5("[", bn, " + ", str(disp), "]")
    else:
        negd = (0 - disp)
        return xa_cat5("[", bn, " - ", str(negd), "]")

# Format a scaled SIB [base + idx*scale +/- disp] memory operand in Intel-syntax GAS assembly.
def xa_gas_idxmem_disp(base: int, idx: int, scale: int, disp: int) -> str:
    bn = xa_reg_name(base)
    iname = xa_reg_name(idx)
    idxpart = (iname if al_equal(scale, 1) else (iname + ("*" + str(scale))))
    dpart = ("" if al_equal(disp, 0) else ((" + " + str(disp)) if (disp > 0) else (" - " + str((0 - disp)))))
    return ("[" + (bn + (" + " + (idxpart + (dpart + "]")))))

# Format a raw string's bytes as a comma-separated decimal list for GAS .byte directives.
def xa_gas_bytes_loop(s: str, idx: int, lim: int, acc: XaIrStrList) -> str:
    if (idx >= lim):
        return xa_join_rev(acc)
    else:
        cc = al_at(s, idx)
        piece = str(cc)
        if (acc is None):
            return xa_gas_bytes_loop(s, al_wrap((idx + 1)), lim, [piece])
        else:
            return xa_gas_bytes_loop(s, al_wrap((idx + 1)), lim, cons(piece, cons(", ", acc)))

# Map numeric ALU/shift/compare IR opcodes to their GAS Intel mnemonic strings.
def xa_gas_alu_op(op: int) -> str:
    __xar_case_k = op
    if al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 11):
        return "add"
    elif al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 12):
        return "sub"
    elif al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 31):
        return "and"
    elif al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 32):
        return "or"
    elif al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 33):
        return "xor"
    elif al_equal(__xar_case_k, 29):
        return "adc"
    elif al_equal(__xar_case_k, 30):
        return "sbb"
    elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 10):
        return "cmp"
    elif al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 13):
        return "test"
    elif al_equal(__xar_case_k, 34):
        return "shl"
    elif al_equal(__xar_case_k, 35):
        return "shr"
    elif al_equal(__xar_case_k, 36):
        return "sar"
    else:
        return "imul"

# Render a raw byte string as a GAS .byte directive line (or empty string if length 0).
def xa_gas_ascii(s: str) -> str:
    if al_num_eq(al_len(s), 0):
        return ""
    else:
        body = xa_gas_bytes_loop(s, 0, al_len(s), None)
        return xa_cat3("  .byte ", body, "\n")

# Format a label ID as a GAS symbol name, prefixing numeric local labels with '.L'.
def xa_gas_lbl(lbl):
    if numberp(lbl):
        return (".L" + str(lbl))
    else:
        return lbl

# Render one normalized x86-64 IR instruction as an Intel-syntax GAS assembly line.
def xa_gas_inst(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0):
        return (xa_gas_lbl(nth(1, ins)) + ":\n")
    elif al_equal(__xar_case_k, 1):
        return xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 2):
        return xa_gas_rm("  mov ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 3):
        return xa_gas_mr("  mov qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 4):
        return xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", ", str(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
        return xa_cat5("  j", nth(1, ins), " ", xa_gas_lbl(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
        return xa_cat3("  jmp ", xa_gas_lbl(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 9):
        return xa_cat3("  call ", xa_gas_lbl(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
        return xa_gas_alu_line(("  " + xa_gas_alu_op(op)), xa_reg_name(nth(1, ins)), str(nth(2, ins)))
    elif al_equal(__xar_case_k, 14):
        return xa_gas_learm(nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 15):
        return xa_cat5("  lea ", xa_reg_name(nth(1, ins)), ", [rip + ", xa_gas_lbl(nth(2, ins)), "]\n")
    elif al_equal(__xar_case_k, 16):
        return xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", qword ptr [rip + ", xa_gas_lbl(nth(2, ins)), "]\n")
    elif al_equal(__xar_case_k, 17):
        return xa_cat5("  mov qword ptr [rip + ", xa_gas_lbl(nth(1, ins)), "], ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 18):
        return xa_cat3("  push ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 19):
        return xa_cat3("  pop ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 20):
        return xa_cat3("  push ", str(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 21):
        return "  ret\n"
    elif al_equal(__xar_case_k, 38):
        return xa_gas_movzxrm(nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 39):
        return xa_gas_mr("  mov byte ptr ", nth(1, ins), nth(2, ins), xa_reg8_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 40):
        return xa_gas_rx_disp("  movzx ", xa_reg_name(nth(1, ins)), ", byte ptr ", nth(2, ins), nth(3, ins), 1, xa_idx_disp(ins))
    elif al_equal(__xar_case_k, 41):
        return xa_gas_xr_disp("  mov byte ptr ", nth(1, ins), nth(2, ins), 1, xa_idx_disp(ins), xa_reg8_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 42):
        return xa_gas_rx_disp("  mov ", xa_reg32_name(nth(1, ins)), ", dword ptr ", nth(2, ins), nth(3, ins), 4, xa_idx_disp(ins))
    elif al_equal(__xar_case_k, 43):
        return xa_gas_xr_disp("  mov dword ptr ", nth(1, ins), nth(2, ins), 4, xa_idx_disp(ins), xa_reg32_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 44):
        return xa_gas_rx_disp("  mov ", xa_reg_name(nth(1, ins)), ", qword ptr ", nth(2, ins), nth(3, ins), 8, xa_idx_disp(ins))
    elif al_equal(__xar_case_k, 45):
        return xa_gas_xr_disp("  mov qword ptr ", nth(1, ins), nth(2, ins), 8, xa_idx_disp(ins), xa_reg_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 46):
        return xa_cat3("  .quad ", str(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 47):
        return xa_cat3("  .quad ", xa_gas_lbl(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 48):
        return xa_gas_ascii(nth(1, ins))
    elif al_equal(__xar_case_k, 49):
        return xa_cat3("  .zero ", str(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 50):
        return "  .p2align 3\n"
    elif al_equal(__xar_case_k, 51):
        return "  .p2align 4\n"
    elif al_equal(__xar_case_k, 52):
        return "  cqo\n"
    elif al_equal(__xar_case_k, 53):
        return "  syscall\n"
    elif al_equal(__xar_case_k, 54):
        return "  rep movsb\n"
    elif al_equal(__xar_case_k, 55):
        return "  rep movsq\n"
    elif al_equal(__xar_case_k, 56):
        return xa_cat5("  mov ", xa_reg32_name(nth(1, ins)), ", ", xa_reg32_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 135):
        return xa_cat5("  mov ", xa_reg32_name(nth(1, ins)), ", dword ptr ", xa_gas_mem(nth(2, ins), nth(3, ins)), "\n")
    elif al_equal(__xar_case_k, 136):
        return xa_cat5("  mov dword ptr ", xa_gas_mem(nth(1, ins), nth(2, ins)), ", ", xa_reg32_name(nth(3, ins)), "\n")
    elif al_equal(__xar_case_k, 137):
        return xa_cat5("  ror ", xa_reg32_name(nth(1, ins)), ", ", str(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 138):
        return xa_cat3("  bswap ", xa_reg32_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 57):
        return xa_cat3("  shl ", xa_reg_name(nth(1, ins)), ", cl\n")
    elif al_equal(__xar_case_k, 58):
        return xa_cat3("  shr ", xa_reg_name(nth(1, ins)), ", cl\n")
    elif al_equal(__xar_case_k, 59):
        return xa_cat3("  call ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 60):
        return xa_cat3("  jmp ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 61):
        return xa_cat3("  neg ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 62):
        return xa_cat3("  not ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 63):
        return xa_cat3("  mul ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 64):
        return xa_cat3("  imul ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 65):
        return xa_cat3("  div ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 66):
        return xa_cat3("  idiv ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 67):
        return xa_cat3("  sar ", xa_reg_name(nth(1, ins)), ", cl\n")
    elif al_equal(__xar_case_k, 68):
        return "  rdtsc\n"
    elif al_equal(__xar_case_k, 69):
        return xa_cat5("  popcnt ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 70):
        return xa_cat5("  mov ", xa_reg_name(nth(1, ins)), ", qword ptr gs:[", str(nth(2, ins)), "]\n")
    elif al_equal(__xar_case_k, 71):
        return xa_cat5("  mov qword ptr gs:[", str(nth(1, ins)), "], ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 72):
        return xa_gas_mr("  lock xadd qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 73):
        return xa_gas_mr("  lock xchg qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 74):
        return xa_gas_mr("  lock cmpxchg qword ptr ", nth(1, ins), nth(2, ins), xa_reg_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 75):
        return "  pause\n"
    elif al_equal(__xar_case_k, 76):
        return xa_cat5("  cmov", nth(1, ins), " ", xa_reg_name(nth(2, ins)), xa_cat3(", ", xa_reg_name(nth(3, ins)), "\n"))
    elif al_equal(__xar_case_k, 77):
        return xa_cat5("  imul ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), xa_cat3(", ", str(nth(3, ins)), "\n"))
    elif al_equal(__xar_case_k, 78):
        return xa_cat5("  bsf ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 139):
        return xa_cat5("  bsr ", xa_reg_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 79):
        return xa_cat5("  movq ", xa_xmm_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 80):
        return xa_cat5("  movq ", xa_reg_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 81):
        return xa_gas_movdquxm(nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 82):
        return xa_gas_xx("  pcmpeqb ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 83):
        return xa_gas_xx("  por ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 84):
        return xa_cat5("  pmovmskb ", xa_reg32_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 85):
        return xa_gas_xx("  punpcklqdq ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 86):
        return xa_gas_xx("  addsd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 87):
        return xa_gas_xx("  subsd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 88):
        return xa_gas_xx("  mulsd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 89):
        return xa_gas_xx("  divsd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 90):
        return xa_gas_xx("  sqrtsd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 91):
        return xa_gas_xx("  ucomisd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 92):
        return xa_cat5("  cvtsi2sd ", xa_xmm_name(nth(1, ins)), ", ", xa_reg_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 93):
        return xa_cat5("  cvttsd2si ", xa_reg_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 94):
        return xa_gas_xx("  movsd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 95):
        return xa_gas_movsdxm(nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 96):
        return xa_gas_mr("  movsd qword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 97):
        return xa_gas_xm("  movupd ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 98):
        return xa_gas_mr("  movupd xmmword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 99):
        return xa_gas_xx("  addpd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 100):
        return xa_gas_xx("  mulpd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 101):
        return xa_gas_xx("  unpcklpd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 102):
        return xa_gas_xx("  unpckhpd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 103):
        return "  cpuid\n"
    elif al_equal(__xar_case_k, 104):
        return "  xgetbv\n"
    elif al_equal(__xar_case_k, 105):
        return "  vzeroupper\n"
    elif al_equal(__xar_case_k, 106):
        return xa_gas_ym("  vmovupd ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 107):
        return xa_gas_mr("  vmovupd ymmword ptr ", nth(1, ins), nth(2, ins), xa_ymm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 108):
        return xa_gas_yyy("  vaddpd ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 109):
        return xa_gas_yyy("  vmulpd ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 110):
        return xa_gas_yyy("  vfmadd231pd ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 111):
        return xa_gas_ym("  vbroadcastsd ", "qword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 112):
        return xa_cat5("  vextractf128 ", xa_xmm_name(nth(1, ins)), ", ", xa_ymm_name(nth(2, ins)), xa_cat3(", ", str(nth(3, ins)), "\n"))
    elif al_equal(__xar_case_k, 113):
        return xa_gas_yyy("  vpxor ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 114):
        return xa_gas_xm("  movss ", "dword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 115):
        return xa_gas_mr("  movss dword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 116):
        return xa_gas_xx("  cvtss2sd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 117):
        return xa_gas_xx("  cvtsd2ss ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 118):
        return xa_gas_xx("  addss ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 119):
        return xa_gas_xx("  mulss ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 120):
        return xa_gas_rx_disp("  movsxd ", xa_reg_name(nth(1, ins)), ", dword ptr ", nth(2, ins), nth(3, ins), 4, xa_idx_disp(ins))
    elif al_equal(__xar_case_k, 121):
        return xa_gas_ym("  vmovups ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 134):
        return xa_gas_ym("  vcvtps2pd ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 122):
        return xa_gas_mr("  vmovups ymmword ptr ", nth(1, ins), nth(2, ins), xa_ymm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 123):
        return xa_gas_yyy("  vaddps ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 124):
        return xa_gas_yyy("  vmulps ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 125):
        return xa_gas_yyy("  vfmadd231ps ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 126):
        return xa_gas_ym("  vbroadcastss ", "dword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 127):
        return xa_gas_ym("  vmovdqu ", "ymmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 128):
        return xa_gas_mr("  vmovdqu ymmword ptr ", nth(1, ins), nth(2, ins), xa_ymm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 129):
        return xa_gas_yyy("  vpaddd ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 130):
        return xa_gas_yyy("  vpmulld ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 131):
        return xa_gas_yyy("  vpcmpeqb ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 132):
        return xa_cat5("  vpmovmskb ", xa_reg32_name(nth(1, ins)), ", ", xa_ymm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 133):
        return xa_cat5("  vpbroadcastb ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 140):
        return xa_cat5("  set", nth(1, ins), " ", xa_reg8_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 141):
        return xa_cat5("  movzx ", xa_reg32_name(nth(1, ins)), ", ", xa_reg8_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 142):
        return xa_gas_mr("  mov qword ptr ", nth(1, ins), nth(2, ins), str(nth(3, ins)))
    elif al_equal(__xar_case_k, 143):
        return xa_cat5("  movsx ", xa_reg_name(nth(1, ins)), ", word ptr ", xa_gas_mem(nth(2, ins), nth(3, ins)), "\n")
    elif al_equal(__xar_case_k, 144):
        return xa_gas_mr("  mov word ptr ", nth(1, ins), nth(2, ins), xa_reg16_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 145):
        return xa_gas_movsx_rr(nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 148):
        return xa_cat5("  lea ", xa_reg_name(nth(1, ins)), ", ", xa_gas_idxmem_disp(nth(2, ins), nth(3, ins), al_wrap((1 << (nth(4, ins) & 63))), nth(5, ins)), "\n")
    elif al_equal(__xar_case_k, 150):
        return xa_cat5("  mov qword ptr gs:[", str(nth(1, ins)), "], ", str(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 151):
        return xa_gas_mr("  movdqu xmmword ptr ", nth(1, ins), nth(2, ins), xa_xmm_name(nth(3, ins)))
    elif al_equal(__xar_case_k, 152):
        return xa_gas_xx("  movdqa ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 153):
        return xa_gas_xx("  punpckhqdq ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 154):
        return xa_gas_xx("  paddd ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 179):
        return xa_gas_xx("  paddb ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 155):
        return xa_cat5("  pshufd ", xa_xmm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), xa_cat3(", ", str(nth(3, ins)), "\n"))
    elif al_equal(__xar_case_k, 156):
        return xa_gas_xx("  pshufb ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 157):
        return xa_cat5("  palignr ", xa_xmm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), xa_cat3(", ", str(nth(3, ins)), "\n"))
    elif al_equal(__xar_case_k, 158):
        return xa_cat5("  sha256rnds2 ", xa_xmm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), ", xmm0\n")
    elif al_equal(__xar_case_k, 159):
        return xa_gas_xx("  sha256msg1 ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 160):
        return xa_gas_xx("  sha256msg2 ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 161):
        return xa_gas_xxx("  vfmadd231sd ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 162):
        return xa_gas_xxx("  vfmadd231ss ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 163):
        return xa_cat5("  xor ", xa_reg32_name(nth(1, ins)), ", ", xa_reg32_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 164):
        return xa_cat5("  vmovapd ", xa_ymm_name(nth(1, ins)), ", ", xa_ymm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 165):
        return xa_cat5("  vbroadcastsd ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 166):
        return xa_cat5("  vbroadcastss ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 167):
        return xa_cat5("  vcvtps2pd ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 168):
        return xa_gas_xx("  pxor ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 169):
        return xa_gas_xx("  addps ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 170):
        return xa_gas_xx("  mulps ", nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 171):
        return xa_gas_ym("  vpmovsxdq ", "xmmword ptr ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 172):
        return xa_gas_yyy("  vpaddq ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 173):
        return xa_cat5("  vpmovsxdq ", xa_ymm_name(nth(1, ins)), ", ", xa_xmm_name(nth(2, ins)), "\n")
    elif al_equal(__xar_case_k, 174):
        return xa_gas_yyy("  vpor ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 175):
        return xa_gas_yyy("  vfmadd213pd ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 176):
        return xa_gas_yyy("  vfmadd213ps ", nth(1, ins), nth(2, ins), nth(3, ins))
    elif al_equal(__xar_case_k, 177):
        return xa_cat3("  rdgsbase ", xa_reg_name(nth(1, ins)), "\n")
    elif al_equal(__xar_case_k, 178):
        return xa_cat3("  wrgsbase ", xa_reg_name(nth(1, ins)), "\n")
    else:
        return xa_gas_alu_line(("  " + xa_gas_alu_op(op)), xa_reg_name(nth(1, ins)), xa_reg_name(nth(2, ins)))

# Render a register-to-register sign-extension (8/16/32 -> 64) in Intel-syntax GAS.
def xa_gas_movsx_rr(wty, rd, rs):
    dn = xa_reg_name(rd)
    __xar_case_k = wty
    if al_equal(__xar_case_k, 32):
        return xa_cat5("  movsxd ", dn, ", ", xa_reg32_name(rs), "\n")
    elif al_equal(__xar_case_k, 16):
        return xa_cat5("  movsx ", dn, ", ", xa_reg16_name(rs), "\n")
    else:
        return xa_cat5("  movsx ", dn, ", ", xa_reg8_name(rs), "\n")

# Render a 64-bit memory-to-register load instruction line in Intel-syntax GAS.
def xa_gas_rm(pfx, dst, base, disp):
    m = xa_gas_mem(base, disp)
    return xa_cat5(pfx, xa_reg_name(dst), ", qword ptr ", m, "\n")

# Render a base+disp lea instruction line in Intel-syntax GAS.
def xa_gas_learm(dst, base, disp):
    m = xa_gas_mem(base, disp)
    return xa_cat5("  lea ", xa_reg_name(dst), ", ", m, "\n")

# Render a register/immediate-to-memory store instruction line in Intel-syntax GAS.
def xa_gas_mr(pfx, base, disp, rname):
    m = xa_gas_mem(base, disp)
    return xa_cat5(pfx, m, ", ", rname, "\n")

# Render an indexed SIB memory-to-register load with optional displacement in GAS.
def xa_gas_rx_disp(pfx, rname, mid, base, idx, sc, disp):
    m = xa_gas_idxmem_disp(base, idx, sc, disp)
    return xa_cat5(pfx, rname, mid, m, "\n")

# Render an indexed SIB register-to-memory store with optional displacement in GAS.
def xa_gas_xr_disp(pfx, base, idx, sc, disp, rname):
    m = xa_gas_idxmem_disp(base, idx, sc, disp)
    return xa_cat5(pfx, m, ", ", rname, "\n")

# Render a zero-extending byte memory load (movzx r64, byte ptr [base+disp]) in GAS.
def xa_gas_movzxrm(dst, base, disp):
    m = xa_gas_mem(base, disp)
    return xa_cat5("  movzx ", xa_reg_name(dst), ", byte ptr ", m, "\n")

# Render an XMM memory-load instruction line with explicit pointer width in GAS.
def xa_gas_xm(pfx, ptr, xmm, base, disp):
    m = xa_gas_mem(base, disp)
    return xa_cat5(pfx, xa_xmm_name(xmm), (", " + ptr), m, "\n")

# Render an unaligned 128-bit movdqu XMM load in Intel-syntax GAS.
def xa_gas_movdquxm(xmm, base, disp):
    return xa_gas_xm("  movdqu ", "xmmword ptr ", xmm, base, disp)

# Render a scalar 64-bit movsd XMM load in Intel-syntax GAS.
def xa_gas_movsdxm(xmm, base, disp):
    return xa_gas_xm("  movsd ", "qword ptr ", xmm, base, disp)

# Render a two-operand XMM-to-XMM SSE instruction line in Intel-syntax GAS.
def xa_gas_xx(pfx, xdst, xsrc):
    return xa_cat5(pfx, xa_xmm_name(xdst), ", ", xa_xmm_name(xsrc), "\n")

# Render a YMM memory-load/broadcast AVX instruction line in Intel-syntax GAS.
def xa_gas_ym(pfx, ptr, ymm, base, disp):
    m = xa_gas_mem(base, disp)
    return xa_cat5(pfx, xa_ymm_name(ymm), (", " + ptr), m, "\n")

# Render a three-operand YMM AVX/AVX2/FMA instruction line in Intel-syntax GAS.
def xa_gas_yyy(pfx, ydst, ysrc1, ysrc2):
    return xa_cat5(pfx, xa_ymm_name(ydst), ", ", xa_ymm_name(ysrc1), xa_cat3(", ", xa_ymm_name(ysrc2), "\n"))

# Render a scalar three-operand VEX instruction with XMM operands in Intel syntax.
def xa_gas_xxx(pfx, dst, src1, src2):
    return xa_cat5(pfx, xa_xmm_name(dst), ", ", xa_xmm_name(src1), xa_cat3(", ", xa_xmm_name(src2), "\n"))

# Format a generic two-operand Intel-syntax GAS ALU instruction line.
def xa_gas_alu_line(pfx: str, lhs: str, rhs: str) -> str:
    head_2 = (pfx + " ")
    tail_2 = (", " + rhs)
    return xa_cat4(head_2, lhs, tail_2, "\n")

# Tail-recursively render an entire normalized IR list into Intel-syntax GAS text.
def xa_emit_gas_loop(insts: list[Any], acc: XaIrStrList) -> str:
    if (insts is None):
        return xa_join_rev(acc)
    else:
        return xa_emit_gas_loop(tail(insts), cons(xa_gas_inst(head(insts)), acc))

# Emit a complete Linux x86-64 .s assembly file (.text, .data, .bss) for optional GAS cross-checks.
def xa_emit_gas(codeinsts: list[Any], datainsts: list[Any], bsssize: int) -> str:
    hdr = ".intel_syntax noprefix\n.text\n.global _start\n"
    ctxt = xa_emit_gas_loop(xa_norm_insts(codeinsts), None)
    dhdr = "\n.data\n.p2align 3\n"
    dtxt = xa_emit_gas_loop(xa_norm_insts(datainsts), None)
    btxt = xa_cat3("\n.bss\n.p2align 3\nxa_bss_base:\n  .zero ", str(bsssize), "\n")
    return xa_cat5(hdr, ctxt, dhdr, dtxt, btxt)

# Compute the encoded byte length of ModR/M + optional SIB (rsp/r12) + disp0/8/32 tail.
def xa_mem_tail_len(base: int, disp: int) -> int:
    bl = (base & 7)
    sib = (1 if al_num_eq(bl, 4) else 0)
    if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))):
        return al_wrap((1 + sib))
    elif ((disp >= -128) and (disp <= 127)):
        return al_wrap((2 + sib))
    else:
        return al_wrap((5 + sib))

# Extract the optional 5th-element displacement from an indexed SIB IR instruction (default 0).
def xa_idx_disp(ins: list[Any]) -> int:
    t4 = tail(tail(tail(tail(ins))))
    if pairp(t4):
        return head(t4)
    else:
        return 0

# Compute ModR/M + SIB + disp0/8/32 tail length for indexed SIB instructions (handling rbp/r13 disp0).
def xa_idx_disp_tail_len(base: int, disp: int) -> int:
    bl = (base & 7)
    if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))):
        return 2
    elif ((disp >= -128) and (disp <= 127)):
        return 3
    else:
        return 6

# Compute bytes (0..7) needed to align an offset or vaddr up to an 8-byte boundary.
def xa_align8_pad(n: int) -> int:
    return (al_wrap((0 - n)) & 7)

# Compute bytes (0..15) needed to align an offset or vaddr up to a 16-byte boundary.
def xa_align16_pad(n: int) -> int:
    return (al_wrap((0 - n)) & 15)

# Return exact encoded x86-64 machine-code byte length of any IR instruction (must match xa-enc-inst-raw).
def xa_inst_size(ins, pos):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 0):
        return 0
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
        return al_wrap((2 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39):
        return al_wrap((2 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 135):
        return al_wrap(((2 if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)) else 1) + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
    elif al_equal(__xar_case_k, 136):
        return al_wrap(((2 if ((nth(3, ins) >= 8) or (nth(1, ins) >= 8)) else 1) + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 137):
        if (nth(1, ins) >= 8):
            return 4
        else:
            return 3
    elif al_equal(__xar_case_k, 138):
        if (nth(1, ins) >= 8):
            return 3
        else:
            return 2
    elif al_equal(__xar_case_k, 4):
        return xa_movri_size(nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 5):
        return 6
    elif al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 68) or al_equal(__xar_case_k, 75):
        return 2
    elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93):
        return 5
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
        return xa_aluri_size(nth(2, ins))
    elif al_equal(__xar_case_k, 13):
        return xa_testri_size(nth(1, ins), nth(2, ins))
    elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17):
        return 7
    elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19):
        return al_wrap((1 + xa_reg_hi(nth(1, ins))))
    elif al_equal(__xar_case_k, 20):
        return xa_pushi_size(nth(1, ins))
    elif al_equal(__xar_case_k, 21):
        return 1
    elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139):
        return 4
    elif al_equal(__xar_case_k, 38):
        return al_wrap((3 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
    elif al_equal(__xar_case_k, 40):
        return al_wrap((3 + xa_idx_disp_tail_len(nth(2, ins), xa_idx_disp(ins))))
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45):
        return al_wrap((2 + xa_idx_disp_tail_len(nth(1, ins), xa_idx_disp(ins))))
    elif al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44):
        return al_wrap((2 + xa_idx_disp_tail_len(nth(2, ins), xa_idx_disp(ins))))
    elif al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47):
        return 8
    elif al_equal(__xar_case_k, 48):
        return al_len(nth(1, ins))
    elif al_equal(__xar_case_k, 49):
        return nth(1, ins)
    elif al_equal(__xar_case_k, 50):
        return xa_align8_pad(pos)
    elif al_equal(__xar_case_k, 51):
        return xa_align16_pad(pos)
    elif al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60):
        return al_wrap((2 + xa_reg_hi(nth(1, ins))))
    elif al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 71):
        return 9
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 74):
        return al_wrap((4 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 73):
        return al_wrap((3 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 77):
        return xa_aluri_size(nth(3, ins))
    elif al_equal(__xar_case_k, 81):
        tl = xa_mem_tail_len(nth(2, ins), nth(3, ins))
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return al_wrap((4 + tl))
        else:
            return al_wrap((3 + tl))
    elif al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 5
        else:
            return 4
    elif al_equal(__xar_case_k, 84):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 5
        else:
            return 4
    elif al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 114):
        tl = xa_mem_tail_len(nth(2, ins), nth(3, ins))
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return al_wrap((4 + tl))
        else:
            return al_wrap((3 + tl))
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 115):
        tl = xa_mem_tail_len(nth(1, ins), nth(2, ins))
        if ((nth(1, ins) >= 8) or (nth(3, ins) >= 8)):
            return al_wrap((4 + tl))
        else:
            return al_wrap((3 + tl))
    elif al_equal(__xar_case_k, 103):
        return 2
    elif al_equal(__xar_case_k, 104) or al_equal(__xar_case_k, 105):
        return 3
    elif al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134):
        return al_wrap((4 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
    elif al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128):
        return al_wrap((4 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162):
        return 5
    elif al_equal(__xar_case_k, 112):
        return 6
    elif al_equal(__xar_case_k, 120):
        return al_wrap((2 + xa_idx_disp_tail_len(nth(2, ins), xa_idx_disp(ins))))
    elif al_equal(__xar_case_k, 140):
        if (nth(2, ins) >= 4):
            return 4
        else:
            return 3
    elif al_equal(__xar_case_k, 141):
        if (nth(1, ins) >= 4):
            return 4
        else:
            return 3
    elif al_equal(__xar_case_k, 142):
        return al_wrap((6 + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 143):
        return al_wrap((3 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
    elif al_equal(__xar_case_k, 144):
        return al_wrap(((3 if ((nth(1, ins) >= 8) or (nth(3, ins) >= 8)) else 2) + xa_mem_tail_len(nth(1, ins), nth(2, ins))))
    elif al_equal(__xar_case_k, 145):
        if al_num_eq(nth(1, ins), 32):
            return 3
        else:
            return 4
    elif al_equal(__xar_case_k, 148):
        return al_wrap((2 + xa_idx_disp_tail_len(nth(2, ins), nth(5, ins))))
    elif al_equal(__xar_case_k, 150):
        return 13
    elif al_equal(__xar_case_k, 151):
        tl = xa_mem_tail_len(nth(1, ins), nth(2, ins))
        if ((nth(1, ins) >= 8) or (nth(3, ins) >= 8)):
            return al_wrap((4 + tl))
        else:
            return al_wrap((3 + tl))
    elif al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 179):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 5
        else:
            return 4
    elif al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 177) or al_equal(__xar_case_k, 178):
        return 5
    elif al_equal(__xar_case_k, 168):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 5
        else:
            return 4
    elif al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 4
        else:
            return 3
    elif al_equal(__xar_case_k, 171):
        return al_wrap((4 + xa_mem_tail_len(nth(2, ins), nth(3, ins))))
    elif al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 6
        else:
            return 5
    elif al_equal(__xar_case_k, 157):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 7
        else:
            return 6
    elif al_equal(__xar_case_k, 163):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 3
        else:
            return 2
    else:
        return 3

# Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32).
def xa_pushi_size(imm):
    if al_truthy(xa_i8_fits(imm)):
        return 2
    else:
        return 5

# Return exact byte size of mov-ri: 5/6 (u32 zero-ext), 7 (sign-ext i32), or 10 (full movabs i64).
def xa_movri_size(dst, imm):
    if al_truthy(xa_u32_fits(imm)):
        return al_wrap((5 + xa_reg_hi(dst)))
    elif al_truthy(xa_i32_fits(imm)):
        return 7
    else:
        return 10

# Return exact byte size of test-ri: compact 8-bit test for 0..127, else 7-byte REX.W test imm32.
def xa_testri_size(dst, imm):
    if ((imm >= 0) and (imm <= 127)):
        return xa_testri8_size(dst)
    else:
        return 7

# Return exact byte size of compact 8-bit test r8, imm8 (2 for al, 3 for cl/dl/bl, 4 with REX).
def xa_testri8_size(dst):
    if al_num_eq(dst, 0):
        return 2
    elif (dst <= 3):
        return 3
    else:
        return 4

# Return exact byte size of REX.W ALU r64, imm (4 bytes for sign-extended i8, else 7 for i32).
def xa_aluri_size(imm):
    if al_truthy(xa_i8_fits(imm)):
        return 4
    else:
        return 7

# Map register-register ALU/compare/test IR opcodes to their primary x86-64 opcode byte.
def xa_alu_rr_opcode(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 23):
        return 1
    elif al_equal(__xar_case_k, 25):
        return 9
    elif al_equal(__xar_case_k, 29):
        return 17
    elif al_equal(__xar_case_k, 30):
        return 25
    elif al_equal(__xar_case_k, 26):
        return 33
    elif al_equal(__xar_case_k, 24):
        return 41
    elif al_equal(__xar_case_k, 27):
        return 49
    elif al_equal(__xar_case_k, 22):
        return 57
    elif al_equal(__xar_case_k, 28):
        return 133
    else:
        return 137

# Map register-immediate ALU IR opcodes to their ModR/M /reg opcode extension (0..7).
def xa_alu_ri_ext(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 11):
        return 0
    elif al_equal(__xar_case_k, 32):
        return 1
    elif al_equal(__xar_case_k, 31):
        return 4
    elif al_equal(__xar_case_k, 12):
        return 5
    elif al_equal(__xar_case_k, 33):
        return 6
    else:
        return 7

# Map unary/wide-mul/div IR opcodes (61..66) to their 0xF7 ModR/M /reg extension (2..7).
def xa_unary_ext(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 62):
        return 2
    elif al_equal(__xar_case_k, 61):
        return 3
    elif al_equal(__xar_case_k, 63):
        return 4
    elif al_equal(__xar_case_k, 64):
        return 5
    elif al_equal(__xar_case_k, 65):
        return 6
    else:
        return 7

# Map shift IR opcodes (shl/shr/sar) to their 0xC1/0xD3 ModR/M /reg extension (4/5/7).
def xa_shift_ext(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 34):
        return 4
    elif al_equal(__xar_case_k, 35):
        return 5
    else:
        return 7

# Linearly looks up a key in a small `(key . val)` alist (returning `nil` if absent) so small functions avoid hash-map allocation.
def xa_alist_get_val(k, xs):
    if (xs is None):
        return None
    else:
        e = head(xs)
        if al_equal(head(e), k):
            return tail(e)
        else:
            return xa_alist_get_val(k, tail(xs))

# Looks up a label in a polymorphic table (`nil`, small alist, or hash map), returning its bound value or `nil`.
def xa_lbl_get_val(lbl, tbl):
    if (tbl is None):
        return None
    elif pairp(tbl):
        return xa_alist_get_val(lbl, tbl)
    else:
        return tbl.get(lbl)

# Resolve a label's virtual address from the symbol table or abort on an undefined label.
def xa_lookup_label(lbl, tbl):
    dst = xa_lbl_get_val(lbl, tbl)
    if (dst is None):
        raise RuntimeError(("Unknown x86 label: " + xa_gas_lbl(lbl)))
    else:
        return dst

# Represent cnt zero-padding bytes compactly as a negative integer run-length chunk.
def xa_push_zeros_raw(cnt, acc):
    if (cnt <= 0):
        return acc
    else:
        return cons(al_wrap((0 - cnt)), acc)

# Push a non-empty raw byte string directly onto the packed machine-code chunk list.
def xa_push_ascii_raw(s, acc):
    if al_num_eq(al_len(s), 0):
        return acc
    else:
        return cons(s, acc)

# Pack a REX.W register-register encoding directly, without dispatching each REX and ModR/M field separately.
def xa_enc_rr_word(opc: int, dst: int, src: int) -> int:
    return (216172782126366792 | ((4 if (src >= 8) else 0) | ((1 if (dst >= 8) else 0) | (al_wrap((opc << 8)) | (al_wrap(((src & 7) << 19)) | al_wrap(((dst & 7) << 16)))))))

# Encode 64-bit register-to-register mov (REX.W 0x89 ModRM) into a packed 3-byte chunk.
def xa_enc_movrr_raw(dst, src, acc):
    return cons(xa_enc_rr_word(137, dst, src), acc)

# Direct x86-64/SSE/AVX2/SHA-NI binary encoder emitting packed byte chunks.
def xa_enc_inst_raw(ins, vaddr, lbls, acc):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0):
        return acc
    elif al_equal(__xar_case_k, 1):
        return xa_enc_movrr_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 2):
        return xa_enc_memop_raw(1, 139, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 135):
        return xa_enc_memop32_raw(139, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 136):
        return xa_enc_memop32_raw(137, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 137):
        return xa_enc_ror32_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 138):
        return xa_enc_bswap32_raw(nth(1, ins), acc)
    elif al_equal(__xar_case_k, 3):
        return xa_enc_memop_raw(1, 137, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 4):
        return xa_enc_movri_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 5):
        return xa_enc_jcc_raw(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 6):
        return xa_enc_jccs_raw(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 7):
        return xa_enc_rel5_raw(233, nth(1, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 8):
        return xa_enc_jmps_raw_to(nth(1, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 9):
        return xa_enc_rel5_raw(232, nth(1, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
        return xa_enc_aluri_raw(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 13):
        return xa_enc_testri_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 14):
        return xa_enc_memop_raw(1, 141, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 15):
        return xa_enc_ripop_raw(141, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 16):
        return xa_enc_ripop_raw(139, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 17):
        return xa_enc_ripop_raw(137, nth(2, ins), nth(1, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 18):
        return xa_enc_pushpop_raw(80, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 19):
        return xa_enc_pushpop_raw(88, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 20):
        return xa_enc_pushi_raw(nth(1, ins), acc)
    elif al_equal(__xar_case_k, 21):
        return cons(xa_pk1(195), acc)
    elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
        return xa_enc_alurr_raw(ins, op, acc)
    elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
        return xa_enc_shiftr_raw(op, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 37):
        return xa_enc_imulrr_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 38):
        return xa_enc_movzx_mem_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 39):
        return xa_enc_memop_raw(0, 136, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 40):
        return xa_enc_movzx_idx_disp_raw(nth(1, ins), nth(2, ins), nth(3, ins), xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 41):
        return xa_enc_idxop_disp_raw(0, 136, nth(3, ins), nth(1, ins), nth(2, ins), 0, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 42):
        return xa_enc_idxop_disp_raw(0, 139, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 43):
        return xa_enc_idxop_disp_raw(0, 137, nth(3, ins), nth(1, ins), nth(2, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 44):
        return xa_enc_idxop_disp_raw(1, 139, nth(1, ins), nth(2, ins), nth(3, ins), 3, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 45):
        return xa_enc_idxop_disp_raw(1, 137, nth(3, ins), nth(1, ins), nth(2, ins), 3, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 46):
        return xa_push_u64_raw(nth(1, ins), acc)
    elif al_equal(__xar_case_k, 47):
        return xa_push_u64_raw(xa_lookup_label(nth(1, ins), lbls), acc)
    elif al_equal(__xar_case_k, 48):
        return xa_push_ascii_raw(nth(1, ins), acc)
    elif al_equal(__xar_case_k, 49):
        return xa_push_zeros_raw(nth(1, ins), acc)
    elif al_equal(__xar_case_k, 50):
        return xa_push_zeros_raw(xa_align8_pad(vaddr), acc)
    elif al_equal(__xar_case_k, 51):
        return xa_push_nops_raw(xa_align16_pad(vaddr), acc)
    elif al_equal(__xar_case_k, 52):
        return cons(xa_pk2(72, 153), acc)
    elif al_equal(__xar_case_k, 53):
        return cons(xa_pk2(15, 5), acc)
    elif al_equal(__xar_case_k, 54):
        return cons(xa_pk2(243, 164), acc)
    elif al_equal(__xar_case_k, 55):
        return cons(xa_pk3(243, 72, 165), acc)
    elif al_equal(__xar_case_k, 56):
        return xa_enc_movrr32_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 57):
        return xa_enc_shiftcl_raw(4, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 58):
        return xa_enc_shiftcl_raw(5, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 59):
        return xa_enc_regff_raw(2, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 60):
        return xa_enc_regff_raw(4, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 67):
        return xa_enc_shiftcl_raw(7, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 68):
        return cons(xa_pk2(15, 49), acc)
    elif al_equal(__xar_case_k, 69):
        return xa_enc_popcnt_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 70):
        return xa_enc_gsop_raw(139, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 71):
        return xa_enc_gsop_raw(137, nth(2, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 72):
        return xa_enc_lock0f_raw(193, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 73):
        return xa_enc_lockxchg_raw(nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 74):
        return xa_enc_lock0f_raw(177, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 75):
        return cons(xa_pk2(243, 144), acc)
    elif al_equal(__xar_case_k, 76):
        return xa_enc_cmovcc_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 77):
        return xa_enc_imulrri_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 78):
        return xa_enc_bsf_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 139):
        return xa_enc_bsr_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 79):
        return xa_enc_pfx_rexw_xr_raw(102, 110, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 80):
        return xa_enc_pfx_rexw_xr_raw(102, 126, nth(2, ins), nth(1, ins), acc)
    elif al_equal(__xar_case_k, 81):
        return xa_enc_movdquxm_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 82):
        return xa_enc_xx_raw(102, 116, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 83):
        return xa_enc_xx_raw(102, 235, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 84):
        return xa_enc_pmovmskb_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 85):
        return xa_enc_xx_raw(102, 108, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 86):
        return xa_enc_xx_raw(242, 88, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 87):
        return xa_enc_xx_raw(242, 92, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 88):
        return xa_enc_xx_raw(242, 89, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 89):
        return xa_enc_xx_raw(242, 94, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 90):
        return xa_enc_xx_raw(242, 81, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 91):
        return xa_enc_xx_raw(102, 46, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 92):
        return xa_enc_pfx_rexw_xr_raw(242, 42, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 93):
        return xa_enc_cvttsd2si_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 94):
        return xa_enc_xx_raw(242, 16, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 95):
        return xa_enc_pfx_xmem_raw(242, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 96):
        return xa_enc_pfx_xmem_raw(242, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 97):
        return xa_enc_pfx_xmem_raw(102, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 98):
        return xa_enc_pfx_xmem_raw(102, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 99):
        return xa_enc_xx_raw(102, 88, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 100):
        return xa_enc_xx_raw(102, 89, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 101):
        return xa_enc_xx_raw(102, 20, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 102):
        return xa_enc_xx_raw(102, 21, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 103):
        return cons(xa_pk2(15, 162), acc)
    elif al_equal(__xar_case_k, 104):
        return cons(xa_pk3(15, 1, 208), acc)
    elif al_equal(__xar_case_k, 105):
        return cons(xa_pk3(197, 248, 119), acc)
    elif al_equal(__xar_case_k, 106):
        return xa_enc_vex_ymem_raw(1, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 107):
        return xa_enc_vex_ymem_raw(1, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 108):
        return xa_enc_vex_yyy_raw(1, 0, 88, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 109):
        return xa_enc_vex_yyy_raw(1, 0, 89, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 110):
        return xa_enc_vex_yyy_raw(2, 1, 184, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 111):
        return xa_enc_vex_ymem_raw(2, 25, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 112):
        return xa_enc_vextractf128_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 113):
        return xa_enc_vex_yyy_raw(1, 0, 239, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 114):
        return xa_enc_pfx_xmem_raw(243, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 115):
        return xa_enc_pfx_xmem_raw(243, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 116):
        return xa_enc_xx_raw(243, 90, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 117):
        return xa_enc_xx_raw(242, 90, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 118):
        return xa_enc_xx_raw(243, 88, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 119):
        return xa_enc_xx_raw(243, 89, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 120):
        return xa_enc_idxop_disp_raw(1, 99, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
    elif al_equal(__xar_case_k, 121):
        return xa_enc_vex_ymem_pp_raw(1, 0, 16, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 134):
        return xa_enc_vex_ymem_pp_raw(1, 0, 90, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 122):
        return xa_enc_vex_ymem_pp_raw(1, 0, 17, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 123):
        return xa_enc_vex_yyy_pp_raw(1, 0, 0, 88, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 124):
        return xa_enc_vex_yyy_pp_raw(1, 0, 0, 89, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 125):
        return xa_enc_vex_yyy_pp_raw(2, 1, 0, 184, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 126):
        return xa_enc_vex_ymem_pp_raw(2, 1, 24, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 127):
        return xa_enc_vex_ymem_pp_raw(1, 2, 111, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 128):
        return xa_enc_vex_ymem_pp_raw(1, 2, 127, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 129):
        return xa_enc_vex_yyy_pp_raw(1, 1, 0, 254, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 130):
        return xa_enc_vex_yyy_pp_raw(2, 1, 0, 64, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 131):
        return xa_enc_vex_yyy_pp_raw(1, 1, 0, 116, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 132):
        return xa_enc_vex_yy_pp_raw(1, 1, 215, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 133):
        return xa_enc_vex_yy_pp_raw(2, 1, 120, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 140):
        return xa_enc_setcc_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 141):
        return xa_enc_movzx_rb_raw(nth(1, ins), acc)
    elif al_equal(__xar_case_k, 142):
        return xa_enc_mov_mi64_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 143):
        return xa_enc_movsx_rm16_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 144):
        return xa_enc_mov_mr16_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 145):
        return xa_enc_movsx_rr_raw(nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 148):
        return xa_enc_idxop_disp_raw(1, 141, nth(1, ins), nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins), acc)
    elif al_equal(__xar_case_k, 150):
        return xa_enc_mov_gsi64_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 151):
        return xa_enc_pfx_xmem_raw(243, 127, nth(3, ins), nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 152):
        return xa_enc_xx_raw(102, 111, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 153):
        return xa_enc_xx_raw(102, 109, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 154):
        return xa_enc_xx_raw(102, 254, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 179):
        return xa_enc_xx_raw(102, 252, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 155):
        return xa_enc_xxi_raw(102, 112, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 156):
        return xa_enc_pfx_0f38_xx_raw(102, 0, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 157):
        return xa_enc_pfx_0f3a_xxi_raw(102, 15, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 158):
        return xa_enc_0f38_xx_raw(203, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 159):
        return xa_enc_0f38_xx_raw(204, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 160):
        return xa_enc_0f38_xx_raw(205, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 161):
        return xa_enc_vex_rrr_pp_raw(2, 1, 1, 0, 185, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 162):
        return xa_enc_vex_rrr_pp_raw(2, 1, 0, 0, 185, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 163):
        return xa_enc_xorrr32_raw(nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 164):
        return xa_enc_vex_yy_pp_raw(1, 1, 40, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 165):
        return xa_enc_vex_yy_pp_raw(2, 1, 25, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 166):
        return xa_enc_vex_yy_pp_raw(2, 1, 24, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 167):
        return xa_enc_vex_yy_pp_raw(1, 0, 90, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 168):
        return xa_enc_xx_raw(102, 239, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 169):
        return xa_enc_0f_xx_raw(88, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 170):
        return xa_enc_0f_xx_raw(89, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 171):
        return xa_enc_vex_ymem_pp_raw(2, 1, 37, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 172):
        return xa_enc_vex_yyy_pp_raw(1, 1, 0, 212, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 173):
        return xa_enc_vex_yy_pp_raw(2, 1, 37, nth(1, ins), nth(2, ins), acc)
    elif al_equal(__xar_case_k, 174):
        return xa_enc_vex_yyy_pp_raw(1, 1, 0, 235, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 175):
        return xa_enc_vex_yyy_raw(2, 1, 168, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 176):
        return xa_enc_vex_yyy_pp_raw(2, 1, 0, 168, nth(1, ins), nth(2, ins), nth(3, ins), acc)
    elif al_equal(__xar_case_k, 177):
        return xa_enc_gsbase_raw(1, nth(1, ins), acc)
    elif al_equal(__xar_case_k, 178):
        return xa_enc_gsbase_raw(3, nth(1, ins), acc)
    else:
        return xa_enc_unary_raw(op, nth(1, ins), acc)

# Encode rdgsbase (ext=1: F3 REX.W 0F AE /1) or wrgsbase (ext=3: F3 REX.W 0F AE /3) for 64-bit GPR r.
def xa_enc_gsbase_raw(ext, r, acc):
    return cons(xa_pk5(243, xa_rex_b(xa_reg_hi(r)), 15, 174, xa_modrm(3, ext, xa_reg_lo(r))), acc)

# Encode a 2-byte short unconditional jump (0xEB rel8), failing closed if target exceeds i8.
def xa_enc_jmps_raw_to(lbl, vaddr, lbls, acc):
    dst = xa_lookup_label(lbl, lbls)
    nxt = al_wrap((vaddr + 2))
    rel = al_wrap((dst - nxt))
    if (xa_i8_fits(rel) is None):
        raise RuntimeError(("Short jmp out of range: " + xa_gas_lbl(lbl)))
    else:
        return cons(xa_pk2(235, rel), acc)

# Encode a 2-byte short conditional jump (0x70+cc rel8), failing closed if target exceeds i8.
def xa_enc_jccs_raw(cc, lbl, vaddr, lbls, acc):
    ccnum = xa_cc_code(cc)
    dst = xa_lookup_label(lbl, lbls)
    nxt = al_wrap((vaddr + 2))
    rel = al_wrap((dst - nxt))
    if (xa_i8_fits(rel) is None):
        raise RuntimeError(("Short jcc out of range: " + xa_gas_lbl(lbl)))
    else:
        opc = al_wrap((112 + ccnum))
        return cons(xa_pk2(opc, rel), acc)

# Encodes a 5-byte PC-relative `jmp`/`call` (`opc` + checked `rel32` from `vaddr+5`) using a pre-resolved target address.
def xa_enc_rel5_dst(opc, lbl, dst, vaddr, acc):
    nxt = al_wrap((vaddr + 5))
    rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl)
    return cons((360287970189639680 | (opc | al_wrap(((rel & 4294967295) << 8)))), acc)

# Encode a 5-byte rel32 direct jmp (0xE9) or call (0xE8) relative to the next instruction vaddr.
def xa_enc_rel5_raw(opc, lbl, vaddr, lbls, acc):
    return xa_enc_rel5_dst(opc, lbl, xa_lookup_label(lbl, lbls), vaddr, acc)

# Encodes a 6-byte near `jcc` (`0F 80+cc` + checked `rel32` from `vaddr+6`) using a pre-resolved target address.
def xa_enc_jcc_dst(cc, lbl, dst, vaddr, acc):
    ccnum = xa_cc_code(cc)
    nxt = al_wrap((vaddr + 6))
    rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl)
    return cons(
        (432345564227567631 | (al_wrap((al_wrap((128 + ccnum)) << 8)) | al_wrap(((rel & 4294967295) << 16)))),
        acc
    )

# Encode a 6-byte near conditional jump (0x0F 0x80+cc rel32) relative to the next instruction vaddr.
def xa_enc_jcc_raw(cc, lbl, vaddr, lbls, acc):
    return xa_enc_jcc_dst(cc, lbl, xa_lookup_label(lbl, lbls), vaddr, acc)

# Encode a 32-bit zero-extending mov r32, r32 (REX 0x89 ModRM).
def xa_enc_movrr32_raw(dst, src, acc):
    rex = xa_rex(0, xa_reg_hi(src), 0, xa_reg_hi(dst))
    mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst))
    return cons(xa_pk3(rex, 137, mrm), acc)

# Emit a 32-bit XOR with only the REX bits needed to address extended registers.
def xa_enc_xorrr32_raw(dst, src, acc):
    r = xa_reg_hi(src)
    b = xa_reg_hi(dst)
    mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst))
    if al_num_eq((r | b), 0):
        return cons(xa_pk2(49, mrm), acc)
    else:
        return cons(xa_pk3(xa_rex(0, r, 0, b), 49, mrm), acc)

# Assert that a register number lies in 0..15 before emitting REX/ModRM bits.
def xa_chk_reg16(r, what):
    if ((r >= 0) and (r <= 15)):
        return r
    else:
        raise RuntimeError((what + ": register out of range 0..15: " + str(r)))

# 32-bit forms: the REX prefix (0x40|R<<2|B) is emitted only when an extension bit is needed
# Encode 32-bit immediate rotate-right (optional REX.B 0xC1 /1 imm8) with range checks.
def xa_enc_ror32_raw(dst, cnt, acc):
    d = xa_chk_reg16(dst, "ror-ri32")
    mrm = xa_modrm(3, 1, xa_reg_lo(d))
    c = xa_chk_shift(cnt)
    if al_num_eq(xa_reg_hi(d), 1):
        return cons(xa_pk4(65, 193, mrm, c), acc)
    else:
        return cons(xa_pk3(193, mrm, c), acc)

# Encode 32-bit byte-swap (optional REX.B 0x0F 0xC8+rd) for big-endian/hash conversions.
def xa_enc_bswap32_raw(dst, acc):
    d = xa_chk_reg16(dst, "bswap32")
    if al_num_eq(xa_reg_hi(d), 1):
        return cons(xa_pk3(65, 15, al_wrap((200 + xa_reg_lo(d)))), acc)
    else:
        return cons(xa_pk2(15, al_wrap((200 + xa_reg_lo(d)))), acc)

# mov r32,[m] (opc 139) / mov [m],r32 (opc 137): REX only for r8-r15
def xa_enc_memop32_raw(opc, r, base, disp, acc):
    rr = xa_chk_reg16(r, "mov r32,[m]")
    bb = xa_chk_reg16(base, "mov r32,[m]")
    if (al_num_eq(xa_reg_hi(rr), 0) and al_num_eq(xa_reg_hi(bb), 0)):
        return xa_enc_memop32_nr(opc, rr, bb, disp, acc)
    else:
        return xa_enc_memop_raw(0, opc, rr, bb, disp, acc)

# Encode 32-bit memory load/store without a REX prefix when both registers are in rax..rdi.
def xa_enc_memop32_nr(opc, r, base, disp, acc):
    rl = xa_reg_lo(r)
    bl = xa_reg_lo(base)
    hassib = al_equal(bl, 4)
    if (al_equal(disp, 0) and (not al_equal(bl, 5))):
        if al_truthy(hassib):
            return cons(xa_pk3(opc, xa_modrm(0, rl, bl), 36), acc)
        else:
            return cons(xa_pk2(opc, xa_modrm(0, rl, bl)), acc)
    elif al_truthy(xa_i8_fits(disp)):
        if al_truthy(hassib):
            return cons(xa_pk4(opc, xa_modrm(1, rl, bl), 36, disp), acc)
        else:
            return cons(xa_pk3(opc, xa_modrm(1, rl, bl), disp), acc)
    else:
        d32 = xa_chk_i32(disp, "mem32")
        if al_truthy(hassib):
            return cons(xa_pk1_u32(36, d32), cons(xa_pk2(opc, xa_modrm(2, rl, bl)), acc))
        else:
            return cons(xa_pk2_u32(opc, xa_modrm(2, rl, bl), d32), acc)

# Validate that a 32-bit rotate immediate lies in 0..31 before encoding.
def xa_chk_shift(n):
    if ((n >= 0) and (n <= 31)):
        return n
    else:
        raise RuntimeError(("ror-ri32: rotate count out of range 0..31: " + str(n)))

# Encode 64-bit variable shift by cl (REX.W 0xD3 /ext).
def xa_enc_shiftcl_raw(ext, dst, acc):
    rex = xa_rex(1, 0, 0, xa_reg_hi(dst))
    mrm = xa_modrm(3, ext, xa_reg_lo(dst))
    return cons(xa_pk3(rex, 211, mrm), acc)

# Encode 64-bit push (0x50+rd) or pop (0x58+rd), prepending REX.B (0x41) for r8..r15.
def xa_enc_pushpop_raw(baseop, r, acc):
    opb = al_wrap((baseop + xa_reg_lo(r)))
    if al_num_eq(xa_reg_hi(r), 1):
        return cons(xa_pk2(65, opb), acc)
    else:
        return cons(xa_pk1(opb), acc)

# Encode push immediate using 2-byte sign-extended 0x6A for i8 or 5-byte 0x68 for i32.
def xa_enc_pushi_raw(imm, acc):
    if al_truthy(xa_i8_fits(imm)):
        return cons(xa_pk2(106, imm), acc)
    else:
        return cons(xa_pk1_u32(104, xa_chk_i32(imm, "push-i")), acc)

# Encode indirect register call (0xFF /2) or jmp (0xFF /4) with optional REX.B for r8..r15.
def xa_enc_regff_raw(ext, r, acc):
    mrm = xa_modrm(3, ext, xa_reg_lo(r))
    if al_num_eq(xa_reg_hi(r), 1):
        return cons(xa_pk3(65, 255, mrm), acc)
    else:
        return cons(xa_pk2(255, mrm), acc)

# Encode 64-bit conditional move (REX.W 0x0F 0x40+cc ModRM).
def xa_enc_cmovcc_raw(cc, dst, src, acc):
    rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src))
    opc2 = (64 + xa_cc_code(cc))
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    return cons(xa_pk4(rex, 15, opc2, mrm), acc)

# Encode 3-operand 64-bit imul r64, r64, imm using 0x6B (i8) or 0x69 (i32).
def xa_enc_imulrri_raw(dst, src, imm, acc):
    rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src))
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    if al_truthy(xa_i8_fits(imm)):
        return cons(xa_pk4(rex, 107, mrm, imm), acc)
    else:
        return cons(xa_pk3_u32(rex, 105, mrm, xa_chk_i32(imm, "imul-rri")), acc)

# Encode 64-bit bit-scan-forward (REX.W 0x0F 0xBC ModRM) for trailing-zero counts.
def xa_enc_bsf_raw(dst, src, acc):
    rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src))
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    return cons(xa_pk4(rex, 15, 188, mrm), acc)

# Encode 64-bit bit-scan-reverse (REX.W 0x0F 0xBD ModRM) for highest-set-bit/CLZ.
def xa_enc_bsr_raw(dst, src, acc):
    rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src))
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    return cons(xa_pk4(rex, 15, 189, mrm), acc)

# Encode prefixed REX.W 0x0F XMM/GPR transfer or conversion ops (movq, cvtsi2sd).
def xa_enc_pfx_rexw_xr_raw(pfx, opc2, xmm, gpr, acc):
    rex = xa_rex(1, xa_reg_hi(xmm), 0, xa_reg_hi(gpr))
    mrm = xa_modrm(3, xa_reg_lo(xmm), xa_reg_lo(gpr))
    return cons(xa_pk5(pfx, rex, 15, opc2, mrm), acc)

# Encode prefixed 0x0F XMM memory load/store (movsd/movss/movupd/movdqu) with optional REX.
def xa_enc_pfx_xmem_raw(pfx, opc2, xmm, base, disp, acc):
    x = xa_chk_reg16(xmm, "pfx-xmem")
    b = xa_chk_reg16(base, "pfx-xmem")
    xhi = xa_reg_hi(x)
    bhi = xa_reg_hi(b)
    xlo = xa_reg_lo(x)
    blo = xa_reg_lo(b)
    a1 = (
        cons(xa_pk4(pfx, xa_rex(0, xhi, 0, bhi), 15, opc2), acc)
        if (al_num_eq(xhi, 1) or al_num_eq(bhi, 1))
        else cons(xa_pk3(pfx, 15, opc2), acc)
    )
    return xa_enc_mem_tail_raw(xlo, blo, disp, a1)

# Encode unaligned 128-bit XMM load (0xF3 [REX] 0x0F 0x6F [base+disp]).
def xa_enc_movdquxm_raw(xmm, base, disp, acc):
    return xa_enc_pfx_xmem_raw(243, 111, xmm, base, disp, acc)

# Encode prefixed 0x0F XMM-to-XMM SSE2 ops (arithmetic, compare, unpack, move) with optional REX.
def xa_enc_xx_raw(pfx, opc2, xdst, xsrc, acc):
    d = xa_chk_reg16(xdst, "xx")
    s = xa_chk_reg16(xsrc, "xx")
    dhi = xa_reg_hi(d)
    shi = xa_reg_hi(s)
    mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s))
    if (al_num_eq(dhi, 1) or al_num_eq(shi, 1)):
        return cons(xa_pk5(pfx, xa_rex(0, dhi, 0, shi), 15, opc2, mrm), acc)
    else:
        return cons(xa_pk4(pfx, 15, opc2, mrm), acc)

# Validate an unsigned 8-bit immediate (0..255) for SSE/SSSE3 immediate instructions.
def xa_chk_u8(n, what):
    if (numberp(n) and (n >= 0) and (n <= 255)):
        return n
    else:
        raise RuntimeError(("Invalid u8 immediate in " + what + ": " + str(n)))

# Encode prefixed 0x0F XMM-to-XMM immediate ops (e.g. pshufd: 0x66 [REX] 0x0F opc2 ModRM imm8).
def xa_enc_xxi_raw(pfx, opc2, xdst, xsrc, imm8, acc):
    d = xa_chk_reg16(xdst, "xxi")
    s = xa_chk_reg16(xsrc, "xxi")
    ib = xa_chk_u8(imm8, "xxi")
    dhi = xa_reg_hi(d)
    shi = xa_reg_hi(s)
    mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s))
    if (al_num_eq(dhi, 1) or al_num_eq(shi, 1)):
        return cons(xa_pk6(pfx, xa_rex(0, dhi, 0, shi), 15, opc2, mrm, ib), acc)
    else:
        return cons(xa_pk5(pfx, 15, opc2, mrm, ib), acc)

# Encode prefixed 3-byte 0x0F 0x38 XMM-to-XMM ops (e.g. pshufb: 0x66 [REX] 0x0F 0x38 opc3 ModRM).
def xa_enc_pfx_0f38_xx_raw(pfx, opc3, xdst, xsrc, acc):
    d = xa_chk_reg16(xdst, "pfx-0f38")
    s = xa_chk_reg16(xsrc, "pfx-0f38")
    dhi = xa_reg_hi(d)
    shi = xa_reg_hi(s)
    mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s))
    if (al_num_eq(dhi, 1) or al_num_eq(shi, 1)):
        return cons(xa_pk6(pfx, xa_rex(0, dhi, 0, shi), 15, 56, opc3, mrm), acc)
    else:
        return cons(xa_pk5(pfx, 15, 56, opc3, mrm), acc)

# Encode prefixed 3-byte 0x0F 0x3A XMM-to-XMM immediate ops (e.g. palignr: 0x66 [REX] 0x0F 0x3A opc3 ModRM imm8).
def xa_enc_pfx_0f3a_xxi_raw(pfx, opc3, xdst, xsrc, imm8, acc):
    d = xa_chk_reg16(xdst, "pfx-0f3a")
    s = xa_chk_reg16(xsrc, "pfx-0f3a")
    ib = xa_chk_u8(imm8, "pfx-0f3a")
    dhi = xa_reg_hi(d)
    shi = xa_reg_hi(s)
    mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s))
    if (al_num_eq(dhi, 1) or al_num_eq(shi, 1)):
        return cons(xa_pk1(ib), cons(xa_pk6(pfx, xa_rex(0, dhi, 0, shi), 15, 58, opc3, mrm), acc))
    else:
        return cons(xa_pk6(pfx, 15, 58, opc3, mrm, ib), acc)

# Encode unprefixed 3-byte 0x0F 0x38 XMM-to-XMM SHA-NI ops ([REX] 0x0F 0x38 opc3 ModRM: sha256rnds2/msg1/msg2).
def xa_enc_0f38_xx_raw(opc3, xdst, xsrc, acc):
    d = xa_chk_reg16(xdst, "0f38-xx")
    s = xa_chk_reg16(xsrc, "0f38-xx")
    dhi = xa_reg_hi(d)
    shi = xa_reg_hi(s)
    mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s))
    if (al_num_eq(dhi, 1) or al_num_eq(shi, 1)):
        return cons(xa_pk5(xa_rex(0, dhi, 0, shi), 15, 56, opc3, mrm), acc)
    else:
        return cons(xa_pk4(15, 56, opc3, mrm), acc)

# Encode unprefixed 2-byte 0x0F XMM-to-XMM packed-single SSE ops ([REX] 0x0F opc2 ModRM: addps/mulps).
def xa_enc_0f_xx_raw(opc2, xdst, xsrc, acc):
    d = xa_chk_reg16(xdst, "0f-xx")
    s = xa_chk_reg16(xsrc, "0f-xx")
    dhi = xa_reg_hi(d)
    shi = xa_reg_hi(s)
    mrm = xa_modrm(3, xa_reg_lo(d), xa_reg_lo(s))
    if (al_num_eq(dhi, 1) or al_num_eq(shi, 1)):
        return cons(xa_pk4(xa_rex(0, dhi, 0, shi), 15, opc2, mrm), acc)
    else:
        return cons(xa_pk3(15, opc2, mrm), acc)

# Encode SSE2 pmovmskb r32, xmm (0x66 [REX] 0x0F 0xD7) extracting 16 byte sign bits.
def xa_enc_pmovmskb_raw(gpr, xsrc, acc):
    ghi = xa_reg_hi(gpr)
    xhi = xa_reg_hi(xsrc)
    mrm = xa_modrm(3, xa_reg_lo(gpr), xa_reg_lo(xsrc))
    if (al_num_eq(ghi, 1) or al_num_eq(xhi, 1)):
        return cons(xa_pk5(102, xa_rex(0, ghi, 0, xhi), 15, 215, mrm), acc)
    else:
        return cons(xa_pk4(102, 15, 215, mrm), acc)

# Encode truncating f64-to-i64 conversion (0xF2 REX.W 0x0F 0x2C ModRM).
def xa_enc_cvttsd2si_raw(gpr, xmm, acc):
    rex = xa_rex(1, xa_reg_hi(gpr), 0, xa_reg_hi(xmm))
    mrm = xa_modrm(3, xa_reg_lo(gpr), xa_reg_lo(xmm))
    return cons(xa_pk5(242, rex, 15, 44, mrm), acc)

# Compose 3-byte VEX byte 1 (~R<<7 | ~X=1<<6 | ~B<<5 | mmmmm) with no SIB index extension.
def xa_vex_b1(r, b, m5):
    return ((al_wrap((al_wrap((1 - r)) << 7)) | 64) | (al_wrap((al_wrap((1 - b)) << 5)) | m5))

# Compose 3-byte VEX byte 2 (W<<7 | ~vvvv<<3 | L<<2 | pp) for AVX/AVX2/FMA.
def xa_vex_b2_pp(w, vreg, l, pp):
    return (al_wrap((w << 7)) | (al_wrap((al_wrap((15 - (vreg & 15))) << 3)) | (al_wrap((l << 2)) | pp)))

# Compose 3-byte VEX byte 2 with fixed pp=0x66 (1) for double-precision AVX/FMA ops.
def xa_vex_b2(w, vreg):
    return xa_vex_b2_pp(w, vreg, 1, 1)

# Encode a 3-operand VEX register instruction with the selected vector length.
def xa_enc_vex_rrr_pp_raw(m5, pp, w, l, opc, dst, src1, src2, acc):
    b1 = xa_vex_b1(xa_reg_hi(dst), xa_reg_hi(src2), m5)
    b2 = xa_vex_b2_pp(w, src1, l, pp)
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src2))
    return cons(xa_pk5(196, b1, b2, opc, mrm), acc)

# Encode a 3-operand 256-bit VEX register-register instruction (0xC4 b1 b2 opc ModRM).
def xa_enc_vex_yyy_pp_raw(m5, pp, w, opc, ydst, ysrc1, ysrc2, acc):
    return xa_enc_vex_rrr_pp_raw(m5, pp, w, 1, opc, ydst, ysrc1, ysrc2, acc)

# Encode a 3-operand 256-bit VEX instruction with mandatory 0x66 prefix (pp=1).
def xa_enc_vex_yyy_raw(m5, w, opc, ydst, ysrc1, ysrc2, acc):
    return xa_enc_vex_yyy_pp_raw(m5, 1, w, opc, ydst, ysrc1, ysrc2, acc)

# Encode a 256-bit VEX YMM memory load/store/broadcast with base+disp tail.
def xa_enc_vex_ymem_pp_raw(m5, pp, opc, yreg, base, disp, acc):
    b1 = xa_vex_b1(xa_reg_hi(yreg), xa_reg_hi(base), m5)
    b2 = xa_vex_b2_pp(0, 0, 1, pp)
    a1 = cons(xa_pk4(196, b1, b2, opc), acc)
    return xa_enc_mem_tail_raw(xa_reg_lo(yreg), xa_reg_lo(base), disp, a1)

# Encode a 256-bit VEX YMM memory op with mandatory 0x66 prefix (pp=1).
def xa_enc_vex_ymem_raw(m5, opc, yreg, base, disp, acc):
    return xa_enc_vex_ymem_pp_raw(m5, 1, opc, yreg, base, disp, acc)

# Encode a 2-operand 256-bit VEX register-register op (vpmovmskb, vpbroadcastb) with vvvv=0.
def xa_enc_vex_yy_pp_raw(m5, pp, opc, dst, src, acc):
    b1 = xa_vex_b1(xa_reg_hi(dst), xa_reg_hi(src), m5)
    b2 = xa_vex_b2_pp(0, 0, 1, pp)
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    return cons(xa_pk5(196, b1, b2, opc, mrm), acc)

# Encode AVX vextractf128 xmm, ymm, imm8 (3-byte VEX map 0F3A, opcode 0x19).
def xa_enc_vextractf128_raw(xdst, ysrc, imm8, acc):
    b1 = xa_vex_b1(xa_reg_hi(ysrc), xa_reg_hi(xdst), 3)
    b2 = xa_vex_b2(0, 0)
    mrm = xa_modrm(3, xa_reg_lo(ysrc), xa_reg_lo(xdst))
    return cons(xa_pk6(196, b1, b2, 25, mrm, (imm8 & 255)), acc)

# Encode a register-register ALU/compare/test operation using its opcode and the shared REX.W register fields.
def xa_enc_alurr_raw(ins, op, acc):
    operands = tail(ins)
    return cons(xa_enc_rr_word(xa_alu_rr_opcode(op), head(operands), head(tail(operands))), acc)

# Encodes a 7-byte REX.W RIP-relative instruction (`lea`/`mov` from `vaddr+7`) using a pre-resolved target address.
def xa_enc_ripop_dst(opc, r, lbl, dst, vaddr, acc):
    rex = xa_rex_w1(xa_reg_hi(r), 0)
    mrm = xa_modrm(0, xa_reg_lo(r), 5)
    nxt = al_wrap((vaddr + 7))
    rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl)
    return cons(
        (504403158265495552 | (rex | (al_wrap((opc << 8)) | (al_wrap((mrm << 16)) | al_wrap(((rel & 4294967295) << 24)))))),
        acc
    )

# Encode a 7-byte RIP-relative 64-bit lea/load/store (REX.W opc ModRM(0,r,5) rel32).
def xa_enc_ripop_raw(opc, r, lbl, vaddr, lbls, acc):
    return xa_enc_ripop_dst(opc, r, lbl, xa_lookup_label(lbl, lbls), vaddr, acc)

# Encode 64-bit immediate load using shortest form: 32-bit zero-ext, sign-ext i32, or 10-byte movabs.
def xa_enc_movri_raw(dst, imm, acc):
    hi = xa_reg_hi(dst)
    dlo = xa_reg_lo(dst)
    if al_truthy(xa_u32_fits(imm)):
        return xa_enc_movri_u32(hi, dlo, imm, acc)
    else:
        rex = xa_rex(1, 0, 0, hi)
        if al_truthy(xa_i32_fits(imm)):
            return cons(xa_pk3_u32(rex, 199, xa_modrm(3, 0, dlo), imm), acc)
        else:
            opb = (184 + dlo)
            a1 = cons(xa_pk2(rex, opb), acc)
            return xa_push_u64_raw(imm, a1)

# Encode 5/6-byte mov r32, imm32 which implicitly zero-extends to the full 64-bit GPR.
def xa_enc_movri_u32(hi, dlo, imm, acc):
    opb = (184 + dlo)
    if al_equal(hi, 1):
        return cons(xa_pk2_u32(65, opb, imm), acc)
    else:
        return cons(xa_pk1_u32(opb, imm), acc)

# Encode base+disp memory load/store/lea with REX and automatic rsp/r12 SIB and rbp/r13 disp8 handling.
def xa_enc_memop_raw(w, opc, r, base, disp, acc):
    rex = xa_rex(w, xa_reg_hi(r), 0, xa_reg_hi(base))
    rl = xa_reg_lo(r)
    bl = xa_reg_lo(base)
    hassib = al_equal(bl, 4)
    if (al_equal(disp, 0) and (not al_equal(bl, 5))):
        return xa_enc_mem0_raw(rex, opc, xa_modrm(0, rl, bl), hassib, acc)
    elif al_truthy(xa_i8_fits(disp)):
        return xa_enc_mem8_raw(rex, opc, xa_modrm(1, rl, bl), hassib, disp, acc)
    else:
        return xa_enc_mem32_raw(rex, opc, xa_modrm(2, rl, bl), hassib, disp, acc)

# Emit mod=00 memory encoding bytes with optional 0x24 SIB byte when base is rsp/r12.
def xa_enc_mem0_raw(rex, opc, mrm, hassib, acc):
    if al_truthy(hassib):
        return cons(xa_pk4(rex, opc, mrm, 36), acc)
    else:
        return cons(xa_pk3(rex, opc, mrm), acc)

# Emit mod=01 disp8 memory encoding bytes with optional 0x24 SIB byte.
def xa_enc_mem8_raw(rex, opc, mrm, hassib, disp, acc):
    if al_truthy(hassib):
        return cons(xa_pk5(rex, opc, mrm, 36, disp), acc)
    else:
        return cons(xa_pk4(rex, opc, mrm, disp), acc)

# Emit mod=10 disp32 memory encoding bytes with optional 0x24 SIB byte.
def xa_enc_mem32_raw(rex, opc, mrm, hassib, disp, acc):
    d32 = xa_chk_i32(disp, "mem32")
    if al_truthy(hassib):
        return cons(xa_pk1_u32(36, d32), cons(xa_pk3(rex, opc, mrm), acc))
    else:
        return cons(xa_pk3_u32(rex, opc, mrm, d32), acc)

# Encode 64-bit population count (0xF3 REX.W 0x0F 0xB8 ModRM).
def xa_enc_popcnt_raw(dst, src, acc):
    rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src))
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    return cons(xa_pk5(243, rex, 15, 184, mrm), acc)

# Encode 9-byte GS-segment TLS load/store (0x65 REX.W opc ModRM(0,r,4) SIB(0x25) disp32).
def xa_enc_gsop_raw(opc, r, off, acc):
    rex = xa_rex(1, xa_reg_hi(r), 0, 0)
    mrm = xa_modrm(0, xa_reg_lo(r), 4)
    a1 = cons(xa_pk5(101, rex, opc, mrm, 37), acc)
    return cons(xa_pk_u32(xa_chk_i32(off, "gs-offset")), a1)

# Emit mod=00 ModRM(+SIB) tail bytes after a multi-byte prefix/opcode.
def xa_enc_mem_tail0_raw(rl, bl, hassib, acc):
    mrm = xa_modrm(0, rl, bl)
    if al_truthy(hassib):
        return cons(xa_pk2(mrm, 36), acc)
    else:
        return cons(xa_pk1(mrm), acc)

# Emit mod=01 ModRM(+SIB)+disp8 tail bytes after a multi-byte prefix/opcode.
def xa_enc_mem_tail8_raw(rl, bl, hassib, disp, acc):
    mrm = xa_modrm(1, rl, bl)
    if al_truthy(hassib):
        return cons(xa_pk3(mrm, 36, disp), acc)
    else:
        return cons(xa_pk2(mrm, disp), acc)

# Emit mod=10 ModRM(+SIB)+disp32 tail bytes after a multi-byte prefix/opcode.
def xa_enc_mem_tail32_raw(rl, bl, hassib, disp, acc):
    d32 = xa_chk_i32(disp, "mem-tail32")
    mrm = xa_modrm(2, rl, bl)
    if al_truthy(hassib):
        return cons(xa_pk2_u32(mrm, 36, d32), acc)
    else:
        return cons(xa_pk1_u32(mrm, d32), acc)

# Emit ModRM + optional rsp/r12 SIB + disp0/8/32 tail for SSE, VEX, LOCK, and 16-bit memory ops.
def xa_enc_mem_tail_raw(rl, bl, disp, acc):
    hassib = al_equal(bl, 4)
    if (al_equal(disp, 0) and (not al_equal(bl, 5))):
        return xa_enc_mem_tail0_raw(rl, bl, hassib, acc)
    elif al_truthy(xa_i8_fits(disp)):
        return xa_enc_mem_tail8_raw(rl, bl, hassib, disp, acc)
    else:
        return xa_enc_mem_tail32_raw(rl, bl, hassib, disp, acc)

# Encode 64-bit LOCK 0x0F atomic memory ops (lock xadd 0xC1, lock cmpxchg 0xB1).
def xa_enc_lock0f_raw(opc2, r, base, disp, acc):
    rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(base))
    rl = xa_reg_lo(r)
    bl = xa_reg_lo(base)
    a1 = cons(xa_pk4(240, rex, 15, opc2), acc)
    return xa_enc_mem_tail_raw(rl, bl, disp, a1)

# Encode 64-bit LOCK XCHG [base+disp], r64 (0xF0 REX.W 0x87 + memory tail).
def xa_enc_lockxchg_raw(r, base, disp, acc):
    rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(base))
    rl = xa_reg_lo(r)
    bl = xa_reg_lo(base)
    a1 = cons(xa_pk3(240, rex, 135), acc)
    return xa_enc_mem_tail_raw(rl, bl, disp, a1)

# Encode 64-bit zero-extending byte memory load (REX.W 0x0F 0xB6 [base+disp]).
def xa_enc_movzx_mem_raw(r, base, disp, acc):
    rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(base))
    rl = xa_reg_lo(r)
    bl = xa_reg_lo(base)
    hassib = al_equal(bl, 4)
    if (al_equal(disp, 0) and (not al_equal(bl, 5))):
        return xa_enc_mz0_raw(rex, xa_modrm(0, rl, bl), hassib, acc)
    elif al_truthy(xa_i8_fits(disp)):
        return xa_enc_mz8_raw(rex, xa_modrm(1, rl, bl), hassib, disp, acc)
    else:
        return xa_enc_mz32_raw(rex, xa_modrm(2, rl, bl), hassib, disp, acc)

# Emit mod=00 encoding for movzx r64, byte ptr [base] with optional rsp/r12 SIB.
def xa_enc_mz0_raw(rex, mrm, hassib, acc):
    if al_truthy(hassib):
        return cons(xa_pk5(rex, 15, 182, mrm, 36), acc)
    else:
        return cons(xa_pk4(rex, 15, 182, mrm), acc)

# Emit mod=01 disp8 encoding for movzx r64, byte ptr [base+disp8] with optional SIB.
def xa_enc_mz8_raw(rex, mrm, hassib, disp, acc):
    if al_truthy(hassib):
        return cons(xa_pk3(mrm, 36, disp), cons(xa_pk3(rex, 15, 182), acc))
    else:
        return cons(xa_pk5(rex, 15, 182, mrm, disp), acc)

# Emit mod=10 disp32 encoding for movzx r64, byte ptr [base+disp32] with optional SIB.
def xa_enc_mz32_raw(rex, mrm, hassib, disp, acc):
    d32 = xa_chk_i32(disp, "mz32")
    a1 = cons(xa_pk3(rex, 15, 182), acc)
    if al_truthy(hassib):
        return cons(xa_pk2_u32(mrm, 36, d32), a1)
    else:
        return cons(xa_pk1_u32(mrm, d32), a1)

# Encode indexed byte load movzx r64, byte ptr [base + idx + disp], rejecting rsp as SIB index.
def xa_enc_movzx_idx_disp_raw(r, base, idx, disp, acc):
    if al_equal(idx, 4):
        raise RuntimeError("x86-64 SIB index cannot be rsp (reg 4)")
    else:
        rex = xa_rex(1, xa_reg_hi(r), xa_reg_hi(idx), xa_reg_hi(base))
        rl = xa_reg_lo(r)
        bl = xa_reg_lo(base)
        il = xa_reg_lo(idx)
        sib = ((il * 8) + bl)
        if (al_equal(disp, 0) and (not al_equal(bl, 5))):
            return cons(xa_pk5(rex, 15, 182, xa_modrm(0, rl, 4), sib), acc)
        elif al_truthy(xa_i8_fits(disp)):
            return cons(xa_pk3(xa_modrm(1, rl, 4), sib, disp), cons(xa_pk3(rex, 15, 182), acc))
        else:
            d32 = xa_chk_i32(disp, "mz-idx32")
            return cons(xa_pk_u32(d32), cons(xa_pk5(rex, 15, 182, xa_modrm(2, rl, 4), sib), acc))

# Encode scaled SIB indexed load/store/lea [base + idx*(1<<sc) + disp], validating index != rsp and scale 0..3.
def xa_enc_idxop_disp_raw(w, opc, r, base, idx, sc, disp, acc):
    if al_equal(idx, 4):
        raise RuntimeError("x86-64 SIB index cannot be rsp (reg 4)")
    else:
        _sc = (sc if ((sc >= 0) and (sc <= 3)) else raise_err(("Invalid SIB scale log2: " + str(sc))))
        rex = xa_rex(w, xa_reg_hi(r), xa_reg_hi(idx), xa_reg_hi(base))
        rl = xa_reg_lo(r)
        bl = xa_reg_lo(base)
        il = xa_reg_lo(idx)
        sib = (((_sc * 64) + (il * 8)) + bl)
        if (al_equal(disp, 0) and (not al_equal(bl, 5))):
            return cons(xa_pk4(rex, opc, xa_modrm(0, rl, 4), sib), acc)
        elif al_truthy(xa_i8_fits(disp)):
            return cons(xa_pk5(rex, opc, xa_modrm(1, rl, 4), sib, disp), acc)
        else:
            d32 = xa_chk_i32(disp, "idxop-disp32")
            return cons(xa_pk_u32(d32), cons(xa_pk4(rex, opc, xa_modrm(2, rl, 4), sib), acc))

# Encode byte conditional set (0x0F 0x90+cc r8), inserting REX=0x40 for spl/bpl/sil/dil and 0x41 for r8b..r15b.
def xa_enc_setcc_raw(cc, dst, acc):
    d = xa_chk_reg16(dst, "setcc")
    opc2 = al_wrap((144 + xa_cc_code(cc)))
    mrm = xa_modrm(3, 0, xa_reg_lo(d))
    if (d <= 3):
        return cons(xa_pk3(15, opc2, mrm), acc)
    elif (d <= 7):
        return cons(xa_pk4(64, 15, opc2, mrm), acc)
    else:
        return cons(xa_pk4(65, 15, opc2, mrm), acc)

# Encode in-place byte-to-64-bit zero-extension movzx r32, r8 with proper REX for regs 4..15.
def xa_enc_movzx_rb_raw(dst, acc):
    d = xa_chk_reg16(dst, "movzx-rb")
    dl = xa_reg_lo(d)
    mrm = xa_modrm(3, dl, dl)
    if (d <= 3):
        return cons(xa_pk3(15, 182, mrm), acc)
    elif (d <= 7):
        return cons(xa_pk4(64, 15, 182, mrm), acc)
    else:
        return cons(xa_pk4(69, 15, 182, mrm), acc)

# Encode sign-extended 32-bit immediate store to 64-bit memory (REX.W 0xC7 /0 [base+disp], imm32).
def xa_enc_mov_mi64_raw(base, disp, imm, acc):
    b = xa_chk_reg16(base, "mov-mi64")
    i32 = xa_chk_i32(imm, "mov-mi64")
    rex = xa_rex(1, 0, 0, xa_reg_hi(b))
    __th_1 = acc
    __th_2 = cons(xa_pk2(rex, 199), __th_1)
    __th_3 = xa_enc_mem_tail_raw(0, xa_reg_lo(b), disp, __th_2)
    return cons(xa_pk_u32(i32), __th_3)

# Encode sign-extending 16-bit memory load (REX.W 0x0F 0xBF [base+disp]).
def xa_enc_movsx_rm16_raw(rd, base, disp, acc):
    r = xa_chk_reg16(rd, "movsx-rm16")
    b = xa_chk_reg16(base, "movsx-rm16")
    rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(b))
    a1 = cons(xa_pk3(rex, 15, 191), acc)
    return xa_enc_mem_tail_raw(xa_reg_lo(r), xa_reg_lo(b), disp, a1)

# Encode 16-bit register store to memory (0x66 [REX] 0x89 [base+disp], r16).
def xa_enc_mov_mr16_raw(base, disp, rs, acc):
    b = xa_chk_reg16(base, "mov-mr16")
    r = xa_chk_reg16(rs, "mov-mr16")
    rhi = xa_reg_hi(r)
    bhi = xa_reg_hi(b)
    a1 = (
        cons(xa_pk3(102, xa_rex(0, rhi, 0, bhi), 137), acc)
        if (al_num_eq(rhi, 1) or al_num_eq(bhi, 1))
        else cons(xa_pk2(102, 137), acc)
    )
    return xa_enc_mem_tail_raw(xa_reg_lo(r), xa_reg_lo(b), disp, a1)

# Encode 8/16/32-to-64-bit sign-extending register move (0x0F 0xBE / 0x0F 0xBF / 0x63).
def xa_enc_movsx_rr_raw(wty, rd, rs, acc):
    r = xa_chk_reg16(rd, "movsx-rr")
    s = xa_chk_reg16(rs, "movsx-rr")
    rex = xa_rex(1, xa_reg_hi(r), 0, xa_reg_hi(s))
    mrm = xa_modrm(3, xa_reg_lo(r), xa_reg_lo(s))
    __xar_case_k = wty
    if al_equal(__xar_case_k, 32):
        return cons(xa_pk3(rex, 99, mrm), acc)
    elif al_equal(__xar_case_k, 16):
        return cons(xa_pk4(rex, 15, 191, mrm), acc)
    elif al_equal(__xar_case_k, 8):
        return cons(xa_pk4(rex, 15, 190, mrm), acc)
    else:
        raise RuntimeError(("movsx-rr: invalid width: " + str(wty)))

# Encode 13-byte GS-segment 64-bit immediate store (0x65 0x48 0xC7 0x04 0x25 off32 imm32).
def xa_enc_mov_gsi64_raw(off, imm, acc):
    o32 = xa_chk_i32(off, "mov-gsi64-off")
    i32 = xa_chk_i32(imm, "mov-gsi64-imm")
    __th_1 = acc
    __th_2 = cons(xa_pk5(101, 72, 199, 4, 37), __th_1)
    __th_3 = cons(xa_pk_u32(o32), __th_2)
    return cons(xa_pk_u32(i32), __th_3)

# Encode 2-operand 64-bit signed multiply (REX.W 0x0F 0xAF ModRM).
def xa_enc_imulrr_raw(dst, src, acc):
    rex = xa_rex(1, xa_reg_hi(dst), 0, xa_reg_hi(src))
    mrm = xa_modrm(3, xa_reg_lo(dst), xa_reg_lo(src))
    return cons(xa_pk4(rex, 15, 175, mrm), acc)

# Encode 64-bit immediate shift (REX.W 0xC1 /ext imm8).
def xa_enc_shiftr_raw(op, dst, cnt, acc):
    rex = xa_rex(1, 0, 0, xa_reg_hi(dst))
    mrm = xa_modrm(3, xa_shift_ext(op), xa_reg_lo(dst))
    return cons(xa_pk4(rex, 193, mrm, cnt), acc)

# Encode 64-bit 0xF7 unary/wide-mul/div ops (not, neg, mul, imul, div, idiv).
def xa_enc_unary_raw(op, dst, acc):
    rex = xa_rex(1, 0, 0, xa_reg_hi(dst))
    mrm = xa_modrm(3, xa_unary_ext(op), xa_reg_lo(dst))
    return cons(xa_pk3(rex, 247, mrm), acc)

# Encode test r64, imm using compact 8-bit test for 0..127 or REX.W 0xF7 /0 imm32 otherwise.
def xa_enc_testri_raw(dst, imm, acc):
    if ((imm >= 0) and (imm <= 127)):
        return xa_enc_testri8_raw(dst, imm, acc)
    else:
        rex = xa_rex(1, 0, 0, xa_reg_hi(dst))
        mrm = xa_modrm(3, 0, xa_reg_lo(dst))
        return cons(xa_pk3_u32(rex, 247, mrm, xa_chk_i32(imm, "test-ri")), acc)

# Encode compact 8-bit test r8, imm8 (0xA8 for al, 0xF6 /0 with REX for spl..r15b).
def xa_enc_testri8_raw(dst, imm, acc):
    if al_num_eq(dst, 0):
        return cons(xa_pk2(168, imm), acc)
    elif (dst <= 3):
        return cons(xa_pk3(246, xa_modrm(3, 0, dst), imm), acc)
    elif (dst <= 7):
        return cons(xa_pk4(64, 246, xa_modrm(3, 0, dst), imm), acc)
    else:
        return cons(xa_pk4(65, 246, xa_modrm(3, 0, xa_reg_lo(dst)), imm), acc)

# Encode 64-bit ALU/cmp r64, imm using 0x83 (sign-extended i8) or 0x81 (i32).
def xa_enc_aluri_raw(op, dst, imm, acc):
    rex = xa_rex(1, 0, 0, xa_reg_hi(dst))
    mrm = xa_modrm(3, xa_alu_ri_ext(op), xa_reg_lo(dst))
    if al_truthy(xa_i8_fits(imm)):
        return cons(xa_pk4(rex, 131, mrm, imm), acc)
    else:
        return cons(xa_pk3_u32(rex, 129, mrm, xa_chk_i32(imm, "alu-ri")), acc)

# Assembler pass 1: walk numeric IR computing exact section size and recording label addresses.
# Return nil on a symbolic opcode so callers with mixed input can normalize and retry.
def xa_pass1_loop(insts, pos, vbase, tbl):
    if (insts is None):
        return cons(pos, tbl)
    else:
        ins = head(insts)
        rest = tail(insts)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_pass1_loop(rest, pos, vbase, xa_lbl_put(head(tail(ins)), al_wrap((vbase + pos)), tbl))
        elif al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47):
            return xa_pass1_loop(rest, al_wrap((pos + 8)), vbase, tbl)
        elif al_equal(__xar_case_k, 48):
            return xa_pass1_loop(rest, al_wrap((pos + al_len(head(tail(ins))))), vbase, tbl)
        elif al_equal(__xar_case_k, 49):
            return xa_pass1_loop(rest, al_wrap((pos + head(tail(ins)))), vbase, tbl)
        elif al_equal(__xar_case_k, 50):
            return xa_pass1_loop(rest, al_wrap((pos + xa_align8_pad(pos))), vbase, tbl)
        else:
            if numberp(op):
                return xa_pass1_loop(rest, al_wrap((pos + xa_inst_size(ins, pos))), vbase, tbl)
            else:
                return None

# Fuse the all-numeric check into sizing when emitting data. A mixed stream retries from the original
# position and label table, returning `(numeric-insts size . labels)` for pass 2.
# local
def xa_pass1_data(insts, pos, vbase, tbl):
    p1 = xa_pass1_loop(insts, pos, vbase, tbl)
    if (p1 is None):
        norm = xa_norm_insts_loop(insts, None)
        return cons(norm, xa_pass1_loop(norm, pos, vbase, tbl))
    else:
        return cons(insts, p1)

# Use one chunk for common data words. The generic encoder handles arbitrary-precision integers.
def xa_push_data_u64_raw(n, acc):
    if al_eq(n, 0):
        return cons(-8, acc)
    elif ((n >= -1152921504606846976) and (n <= 1152921504606846975)):
        return cons(bytes_u64(n), acc)
    else:
        return xa_push_u64_raw(n, acc)

# Assembler pass 2: encode IR at its resolved vaddr, using one byte chunk per data word.
def xa_pass2_raw_loop(insts, pos, vbase, lbls, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        rest = tail(insts)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_pass2_raw_loop(rest, pos, vbase, lbls, acc)
        elif al_equal(__xar_case_k, 46):
            return xa_pass2_raw_loop(rest, al_wrap((pos + 8)), vbase, lbls, xa_push_data_u64_raw(head(tail(ins)), acc))
        elif al_equal(__xar_case_k, 47):
            return xa_pass2_raw_loop(rest, al_wrap((pos + 8)), vbase, lbls, xa_push_data_u64_raw(xa_lookup_label(head(tail(ins)), lbls), acc))
        elif al_equal(__xar_case_k, 48):
            s = head(tail(ins))
            n = al_len(s)
            return xa_pass2_raw_loop(rest, al_wrap((pos + n)), vbase, lbls, (acc if al_num_eq(n, 0) else cons(s, acc)))
        elif al_equal(__xar_case_k, 49):
            n = head(tail(ins))
            return xa_pass2_raw_loop(rest, al_wrap((pos + n)), vbase, lbls, xa_push_zeros_raw(n, acc))
        elif al_equal(__xar_case_k, 50):
            pad = xa_align8_pad(pos)
            return xa_pass2_raw_loop(rest, al_wrap((pos + pad)), vbase, lbls, xa_push_zeros_raw(xa_align8_pad(al_wrap((vbase + pos))), acc))
        else:
            sz = xa_inst_size(ins, pos)
            va = al_wrap((vbase + pos))
            nacc = xa_enc_inst_raw(ins, va, lbls, acc)
            return xa_pass2_raw_loop(rest, al_wrap((pos + sz)), vbase, lbls, nacc)

# Round a byte offset up to the next 4096-byte Linux ELF page boundary.
def xa_page_align(n):
    rem = (n % 4096)
    if al_equal(rem, 0):
        return n
    else:
        diff = (4096 - rem)
        return (n + diff)

# Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64) declaring `phnum` PHDRs at offset 64.
def xa_push_elf_ehdr_phnum_raw(entry, phnum, acc):
    __th_1 = acc
    __th_2 = cons(xa_pk4(127, 69, 76, 70), __th_1)
    __th_3 = cons(xa_pk4(2, 1, 1, 0), __th_2)
    __th_4 = cons(-8, __th_3)
    __th_5 = cons(xa_pk4(2, 0, 62, 0), __th_4)
    __th_6 = cons(xa_pk4(1, 0, 0, 0), __th_5)
    __th_7 = xa_push_u64_raw(entry, __th_6)
    __th_8 = xa_push_u64_raw(64, __th_7)
    __th_9 = cons(-12, __th_8)
    __th_10 = cons(xa_pk4(64, 0, 56, 0), __th_9)
    __th_11 = cons(xa_pk_u32(phnum), __th_10)
    return cons(-4, __th_11)

# Emit the 64-byte static Linux x86-64 ELF64 executable header (ET_EXEC, EM_X86_64, 2 PHDRs).
def xa_push_elf_ehdr_raw(entry, acc):
    return xa_push_elf_ehdr_phnum_raw(entry, 2, acc)

# First code byte offset of a 3-PHDR AIR ELF image: 64-byte header + 3 x 56-byte PHDRs + the 40-byte JIT note.
def xa_elf_air_jit_code_off():
    return 272

# Emit the PT_NOTE PHDR (file offset 232, inside the first PT_LOAD) followed by the 40-byte `ALIEN_AIR_1` note
# (type 0x41495201) whose NUL-terminated 15-char `desc` (`M4B_X64_JIT_V01`, `A64_AIR_JIT_V01`) tags JIT-capable
# AIR compiler binaries; it must be the last PHDR so the note bytes land at 232..272.
def xa_push_air_jit_note_raw(vbase, desc, acc):
    if (not (stringp(desc) and al_num_eq(al_len(desc), 15))):
        raise RuntimeError("AIR JIT ELF note descriptor must be a 15-byte string")
    else:
        nva = (vbase + 232)
        __th_1 = acc
        __th_2 = cons(xa_pk_u32(4), __th_1)
        __th_3 = cons(xa_pk_u32(4), __th_2)
        __th_4 = xa_push_u64_raw(232, __th_3)
        __th_5 = xa_push_u64_raw(nva, __th_4)
        __th_6 = xa_push_u64_raw(nva, __th_5)
        __th_7 = xa_push_u64_raw(40, __th_6)
        __th_8 = xa_push_u64_raw(40, __th_7)
        __th_9 = xa_push_u64_raw(4, __th_8)
        __th_10 = cons(xa_pk_u32(12), __th_9)
        __th_11 = cons(xa_pk_u32(16), __th_10)
        __th_12 = cons(xa_pk_u32(1095324161), __th_11)
        __th_13 = cons(("ALIEN_" + "AIR_1"), __th_12)
        __th_14 = cons(-1, __th_13)
        __th_15 = cons(desc, __th_14)
        return cons(-1, __th_15)

# Emit one 56-byte PT_LOAD ELF64 program header with 4096-byte page alignment.
def xa_push_elf_phdr_raw(flags, off, vaddr, filesz, memsz, acc):
    __th_1 = acc
    __th_2 = cons(xa_pk_u32(1), __th_1)
    __th_3 = cons(xa_pk_u32(flags), __th_2)
    __th_4 = xa_push_u64_raw(off, __th_3)
    __th_5 = xa_push_u64_raw(vaddr, __th_4)
    __th_6 = xa_push_u64_raw(vaddr, __th_5)
    __th_7 = xa_push_u64_raw(filesz, __th_6)
    __th_8 = xa_push_u64_raw(memsz, __th_7)
    return xa_push_u64_raw(4096, __th_8)

# Return the non-negative magnitude of an integer for branch-relaxation distance bounds.
def xa_abs_val(n):
    if (n < 0):
        return (0 - n)
    else:
        return n

# Pre-relaxation pass recording each label's initial vaddr and cumulative alignment-directive count.
def xa_pass1_align_loop(insts, pos, vbase, acnt, tbl):
    if (insts is None):
        return cons(pos, tbl)
    else:
        ins = head(insts)
        op = head(ins)
        if al_num_eq(op, 0):
            return xa_pass1_align_loop(tail(insts), pos, vbase, acnt, xa_lbl_put(nth(1, ins), cons(al_wrap((vbase + pos)), acnt), tbl))
        else:
            sz = xa_inst_size(ins, pos)
            if (al_num_eq(op, 51) or al_num_eq(op, 50)):
                return xa_pass1_align_loop(tail(insts), al_wrap((pos + sz)), vbase, al_wrap((acnt + 1)), tbl)
            else:
                return xa_pass1_align_loop(tail(insts), al_wrap((pos + sz)), vbase, acnt, tbl)

# Conservatively prove a branch fits in rel8 even if intervening align directives add up to 15 bytes each.
def xa_can_short_br_p(lbl, va, acnt, tbl):
    info = xa_sb_get_val(lbl, tbl)
    if (info is None):
        return None
    else:
        dstva = head(info)
        dstac = tail(info)
        delta = al_wrap((al_wrap((dstva - va)) - 2))
        dist = xa_abs_val(delta)
        ddelta = al_wrap((dstac - acnt))
        dac = xa_abs_val(ddelta)
        pad = al_wrap((dac * 15))
        return al_bool((al_wrap((dist + pad)) <= 120))

# Single-pass branch relaxation: shrink qualifying jmp/jcc to 2-byte short forms while recording final label vaddrs.
def xa_relax_pass1_loop(insts, oldp, newp, vbase, acnt, tbla, tbl1, acc):
    if (insts is None):
        return [newp, tbl1, reverse(acc)]
    else:
        ins = head(insts)
        op = head(ins)
        if al_num_eq(op, 0):
            return xa_relax_pass1_loop(tail(insts), oldp, newp, vbase, acnt, tbla, xa_lbl_put(nth(1, ins), al_wrap((vbase + newp)), tbl1), cons(ins, acc))
        elif al_num_eq(op, 51):
            return xa_relax_p1_align16(ins, tail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc)
        elif al_num_eq(op, 50):
            return xa_relax_p1_align8(ins, tail(insts), oldp, newp, vbase, acnt, tbla, tbl1, acc)
        else:
            va = al_wrap((vbase + oldp))
            if (al_num_eq(op, 5) and al_truthy(xa_can_short_br_p(nth(2, ins), va, acnt, tbla))):
                return xa_relax_pass1_loop(tail(insts), al_wrap((oldp + 6)), al_wrap((newp + 2)), vbase, acnt, tbla, tbl1, cons([6, nth(1, ins), nth(2, ins)], acc))
            elif (al_num_eq(op, 7) and al_truthy(xa_can_short_br_p(nth(1, ins), va, acnt, tbla))):
                return xa_relax_pass1_loop(tail(insts), al_wrap((oldp + 5)), al_wrap((newp + 2)), vbase, acnt, tbla, tbl1, cons([8, nth(1, ins)], acc))
            else:
                sz = xa_inst_size(ins, oldp)
                return xa_relax_pass1_loop(tail(insts), al_wrap((oldp + sz)), al_wrap((newp + sz)), vbase, acnt, tbla, tbl1, cons(ins, acc))

# Track old vs relaxed 16-byte alignment padding deltas during branch relaxation.
def xa_relax_p1_align16(ins, rem, oldp, newp, vbase, acnt, tbla, tbl1, acc):
    osz = xa_align16_pad(oldp)
    nsz = xa_align16_pad(newp)
    return xa_relax_pass1_loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1)), tbla, tbl1, cons(ins, acc))

# Track old vs relaxed 8-byte alignment padding deltas during branch relaxation.
def xa_relax_p1_align8(ins, rem, oldp, newp, vbase, acnt, tbla, tbl1, acc):
    osz = xa_align8_pad(oldp)
    nsz = xa_align8_pad(newp)
    return xa_relax_pass1_loop(rem, al_wrap((oldp + osz)), al_wrap((newp + nsz)), vbase, al_wrap((acnt + 1)), tbla, tbl1, cons(ins, acc))

# Normalize, pre-measure, and relax a code IR chunk into final size, label table, and shrunk IR.
def xa_relax_code_chunk(insts, startpos, vbase, seedtbl):
    ninsts = xa_norm_insts(insts)
    p1a = xa_pass1_align_loop(ninsts, startpos, vbase, 0, None)
    return xa_relax_pass1_loop(ninsts, startpos, startpos, vbase, 0, tail(p1a), seedtbl, None)

# Assemble code/data/bss into a 2-segment (RX text + RW data/bss) static ELF64 image at vbase 0x400000.
def xa_emit_elf_core(codeinsts, datainsts, bsssize):
    vbase = 4194304
    codeoff = 176
    rel = xa_relax_code_chunk(codeinsts, codeoff, vbase, None)
    codeend = head(rel)
    tbl1 = nth(1, rel)
    rcode = nth(2, rel)
    dnorm = xa_norm_insts(datainsts)
    dataoff = xa_page_align(codeend)
    datavaddr = (vbase + dataoff)
    p1d = xa_pass1_loop(dnorm, 0, datavaddr, tbl1)
    datasz = head(p1d)
    tbl2 = tail(p1d)
    bsspad = xa_align8_pad(datasz)
    bssvaddr = ((datavaddr + datasz) + bsspad)
    tbl3 = xa_lbl_put("xa_bss_base", bssvaddr, tbl2)
    entry = xa_lookup_label("_start", tbl3)
    dmemsz = ((datasz + bsspad) + bsssize)
    r0 = xa_push_elf_ehdr_raw(entry, None)
    r1 = xa_push_elf_phdr_raw(5, 0, vbase, codeend, codeend, r0)
    r2 = xa_push_elf_phdr_raw(6, dataoff, datavaddr, datasz, dmemsz, r1)
    r3 = xa_pass2_raw_loop(rcode, codeoff, vbase, tbl3, r2)
    padlen = (dataoff - codeend)
    r4 = xa_push_zeros_raw(padlen, r3)
    r5 = xa_pass2_raw_loop(dnorm, 0, datavaddr, tbl3, r4)
    chunks = reverse(r5)
    totbytes = (dataoff + datasz)
    codesz = (codeend - codeoff)
    return [chunks, totbytes, codesz, datasz, tbl3]

# Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output.
def xa_emit_elf_packed(codeinsts, datainsts, bsssize):
    core = xa_emit_elf_core(codeinsts, datainsts, bsssize)
    return cons(nth(1, core), head(core))

# Initialize a streaming incremental assembler state (current-pos global-label-map reverse-chunk-acc).
def xa_stream_new(startpos, seedtbl):
    return [startpos, seedtbl, None]

# Emit a rel32 jmp/call opcode byte plus an unresolved (label . next-vaddr) patch placeholder.
def xa_stream_push_rel5(opc, lbl, vaddr, acc):
    pfx = xa_pk1(opc)
    a1 = cons(pfx, acc)
    nxt = al_wrap((vaddr + 5))
    ref = cons(lbl, nxt)
    return cons(ref, a1)

# Emit a resolved rel32 jmp/call immediately if target is known, else emit a streaming patch ref.
def xa_stream_enc_rel5(opc, lbl, vaddr, lbls, acc):
    dst = xa_lbl_get_val(lbl, lbls)
    if (dst is None):
        return xa_stream_push_rel5(opc, lbl, vaddr, acc)
    else:
        return xa_enc_rel5_dst(opc, lbl, dst, vaddr, acc)

# Emit a near jcc 2-byte opcode plus an unresolved (label . next-vaddr) patch placeholder.
def xa_stream_push_jcc(cc, lbl, vaddr, acc):
    ccnum = xa_cc_code(cc)
    opc2 = al_wrap((128 + ccnum))
    pfx = xa_pk2(15, opc2)
    a1 = cons(pfx, acc)
    nxt = al_wrap((vaddr + 6))
    ref = cons(lbl, nxt)
    return cons(ref, a1)

# Emit a resolved near jcc immediately if target is known, else emit a streaming patch ref.
def xa_stream_enc_jcc(cc, lbl, vaddr, lbls, acc):
    dst = xa_lbl_get_val(lbl, lbls)
    if (dst is None):
        return xa_stream_push_jcc(cc, lbl, vaddr, acc)
    else:
        return xa_enc_jcc_dst(cc, lbl, dst, vaddr, acc)

# Emit a RIP-relative op's REX+opcode+ModRM prefix plus an unresolved (label . next-vaddr) placeholder.
def xa_stream_push_ripop(opc, r, lbl, vaddr, acc):
    rex = xa_rex_w1(xa_reg_hi(r), 0)
    mrm = xa_modrm(0, xa_reg_lo(r), 5)
    pfx = (216172782113783808 | (rex | (al_wrap((opc << 8)) | al_wrap((mrm << 16)))))
    a1 = cons(pfx, acc)
    nxt = al_wrap((vaddr + 7))
    ref = cons(lbl, nxt)
    return cons(ref, a1)

# Emit a resolved RIP-relative op immediately if target is known, else emit a streaming patch ref.
def xa_stream_enc_ripop(opc, r, lbl, vaddr, lbls, acc):
    dst = xa_lbl_get_val(lbl, lbls)
    if (dst is None):
        return xa_stream_push_ripop(opc, r, lbl, vaddr, acc)
    else:
        return xa_enc_ripop_dst(opc, r, lbl, dst, vaddr, acc)

# Packs a pass-1 byte offset and alignment count into one fixnum `(pos << 20) | acnt` (falling back to a
# cons pair) for allocation-free short-branch checks.
def xa_pack_pos_acnt(pos, acnt):
    if ((pos >= 0) and (pos < 1099511627776) and (acnt >= 0) and (acnt < 1048576)):
        return (al_wrap((pos << 20)) | acnt)
    else:
        return cons(pos, acnt)

# Conservatively tests whether a branch can relax to a 2-byte `rel8` encoding, adding 15 bytes per
# intervening align directive and requiring total distance <= 120.
def xa_can_short_br_pos_p(lbl, pos, acnt, tbl):
    info = xa_lbl_get_val(lbl, tbl)
    if (info is None):
        return None
    else:
        dstp = (head(info) if pairp(info) else (info >> 20))
        dstac = (tail(info) if pairp(info) else (info & 1048575))
        delta = al_wrap((al_wrap((dstp - pos)) - 2))
        dist = (al_wrap((0 - delta)) if (delta < 0) else delta)
        ddelta = al_wrap((dstac - acnt))
        dac = (al_wrap((0 - ddelta)) if (ddelta < 0) else ddelta)
        pad = al_wrap((dac * 15))
        return al_bool((al_wrap((dist + pad)) <= 120))

# Fused pass-1 scan over one function's numeric IR. The public cursor is a byte run since the last event;
# the inner loop keeps the run's origin fixed and only computes its length when it records an event.
def xa_stream_pass1_align_fn(insts, pos, run, evts, meta):
    return xa_stream_pass1_align_cursor(insts, pos, al_wrap((pos - run)), evts, meta)

# Sizes instructions and records compact label, branch and alignment events. `meta` packs
# hasbr|acnt<<1|nlbls<<21. Returns nil if symbolic opcodes require normalization.
# local
def xa_stream_pass1_align_cursor(insts, pos, origin, evts, meta):
    if (insts is None):
        return [pos, al_wrap((pos - origin)), evts, (meta >> 21), al_bool((not al_num_eq((meta & 1), 0)))]
    else:
        ins = head(insts)
        rest = tail(insts)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            lbl = head(tail(ins))
            pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575))
            return xa_stream_pass1_align_cursor(rest, pos, pos, cons(cons(al_wrap((al_wrap((pos - origin)) << 6)), cons(pa, lbl)), evts), al_wrap((meta + 2097152)))
        elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + 3)), origin, evts, meta)
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
            t1 = tail(ins)
            t2 = tail(t1)
            bl = (head(t2) & 7)
            disp = head(tail(t2))
            sib = (1 if al_num_eq(bl, 4) else 0)
            sz = (al_wrap((3 + sib)) if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))) else (al_wrap((4 + sib)) if ((disp >= -128) and (disp <= 127)) else al_wrap((7 + sib))))
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + sz)), origin, evts, meta)
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39):
            t1 = tail(ins)
            bl = (head(t1) & 7)
            disp = head(tail(t1))
            sib = (1 if al_num_eq(bl, 4) else 0)
            sz = (al_wrap((3 + sib)) if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))) else (al_wrap((4 + sib)) if ((disp >= -128) and (disp <= 127)) else al_wrap((7 + sib))))
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + sz)), origin, evts, meta)
        elif al_equal(__xar_case_k, 4):
            t1 = tail(ins)
            sz = xa_movri_size(head(t1), head(tail(t1)))
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + sz)), origin, evts, meta)
        elif al_equal(__xar_case_k, 5):
            lbl = head(tail(tail(ins)))
            pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575))
            next = al_wrap((pos + 6))
            return xa_stream_pass1_align_cursor(rest, next, next, cons(cons((al_wrap((al_wrap((pos - origin)) << 6)) | 5), cons(pa, lbl)), evts), (meta | 1))
        elif al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 8):
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + 2)), origin, evts, meta)
        elif al_equal(__xar_case_k, 7):
            lbl = head(tail(ins))
            pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575))
            next = al_wrap((pos + 5))
            return xa_stream_pass1_align_cursor(rest, next, next, cons(cons((al_wrap((al_wrap((pos - origin)) << 6)) | 7), cons(pa, lbl)), evts), (meta | 1))
        elif al_equal(__xar_case_k, 9):
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + 5)), origin, evts, meta)
        elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            imm = head(tail(tail(ins)))
            sz = (4 if ((imm >= -128) and (imm <= 127)) else 7)
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + sz)), origin, evts, meta)
        elif al_equal(__xar_case_k, 13):
            t1 = tail(ins)
            sz = xa_testri_size(head(t1), head(tail(t1)))
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + sz)), origin, evts, meta)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17):
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + 7)), origin, evts, meta)
        elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19):
            sz = (2 if (head(tail(ins)) >= 8) else 1)
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + sz)), origin, evts, meta)
        elif al_equal(__xar_case_k, 21):
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + 1)), origin, evts, meta)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37):
            return xa_stream_pass1_align_cursor(rest, al_wrap((pos + 4)), origin, evts, meta)
        elif al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51):
            next = al_wrap((pos + (xa_align16_pad(pos) if al_num_eq(op, 51) else xa_align8_pad(pos))))
            return xa_stream_pass1_align_cursor(rest, next, next, cons((al_wrap((al_wrap((pos - origin)) << 6)) | op), evts), al_wrap((meta + 2)))
        else:
            if numberp(op):
                return xa_stream_pass1_align_cursor(rest, al_wrap((pos + xa_inst_size(ins, pos))), origin, evts, meta)
            else:
                return None

# Populates a hash map of label -> packed `(pos, acnt)` from compact pass-1 events for branch-relaxation lookup (>8 labels).
def xa_build_tbla_map(fevts, tbl):
    if (fevts is None):
        return tbl
    else:
        ev = head(fevts)
        if (pairp(ev) and al_num_eq((head(ev) & 63), 0)):
            pl = tail(ev)
            return xa_build_tbla_map(tail(fevts), map_put(tbl, tail(pl), head(pl)))
        else:
            return xa_build_tbla_map(tail(fevts), tbl)

# Builds an alist of `(lbl . packed (pos, acnt))` from compact pass-1 events for branch relaxation (<=8 labels).
def xa_build_tbla_alist(fevts, tbl):
    if (fevts is None):
        return tbl
    else:
        ev = head(fevts)
        if (pairp(ev) and al_num_eq((head(ev) & 63), 0)):
            pl = tail(ev)
            return xa_build_tbla_alist(tail(fevts), cons(cons(tail(pl), head(pl)), tbl))
        else:
            return xa_build_tbla_alist(tail(fevts), tbl)

# Commits final global and local label virtual addresses directly from compact pass-1 events when a function has no relaxable branches.
def xa_apply_evts_nobr(fevts, vbase, usemap, gtbl, ltbl):
    if (fevts is None):
        return cons(gtbl, ltbl)
    else:
        ev = head(fevts)
        if (pairp(ev) and al_num_eq((head(ev) & 63), 0)):
            pl = tail(ev)
            pa = head(pl)
            lbl = tail(pl)
            pos = (head(pa) if pairp(pa) else (pa >> 20))
            addr = al_wrap((vbase + pos))
            if numberp(lbl):
                return xa_apply_evts_nobr(tail(fevts), vbase, usemap, gtbl, (map_put(ltbl, lbl, addr) if al_truthy(usemap) else cons(cons(lbl, addr), ltbl)))
            else:
                return xa_apply_evts_nobr(tail(fevts), vbase, usemap, map_put(({} if (gtbl is None) else gtbl), lbl, addr), ltbl)
        else:
            return xa_apply_evts_nobr(tail(fevts), vbase, usemap, gtbl, ltbl)

# Relax and stream-encode a top-level IR chunk, updating position, global labels, and chunk accumulator.
def xa_stream_add_ir(insts, vbase, sst):
    return xa_stream_add_fn_ir(insts, vbase, sst)

# Walks compact pass-1 events in one pass to relax eligible `jcc`/`jmp` branches to 2-byte `rel8` form, recompute
# align padding and label addresses, and record per-branch short flags.
def xa_relax_fn_events(evts, newp, vbase, tbla, usemap, gtbl, ltbl, brflags):
    if (evts is None):
        return [newp, gtbl, ltbl, reverse(brflags)]
    else:
        ev = head(evts)
        rest = tail(evts)
        if pairp(ev):
            hdr = head(ev)
            op = (hdr & 63)
            p0 = al_wrap((newp + (hdr >> 6)))
            pl = tail(ev)
            pa = head(pl)
            lbl = tail(pl)
            __xar_case_k = op
            if al_equal(__xar_case_k, 0):
                addr = al_wrap((vbase + p0))
                if numberp(lbl):
                    return xa_relax_fn_events(rest, p0, vbase, tbla, usemap, gtbl, (map_put(ltbl, lbl, addr) if al_truthy(usemap) else cons(cons(lbl, addr), ltbl)), brflags)
                else:
                    return xa_relax_fn_events(rest, p0, vbase, tbla, usemap, map_put(({} if (gtbl is None) else gtbl), lbl, addr), ltbl, brflags)
            elif al_equal(__xar_case_k, 5):
                oldp = (head(pa) if pairp(pa) else (pa >> 20))
                acnt = (tail(pa) if pairp(pa) else (pa & 1048575))
                if al_truthy(xa_can_short_br_pos_p(lbl, oldp, acnt, tbla)):
                    return xa_relax_fn_events(rest, al_wrap((p0 + 2)), vbase, tbla, usemap, gtbl, ltbl, cons(True, brflags))
                else:
                    return xa_relax_fn_events(rest, al_wrap((p0 + 6)), vbase, tbla, usemap, gtbl, ltbl, cons(None, brflags))
            else:
                oldp = (head(pa) if pairp(pa) else (pa >> 20))
                acnt = (tail(pa) if pairp(pa) else (pa & 1048575))
                if al_truthy(xa_can_short_br_pos_p(lbl, oldp, acnt, tbla)):
                    return xa_relax_fn_events(rest, al_wrap((p0 + 2)), vbase, tbla, usemap, gtbl, ltbl, cons(True, brflags))
                else:
                    return xa_relax_fn_events(rest, al_wrap((p0 + 5)), vbase, tbla, usemap, gtbl, ltbl, cons(None, brflags))
        else:
            op = (ev & 63)
            p0 = al_wrap((newp + (ev >> 6)))
            if al_num_eq(op, 51):
                return xa_relax_fn_events(rest, al_wrap((p0 + xa_align16_pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags)
            else:
                return xa_relax_fn_events(rest, al_wrap((p0 + xa_align8_pad(p0))), vbase, tbla, usemap, gtbl, ltbl, brflags)

# Per-function streaming encoder routing numeric local labels to ltbl and named labels to gtbl.
def xa_stream_fn_enc_inst(ins, vaddr, gtbl, ltbl, acc):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 7):
        lbl = nth(1, ins)
        return xa_stream_enc_rel5(233, lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 9):
        lbl = nth(1, ins)
        return xa_stream_enc_rel5(232, lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 5):
        lbl = nth(2, ins)
        return xa_stream_enc_jcc(nth(1, ins), lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 15):
        lbl = nth(2, ins)
        return xa_stream_enc_ripop(141, nth(1, ins), lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 16):
        lbl = nth(2, ins)
        return xa_stream_enc_ripop(139, nth(1, ins), lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 17):
        lbl = nth(1, ins)
        return xa_stream_enc_ripop(137, nth(2, ins), lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 6):
        lbl = nth(2, ins)
        return xa_enc_jccs_raw(nth(1, ins), lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 8):
        lbl = nth(1, ins)
        return xa_enc_jmps_raw_to(lbl, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    elif al_equal(__xar_case_k, 47):
        lbl = nth(1, ins)
        return xa_enc_inst_raw(ins, vaddr, (ltbl if numberp(lbl) else gtbl), acc)
    else:
        return xa_enc_inst_raw(ins, vaddr, gtbl, acc)

# 6-register direct self-TCO pass-2 encoder for one function's relaxed IR (valid whenever `vbase` is 16-byte aligned).
# Inlines the hot `memop`/`movri`/`aluri`/`testri` encoders to eliminate mutual tail-call frame churn.
def xa_stream_fn_pass2_loop(insts, va, gtbl, ltbl, brflags, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        rest = tail(insts)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_stream_fn_pass2_loop(rest, va, gtbl, ltbl, brflags, acc)
        elif al_equal(__xar_case_k, 1):
            fields = tail(ins)
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons(xa_enc_rr_word(137, head(fields), head(tail(fields))), acc))
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
            t1 = tail(ins)
            t2 = tail(t1)
            r = head(t1)
            base = head(t2)
            disp = head(tail(t2))
            opc8 = (35584 if al_num_eq(op, 2) else 36096)
            bl = (base & 7)
            hassib = al_bool(al_num_eq(bl, 4))
            rex = ((76 if (r >= 8) else 72) | (1 if (base >= 8) else 0))
            hdr = ((rex | opc8) | al_wrap(((al_wrap(((r & 7) << 3)) | bl) << 16)))
            if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))):
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376755691520 | hdr), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | hdr), acc))
            elif ((disp >= -128) and (disp <= 127)):
                h3 = (hdr | 4194304)
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970793619456 | (h3 | al_wrap(((disp & 255) << 32)))), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151711744 | (h3 | al_wrap(((disp & 255) << 24)))), acc))
            else:
                d32 = (xa_chk_i32(disp, "mem32") & 4294967295)
                h3 = (hdr | 8388608)
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 8)), gtbl, ltbl, brflags, cons((360287970189639716 | al_wrap((d32 << 8))), cons((216172782113783808 | h3), acc)))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons((504403158265495552 | (h3 | al_wrap((d32 << 24)))), acc))
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39):
            t1 = tail(ins)
            t2 = tail(t1)
            base = head(t1)
            disp = head(t2)
            r = head(tail(t2))
            is3 = al_bool(al_num_eq(op, 3))
            opc8 = (35072 if al_truthy(is3) else 34816)
            bl = (base & 7)
            hassib = al_bool(al_num_eq(bl, 4))
            rex = ((72 if al_truthy(is3) else 64) | ((4 if (r >= 8) else 0) | (1 if (base >= 8) else 0)))
            hdr = ((rex | opc8) | al_wrap(((al_wrap(((r & 7) << 3)) | bl) << 16)))
            if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))):
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376755691520 | hdr), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | hdr), acc))
            elif ((disp >= -128) and (disp <= 127)):
                h3 = (hdr | 4194304)
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970793619456 | (h3 | al_wrap(((disp & 255) << 32)))), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151711744 | (h3 | al_wrap(((disp & 255) << 24)))), acc))
            else:
                d32 = (xa_chk_i32(disp, "mem32") & 4294967295)
                h3 = (hdr | 8388608)
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 8)), gtbl, ltbl, brflags, cons((360287970189639716 | al_wrap((d32 << 8))), cons((216172782113783808 | h3), acc)))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons((504403158265495552 | (h3 | al_wrap((d32 << 24)))), acc))
        elif al_equal(__xar_case_k, 4):
            t1 = tail(ins)
            dst = head(t1)
            imm = head(tail(t1))
            hi = xa_reg_hi(dst)
            dlo = xa_reg_lo(dst)
            if al_truthy(xa_u32_fits(imm)):
                opb = al_wrap((184 + dlo))
                if al_num_eq(hi, 1):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 6)), gtbl, ltbl, brflags, cons((432345564227567681 | (al_wrap((opb << 8)) | al_wrap((imm << 16)))), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970189639680 | (opb | al_wrap((imm << 8)))), acc))
            else:
                rex = xa_rex_b(hi)
                if al_truthy(xa_i32_fits(imm)):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons(
                        (504403158265546496 | (rex | (al_wrap((xa_modrm(3, 0, dlo) << 16)) | al_wrap(((imm & 4294967295) << 24))))),
                        acc
                    ))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 10)), gtbl, ltbl, brflags, xa_push_u64_raw(imm, cons(xa_pk2(rex, al_wrap((184 + dlo))), acc)))
        elif al_equal(__xar_case_k, 5):
            t1 = tail(ins)
            cc = head(t1)
            lbl = head(tail(t1))
            issh = (head(brflags) if pairp(brflags) else None)
            nbr = (tail(brflags) if pairp(brflags) else None)
            if al_truthy(issh):
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, nbr, xa_enc_jccs_raw(cc, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 6)), gtbl, ltbl, nbr, xa_stream_enc_jcc(cc, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 6):
            t1 = tail(ins)
            cc = head(t1)
            lbl = head(tail(t1))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, xa_enc_jccs_raw(cc, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 7):
            lbl = head(tail(ins))
            issh = (head(brflags) if pairp(brflags) else None)
            nbr = (tail(brflags) if pairp(brflags) else None)
            if al_truthy(issh):
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, nbr, xa_enc_jmps_raw_to(lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, nbr, xa_stream_enc_rel5(233, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 8):
            lbl = head(tail(ins))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, xa_enc_jmps_raw_to(lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 9):
            lbl = head(tail(ins))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, xa_stream_enc_rel5(232, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            t1 = tail(ins)
            dst = head(t1)
            imm = head(tail(t1))
            rex = xa_rex_b(xa_reg_hi(dst))
            mrm = xa_modrm(3, xa_alu_ri_ext(op), xa_reg_lo(dst))
            if ((imm >= -128) and (imm <= 127)):
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151745280 | (rex | (al_wrap((mrm << 16)) | al_wrap(((imm & 255) << 24))))), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons(
                    (504403158265528576 | (rex | (al_wrap((mrm << 16)) | al_wrap(((xa_chk_i32(imm, "alu-ri") & 4294967295) << 24))))),
                    acc
                ))
        elif al_equal(__xar_case_k, 13):
            t1 = tail(ins)
            dst = head(t1)
            imm = head(tail(t1))
            if ((imm >= 0) and (imm <= 127)):
                if al_num_eq(dst, 0):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons(xa_pk2(168, imm), acc))
                elif (dst <= 3):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113784054 | (al_wrap((xa_modrm(3, 0, dst) << 8)) | al_wrap((imm << 16)))), acc))
                elif (dst <= 7):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151774784 | (al_wrap((xa_modrm(3, 0, dst) << 16)) | al_wrap((imm << 24)))), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons(
                        (288230376151774785 | (al_wrap((xa_modrm(3, 0, xa_reg_lo(dst)) << 16)) | al_wrap((imm << 24)))),
                        acc
                    ))
            else:
                rex = xa_rex_b(xa_reg_hi(dst))
                mrm = xa_modrm(3, 0, xa_reg_lo(dst))
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, cons(
                    (504403158265558784 | (rex | (al_wrap((mrm << 16)) | al_wrap(((xa_chk_i32(imm, "test-ri") & 4294967295) << 24))))),
                    acc
                ))
        elif al_equal(__xar_case_k, 15):
            t1 = tail(ins)
            r = head(t1)
            lbl = head(tail(t1))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, xa_stream_enc_ripop(141, r, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 16):
            t1 = tail(ins)
            r = head(t1)
            lbl = head(tail(t1))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, xa_stream_enc_ripop(139, r, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 17):
            t1 = tail(ins)
            lbl = head(t1)
            r = head(tail(t1))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 7)), gtbl, ltbl, brflags, xa_stream_enc_ripop(137, r, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 18):
            r = head(tail(ins))
            hi = xa_reg_hi(r)
            opb = al_wrap((80 + xa_reg_lo(r)))
            if al_num_eq(hi, 1):
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons((144115188075855937 | al_wrap((opb << 8))), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons((72057594037927936 | opb), acc))
        elif al_equal(__xar_case_k, 19):
            r = head(tail(ins))
            hi = xa_reg_hi(r)
            opb = al_wrap((88 + xa_reg_lo(r)))
            if al_num_eq(hi, 1):
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons((144115188075855937 | al_wrap((opb << 8))), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons((72057594037927936 | opb), acc))
        elif al_equal(__xar_case_k, 21):
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(72057594037928131, acc))
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
            fields = tail(ins)
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons(xa_enc_rr_word(xa_alu_rr_opcode(op), head(fields), head(tail(fields))), acc))
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
            t1 = tail(ins)
            dst = head(t1)
            cnt = head(tail(t1))
            ext = (lambda __xar_k: (4 if al_equal(__xar_k, 34) else (5 if al_equal(__xar_k, 35) else 7)))(op)
            rex = xa_rex_b(xa_reg_hi(dst))
            mrm = xa_modrm(3, ext, xa_reg_lo(dst))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151761152 | (rex | (al_wrap((mrm << 16)) | al_wrap(((cnt & 255) << 24))))), acc))
        elif al_equal(__xar_case_k, 37):
            t1 = tail(ins)
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, xa_enc_imulrr_raw(head(t1), head(tail(t1)), acc))
        else:
            sz = xa_inst_size(ins, va)
            nacc = xa_stream_fn_enc_inst(ins, va, gtbl, ltbl, acc)
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + sz)), gtbl, ltbl, brflags, nacc)

# Fallback pass-2 loop for rare unaligned `vbase` values where `align8`/`align16` padding depends on `pos` rather than `vbase + pos`.
def xa_stream_fn_pass2_unaligned(insts, pos, vbase, gtbl, ltbl, brflags, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        rest = tail(insts)
        op = head(ins)
        va = al_wrap((vbase + pos))
        __xar_case_k = op
        if al_equal(__xar_case_k, 5):
            t1 = tail(ins)
            cc = head(t1)
            lbl = head(tail(t1))
            issh = (head(brflags) if pairp(brflags) else None)
            nbr = (tail(brflags) if pairp(brflags) else None)
            if al_truthy(issh):
                return xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 2)), vbase, gtbl, ltbl, nbr, xa_enc_jccs_raw(cc, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
            else:
                return xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 6)), vbase, gtbl, ltbl, nbr, xa_stream_enc_jcc(cc, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        elif al_equal(__xar_case_k, 7):
            lbl = head(tail(ins))
            issh = (head(brflags) if pairp(brflags) else None)
            nbr = (tail(brflags) if pairp(brflags) else None)
            if al_truthy(issh):
                return xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 2)), vbase, gtbl, ltbl, nbr, xa_enc_jmps_raw_to(lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
            else:
                return xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + 5)), vbase, gtbl, ltbl, nbr, xa_stream_enc_rel5(233, lbl, va, (ltbl if numberp(lbl) else gtbl), acc))
        else:
            sz = xa_inst_size(ins, pos)
            nacc = xa_stream_fn_enc_inst(ins, va, gtbl, ltbl, acc)
            return xa_stream_fn_pass2_unaligned(rest, al_wrap((pos + sz)), vbase, gtbl, ltbl, brflags, nacc)

# Dispatch pass-2 encoding for one function to the 6-register aligned fast path or the unaligned fallback.
def xa_stream_fn_pass2(insts, pos, vbase, gtbl, ltbl, brflags, acc):
    if al_num_eq((vbase & 15), 0):
        return xa_stream_fn_pass2_loop(insts, al_wrap((vbase + pos)), gtbl, ltbl, brflags, acc)
    else:
        return xa_stream_fn_pass2_unaligned(insts, pos, vbase, gtbl, ltbl, brflags, acc)

# Per-function streaming assembler: runs pass-1 sizing (normalizing symbolic IR on demand), applies fast-path
# or relaxed label layout, and encodes pass-2 bytes.
def xa_stream_add_fn_ir_norm(ninsts, pos, vbase, gtbl, acc):
    p1 = xa_stream_pass1_align_fn(ninsts, pos, 0, None, 0)
    if (p1 is None):
        return xa_stream_add_fn_ir_norm(xa_norm_insts_loop(ninsts, None), pos, vbase, gtbl, acc)
    else:
        endpos = nth(0, p1)
        tailrun = nth(1, p1)
        evts = nth(2, p1)
        nlbls = nth(3, p1)
        hasbr = nth(4, p1)
        if al_num_eq(nlbls, 0):
            return [endpos, gtbl, xa_stream_fn_pass2(ninsts, pos, vbase, gtbl, None, None, acc)]
        elif (hasbr is None):
            fevts = reverse(evts)
            usemap = al_bool((nlbls > 8))
            tp = xa_apply_evts_nobr(fevts, vbase, usemap, gtbl, ({} if al_truthy(usemap) else None))
            gtbl1 = head(tp)
            ltbl1 = tail(tp)
            nacc = xa_stream_fn_pass2(ninsts, pos, vbase, gtbl1, ltbl1, None, acc)
            return [endpos, gtbl1, nacc]
        else:
            fevts = reverse(evts)
            usemap = al_bool((nlbls > 8))
            tbla = (xa_build_tbla_map(fevts, {}) if al_truthy(usemap) else xa_build_tbla_alist(fevts, None))
            rel = xa_relax_fn_events(fevts, pos, vbase, tbla, usemap, gtbl, ({} if al_truthy(usemap) else None), None)
            newpos = al_wrap((head(rel) + tailrun))
            gtbl1 = nth(1, rel)
            ltbl1 = nth(2, rel)
            brflags = nth(3, rel)
            nacc = xa_stream_fn_pass2(ninsts, pos, vbase, gtbl1, ltbl1, brflags, acc)
            return [newpos, gtbl1, nacc]

# Relax and stream-encode one function's IR without polluting the global label table with numeric local labels.
def xa_stream_add_fn_ir(insts, vbase, sst):
    return xa_stream_add_fn_ir_norm(insts, head(sst), vbase, nth(1, sst), nth(2, sst))

# Resolves reversed XAO chunk relocations against the final label table into an `i64-vec` of
# `(fwd-idx, packed-rel32)` patches, failing on unknown labels or `i32` overflow.
def xa_stream_resolve_rels_rev(rrels, last, cvbase, tbl, acc):
    if (rrels is None):
        return list(acc)
    else:
        rent = head(rrels)
        fwd_idx = al_wrap((last - head(rent)))
        el = tail(rent)
        lbl = head(el)
        dst = tbl.get(lbl)
        if (dst is None):
            raise RuntimeError(("Unknown x86 label: " + xa_gas_lbl(lbl)))
        else:
            nxt = al_wrap((cvbase + tail(el)))
            rel = al_wrap((dst - nxt))
            if ((rel >= -2147483648) and (rel <= 2147483647)):
                pk = (288230376151711744 | (rel & 4294967295))
                return xa_stream_resolve_rels_rev(tail(rrels), last, cvbase, tbl, cons(fwd_idx, cons(pk, acc)))
            else:
                raise RuntimeError(("32-bit immediate/disp/rel out of range: " + xa_gas_lbl(lbl)))

# Resolve deferred relocations for a pre-assembled XAO cache chunk into an i64-vec of (idx, packed-rel32) patches.
def xa_stream_resolve_rels(rels, last, cvbase, tbl, acc):
    if (rels is None):
        return list(None)
    elif (tbl is None):
        raise RuntimeError(("Unknown x86 label: " + xa_gas_lbl(head(tail(head(rels))))))
    else:
        return xa_stream_resolve_rels_rev(reverse(rels), last, cvbase, tbl, None)

# Produce a patched (pvec rvec) pair for an XAO cached code chunk against the final global label map.
def xa_stream_resolve_chunk(el, tbl):
    pvec = al_at(el, 0)
    plen = al_at(el, 1)
    rels = al_at(el, 2)
    cvbase = al_at(el, 3)
    rvec = xa_stream_resolve_rels(rels, al_wrap((plen - 1)), cvbase, tbl, None)
    return [pvec, rvec]

# Resolve one deferred streaming (label . next-vaddr) pair into a packed 4-byte rel32 chunk.
def xa_stream_resolve_ref(el, rem, tbl, out):
    lbl = head(el)
    dst = xa_lookup_label(lbl, tbl)
    nxt = tail(el)
    rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl)
    pk = xa_pk_u32(rel)
    return xa_stream_resolve_loop(rem, tbl, cons(pk, out))

# Worker resolving one `(el . tbl)` chunk-relocation task in parallel. It returns only the patch `i64-vec`: the code
# `pvec` stays in the parent heap (the parent pairs them), so the worker result transfer never copies chunk code.
def xa_stream_resolve_chunk_task(task):
    el = head(task)
    return xa_stream_resolve_rels(al_at(el, 2), al_wrap((al_at(el, 1) - 1)), al_at(el, 3), tail(task), None)

# Collect all deferred XAO/parallel chunk vectors from `revacc` into a reverse task list for parallel resolution.
def xa_stream_collect_vec_tasks(revacc, tbl, cnt, acc):
    if (revacc is None):
        return cons(cnt, acc)
    else:
        el = head(revacc)
        if vecp(el):
            return xa_stream_collect_vec_tasks(tail(revacc), tbl, al_wrap((cnt + 1)), cons(cons(el, tbl), acc))
        else:
            return xa_stream_collect_vec_tasks(tail(revacc), tbl, cnt, acc)

# Convert a list of tasks into a vector for `pmap-vec`.
def xa_stream_tasks_to_vec(xs):
    if (xs is None):
        return []
    else:
        return vec(*xs)

# Reverse the streaming chunk accumulator while pairing each chunk's code with its pre-resolved patch vector and
# patching scalar rel32 refs.
def xa_stream_resolve_par_loop(revacc, tbl, res_vec, vidx, out):
    if (revacc is None):
        return out
    else:
        el = head(revacc)
        if pairp(el):
            lbl = head(el)
            dst = xa_lookup_label(lbl, tbl)
            nxt = tail(el)
            rel = xa_chk_i32_lbl(al_wrap((dst - nxt)), lbl)
            pk = xa_pk_u32(rel)
            return xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, vidx, cons(pk, out))
        elif vecp(el):
            return xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, al_wrap((vidx + 1)), cons([al_at(el, 0), al_at(res_vec, vidx)], out))
        else:
            return xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, vidx, cons(el, out))

# Resolve code chunks into the existing forward data tail, parallelizing when at least four vectors exist.
def xa_stream_resolve_all(revacc, tbl, out):
    vc = xa_stream_collect_vec_tasks(revacc, tbl, 0, None)
    cnt = head(vc)
    if (cnt >= 4):
        tasks = xa_stream_tasks_to_vec(reverse(tail(vc)))
        res_vec = pmap_vec(xa_stream_resolve_chunk_task, tasks)
        return xa_stream_resolve_par_loop(revacc, tbl, res_vec, 0, out)
    else:
        return xa_stream_resolve_loop(revacc, tbl, out)

# Reverse the streaming chunk accumulator while patching every deferred relocation and XAO chunk vector.
def xa_stream_resolve_loop(revacc, tbl, out):
    if (revacc is None):
        return out
    else:
        el = head(revacc)
        if pairp(el):
            return xa_stream_resolve_ref(el, tail(revacc), tbl, out)
        elif vecp(el):
            return xa_stream_resolve_loop(tail(revacc), tbl, cons(xa_stream_resolve_chunk(el, tbl), out))
        else:
            return xa_stream_resolve_loop(tail(revacc), tbl, cons(el, out))

# Only standalone runtime buffers may move. Other zero runs can be string padding, parts of
# initialized records, or members of a range traversed through start/end labels.
# local
def xa_rt_bss_buffer_p(lbl):
    return (
        al_equal(lbl, "rt_actor_buckets") or
        (
            al_equal(lbl, "rt_pool_l0_inline_job") or
            (
                al_equal(lbl, "rt_pool_l1_inline_job") or
                (
                    al_equal(lbl, "rt_peer_buckets") or
                    (
                        al_equal(lbl, "rt_conn_pend") or
                        (
                            al_equal(lbl, "rt_hs_slots") or
                            (
                                al_equal(lbl, "rt_unix_fd_tab") or
                                (
                                    al_equal(lbl, "rt_shm_tab") or
                                    (
                                        al_equal(lbl, "rt_proc_tab") or
                                        (al_equal(lbl, "rt_pal_futex_table") or al_equal(lbl, "rt_lib_init_errbuf"))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Recognize an optional alignment before the next object in either target's data IR.
# local
def xa_rt_bss_next_label_p(forms, label_op):
    op = caar(forms)
    return (
        al_bool((forms is None)) or
        (
            al_eq(op, label_op) or
            (
                (al_eq(op, 50) or (al_eq(op, 51) or (al_eq(op, sym("align8")) or al_eq(op, sym("align16"))))) and
                al_eq(head(head(tail(forms))), label_op)
            )
        )
    )

# Collect NOBITS offsets without encoding zero bytes. Only remove whole aligned-size runs,
# so every remaining directive sees the same offset modulo the strongest data alignment (16).
# local
def xa_rt_bss_split_loop(forms, label_op, zero_op, acc, size, labels):
    if (forms is None):
        return cons(reverse(acc), cons(size, reverse(labels)))
    else:
        f = head(forms)
        rem = tail(forms)
        z = head(rem)
        n = (nth(1, z) if (al_eq(head(f), label_op) and al_eq(head(z), zero_op)) else 0)
        if ((n > 0) and
            al_num_eq((n & 15), 0) and
            al_truthy(xa_rt_bss_buffer_p(nth(1, f))) and
            (not al_eq(caar(acc), label_op)) and
            al_truthy(xa_rt_bss_next_label_p(tail(rem), label_op))):
            return xa_rt_bss_split_loop(tail(rem), label_op, zero_op, acc, al_wrap((size + n)), cons(cons(nth(1, f), size), labels))
        else:
            return xa_rt_bss_split_loop(rem, label_op, zero_op, cons(f, acc), size, labels)

# Partition the runtime data IR before layout, returning (file-forms bss-size . bss-label-offsets).
def xa_rt_bss_split(forms, label_op, zero_op):
    return xa_rt_bss_split_loop(forms, label_op, zero_op, None, 0, None)

# Bind the relocated zero-buffer labels in a static address table or an object offset map.
def xa_rt_bss_bind_labels(labels, base, tbl):
    if (labels is None):
        return tbl
    else:
        lbl_off = head(labels)
        return xa_rt_bss_bind_labels(tail(labels), base, xa_lbl_put(head(lbl_off), al_wrap((base + tail(lbl_off))), tbl))

# Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
# `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
def xa_stream_finish_elf_opts(sst, rtdata, udata, bsssize, note_desc):
    vbase = 4194304
    codeend = head(sst)
    tbl1 = nth(1, sst)
    codeacc = nth(2, sst)
    dataoff = xa_page_align(codeend)
    datavaddr = (vbase + dataoff)
    rt_split = xa_rt_bss_split(rtdata, 0, 49)
    prd = xa_pass1_data(head(rt_split), 0, datavaddr, tbl1)
    rtnorm = head(prd)
    rtdsz = head(tail(prd))
    pud = xa_pass1_data(udata, rtdsz, datavaddr, tail(tail(prd)))
    unorm = head(pud)
    datasz = head(tail(pud))
    tbl2 = tail(tail(pud))
    bssbase = al_wrap((datasz + xa_align8_pad(datasz)))
    bssend = al_wrap((bssbase + bsssize))
    rt_bss_size = head(tail(rt_split))
    rt_bss_base = (bssend if al_num_eq(rt_bss_size, 0) else al_wrap((bssend + xa_align16_pad(bssend))))
    tbl3 = xa_rt_bss_bind_labels(tail(tail(rt_split)), al_wrap((datavaddr + rt_bss_base)), xa_lbl_put("xa_bss_base", al_wrap((datavaddr + bssbase)), tbl2))
    entry = xa_lookup_label("_start", tbl3)
    dmemsz = al_wrap((rt_bss_base + rt_bss_size))
    padlen = (dataoff - codeend)
    r5a = xa_pass2_raw_loop(rtnorm, 0, datavaddr, tbl3, None)
    r5 = xa_pass2_raw_loop(unorm, rtdsz, datavaddr, tbl3, r5a)
    datachunks = reverse(r5)
    bodychunks = xa_stream_resolve_all(codeacc, tbl3, xa_push_zeros_raw(padlen, datachunks))
    note_p = al_bool((not (note_desc is None)))
    h0 = xa_push_elf_ehdr_phnum_raw(entry, (3 if al_truthy(note_p) else 2), None)
    h1 = xa_push_elf_phdr_raw(5, 0, vbase, codeend, codeend, h0)
    h2 = xa_push_elf_phdr_raw(6, dataoff, datavaddr, datasz, dmemsz, h1)
    h3 = (xa_push_air_jit_note_raw(vbase, note_desc, h2) if al_truthy(note_p) else h2)
    chunks = xa_rev_prepend(h3, bodychunks)
    totbytes = (dataoff + datasz)
    return cons(totbytes, chunks)

# Finalize a streaming W^X JIT session with page-aligned user data, relocation patching, and export addresses.
def xa_stream_finish_jit(sst, udata, jitvbase):
    codeend = head(sst)
    tbl1 = nth(1, sst)
    codeacc = nth(2, sst)
    dnorm = xa_norm_insts(udata)
    dataoff = xa_page_align(codeend)
    datavaddr = (jitvbase + dataoff)
    p1d = xa_pass1_loop(dnorm, 0, datavaddr, tbl1)
    datasz = head(p1d)
    tbl2 = tail(p1d)
    initaddr = xa_lookup_label("xa_init_program", tbl2)
    expaddr = xa_lookup_label("xa_exports_table", tbl2)
    gsaddr = xa_lookup_label("xa_user_globals_start", tbl2)
    geaddr = xa_lookup_label("xa_user_globals_end", tbl2)
    padlen = (dataoff - codeend)
    r2 = xa_push_zeros_raw(padlen, codeacc)
    r3 = xa_pass2_raw_loop(dnorm, 0, datavaddr, tbl2, r2)
    chunks = xa_stream_resolve_loop(r3, tbl2, None)
    totbytes = (dataoff + datasz)
    return [totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks]

# Decode cnt packed little-endian bytes from a fixnum chunk into lowercase hex text.
def xa_pk_hex_loop(val: int, cnt: int, acc: XaIrStrList) -> str:
    if (cnt <= 0):
        return xa_join_rev(acc)
    else:
        b = (val & 255)
        nxt = (val >> 8)
        return xa_pk_hex_loop(nxt, al_wrap((cnt - 1)), cons(xa_hex_byte(b), acc))

# Hex-render an XAO i64-vec chunk while splicing patched relocation words from rvec in index order.
def xa_pvec_chunk_hex_loop(pvec: list[int], plen: int, rvec: list[int], rlen: int, pi: int, ri: int, acc: XaIrStrList) -> str:
    if (pi >= plen):
        return xa_join_rev(acc)
    else:
        has_rel = (al_bool((ri < rlen)) and al_bool(al_num_eq(pi, al_vec_ref(rvec, ri))))
        v = (al_vec_ref(rvec, al_wrap((ri + 1))) if al_truthy(has_rel) else al_vec_ref(pvec, pi))
        nri = (al_wrap((ri + 2)) if al_truthy(has_rel) else ri)
        h = (xa_hex_zeros_loop((0 - v), None) if (v < 0) else xa_pk_hex_loop(v, (v >> 56), None))
        return xa_pvec_chunk_hex_loop(pvec, plen, rvec, rlen, al_wrap((pi + 1)), nri, cons(h, acc))

# Convert any emitted chunk form (string, XAO patch vector, negative zero-run, or packed fixnum) to hex.
def xa_chunk_to_hex(ch) -> str:
    if stringp(ch):
        return xa_hex_ascii(ch)
    elif vecp(ch):
        pvec = al_at(ch, 0)
        rvec = al_at(ch, 1)
        return xa_pvec_chunk_hex_loop(pvec, al_len(pvec), rvec, al_len(rvec), 0, 0, None)
    elif (ch < 0):
        return xa_hex_zeros_loop((0 - ch), None)
    else:
        cnt = (ch >> 56)
        return xa_pk_hex_loop(ch, cnt, None)

# Tail-recursively convert an entire packed ELF chunk list into one hex string.
def xa_chunks_to_hex_loop(xs: list[Any], acc: XaIrStrList) -> str:
    if (xs is None):
        return xa_join_rev(acc)
    else:
        return xa_chunks_to_hex_loop(tail(xs), cons(xa_chunk_to_hex(head(xs)), acc))

# Unpack cnt little-endian bytes from a packed fixnum chunk onto reversed byte list acc.
def xa_obj_unpack_pk(val, cnt, acc):
    if (cnt <= 0):
        return acc
    else:
        return xa_obj_unpack_pk((val >> 8), al_wrap((cnt - 1)), cons((val & 255), acc))

# Push n zero bytes onto reversed byte list acc.
def xa_obj_unpack_zeros(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_obj_unpack_zeros(al_wrap((n - 1)), cons(0, acc))

# Push raw bytes of string s[i..lim) onto reversed byte list acc.
def xa_obj_unpack_str(s, i, lim, acc):
    if (i >= lim):
        return acc
    else:
        return xa_obj_unpack_str(s, al_wrap((i + 1)), lim, cons(al_at(s, i), acc))

# Convert a forward-ordered list of packed IR byte chunks into a forward byte list (0..255).
def xa_obj_unpack_chunks_loop(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ch = head(xs)
        return xa_obj_unpack_chunks_loop(tail(xs), (xa_obj_unpack_str(ch, 0, al_len(ch), acc) if stringp(ch) else (xa_obj_unpack_zeros((0 - ch), acc) if (ch < 0) else xa_obj_unpack_pk(ch, (ch >> 56), acc))))

# Grow zero padding geometrically so a large .zero form never allocates one cell per byte.
# local
def xa_obj_zero_str_loop(n, zeros):
    sz = al_len(zeros)
    left = al_wrap((n - sz))
    if al_num_eq(left, 0):
        return zeros
    elif (left < 0):
        return al_sub(zeros, 0, n)
    elif (left < sz):
        return (zeros + al_sub(zeros, 0, left))
    else:
        return xa_obj_zero_str_loop(n, (zeros + zeros))

# Decode one raw-encoder chunk without exploding its packed bytes into individual cells.
# local
def xa_obj_chunk_str(ch):
    if stringp(ch):
        return ch
    elif (ch < 0):
        return xa_obj_zero_str_loop(al_wrap((0 - ch)), bytes_u64(0))
    else:
        n = (ch >> 56)
        __xar_case_k = n
        if al_equal(__xar_case_k, 1):
            return bytes_byte((ch & 255))
        elif al_equal(__xar_case_k, 4):
            return bytes_u32((ch & 4294967295))
        else:
            return al_sub(bytes_u64(ch), 0, n)

# Read newest chunks first: prepending reverses each block and orders the finished blocks without another list copy.
# local
def xa_obj_chunks_str_loop(xs, blk, nblk, done):
    if (xs is None):
        return bytes_concat((done if (blk is None) else cons(bytes_concat(blk), done)))
    elif (nblk >= 1024):
        return xa_obj_chunks_str_loop(xs, None, 0, cons(bytes_concat(blk), done))
    else:
        return xa_obj_chunks_str_loop(tail(xs), cons(xa_obj_chunk_str(head(xs)), blk), al_wrap((nblk + 1)), done)

# Make a flat binary section from the encoders' reversed packed chunks using Stage-0 byte primitives.
def xa_obj_chunks_str(xs):
    return xa_obj_chunks_str_loop(xs, None, 0, None)

# Return true when label string starts with '.' (compiler-internal basic-block label).
def xa_obj_dot_lbl_p(s):
    return (stringp(s) and (al_bool((al_len(s) > 0)) and al_bool(al_num_eq(al_at(s, 0), 46))))

# Pass 1 for relocatable .text/.data: compute section size, label map (name -> off), and ordered (name . off) list;
# a label defined twice is a hard error (it would silently alias two symbols, e.g. an export and a trampoline).
def xa_obj_x64_pass1(insts, pos, lmap, rev_ord):
    if (insts is None):
        return [pos, lmap, reverse(rev_ord)]
    else:
        ins = head(insts)
        op = head(ins)
        if al_num_eq(op, 0):
            lbl = nth(1, ins)
            if (lbl in lmap):
                raise RuntimeError(("xa-emit-x64-obj-bundle: duplicate label definition: " + str(lbl)))
            else:
                return xa_obj_x64_pass1(tail(insts), pos, map_put(lmap, lbl, pos), cons(cons(lbl, pos), rev_ord))
        else:
            return xa_obj_x64_pass1(tail(insts), al_wrap((pos + xa_inst_size(ins, pos))), lmap, rev_ord)

# Find the next non-dot label offset in ordered (name . off) pairs, or sec-end if none.
def xa_obj_x64_next_nondot_off(ord, sec_end):
    if (ord is None):
        return sec_end
    elif ((not stringp(head(head(ord)))) or al_truthy(xa_obj_dot_lbl_p(head(head(ord))))):
        return xa_obj_x64_next_nondot_off(tail(ord), sec_end)
    else:
        return tail(head(ord))

# Convert ordered (name . off) pairs into local symbol definitions with accurate function/object st_size.
def xa_obj_x64_mk_sec_syms(ord, sec, sec_end, kind, acc):
    if (ord is None):
        return reverse(acc)
    else:
        cur = head(ord)
        nm = head(cur)
        off = tail(cur)
        if (not stringp(nm)):
            return xa_obj_x64_mk_sec_syms(tail(ord), sec, sec_end, kind, acc)
        else:
            sz = (0 if al_truthy(xa_obj_dot_lbl_p(nm)) else (al_wrap((xa_obj_x64_next_nondot_off(tail(ord), sec_end) - off)) if al_eq(kind, sym("func")) else (al_wrap((tail(head(tail(ord))) - off)) if pairp(tail(ord)) else al_wrap((sec_end - off)))))
            return xa_obj_x64_mk_sec_syms(tail(ord), sec, sec_end, kind, cons([nm, sec, off, (0 if (sz < 0) else sz), kind], acc))

# Look up which section symbol (text, data, bss, or ext) owns lbl, failing closed if undefined.
def xa_obj_x64_classify_lbl(lbl, text_m, data_m, bss_m, ext_m):
    if (lbl in text_m):
        return sym("text")
    elif (lbl in data_m):
        return sym("data")
    elif (lbl in bss_m):
        return sym("bss")
    elif (lbl in ext_m):
        return sym("ext")
    else:
        raise RuntimeError(("xa-emit-x64-obj-bundle: undefined symbol reference: " + lbl))

# Pass 2 for relocatable .text: resolve intra-.text branches and RIP refs to gensym labels directly, record cross-section
# RIP and external PLT32 relocs.
def xa_obj_x64_pass2_code(insts, pos, text_m, data_m, bss_m, ext_m, bytes_acc, rels_acc):
    if (insts is None):
        return cons(bytes_acc, reverse(rels_acc))
    else:
        ins = head(insts)
        op = head(ins)
        sz = xa_inst_size(ins, pos)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_obj_x64_pass2_code(tail(insts), pos, text_m, data_m, bss_m, ext_m, bytes_acc, rels_acc)
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 9):
            lbl = nth(1, ins)
            if (lbl in text_m):
                return xa_obj_x64_pass2_code(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, xa_enc_rel5_dst((232 if al_num_eq(op, 9) else 233), lbl, text_m.get(lbl), pos, bytes_acc), rels_acc)
            elif (lbl in ext_m):
                return xa_obj_x64_pass2_code(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, cons(xa_pk1_u32((232 if al_num_eq(op, 9) else 233), 0), bytes_acc), cons([al_wrap((pos + 1)), sym("x64-plt32"), sym("ext"), lbl, 0, al_wrap((pos + 5))], rels_acc))
            else:
                raise RuntimeError(("xa-emit-x64-obj-bundle: undefined call/jmp target: " + lbl))
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 8):
            lbl = (nth(1, ins) if al_num_eq(op, 8) else nth(2, ins))
            dst = text_m.get(lbl)
            if (dst is None):
                raise RuntimeError(("xa-emit-x64-obj-bundle: undefined intra-text branch target: " + lbl))
            else:
                nb = (lambda __xar_k: (xa_enc_jcc_dst(nth(1, ins), lbl, dst, pos, bytes_acc) if al_equal(__xar_k, 5) else (xa_enc_jccs_raw(nth(1, ins), lbl, pos, text_m, bytes_acc) if al_equal(__xar_k, 6) else xa_enc_jmps_raw_to(lbl, pos, text_m, bytes_acc))))(op)
                return xa_obj_x64_pass2_code(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, nb, rels_acc)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17):
            lbl = (nth(1, ins) if al_num_eq(op, 17) else nth(2, ins))
            r = (nth(2, ins) if al_num_eq(op, 17) else nth(1, ins))
            opc = (lambda __xar_k: (141 if al_equal(__xar_k, 15) else (139 if al_equal(__xar_k, 16) else 137)))(op)
            skind = xa_obj_x64_classify_lbl(lbl, text_m, data_m, bss_m, ext_m)
            local_p = (al_eq(skind, sym("text")) and al_bool((not stringp(lbl))))
            disp = (al_wrap((text_m.get(lbl) - al_wrap((pos + 7)))) if al_truthy(local_p) else 0)
            nb = cons(xa_pk3_u32(xa_rex_w1(xa_reg_hi(r), 0), opc, xa_modrm(0, xa_reg_lo(r), 5), disp), bytes_acc)
            nr = (
                rels_acc
                if al_truthy(local_p)
                else cons([al_wrap((pos + 3)), sym("x64-pc32"), skind, lbl, 0, al_wrap((pos + 7))], rels_acc)
            )
            return xa_obj_x64_pass2_code(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, nb, nr)
        elif al_equal(__xar_case_k, 47):
            raise RuntimeError(("xa-emit-x64-obj-bundle: quad-label (op 47) is not permitted in .text: " + str(nth(1, ins))))
        else:
            return xa_obj_x64_pass2_code(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, xa_enc_inst_raw(ins, pos, text_m, bytes_acc), rels_acc)

# Pass 2 for relocatable .data: emit raw data bytes and record 64-bit relocations for quad-label entries.
def xa_obj_x64_pass2_data(insts, pos, text_m, data_m, bss_m, ext_m, bytes_acc, rels_acc):
    if (insts is None):
        return cons(bytes_acc, reverse(rels_acc))
    else:
        ins = head(insts)
        op = head(ins)
        sz = xa_inst_size(ins, pos)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_obj_x64_pass2_data(tail(insts), pos, text_m, data_m, bss_m, ext_m, bytes_acc, rels_acc)
        elif al_equal(__xar_case_k, 46):
            return xa_obj_x64_pass2_data(tail(insts), al_wrap((pos + 8)), text_m, data_m, bss_m, ext_m, xa_push_data_u64_raw(nth(1, ins), bytes_acc), rels_acc)
        elif al_equal(__xar_case_k, 47):
            lbl = nth(1, ins)
            skind = xa_obj_x64_classify_lbl(lbl, text_m, data_m, bss_m, ext_m)
            return xa_obj_x64_pass2_data(tail(insts), al_wrap((pos + 8)), text_m, data_m, bss_m, ext_m, xa_push_zeros_raw(8, bytes_acc), cons([pos, skind, lbl, 0], rels_acc))
        elif al_equal(__xar_case_k, 48):
            s = nth(1, ins)
            return xa_obj_x64_pass2_data(tail(insts), al_wrap((pos + al_len(s))), text_m, data_m, bss_m, ext_m, xa_push_ascii_raw(s, bytes_acc), rels_acc)
        elif al_equal(__xar_case_k, 49):
            n = nth(1, ins)
            return xa_obj_x64_pass2_data(tail(insts), al_wrap((pos + n)), text_m, data_m, bss_m, ext_m, xa_push_zeros_raw(n, bytes_acc), rels_acc)
        elif al_equal(__xar_case_k, 50):
            pad = xa_align8_pad(pos)
            return xa_obj_x64_pass2_data(tail(insts), al_wrap((pos + pad)), text_m, data_m, bss_m, ext_m, xa_push_zeros_raw(pad, bytes_acc), rels_acc)
        elif al_equal(__xar_case_k, 51):
            pad = xa_align16_pad(pos)
            return xa_obj_x64_pass2_data(tail(insts), al_wrap((pos + pad)), text_m, data_m, bss_m, ext_m, xa_push_zeros_raw(pad, bytes_acc), rels_acc)
        else:
            raise RuntimeError(("xa-emit-x64-obj-bundle: unsupported .data opcode: " + str(op)))

# Build a lookup map from a list of string keys to t.
def xa_obj_x64_str_set(xs, m):
    if (xs is None):
        return m
    else:
        return xa_obj_x64_str_set(tail(xs), map_put(m, head(xs), True))

# Build a lookup map from an alist of (name . off) pairs and produce corresponding .bss local symbol records.
def xa_obj_x64_index_bss(pairs, m, syms):
    if (pairs is None):
        return cons(m, reverse(syms))
    else:
        p = head(pairs)
        nm = head(p)
        off = tail(p)
        return xa_obj_x64_index_bss(tail(pairs), map_put(m, nm, off), cons([nm, sym("bss"), off, 0, sym("obj")], syms))

# Build a name -> sym-record lookup map from local symbol definitions.
def xa_obj_x64_sym_map(syms, m):
    if (syms is None):
        return m
    else:
        return xa_obj_x64_sym_map(tail(syms), map_put(m, nth(0, head(syms)), head(syms)))

# Resolve global-defs entries (either symbol name strings or prebuilt 5-tuple records) against local-defs.
def xa_obj_x64_resolve_globals(gdefs, sym_m, acc):
    if (gdefs is None):
        return reverse(acc)
    else:
        g = head(gdefs)
        if pairp(g):
            return xa_obj_x64_resolve_globals(tail(gdefs), sym_m, cons(g, acc))
        else:
            hit = sym_m.get(g)
            if (hit is None):
                raise RuntimeError(("xa-emit-x64-obj-bundle: exported global symbol not defined: " + str(g)))
            else:
                return xa_obj_x64_resolve_globals(tail(gdefs), sym_m, cons(hit, acc))

# Look up an optional key in opts alist, returning default when absent.
def xa_obj_x64_opt_get(opts, key, defval):
    if (opts is None):
        return defval
    elif (pairp(head(opts)) and al_equal(head(head(opts)), key)):
        return tail(head(opts))
    else:
        return xa_obj_x64_opt_get(tail(opts), key, defval)

# Attach optional human-readable display names (6th tuple element) to local symbol definitions for .symtab profiling.
def xa_obj_x64_apply_sym_names(syms, name_m, acc):
    if (syms is None):
        return reverse(acc)
    else:
        s = head(syms)
        hit = (None if (name_m is None) else name_m.get(nth(0, s)))
        return xa_obj_x64_apply_sym_names(tail(syms), name_m, cons(([nth(0, s), nth(1, s), nth(2, s), nth(3, s), nth(4, s), hit] if stringp(hit) else s), acc))

# Keep raw list output for direct assembler callers without a target request; the CLI uses flat payloads.
# local
def xa_obj_x64_section_payload(chunks, flat_p):
    if al_truthy(flat_p):
        return xa_obj_chunks_str(chunks)
    else:
        return xa_obj_unpack_chunks_loop(reverse(chunks), None)

# Assemble x86-64 code/data IR, selecting the payload representation after encoding the packed chunks.
# local
def xa_emit_x64_obj_bundle_format(code_insts, data_insts, bss_size, global_defs, ext_syms, opts, flat_p):
    ncode = xa_norm_insts(code_insts)
    ndata = xa_norm_insts(data_insts)
    cp1 = xa_obj_x64_pass1(ncode, 0, {}, None)
    text_sz = nth(0, cp1)
    text_m = nth(1, cp1)
    text_ord = nth(2, cp1)
    dp1 = xa_obj_x64_pass1(ndata, 0, {}, None)
    data_sz = nth(0, dp1)
    data_m = nth(1, dp1)
    data_ord = nth(2, dp1)
    bss_pairs0 = xa_obj_x64_opt_get(opts, sym("bss-labels"), None)
    bss_pairs = (
        cons(cons("xa_bss_base", 0), bss_pairs0)
        if (assoc("xa_bss_base", bss_pairs0) is None)
        else bss_pairs0
    )
    bss_r = xa_obj_x64_index_bss(bss_pairs, {}, None)
    rt_bss_labels = xa_obj_x64_opt_get(opts, sym("rt-bss-labels"), None)
    bss_m = xa_rt_bss_bind_labels(rt_bss_labels, 0, head(bss_r))
    bss_syms = xa_append_fast(tail(bss_r), xa_obj_x64_mk_sec_syms(rt_bss_labels, sym("bss"), bss_size, sym("obj"), None))
    ext_m = xa_obj_x64_str_set(ext_syms, {})
    sym_names = xa_obj_x64_opt_get(opts, sym("sym-names"), None)
    text_syms0 = xa_obj_x64_mk_sec_syms(text_ord, sym("text"), text_sz, sym("func"), None)
    text_syms = (text_syms0 if (sym_names is None) else xa_obj_x64_apply_sym_names(text_syms0, sym_names, None))
    data_syms = xa_obj_x64_mk_sec_syms(data_ord, sym("data"), data_sz, sym("obj"), None)
    local_defs = append(text_syms, append(data_syms, bss_syms))
    sym_m = xa_obj_x64_sym_map(local_defs, {})
    gdefs_resolved = xa_obj_x64_resolve_globals(global_defs, sym_m, None)
    cp2 = xa_obj_x64_pass2_code(ncode, 0, text_m, data_m, bss_m, ext_m, None, None)
    text_bytes = xa_obj_x64_section_payload(head(cp2), flat_p)
    dp2 = xa_obj_x64_pass2_data(ndata, 0, text_m, data_m, bss_m, ext_m, None, None)
    data_bytes = xa_obj_x64_section_payload(head(dp2), flat_p)
    tmap = xa_obj_map_num_trelocs(tail(cp2), text_m, data_m, {}, None, None)
    dmap = xa_obj_map_num_drelocs(tail(dp2), text_m, data_m, nth(2, tmap), nth(1, tmap), None)
    trelocs = nth(0, tmap)
    drelocs = nth(0, dmap)
    local_defs_all = xa_append_fast(local_defs, reverse(nth(1, dmap)))
    lib_p = xa_obj_x64_opt_get(opts, sym("lib-p"), None)
    lib_pfx = xa_obj_x64_opt_get(opts, sym("lib-pfx"), "")
    return [
        "x86-64",
        "linux",
        "elf64",
        lib_p,
        lib_pfx,
        0,
        0,
        text_bytes,
        data_bytes,
        bss_size,
        trelocs,
        drelocs,
        local_defs_all,
        gdefs_resolved,
        ext_syms
    ]

# Preserve the byte-list bundle interface for direct, unoptioned assembler callers.
def xa_emit_x64_obj_bundle(code_insts, data_insts, bss_size, global_defs, ext_syms, opts):
    return xa_emit_x64_obj_bundle_format(code_insts, data_insts, bss_size, global_defs, ext_syms, opts, None)

# Encode 7-byte r15-pinned TC load/store (REX.W|B opc ModRM(10,r,7) disp32).
def xa_enc_r15op_raw(opc, r, off, acc):
    rex = xa_rex(1, xa_reg_hi(r), 0, 1)
    mrm = xa_modrm(2, xa_reg_lo(r), 7)
    d32 = xa_chk_i32(off, "tc-r15-offset")
    return cons(xa_pk3_u32(rex, opc, mrm, d32), acc)

# Encode 11-byte r15-pinned TC 64-bit immediate store (0x49 0xC7 0x87 off32 imm32).
def xa_enc_mov_r15i64_raw(off, imm, acc):
    o32 = xa_chk_i32(off, "tc-r15-imm-off")
    i32 = xa_chk_i32(imm, "tc-r15-imm-val")
    __th_1 = acc
    __th_2 = cons(xa_pk3_u32(73, 199, 135, o32), __th_1)
    return cons(xa_pk_u32(i32), __th_2)

# Return exact encoded byte length of an IR instruction, honoring tc-r15 sizing for ops 70/71/150 and Win64 probe op 180.
def xa_inst_size_opts(ins, pos, tc_r15_p):
    if al_truthy(tc_r15_p):
        op = head(ins)
        if (al_num_eq(op, 70) or al_num_eq(op, 71)):
            return 7
        elif al_num_eq(op, 150):
            return 11
        elif al_num_eq(op, 180):
            return 8
        else:
            return xa_inst_size(ins, pos)
    else:
        return xa_inst_size(ins, pos)

# Encode one x86-64 IR instruction honoring tc-r15 TC lowering and fail-closed target checks.
def xa_enc_inst_raw_opts(ins, vaddr, lbls, acc, tc_r15_p, win64_p):
    op = head(ins)
    if (al_truthy(win64_p) and al_num_eq(op, 53)):
        raise RuntimeError("xa-enc-inst-raw-opts: raw syscall instruction (op 53) is forbidden on Windows x64")
    elif (al_truthy(tc_r15_p) and (al_num_eq(op, 177) or al_num_eq(op, 178))):
        raise RuntimeError("xa-enc-inst-raw-opts: rdgsbase/wrgsbase (ops 177/178) are forbidden in tc-r15 mode")
    elif (al_truthy(tc_r15_p) and al_num_eq(op, 70)):
        return xa_enc_r15op_raw(139, nth(1, ins), nth(2, ins), acc)
    elif (al_truthy(tc_r15_p) and al_num_eq(op, 71)):
        return xa_enc_r15op_raw(137, nth(2, ins), nth(1, ins), acc)
    elif (al_truthy(tc_r15_p) and al_num_eq(op, 150)):
        return xa_enc_mov_r15i64_raw(nth(1, ins), nth(2, ins), acc)
    elif (al_truthy(win64_p) and al_num_eq(op, 180)):
        return cons(xa_pk_u32(xa_chk_i32(nth(1, ins), "win64-probe")), cons(xa_pk4(72, 133, 164, 36), acc))
    else:
        return xa_enc_inst_raw(ins, vaddr, lbls, acc)

# Pass 1 for relocatable .text/.data with optional tc-r15 instruction sizing (duplicate labels are a hard error).
def xa_obj_x64_pass1_opts(insts, pos, lmap, rev_ord, tc_r15_p):
    if (insts is None):
        return [pos, lmap, reverse(rev_ord)]
    else:
        ins = head(insts)
        op = head(ins)
        if al_num_eq(op, 0):
            lbl = nth(1, ins)
            if (lbl in lmap):
                raise RuntimeError(("xa-emit-x64-obj-bundle-opts: duplicate label definition: " + str(lbl)))
            else:
                return xa_obj_x64_pass1_opts(tail(insts), pos, map_put(lmap, lbl, pos), cons(cons(lbl, pos), rev_ord), tc_r15_p)
        else:
            return xa_obj_x64_pass1_opts(tail(insts), al_wrap((pos + xa_inst_size_opts(ins, pos, tc_r15_p))), lmap, rev_ord, tc_r15_p)

# Pass 2 for relocatable .text honoring tc-r15 encoding, Win64 page probes and fail-closed checks (RIP refs to gensym labels
# are resolved in place).
def xa_obj_x64_pass2_code_opts(insts, pos, text_m, data_m, bss_m, ext_m, bytes_acc, rels_acc, tc_r15_p, win64_p):
    if (insts is None):
        return cons(bytes_acc, reverse(rels_acc))
    else:
        ins = head(insts)
        op = head(ins)
        sz = xa_inst_size_opts(ins, pos, tc_r15_p)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            return xa_obj_x64_pass2_code_opts(tail(insts), pos, text_m, data_m, bss_m, ext_m, bytes_acc, rels_acc, tc_r15_p, win64_p)
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 9):
            lbl = nth(1, ins)
            if (lbl in text_m):
                return xa_obj_x64_pass2_code_opts(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, xa_enc_rel5_dst((232 if al_num_eq(op, 9) else 233), lbl, text_m.get(lbl), pos, bytes_acc), rels_acc, tc_r15_p, win64_p)
            elif (lbl in ext_m):
                return xa_obj_x64_pass2_code_opts(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, cons(xa_pk1_u32((232 if al_num_eq(op, 9) else 233), 0), bytes_acc), cons([al_wrap((pos + 1)), sym("x64-plt32"), sym("ext"), lbl, 0, al_wrap((pos + 5))], rels_acc), tc_r15_p, win64_p)
            else:
                raise RuntimeError(("xa-emit-x64-obj-bundle-opts: undefined call/jmp target: " + lbl))
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 8):
            lbl = (nth(1, ins) if al_num_eq(op, 8) else nth(2, ins))
            dst = text_m.get(lbl)
            if (dst is None):
                raise RuntimeError(("xa-emit-x64-obj-bundle-opts: undefined intra-text branch target: " + lbl))
            else:
                nb = (lambda __xar_k: (xa_enc_jcc_dst(nth(1, ins), lbl, dst, pos, bytes_acc) if al_equal(__xar_k, 5) else (xa_enc_jccs_raw(nth(1, ins), lbl, pos, text_m, bytes_acc) if al_equal(__xar_k, 6) else xa_enc_jmps_raw_to(lbl, pos, text_m, bytes_acc))))(op)
                return xa_obj_x64_pass2_code_opts(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, nb, rels_acc, tc_r15_p, win64_p)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17):
            lbl = (nth(1, ins) if al_num_eq(op, 17) else nth(2, ins))
            r = (nth(2, ins) if al_num_eq(op, 17) else nth(1, ins))
            opc = (lambda __xar_k: (141 if al_equal(__xar_k, 15) else (139 if al_equal(__xar_k, 16) else 137)))(op)
            skind = xa_obj_x64_classify_lbl(lbl, text_m, data_m, bss_m, ext_m)
            local_p = (al_eq(skind, sym("text")) and al_bool((not stringp(lbl))))
            disp = (al_wrap((text_m.get(lbl) - al_wrap((pos + 7)))) if al_truthy(local_p) else 0)
            nb = cons(xa_pk3_u32(xa_rex_w1(xa_reg_hi(r), 0), opc, xa_modrm(0, xa_reg_lo(r), 5), disp), bytes_acc)
            nr = (
                rels_acc
                if al_truthy(local_p)
                else cons([al_wrap((pos + 3)), sym("x64-pc32"), skind, lbl, 0, al_wrap((pos + 7))], rels_acc)
            )
            return xa_obj_x64_pass2_code_opts(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, nb, nr, tc_r15_p, win64_p)
        elif al_equal(__xar_case_k, 47):
            raise RuntimeError(("xa-emit-x64-obj-bundle-opts: quad-label (op 47) is not permitted in .text: " + str(nth(1, ins))))
        else:
            return xa_obj_x64_pass2_code_opts(tail(insts), al_wrap((pos + sz)), text_m, data_m, bss_m, ext_m, xa_enc_inst_raw_opts(ins, pos, text_m, bytes_acc, tc_r15_p, win64_p), rels_acc, tc_r15_p, win64_p)

# Return true when x86-64 GPR number r is nonvolatile under the Windows x64 ABI (rbx,rbp,rsi,rdi,r12..r15).
def xa_obj_x64_win64_nonvol_p(r):
    return (
        al_bool(al_num_eq(r, 3)) or
        (
            al_bool(al_num_eq(r, 5)) or
            (
                al_bool(al_num_eq(r, 6)) or
                (
                    al_bool(al_num_eq(r, 7)) or
                    (
                        al_bool(al_num_eq(r, 12)) or
                        (al_bool(al_num_eq(r, 13)) or (al_bool(al_num_eq(r, 14)) or al_bool(al_num_eq(r, 15))))
                    )
                )
            )
        )
    )

# Return true when an IR instruction outside a frame (before the prologue) leaves rsp and rbp untouched: GPR-destination
# ops must not target rsp/rbp, pop is rejected; stores, compares, branches, calls and SSE ops never write them.
def xa_obj_x64_unw_pre_ok_p(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 19):
        return None
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 145) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163):
        d = nth(1, ins)
        return al_bool((not (al_equal(d, 4) or al_equal(d, 5))))
    elif al_equal(__xar_case_k, 76):
        d = nth(2, ins)
        return al_bool((not (al_equal(d, 4) or al_equal(d, 5))))
    else:
        return True

# Close a push-rbp / mov-rbp-rsp prologue followed by nk pushes: pad with a virtual 8-byte alloc when nk is odd so
# rbp == described rsp + 16*F, then append SET_FPREG(rbp, F) so later rsp moves in the body never affect unwinding.
# With more than 30 pushes F would overflow the 4-bit FrameOffset (240 bytes), so SET_FPREG(rbp, 15) goes right after
# the 30th push and the later pushes (8-byte allocations such as counted-frame nil slots) are left undescribed: the
# unwinder resets rsp from rbp before undoing the first 30, and the prolog then ends at that SET_FPREG. Returns the
# reversed op list; a nonvolatile register pushed past the 30th push cannot be described and fails compilation.
def xa_obj_x64_unw_fp_close(fn, ops, pro, nk):
    if (nk <= 30):
        pad = (8 if al_num_eq((nk & 1), 1) else 0)
        f = (al_wrap((al_wrap((nk * 8)) + pad)) >> 4)
        ops1 = (cons([sym("alloc"), pro, 8], ops) if al_num_eq(pad, 8) else ops)
        return cons([sym("set-fpreg"), pro, 5, f], ops1)
    else:
        kept = xa_obj_x64_unw_drop_allocs(fn, ops, al_wrap((nk - 30)))
        return cons([sym("set-fpreg"), nth(1, head(kept)), 5, 15], kept)

# Drop the k newest ops of a reversed rbp-frame push list for xa-obj-x64-unw-fp-close; each must be an 8-byte alloc
# (an immediate or volatile register push), since a nonvolatile push there would never be restored by the unwinder.
def xa_obj_x64_unw_drop_allocs(fn, ops, k):
    if (k <= 0):
        return ops
    elif al_eq(head(head(ops)), sym("alloc")):
        return xa_obj_x64_unw_drop_allocs(fn, tail(ops), al_wrap((k - 1)))
    else:
        raise RuntimeError(("xa-emit-x64-obj-bundle-opts: Win64 unwind: nonvolatile push past the 30-push SET_FPREG window in " + str(fn)))

# Fail closed when the 255-byte PrologSize limit cuts a prologue short: in an rbp frame the remaining run of pushes is
# left to the frame register like the pushes past the 30th, so it must hold no nonvolatile register; in an rsp-only
# prologue a push, stack allocation, xmm save or frame-register set past the limit could never be described.
def xa_obj_x64_unw_chk_cutoff(fn, mode, insts):
    if al_eq(mode, sym("fppush")):
        return xa_obj_x64_unw_chk_tail_pushes(fn, insts)
    elif (al_eq(mode, sym("nofp")) and
        pairp(insts) and
        al_truthy(xa_obj_x64_unw_prolog_op_p(head(insts)))):
        raise RuntimeError(("xa-emit-x64-obj-bundle-opts: Win64 unwind: prologue longer than 255 bytes in " + str(fn)))
    else:
        return True

# Walk the run of pushes (op 18 register, op 20 immediate) at the head of insts, rejecting any nonvolatile register.
def xa_obj_x64_unw_chk_tail_pushes(fn, insts):
    if (insts is None):
        return True
    elif al_num_eq(head(head(insts)), 20):
        return xa_obj_x64_unw_chk_tail_pushes(fn, tail(insts))
    elif (al_num_eq(head(head(insts)), 18) and
        (not al_truthy(xa_obj_x64_win64_nonvol_p(nth(1, head(insts)))))):
        return xa_obj_x64_unw_chk_tail_pushes(fn, tail(insts))
    elif al_num_eq(head(head(insts)), 18):
        raise RuntimeError(("xa-emit-x64-obj-bundle-opts: Win64 unwind: nonvolatile push past the 30-push SET_FPREG window in " + str(fn)))
    else:
        return True

# True for an instruction the rsp-only (nofp) prologue collector would describe: a push, sub rsp by a multiple of 8,
# mov rbp, rsp, lea rbp, [rsp+d] or an aligned xmm save to [rsp+d].
def xa_obj_x64_unw_prolog_op_p(ins):
    op = head(ins)
    return (
        al_bool(al_num_eq(op, 18)) or
        (
            al_bool(al_num_eq(op, 20)) or
            (
                (
                    al_bool(al_num_eq(op, 1)) and
                    (al_bool(al_num_eq(nth(1, ins), 5)) and al_bool(al_num_eq(nth(2, ins), 4)))
                ) or
                (
                    (
                        al_bool(al_num_eq(op, 12)) and
                        (
                            al_bool(al_num_eq(nth(1, ins), 4)) and
                            (al_bool((nth(2, ins) > 0)) and al_bool(al_num_eq((nth(2, ins) & 7), 0)))
                        )
                    ) or
                    (
                        (
                            al_bool(al_num_eq(op, 14)) and
                            (al_bool(al_num_eq(nth(1, ins), 5)) and al_bool(al_num_eq(nth(2, ins), 4)))
                        ) or
                        (
                            (al_bool(al_num_eq(op, 151)) or al_bool(al_num_eq(op, 98))) and
                            (al_bool(al_num_eq(nth(1, ins), 4)) and al_bool((nth(3, ins) >= 6)))
                        )
                    )
                )
            )
        )
    )

# Finish the reversed op list of the current collection mode (only an open rbp frame needs closing).
def xa_obj_x64_unw_final(fn, mode, ops, pro, nk):
    if al_eq(mode, sym("fppush")):
        return xa_obj_x64_unw_fp_close(fn, ops, pro, nk)
    else:
        return ops

# Append a finished unwind entry (fn-name start end prolog-size ops-asc) when the function described any op. The
# prolog ends at the newest described op, which is pro except for a SET_FPREG capped by xa-obj-x64-unw-fp-close.
def xa_obj_x64_unw_emit(fn, start, pos, pro, ops, acc):
    if ((not (fn is None)) and pairp(ops)):
        return cons([fn, start, pos, (nth(1, head(ops)) if (nth(1, head(ops)) < pro) else pro), reverse(ops)], acc)
    else:
        return acc

# Rewrite a reversed op list so every op applies from offset 0 (a continuation label entered with the frame of the
# preceding function already established, e.g. rt_try_catch inside rt_b_xa_try's frame after rt_sb_longjmp).
def xa_obj_x64_unw_zero_offs(ops, acc):
    if (ops is None):
        return reverse(acc)
    else:
        o = head(ops)
        return xa_obj_x64_unw_zero_offs(tail(ops), cons(cons(head(o), cons(0, tail(tail(o)))), acc))

# Return the unwind op for a push of GPR r (PUSH_NONVOL for Win64 nonvolatile registers, else an 8-byte alloc).
def xa_obj_x64_unw_push_op(r, rel):
    if al_truthy(xa_obj_x64_win64_nonvol_p(r)):
        return [sym("push-nonvol"), rel, r]
    else:
        return [sym("alloc"), rel, 8]

# Collect per-function Win64 SEH unwind records from normalized .text IR (design 5.3).
# Modes: pre (stack check / tests before the frame), fpwait (after push rbp), fppush (rbp frame established; pushes
# follow), nofp (rsp-only prologue: pushes, sub rsp, xmm saves, optional SET_FPREG last), done.
# rbp frames are described with SET_FPREG so body pushes and call.ext areas stay unwindable; the continuation labels
# rt_tail_guard_ret and rt_try_catch run inside an already established rbp frame and get offset-0 records.
# Each record is (fn-name start-off end-off prolog-size ops-asc) in ascending function order.
def xa_obj_x64_collect_unwind(insts, pos, tc_r15_p, fn, start, mode, pro, ops, nk, acc):
    if (insts is None):
        return reverse(xa_obj_x64_unw_emit(fn, start, pos, pro, xa_obj_x64_unw_final(fn, mode, ops, pro, nk), acc))
    else:
        ins = head(insts)
        op = head(ins)
        if al_num_eq(op, 0):
            lbl = nth(1, ins)
            if al_equal(lbl, "rt_tail_guard_ret"):
                return xa_obj_x64_collect_unwind(tail(insts), pos, tc_r15_p, lbl, pos, sym("done"), 0, [[sym("set-fpreg"), 0, 5, 1], [sym("alloc"), 0, 16], [sym("push-nonvol"), 0, 5]], 0, xa_obj_x64_unw_emit(fn, start, pos, pro, xa_obj_x64_unw_final(fn, mode, ops, pro, nk), acc))
            elif al_equal(lbl, "rt_try_catch"):
                return xa_obj_x64_collect_unwind(tail(insts), pos, tc_r15_p, lbl, pos, sym("done"), 0, xa_obj_x64_unw_zero_offs(xa_obj_x64_unw_final(fn, mode, ops, pro, nk), None), 0, xa_obj_x64_unw_emit(fn, start, pos, pro, xa_obj_x64_unw_final(fn, mode, ops, pro, nk), acc))
            elif (stringp(lbl) and (not al_truthy(xa_obj_dot_lbl_p(lbl)))):
                return xa_obj_x64_collect_unwind(tail(insts), pos, tc_r15_p, lbl, pos, sym("pre"), 0, None, 0, xa_obj_x64_unw_emit(fn, start, pos, pro, xa_obj_x64_unw_final(fn, mode, ops, pro, nk), acc))
            elif al_eq(mode, sym("pre")):
                return xa_obj_x64_collect_unwind(tail(insts), pos, tc_r15_p, fn, start, mode, pro, ops, nk, acc)
            else:
                return xa_obj_x64_collect_unwind(tail(insts), pos, tc_r15_p, fn, start, sym("done"), pro, xa_obj_x64_unw_final(fn, mode, ops, pro, nk), 0, acc)
        else:
            npos = al_wrap((pos + xa_inst_size_opts(ins, pos, tc_r15_p)))
            rel = al_wrap((npos - start))
            if (al_eq(mode, sym("done")) or ((not al_eq(mode, sym("pre"))) and (rel > 255))):
                _cut = xa_obj_x64_unw_chk_cutoff(fn, mode, insts)
                return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("done"), pro, xa_obj_x64_unw_final(fn, mode, ops, pro, nk), 0, acc)
            elif al_eq(mode, sym("pre")):
                if (al_num_eq(op, 18) and al_num_eq(nth(1, ins), 5)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, pos, sym("fpwait"), al_wrap((npos - pos)), [[sym("push-nonvol"), al_wrap((npos - pos)), 5]], 0, acc)
                elif (al_num_eq(op, 18) or al_num_eq(op, 20) or (al_num_eq(op, 12) and al_num_eq(nth(1, ins), 4))):
                    return xa_obj_x64_collect_unwind(insts, pos, tc_r15_p, fn, pos, sym("nofp"), 0, ops, nk, acc)
                elif al_truthy(xa_obj_x64_unw_pre_ok_p(ins)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("pre"), pro, ops, nk, acc)
                else:
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("done"), pro, ops, 0, acc)
            elif al_eq(mode, sym("fpwait")):
                if (al_num_eq(op, 1) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), 4)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("fppush"), rel, ops, 0, acc)
                else:
                    return xa_obj_x64_collect_unwind(insts, pos, tc_r15_p, fn, start, sym("nofp"), pro, ops, nk, acc)
            elif al_eq(mode, sym("fppush")):
                if al_num_eq(op, 18):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("fppush"), rel, cons(xa_obj_x64_unw_push_op(nth(1, ins), rel), ops), al_wrap((nk + 1)), acc)
                elif al_num_eq(op, 20):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("fppush"), rel, cons([sym("alloc"), rel, 8], ops), al_wrap((nk + 1)), acc)
                else:
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("done"), pro, xa_obj_x64_unw_fp_close(fn, ops, pro, nk), 0, acc)
            else:
                if al_num_eq(op, 18):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("nofp"), rel, cons(xa_obj_x64_unw_push_op(nth(1, ins), rel), ops), nk, acc)
                elif al_num_eq(op, 20):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("nofp"), rel, cons([sym("alloc"), rel, 8], ops), nk, acc)
                elif al_num_eq(op, 180):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("nofp"), pro, ops, nk, acc)
                elif (al_num_eq(op, 1) and al_num_eq(nth(1, ins), 5) and al_num_eq(nth(2, ins), 4)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("done"), rel, cons([sym("set-fpreg"), rel, 5, 0], ops), 0, acc)
                elif (al_num_eq(op, 12) and
                    al_num_eq(nth(1, ins), 4) and
                    (nth(2, ins) > 0) and
                    al_num_eq((nth(2, ins) & 7), 0)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("nofp"), rel, cons([sym("alloc"), rel, nth(2, ins)], ops), nk, acc)
                elif (al_num_eq(op, 14) and
                    al_num_eq(nth(1, ins), 5) and
                    al_num_eq(nth(2, ins), 4) and
                    (nth(3, ins) >= 0) and
                    (nth(3, ins) <= 240) and
                    al_num_eq((nth(3, ins) & 15), 0)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("done"), rel, cons([sym("set-fpreg"), rel, 5, (nth(3, ins) >> 4)], ops), 0, acc)
                elif ((al_num_eq(op, 151) or al_num_eq(op, 98)) and
                    al_num_eq(nth(1, ins), 4) and
                    (nth(3, ins) >= 6) and
                    (nth(2, ins) >= 0) and
                    al_num_eq((nth(2, ins) & 15), 0)):
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("nofp"), rel, cons([sym("save-xmm128"), rel, nth(3, ins), nth(2, ins)], ops), nk, acc)
                else:
                    return xa_obj_x64_collect_unwind(tail(insts), npos, tc_r15_p, fn, start, sym("done"), pro, ops, 0, acc)

# Emit Win64 page probes (op 180 = test [rsp+d], rsp) for every 4 KiB page from rsp-4096 down to rsp-n.
def xa_obj_x64_win64_probes(k, n, acc):
    if (k > n):
        if al_num_eq((n & 4095), 0):
            return acc
        else:
            return cons([180, al_wrap((0 - n))], acc)
    else:
        return xa_obj_x64_win64_probes(al_wrap((k + 4096)), n, cons([180, al_wrap((0 - k))], acc))

# Precede each Win64 `sub rsp, N` with N >= 4096 by page probes (the __chkstk rule) so a large frame can never
# skip the thread's guard page on a partially committed stack.
def xa_obj_x64_win64_probe_expand(insts, acc):
    if (insts is None):
        return reverse(acc)
    else:
        ins = head(insts)
        if (al_num_eq(head(ins), 12) and al_num_eq(nth(1, ins), 4) and (nth(2, ins) >= 4096)):
            return xa_obj_x64_win64_probe_expand(tail(insts), cons(ins, xa_obj_x64_win64_probes(4096, nth(2, ins), acc)))
        else:
            return xa_obj_x64_win64_probe_expand(tail(insts), cons(ins, acc))

# Assemble x86-64 code/data IR honoring tc-r15 and Win64 unwind options; target-aware callers get flat sections.
def xa_emit_x64_obj_bundle_opts(code_insts, data_insts, bss_size, global_defs, ext_syms, opts):
    tc_r15_p = al_bool((not (xa_obj_x64_opt_get(opts, sym("tc-r15"), None) is None)))
    win64_p = al_bool((not (xa_obj_x64_opt_get(opts, sym("win64"), None) is None)))
    flat_p = al_bool((not (assoc(sym("target"), opts) is None)))
    if ((not al_truthy(tc_r15_p)) and (not al_truthy(win64_p))):
        return xa_emit_x64_obj_bundle_format(code_insts, data_insts, bss_size, global_defs, ext_syms, opts, flat_p)
    else:
        ncode0 = xa_norm_insts(code_insts)
        ncode = (xa_obj_x64_win64_probe_expand(ncode0, None) if al_truthy(win64_p) else ncode0)
        ndata = xa_norm_insts(data_insts)
        cp1 = xa_obj_x64_pass1_opts(ncode, 0, {}, None, tc_r15_p)
        text_sz = nth(0, cp1)
        text_m = nth(1, cp1)
        text_ord = nth(2, cp1)
        dp1 = xa_obj_x64_pass1_opts(ndata, 0, {}, None, None)
        data_sz = nth(0, dp1)
        data_m = nth(1, dp1)
        data_ord = nth(2, dp1)
        bss_pairs0 = xa_obj_x64_opt_get(opts, sym("bss-labels"), None)
        bss_pairs = (
            cons(cons("xa_bss_base", 0), bss_pairs0)
            if (assoc("xa_bss_base", bss_pairs0) is None)
            else bss_pairs0
        )
        bss_r = xa_obj_x64_index_bss(bss_pairs, {}, None)
        rt_bss_labels = xa_obj_x64_opt_get(opts, sym("rt-bss-labels"), None)
        bss_m = xa_rt_bss_bind_labels(rt_bss_labels, 0, head(bss_r))
        bss_syms = xa_append_fast(tail(bss_r), xa_obj_x64_mk_sec_syms(rt_bss_labels, sym("bss"), bss_size, sym("obj"), None))
        ext_m = xa_obj_x64_str_set(ext_syms, {})
        text_syms = xa_obj_x64_mk_sec_syms(text_ord, sym("text"), text_sz, sym("func"), None)
        data_syms = xa_obj_x64_mk_sec_syms(data_ord, sym("data"), data_sz, sym("obj"), None)
        local_defs = append(text_syms, append(data_syms, bss_syms))
        sym_m = xa_obj_x64_sym_map(local_defs, {})
        gdefs_resolved = xa_obj_x64_resolve_globals(global_defs, sym_m, None)
        cp2 = xa_obj_x64_pass2_code_opts(ncode, 0, text_m, data_m, bss_m, ext_m, None, None, tc_r15_p, win64_p)
        text_bytes = xa_obj_x64_section_payload(head(cp2), flat_p)
        trelocs = tail(cp2)
        dp2 = xa_obj_x64_pass2_data(ndata, 0, text_m, data_m, bss_m, ext_m, None, None)
        data_bytes = xa_obj_x64_section_payload(head(dp2), flat_p)
        drelocs = tail(dp2)
        lib_p = xa_obj_x64_opt_get(opts, sym("lib-p"), None)
        lib_pfx = xa_obj_x64_opt_get(opts, sym("lib-pfx"), "")
        os_name = ("windows" if al_truthy(win64_p) else "android")
        obj_fmt = ("coff64" if al_truthy(win64_p) else "elf64")
        if al_truthy(win64_p):
            unw = xa_obj_x64_collect_unwind(ncode, 0, tc_r15_p, None, 0, sym("pre"), 0, None, 0, None)
            return [
                "x86-64",
                os_name,
                obj_fmt,
                lib_p,
                lib_pfx,
                0,
                0,
                text_bytes,
                data_bytes,
                bss_size,
                trelocs,
                drelocs,
                local_defs,
                gdefs_resolved,
                ext_syms,
                unw
            ]
        else:
            return [
                "x86-64",
                os_name,
                obj_fmt,
                lib_p,
                lib_pfx,
                0,
                0,
                text_bytes,
                data_bytes,
                bss_size,
                trelocs,
                drelocs,
                local_defs,
                gdefs_resolved,
                ext_syms
            ]

