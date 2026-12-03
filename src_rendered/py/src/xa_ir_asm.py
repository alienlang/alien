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

# Construct an ELF emission result bundling hex text, byte size, code/data sizes, and resolved label map.
def make_xa_elfres(xaerhex: str, xaerbytes: int, xaercode: int, xaerdata: int, xaerlabels) -> list[Any]:
    return [xaerhex, xaerbytes, xaercode, xaerdata, xaerlabels]

# Extract the hex-encoded ELF image string from an ELF emission result.
def xa_elfres_xaerhex(item: list[Any]) -> str:
    return nth(0, item)

# Extract the total ELF file byte length from an ELF emission result.
def xa_elfres_xaerbytes(item: list[Any]) -> int:
    return nth(1, item)

# Extract the .text machine-code byte length from an ELF emission result.
def xa_elfres_xaercode(item: list[Any]) -> int:
    return nth(2, item)

# Extract the .data section byte length from an ELF emission result.
def xa_elfres_xaerdata(item: list[Any]) -> int:
    return nth(3, item)

# Extract the final label-to-vaddr map from an ELF emission result.
def xa_elfres_xaerlabels(item: list[Any]):
    return nth(4, item)

# Concatenate two strings using Stage-0-safe fixed-arity cat.
def xa_cat2(s1: str, s2: str) -> str:
    return (s1 + s2)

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

# Prepend elements in reverse order, processing pairs of elements per tail-loop iteration.
def xa_rev_prepend(xs: list[Any], acc):
    if (xs is None):
        return acc
    else:
        rest = tail(xs)
        out = cons(head(xs), acc)
        if (rest is None):
            return out
        else:
            return xa_rev_prepend(tail(rest), cons(head(rest), out))

# Append two lists, copying only the first rather than building and then copying its reversal.
def xa_append_fast(xs: list[Any], ys: list[Any]) -> list[Any]:
    return append(xs, ys)

# Tail-recursive list-length counter used by IR and Alien-S validation.
def xa_list_len_loop(xs: list[Any], acc: int) -> int:
    if (xs is None):
        return acc
    else:
        return xa_list_len_loop(tail(xs), al_wrap((acc + 1)))

# Compute the length of a proper list in O(n) without risking Stage-0 stack overflow.
def xa_list_len(xs: list[Any]) -> int:
    return xa_list_len_loop(xs, 0)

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

# (xa-sys-fn-onto NAME PARAMS BODY ACC) lowers a routine body (the registry-gated public entry point; the ungated
# emitter xa-sys-emit-routine is for the registry path and the frontend selftest only) to the SAME instruction list `xa-asm` builds (same
# opcodes, same labels), so it can replace hand-written (xa-asm acc (mov-rr ..) ...) lists byte for byte. ACC is the
# LAST argument, so it also works as a step inside (xa-asm acc ...) / (->> acc ...). PARAMS and BODY are quoted data
# (quasiquote for computed label names); BODY = ATTR... STMT...
#   NAME    "label" (no '.')               PARAMS  ((local reg) ...)  locals are bound to EXPLICIT registers
#   ATTR    (result reg) (clobbers reg...) (may-gc)   -- no register allocator: the programmer names registers
# Statements: (set D E) E = reg|int|(load64 p off)|(load8 p off)|(lea p off)|(tls off)|(sym "l")|(sym-val "l");
#   (store64 p off v) (store8 p off v) (tls-store off v); (add|sub|and|or|xor|shl|shr|sar|mul D X); (cmp A B) (test A B);
#   32-bit: (set D (load32 P OFF)) = zero-extending mov r32,[m]; (store32 P OFF V); (ror32 D N<32); (bswap32 D)
#   atomics: (lock-xadd P OFF V) (lock-xchg P OFF V) (lock-cmpxchg P OFF V)  [lock xadd/xchg/cmpxchg qword [P+OFF], V; xadd/xchg write V, cmpxchg compares with and writes rax, flags are usable by jump-if]
#   (neg r) (not r) (shl-cl r) (shr-cl r) (sar-cl r) (mul-wide r) (imul-wide r) (div r) (idiv r) (cqo) (cmov CC D S)
#   (mul3 D S IMM32) (adc D S) (sbb D S) (rep-movsb) (jump-if sign|nosign T) (sign flag after test/arith)
#   (mov32 D S) (syscall) (push r) (pop r) (call-r r [nogc]) (jump-r r [nogc]);
#   indexed memory: (set D (load64x B I)) (set D (load8x B I)) (set D (load32x B I)) (store64x B I V) (store8x B I V) (store32x B I V)  [B + I*8 / B + I / B + I*4];
#   leaf frame: (frame-enter N) ... (frame-leave)  (push rbp; mov rbp,rsp; sub rsp,N ; rbp-relative -N..-8);
#   (alloca N D) scratch below the frame, address in D; (falls-into "next") continue into the next registered routine;
#   (jump T) (jump-if CC T) (call T) (tail-call T) (label L) (entry "global-alias") (ret) (prologue N RAW) (epilogue)
#   (epilogue-tail T) (reg local rN) (extern "name" gc|nogc|fatal) (raw (ir-op operand...));  T = "name" strings
#   (if (CC A B) (then S...) [(else S...)]) (while (CC A B) S...) (loop S...) (break) (continue) (break-if (CC A B))
# CC = eq ne ult uge ule ugt lt ge le gt ovf (jcc o).  (jump-r r fatal): unchecked noreturn indirect jump, allowed in a frame.  Registers: rax rcx rdx rbx rsp rbp rsi rdi r8..r15, heap-ptr=r12, heap-limit=r13.
# WHAT THIS IS: an authoring discipline for TRUSTED compiler source, i.e. a lint that catches the classes of mistakes
# found in review. It is NOT a security boundary and makes no claim against hostile input (its input is the
# compiler's own runtime source), and it is not a verifier of the emitted machine code.
# ENFORCED (each item has regression tests in xa-sys-selftest; nothing else is claimed):
#  * shapes and operand ranges for every op, raw included: register operands 0..15, shift counts 0..63,
#    displacements / compare / arithmetic immediates 32-bit, mov-ri constants in [-2^63, 2^64), no floats;
#  * targets: every call/jump target is a known runtime ABI (xa-sys-abi-*, or an (extern ...) declared at the top
#    level BEFORE its first use) or a label of this routine (labels must start with NAME. ; generated labels cannot
#    be jumped to); unknown targets are rejected;
#  * may-gc: a call/jump to a GC-capable routine (table, any rt_alloc*/rt_gc*/*_alloc* global name, extern gc, and
#    every indirect call-r/jump-r unless written (... nogc), which is an ASSERTION nobody checks) is rejected unless
#    the routine is marked (may-gc). The nogc/fatal ABI entries (tables, and the externs of every routine in
#    xa-sys-ported-routines; xa-sys-fn-onto refuses unregistered routines) are machine-checked by xa-sys-selftest
#    against the emitted runtime call graph, where call-r/jmp-r count as reaching the allocator. rt_fatal and
#    rt_sb_unwind_cstr are axiomatic noreturn roots. NOT checked: that a (may-gc) routine spills and reloads its
#    live pointers, and that caller-saved registers are not live across a call;
#  * clobbers: a written callee-saved register (rbx rsp rbp r12-r15) must be listed in (clobbers ...) (caller-saved
#    ones are rejected in the list). Implicit effects (mul/div/cqo write rax/rdx, syscall rax/rcx/r11, shifts read
#    cl, div reads rdx:rax) are recorded but have NO effect on any check: implicit reads and writes are unchecked;
#  * structured stack discipline: push/pop depth is tracked per path (unreachable paths do not contribute), pop
#    needs a push, depth must be 0 at ret/external jumps/tail-calls/epilogues (local jumps and labels carry a recorded depth, all paths must agree), if arms and loop exits must agree and
#    loop bodies must balance. rsp (and rbp in a prologued routine) may appear only as a destination, a memory base
#    or a compare operand: copying or combining it into another register is rejected for EVERY op, stores with base
#    rsp and lea of rsp are rejected. A routine that writes rsp directly needs (clobbers rsp) and is then on its own;
#  * reachability: a statement after a terminator (ret/jump/tail-call/epilogue/epilogue-tail/jump-r/break/continue/
#    call to a fatal routine) is rejected until the next label, and a routine whose end is reachable is rejected;
#  * frames: (prologue N RAW) appears once at the top level (never inside if/while/loop, never after an (entry) or
#    (frame-enter)); only straight-line FRAMELESS code may precede it (no label/entry, empty push stack, no jump/call/
#    address-of a label of this routine, no write to a callee-saved register without (clobbers ...), no memory access
#    through rbp, which would be the caller's frame); a jump to a machine-checked fatal ABI routine is allowed from
#    inside a frame; (jump-r r fatal) is an UNCHECKED author assertion that every target never returns; N in 3..4096, RAW a multiple of 8
#    (existing hand asm does not 16-byte align frames); rbp is never written; DIRECT rbp-relative accesses (sys and
#    raw) must hit the local slots -40 .. -(8*(N+1)+RAW); ret and any jump/tail-call to a non-local target are
#    rejected in a prologued routine (use (epilogue) / (epilogue-tail T), T outside the routine); the epilogue must
#    be present, and code after it is unreachable. (frame-enter N) is the same discipline for the plain leaf frame
#    (window -N .. -8, left by frame-leave); indexed accesses with an rbp base inside a frame are rejected, and the
#    address (alloca N D) returns is NOT tracked. NOT checked: pointers derived with (lea rbp ..) and then moved or
#    offset through another register;
#  * labels: local labels start with NAME. , no duplicates, no NAME.L<digits>; entry aliases are global, unique and
#    never after a prologue; a routine may not redefine a label already in ACC; routine names may not contain '.'.
#    A collision with a label of a hand-written routine emitted LATER is detected only by the selftest (duplicate
#    labels in the emitted runtime).
# NOT checked: the PARAMS registers and (result r) are documentation plus local-name aliases (distinct registers
# required); `raw` accepts only the same whitelist of straight-line ops as the statements; stack depth, memory
# safety and machine-code correctness are otherwise the author's responsibility.
# Generated labels are NAME.L<n> with a per-routine counter (deterministic).
# Map Alien-S register names (rax..r15 plus heap-ptr=r12, heap-limit=r13) to hardware numbers 0..15.
def xa_sys_reg_num(nm):
    if al_equal(nm, "rax"):
        return 0
    elif al_equal(nm, "rcx"):
        return 1
    elif al_equal(nm, "rdx"):
        return 2
    elif al_equal(nm, "rbx"):
        return 3
    elif al_equal(nm, "rsp"):
        return 4
    elif al_equal(nm, "rbp"):
        return 5
    elif al_equal(nm, "rsi"):
        return 6
    elif al_equal(nm, "rdi"):
        return 7
    elif al_equal(nm, "r8"):
        return 8
    elif al_equal(nm, "r9"):
        return 9
    elif al_equal(nm, "r10"):
        return 10
    elif al_equal(nm, "r11"):
        return 11
    elif al_equal(nm, "r12"):
        return 12
    elif al_equal(nm, "r13"):
        return 13
    elif al_equal(nm, "r14"):
        return 14
    elif al_equal(nm, "r15"):
        return 15
    elif al_equal(nm, "heap-ptr"):
        return 12
    elif al_equal(nm, "heap-limit"):
        return 13
    else:
        return None

# Convert a non-boolean symbol into its lowercased Alien-S identifier string, or nil otherwise.
def xa_sys_sym_name(x):
    if (symbolp(x) and (not (x is None)) and (not al_eq(x, True))):
        return string_downcase(str(x))
    else:
        return None

# Check that an Alien-S numeric literal is a non-float fixnum within the 63-bit signed range.
def xa_sys_int_p(v):
    return (
        numberp(v) and
        (
            al_bool((not f64p(v))) and
            (al_bool((v >= -4611686018427387904)) and al_bool((v <= 4611686018427387903)))
        )
    )

# Validate that an Alien-S immediate or displacement fits in a signed 32-bit x86-64 encoding.
def xa_sys_i32_p(v):
    return (
        (al_bool((v >= -2147483648)) and al_bool((v <= 2147483647)))
        if al_truthy(xa_sys_int_p(v))
        else None
    )

# Validate that an Alien-S 64-bit shift count is an integer in 0..63.
def xa_sys_shift_p(v):
    return ((al_bool((v >= 0)) and al_bool((v <= 63))) if al_truthy(xa_sys_int_p(v)) else None)

# Validate that an integer register operand is a valid x86-64 GPR index 0..15.
def xa_sys_reg_p(v):
    return ((al_bool((v >= 0)) and al_bool((v <= 15))) if al_truthy(xa_sys_int_p(v)) else None)

# Validate that an Alien-S 64-bit immediate fits in [-2^63, 2^64) and is not an f64.
def xa_sys_i64_p(v):
    return (
        numberp(v) and
        (
            al_bool((not f64p(v))) and
            (al_bool((v >= (0 - (2147483648 * 4294967296)))) and al_bool((v < (4294967296 * 4294967296))))
        )
    )

# Test whether a string begins with a given prefix without allocating slices when too short.
def xa_sys_prefix_p(str1: str, pfx: str) -> bool:
    return (al_bool((al_len(str1) >= al_len(pfx))) and al_equal(al_sub(str1, 0, al_len(pfx)), pfx))

# Linear substring search used to classify Alien-S label names and allocator patterns.
def xa_sys_contains_loop(str1: str, pat: str, i: int) -> bool:
    if ((i + al_len(pat)) > al_len(str1)):
        return None
    elif al_equal(al_sub(str1, i, (i + al_len(pat))), pat):
        return True
    else:
        return xa_sys_contains_loop(str1, pat, (i + 1))

# Verify that a label suffix consists solely of ASCII decimal digits (for NAME.L<n> reservation).
def xa_sys_digits_p(str1: str, i: int) -> bool:
    if (i >= al_len(str1)):
        return True
    elif ((al_at(str1, i) >= 48) and (al_at(str1, i) <= 57)):
        return xa_sys_digits_p(str1, (i + 1))
    else:
        return None

# Detect labels matching the compiler-reserved NAME.L<digits> pattern so user labels cannot collide.
def xa_sys_gen_name_p(nm: str, pfx: str) -> bool:
    return (
        (xa_sys_digits_p(nm, (al_len(pfx) + 2)) if (al_len(nm) > (al_len(pfx) + 2)) else None)
        if al_truthy(xa_sys_prefix_p(nm, (pfx + ".L")))
        else None
    )

# Look up a local register alias in the Alien-S parameter/reg association list.
def xa_sys_env_find(env: list[Any], nm: str):
    if (env is None):
        return None
    elif al_equal(head(head(env)), nm):
        return nth(1, head(env))
    else:
        return xa_sys_env_find(tail(env), nm)

# Resolve an Alien-S register symbol through local aliases first, then hardware register names.
def xa_sys_reg_of(x, env: list[Any]):
    nm = xa_sys_sym_name(x)
    if (nm is None):
        return None
    else:
        b = xa_sys_env_find(env, nm)
        if (b is None):
            return xa_sys_reg_num(nm)
        else:
            return b

# Linear membership test over Alien-S keyword, ABI, register, and label lists.
def xa_sys_memq[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_equal(head(xs), x):
        return True
    else:
        return xa_sys_memq(x, tail(xs))

# Tail-recursively reverse-append a prefix list onto a tail list for Alien-S state updates.
def xa_sys_revapp[A](acc: list[A], tail_2: list[A]) -> list[A]:
    if (acc is None):
        return tail_2
    else:
        return xa_sys_revapp(tail(acc), cons(head(acc), tail_2))

# compile state: (steps ctr err env written may-gc loops used defined pro prefix clobbers externs epilogue
#                 frame-bytes depth reachable nest window-top falls-into label-depth-table rbp-unframed-use)   [slots 0..21]
# Slots added after the original layout are NAMED (never a bare literal, so two features cannot silently share one):
# xa-sys-slot-falls = 19, xa-sys-slot-ldepth = 20, xa-sys-slot-rbpuse = 21 (set when memory is addressed through rbp with no frame yet); xa-sys-state-size is the length of the initial state in xa-sys-compile.
# tests/alien_s_selftest.aln asserts the names are distinct, in range, and that no bare 19/20 slot index appears here.
# Named index (19) of the falls-into target slot in the 22-element Alien-S compile state.
def xa_sys_slot_falls():
    return 19

# Named index (20) of the local-label push-depth table in the Alien-S compile state.
def xa_sys_slot_ldepth():
    return 20

# Named index (21) recording unframed rbp memory reads so a later prologue rejects them.
def xa_sys_slot_rbpuse():
    return 21

# Named index (22) recording an explicit (caller-frame lo hi) window for frameless rbp stores.
def xa_sys_slot_cframe():
    return 22

# Expected tuple length (23) of the Alien-S compile state vector, verified by selftest.
def xa_sys_state_size():
    return 23

# Tail-recursively rebuild the Alien-S compile state list with one slot replaced.
def xa_sys_st_set_loop(xs, i, v, k, acc):
    if al_equal(k, i):
        return xa_sys_revapp(acc, cons(v, tail(xs)))
    else:
        return xa_sys_st_set_loop(tail(xs), i, v, (k + 1), cons(head(xs), acc))

# Functionally update a single numbered slot in the immutable Alien-S compile state.
def xa_sys_st_set(st, i, v):
    return xa_sys_st_set_loop(st, i, v, 0, None)

# Record the first Alien-S lint/compile error in state slot 2 while preserving earlier errors.
def xa_sys_err(st, msg):
    if (nth(2, st) is None):
        return xa_sys_st_set(st, 2, msg)
    else:
        return st

# Prepend one lowered IR step or frame marker onto the Alien-S state's step list.
def xa_sys_emit(st, step):
    return xa_sys_st_set(st, 0, cons(step, nth(0, st)))

# Build a zero-operand numeric-opcode IR instruction list for Alien-S emission.
def xa_sys_op0(mn):
    return [xa_op_id(mn)]

# Build a one-operand numeric-opcode IR instruction list for Alien-S emission.
def xa_sys_op1(mn, a):
    return [xa_op_id(mn), a]

# Build a two-operand numeric-opcode IR instruction list for Alien-S emission.
def xa_sys_op2(mn, a, b):
    return [xa_op_id(mn), a, b]

# Build a three-operand numeric-opcode IR instruction list for Alien-S emission.
def xa_sys_op3(mn, a, b, c):
    return [xa_op_id(mn), a, b, c]

# Verify an Alien-S form is a proper nil-terminated list before inspecting its head or length.
def xa_sys_proper_p(f):
    return xa_asm_proper_list_p(f)

# Extract the lowercased operator name of a well-formed Alien-S S-expression statement.
def xa_sys_head(f):
    if (pairp(f) and al_truthy(xa_sys_proper_p(f))):
        return xa_sys_sym_name(head(f))
    else:
        return None

# label operand: a string (build computed names with quasiquote/cat in the calling emitter), else nil
def xa_sys_lbl_op(x):
    if stringp(x):
        return x
    else:
        return None

# Format a deterministic per-routine generated control-flow label NAME.L<n>.
def xa_sys_gen_label(st, n):
    return (nth(10, st) + ".L" + str(n))

# ---- known routine ABIs ----
# "gc" = may allocate / collect; "nogc" = never reaches rt_alloc/rt_gc; "fatal" = never returns to its caller
# (error exit). Every nogc and fatal entry is machine-checked against the emitted runtime by xa-sys-selftest;
# the two roots are axioms (rt_fatal prints and exit_group(1)s or unwinds to a catch frame; rt_sb_unwind_cstr
# restores the sandbox host context). A routine may also declare (extern "x" nogc|fatal|gc) in its own body: the
# selftest verifies the registered routines' nogc/fatal externs the same way.
# Return the built-in table of runtime routines known to allocate or trigger GC.
def xa_sys_abi_gc_names():
    return [
        "rt_alloc",
        "rt_alloc_big",
        "rt_alloc_cell",
        "rt_alloc_clo",
        "rt_alloc_large",
        "rt_alloc_retry",
        "rt_alloc_slow",
        "rt_gc",
        "rt_gc_copy",
        "rt_gc_chkmin",
        "rt_gc_major",
        "rt_gc_msz",
        "rt_b_cons",
        "rt_cons_slow"
    ]

# Return the built-in table of runtime helpers machine-checked to never reach GC.
def xa_sys_abi_nogc_names():
    return [
        "rt_b_car",
        "rt_b_cdr",
        "rt_b_cadr",
        "rt_b_cddr",
        "rt_b_caar",
        "rt_b_cdar",
        "rt_ret_nil",
        "rt_ret_t"
    ]

# Return the axiomatic noreturn fatal error roots (rt_fatal and rt_sb_unwind_cstr).
def xa_sys_abi_fatal_roots():
    return ["rt_fatal", "rt_sb_unwind_cstr"]

# Return built-in error helper routines machine-checked to never return to callers.
def xa_sys_abi_fatal_helpers():
    return [
        "rt_err_pair",
        "rt_sandbox_fuel_err",
        "rt_bytes_notstr",
        "rt_prim_oob",
        "rt_io_err",
        "rt_os_notstr",
        "rt_sandbox_mem_err",
        "rt_ux_notnum"
    ]

# Heuristically classify any rt_alloc*, rt_gc*, or *_alloc* runtime label as GC-capable.
def xa_sys_gc_by_name_p(nm):
    return al_or(
        xa_sys_prefix_p(nm, "rt_alloc"),
        lambda: al_or(xa_sys_prefix_p(nm, "rt_gc"), lambda: xa_sys_contains_loop(nm, "_alloc", 0))
    )

# Look up a routine's static GC/nogc/fatal ABI classification from the built-in tables.
def xa_sys_abi_static(nm):
    if al_truthy(xa_sys_memq(nm, xa_sys_abi_gc_names())):
        return "gc"
    elif al_truthy(xa_sys_memq(nm, xa_sys_abi_fatal_roots())):
        return "fatal"
    elif al_truthy(xa_sys_gc_by_name_p(nm)):
        return "gc"
    elif al_truthy(xa_sys_memq(nm, xa_sys_abi_nogc_names())):
        return "nogc"
    elif al_truthy(xa_sys_memq(nm, xa_sys_abi_fatal_helpers())):
        return "fatal"
    else:
        return None

# Look up a routine's ABI classification from per-routine (extern ...) declarations.
def xa_sys_abi_extern(nm, xs):
    if (xs is None):
        return None
    elif al_equal(head(head(xs)), nm):
        return nth(1, head(xs))
    else:
        return xa_sys_abi_extern(nm, tail(xs))

# Resolve a target label's effective ABI class (static tables first, then local externs).
def xa_sys_abi_of(nm, st):
    g = xa_sys_abi_static(nm)
    if (g is None):
        return xa_sys_abi_extern(nm, nth(12, st))
    else:
        return g

# Reject calls or jumps to GC-capable routines unless the enclosing Alien-S routine declares (may-gc).
def xa_sys_check_gc(st, g, what):
    if (al_equal(g, "gc") and (nth(5, st) is None)):
        return xa_sys_err(st, ("call to GC-capable routine " + what + " from a routine not marked (may-gc)"))
    else:
        return st

# Test whether a label string belongs to the current Alien-S routine (prefixed with NAME.).
def xa_sys_local_p(x, st):
    return xa_sys_prefix_p(x, (nth(10, st) + "."))

# register a call/jump target (local labels are never classified by name)
def xa_sys_target_st(x, st):
    if (not stringp(x)):
        return xa_sys_err(st, "bad call/jump target")
    elif al_truthy(xa_sys_local_p(x, st)):
        return xa_sys_st_set(st, 7, cons(x, nth(7, st)))
    else:
        g = xa_sys_abi_of(x, st)
        if (g is None):
            return xa_sys_st_set(st, 7, cons(x, nth(7, st)))
        else:
            return xa_sys_check_gc(st, g, x)

# Validate and return a call/jump target operand string for Alien-S emission.
def xa_sys_target_op(x):
    return xa_sys_lbl_op(x)

# ---- condition codes ----
# Translate an Alien-S condition keyword (eq/ult/lt/ovf/...) to the x86-64 IR condition code.
def xa_sys_cc(nm):
    if al_equal(nm, "eq"):
        return "e"
    elif al_equal(nm, "ne"):
        return "ne"
    elif al_equal(nm, "ult"):
        return "b"
    elif al_equal(nm, "uge"):
        return "ae"
    elif al_equal(nm, "ule"):
        return "be"
    elif al_equal(nm, "ugt"):
        return "a"
    elif al_equal(nm, "lt"):
        return "l"
    elif al_equal(nm, "ge"):
        return "ge"
    elif al_equal(nm, "le"):
        return "le"
    elif al_equal(nm, "gt"):
        return "g"
    elif al_equal(nm, "ovf"):
        return "o"
    else:
        return None

# Translate an Alien-S condition keyword to its negated x86-64 IR condition code for branch inversion.
def xa_sys_cc_inv(nm):
    if al_equal(nm, "eq"):
        return "ne"
    elif al_equal(nm, "ne"):
        return "e"
    elif al_equal(nm, "ult"):
        return "ae"
    elif al_equal(nm, "uge"):
        return "b"
    elif al_equal(nm, "ule"):
        return "a"
    elif al_equal(nm, "ugt"):
        return "be"
    elif al_equal(nm, "lt"):
        return "ge"
    elif al_equal(nm, "ge"):
        return "l"
    elif al_equal(nm, "le"):
        return "g"
    elif al_equal(nm, "gt"):
        return "le"
    elif al_equal(nm, "ovf"):
        return "no"
    else:
        return None

# Validate that a raw condition-code string is one of the 14 supported x86-64 Jcc/CMOVcc codes.
def xa_sys_cc_raw_p(c):
    return xa_sys_memq(c, ["o", "no", "b", "ae", "e", "ne", "be", "a", "s", "ns", "l", "ge", "le", "g"])

# ---- the single checked instruction emitter (statements and raw both go through it) ----
# operand roles: r register, i 32-bit imm, I 64-bit imm, d 32-bit displacement, s shift 0..63, t 32-bit tls offset,
# l label string, c condition-code string
def xa_sys_spec(mn):
    if al_equal(mn, "mov-rr"):
        return "rr"
    elif al_equal(mn, "mov-ri"):
        return "rI"
    elif al_equal(mn, "mov-rm"):
        return "rrd"
    elif al_equal(mn, "mov-mr"):
        return "rdr"
    elif al_equal(mn, "mov-mr8"):
        return "rdr"
    elif al_equal(mn, "movzx-rm8"):
        return "rrd"
    elif al_equal(mn, "lea-rm"):
        return "rrd"
    elif al_equal(mn, "lea-rip"):
        return "rl"
    elif al_equal(mn, "mov-rrip"):
        return "rl"
    elif al_equal(mn, "mov-rgs"):
        return "rt"
    elif al_equal(mn, "mov-gsr"):
        return "tr"
    elif al_equal(mn, "mov-rm32"):
        return "rrd"
    elif al_equal(mn, "mov-mr32"):
        return "rdr"
    elif al_truthy(xa_sys_memq(mn, ["lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"])):
        return "rdr"
    elif al_equal(mn, "ror-ri32"):
        return "rk"
    elif al_equal(mn, "bswap32"):
        return "r"
    elif al_truthy(xa_sys_memq(mn, ["mov-rx64", "mov-xr64", "movzx-rx8", "mov-xr8", "mov-rx32", "mov-xr32"])):
        return "rrr"
    else:
        return xa_sys_spec2(mn)

# Return the operand-role format string for ALU, shift, unary, and zero-operand Alien-S ops.
def xa_sys_spec2(mn):
    if al_truthy(xa_sys_memq(mn, ["add-ri", "sub-ri", "and-ri", "or-ri", "xor-ri", "cmp-ri", "test-ri"])):
        return "ri"
    elif al_truthy(xa_sys_memq(mn, [
        "add-rr",
        "sub-rr",
        "and-rr",
        "or-rr",
        "xor-rr",
        "cmp-rr",
        "test-rr",
        "imul-rr",
        "mov-rr32",
        "popcnt-rr",
        "bsf-rr",
        "bsr-rr",
        "adc-rr",
        "sbb-rr"
    ])):
        return "rr"
    elif al_truthy(xa_sys_memq(mn, ["shl-ri", "shr-ri", "sar-ri"])):
        return "rs"
    elif al_equal(mn, "imul-rri"):
        return "rri"
    elif al_equal(mn, "cmovcc"):
        return "crr"
    elif al_truthy(xa_sys_memq(mn, [
        "neg-r",
        "not-r",
        "push",
        "pop",
        "shl-rcl",
        "shr-rcl",
        "sar-rcl",
        "mul-r",
        "imul-r",
        "div-r",
        "idiv-r",
        "call-r",
        "jmp-r"
    ])):
        return "r"
    elif al_truthy(xa_sys_memq(mn, ["cqo", "syscall", "rep-movsb"])):
        return ""
    else:
        return None

# Validate one lowered operand against its single-character role code (r/i/I/d/s/k/t/l/c).
def xa_sys_arg_bad(c, a):
    if al_equal(c, "r"):
        return al_bool((not al_truthy(xa_sys_reg_p(a))))
    elif al_equal(c, "i"):
        return al_bool((not al_truthy(xa_sys_i32_p(a))))
    elif al_equal(c, "I"):
        return al_bool((not al_truthy(xa_sys_i64_p(a))))
    elif al_equal(c, "d"):
        return al_bool((not al_truthy(xa_sys_i32_p(a))))
    elif al_equal(c, "s"):
        return al_bool((not al_truthy(xa_sys_shift_p(a))))
    elif al_equal(c, "k"):
        return al_bool((not (al_truthy(xa_sys_shift_p(a)) and (a <= 31))))
    elif al_equal(c, "t"):
        return al_bool((not al_truthy(xa_sys_i32_p(a))))
    elif al_equal(c, "l"):
        return al_bool((not stringp(a)))
    elif al_equal(c, "c"):
        return al_bool((not (stringp(a) and al_truthy(xa_sys_cc_raw_p(a)))))
    else:
        return True

# Scan lowered operands against an op's spec string, returning the first failing index or nil.
def xa_sys_args_bad_at(spec, args, i):
    if (args is None):
        if al_equal(i, al_len(spec)):
            return None
        else:
            return i
    elif (i >= al_len(spec)):
        return i
    elif al_truthy(xa_sys_arg_bad(al_sub(spec, i, (i + 1)), head(args))):
        return i
    else:
        return xa_sys_args_bad_at(spec, tail(args), (i + 1))

# write class: which registers an op writes
def xa_sys_first_write_ops():
    return [
        "mov-rr",
        "mov-ri",
        "mov-rm",
        "movzx-rm8",
        "lea-rm",
        "lea-rip",
        "mov-rrip",
        "mov-rgs",
        "add-ri",
        "add-rr",
        "sub-ri",
        "sub-rr",
        "and-ri",
        "and-rr",
        "or-ri",
        "or-rr",
        "xor-ri",
        "xor-rr",
        "shl-ri",
        "shr-ri",
        "sar-ri",
        "imul-rr",
        "imul-rri",
        "neg-r",
        "not-r",
        "pop",
        "shl-rcl",
        "shr-rcl",
        "sar-rcl",
        "mov-rr32",
        "popcnt-rr",
        "bsf-rr",
        "bsr-rr",
        "mov-rx64",
        "movzx-rx8",
        "mov-rx32",
        "mov-rm32",
        "ror-ri32",
        "bswap32",
        "adc-rr",
        "sbb-rr"
    ]

# Return the list of hardware register indices (explicit and implicit) modified by an IR instruction.
def xa_sys_writes(mn, args):
    if al_truthy(xa_sys_memq(mn, xa_sys_first_write_ops())):
        return [head(args)]
    elif al_equal(mn, "cmovcc"):
        return [nth(1, args)]
    elif al_truthy(xa_sys_memq(mn, ["lock-xadd-mr", "lock-xchg-mr"])):
        return [nth(2, args)]
    elif al_equal(mn, "lock-cmpxchg-mr"):
        return [0]
    elif al_truthy(xa_sys_memq(mn, ["mul-r", "imul-r", "div-r", "idiv-r"])):
        return [0, 2]
    elif al_equal(mn, "cqo"):
        return [2]
    elif al_equal(mn, "rep-movsb"):
        return [1, 6, 7]
    elif al_equal(mn, "syscall"):
        return [0, 1, 11]
    else:
        return None

# Mark every register in a write list as modified in the Alien-S compile state.
def xa_sys_written_all(st, rs):
    if (rs is None):
        return st
    else:
        return xa_sys_written_all(xa_sys_written(st, head(rs)), tail(rs))

# Record a modified register and reject writes to rbp once a prologue/frame is active.
def xa_sys_written(st, r):
    if (al_equal(r, 5) and al_truthy(nth(9, st))):
        return xa_sys_err(st, "writes rbp inside a routine with a prologue (the frame pointer is fixed)")
    elif al_truthy(xa_sys_memq(r, nth(4, st))):
        return st
    else:
        return xa_sys_st_set(st, 4, cons(r, nth(4, st)))

# memory roles: (base-index off-index kind)
def xa_sys_memrole(mn):
    if al_equal(mn, "mov-rm"):
        return [1, 2, "load"]
    elif al_equal(mn, "movzx-rm8"):
        return [1, 2, "load"]
    elif al_equal(mn, "mov-mr"):
        return [0, 1, "store"]
    elif al_equal(mn, "mov-mr8"):
        return [0, 1, "store"]
    elif al_equal(mn, "lea-rm"):
        return [1, 2, "lea"]
    elif al_equal(mn, "mov-rm32"):
        return [1, 2, "load"]
    elif al_equal(mn, "mov-mr32"):
        return [0, 1, "store"]
    elif al_truthy(xa_sys_memq(mn, ["lock-xadd-mr", "lock-xchg-mr", "lock-cmpxchg-mr"])):
        return [0, 1, "store"]
    elif al_equal(mn, "mov-rx64"):
        return [1, None, "load"]
    elif al_equal(mn, "movzx-rx8"):
        return [1, None, "load"]
    elif al_equal(mn, "mov-xr64"):
        return [0, None, "store"]
    elif al_equal(mn, "mov-xr8"):
        return [0, None, "store"]
    elif al_equal(mn, "mov-rx32"):
        return [1, None, "load"]
    elif al_equal(mn, "mov-xr32"):
        return [0, None, "store"]
    else:
        return None

# index of a register operand whose VALUE is copied into another register / pushed
# Enforce Alien-S memory safety rules: forbid rsp stores/lea, frameless rbp stores/lea (unless caller-frame bounded), and out-of-window or indexed rbp accesses.
def xa_sys_mem_err(what, mn, args, st):
    r = xa_sys_memrole(mn)
    if (r is None):
        return None
    else:
        b = nth(nth(0, r), args)
        off = (None if (nth(1, r) is None) else nth(nth(1, r), args))
        k = nth(2, r)
        if (al_equal(b, 4) and al_equal(k, "store")):
            return (what + ": stores through rsp are rejected (the return address lives there)")
        elif (al_equal(b, 4) and al_equal(k, "lea")):
            return (what + ": lea of rsp is rejected (stack aliasing)")
        elif (al_equal(b, 5) and (nth(9, st) is None) and (al_equal(k, "store") or al_equal(k, "lea"))):
            cf = nth(xa_sys_slot_cframe(), st)
            if (cf is None):
                return (what + (
                    ": lea through rbp in a frameless routine is rejected (use prologue, frame-enter, or caller-frame)"
                    if al_equal(k, "lea")
                    else ": stores through rbp in a frameless routine are rejected (use prologue, frame-enter, or caller-frame)"
                ))
            elif (off is None):
                return (what + ": an indexed store with an rbp base in a frameless routine cannot be window-checked (rejected)")
            elif (not ((off >= head(cf)) and (off <= tail(cf)))):
                return (what + (
                    ": rbp lea offset outside the declared caller-frame window"
                    if al_equal(k, "lea")
                    else ": rbp store offset outside the declared caller-frame window"
                ))
            else:
                return None
        elif (al_equal(b, 5) and al_truthy(nth(9, st)) and (off is None)):
            return (what + ": an indexed access with an rbp base inside a frame cannot be window-checked (rejected)")
        elif (al_equal(b, 5) and
            al_truthy(nth(9, st)) and
            (not ((off <= nth(18, st)) and (off >= (0 - nth(14, st)))))):
            return (what + ": rbp offset outside the prologue's local slots (-40 .. -frame)")
        else:
            return None

# a memory operand based on rbp while no frame exists addresses the CALLER's frame: remember it (a later prologue rejects it)
def xa_sys_note_rbp(mn, args, st):
    r = xa_sys_memrole(mn)
    if ((not (r is None)) and al_equal(nth(nth(0, r), args), 5) and (nth(9, st) is None)):
        return xa_sys_st_set(st, xa_sys_slot_rbpuse(), True)
    else:
        return st

# operand index that is the destination register of OP (nil: none; implicit destinations are not operands)
def xa_sys_dest_idx(mn):
    if al_truthy(xa_sys_memq(mn, xa_sys_first_write_ops())):
        return 0
    elif al_equal(mn, "cmovcc"):
        return 1
    else:
        return None

# Recognize flag-only compare/test ops whose register reads do not copy rsp/rbp values.
def xa_sys_compare_op_p(mn):
    return xa_sys_memq(mn, ["cmp-ri", "cmp-rr", "test-ri", "test-rr"])

# STRUCTURAL rule: rsp and rbp may appear as a register operand only as the destination,
# as a memory base (the memory checks above then apply), in a compare, or (for frameless rbp) in push;
# every other read is rejected so no op can copy or combine it into another register.
def xa_sys_copy_scan(spec, args, i, mn, st):
    if (args is None):
        return None
    elif (al_equal(al_sub(spec, i, (i + 1)), "r") and
        (al_equal(head(args), 4) or
            (al_equal(head(args), 5) and (al_truthy(nth(9, st)) or (not al_equal(mn, "push"))))) and
        (not al_equal(i, xa_sys_dest_idx(mn))) and
        (not (al_truthy(xa_sys_memrole(mn)) and al_equal(i, nth(0, xa_sys_memrole(mn))))) and
        (not al_truthy(xa_sys_compare_op_p(mn)))):
        return True
    else:
        return xa_sys_copy_scan(spec, tail(args), (i + 1), mn, st)

# Return an error message if an instruction leaks rsp (or framed rbp) into another register.
def xa_sys_copy_err(what, mn, args, st):
    if al_truthy(xa_sys_copy_scan(xa_sys_spec(mn), args, 0, mn, st)):
        return (what + ": copying rsp (or rbp in a prologued routine) into another register is rejected")
    else:
        return None

# Update the tracked push/pop stack depth for push/pop ops and reject stack underflow.
def xa_sys_depth_st(mn, st):
    if al_equal(mn, "push"):
        return xa_sys_st_set(st, 15, (nth(15, st) + 1))
    elif al_equal(mn, "pop"):
        if (nth(15, st) <= 0):
            return xa_sys_err(st, "pop without a matching push")
        else:
            return xa_sys_st_set(st, 15, (nth(15, st) - 1))
    else:
        return st

# Single checked Alien-S instruction gateway enforcing spec, ranges, memory, copy, write, and push rules.
def xa_sys_emit_op(what, mn, args, st):
    spec = xa_sys_spec(mn)
    bad = (None if (spec is None) else xa_sys_args_bad_at(spec, args, 0))
    if (spec is None):
        return xa_sys_err(st, (what + ": op " + mn + " is not supported"))
    elif (not (bad is None)):
        return xa_sys_err(st, (what + ": operand " + str(bad) + " of " + mn + " is missing, out of range or has the wrong type"))
    elif (not (xa_sys_mem_err(what, mn, args, st) is None)):
        return xa_sys_err(st, xa_sys_mem_err(what, mn, args, st))
    elif (not (xa_sys_copy_err(what, mn, args, st) is None)):
        return xa_sys_err(st, xa_sys_copy_err(what, mn, args, st))
    else:
        return xa_sys_emit(xa_sys_depth_st(mn, xa_sys_written_all(xa_sys_note_rbp(mn, args, st), xa_sys_writes(mn, args))), cons(xa_op_id(mn), args))

# ---- statements ----
# Verify that the tracked push/pop stack depth is zero before a frame exit or external transfer.
def xa_sys_need_depth0(st, what):
    if al_equal(nth(15, st), 0):
        return None
    else:
        return xa_sys_err(st, (what + ": needs an empty push stack (control flow must not depend on stack contents)"))

# Resolve a register or local-alias token against the current Alien-S state environment.
def xa_sys_r(x, st):
    return xa_sys_reg_of(x, nth(3, st))

# Lower (set D (load64|load32|load8|lea P OFF)) with 32-bit displacement validation.
def xa_sys_h_set_mem(d, mn, e, st):
    p = xa_sys_r(nth(1, e), st)
    off = nth(2, e)
    if (al_equal(xa_list_len(e), 3) and (not (p is None)) and numberp(off)):
        if al_truthy(xa_sys_i32_p(off)):
            return xa_sys_emit_op(xa_sys_head(e), mn, [d, p, off], st)
        else:
            return xa_sys_err(st, (xa_sys_head(e) + ": displacement is not a 32-bit integer"))
    else:
        return xa_sys_err(st, (xa_sys_head(e) + ": expected (" + xa_sys_head(e) + " <reg> <int offset>)"))

# Lower indexed memory loads (load64x/load32x/load8x) into scaled SIB IR instructions.
def xa_sys_h_set_idx(d, mn, e, st):
    b = xa_sys_r(nth(1, e), st)
    i = xa_sys_r(nth(2, e), st)
    if (al_equal(xa_list_len(e), 3) and (not (b is None)) and (not (i is None))):
        return xa_sys_emit_op(xa_sys_head(e), mn, [d, b, i], st)
    else:
        return xa_sys_err(st, (xa_sys_head(e) + ": expected (" + xa_sys_head(e) + " <base reg> <index reg>)"))

# Lower RIP-relative symbol address/value loads (sym/sym-val) into lea-rip or mov-rrip.
def xa_sys_h_set_lbl(d, mn, e, st):
    l = xa_sys_lbl_op(nth(1, e))
    if (al_equal(xa_list_len(e), 2) and (not (l is None))):
        return xa_sys_emit_op(xa_sys_head(e), mn, [d, l], st)
    else:
        return xa_sys_err(st, (xa_sys_head(e) + ": expected a label"))

# Dispatch compound RHS expressions of (set D ...) covering loads, lea, RIP symbols, and TLS.
def xa_sys_h_set_pair(d, e, st):
    h = xa_sys_head(e)
    if al_equal(h, "load64"):
        return xa_sys_h_set_mem(d, "mov-rm", e, st)
    elif al_equal(h, "load8"):
        return xa_sys_h_set_mem(d, "movzx-rm8", e, st)
    elif al_equal(h, "lea"):
        return xa_sys_h_set_mem(d, "lea-rm", e, st)
    elif al_equal(h, "load64x"):
        return xa_sys_h_set_idx(d, "mov-rx64", e, st)
    elif al_equal(h, "load8x"):
        return xa_sys_h_set_idx(d, "movzx-rx8", e, st)
    elif al_equal(h, "load32x"):
        return xa_sys_h_set_idx(d, "mov-rx32", e, st)
    elif al_equal(h, "sym"):
        return xa_sys_h_set_lbl(d, "lea-rip", e, st)
    elif al_equal(h, "sym-val"):
        return xa_sys_h_set_lbl(d, "mov-rrip", e, st)
    elif (al_equal(h, "tls") and al_equal(xa_list_len(e), 2) and al_truthy(xa_sys_i32_p(nth(1, e)))):
        return xa_sys_emit_op("tls", "mov-rgs", [d, nth(1, e)], st)
    elif al_equal(h, "tls"):
        return xa_sys_err(st, "tls: expected (tls <32-bit integer offset>)")
    elif al_equal(h, "load32"):
        return xa_sys_h_set_mem(d, "mov-rm32", e, st)
    else:
        return xa_sys_err(st, "set: unknown expression op")

# Lower the RHS of (set D E) across 64-bit immediates, compound memory/TLS ops, and registers.
def xa_sys_h_set_expr(d, e, st):
    if (numberp(e) or f64p(e)):
        if al_truthy(xa_sys_i64_p(e)):
            return xa_sys_emit_op("set", "mov-ri", [d, e], st)
        else:
            return xa_sys_err(st, "set: immediate must be an integer in [-2^63, 2^64)")
    elif pairp(e):
        return xa_sys_h_set_pair(d, e, st)
    else:
        s = xa_sys_r(e, st)
        if (s is None):
            return xa_sys_err(st, "set: bad register name")
        else:
            return xa_sys_emit_op("set", "mov-rr", [d, s], st)

# Validate and lower an Alien-S (set <reg> <expr>) assignment statement.
def xa_sys_h_set(f, st):
    d = xa_sys_r(nth(1, f), st)
    if (not al_equal(xa_list_len(f), 3)):
        return xa_sys_err(st, "set: expected (set <reg> <expr>)")
    elif (d is None):
        return xa_sys_err(st, "set: bad register name")
    else:
        return xa_sys_h_set_expr(d, nth(2, f), st)

# Validate and lower base+disp32 stores and LOCK atomic memory updates (store64/32/8, lock-*).
def xa_sys_h_store(mn, f, st):
    p = xa_sys_r(nth(1, f), st)
    v = xa_sys_r(nth(3, f), st)
    if (not (al_equal(xa_list_len(f), 4) and (not (p is None)) and numberp(nth(2, f)) and (not (v is None)))):
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <reg> <int offset> <reg>)"))
    elif (not al_truthy(xa_sys_i32_p(nth(2, f)))):
        return xa_sys_err(st, (xa_sys_head(f) + ": displacement is not a 32-bit integer"))
    else:
        return xa_sys_emit_op(xa_sys_head(f), mn, [p, nth(2, f), v], st)

# Validate and lower indexed stores (store64x/store32x/store8x) using base and index registers.
def xa_sys_h_store_idx(mn, f, st):
    b = xa_sys_r(nth(1, f), st)
    i = xa_sys_r(nth(2, f), st)
    v = xa_sys_r(nth(3, f), st)
    if (al_equal(xa_list_len(f), 4) and (not (b is None)) and (not (i is None)) and (not (v is None))):
        return xa_sys_emit_op(xa_sys_head(f), mn, [b, i, v], st)
    else:
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <base reg> <index reg> <reg>)"))

# Validate and lower a GS-segment TLS store (tls-store <disp32> <reg>).
def xa_sys_h_tls_store(f, st):
    v = xa_sys_r(nth(2, f), st)
    if (al_equal(xa_list_len(f), 3) and al_truthy(xa_sys_i32_p(nth(1, f))) and (not (v is None))):
        return xa_sys_emit_op("tls-store", "mov-gsr", [nth(1, f), v], st)
    else:
        return xa_sys_err(st, "tls-store: expected (tls-store <32-bit integer offset> <reg>)")

# two-operand arithmetic / compare (A op= X) with a register or immediate X
def xa_sys_h_arith(mn_rr, mn_ri, write, f, st):
    d = xa_sys_r(nth(1, f), st)
    x = nth(2, f)
    rx = xa_sys_r(x, st)
    what = mn_rr
    if ((not al_equal(xa_list_len(f), 3)) or (d is None)):
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <reg> <reg|int>) with a valid register"))
    elif numberp(x):
        if al_truthy(xa_sys_i32_p(x)):
            return xa_sys_emit_op(what, mn_ri, [d, x], st)
        else:
            return xa_sys_err(st, (what + ": immediate is not a 32-bit integer"))
    elif (rx is None):
        return xa_sys_err(st, (what + ": bad register name"))
    else:
        return xa_sys_emit_op(what, mn_rr, [d, rx], st)

# Validate and lower constant-count 64-bit shift statements (shl/shr/sar) with shift in 0..63.
def xa_sys_h_shift(mn, f, st):
    d = xa_sys_r(nth(1, f), st)
    if (not (al_equal(xa_list_len(f), 3) and (not (d is None)))):
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <reg> <int 0..63>)"))
    elif (not al_truthy(xa_sys_shift_p(nth(2, f)))):
        return xa_sys_err(st, (xa_sys_head(f) + ": shift count must be an integer in 0..63"))
    else:
        return xa_sys_emit_op(xa_sys_head(f), mn, [d, nth(2, f)], st)

# Validate and lower 32-bit immediate rotate-right (ror32) with count in 0..31.
def xa_sys_h_ror32(f, st):
    d = xa_sys_r(nth(1, f), st)
    if (not (al_equal(xa_list_len(f), 3) and (not (d is None)))):
        return xa_sys_err(st, "ror32: expected (ror32 <reg> <int 0..31>)")
    elif (not (al_truthy(xa_sys_shift_p(nth(2, f))) and (nth(2, f) <= 31))):
        return xa_sys_err(st, "ror32: rotate count must be an integer in 0..31")
    else:
        return xa_sys_emit_op("ror32", "ror-ri32", [d, nth(2, f)], st)

# Validate and lower two-operand signed multiply into imul-rr or imul-rri (D = D * imm32).
def xa_sys_h_mul(f, st):
    d = xa_sys_r(nth(1, f), st)
    x = nth(2, f)
    rx = xa_sys_r(x, st)
    if ((not al_equal(xa_list_len(f), 3)) or (d is None)):
        return xa_sys_err(st, "mul: expected (mul <reg> <reg|int>)")
    elif (numberp(x) and (not al_truthy(xa_sys_i32_p(x)))):
        return xa_sys_err(st, "mul: immediate is not a 32-bit integer")
    elif numberp(x):
        return xa_sys_emit_op("mul", "imul-rri", [d, d, x], st)
    elif (rx is None):
        return xa_sys_err(st, "mul: bad register name")
    else:
        return xa_sys_emit_op("mul", "imul-rr", [d, rx], st)

# (mul3 D S IMM): D = S * IMM (imul r64, r/m64, imm32)
def xa_sys_h_mul3(f, st):
    d = xa_sys_r(nth(1, f), st)
    sr = xa_sys_r(nth(2, f), st)
    x = nth(3, f)
    if (al_equal(xa_list_len(f), 4) and
        (not (d is None)) and
        (not (sr is None)) and
        al_truthy(xa_sys_i32_p(x))):
        return xa_sys_emit_op("mul3", "imul-rri", [d, sr, x], st)
    else:
        return xa_sys_err(st, "mul3: expected (mul3 <reg> <reg> <32-bit integer>)")

# one-register statements: (neg r) (not r) (shl-cl r) ... (mul-wide r) (div r)
def xa_sys_h_reg1(mn, f, st):
    r = xa_sys_r(nth(1, f), st)
    if (al_equal(xa_list_len(f), 2) and (not (r is None))):
        return xa_sys_emit_op(xa_sys_head(f), mn, [r], st)
    else:
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <reg>)"))

# Validate and lower zero-operand Alien-S statements (cqo, syscall, rep-movsb).
def xa_sys_h_reg0(mn, f, st):
    if al_equal(xa_list_len(f), 1):
        return xa_sys_emit_op(xa_sys_head(f), mn, None, st)
    else:
        return xa_sys_err(st, (xa_sys_head(f) + ": takes no operands"))

# Validate and lower two-register Alien-S statements (adc, sbb, mov32).
def xa_sys_h_reg2(mn, f, st):
    d = xa_sys_r(nth(1, f), st)
    s = xa_sys_r(nth(2, f), st)
    if (al_equal(xa_list_len(f), 3) and (not (d is None)) and (not (s is None))):
        return xa_sys_emit_op(xa_sys_head(f), mn, [d, s], st)
    else:
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <reg> <reg>)"))

# Validate and lower conditional register move (cmov <cc> D S), rejecting ovf.
def xa_sys_h_cmov(f, st):
    cc = xa_sys_cc(xa_sys_sym_name(nth(1, f)))
    d = xa_sys_r(nth(2, f), st)
    s = xa_sys_r(nth(3, f), st)
    if (al_equal(xa_list_len(f), 4) and
        (not (cc is None)) and
        (not al_equal(xa_sys_sym_name(nth(1, f)), "ovf")) and
        (not (d is None)) and
        (not (s is None))):
        return xa_sys_emit_op("cmov", "cmovcc", [cc, d, s], st)
    else:
        return xa_sys_err(st, "cmov: expected (cmov <cc> <reg> <reg>)")

# Validate and lower (push r) and (pop r) through the depth-tracked checked emitter.
def xa_sys_h_pushpop(mn, f, st):
    r = xa_sys_r(nth(1, f), st)
    if (al_equal(xa_list_len(f), 2) and (not (r is None))):
        return xa_sys_emit_op(xa_sys_head(f), mn, [r], st)
    else:
        return xa_sys_err(st, (xa_sys_head(f) + ": expected a register"))

# Check whether an indirect call/jump form carries the trailing nogc assertion flag.
def xa_sys_flag_nogc_p(f, n):
    return (al_equal(xa_list_len(f), n) and al_equal(xa_sys_sym_name(nth((n - 1), f)), "nogc"))

# indirect (call-r r [nogc]) / (jump-r r [nogc|fatal]): the target is unknown, so it counts as GC-capable unless nogc
# Check whether an indirect jump form carries the trailing unchecked fatal assertion flag.
def xa_sys_flag_fatal_p(f):
    return (al_equal(xa_list_len(f), 3) and al_equal(xa_sys_sym_name(nth(2, f)), "fatal"))

# (jump-r r fatal): an indirect jump the author ASSERTS never returns (every target is a fatal routine); unlike the
# machine-checked fatal ABI entries this claim is NOT verified. It is the only indirect jump allowed in a frame.
def xa_sys_h_indirect(mn, f, st):
    r = xa_sys_r(nth(1, f), st)
    if (not ((not (r is None)) and
        (al_equal(xa_list_len(f), 2) or
            al_truthy(xa_sys_flag_nogc_p(f, 3)) or
            (al_equal(mn, "jmp-r") and al_truthy(xa_sys_flag_fatal_p(f)))))):
        return xa_sys_err(st, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <reg> [nogc])"))
    elif (al_equal(mn, "jmp-r") and al_truthy(nth(9, st)) and (not al_truthy(xa_sys_flag_fatal_p(f)))):
        return xa_sys_err(st, "jump-r in a routine with a prologue (use (epilogue) first, or (jump-r r fatal))")
    elif (al_equal(mn, "jmp-r") and (not (xa_sys_need_depth0(st, "jump-r") is None))):
        return xa_sys_need_depth0(st, "jump-r")
    else:
        st2 = xa_sys_emit_op(xa_sys_head(f), mn, [r], (
            st
            if (al_truthy(xa_sys_flag_nogc_p(f, 3)) or al_truthy(xa_sys_flag_fatal_p(f)))
            else xa_sys_check_gc(st, "gc", ("(" + xa_sys_head(f) + " ...) indirect target"))
        ))
        if al_equal(mn, "jmp-r"):
            return xa_sys_dead(st2)
        else:
            return st2

# a jump to an external (known-ABI) routine from a prologued routine would leave the frame without the epilogue
# a jump to ANY non-local target (an external routine, the routine's own name, an entry alias) from a prologued
# routine would leave or restart the frame without the epilogue
def xa_sys_leaves_frame_p(x, st):
    return (
        (
            stringp(x) and
            (
                al_bool((not al_truthy(xa_sys_local_p(x, st)))) and
                al_bool((not al_equal(xa_sys_abi_of(x, st), "fatal")))
            )
        )
        if al_truthy(nth(9, st))
        else None
    )

# Mark subsequent straight-line Alien-S statements unreachable until the next label or entry.
def xa_sys_dead(st):
    return xa_sys_st_set(st, 16, None)

# Validate and lower direct (call T) and (jump T), checking GC ABI, frame exit, depth, and reachability.
def xa_sys_h_call(mn, f, st):
    st0 = xa_sys_target_st(nth(1, f), st)
    o = xa_sys_target_op(nth(1, f))
    st1 = (
        xa_sys_jump_depth(st0, o, xa_sys_head(f))
        if (al_equal(mn, "jmp") and (not (o is None)) and al_equal(xa_list_len(f), 2))
        else st0
    )
    if ((not al_equal(xa_list_len(f), 2)) or (o is None)):
        return xa_sys_err(st1, (xa_sys_head(f) + ": expected (" + xa_sys_head(f) + " <target>)"))
    elif (not (nth(2, st1) is None)):
        return st1
    elif (al_equal(mn, "jmp") and al_truthy(xa_sys_leaves_frame_p(o, st))):
        return xa_sys_err(st1, "jump to an external routine from a routine with a prologue (use (epilogue) first)")
    elif al_equal(mn, "jmp"):
        return xa_sys_dead(xa_sys_emit(st1, xa_sys_op1(mn, o)))
    elif al_equal(xa_sys_abi_of(o, st1), "fatal"):
        return xa_sys_dead(xa_sys_emit(st1, xa_sys_op1(mn, o)))
    else:
        return xa_sys_emit(st1, xa_sys_op1(mn, o))

# Lower (tail-call T) as a direct jump while rejecting it inside framed routines.
def xa_sys_h_tail_call(f, st):
    if al_truthy(nth(9, st)):
        return xa_sys_err(st, "tail-call in a routine with a prologue (use (epilogue) first)")
    else:
        return xa_sys_h_call("jmp", f, st)

# Extend Alien-S condition codes with sign/nosign flag tests for (jump-if ...) statements.
def xa_sys_jcc(nm):
    if al_equal(nm, "sign"):
        return "s"
    elif al_equal(nm, "nosign"):
        return "ns"
    else:
        return xa_sys_cc(nm)

# Validate and lower conditional (jump-if <cc> T) with target ABI, depth-merge, and frame-exit checks.
def xa_sys_h_jump_if(f, st):
    cc = xa_sys_jcc(xa_sys_sym_name(nth(1, f)))
    st0 = xa_sys_target_st(nth(2, f), st)
    o = xa_sys_target_op(nth(2, f))
    st1 = (
        xa_sys_jump_depth(st0, o, "jump-if")
        if ((not (o is None)) and al_equal(xa_list_len(f), 3))
        else st0
    )
    if (not al_equal(xa_list_len(f), 3)):
        return xa_sys_err(st, "jump-if: expected (jump-if <cc> <target>)")
    elif (cc is None):
        return xa_sys_err(st, "jump-if: bad condition code")
    elif (o is None):
        return xa_sys_err(st1, "jump-if: bad target")
    elif (not (nth(2, st1) is None)):
        return st1
    elif al_truthy(xa_sys_leaves_frame_p(o, st)):
        return xa_sys_err(st1, "jump to an external routine from a routine with a prologue (use (epilogue) first)")
    else:
        return xa_sys_emit(st1, xa_sys_op2("jcc", cc, o))

# Validate and lower frameless (ret), requiring empty push stack and marking subsequent code dead.
def xa_sys_h_ret(f, st):
    if (not al_equal(xa_list_len(f), 1)):
        return xa_sys_err(st, "ret: takes no operands")
    elif al_truthy(nth(9, st)):
        return xa_sys_err(st, "ret in a routine with a prologue (use (epilogue))")
    elif (not (xa_sys_need_depth0(st, "ret") is None)):
        return xa_sys_need_depth0(st, "ret")
    else:
        return xa_sys_dead(xa_sys_emit(st, xa_sys_op0("ret")))

# Validate and lower (epilogue) for prologued GC frames, recording epilogue presence and ending reachability.
def xa_sys_h_epilogue(f, st):
    if (not al_equal(xa_list_len(f), 1)):
        return xa_sys_err(st, "epilogue: takes no operands")
    elif (nth(9, st) is None):
        return xa_sys_err(st, "epilogue without a prologue")
    elif (not al_equal(nth(18, st), -40)):
        return xa_sys_err(st, "epilogue after frame-enter (use frame-leave)")
    elif (not (xa_sys_need_depth0(st, "epilogue") is None)):
        return xa_sys_need_depth0(st, "epilogue")
    else:
        return xa_sys_dead(xa_sys_emit(xa_sys_st_set(st, 13, True), [sym("epi")]))

# (epilogue-tail T): pop the frame and jump to T (the frame-pop-then-tail-jump idiom)
def xa_sys_h_epilogue_tail(f, st):
    st1 = xa_sys_target_st(nth(1, f), st)
    o = xa_sys_target_op(nth(1, f))
    if (not (al_equal(xa_list_len(f), 2) and (not (o is None)))):
        return xa_sys_err(st1, "epilogue-tail: expected (epilogue-tail <target>)")
    elif (nth(9, st) is None):
        return xa_sys_err(st1, "epilogue-tail without a prologue")
    elif (not al_equal(nth(18, st), -40)):
        return xa_sys_err(st1, "epilogue-tail after frame-enter (use frame-leave)")
    elif al_truthy(xa_sys_local_p(o, st)):
        return xa_sys_err(st1, "epilogue-tail: the target must be outside the routine (frame code after the pop would run without a frame)")
    elif (not (xa_sys_need_depth0(st1, "epilogue-tail") is None)):
        return xa_sys_need_depth0(st1, "epilogue-tail")
    else:
        return xa_sys_dead(xa_sys_emit(xa_sys_emit(xa_sys_st_set(st1, 13, True), [sym("epinr")]), xa_sys_op1("jmp", o)))

# Reset Alien-S control-flow state to reachable at push depth 0 for a new global entry point.
def xa_sys_label_live(st):
    return xa_sys_st_set(xa_sys_st_set(st, 16, True), 15, 0)

# Stack depth across LOCAL jumps (slot (xa-sys-slot-ldepth) = ((label depth) ...)): a jump or jump-if to a local label records the push
# depth it arrives with (or must equal the depth another path recorded); the label then continues at that depth, so a
# value pushed on one path may be popped after the merge. Every path into a label must agree; any other transfer
# (external jump, tail-call, ret, epilogue, ...) still needs an empty push stack.
# Look up a local label's recorded incoming push-stack depth in the label-depth table.
def xa_sys_ld_find(tbl, l):
    if (tbl is None):
        return None
    elif al_equal(nth(0, head(tbl)), l):
        return head(tbl)
    else:
        return xa_sys_ld_find(tail(tbl), l)

# Record or verify the incoming push-stack depth for local jumps, or require depth 0 externally.
def xa_sys_jump_depth(st, o, what):
    if (not (stringp(o) and al_truthy(xa_sys_local_p(o, st)))):
        d0 = xa_sys_need_depth0(st, what)
        if (d0 is None):
            return st
        else:
            return d0
    else:
        e = xa_sys_ld_find(nth(xa_sys_slot_ldepth(), st), o)
        if (e is None):
            return xa_sys_st_set(st, xa_sys_slot_ldepth(), cons([o, nth(15, st)], nth(xa_sys_slot_ldepth(), st)))
        elif al_equal(nth(1, e), nth(15, st)):
            return st
        else:
            return xa_sys_err(st, (what + ": push depth differs from another path into " + o))

# Reconcile fallthrough and branch-target push-stack depths when defining a local label.
def xa_sys_label_depth(st, l):
    e = xa_sys_ld_find(nth(xa_sys_slot_ldepth(), st), l)
    if (e is None):
        if al_truthy(nth(16, st)):
            return xa_sys_st_set(st, xa_sys_slot_ldepth(), cons([l, nth(15, st)], nth(xa_sys_slot_ldepth(), st)))
        else:
            return xa_sys_st_set(xa_sys_st_set(st, 15, 0), xa_sys_slot_ldepth(), cons([l, 0], nth(xa_sys_slot_ldepth(), st)))
    elif (not al_truthy(nth(16, st))):
        return xa_sys_st_set(st, 15, nth(1, e))
    elif al_equal(nth(1, e), nth(15, st)):
        return st
    else:
        return xa_sys_err(st, ("label " + l + ": push depth differs from another path into it"))

# Validate and define a routine-local NAME.* label, enforcing uniqueness, naming, and depth agreement.
def xa_sys_h_label(f, st):
    l = xa_sys_lbl_op(nth(1, f))
    pfx = (nth(10, st) + ".")
    if (not (al_equal(xa_list_len(f), 2) and (not (l is None)))):
        return xa_sys_err(st, "label: expected (label \"name\")")
    elif (not al_truthy(xa_sys_prefix_p(l, pfx))):
        return xa_sys_err(st, ("label: local labels must start with " + pfx))
    elif al_truthy(xa_sys_gen_name_p(l, nth(10, st))):
        return xa_sys_err(st, ("label: " + l + " is reserved for generated labels (NAME.L<digits>)"))
    elif al_truthy(xa_sys_memq(l, nth(8, st))):
        return xa_sys_err(st, ("label: duplicate label " + l))
    else:
        st2 = xa_sys_label_depth(st, l)
        if (nth(2, st2) is None):
            return xa_sys_emit(xa_sys_st_set(xa_sys_st_set(st2, 8, cons(l, nth(8, st2))), 16, True), xa_sys_op1("label", l))
        else:
            return st2

# (entry "name"): a second GLOBAL label at the current address (e.g. rt_b_null / rt_b_not share one body)
def xa_sys_h_entry(f, st):
    l = xa_sys_lbl_op(nth(1, f))
    if (not (al_equal(xa_list_len(f), 2) and (not (l is None)))):
        return xa_sys_err(st, "entry: expected (entry \"name\")")
    elif al_equal(al_len(l), 0):
        return xa_sys_err(st, "entry: the name may not be empty")
    elif al_truthy(nth(9, st)):
        return xa_sys_err(st, "entry after a prologue is rejected (an alias would enter the frame code without a frame)")
    elif al_truthy(xa_sys_contains_loop(l, ".", 0)):
        return xa_sys_err(st, "entry: a global entry name may not contain '.'")
    elif al_truthy(xa_sys_memq(l, nth(8, st))):
        return xa_sys_err(st, ("entry: duplicate label " + l))
    elif (al_truthy(nth(16, st)) and (not (xa_sys_need_depth0(st, "entry") is None))):
        return xa_sys_need_depth0(st, "entry")
    else:
        return xa_sys_emit(xa_sys_label_live(xa_sys_st_set(st, 8, cons(l, nth(8, st)))), xa_sys_op1("label", l))

# steps (newest first) that name a label of this routine in ANY operand (jmp, jcc, call, lea-rip, mov-rrip, ...); used to keep
# frameless code before a prologue free of references into the framed region
def xa_sys_step_names_local_p(args, nm):
    if (args is None):
        return None
    elif (stringp(head(args)) and al_truthy(xa_sys_prefix_p(head(args), (nm + ".")))):
        return True
    else:
        return xa_sys_step_names_local_p(tail(args), nm)

# Detect any pre-prologue step referencing a local label so frameless prefixes stay straight-line.
def xa_sys_local_jump_before_p(steps, nm):
    if (steps is None):
        return None
    elif (pairp(head(steps)) and al_truthy(xa_sys_step_names_local_p(tail(head(steps)), nm))):
        return True
    else:
        return xa_sys_local_jump_before_p(tail(steps), nm)

# Validate and emit a GC-safe (prologue N RAW) frame setup, rejecting unsafe pre-prologue prefixes.
def xa_sys_h_prologue(f, st):
    n = nth(1, f)
    raw = nth(2, f)
    if (not (al_equal(xa_list_len(f), 3) and al_truthy(xa_sys_int_p(n)) and al_truthy(xa_sys_int_p(raw)))):
        return xa_sys_err(st, "prologue: expected (prologue <nslots> <rawbytes>)")
    elif (not al_equal(nth(17, st), 0)):
        return xa_sys_err(st, "prologue: only valid at the top level of a routine (not inside if/while/loop)")
    elif (not (nth(9, st) is None)):
        return xa_sys_err(st, "prologue must appear once (and not after frame-enter)")
    elif (not (tail(nth(8, st)) is None)):
        return xa_sys_err(st, "prologue: no label or entry may precede it (frameless code before the prologue must be straight-line)")
    elif (not al_equal(nth(15, st), 0)):
        return xa_sys_err(st, "prologue: needs an empty push stack")
    elif al_truthy(xa_sys_local_jump_before_p(nth(0, st), nth(10, st))):
        return xa_sys_err(st, "prologue: a jump, call or address-of a local label before the prologue could skip it")
    elif (not (xa_sys_clobber_bad(nth(4, st), st) is None)):
        return xa_sys_err(st, "prologue: the frameless prefix writes a callee-saved register without (clobbers ...) (the prologue would save the modified value)")
    elif (not (nth(xa_sys_slot_cframe(), st) is None)):
        return xa_sys_err(st, "prologue: incompatible with (caller-frame ...)")
    elif al_truthy(nth(xa_sys_slot_rbpuse(), st)):
        return xa_sys_err(st, "prologue: the frameless prefix addresses memory through rbp (the caller's frame; unchecked)")
    elif ((n < 3) or (n > 4096)):
        return xa_sys_err(st, "prologue: nslots must be in 3..4096")
    elif ((raw < 0) or (raw > 1048576) or (not al_equal((raw % 8), 0))):
        return xa_sys_err(st, "prologue: rawbytes must be a multiple of 8 in 0..1048576")
    else:
        return xa_sys_emit(xa_sys_st_set(xa_sys_st_set(xa_sys_st_set(st, 9, True), 14, ((8 * (n + 1)) + raw)), 18, -40), [sym("pro"), n, raw])

# (frame-enter N): the leaf frame  push rbp; mov rbp,rsp; sub rsp,N  (no saved registers, no GC marker);
# rbp-relative accesses must hit -N .. -8. Left with (frame-leave).
def xa_sys_h_frame_enter(f, st):
    n = nth(1, f)
    if (not (al_equal(xa_list_len(f), 2) and al_truthy(xa_sys_int_p(n)))):
        return xa_sys_err(st, "frame-enter: expected (frame-enter <bytes>)")
    elif (not al_equal(xa_list_len(nth(0, st)), 1)):
        return xa_sys_err(st, "frame-enter must be the first statement (and appear once)")
    elif (not (nth(xa_sys_slot_cframe(), st) is None)):
        return xa_sys_err(st, "frame-enter: incompatible with (caller-frame ...)")
    elif ((n < 8) or (n > 1048576) or (not al_equal((n % 8), 0))):
        return xa_sys_err(st, "frame-enter: bytes must be a multiple of 8 in 8..1048576")
    else:
        return xa_sys_emit(xa_sys_emit(xa_sys_emit(xa_sys_st_set(xa_sys_st_set(xa_sys_st_set(st, 9, True), 14, n), 18, -8), xa_sys_op1("push", 5)), xa_sys_op2("mov-rr", 5, 4)), xa_sys_op2("sub-ri", 4, n))

# Validate and emit the leaf-frame teardown (mov rsp,rbp; pop rbp; ret) matching frame-enter.
def xa_sys_h_frame_leave(f, st):
    if (not al_equal(xa_list_len(f), 1)):
        return xa_sys_err(st, "frame-leave: takes no operands")
    elif (not al_equal(nth(18, st), -8)):
        return xa_sys_err(st, "frame-leave without a frame-enter")
    elif (not (xa_sys_need_depth0(st, "frame-leave") is None)):
        return xa_sys_need_depth0(st, "frame-leave")
    else:
        return xa_sys_dead(xa_sys_emit(xa_sys_emit(xa_sys_emit(xa_sys_st_set(st, 13, True), xa_sys_op2("mov-rr", 4, 5)), xa_sys_op1("pop", 5)), xa_sys_op0("ret")))

# (alloca N dst): reserve N bytes of scratch below the frame and put its address in dst (the only way to take a
# stack address; the pointer's later use is NOT checked)
def xa_sys_h_alloca(f, st):
    n = nth(1, f)
    d = xa_sys_r(nth(2, f), st)
    if (not (al_equal(xa_list_len(f), 3) and al_truthy(xa_sys_int_p(n)) and (not (d is None)))):
        return xa_sys_err(st, "alloca: expected (alloca <bytes> <reg>)")
    elif (nth(9, st) is None):
        return xa_sys_err(st, "alloca: only inside a frame (prologue / frame-enter)")
    elif (al_equal(d, 4) or al_equal(d, 5)):
        return xa_sys_err(st, "alloca: the destination may not be rsp/rbp")
    elif ((n < 8) or (n > 1048576) or (not al_equal((n % 8), 0))):
        return xa_sys_err(st, "alloca: bytes must be a multiple of 8 in 8..1048576")
    else:
        return xa_sys_emit(xa_sys_emit(xa_sys_written(st, d), xa_sys_op2("sub-ri", 4, n)), xa_sys_op2("mov-rr", d, 4))

# (falls-into "name"): the routine intentionally continues into the next registered routine (no code emitted)
def xa_sys_h_falls_into(f, st):
    if (not (al_equal(xa_list_len(f), 2) and stringp(nth(1, f)))):
        return xa_sys_err(st, "falls-into: expected (falls-into \"name\")")
    elif al_truthy(nth(9, st)):
        return xa_sys_err(st, "falls-into in a routine with a frame")
    elif (not (xa_sys_need_depth0(st, "falls-into") is None)):
        return xa_sys_need_depth0(st, "falls-into")
    else:
        return xa_sys_dead(xa_sys_st_set(xa_sys_emit(st, [sym("falls"), nth(1, f)]), xa_sys_slot_falls(), nth(1, f)))

# Bind a fresh local alias name to an existing hardware register in the Alien-S environment.
def xa_sys_h_reg(f, st):
    nm = xa_sys_sym_name(nth(1, f))
    r = xa_sys_r(nth(2, f), st)
    if (al_equal(xa_list_len(f), 3) and
        (not (nm is None)) and
        (xa_sys_reg_num(nm) is None) and
        (not (r is None)) and
        (xa_sys_env_find(nth(3, st), nm) is None)):
        return xa_sys_st_set(st, 3, cons([nm, r], nth(3, st)))
    else:
        return xa_sys_err(st, "reg: expected (reg <new-name> <register>)")

# (extern "name" gc|nogc|fatal): declare an external routine's ABI BEFORE its first use. gc is conservative;
# nogc/fatal are claims that xa-sys-selftest verifies against the emitted runtime for every registered routine.
def xa_sys_h_extern(f, st):
    g = xa_sys_sym_name(nth(2, f))
    if (not al_equal(nth(17, st), 0)):
        return xa_sys_err(st, "extern: only valid at the top level of a routine (not inside if/while/loop)")
    elif (not (al_equal(xa_list_len(f), 3) and
        stringp(nth(1, f)) and
        al_truthy(xa_sys_memq(g, ["gc", "nogc", "fatal"])))):
        return xa_sys_err(st, "extern: expected (extern \"name\" gc|nogc|fatal)")
    elif (not (xa_sys_abi_static(nth(1, f)) is None)):
        return xa_sys_err(st, ("extern: " + nth(1, f) + " already has a known ABI"))
    elif al_truthy(xa_sys_local_p(nth(1, f), st)):
        return xa_sys_err(st, "extern: a local label cannot be declared extern")
    elif (not (xa_sys_abi_extern(nth(1, f), nth(12, st)) is None)):
        return xa_sys_err(st, ("extern: " + nth(1, f) + " is already declared"))
    elif al_truthy(xa_sys_memq(nth(1, f), nth(7, st))):
        return xa_sys_err(st, ("extern: " + nth(1, f) + " must be declared before its first use"))
    else:
        return xa_sys_st_set(st, 12, cons([nth(1, f), g], nth(12, st)))

# Escape hatch emitting a whitelisted straight-line IR op through the full Alien-S safety checker.
def xa_sys_h_raw(f, st):
    r = nth(1, f)
    mn = (xa_sys_head(r) if al_equal(xa_list_len(f), 2) else None)
    if (mn is None):
        return xa_sys_err(st, "raw: expected (raw (<ir-op> operand...))")
    elif ((xa_sys_spec(mn) is None) or al_equal(mn, "call-r") or al_equal(mn, "jmp-r")):
        return xa_sys_err(st, ("raw: op " + mn + " is not allowed (control flow, labels and ops the checker cannot analyse are rejected)"))
    else:
        return xa_sys_emit_op("raw", mn, tail(r), st)

# ---- structured control flow (mutually recursive with xa-sys-forms) ----
# Emit an unconditional internal jump used when lowering structured Alien-S control flow.
def xa_sys_jmp_to(l, st):
    return xa_sys_emit(st, xa_sys_op1("jmp", l))

# Emit a compiler-generated label used when lowering structured Alien-S if/while/loop constructs.
def xa_sys_lbl_at(l, st):
    return xa_sys_emit(st, xa_sys_op1("label", l))

# Emit an inverted conditional branch to skip an Alien-S if-arm or exit a while-loop.
def xa_sys_jcc_inv(c, l, st):
    return xa_sys_emit(st, xa_sys_op2("jcc", xa_sys_cc_inv(xa_sys_head(c)), l))

# Validate structured control-flow comparison shapes (cc A B), rejecting flag-only ovf.
def xa_sys_cond_ok_p(c):
    return (
        al_equal(xa_list_len(c), 3) and
        (
            al_bool((not (xa_sys_cc(xa_sys_head(c)) is None))) and
            al_bool((not al_equal(xa_sys_head(c), "ovf")))
        )
    )

# Lower a structured (cc A B) comparison condition into cmp-rr or cmp-ri.
def xa_sys_emit_cond(c, st):
    if al_truthy(xa_sys_cond_ok_p(c)):
        return xa_sys_h_arith("cmp-rr", "cmp-ri", None, cons(sym("cmp"), tail(c)), st)
    else:
        return xa_sys_err(st, "bad condition: expected (eq|ne|ult|uge|ule|ugt|lt|ge|le|gt A B)")

# Validate that an Alien-S (if cond (then ...) [(else ...)]) form has well-formed arm wrappers.
def xa_sys_if_shape_ok_p(f):
    th = nth(2, f)
    el = nth(3, f)
    n = xa_list_len(f)
    return (
        al_bool((n >= 3)) and
        (
            al_bool((n <= 4)) and
            (al_equal(xa_sys_head(th), "then") and (al_equal(n, 3) or al_equal(xa_sys_head(el), "else")))
        )
    )

# merge the two arms of an if: unreachable arms do not contribute a depth
def xa_sys_if_merge(st, r1, d1, r2, d2, d0):
    if (al_truthy(r1) and al_truthy(r2)):
        if al_equal(d1, d2):
            return xa_sys_st_set(xa_sys_st_set(st, 16, True), 15, d1)
        else:
            return xa_sys_err(st, "if: the arms leave different push depths")
    elif al_truthy(r1):
        return xa_sys_st_set(xa_sys_st_set(st, 16, True), 15, d1)
    elif al_truthy(r2):
        return xa_sys_st_set(xa_sys_st_set(st, 16, True), 15, d2)
    else:
        return xa_sys_st_set(xa_sys_st_set(st, 16, None), 15, d0)

# Lower a nested statement block while incrementing/restoring nesting depth to guard top-level-only ops.
def xa_sys_arm(forms, st):
    n0 = nth(17, st)
    return xa_sys_st_set(xa_sys_forms(forms, xa_sys_st_set(st, 17, (n0 + 1))), 17, n0)

# Lower structured Alien-S (if ...) with generated labels and merged push-depth/reachability tracking.
def xa_sys_h_if(f, st0):
    if ((xa_sys_if_shape_ok_p(f) is None) or (xa_sys_cond_ok_p(nth(1, f)) is None)):
        return xa_sys_err(st0, "if: expected (if (cc a b) (then stmt...) [(else stmt...)])")
    else:
        c = nth(1, f)
        n = nth(1, st0)
        d0 = nth(15, st0)
        lend = xa_sys_gen_label(st0, n)
        lelse = xa_sys_gen_label(st0, (n + 1))
        has_else = al_equal(xa_list_len(f), 4)
        st1 = xa_sys_st_set(st0, 1, (n + 2))
        st2 = xa_sys_emit_cond(c, st1)
        st3 = xa_sys_jcc_inv(c, (lelse if al_truthy(has_else) else lend), st2)
        st4 = xa_sys_arm(tail(nth(2, f)), st3)
        if al_truthy(has_else):
            r1 = nth(16, st4)
            d1 = nth(15, st4)
            st5 = xa_sys_st_set(xa_sys_st_set((xa_sys_jmp_to(lend, st4) if al_truthy(r1) else st4), 15, d0), 16, True)
            st6 = xa_sys_lbl_at(lelse, st5)
            st7 = xa_sys_arm(tail(nth(3, f)), st6)
            return xa_sys_if_merge(xa_sys_lbl_at(lend, st7), r1, d1, nth(16, st7), nth(15, st7), d0)
        else:
            return xa_sys_if_merge(xa_sys_lbl_at(lend, st4), nth(16, st4), nth(15, st4), True, d0, d0)

# loop stack entry: (break-label continue-label entry-depth exit-depth broke)
def xa_sys_push_loop(st, brk, cont, exit0):
    return xa_sys_st_set(st, 6, cons([brk, cont, nth(15, st), exit0, None], nth(6, st)))

# Tail-recursively replace one field in the active loop descriptor tuple.
def xa_sys_loop_upd_loop(xs, i, v, k, acc):
    if al_equal(k, i):
        return xa_sys_revapp(acc, cons(v, tail(xs)))
    else:
        return xa_sys_loop_upd_loop(tail(xs), i, v, (k + 1), cons(head(xs), acc))

# Update one field of the innermost active loop descriptor on the Alien-S loop stack.
def xa_sys_loop_upd(st, i, v):
    return xa_sys_st_set(st, 6, cons(xa_sys_loop_upd_loop(head(nth(6, st)), i, v, 0, None), tail(nth(6, st))))

# leave a loop: the body end (if reachable) must be balanced; the state after the loop is its exit state
def xa_sys_pop_loop(st, kind):
    top = head(nth(6, st))
    entry = nth(2, top)
    st1 = (
        xa_sys_err(st, "loop body leaves a net push/pop")
        if (al_truthy(nth(16, st)) and (not al_equal(nth(15, st), entry)))
        else st
    )
    st2 = xa_sys_st_set(st1, 6, tail(nth(6, st1)))
    if al_equal(kind, "while"):
        return xa_sys_st_set(xa_sys_st_set(st2, 16, True), 15, entry)
    else:
        return xa_sys_st_set(xa_sys_st_set(st2, 16, nth(4, top)), 15, (nth(3, top) if al_truthy(nth(4, top)) else entry))

# Lower structured Alien-S (while (cc A B) ...) with balanced push-depth checking.
def xa_sys_h_while(f, st0):
    if ((xa_list_len(f) < 2) or (xa_sys_cond_ok_p(nth(1, f)) is None)):
        return xa_sys_err(st0, "while: expected (while (cc a b) stmt...)")
    else:
        c = nth(1, f)
        n = nth(1, st0)
        ltop = xa_sys_gen_label(st0, n)
        lend = xa_sys_gen_label(st0, (n + 1))
        st1 = xa_sys_lbl_at(ltop, xa_sys_st_set(st0, 1, (n + 2)))
        st2 = xa_sys_jcc_inv(c, lend, xa_sys_emit_cond(c, st1))
        st3 = xa_sys_arm(tail(tail(f)), xa_sys_push_loop(st2, lend, ltop, nth(15, st2)))
        st4 = xa_sys_lbl_at(lend, xa_sys_jmp_to(ltop, st3))
        return xa_sys_pop_loop(st4, "while")

# Lower infinite Alien-S (loop ...) whose post-loop reachability depends on break/break-if exits.
def xa_sys_h_loop(f, st0):
    n = nth(1, st0)
    ltop = xa_sys_gen_label(st0, n)
    lend = xa_sys_gen_label(st0, (n + 1))
    st1 = xa_sys_lbl_at(ltop, xa_sys_st_set(st0, 1, (n + 2)))
    st2 = xa_sys_arm(tail(f), xa_sys_push_loop(st1, lend, ltop, None))
    st3 = xa_sys_lbl_at(lend, xa_sys_jmp_to(ltop, st2))
    return xa_sys_pop_loop(st3, "loop")

# record a loop exit at the current depth; all exits of one loop must agree
def xa_sys_note_exit(st, what):
    top = head(nth(6, st))
    ex = nth(3, top)
    if (al_truthy(ex) and (not al_equal(ex, nth(15, st)))):
        return xa_sys_err(st, (what + ": push depth differs from the other exits of the loop"))
    else:
        return xa_sys_loop_upd(xa_sys_loop_upd(st, 3, nth(15, st)), 4, True)

# Lower (break) and (continue) against the innermost loop while enforcing consistent exit/entry push depths.
def xa_sys_h_break(idx, f, st):
    if (not al_equal(xa_list_len(f), 1)):
        return xa_sys_err(st, (xa_sys_head(f) + ": takes no operands"))
    elif (nth(6, st) is None):
        return xa_sys_err(st, (xa_sys_head(f) + ": outside of a loop"))
    elif (al_equal(idx, 1) and (not al_equal(nth(15, st), nth(2, head(nth(6, st)))))):
        return xa_sys_err(st, "continue: push depth differs from the loop entry")
    elif al_equal(idx, 1):
        return xa_sys_dead(xa_sys_jmp_to(nth(1, head(nth(6, st))), st))
    else:
        st1 = xa_sys_note_exit(st, "break")
        return xa_sys_dead(xa_sys_jmp_to(nth(0, head(nth(6, st))), st1))

# Lower conditional loop exit (break-if (cc A B)) and record its push depth on the loop descriptor.
def xa_sys_h_break_if(f, st):
    if ((not al_equal(xa_list_len(f), 2)) or (xa_sys_cond_ok_p(nth(1, f)) is None)):
        return xa_sys_err(st, "break-if: expected (break-if (cc a b))")
    elif (nth(6, st) is None):
        return xa_sys_err(st, "break-if: outside of a loop")
    else:
        st1 = xa_sys_note_exit(st, "break-if")
        return xa_sys_emit(xa_sys_emit_cond(nth(1, f), st1), xa_sys_op2("jcc", xa_sys_cc(xa_sys_head(nth(1, f))), nth(0, head(nth(6, st)))))

# Primary Alien-S statement dispatcher covering assignments, stores, atomics, ALU, shifts, and multiplies.
def xa_sys_form_a(h, f, st):
    if al_equal(h, "set"):
        return xa_sys_h_set(f, st)
    elif al_equal(h, "store64"):
        return xa_sys_h_store("mov-mr", f, st)
    elif al_equal(h, "store8"):
        return xa_sys_h_store("mov-mr8", f, st)
    elif al_equal(h, "store32"):
        return xa_sys_h_store("mov-mr32", f, st)
    elif al_equal(h, "lock-xadd"):
        return xa_sys_h_store("lock-xadd-mr", f, st)
    elif al_equal(h, "lock-xchg"):
        return xa_sys_h_store("lock-xchg-mr", f, st)
    elif al_equal(h, "lock-cmpxchg"):
        return xa_sys_h_store("lock-cmpxchg-mr", f, st)
    elif al_equal(h, "tls-store"):
        return xa_sys_h_tls_store(f, st)
    elif al_equal(h, "store64x"):
        return xa_sys_h_store_idx("mov-xr64", f, st)
    elif al_equal(h, "store8x"):
        return xa_sys_h_store_idx("mov-xr8", f, st)
    elif al_equal(h, "store32x"):
        return xa_sys_h_store_idx("mov-xr32", f, st)
    elif al_equal(h, "add"):
        return xa_sys_h_arith("add-rr", "add-ri", True, f, st)
    elif al_equal(h, "sub"):
        return xa_sys_h_arith("sub-rr", "sub-ri", True, f, st)
    elif al_equal(h, "and"):
        return xa_sys_h_arith("and-rr", "and-ri", True, f, st)
    elif al_equal(h, "or"):
        return xa_sys_h_arith("or-rr", "or-ri", True, f, st)
    elif al_equal(h, "xor"):
        return xa_sys_h_arith("xor-rr", "xor-ri", True, f, st)
    elif al_equal(h, "cmp"):
        return xa_sys_h_arith("cmp-rr", "cmp-ri", None, f, st)
    elif al_equal(h, "test"):
        return xa_sys_h_arith("test-rr", "test-ri", None, f, st)
    elif al_equal(h, "shl"):
        return xa_sys_h_shift("shl-ri", f, st)
    elif al_equal(h, "shr"):
        return xa_sys_h_shift("shr-ri", f, st)
    elif al_equal(h, "sar"):
        return xa_sys_h_shift("sar-ri", f, st)
    elif al_equal(h, "mul"):
        return xa_sys_h_mul(f, st)
    elif al_equal(h, "mul3"):
        return xa_sys_h_mul3(f, st)
    else:
        return xa_sys_form_b(h, f, st)

# Secondary Alien-S statement dispatcher covering unary ops, wide mul/div, syscall, cmov, stack, and indirect calls.
def xa_sys_form_b(h, f, st):
    if al_equal(h, "bswap32"):
        return xa_sys_h_reg1("bswap32", f, st)
    elif al_equal(h, "ror32"):
        return xa_sys_h_ror32(f, st)
    elif al_equal(h, "neg"):
        return xa_sys_h_reg1("neg-r", f, st)
    elif al_equal(h, "not"):
        return xa_sys_h_reg1("not-r", f, st)
    elif al_equal(h, "shl-cl"):
        return xa_sys_h_reg1("shl-rcl", f, st)
    elif al_equal(h, "shr-cl"):
        return xa_sys_h_reg1("shr-rcl", f, st)
    elif al_equal(h, "sar-cl"):
        return xa_sys_h_reg1("sar-rcl", f, st)
    elif al_equal(h, "mul-wide"):
        return xa_sys_h_reg1("mul-r", f, st)
    elif al_equal(h, "imul-wide"):
        return xa_sys_h_reg1("imul-r", f, st)
    elif al_equal(h, "div"):
        return xa_sys_h_reg1("div-r", f, st)
    elif al_equal(h, "idiv"):
        return xa_sys_h_reg1("idiv-r", f, st)
    elif al_equal(h, "cqo"):
        return xa_sys_h_reg0("cqo", f, st)
    elif al_equal(h, "rep-movsb"):
        return xa_sys_h_reg0("rep-movsb", f, st)
    elif al_equal(h, "adc"):
        return xa_sys_h_reg2("adc-rr", f, st)
    elif al_equal(h, "sbb"):
        return xa_sys_h_reg2("sbb-rr", f, st)
    elif al_equal(h, "syscall"):
        return xa_sys_h_reg0("syscall", f, st)
    elif al_equal(h, "mov32"):
        return xa_sys_h_reg2("mov-rr32", f, st)
    elif al_equal(h, "cmov"):
        return xa_sys_h_cmov(f, st)
    elif al_equal(h, "push"):
        return xa_sys_h_pushpop("push", f, st)
    elif al_equal(h, "pop"):
        return xa_sys_h_pushpop("pop", f, st)
    elif al_equal(h, "call-r"):
        return xa_sys_h_indirect("call-r", f, st)
    elif al_equal(h, "jump-r"):
        return xa_sys_h_indirect("jmp-r", f, st)
    else:
        return xa_sys_form_c(h, f, st)

# Tertiary Alien-S statement dispatcher covering direct calls/jumps, labels, frames, externs, and raw ops.
def xa_sys_form_c(h, f, st):
    if al_equal(h, "jump"):
        return xa_sys_h_call("jmp", f, st)
    elif al_equal(h, "tail-call"):
        return xa_sys_h_tail_call(f, st)
    elif al_equal(h, "call"):
        return xa_sys_h_call("call", f, st)
    elif al_equal(h, "jump-if"):
        return xa_sys_h_jump_if(f, st)
    elif al_equal(h, "label"):
        return xa_sys_h_label(f, st)
    elif al_equal(h, "entry"):
        return xa_sys_h_entry(f, st)
    elif al_equal(h, "ret"):
        return xa_sys_h_ret(f, st)
    elif al_equal(h, "prologue"):
        return xa_sys_h_prologue(f, st)
    elif al_equal(h, "epilogue"):
        return xa_sys_h_epilogue(f, st)
    elif al_equal(h, "frame-enter"):
        return xa_sys_h_frame_enter(f, st)
    elif al_equal(h, "frame-leave"):
        return xa_sys_h_frame_leave(f, st)
    elif al_equal(h, "alloca"):
        return xa_sys_h_alloca(f, st)
    elif al_equal(h, "falls-into"):
        return xa_sys_h_falls_into(f, st)
    elif al_equal(h, "epilogue-tail"):
        return xa_sys_h_epilogue_tail(f, st)
    elif al_equal(h, "reg"):
        return xa_sys_h_reg(f, st)
    elif al_equal(h, "extern"):
        return xa_sys_h_extern(f, st)
    elif al_equal(h, "raw"):
        return xa_sys_h_raw(f, st)
    else:
        return xa_sys_form_d(h, f, st)

# Structured control-flow dispatcher for Alien-S if, while, loop, break, continue, and break-if.
def xa_sys_form_d(h, f, st):
    if al_equal(h, "if"):
        return xa_sys_h_if(f, st)
    elif al_equal(h, "while"):
        return xa_sys_h_while(f, st)
    elif al_equal(h, "loop"):
        return xa_sys_h_loop(f, st)
    elif al_equal(h, "break"):
        return xa_sys_h_break(0, f, st)
    elif al_equal(h, "continue"):
        return xa_sys_h_break(1, f, st)
    elif al_equal(h, "break-if"):
        return xa_sys_h_break_if(f, st)
    else:
        return xa_sys_err(st, ("unknown Alien-S op: " + ("?" if (h is None) else h)))

# Validate statement shape and reachability before dispatching an Alien-S form.
def xa_sys_form(f, st):
    h = xa_sys_head(f)
    if (h is None):
        return xa_sys_err(st, "bad statement: expected (op args...)")
    elif ((nth(16, st) is None) and (not al_equal(h, "label")) and (not al_equal(h, "entry"))):
        return xa_sys_err(st, "unreachable statement after a terminator (ret/jump/tail-call/epilogue/break/continue/fatal call)")
    else:
        return xa_sys_form_a(h, f, st)

# Sequentially lower a list of Alien-S statements, short-circuiting on the first recorded error.
def xa_sys_forms(fs, st):
    if ((fs is None) or (not (nth(2, st) is None))):
        return st
    else:
        return xa_sys_forms(tail(fs), xa_sys_form(head(fs), st))

# ---- routine header + finalisation ----
# Check whether a hardware register is already bound to an earlier Alien-S parameter alias.
def xa_sys_params_reg_used(env, r):
    if (env is None):
        return None
    elif al_equal(nth(1, head(env)), r):
        return True
    else:
        return xa_sys_params_reg_used(tail(env), r)

# Validate and build the initial parameter-to-register alias map with distinct registers and names.
def xa_sys_params(ps, env):
    if (ps is None):
        return env
    elif stringp(env):
        return env
    else:
        p = head(ps)
        nm = (xa_sys_sym_name(nth(0, p)) if (pairp(p) and al_equal(xa_list_len(p), 2)) else None)
        r = (None if (nm is None) else xa_sys_reg_num(xa_sys_sym_name(nth(1, p))))
        if ((nm is None) or (r is None)):
            return "params: expected ((name reg) ...) with a valid register name"
        elif (not (xa_sys_reg_num(nm) is None)):
            return ("params: local name shadows a machine register: " + nm)
        elif (not (xa_sys_env_find(env, nm) is None)):
            return ("params: duplicate local " + nm)
        elif al_truthy(xa_sys_params_reg_used(env, r)):
            return ("params: two locals are bound to the same register (" + nm + ")")
        else:
            return xa_sys_params(tail(ps), cons([nm, r], env))

# Convert a list of register symbols in (clobbers ...) into validated hardware register numbers.
def xa_sys_reg_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    elif (xa_sys_reg_num(xa_sys_sym_name(head(xs))) is None):
        return None
    else:
        return xa_sys_reg_list(tail(xs), cons(xa_sys_reg_num(xa_sys_sym_name(head(xs))), acc))

# Identify x86-64 callee-saved / runtime-pinned registers (rbx, rsp, rbp, r12-r15).
def xa_sys_callee_saved_p(r):
    return (
        al_equal(r, 3) or
        (al_equal(r, 4) or (al_equal(r, 5) or (al_bool((r >= 12)) and al_bool((r <= 15)))))
    )

# Detect whether a (clobbers ...) register list mistakenly names caller-saved registers.
def xa_sys_caller_saved_any(rs):
    if (rs is None):
        return None
    elif al_truthy(xa_sys_callee_saved_p(head(rs))):
        return xa_sys_caller_saved_any(tail(rs))
    else:
        return True

# leading attribute forms (result r) (clobbers r...) (may-gc); returns (state body), or (message) on error
def xa_sys_attrs(fs, st):
    h = (None if (fs is None) else xa_sys_head(head(fs)))
    if al_equal(h, "may-gc"):
        return xa_sys_attrs(tail(fs), xa_sys_st_set(st, 5, True))
    elif al_equal(h, "result"):
        if (al_equal(xa_list_len(head(fs)), 2) and
            (not (xa_sys_reg_num(xa_sys_sym_name(nth(1, head(fs)))) is None))):
            return xa_sys_attrs(tail(fs), st)
        else:
            return cons("result: bad register name", None)
    elif al_equal(h, "clobbers"):
        rs = xa_sys_reg_list(tail(head(fs)), None)
        if ((rs is None) and pairp(tail(head(fs)))):
            return cons("clobbers: bad register name", None)
        elif al_truthy(xa_sys_caller_saved_any(rs)):
            return cons("clobbers: caller-saved registers are always writable; list only rbx rsp rbp r12-r15", None)
        else:
            return xa_sys_attrs(tail(fs), xa_sys_st_set(st, 11, xa_sys_revapp(rs, nth(11, st))))
    elif al_equal(h, "caller-frame"):
        if (not al_equal(xa_list_len(head(fs)), 3)):
            return cons("caller-frame: expected (caller-frame <lo> <hi>)", None)
        else:
            lo = nth(1, head(fs))
            hi = nth(2, head(fs))
            if (not (al_truthy(xa_sys_int_p(lo)) and al_truthy(xa_sys_int_p(hi)))):
                return cons("caller-frame: expected (caller-frame <lo> <hi>)", None)
            elif ((lo < -1048576) or (hi > -40) or (lo > hi)):
                return cons("caller-frame: window must satisfy -1048576 <= lo <= hi <= -40", None)
            elif (not (nth(xa_sys_slot_cframe(), st) is None)):
                return cons("caller-frame: duplicate declaration", None)
            else:
                return xa_sys_attrs(tail(fs), xa_sys_st_set(st, xa_sys_slot_cframe(), cons(lo, hi)))
    else:
        return [st, fs]

# Find the first modified callee-saved register not permitted by (clobbers ...) or a GC prologue.
def xa_sys_clobber_bad(ws, st):
    if (ws is None):
        return None
    elif (al_truthy(xa_sys_callee_saved_p(head(ws))) and
        (not al_truthy(xa_sys_memq(head(ws), nth(11, st)))) and
        (not (al_truthy(nth(9, st)) and
            (al_equal(head(ws), 3) or al_equal(head(ws), 14) or al_equal(head(ws), 15))))):
        return head(ws)
    else:
        return xa_sys_clobber_bad(tail(ws), st)

# Find the first referenced target label neither defined locally nor declared via ABI/extern.
def xa_sys_undef_target(us, defs):
    if (us is None):
        return None
    elif al_truthy(xa_sys_memq(head(us), defs)):
        return xa_sys_undef_target(tail(us), defs)
    else:
        return head(us)

# Run end-of-routine Alien-S checks (clobbers, targets, epilogue, push depth, non-falloff) and return steps.
def xa_sys_finish(st):
    bad = xa_sys_clobber_bad(nth(4, st), st)
    und = xa_sys_undef_target(nth(7, st), nth(8, st))
    if (not (nth(2, st) is None)):
        return ["err", nth(2, st)]
    elif (not (bad is None)):
        return ["err", ("writes callee-saved register " + str(bad) + " without (clobbers ...)")]
    elif (not (und is None)):
        return ["err", ("unknown call/jump target (declare it with (extern ...)): " + und)]
    elif (al_truthy(nth(9, st)) and (nth(13, st) is None)):
        return ["err", "prologue without a matching (epilogue)"]
    elif (not al_equal(nth(15, st), 0)):
        return ["err", "unbalanced push/pop at the end of the routine"]
    elif al_truthy(nth(16, st)):
        return [
            "err",
            "the routine can fall off its end (finish with ret/jump/tail-call/epilogue/epilogue-tail/jump-r or a fatal call)"
        ]
    else:
        return ["ok", reverse(nth(0, st))]

# Emit the routine entry label, lower the body statements, and finalize Alien-S validation.
def xa_sys_run(name_op, attrs_res):
    if stringp(head(attrs_res)):
        return ["err", head(attrs_res)]
    else:
        st = head(attrs_res)
        st1 = xa_sys_emit(xa_sys_st_set(st, 8, [name_op]), xa_sys_op1("label", name_op))
        return xa_sys_finish(xa_sys_forms(nth(1, attrs_res), st1))

# Reject empty routine names or names containing '.' which would confuse local-label prefixing.
def xa_sys_name_bad_p(nm):
    return al_or(xa_sys_contains_loop(nm, ".", 0), lambda: al_equal(al_len(nm), 0))

# (xa-sys-compile name params forms) -> ("ok" steps) | ("err" message)
# the initial compile state; its length must equal xa-sys-state-size (asserted by the selftest)
def xa_sys_st0(name_op, env):
    return [
        None,
        0,
        None,
        (None if stringp(env) else env),
        None,
        None,
        None,
        None,
        None,
        None,
        name_op,
        None,
        None,
        None,
        None,
        0,
        True,
        0,
        None,
        None,
        None,
        None,
        None
    ]

# Compile and lint one Alien-S routine into ("ok" steps) or ("err" message) without touching accumulators.
def xa_sys_compile(name, params, forms):
    name_op = xa_sys_lbl_op(name)
    env = xa_sys_params(params, None)
    st0 = xa_sys_st0(name_op, env)
    if (name_op is None):
        return ["err", "sys-fn: name must be a string"]
    elif al_truthy(xa_sys_name_bad_p(name_op)):
        return ["err", "sys-fn: a routine name may not be empty or contain '.'"]
    elif stringp(env):
        return ["err", env]
    elif (not al_truthy(xa_sys_proper_p(forms))):
        return ["err", "sys-fn: malformed body"]
    else:
        return xa_sys_run(name_op, xa_sys_attrs(forms, st0))

# Expand one Alien-S marker (pro/epi/epinr/falls) or raw IR step onto an xa-asm accumulator.
def xa_sys_apply_one(s, acc):
    if al_equal(head(s), sym("pro")):
        return xa_rt_pro_with(nth(1, s), nth(2, s), acc)
    elif al_equal(head(s), sym("epi")):
        return xa_rt_epi_onto(acc)
    elif al_equal(head(s), sym("falls")):
        return acc
    elif al_equal(head(s), sym("epinr")):
        return xa_asm(acc, mov_rm(15, 5, -32), mov_rm(14, 5, -24), mov_rm(3, 5, -16), mov_rr(4, 5), pop(5))
    else:
        return cons(s, acc)

# Apply a validated list of lowered Alien-S steps onto an xa-asm instruction accumulator.
def xa_sys_apply(steps, acc):
    if (steps is None):
        return acc
    else:
        return xa_sys_apply(tail(steps), xa_sys_apply_one(head(steps), acc))

# labels this routine defines must not already exist in ACC (second definition of the same routine name etc.)
def xa_sys_acc_dup(acc, defs):
    if (acc is None):
        return None
    elif (al_equal(head(head(acc)), 0) and al_truthy(xa_sys_memq(nth(1, head(acc)), defs))):
        return nth(1, head(acc))
    else:
        return xa_sys_acc_dup(tail(acc), defs)

# Collect every label string defined in a lowered Alien-S step list for duplicate detection.
def xa_sys_step_labels(steps, acc):
    if (steps is None):
        return acc
    elif al_equal(head(head(steps)), 0):
        return xa_sys_step_labels(tail(steps), cons(nth(1, head(steps)), acc))
    else:
        return xa_sys_step_labels(tail(steps), acc)

# (xa-sys-fn-onto NAME PARAMS BODY ACC): emit one Alien-S routine onto ACC (an `xa-asm` accumulator), so it is usable
# as a step inside (xa-asm acc ...). PARAMS/BODY are DATA ('(...) or quasiquote for computed names); a malformed
# routine raises a compile error naming the routine. (A function, not a macro: macro helper sets are capped at 10000
# source elements by the compiler's sandbox guard.)
def xa_sys_emit_routine(name, params, body, acc):
    r = xa_sys_compile(name, params, body)
    if al_equal(head(r), "ok"):
        dup = xa_sys_acc_dup(acc, xa_sys_step_labels(nth(1, r), None))
        if (dup is None):
            return xa_sys_apply(nth(1, r), acc)
        else:
            raise RuntimeError(("xa-sys-fn " + str(name) + ": label already defined earlier: " + dup))
    else:
        raise RuntimeError(("xa-sys-fn " + str(name) + ": " + nth(1, r)))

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
def xa_rt_pro_with(nslots, rawb, acc):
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

# Emit a NUL-terminated 8-byte-aligned C string literal into .data under label lbl (shared by the legacy,
# portable-runtime, and AIR XAO data emitters).
def xa_rt_data_cstr(lbl, text, acc):
    return xa_asm(acc, label(lbl), ascii(text), zero_bytes(1), align8())

# Emit a labeled 64-bit integer scalar word into .data.
def xa_rt_data_q(lbl, val, acc):
    buf = xa_asm(acc, label(lbl))
    return xa_asm(buf, quad_data(val))

# Convert a 0-based local frame slot index to its negative rbp byte offset below the saved prologue registers
# (shared by the legacy code generator and the buffer-based init/quote emitters).
def xa_slot_off(slot: int) -> int:
    s8 = (slot * 8)
    return (-40 - s8)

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

# Look up a label's address/entry in the assembler label map, returning (t . val) or nil.
def xa_lbl_get(lbl, ltbl):
    if (ltbl is None):
        return None
    else:
        v = ltbl.get(lbl)
        if (v is None):
            if (lbl in ltbl):
                return cons(True, None)
            else:
                return None
        else:
            return cons(True, v)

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

# Format a 16-bit integer as four little-endian lowercase hex characters.
def xa_hex_u16(n: int) -> str:
    u = (n & 65535)
    b0 = (u & 255)
    b1 = (u >> 8)
    return (xa_hex_byte(b0) + xa_hex_byte(b1))

# Format a 32-bit integer as eight little-endian lowercase hex characters.
def xa_hex_u32(n: int) -> str:
    u = (n & 4294967295)
    lo = (u & 65535)
    hi = (u >> 16)
    return (xa_hex_u16(lo) + xa_hex_u16(hi))

# Format a 64-bit integer as sixteen little-endian lowercase hex characters.
def xa_hex_u64(n) -> str:
    lo = (n % 4294967296)
    diff = (n - lo)
    q = al_div(diff, 4294967296)
    hi = (q % 4294967296)
    return (xa_hex_u32(lo) + xa_hex_u32(hi))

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
def xa_chk_i32_lbl(n, lbl):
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
            if al_num_eq(nth(1, ins), nth(2, ins)):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
            if al_equal(nth(2, ins), 0):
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
            if ((al_num_eq(op1, 7) or al_num_eq(op1, 8)) and al_equal(nth(1, prev), nth(1, ins))):
                return cons(ins, tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 1):
            if al_num_eq(nth(1, ins), nth(2, ins)):
                return acc
            elif al_num_eq(op1, 1):
                return xa_peep_fold_movmov(prev, ins, acc)
            elif (al_num_eq(op1, 4) and al_num_eq(nth(1, prev), nth(1, ins))):
                return xa_peep_emit(ins, tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 2):
            if (al_num_eq(op1, 3) and
                al_num_eq(nth(1, prev), 5) and
                al_num_eq(nth(2, ins), 5) and
                al_num_eq(nth(2, prev), nth(3, ins))):
                return xa_peep_fold_storeload(nth(3, prev), nth(1, ins), acc)
            elif (al_num_eq(op1, 2) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_num_eq(nth(2, prev), nth(2, ins)) and
                al_num_eq(nth(3, prev), nth(3, ins)) and
                (not al_num_eq(nth(1, prev), nth(2, prev)))):
                return acc
            else:
                if al_num_eq(nth(2, ins), 5):
                    fw = xa_peep_fwd_storeload2(ins, acc)
                    if (fw is None):
                        return cons(ins, acc)
                    else:
                        return fw
                else:
                    return cons(ins, acc)
        elif al_equal(__xar_case_k, 4):
            if ((al_num_eq(op1, 4) or al_num_eq(op1, 1)) and al_num_eq(nth(1, prev), nth(1, ins))):
                return xa_peep_emit(ins, tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
            if al_equal(nth(2, ins), 0):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 19):
            if al_num_eq(op1, 18):
                return xa_peep_fold_pp(nth(1, prev), nth(1, ins), tail(acc))
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 79):
            if (al_num_eq(op1, 79) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_num_eq(nth(2, prev), nth(2, ins))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 80):
            if ((al_num_eq(op1, 79) and
                    al_num_eq(nth(1, prev), nth(2, ins)) and
                    al_num_eq(nth(2, prev), nth(1, ins))) or
                (al_num_eq(op1, 80) and
                    al_num_eq(nth(1, prev), nth(1, ins)) and
                    al_num_eq(nth(2, prev), nth(2, ins)))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 94):
            if al_num_eq(nth(1, ins), nth(2, ins)):
                return acc
            elif (al_num_eq(op1, 94) and
                ((al_num_eq(nth(1, prev), nth(2, ins)) and al_num_eq(nth(2, prev), nth(1, ins))) or
                    (al_num_eq(nth(1, prev), nth(1, ins)) and al_num_eq(nth(2, prev), nth(2, ins))))):
                return acc
            else:
                return cons(ins, acc)
        else:
            return cons(ins, acc)

# O1 peephole rule canceling back-to-back inverse or overwritten mov-rr pairs.
def xa_peep_fold_movmov(prev, ins, acc):
    p1 = nth(1, prev)
    p2 = nth(2, prev)
    i1 = nth(1, ins)
    i2 = nth(2, ins)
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

# Identify data/alignment pseudo-ops (opcodes 46..51) that must survive dead-code stripping at O2.
def xa_o2_pseudo_p(op):
    return (al_bool((op >= 46)) and al_bool((op <= 51)))

# Identify unconditional control-flow terminators (jmp, jmp-s, ret, jmp-r) that start dead-code regions at O2.
def xa_o2_term_p(op):
    return (
        al_bool(al_num_eq(op, 7)) or
        (al_bool(al_num_eq(op, 8)) or (al_bool(al_num_eq(op, 21)) or al_bool(al_num_eq(op, 60))))
    )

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
    if ((acc is None) or (not al_num_eq(nth(2, ins), 5))):
        return None
    else:
        sr = xa_peep_fwd_find(acc, nth(3, ins), 8, 0)
        if (sr is None):
            return None
        elif al_num_eq(sr, nth(1, ins)):
            return acc
        else:
            return cons([1, nth(1, ins), sr], acc)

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
    if al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176):
        return None
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163):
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

# Detect `add/sub/or/xor r, 0`: its only effect is on EFLAGS, so it is droppable only when the next real
# instruction overwrites EFLAGS without reading them (else `je`/`jo`/`setcc` would observe stale flags).
def xa_peep_dead_zero_alu_p(ins, next_ins):
    op = head(ins)
    return (
        (xa_peep_eflags_safe_next_p(next_ins) if al_equal(nth(2, ins), 0) else None)
        if (al_num_eq(op, 11) or al_num_eq(op, 12) or al_num_eq(op, 32) or al_num_eq(op, 33))
        else None
    )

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
            (al_num_eq(op2a, 2) and al_num_eq(nth(2, prev2), 5))):
            ra = nth(1, prev2)
            op1 = head(prev)
            if (al_truthy(xa_o2_overwrites_reg_p(ins, ra)) and
                (not al_num_eq(nth(1, prev), ra)) and
                (al_num_eq(op1, 142) or (not al_num_eq(nth(3, prev), ra)))):
                return xa_peep_o2_emit(ins, cons(prev, tail(tail(acc))), rem)
            else:
                return None
        else:
            return None

# Process mov-rr against immediate previous instruction in O2 peephole pass.
def xa_peep_o2_emit_mov(prev, ins, acc, rem):
    op1 = head(prev)
    if al_num_eq(op1, 1):
        return xa_peep_o2_fold_movmov(prev, ins, acc, rem)
    elif al_num_eq(op1, 14):
        return xa_peep_o2_fold_lea(prev, ins, 1, acc, rem)
    elif (al_num_eq(op1, 4) and
        al_num_eq(nth(1, prev), nth(1, ins)) and
        (not al_num_eq(nth(2, ins), nth(1, ins)))):
        return xa_peep_o2_emit(ins, tail(acc), rem)
    elif (al_num_eq(op1, 2) and
        al_num_eq(nth(2, prev), 5) and
        al_num_eq(nth(1, prev), nth(1, ins)) and
        (not al_num_eq(nth(2, ins), nth(1, ins)))):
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
    if (al_equal(nth(2, ins), 0) and
        (not (pairp(rem) and
            (al_truthy(xa_o2_overwrites_reg_p(head(rem), nth(1, ins))) or
                (al_num_eq(head(head(rem)), 1) and al_num_eq(nth(2, head(rem)), nth(1, ins)))))) and
        al_truthy(xa_peep_eflags_dead_p(rem, 3))):
        return cons([27, nth(1, ins), nth(1, ins)], acc)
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
            al_equal(nth(2, ins), 0) and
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
            if al_num_eq(nth(1, ins), nth(2, ins)):
                return acc
            elif ((not (tail(acc) is None)) and al_num_eq(head(head(tail(acc))), 1)):
                prev2 = head(tail(acc))
                ra = nth(1, prev2)
                rb = nth(2, prev2)
                i1 = nth(1, ins)
                i2 = nth(2, ins)
                if (((al_num_eq(i1, rb) and al_num_eq(i2, ra)) or (al_num_eq(i1, ra) and al_num_eq(i2, rb))) and
                    (xa_peep_op_modifies_reg_p(prev, ra) is None) and
                    (xa_peep_op_modifies_reg_p(prev, rb) is None)):
                    return acc
                else:
                    return xa_peep_o2_emit_mov(prev, ins, acc, rem)
            else:
                return xa_peep_o2_emit_mov(prev, ins, acc, rem)
        elif al_equal(__xar_case_k, 2):
            if al_num_eq(op1, 1):
                if (al_num_eq(nth(1, prev), nth(1, ins)) and al_num_eq(nth(1, prev), nth(2, ins))):
                    return xa_peep_o2_emit([2, nth(1, ins), nth(2, prev), nth(3, ins)], tail(acc), rem)
                else:
                    return xa_peep_o2_emit_copy3(prev, ins, acc, rem)
            elif al_num_eq(op1, 14):
                return xa_peep_o2_fold_lea(prev, ins, 2, acc, rem)
            elif (al_num_eq(op1, 3) and
                al_num_eq(nth(1, prev), 5) and
                al_num_eq(nth(2, ins), 5) and
                al_num_eq(nth(2, prev), nth(3, ins))):
                return xa_peep_o2_fold_storeload(nth(3, prev), nth(1, ins), acc, rem)
            elif (al_num_eq(op1, 2) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_num_eq(nth(2, prev), nth(2, ins)) and
                al_num_eq(nth(3, prev), nth(3, ins)) and
                (not al_num_eq(nth(1, prev), nth(2, prev)))):
                return acc
            else:
                ds = (
                    xa_peep_o2_dead_before_store(prev, ins, acc, rem)
                    if (al_num_eq(op1, 3) or al_num_eq(op1, 142))
                    else None
                )
                if (not (ds is None)):
                    return ds
                elif al_num_eq(nth(2, ins), 5):
                    fw = xa_peep_fwd_storeload2(ins, acc)
                    if (fw is None):
                        return cons(ins, acc)
                    else:
                        return fw
                else:
                    return cons(ins, acc)
        elif al_equal(__xar_case_k, 3):
            if (al_num_eq(op1, 1) and
                al_num_eq(nth(3, ins), nth(1, prev)) and
                (not al_num_eq(nth(1, prev), nth(2, prev)))):
                return cons([3, nth(1, ins), nth(2, ins), nth(2, prev)], acc)
            elif (al_num_eq(op1, 2) and
                al_num_eq(nth(2, prev), 5) and
                al_num_eq(nth(1, ins), 5) and
                al_num_eq(nth(1, prev), nth(3, ins)) and
                al_num_eq(nth(3, prev), nth(2, ins)) and
                (not al_num_eq(nth(1, prev), 5))):
                return acc
            elif (al_num_eq(op1, 3) and
                al_num_eq(nth(1, prev), 5) and
                al_num_eq(nth(1, ins), 5) and
                al_num_eq(nth(2, prev), nth(2, ins))):
                return xa_peep_o2_emit(ins, tail(acc), rem)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 4):
            if al_num_eq(op1, 14):
                return xa_peep_o2_fold_lea(prev, ins, 4, acc, rem)
            elif (al_num_eq(op1, 4) and al_num_eq(nth(1, prev), nth(1, ins))):
                return xa_peep_o2_emit(ins, tail(acc), rem)
            elif al_num_eq(op1, 1):
                if al_num_eq(nth(1, prev), nth(1, ins)):
                    return xa_peep_o2_emit(ins, tail(acc), rem)
                else:
                    return xa_peep_o2_emit_copy3(prev, ins, acc, rem)
            elif (al_num_eq(op1, 2) and al_num_eq(nth(2, prev), 5) and al_num_eq(nth(1, prev), nth(1, ins))):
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
            if (al_equal(nth(2, ins), 0) and al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                return acc
            elif (al_num_eq(op1, 11) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                sum_2 = (nth(2, prev) + nth(2, ins))
                if al_equal(sum_2, 0):
                    return tail(acc)
                elif al_truthy(xa_i32_fits(sum_2)):
                    return xa_peep_o2_emit([11, nth(1, ins), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 12):
            if (al_equal(nth(2, ins), 0) and al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                return acc
            elif (al_num_eq(op1, 12) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                sum_2 = (nth(2, prev) + nth(2, ins))
                if al_equal(sum_2, 0):
                    return tail(acc)
                elif al_truthy(xa_i32_fits(sum_2)):
                    return xa_peep_o2_emit([12, nth(1, ins), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 14):
            if al_num_eq(op1, 1):
                if (al_num_eq(nth(1, prev), nth(1, ins)) and al_num_eq(nth(1, prev), nth(2, ins))):
                    return xa_peep_o2_emit([14, nth(1, ins), nth(2, prev), nth(3, ins)], tail(acc), rem)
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
                return xa_peep_o2_fold_pp(nth(1, prev), nth(1, ins), tail(acc), rem)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 31):
            if (al_num_eq(op1, 31) and al_num_eq(nth(1, prev), nth(1, ins))):
                k = (nth(2, prev) & nth(2, ins))
                return xa_peep_o2_emit([31, nth(1, ins), k], tail(acc), rem)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 34):
            if al_equal(nth(2, ins), 0):
                return acc
            elif (al_num_eq(op1, 34) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                k1 = nth(2, prev)
                k2 = nth(2, ins)
                sum_2 = (k1 + k2)
                if ((k1 > 0) and (k1 < 64) and (k2 > 0) and (k2 < 64) and (sum_2 < 64)):
                    return xa_peep_o2_emit([34, nth(1, ins), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 36):
            if al_equal(nth(2, ins), 0):
                return acc
            elif (al_num_eq(op1, 36) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                k1 = nth(2, prev)
                k2 = nth(2, ins)
                sum_2 = (k1 + k2)
                if ((k1 > 0) and (k1 < 64) and (k2 > 0) and (k2 < 64) and (sum_2 < 64)):
                    return xa_peep_o2_emit([36, nth(1, ins), sum_2], tail(acc), rem)
                else:
                    return cons(ins, acc)
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 35):
            if al_equal(nth(2, ins), 0):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            if (al_equal(nth(2, ins), 0) and al_truthy(xa_peep_eflags_safe_next_p(xa_peep_next_real_ins(rem)))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 79):
            if (al_num_eq(op1, 79) and
                al_num_eq(nth(1, prev), nth(1, ins)) and
                al_num_eq(nth(2, prev), nth(2, ins))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 80):
            if ((al_num_eq(op1, 79) and
                    al_num_eq(nth(1, prev), nth(2, ins)) and
                    al_num_eq(nth(2, prev), nth(1, ins))) or
                (al_num_eq(op1, 80) and
                    al_num_eq(nth(1, prev), nth(1, ins)) and
                    al_num_eq(nth(2, prev), nth(2, ins)))):
                return acc
            else:
                return cons(ins, acc)
        elif al_equal(__xar_case_k, 94):
            if (al_num_eq(op1, 94) and
                ((al_num_eq(nth(1, prev), nth(2, ins)) and al_num_eq(nth(2, prev), nth(1, ins))) or
                    (al_num_eq(nth(1, prev), nth(1, ins)) and al_num_eq(nth(2, prev), nth(2, ins))))):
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
            al_num_eq(nth(2, prev), nth(1, prev2)) and
            (not al_num_eq(nth(1, prev), nth(2, prev))) and
            al_truthy(xa_o2_overwrites_reg_p(ins, nth(1, prev2)))):
            rc = nth(1, prev)
            if (al_num_eq(op2a, 1) and al_num_eq(rc, nth(2, prev2))):
                return xa_peep_o2_emit(ins, tail(tail(acc)), rem)
            else:
                return xa_peep_o2_emit(ins, cons(xa_peep_o2_copy3_rewrite(prev2, rc), tail(tail(acc))), rem)
        elif (al_truthy(xa_peep_o2_alu_ri_p(op2a)) and
            al_num_eq(nth(2, prev), nth(1, prev2)) and
            (not al_num_eq(nth(1, prev), nth(2, prev))) and
            (not (tail(tail(acc)) is None)) and
            al_truthy(xa_o2_overwrites_reg_p(ins, nth(1, prev2)))):
            prev3 = head(tail(tail(acc)))
            if (al_num_eq(head(prev3), 1) and
                al_num_eq(nth(1, prev3), nth(1, prev2)) and
                al_num_eq(nth(2, prev3), nth(1, prev))):
                return xa_peep_o2_emit(ins, cons([op2a, nth(1, prev), nth(2, prev2)], tail(tail(tail(acc)))), rem)
            else:
                return cons(ins, acc)
        else:
            return cons(ins, acc)
    else:
        return cons(ins, acc)

# O2 peephole rule canceling redundant/inverse mov-rr pairs or delegating to 3-instruction copy folding.
def xa_peep_o2_fold_movmov(prev, ins, acc, rem):
    p1 = nth(1, prev)
    p2 = nth(2, prev)
    i1 = nth(1, ins)
    i2 = nth(2, ins)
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

# Canonicalize zero-offset (lea-rm dst src 0) into (mov-rr dst src) so O2 copy folds apply.
def xa_peep_o2_norm_lea(ins):
    if (al_num_eq(head(ins), 14) and al_num_eq(nth(3, ins), 0)):
        return [1, nth(1, ins), nth(2, ins)]
    else:
        return ins

# Tail-recursively run one O2 pass combining dead-code elimination, jump threading, and peephole folding.
def xa_peep_o2_loop(xs, acc, ftbl, dead, chg):
    if (xs is None):
        return cons(reverse(acc), chg)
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
            if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80):
                a1 = xa_peep_o2_emit(orig, acc, r1)
                return xa_peep_o2_loop(r1, a1, ftbl, None, (
                    chg
                    if al_truthy(chg)
                    else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                ))
            elif al_equal(__xar_case_k, 1):
                if al_num_eq(nth(1, orig), nth(2, orig)):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(orig, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 14):
                i0 = ([1, nth(1, orig), nth(2, orig)] if al_num_eq(nth(3, orig), 0) else orig)
                if (al_num_eq(head(i0), 1) and al_num_eq(nth(1, i0), nth(2, i0))):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(i0, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (al_eq(i0, orig) and pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 36):
                if al_equal(nth(2, orig), 0):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(orig, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 35):
                if al_equal(nth(2, orig), 0):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, None, chg)
            elif al_equal(__xar_case_k, 94):
                if al_num_eq(nth(1, orig), nth(2, orig)):
                    return xa_peep_o2_loop(r1, acc, ftbl, None, True)
                else:
                    a1 = xa_peep_o2_emit(orig, acc, r1)
                    return xa_peep_o2_loop(r1, a1, ftbl, None, (
                        chg
                        if al_truthy(chg)
                        else al_bool((not (pairp(a1) and al_eq(head(a1), orig) and al_eq(tail(a1), acc))))
                    ))
            elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
                ti = (orig if (ftbl is None) else xa_o2_thread_inst(orig, ftbl))
                nchg = (chg if al_truthy(chg) else al_bool((not al_eq(ti, orig))))
                return xa_peep_o2_loop(r1, cons(ti, acc), ftbl, True, nchg)
            elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
                ti = (orig if (ftbl is None) else xa_o2_thread_inst(orig, ftbl))
                nchg = (chg if al_truthy(chg) else al_bool((not al_eq(ti, orig))))
                return xa_peep_o2_loop(r1, cons(ti, acc), ftbl, None, nchg)
            elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60):
                return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, True, chg)
            else:
                return xa_peep_o2_loop(r1, cons(orig, acc), ftbl, None, chg)

# Runs one `-O2` IR peephole/jump-threading/DCE pass and returns `(insts . changed-p)` so `xa-peephole-o2` skips redundant passes.
def xa_peep_o2_pass_chg(insts):
    ftbl = xa_o2_build_fwd_loop(insts, None, 0)
    if al_eq(ftbl, sym("xa-need-norm")):
        n = xa_norm_insts_loop(insts, None)
        ftbl2 = xa_o2_build_fwd_loop(n, None, 0)
        return xa_peep_o2_loop(n, None, ftbl2, None, None)
    else:
        return xa_peep_o2_loop(insts, None, ftbl, None, None)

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
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 141):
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
    elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176):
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

# Copy the forward state with field k replaced.
def xa_gcd_st(st, k, v):
    return map_put(st, k, v)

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

# Push instruction chunks unchanged onto a reversed accumulator.
def xa_gcd_push_chunks(chunks, acc):
    if (chunks is None):
        return acc
    else:
        return xa_gcd_push_chunks(tail(chunks), xa_rev_prepend(head(chunks), acc))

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

# Format a zero-displacement scaled SIB [base + idx*scale] operand in Intel-syntax GAS assembly.
def xa_gas_idxmem(base: int, idx: int, scale: int) -> str:
    return xa_gas_idxmem_disp(base, idx, scale, 0)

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

# Render a zero-displacement indexed SIB memory load in Intel-syntax GAS.
def xa_gas_rx(pfx, rname, mid, base, idx, sc):
    return xa_gas_rx_disp(pfx, rname, mid, base, idx, sc, 0)

# Render a zero-displacement indexed SIB memory store in Intel-syntax GAS.
def xa_gas_xr(pfx, base, idx, sc, rname):
    return xa_gas_xr_disp(pfx, base, idx, sc, 0, rname)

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

# Compute the zero-displacement indexed SIB ModR/M+SIB(+disp8 for rbp/r13) byte length.
def xa_idx_tail_len(base: int) -> int:
    return xa_idx_disp_tail_len(base, 0)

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
    elif al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160):
        if ((nth(1, ins) >= 8) or (nth(2, ins) >= 8)):
            return 5
        else:
            return 4
    elif al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176):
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

# Add 1 to an instruction tail size (Stage-0 sizing helper).
def xa_sz_plus1(n):
    return al_wrap((1 + n))

# Add 2 to an instruction tail size (Stage-0 sizing helper).
def xa_sz_plus2(n):
    return al_wrap((2 + n))

# Add 3 to an instruction tail size (Stage-0 sizing helper).
def xa_sz_plus3(n):
    return al_wrap((3 + n))

# Add 4 to an instruction tail size (Stage-0 sizing helper).
def xa_sz_plus4(n):
    return al_wrap((4 + n))

# Return encoded byte size of push imm (2 bytes for i8, 5 bytes for i32).
def xa_pushi_size(imm):
    if al_truthy(xa_i8_fits(imm)):
        return 2
    else:
        return 5

# Test whether an indexed IR opcode is a store (41/43/45) rather than a load.
def xa_op_is_xr(op):
    return (al_bool(al_num_eq(op, 41)) or (al_bool(al_num_eq(op, 43)) or al_bool(al_num_eq(op, 45))))

# Compute zero-displacement indexed load/store byte size by selecting the base register operand.
def xa_idx_size_pick(ins, op):
    if al_truthy(xa_op_is_xr(op)):
        return al_wrap((2 + xa_idx_tail_len(nth(1, ins))))
    else:
        return al_wrap((2 + xa_idx_tail_len(nth(2, ins))))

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

# Alias delegating to xa-inst-size for exact instruction sizing.
def xa_inst_size_clean(ins, pos):
    return xa_inst_size(ins, pos)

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

# Pack a REX.W register-register encoding directly; its prefix and ModR/M fields already fit in one byte.
def xa_enc_rr_word(opc: int, dst: int, src: int) -> int:
    rex = xa_rex_w1(xa_reg_hi(src), xa_reg_hi(dst))
    mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst))
    return (216172782113783808 | (rex | (al_wrap((opc << 8)) | al_wrap((mrm << 16)))))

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
    else:
        return xa_enc_unary_raw(op, nth(1, ins), acc)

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

# Encode scalar f64 movsd memory load or store with 0xF2 prefix.
def xa_enc_movsdmem_raw(opc2, xmm, base, disp, acc):
    return xa_enc_pfx_xmem_raw(242, opc2, xmm, base, disp, acc)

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

# Encode 32-bit xor r32, r32 zero-idiom helper (currently unused by movri-raw to keep sizing simple).
def xa_enc_movri_zero(hi, dlo, acc):
    mrm = xa_modrm(3, dlo, dlo)
    if al_equal(hi, 1):
        return cons(xa_pk3(69, 49, mrm), acc)
    else:
        return cons(xa_pk2(49, mrm), acc)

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

# Encode zero-displacement indexed byte load movzx r64, byte ptr [base + idx].
def xa_enc_movzx_idx_raw(r, base, idx, acc):
    return xa_enc_movzx_idx_disp_raw(r, base, idx, 0, acc)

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

# Encode zero-displacement scaled SIB indexed load/store/lea.
def xa_enc_idxop_raw(w, opc, r, base, idx, sc, acc):
    return xa_enc_idxop_disp_raw(w, opc, r, base, idx, sc, 0, acc)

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

# Assembler pass 1: walk an IR stream computing exact section size and recording label virtual addresses.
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
            return xa_pass1_loop(rest, al_wrap((pos + xa_inst_size(ins, pos))), vbase, tbl)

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

# Assemble a static ELF64 binary by reusing a pre-relaxed runtime prefix chunk for fast incremental builds.
def xa_emit_elf_pfx(pfx, ucode, udata, bsssize):
    vbase = 4194304
    codeoff = 176
    rtrcode = head(pfx)
    rtend = nth(1, pfx)
    rttbl = nth(2, pfx)
    rtdata = nth(3, pfx)
    urel = xa_relax_code_chunk(ucode, rtend, vbase, rttbl)
    codeend = head(urel)
    tbl1 = nth(1, urel)
    urcode = nth(2, urel)
    dataoff = xa_page_align(codeend)
    datavaddr = (vbase + dataoff)
    p1rd = xa_pass1_loop(rtdata, 0, datavaddr, tbl1)
    rtdsz = head(p1rd)
    p1ud = xa_pass1_loop(udata, rtdsz, datavaddr, tail(p1rd))
    datasz = head(p1ud)
    tbl2 = tail(p1ud)
    bsspad = xa_align8_pad(datasz)
    bssvaddr = ((datavaddr + datasz) + bsspad)
    tbl3 = xa_lbl_put("xa_bss_base", bssvaddr, tbl2)
    entry = xa_lookup_label("_start", tbl3)
    dmemsz = ((datasz + bsspad) + bsssize)
    r0 = xa_push_elf_ehdr_raw(entry, None)
    r1 = xa_push_elf_phdr_raw(5, 0, vbase, codeend, codeend, r0)
    r2 = xa_push_elf_phdr_raw(6, dataoff, datavaddr, datasz, dmemsz, r1)
    r3a = xa_pass2_raw_loop(rtrcode, codeoff, vbase, tbl3, r2)
    r3 = xa_pass2_raw_loop(urcode, rtend, vbase, tbl3, r3a)
    padlen = (dataoff - codeend)
    r4 = xa_push_zeros_raw(padlen, r3)
    r5a = xa_pass2_raw_loop(rtdata, 0, datavaddr, tbl3, r4)
    r5 = xa_pass2_raw_loop(udata, rtdsz, datavaddr, tbl3, r5a)
    chunks = reverse(r5)
    totbytes = (dataoff + datasz)
    return cons(totbytes, chunks)

# Assemble code/data/bss into (totbytes . packed-chunks) ready for direct binary ELF output.
def xa_emit_elf_packed(codeinsts, datainsts, bsssize):
    core = xa_emit_elf_core(codeinsts, datainsts, bsssize)
    return cons(nth(1, core), head(core))

# Seed an assembler label map from an association list of host runtime symbol addresses for JIT linking.
def xa_build_sym_tbl_loop(alist, tbl):
    if (alist is None):
        return tbl
    else:
        ent = head(alist)
        return xa_build_sym_tbl_loop(tail(alist), xa_lbl_put(head(ent), tail(ent), tbl))

# Assemble W^X JIT code+page-aligned data at jitvbase against host symbols, returning entry/globals addresses.
def xa_emit_jit_packed(ucode, udata, symalist, jitvbase):
    seedtbl = xa_build_sym_tbl_loop(symalist, None)
    urel = xa_relax_code_chunk(ucode, 0, jitvbase, seedtbl)
    codeend = head(urel)
    tbl1 = nth(1, urel)
    urcode = nth(2, urel)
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
    r1 = xa_pass2_raw_loop(urcode, 0, jitvbase, tbl2, None)
    padlen = (dataoff - codeend)
    r2 = xa_push_zeros_raw(padlen, r1)
    r3 = xa_pass2_raw_loop(dnorm, 0, datavaddr, tbl2, r2)
    chunks = reverse(r3)
    totbytes = (dataoff + datasz)
    return [totbytes, dataoff, initaddr, expaddr, gsaddr, geaddr, chunks]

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

# Streaming pass-2 instruction encoder deferring forward rel32/RIP references as patch pairs.
def xa_stream_enc_inst(ins, vaddr, lbls, acc):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 7):
        return xa_stream_enc_rel5(233, nth(1, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 9):
        return xa_stream_enc_rel5(232, nth(1, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 5):
        return xa_stream_enc_jcc(nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 15):
        return xa_stream_enc_ripop(141, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 16):
        return xa_stream_enc_ripop(139, nth(1, ins), nth(2, ins), vaddr, lbls, acc)
    elif al_equal(__xar_case_k, 17):
        return xa_stream_enc_ripop(137, nth(2, ins), nth(1, ins), vaddr, lbls, acc)
    else:
        return xa_enc_inst_raw(ins, vaddr, lbls, acc)

# Tail-recursively encode one relaxed IR chunk in streaming mode onto the shared chunk accumulator.
def xa_stream_pass2_loop(insts, pos, vbase, lbls, acc):
    if (insts is None):
        return acc
    else:
        ins = head(insts)
        sz = xa_inst_size(ins, pos)
        va = al_wrap((vbase + pos))
        nacc = xa_stream_enc_inst(ins, va, lbls, acc)
        return xa_stream_pass2_loop(tail(insts), al_wrap((pos + sz)), vbase, lbls, nacc)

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

# Fused pass-1 scan over one function's numeric IR that sizes instructions and records compact label,
# relaxable-branch, and align events in 5 registers (`meta` packs hasbr|acnt<<1|nlbls<<21); returns `nil`
# if symbolic opcodes require normalization.
def xa_stream_pass1_align_fn(insts, pos, run, evts, meta):
    if (insts is None):
        return [pos, run, evts, (meta >> 21), al_bool((not al_num_eq((meta & 1), 0)))]
    else:
        ins = head(insts)
        rest = tail(insts)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            lbl = head(tail(ins))
            pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575))
            return xa_stream_pass1_align_fn(rest, pos, 0, cons(cons(al_wrap((run << 6)), cons(pa, lbl)), evts), al_wrap((meta + 2097152)))
        elif al_equal(__xar_case_k, 1):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 3)), al_wrap((run + 3)), evts, meta)
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
            t1 = tail(ins)
            t2 = tail(t1)
            bl = (head(t2) & 7)
            disp = head(tail(t2))
            sib = (1 if al_num_eq(bl, 4) else 0)
            sz = (al_wrap((3 + sib)) if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))) else (al_wrap((4 + sib)) if ((disp >= -128) and (disp <= 127)) else al_wrap((7 + sib))))
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39):
            t1 = tail(ins)
            bl = (head(t1) & 7)
            disp = head(tail(t1))
            sib = (1 if al_num_eq(bl, 4) else 0)
            sz = (al_wrap((3 + sib)) if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))) else (al_wrap((4 + sib)) if ((disp >= -128) and (disp <= 127)) else al_wrap((7 + sib))))
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
        elif al_equal(__xar_case_k, 4):
            t1 = tail(ins)
            sz = xa_movri_size(head(t1), head(tail(t1)))
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
        elif al_equal(__xar_case_k, 5):
            lbl = head(tail(tail(ins)))
            pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575))
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 6)), 0, cons(cons((al_wrap((run << 6)) | 5), cons(pa, lbl)), evts), (meta | 1))
        elif al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 68) or al_equal(__xar_case_k, 75):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 2)), al_wrap((run + 2)), evts, meta)
        elif al_equal(__xar_case_k, 7):
            lbl = head(tail(ins))
            pa = xa_pack_pos_acnt(pos, ((meta >> 1) & 1048575))
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 5)), 0, cons(cons((al_wrap((run << 6)) | 7), cons(pa, lbl)), evts), (meta | 1))
        elif al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 93):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 5)), al_wrap((run + 5)), evts, meta)
        elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            imm = head(tail(tail(ins)))
            sz = (4 if ((imm >= -128) and (imm <= 127)) else 7)
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
        elif al_equal(__xar_case_k, 13):
            t1 = tail(ins)
            sz = xa_testri_size(head(t1), head(tail(t1)))
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 7)), al_wrap((run + 7)), evts, meta)
        elif al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 19):
            sz = (2 if (head(tail(ins)) >= 8) else 1)
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
        elif al_equal(__xar_case_k, 21):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 1)), al_wrap((run + 1)), evts, meta)
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 3)), al_wrap((run + 3)), evts, meta)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + 4)), al_wrap((run + 4)), evts, meta)
        elif al_equal(__xar_case_k, 51):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + xa_align16_pad(pos))), 0, cons((al_wrap((run << 6)) | 51), evts), al_wrap((meta + 2)))
        elif al_equal(__xar_case_k, 50):
            return xa_stream_pass1_align_fn(rest, al_wrap((pos + xa_align8_pad(pos))), 0, cons((al_wrap((run << 6)) | 50), evts), al_wrap((meta + 2)))
        else:
            if numberp(op):
                sz = xa_inst_size(ins, pos)
                return xa_stream_pass1_align_fn(rest, al_wrap((pos + sz)), al_wrap((run + sz)), evts, meta)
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
            t1 = tail(ins)
            dst = head(t1)
            src = head(tail(t1))
            rex = xa_rex_w1(xa_reg_hi(src), xa_reg_hi(dst))
            mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113818880 | (rex | al_wrap((mrm << 16)))), acc))
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14):
            t1 = tail(ins)
            t2 = tail(t1)
            r = head(t1)
            base = head(t2)
            disp = head(tail(t2))
            opc8 = (35584 if al_num_eq(op, 2) else 36096)
            hdr = (xa_rex_w1(xa_reg_hi(r), xa_reg_hi(base)) | opc8)
            rl = xa_reg_lo(r)
            bl = xa_reg_lo(base)
            hassib = al_bool(al_num_eq(bl, 4))
            if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))):
                h3 = (hdr | al_wrap((xa_modrm(0, rl, bl) << 16)))
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376755691520 | h3), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | h3), acc))
            elif ((disp >= -128) and (disp <= 127)):
                h3 = (hdr | al_wrap((xa_modrm(1, rl, bl) << 16)))
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970793619456 | (h3 | al_wrap(((disp & 255) << 32)))), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151711744 | (h3 | al_wrap(((disp & 255) << 24)))), acc))
            else:
                d32 = (xa_chk_i32(disp, "mem32") & 4294967295)
                h3 = (hdr | al_wrap((xa_modrm(2, rl, bl) << 16)))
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
            hdr = (xa_rex_rb((1 if al_truthy(is3) else 0), xa_reg_hi(r), xa_reg_hi(base)) | opc8)
            rl = xa_reg_lo(r)
            bl = xa_reg_lo(base)
            hassib = al_bool(al_num_eq(bl, 4))
            if (al_num_eq(disp, 0) and (not al_num_eq(bl, 5))):
                h3 = (hdr | al_wrap((xa_modrm(0, rl, bl) << 16)))
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376755691520 | h3), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | h3), acc))
            elif ((disp >= -128) and (disp <= 127)):
                h3 = (hdr | al_wrap((xa_modrm(1, rl, bl) << 16)))
                if al_truthy(hassib):
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 5)), gtbl, ltbl, brflags, cons((360287970793619456 | (h3 | al_wrap(((disp & 255) << 32)))), acc))
                else:
                    return xa_stream_fn_pass2_loop(rest, al_wrap((va + 4)), gtbl, ltbl, brflags, cons((288230376151711744 | (h3 | al_wrap(((disp & 255) << 24)))), acc))
            else:
                d32 = (xa_chk_i32(disp, "mem32") & 4294967295)
                h3 = (hdr | al_wrap((xa_modrm(2, rl, bl) << 16)))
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
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons(xa_pk2(65, opb), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(xa_pk1(opb), acc))
        elif al_equal(__xar_case_k, 19):
            r = head(tail(ins))
            hi = xa_reg_hi(r)
            opb = al_wrap((88 + xa_reg_lo(r)))
            if al_num_eq(hi, 1):
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 2)), gtbl, ltbl, brflags, cons(xa_pk2(65, opb), acc))
            else:
                return xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(xa_pk1(opb), acc))
        elif al_equal(__xar_case_k, 21):
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 1)), gtbl, ltbl, brflags, cons(xa_pk1(195), acc))
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
            t1 = tail(ins)
            dst = head(t1)
            src = head(tail(t1))
            opc = xa_alu_rr_opcode(op)
            rex = xa_rex_w1(xa_reg_hi(src), xa_reg_hi(dst))
            mrm = xa_modrm(3, xa_reg_lo(src), xa_reg_lo(dst))
            return xa_stream_fn_pass2_loop(rest, al_wrap((va + 3)), gtbl, ltbl, brflags, cons((216172782113783808 | (rex | (al_wrap((opc << 8)) | al_wrap((mrm << 16))))), acc))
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

# Worker resolving one `(el . tbl)` chunk-relocation task in parallel.
def xa_stream_resolve_chunk_task(task):
    return xa_stream_resolve_chunk(head(task), tail(task))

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

# Reverse the streaming chunk accumulator while substituting pre-resolved chunk vectors and patching scalar rel32 refs.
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
            return xa_stream_resolve_par_loop(tail(revacc), tbl, res_vec, al_wrap((vidx + 1)), cons(al_at(res_vec, vidx), out))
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

# Finalize a streaming assembler session with .data/.bss layout, ELF64 headers, and relocation patching; a non-nil
# `note-desc` adds the AIR JIT capability PT_NOTE (the stream must then start at `xa-elf-air-jit-code-off`).
def xa_stream_finish_elf_opts(sst, rtdata, udata, bsssize, note_desc):
    vbase = 4194304
    codeend = head(sst)
    tbl1 = nth(1, sst)
    codeacc = nth(2, sst)
    rtnorm = xa_norm_insts(rtdata)
    unorm = xa_norm_insts(udata)
    dataoff = xa_page_align(codeend)
    datavaddr = (vbase + dataoff)
    p1rd = xa_pass1_loop(rtnorm, 0, datavaddr, tbl1)
    rtdsz = head(p1rd)
    p1ud = xa_pass1_loop(unorm, rtdsz, datavaddr, tail(p1rd))
    datasz = head(p1ud)
    tbl2 = tail(p1ud)
    bsspad = xa_align8_pad(datasz)
    bssvaddr = ((datavaddr + datasz) + bsspad)
    tbl3 = xa_lbl_put("xa_bss_base", bssvaddr, tbl2)
    entry = xa_lookup_label("_start", tbl3)
    dmemsz = ((datasz + bsspad) + bsssize)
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

# Finalize a streaming assembler session into a plain 2-PHDR static ELF64 image.
def xa_stream_finish_elf(sst, rtdata, udata, bsssize):
    return xa_stream_finish_elf_opts(sst, rtdata, udata, bsssize, None)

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

# Assemble code/data/bss into an xa-elfres record containing the full hex-encoded ELF64 image.
def xa_emit_elf_hex(codeinsts, datainsts, bsssize):
    core = xa_emit_elf_core(codeinsts, datainsts, bsssize)
    fullhex = xa_chunks_to_hex_loop(head(core), None)
    return make_xa_elfres(fullhex, nth(1, core), nth(2, core), nth(3, core), nth(4, core))

