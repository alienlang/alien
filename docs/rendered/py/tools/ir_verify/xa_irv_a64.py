# [Alien pure view (python) | 86 fns, 0 structs | 4 effectful]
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Return true when `x` is a fixnum integer (not a float or BigInt).
# local
def xav_a64_fx_p(x) -> bool:
    return fixnump(x)

# Return true when `r` is a valid AArch64 register index in `0..31`.
# local
def xav_a64_reg31_p(r) -> bool:
    return ((al_bool((r >= 0)) and al_bool((r <= 31))) if al_truthy(fixnump(r)) else None)

# Return true when `r` is a valid non-SP/XZR GPR index in `0..30`.
# local
def xav_a64_gpr30_p(r) -> bool:
    return ((al_bool((r >= 0)) and al_bool((r <= 30))) if al_truthy(fixnump(r)) else None)

# Return true when `cc` is a valid ARMv8 condition code string.
# local
def xav_a64_cc_p(cc) -> bool:
    return (
        stringp(cc) and
        (
            al_equal(cc, "eq") or
            (
                al_equal(cc, "e") or
                (
                    al_equal(cc, "ne") or
                    (
                        al_equal(cc, "cs") or
                        (
                            al_equal(cc, "hs") or
                            (
                                al_equal(cc, "ae") or
                                (
                                    al_equal(cc, "cc") or
                                    (
                                        al_equal(cc, "lo") or
                                        (
                                            al_equal(cc, "b") or
                                            (
                                                al_equal(cc, "mi") or
                                                (
                                                    al_equal(cc, "s") or
                                                    (
                                                        al_equal(cc, "pl") or
                                                        (
                                                            al_equal(cc, "ns") or
                                                            (
                                                                al_equal(cc, "vs") or
                                                                (
                                                                    al_equal(cc, "o") or
                                                                    (
                                                                        al_equal(cc, "vc") or
                                                                        (
                                                                            al_equal(cc, "no") or
                                                                            (
                                                                                al_equal(cc, "hi") or
                                                                                (
                                                                                    al_equal(cc, "a") or
                                                                                    (
                                                                                        al_equal(cc, "ls") or
                                                                                        (
                                                                                            al_equal(cc, "be") or
                                                                                            (
                                                                                                al_equal(cc, "ge") or
                                                                                                (
                                                                                                    al_equal(cc, "lt") or
                                                                                                    (
                                                                                                        al_equal(cc, "l") or
                                                                                                        (al_equal(cc, "gt") or (al_equal(cc, "g") or (al_equal(cc, "le") or al_equal(cc, "al"))))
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

# Return true when `op` is a forbidden privileged, exception, system-register, PAC/BTI, or cache-maintenance mnemonic.
def xav_a64_priv_op_p(op) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("svc")) or al_equal(__xar_case_k, sym("hvc")) or al_equal(__xar_case_k, sym("smc")) or al_equal(__xar_case_k, sym("eret")) or al_equal(__xar_case_k, sym("msr")) or al_equal(__xar_case_k, sym("mrs")) or al_equal(__xar_case_k, sym("msr-tpidr")) or al_equal(__xar_case_k, sym("mrs-tpidr")) or al_equal(__xar_case_k, sym("mrs-ctr-el0")) or al_equal(__xar_case_k, sym("mrs-cntvct")) or al_equal(__xar_case_k, sym("dc-cvau")) or al_equal(__xar_case_k, sym("dc-zva")) or al_equal(__xar_case_k, sym("dc-civac")) or al_equal(__xar_case_k, sym("dc-cvac")) or al_equal(__xar_case_k, sym("ic-ivau")) or al_equal(__xar_case_k, sym("ic-iallu")) or al_equal(__xar_case_k, sym("sys")) or al_equal(__xar_case_k, sym("sysl")) or al_equal(__xar_case_k, sym("at")) or al_equal(__xar_case_k, sym("tlbi")) or al_equal(__xar_case_k, sym("paciasp")) or al_equal(__xar_case_k, sym("autiasp")) or al_equal(__xar_case_k, sym("pacibsp")) or al_equal(__xar_case_k, sym("autibsp")) or al_equal(__xar_case_k, sym("pacia")) or al_equal(__xar_case_k, sym("autia")) or al_equal(__xar_case_k, sym("pacib")) or al_equal(__xar_case_k, sym("autib")) or al_equal(__xar_case_k, sym("bti")) or al_equal(__xar_case_k, sym("retaa")) or al_equal(__xar_case_k, sym("retab")) or al_equal(__xar_case_k, sym("braa")) or al_equal(__xar_case_k, sym("brab")) or al_equal(__xar_case_k, sym("blraa")) or al_equal(__xar_case_k, sym("blrab")) or al_equal(__xar_case_k, sym("xpaclri")):
        return True
    else:
        return None

# Return true when `arr` is an encodable NEON arrangement for vector opcode `op`.
# local
def xav_a64_v_arr_p(op, arr) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-fcmgt")):
        return (al_eq(arr, sym("s2")) or (al_eq(arr, sym("s4")) or al_eq(arr, sym("d2"))))
    elif al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")):
        return (
            al_eq(arr, sym("b8")) or
            (
                al_eq(arr, sym("b16")) or
                (
                    al_eq(arr, sym("h4")) or
                    (al_eq(arr, sym("h8")) or (al_eq(arr, sym("s2")) or al_eq(arr, sym("s4"))))
                )
            )
        )
    elif al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")):
        return (
            al_eq(arr, sym("b8")) or
            (
                al_eq(arr, sym("b16")) or
                (al_eq(arr, sym("h4")) or (al_eq(arr, sym("h8")) or al_eq(arr, sym("s4"))))
            )
        )
    elif al_equal(__xar_case_k, sym("v-orr")):
        return (al_eq(arr, sym("b8")) or al_eq(arr, sym("b16")))
    else:
        return (
            al_eq(arr, sym("b8")) or
            (
                al_eq(arr, sym("b16")) or
                (
                    al_eq(arr, sym("h4")) or
                    (
                        al_eq(arr, sym("h8")) or
                        (al_eq(arr, sym("s2")) or (al_eq(arr, sym("s4")) or al_eq(arr, sym("d2"))))
                    )
                )
            )
        )

# Return the element bit-width for a NEON arrangement symbol, or 0 if invalid.
# local
def xav_a64_v_ebits(arr) -> int:
    __xar_case_k = arr
    if al_equal(__xar_case_k, sym("b8")) or al_equal(__xar_case_k, sym("b16")):
        return 8
    elif al_equal(__xar_case_k, sym("h4")) or al_equal(__xar_case_k, sym("h8")):
        return 16
    elif al_equal(__xar_case_k, sym("s2")) or al_equal(__xar_case_k, sym("s4")):
        return 32
    elif al_equal(__xar_case_k, sym("d2")):
        return 64
    else:
        return 0

# Return true when `idx` is a valid lane index for `ebits`-bit elements inside a 128-bit NEON register.
# local
def xav_a64_v_lane_p(ebits: int, idx) -> bool:
    return (
        (
            al_bool((idx >= 0)) and
            al_bool((idx <= (lambda __xar_k: (15 if al_equal(__xar_k, 8) else (7 if al_equal(__xar_k, 16) else (3 if al_equal(__xar_k, 32) else (1 if al_equal(__xar_k, 64) else -1)))))(ebits)))
        )
        if al_truthy(fixnump(idx))
        else None
    )

# Return scaled byte alignment for a scaled AArch64 load/store mnemonic.
# local
def xav_a64_mem_scale(op) -> int:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("str-d")):
        return 8
    elif al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("str-s")):
        return 4
    elif al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("ldrsh-x")):
        return 2
    elif al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("str-q")):
        return 16
    else:
        return 1

# Validate operands for AArch64 instruction group 1 (ALU, bitfield, select, scalar/vector memory).
# local
def xav_a64_chk_inst_g1(ins: list[Any], fn_name: str, idx: int, op) -> str:
    n = xav_list_len(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("lbl")):
        if (al_num_eq(n, 2) and (not (nth(1, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid lbl")
    elif al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movk")) or al_equal(__xar_case_k, sym("movn")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_fx_p(nth(2, ins))) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 65535) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 3)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid movw operand")
    elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("cnt-8b")) or al_equal(__xar_case_k, sym("addv-8b")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("stlr-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("tst-r")):
        if (al_num_eq(n, 3) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid 2-reg operand")
    elif al_equal(__xar_case_k, sym("stlxr-x")) or al_equal(__xar_case_k, sym("stlxr-w")) or al_equal(__xar_case_k, sym("stlxr-h")) or al_equal(__xar_case_k, sym("stlxr-b")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            (not al_num_eq(nth(1, ins), nth(3, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid stlxr operand")
    elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-ext")) or al_equal(__xar_case_k, sym("sub-ext")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("crc32cb")) or al_equal(__xar_case_k, sym("crc32ch")) or al_equal(__xar_case_k, sym("crc32cw")) or al_equal(__xar_case_k, sym("crc32cx")) or al_equal(__xar_case_k, sym("v-sha256h")) or al_equal(__xar_case_k, sym("v-sha256h2")) or al_equal(__xar_case_k, sym("v-sha256su1")) or al_equal(__xar_case_k, sym("casal-x")) or al_equal(__xar_case_k, sym("casal-w")) or al_equal(__xar_case_k, sym("casal-h")) or al_equal(__xar_case_k, sym("casal-b")) or al_equal(__xar_case_k, sym("ldaddal-x")) or al_equal(__xar_case_k, sym("ldaddal-w")) or al_equal(__xar_case_k, sym("ldaddal-h")) or al_equal(__xar_case_k, sym("ldaddal-b")) or al_equal(__xar_case_k, sym("swpal-x")) or al_equal(__xar_case_k, sym("swpal-w")) or al_equal(__xar_case_k, sym("swpal-h")) or al_equal(__xar_case_k, sym("swpal-b")) or al_equal(__xar_case_k, sym("ldsetal-x")) or al_equal(__xar_case_k, sym("ldsetal-w")) or al_equal(__xar_case_k, sym("ldclral-x")) or al_equal(__xar_case_k, sym("ldclral-w")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid 3-reg operand")
    elif al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= 0) and
            (nth(4, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid shifted 3-reg operand")
    elif al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid shifted cmp/tst operand")
    elif al_equal(__xar_case_k, sym("msub")) or al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fmsub-s")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_reg31_p(nth(4, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid 4-reg operand")
    elif al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("subs-i12")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 4095)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid imm12 operand")
    elif al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmn-i12")):
        if (al_num_eq(n, 3) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_fx_p(nth(2, ins))) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 4095)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid cmp-i operand")
    elif al_equal(__xar_case_k, sym("ccmp-i")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_fx_p(nth(2, ins))) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 31) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 15) and
            al_truthy(xav_a64_cc_p(nth(4, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid ccmp-i operand")
    elif al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")):
        lim = (31 if al_eq(op, sym("ror-i32")) else 63)
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= lim)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid rotate operand")
    elif al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm0")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_gpr30_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 63) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= 0) and
            (nth(4, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid logical bitmask operand (rd=31 writes sp)")
    elif al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 63) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= 0) and
            (nth(4, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid bitfield operand")
    elif al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_fx_p(nth(2, ins))) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 63) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid tst-bm operand")
    elif al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")) or al_equal(__xar_case_k, sym("fcsel-d")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_cc_p(nth(4, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid csel operand")
    elif al_equal(__xar_case_k, sym("cset")):
        if (al_num_eq(n, 3) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_cc_p(nth(2, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid cset operand")
    else:
        return xav_a64_chk_inst_g2(ins, fn_name, idx, op, n)

# Validate operands for AArch64 instruction group 2 (loads/stores, pairs, branches, barriers, NEON).
# local
def xav_a64_chk_inst_g2(ins: list[Any], fn_name: str, idx: int, op, n: int) -> str:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("stur-q")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= -256) and
            (nth(3, ins) <= 255)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid unscaled mem simm9 operand")
    elif al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("str-q")):
        sc = xav_a64_mem_scale(op)
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= al_wrap((4095 * sc))) and
            al_num_eq((nth(3, ins) % sc), 0)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid scaled mem operand")
    elif al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("str-rq")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (al_num_eq(nth(4, ins), 0) or al_num_eq(nth(4, ins), 1))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid reg-offset mem operand")
    elif al_equal(__xar_case_k, sym("stp-pre")):
        if (not (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= -64) and
            (nth(4, ins) <= 63))):
            return (fn_name + "@" + str(idx) + ": invalid stp-pre operand")
        elif (not al_num_eq(nth(3, ins), 31)):
            return (fn_name + "@" + str(idx) + ": forbidden stp-pre writeback on non-sp base x" + str(nth(3, ins)))
        else:
            return ""
    elif al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= -64) and
            (nth(4, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid stp pair operand")
    elif al_equal(__xar_case_k, sym("ldp-post")):
        if (not (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= -64) and
            (nth(4, ins) <= 63))):
            return (fn_name + "@" + str(idx) + ": invalid ldp-post operand")
        elif (not al_num_eq(nth(3, ins), 31)):
            return (fn_name + "@" + str(idx) + ": forbidden ldp-post writeback on non-sp base x" + str(nth(3, ins)))
        else:
            return ""
    elif al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= -64) and
            (nth(4, ins) <= 63)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid ldp pair operand")
    elif al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bl")):
        if (al_num_eq(n, 2) and (not (nth(1, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": missing branch target")
    elif al_equal(__xar_case_k, sym("bcond")):
        if (al_num_eq(n, 3) and al_truthy(xav_a64_cc_p(nth(1, ins))) and (not (nth(2, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid bcond operand")
    elif al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")):
        if (al_num_eq(n, 3) and al_truthy(xav_a64_gpr30_p(nth(1, ins))) and (not (nth(2, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid cbz/cbnz operand")
    elif al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_gpr30_p(nth(1, ins))) and
            al_truthy(xav_a64_fx_p(nth(2, ins))) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 63) and
            (not (nth(3, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid tbz/tbnz operand")
    elif al_equal(__xar_case_k, sym("adr-lbl")):
        if (al_num_eq(n, 3) and al_truthy(xav_a64_reg31_p(nth(1, ins))) and (not (nth(2, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid adr-lbl operand")
    elif al_equal(__xar_case_k, sym("adr-lbl-add")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_gpr30_p(nth(1, ins))) and
            (not (nth(2, ins) is None)) and
            al_truthy(xav_a64_fx_p(nth(3, ins))) and
            (nth(3, ins) >= 0) and
            (nth(3, ins) <= 7)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid adr-lbl-add operand")
    elif al_equal(__xar_case_k, sym("adr-ldr-x")):
        if (al_num_eq(n, 3) and al_truthy(xav_a64_gpr30_p(nth(1, ins))) and (not (nth(2, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid adr-ldr-x operand")
    elif al_equal(__xar_case_k, sym("adr-str-x")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_gpr30_p(nth(2, ins))) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            (not (nth(3, ins) is None))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid adr-str-x operand")
    elif al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("blr")):
        if (al_num_eq(n, 2) and al_truthy(xav_a64_gpr30_p(nth(1, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid indirect branch operand")
    elif al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("dmb-ish")) or al_equal(__xar_case_k, sym("dmb-oshld")) or al_equal(__xar_case_k, sym("dmb-osh")) or al_equal(__xar_case_k, sym("dsb-ish")) or al_equal(__xar_case_k, sym("dsb-sy")) or al_equal(__xar_case_k, sym("isb")) or al_equal(__xar_case_k, sym("yield")) or al_equal(__xar_case_k, sym("clrex")):
        if al_num_eq(n, 1):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": unexpected operand on nullary op")
    elif al_equal(__xar_case_k, sym("align32")):
        if (al_num_eq(n, 1) and al_num_eq(idx, 0)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": align32 is only allowed at function entry (index 0)")
    elif al_equal(__xar_case_k, sym("brk")):
        if (al_num_eq(n, 2) and al_truthy(xav_a64_fx_p(nth(1, ins))) and al_num_eq(nth(1, ins), 0)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid brk immediate")
    elif al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-cmgt")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-fcmgt")) or al_equal(__xar_case_k, sym("v-orr")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_v_arr_p(op, nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_reg31_p(nth(4, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON 3-reg operand")
    elif al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")) or al_equal(__xar_case_k, sym("v-rev32")) or al_equal(__xar_case_k, sym("v-sha256su0")):
        if (al_num_eq(n, 3) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON 2-reg operand")
    elif al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-dup-gpr")):
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_v_arr_p(op, nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON 2-reg-arr operand")
    elif al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_v_arr_p(op, nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_fx_p(nth(4, ins))) and
            (nth(4, ins) >= 1) and
            (nth(4, ins) <= xav_a64_v_ebits(nth(1, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON shift operand")
    elif al_equal(__xar_case_k, sym("v-dup-elt")):
        if (al_num_eq(n, 5) and
            al_truthy(xav_a64_v_arr_p(op, nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_reg31_p(nth(3, ins))) and
            al_truthy(xav_a64_v_lane_p(xav_a64_v_ebits(nth(1, ins)), nth(4, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON dup-elt operand")
    elif al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")):
        eb = (lambda __xar_k: (8 if al_equal(__xar_k, sym("v-umov-b")) or al_equal(__xar_k, sym("v-smov-b")) else (16 if al_equal(__xar_k, sym("v-umov-h")) or al_equal(__xar_k, sym("v-smov-h")) else (32 if al_equal(__xar_k, sym("v-dup-s")) or al_equal(__xar_k, sym("v-umov-s")) or al_equal(__xar_k, sym("v-smov-s")) else 64))))(op)
        if (al_num_eq(n, 4) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_reg31_p(nth(2, ins))) and
            al_truthy(xav_a64_v_lane_p(eb, nth(3, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON lane operand")
    elif al_equal(__xar_case_k, sym("v-movi0")):
        if (al_num_eq(n, 2) and al_truthy(xav_a64_reg31_p(nth(1, ins)))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid NEON movi0 operand")
    elif al_equal(__xar_case_k, sym("fmov-di")):
        if (al_num_eq(n, 3) and
            al_truthy(xav_a64_reg31_p(nth(1, ins))) and
            al_truthy(xav_a64_fx_p(nth(2, ins))) and
            (nth(2, ins) >= 0) and
            (nth(2, ins) <= 255)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": invalid fmov immediate operand")
    else:
        return (fn_name + "@" + str(idx) + ": unknown or disallowed AArch64 opcode: " + str(op))

# Validate one symbolic AArch64 instruction for privileged opcodes, standalone `brk`, and operand legality.
def xav_a64_check_inst_op(ins, fn_name: str, idx: int, prev_trap_bl: bool) -> str:
    if (not pairp(ins)):
        return (fn_name + "@" + str(idx) + ": non-list AArch64 instruction")
    elif al_truthy(xav_a64_priv_op_p(head(ins))):
        return (fn_name + "@" + str(idx) + ": forbidden privileged/system instruction: " + str(head(ins)))
    elif (al_eq(head(ins), sym("brk")) and (not al_truthy(prev_trap_bl))):
        return (fn_name + "@" + str(idx) + ": forbidden standalone brk instruction outside trap stub")
    else:
        return xav_a64_chk_inst_g1(ins, fn_name, idx, head(ins))

# Return true when `lbl` names an intra-function local block or trampoline label.
def xav_a64_local_lbl_p(lbl) -> bool:
    if al_truthy(fixnump(lbl)):
        return True
    elif (not stringp(lbl)):
        return None
    elif ((al_len(lbl) >= 2) and al_truthy(string_eq_at(lbl, 0, ".L"))):
        return True
    elif ((al_len(lbl) >= 5) and
        (al_truthy(string_eq_at(lbl, 0, "xjta_")) or
            al_truthy(string_eq_at(lbl, 0, "xjtd_")) or
            al_truthy(string_eq_at(lbl, 0, "xjtb_")))):
        return True
    else:
        return None

# Return true when `lbl` names a static data/table/closure object that must never be jumped or called directly.
# local
def xav_a64_data_lbl_p(lbl) -> bool:
    if (not stringp(lbl)):
        return None
    else:
        return al_or(
            xav_str_starts_with_p(lbl, "xjtbl_"),
            lambda: al_or(
                xav_str_starts_with_p(lbl, "xstr_"),
                lambda: al_or(
                    xav_str_starts_with_p(lbl, "xraw_"),
                    lambda: al_or(
                        xav_str_starts_with_p(lbl, "xglb_"),
                        lambda: al_or(
                            xav_str_starts_with_p(lbl, "xbig_"),
                            lambda: al_or(
                                xav_str_starts_with_p(lbl, "xsym_"),
                                lambda: al_or(
                                    xav_str_starts_with_p(lbl, "xquo_"),
                                    lambda: al_or(
                                        xav_str_starts_with_p(lbl, "xf64_"),
                                        lambda: al_or(
                                            xav_str_starts_with_p(lbl, "xclo_"),
                                            lambda: al_or(
                                                xav_str_starts_with_p(lbl, "xrt_"),
                                                lambda: al_or(xav_str_starts_with_p(lbl, "rt_clo_"), lambda: xav_str_starts_with_p(lbl, "rt_acr_clo_"))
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

# Return true when `lbl` is a noreturn runtime trap or unwind label (never wildcarding `rt_sb_`, since
# `rt_sandbox_tick` and `rt_sb_chk_cap` return normally).
def xav_a64_trap_lbl_p(lbl) -> bool:
    return (
        al_or(
            xav_trap_label_p(lbl),
            lambda: al_or(
                xav_str_starts_with_p(lbl, "rt_err_"),
                lambda: (
                    al_equal(lbl, "rt_sb_stack_err") or
                    (
                        al_equal(lbl, "rt_sb_cap_err") or
                        (
                            al_equal(lbl, "rt_sandbox_fuel_err") or
                            (
                                al_equal(lbl, "rt_prim_oob") or
                                (
                                    al_equal(lbl, "rt_div_zero") or
                                    (
                                        al_equal(lbl, "rt_fx_ovf") or
                                        (
                                            al_equal(lbl, "rt_type_err") or
                                            (
                                                al_equal(lbl, "rt_gc_oom") or
                                                (
                                                    al_equal(lbl, "rt_fatal_str") or
                                                    (
                                                        al_equal(lbl, "rt_bad_ret") or
                                                        (
                                                            al_equal(lbl, "rt_error") or
                                                            (al_equal(lbl, "rt_b_error") or al_equal(lbl, "rt_unwind_return"))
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
        if stringp(lbl)
        else None
    )

# Check call/tail-branch target `tgt` against Tier A and Tier B (`--strict-unpriv`) runtime/module policies.
def xav_a64_target_policy_err(tgt, fn_entries: XaiStrSet, strict_p: bool, fn_name: str, idx: int) -> str:
    if (not stringp(tgt)):
        return (fn_name + "@" + str(idx) + ": invalid non-string external target: " + str(tgt))
    elif al_truthy(xav_a64_data_lbl_p(tgt)):
        return (fn_name + "@" + str(idx) + ": forbidden transfer to data/closure label: " + tgt)
    elif al_truthy(xav_str_starts_with_p(tgt, "rt_")):
        if (not al_truthy(xav_amir_rt_callable_p(tgt))):
            return (fn_name + "@" + str(idx) + ": non-user-callable runtime routine: " + tgt)
        elif (al_truthy(strict_p) and (not al_truthy(xav_amir_rt_strict_unpriv_p(tgt)))):
            return (fn_name + "@" + str(idx) + ": forbidden effectful runtime routine under --strict-unpriv: " + tgt)
        else:
            return ""
    elif (al_truthy(strict_p) and (not (tgt in fn_entries))):
        return (fn_name + "@" + str(idx) + ": forbidden cross-unit call/jump under --strict-unpriv: " + tgt)
    else:
        return ""

# Check `adr-lbl` / `adr-lbl-add` target `lbl` against Tier B `--strict-unpriv` closure and cross-unit policies.
# local
def xav_a64_adr_policy_err(lbl, fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str, idx: int) -> str:
    if (not stringp(lbl)):
        if (al_truthy(fixnump(lbl)) and (xav_lbl_key(lbl) in local_lbls)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": adr-lbl references undefined local label: " + str(lbl))
    elif al_truthy(xav_a64_local_lbl_p(lbl)):
        if (lbl in local_lbls):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": adr-lbl references undefined local label: " + lbl)
    elif (al_truthy(strict_p) and (not al_truthy(xav_amir_clo_strict_unpriv_p(lbl)))):
        return (fn_name + "@" + str(idx) + ": forbidden adr-lbl of effectful builtin closure under --strict-unpriv: " + lbl)
    elif (al_truthy(strict_p) and
        (al_truthy(xav_str_starts_with_p(lbl, "xfn_")) or
            al_truthy(xav_str_starts_with_p(lbl, "std_xfn:"))) and
        (not (lbl in fn_entries))):
        return (fn_name + "@" + str(idx) + ": forbidden cross-unit code address under --strict-unpriv: " + lbl)
    else:
        return ""

# Return the bitmask of GPRs `0..30` written by `ins` (excluding `sp=31`, including `stp-pre`/`ldp-post` base
# writeback and `bl`/`blr` caller-saved `x0..x17` + `x30`).
# local
def xav_a64_gpr_write_mask(ins: list[Any]) -> int:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("align32")) or al_equal(__xar_case_k, sym("dmb-ish")) or al_equal(__xar_case_k, sym("dmb-oshld")) or al_equal(__xar_case_k, sym("dmb-osh")) or al_equal(__xar_case_k, sym("dsb-ish")) or al_equal(__xar_case_k, sym("dsb-sy")) or al_equal(__xar_case_k, sym("isb")) or al_equal(__xar_case_k, sym("yield")) or al_equal(__xar_case_k, sym("clrex")) or al_equal(__xar_case_k, sym("brk")) or al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-sp")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmn-i12")) or al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("str-d")) or al_equal(__xar_case_k, sym("str-s")) or al_equal(__xar_case_k, sym("str-q")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")) or al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")) or al_equal(__xar_case_k, sym("stp-q-off")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("stlr-b")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcsel-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fmsub-s")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("cnt-8b")) or al_equal(__xar_case_k, sym("addv-8b")) or al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-cmgt")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-fcmgt")) or al_equal(__xar_case_k, sym("v-orr")) or al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")) or al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")) or al_equal(__xar_case_k, sym("v-dup-gpr")) or al_equal(__xar_case_k, sym("v-dup-elt")) or al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-movi0")) or al_equal(__xar_case_k, sym("fmov-di")) or al_equal(__xar_case_k, sym("v-rev32")) or al_equal(__xar_case_k, sym("v-sha256h")) or al_equal(__xar_case_k, sym("v-sha256h2")) or al_equal(__xar_case_k, sym("v-sha256su0")) or al_equal(__xar_case_k, sym("v-sha256su1")):
        return 0
    elif al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("blr")):
        return (262143 | xav_bit(30))
    elif al_equal(__xar_case_k, sym("stp-pre")):
        rb = nth(3, ins)
        if (rb < 31):
            return xav_bit(rb)
        else:
            return 0
    elif al_equal(__xar_case_k, sym("ldp-post")):
        r1 = nth(1, ins)
        r2 = nth(2, ins)
        rb = nth(3, ins)
        return ((xav_bit(r1) if (r1 < 31) else 0) | ((xav_bit(r2) if (r2 < 31) else 0) | (xav_bit(rb) if (rb < 31) else 0)))
    elif al_equal(__xar_case_k, sym("ldp-off")):
        r1 = nth(1, ins)
        r2 = nth(2, ins)
        return ((xav_bit(r1) if (r1 < 31) else 0) | (xav_bit(r2) if (r2 < 31) else 0))
    elif al_equal(__xar_case_k, sym("adr-str-x")):
        r2 = nth(2, ins)
        if (r2 < 31):
            return xav_bit(r2)
        else:
            return 0
    elif al_equal(__xar_case_k, sym("casal-x")) or al_equal(__xar_case_k, sym("casal-w")) or al_equal(__xar_case_k, sym("casal-h")) or al_equal(__xar_case_k, sym("casal-b")):
        rs = nth(1, ins)
        if (rs < 31):
            return xav_bit(rs)
        else:
            return 0
    elif al_equal(__xar_case_k, sym("ldaddal-x")) or al_equal(__xar_case_k, sym("ldaddal-w")) or al_equal(__xar_case_k, sym("ldaddal-h")) or al_equal(__xar_case_k, sym("ldaddal-b")) or al_equal(__xar_case_k, sym("swpal-x")) or al_equal(__xar_case_k, sym("swpal-w")) or al_equal(__xar_case_k, sym("swpal-h")) or al_equal(__xar_case_k, sym("swpal-b")) or al_equal(__xar_case_k, sym("ldsetal-x")) or al_equal(__xar_case_k, sym("ldsetal-w")) or al_equal(__xar_case_k, sym("ldclral-x")) or al_equal(__xar_case_k, sym("ldclral-w")):
        rt = nth(2, ins)
        if (rt < 31):
            return xav_bit(rt)
        else:
            return 0
    else:
        r1 = nth(1, ins)
        if (al_truthy(fixnump(r1)) and (r1 >= 0) and (r1 < 31)):
            return xav_bit(r1)
        else:
            return 0

# Return bitmask `(1 << r)` for GPR `r`, including bit 31 only when `sp-p` is true (`reg 31` is SP, not XZR).
# local
def xav_a64_reg_bit(r: int, sp_p: bool) -> int:
    if ((r < 0) or (r > 31)):
        return 0
    elif al_num_eq(r, 31):
        if al_truthy(sp_p):
            return xav_bit(31)
        else:
            return 0
    else:
        return xav_bit(r)

# Return the bitmask of GPR value-source operands read by `ins` (excluding memory base registers on loads/stores,
# and distinguishing `reg 31` = SP vs XZR per opcode matching `xa-be-a64-inst-word`).
# local
def xav_a64_gpr_val_read_mask(ins: list[Any]) -> int:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("lbl")) or al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("bl")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("nop")) or al_equal(__xar_case_k, sym("align32")) or al_equal(__xar_case_k, sym("dmb-ish")) or al_equal(__xar_case_k, sym("dmb-oshld")) or al_equal(__xar_case_k, sym("dmb-osh")) or al_equal(__xar_case_k, sym("dsb-ish")) or al_equal(__xar_case_k, sym("dsb-sy")) or al_equal(__xar_case_k, sym("isb")) or al_equal(__xar_case_k, sym("yield")) or al_equal(__xar_case_k, sym("clrex")) or al_equal(__xar_case_k, sym("brk")) or al_equal(__xar_case_k, sym("movz")) or al_equal(__xar_case_k, sym("movn")) or al_equal(__xar_case_k, sym("cset")) or al_equal(__xar_case_k, sym("adr-lbl")) or al_equal(__xar_case_k, sym("adr-lbl-add")) or al_equal(__xar_case_k, sym("adr-ldr-x")) or al_equal(__xar_case_k, sym("ldr-x")) or al_equal(__xar_case_k, sym("ldr-w")) or al_equal(__xar_case_k, sym("ldrsw-x")) or al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldrsh-x")) or al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldrsb-x")) or al_equal(__xar_case_k, sym("ldr-d")) or al_equal(__xar_case_k, sym("ldr-s")) or al_equal(__xar_case_k, sym("ldr-q")) or al_equal(__xar_case_k, sym("ldur-x")) or al_equal(__xar_case_k, sym("ldur-w")) or al_equal(__xar_case_k, sym("ldursw-x")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldursh-x")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldursb-x")) or al_equal(__xar_case_k, sym("ldur-d")) or al_equal(__xar_case_k, sym("ldur-s")) or al_equal(__xar_case_k, sym("ldur-q")) or al_equal(__xar_case_k, sym("ldp-post")) or al_equal(__xar_case_k, sym("ldp-off")) or al_equal(__xar_case_k, sym("ldp-d-off")) or al_equal(__xar_case_k, sym("ldp-q-off")) or al_equal(__xar_case_k, sym("ldar-x")) or al_equal(__xar_case_k, sym("ldar-w")) or al_equal(__xar_case_k, sym("ldar-h")) or al_equal(__xar_case_k, sym("ldar-b")) or al_equal(__xar_case_k, sym("ldaxr-x")) or al_equal(__xar_case_k, sym("ldaxr-w")) or al_equal(__xar_case_k, sym("ldaxr-h")) or al_equal(__xar_case_k, sym("ldaxr-b")) or al_equal(__xar_case_k, sym("ldr-rx")) or al_equal(__xar_case_k, sym("ldr-rw")) or al_equal(__xar_case_k, sym("ldrsw-rx")) or al_equal(__xar_case_k, sym("ldr-rh")) or al_equal(__xar_case_k, sym("ldrsh-rx")) or al_equal(__xar_case_k, sym("ldr-rb")) or al_equal(__xar_case_k, sym("ldrsb-rx")) or al_equal(__xar_case_k, sym("ldr-rd")) or al_equal(__xar_case_k, sym("ldr-rs")) or al_equal(__xar_case_k, sym("ldr-rq")) or al_equal(__xar_case_k, sym("fadd-d")) or al_equal(__xar_case_k, sym("fsub-d")) or al_equal(__xar_case_k, sym("fmul-d")) or al_equal(__xar_case_k, sym("fdiv-d")) or al_equal(__xar_case_k, sym("fsqrt-d")) or al_equal(__xar_case_k, sym("fmadd-d")) or al_equal(__xar_case_k, sym("fmsub-d")) or al_equal(__xar_case_k, sym("fcmp-d")) or al_equal(__xar_case_k, sym("fcsel-d")) or al_equal(__xar_case_k, sym("fmov-dd")) or al_equal(__xar_case_k, sym("fmov-xd")) or al_equal(__xar_case_k, sym("fcvtzs-xd")) or al_equal(__xar_case_k, sym("fadd-s")) or al_equal(__xar_case_k, sym("fsub-s")) or al_equal(__xar_case_k, sym("fmul-s")) or al_equal(__xar_case_k, sym("fdiv-s")) or al_equal(__xar_case_k, sym("fsqrt-s")) or al_equal(__xar_case_k, sym("fmadd-s")) or al_equal(__xar_case_k, sym("fmsub-s")) or al_equal(__xar_case_k, sym("fcmp-s")) or al_equal(__xar_case_k, sym("fmov-ss")) or al_equal(__xar_case_k, sym("fmov-xs")) or al_equal(__xar_case_k, sym("fcvt-ds")) or al_equal(__xar_case_k, sym("fcvt-sd")) or al_equal(__xar_case_k, sym("cnt-8b")) or al_equal(__xar_case_k, sym("addv-8b")) or al_equal(__xar_case_k, sym("v-add")) or al_equal(__xar_case_k, sym("v-mul")) or al_equal(__xar_case_k, sym("v-mla")) or al_equal(__xar_case_k, sym("v-cmeq")) or al_equal(__xar_case_k, sym("v-cmgt")) or al_equal(__xar_case_k, sym("v-fadd")) or al_equal(__xar_case_k, sym("v-fmul")) or al_equal(__xar_case_k, sym("v-fmla")) or al_equal(__xar_case_k, sym("v-fcmeq")) or al_equal(__xar_case_k, sym("v-fcmgt")) or al_equal(__xar_case_k, sym("v-orr")) or al_equal(__xar_case_k, sym("v-mov")) or al_equal(__xar_case_k, sym("v-fcvtl")) or al_equal(__xar_case_k, sym("v-fcvtl2")) or al_equal(__xar_case_k, sym("v-sxtl")) or al_equal(__xar_case_k, sym("v-ushr")) or al_equal(__xar_case_k, sym("v-usra")) or al_equal(__xar_case_k, sym("v-addv")) or al_equal(__xar_case_k, sym("v-sminv")) or al_equal(__xar_case_k, sym("v-smaxv")) or al_equal(__xar_case_k, sym("v-addp-d")) or al_equal(__xar_case_k, sym("v-faddp-d")) or al_equal(__xar_case_k, sym("v-dup-elt")) or al_equal(__xar_case_k, sym("v-dup-s")) or al_equal(__xar_case_k, sym("v-dup-d")) or al_equal(__xar_case_k, sym("v-movi0")) or al_equal(__xar_case_k, sym("fmov-di")) or al_equal(__xar_case_k, sym("v-umov-b")) or al_equal(__xar_case_k, sym("v-umov-h")) or al_equal(__xar_case_k, sym("v-umov-s")) or al_equal(__xar_case_k, sym("v-umov-d")) or al_equal(__xar_case_k, sym("v-smov-b")) or al_equal(__xar_case_k, sym("v-smov-h")) or al_equal(__xar_case_k, sym("v-smov-s")) or al_equal(__xar_case_k, sym("v-rev32")) or al_equal(__xar_case_k, sym("v-sha256h")) or al_equal(__xar_case_k, sym("v-sha256h2")) or al_equal(__xar_case_k, sym("v-sha256su0")) or al_equal(__xar_case_k, sym("v-sha256su1")):
        return 0
    elif al_equal(__xar_case_k, sym("movk")):
        return xav_a64_reg_bit(nth(1, ins), None)
    elif al_equal(__xar_case_k, sym("mov-rr")) or al_equal(__xar_case_k, sym("add-i")) or al_equal(__xar_case_k, sym("add-i12")) or al_equal(__xar_case_k, sym("sub-i")) or al_equal(__xar_case_k, sym("sub-i12")) or al_equal(__xar_case_k, sym("adds-i")) or al_equal(__xar_case_k, sym("adds-i12")) or al_equal(__xar_case_k, sym("subs-i")) or al_equal(__xar_case_k, sym("subs-i12")):
        return xav_a64_reg_bit(nth(2, ins), True)
    elif al_equal(__xar_case_k, sym("add-ext")) or al_equal(__xar_case_k, sym("sub-ext")):
        return (xav_a64_reg_bit(nth(2, ins), True) | xav_a64_reg_bit(nth(3, ins), None))
    elif al_equal(__xar_case_k, sym("cmp-i")) or al_equal(__xar_case_k, sym("cmp-i12")) or al_equal(__xar_case_k, sym("cmn-i")) or al_equal(__xar_case_k, sym("cmn-i12")):
        return xav_a64_reg_bit(nth(1, ins), True)
    elif al_equal(__xar_case_k, sym("cmp-sp")):
        return (xav_a64_reg_bit(nth(1, ins), True) | xav_a64_reg_bit(nth(2, ins), None))
    elif al_equal(__xar_case_k, sym("mvn-r")) or al_equal(__xar_case_k, sym("neg-r")) or al_equal(__xar_case_k, sym("clz")) or al_equal(__xar_case_k, sym("rbit")) or al_equal(__xar_case_k, sym("rev")) or al_equal(__xar_case_k, sym("rev32")) or al_equal(__xar_case_k, sym("fmov-dx")) or al_equal(__xar_case_k, sym("fmov-sx")) or al_equal(__xar_case_k, sym("scvtf-dx")) or al_equal(__xar_case_k, sym("ror-i32")) or al_equal(__xar_case_k, sym("ror-i64")) or al_equal(__xar_case_k, sym("and-bm")) or al_equal(__xar_case_k, sym("orr-bm")) or al_equal(__xar_case_k, sym("eor-bm")) or al_equal(__xar_case_k, sym("and-bm0")) or al_equal(__xar_case_k, sym("orr-bm0")) or al_equal(__xar_case_k, sym("eor-bm0")) or al_equal(__xar_case_k, sym("ubfm")) or al_equal(__xar_case_k, sym("sbfm")):
        return xav_a64_reg_bit(nth(2, ins), None)
    elif al_equal(__xar_case_k, sym("v-dup-gpr")):
        return xav_a64_reg_bit(nth(3, ins), None)
    elif al_equal(__xar_case_k, sym("add-r")) or al_equal(__xar_case_k, sym("adds-r")) or al_equal(__xar_case_k, sym("sub-r")) or al_equal(__xar_case_k, sym("subs-r")) or al_equal(__xar_case_k, sym("add-r-lsl")) or al_equal(__xar_case_k, sym("add-r-lsr")) or al_equal(__xar_case_k, sym("add-r-asr")) or al_equal(__xar_case_k, sym("sub-r-lsl")) or al_equal(__xar_case_k, sym("sub-r-lsr")) or al_equal(__xar_case_k, sym("sub-r-asr")) or al_equal(__xar_case_k, sym("and-r")) or al_equal(__xar_case_k, sym("bic-r")) or al_equal(__xar_case_k, sym("orr-r")) or al_equal(__xar_case_k, sym("eor-r")) or al_equal(__xar_case_k, sym("orn-r")) or al_equal(__xar_case_k, sym("and-r-lsl")) or al_equal(__xar_case_k, sym("and-r-lsr")) or al_equal(__xar_case_k, sym("and-r-asr")) or al_equal(__xar_case_k, sym("orr-r-lsl")) or al_equal(__xar_case_k, sym("orr-r-lsr")) or al_equal(__xar_case_k, sym("orr-r-asr")) or al_equal(__xar_case_k, sym("eor-r-lsl")) or al_equal(__xar_case_k, sym("eor-r-lsr")) or al_equal(__xar_case_k, sym("eor-r-asr")) or al_equal(__xar_case_k, sym("mul")) or al_equal(__xar_case_k, sym("smulh")) or al_equal(__xar_case_k, sym("umulh")) or al_equal(__xar_case_k, sym("sdiv")) or al_equal(__xar_case_k, sym("udiv")) or al_equal(__xar_case_k, sym("lslv")) or al_equal(__xar_case_k, sym("lsrv")) or al_equal(__xar_case_k, sym("asrv")) or al_equal(__xar_case_k, sym("rorv")) or al_equal(__xar_case_k, sym("rorv32")) or al_equal(__xar_case_k, sym("crc32cb")) or al_equal(__xar_case_k, sym("crc32ch")) or al_equal(__xar_case_k, sym("crc32cw")) or al_equal(__xar_case_k, sym("crc32cx")) or al_equal(__xar_case_k, sym("csel")) or al_equal(__xar_case_k, sym("csinc")) or al_equal(__xar_case_k, sym("csinv")) or al_equal(__xar_case_k, sym("csneg")):
        return (xav_a64_reg_bit(nth(2, ins), None) | xav_a64_reg_bit(nth(3, ins), None))
    elif al_equal(__xar_case_k, sym("madd")) or al_equal(__xar_case_k, sym("msub")):
        return (xav_a64_reg_bit(nth(2, ins), None) | (xav_a64_reg_bit(nth(3, ins), None) | xav_a64_reg_bit(nth(4, ins), None)))
    elif al_equal(__xar_case_k, sym("cmp-r")) or al_equal(__xar_case_k, sym("cmp-r-asr63")) or al_equal(__xar_case_k, sym("cmp-r-lsl")) or al_equal(__xar_case_k, sym("cmp-r-lsr")) or al_equal(__xar_case_k, sym("cmp-r-asr")) or al_equal(__xar_case_k, sym("tst-r")) or al_equal(__xar_case_k, sym("tst-r-lsl")) or al_equal(__xar_case_k, sym("tst-r-lsr")) or al_equal(__xar_case_k, sym("tst-r-asr")):
        return (xav_a64_reg_bit(nth(1, ins), None) | xav_a64_reg_bit(nth(2, ins), None))
    elif al_equal(__xar_case_k, sym("ccmp-i")) or al_equal(__xar_case_k, sym("tst-bm")) or al_equal(__xar_case_k, sym("tst-bm0")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("blr")) or al_equal(__xar_case_k, sym("adr-str-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("str-h")) or al_equal(__xar_case_k, sym("str-b")) or al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("stlr-b")) or al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")):
        return xav_a64_reg_bit(nth(1, ins), None)
    elif al_equal(__xar_case_k, sym("stp-pre")) or al_equal(__xar_case_k, sym("stp-off")):
        return (xav_a64_reg_bit(nth(1, ins), None) | xav_a64_reg_bit(nth(2, ins), None))
    elif al_equal(__xar_case_k, sym("stlxr-x")) or al_equal(__xar_case_k, sym("stlxr-w")) or al_equal(__xar_case_k, sym("stlxr-h")) or al_equal(__xar_case_k, sym("stlxr-b")):
        return xav_a64_reg_bit(nth(2, ins), None)
    elif al_equal(__xar_case_k, sym("casal-x")) or al_equal(__xar_case_k, sym("casal-w")) or al_equal(__xar_case_k, sym("casal-h")) or al_equal(__xar_case_k, sym("casal-b")):
        return (xav_a64_reg_bit(nth(1, ins), None) | xav_a64_reg_bit(nth(2, ins), None))
    elif al_equal(__xar_case_k, sym("ldaddal-x")) or al_equal(__xar_case_k, sym("ldaddal-w")) or al_equal(__xar_case_k, sym("ldaddal-h")) or al_equal(__xar_case_k, sym("ldaddal-b")) or al_equal(__xar_case_k, sym("swpal-x")) or al_equal(__xar_case_k, sym("swpal-w")) or al_equal(__xar_case_k, sym("swpal-h")) or al_equal(__xar_case_k, sym("swpal-b")) or al_equal(__xar_case_k, sym("ldsetal-x")) or al_equal(__xar_case_k, sym("ldsetal-w")) or al_equal(__xar_case_k, sym("ldclral-x")) or al_equal(__xar_case_k, sym("ldclral-w")):
        return xav_a64_reg_bit(nth(1, ins), None)
    else:
        return 0

# Construct a 22-slot AArch64 abstract state vector:
#   0:sp-off 1:framed 2:fp-saved 3:fp-off 4:cs-dirty 5:cs-saves
#   6:ubnds 7:um 8:hp-pre 9:hp-cand 10:hp-rem 11:clo-m 12:clofn-m
#   13:consts 14:tc-ptrs 15:stk-ptrs 16:unk-m 17:ctop-m 18:ccand-m 19:crec-m
#   20:flags 21:x9-save-sp (0 when unsaved, else exact negative sp-off of saved x9)
# local
def xav_a64_mk_st(sp_off: int, framed, fp_saved, fp_off: int, cs_dirty: int, cs_saves: XaiIntIntMap, ubnds: XaiIntIntMap, um: int, hp_pre: XaiIntIntMap, hp_cand: int, hp_rem: int, clo_m: int, clofn_m: int, consts: XaiIntIntMap, tc_ptrs: XaiIntIntMap, stk_ptrs: XaiIntIntMap, unk_m: int, ctop_m: int, ccand_m: int, crec_m: int, flags: int, x9_save_sp: int) -> list[Any]:
    return [
        sp_off,
        framed,
        fp_saved,
        fp_off,
        cs_dirty,
        cs_saves,
        ubnds,
        um,
        hp_pre,
        hp_cand,
        hp_rem,
        clo_m,
        clofn_m,
        consts,
        tc_ptrs,
        stk_ptrs,
        unk_m,
        ctop_m,
        ccand_m,
        crec_m,
        flags,
        x9_save_sp
    ]

# Return the initial AArch64 entry state (sp-off=0, unframed, all callee-saved clean, x28 -> TC+0).
# local
def xav_a64_entry_st() -> list[Any]:
    return xav_a64_mk_st(0, None, None, 0, 0, {}, {}, 0, {}, 0, 0, 0, 0, {}, map_put({}, 28, 0), {}, 0, 0, 0, 0, 0, 0)

# Intersect two `int -> int` maps keeping only keys mapped to the exact same value on both sides.
# local
def xav_a64_map_eq_inter_loop(ks: XaiIntList, a: XaiIntIntMap, b: XaiIntIntMap, acc: XaiIntIntMap) -> XaiIntIntMap:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        if ((k in b) and al_num_eq(a.get(k), b.get(k))):
            return xav_a64_map_eq_inter_loop(tail(ks), a, b, map_put(acc, k, a.get(k)))
        else:
            return xav_a64_map_eq_inter_loop(tail(ks), a, b, acc)

# Exact equality check for two small `int -> int` maps.
# local
def xav_a64_map_eq_loop(ks: XaiIntList, a: XaiIntIntMap, b: XaiIntIntMap) -> bool:
    if (ks is None):
        return True
    elif ((head(ks) in b) and al_num_eq(a.get(head(ks)), b.get(head(ks)))):
        return xav_a64_map_eq_loop(tail(ks), a, b)
    else:
        return None

# Compare two `int -> int` maps by pointer identity, length, then entries.
# local
def xav_a64_imap_eq_p(a: XaiIntIntMap, b: XaiIntIntMap) -> bool:
    if al_eq(a, b):
        return True
    elif (not al_num_eq(al_len(a), al_len(b))):
        return None
    elif al_num_eq(al_len(a), 0):
        return True
    else:
        return xav_a64_map_eq_loop(map_keys(a), a, b)

# Merge two AArch64 unsigned upper-bound maps (`r in 0..30`, bitmask `um`), keeping `max` on common regs.
# local
def xav_a64_ubnd_merge_loop(ks: XaiIntList, u1: XaiIntIntMap, u2: XaiIntIntMap, acc: XaiIntIntMap, am: int) -> tuple[XaiIntIntMap, int]:
    if (ks is None):
        return (acc, am)
    else:
        r = head(ks)
        if (r in u2):
            v1 = u1.get(r)
            v2 = u2.get(r)
            return xav_a64_ubnd_merge_loop(tail(ks), u1, u2, map_put(acc, r, (v2 if (v2 > v1) else v1)), (am | xav_bit(r)))
        else:
            return xav_a64_ubnd_merge_loop(tail(ks), u1, u2, acc, am)

# Delete every GPR in 31-bit mask `kill` from an `int -> int` map.
# local
def xav_a64_del_mask_loop(m: XaiIntIntMap, kill: int, r: int) -> XaiIntIntMap:
    if (al_num_eq(kill, 0) or al_num_eq(al_len(m), 0)):
        return m
    elif al_num_eq((kill & 1), 0):
        return xav_a64_del_mask_loop(m, (kill >> 1), al_wrap((r + 1)))
    else:
        return xav_a64_del_mask_loop(map_del(m, r), (kill >> 1), al_wrap((r + 1)))

# Clear bitmask `kill` from `(ubnds, um)` for GPRs `0..30`.
# local
def xav_a64_ubnd_kill(ubnds: XaiIntIntMap, um: int, kill: int) -> tuple[XaiIntIntMap, int]:
    k = (um & kill)
    if al_num_eq(k, 0):
        return (ubnds, um)
    else:
        return (xav_a64_del_mask_loop(ubnds, k, 0), (um & (k ^ 2147483647)))

# Tighten GPR `r`'s exclusive unsigned upper bound (`0 <= unsigned(r) < u`, `u > 0`).
# local
def xav_a64_ubnd_tighten(ubnds: XaiIntIntMap, um: int, r: int, u: int) -> tuple[XaiIntIntMap, int]:
    if ((r < 0) or (r >= 31) or (u <= 0)):
        return (ubnds, um)
    else:
        bit = xav_bit(r)
        if (not al_num_eq((um & bit), 0)):
            if (u < ubnds.get(r)):
                return (map_put(ubnds, r, u), um)
            else:
                return (ubnds, um)
        else:
            return (map_put(ubnds, r, u), (um | bit))

# Exact structural equality of two AArch64 abstract states.
# local
def xav_a64_st_eq_p(a: list[Any], b: list[Any]) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        xav_a64_imap_eq_p(al_at(a, 15), al_at(b, 15))
                                                                                        if al_truthy(xav_a64_imap_eq_p(al_at(a, 14), al_at(b, 14)))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xav_a64_imap_eq_p(al_at(a, 13), al_at(b, 13)))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xav_a64_imap_eq_p(al_at(a, 8), al_at(b, 8)))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xav_a64_imap_eq_p(al_at(a, 6), al_at(b, 6)))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xav_a64_imap_eq_p(al_at(a, 5), al_at(b, 5)))
                                                                        else None
                                                                    )
                                                                    if al_num_eq(al_at(a, 21), al_at(b, 21))
                                                                    else None
                                                                )
                                                                if al_num_eq(al_at(a, 20), al_at(b, 20))
                                                                else None
                                                            )
                                                            if al_num_eq(al_at(a, 19), al_at(b, 19))
                                                            else None
                                                        )
                                                        if al_num_eq(al_at(a, 18), al_at(b, 18))
                                                        else None
                                                    )
                                                    if al_num_eq(al_at(a, 17), al_at(b, 17))
                                                    else None
                                                )
                                                if al_num_eq(al_at(a, 16), al_at(b, 16))
                                                else None
                                            )
                                            if al_num_eq(al_at(a, 12), al_at(b, 12))
                                            else None
                                        )
                                        if al_num_eq(al_at(a, 11), al_at(b, 11))
                                        else None
                                    )
                                    if al_num_eq(al_at(a, 10), al_at(b, 10))
                                    else None
                                )
                                if al_num_eq(al_at(a, 9), al_at(b, 9))
                                else None
                            )
                            if al_num_eq(al_at(a, 7), al_at(b, 7))
                            else None
                        )
                        if al_num_eq(al_at(a, 4), al_at(b, 4))
                        else None
                    )
                    if al_num_eq(al_at(a, 3), al_at(b, 3))
                    else None
                )
                if al_eq(al_at(a, 2), al_at(b, 2))
                else None
            )
            if al_eq(al_at(a, 1), al_at(b, 1))
            else None
        )
        if al_num_eq(al_at(a, 0), al_at(b, 0))
        else None
    )

# Collect bitmask of keys in `ks` that are missing from `other`, for union tainting at CFG merge.
# local
def xav_a64_ptr_only_b_loop(ks: XaiIntList, other: XaiIntIntMap, unk: int) -> int:
    if (ks is None):
        return unk
    else:
        k = head(ks)
        return xav_a64_ptr_only_b_loop(tail(ks), other, (unk if (k in other) else (unk | xav_bit(k))))

# Merge two `tc-ptrs` or `stk-ptrs` maps over their key UNION: identical offsets stay exact; one-sided or
# disagreeing keys are tainted into `unk` (with `crec-keep` masking registers proven valid catch records on both edges).
# local
def xav_a64_ptr_merge_a(ks: XaiIntList, a: XaiIntIntMap, b: XaiIntIntMap, crec_keep: int, acc: XaiIntIntMap, unk: int) -> tuple[XaiIntIntMap, int]:
    if (ks is None):
        return (acc, unk)
    else:
        k = head(ks)
        if ((k in b) and al_num_eq(a.get(k), b.get(k))):
            return xav_a64_ptr_merge_a(tail(ks), a, b, crec_keep, map_put(acc, k, a.get(k)), unk)
        elif (not al_num_eq((crec_keep & xav_bit(k)), 0)):
            return xav_a64_ptr_merge_a(tail(ks), a, b, crec_keep, acc, unk)
        else:
            return xav_a64_ptr_merge_a(tail(ks), a, b, crec_keep, acc, (unk | xav_bit(k)))

# Collect bitmask of GPRs mapped to exact catch-record base offset `8704` in `tc-ptrs`.
# local
def xav_a64_tc_crec_mask(ks: XaiIntList, tc: XaiIntIntMap, acc: int) -> int:
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xav_a64_tc_crec_mask(tail(ks), tc, ((acc | xav_bit(k)) if al_num_eq(tc.get(k), 8704) else acc))

# Merge two AArch64 abstract states at a CFG join; fails closed when stack depth or frame status disagrees.
# local
def xav_a64_st_merge(a: list[Any], b: list[Any], fn_name: str, blk: int) -> tuple[bool, list[Any], str]:
    if (not (al_num_eq(al_at(a, 0), al_at(b, 0)) and
        al_eq(al_at(a, 1), al_at(b, 1)) and
        al_eq(al_at(a, 2), al_at(b, 2)) and
        al_num_eq(al_at(a, 3), al_at(b, 3)))):
        return (None, a, (fn_name + "@B" + str(blk) + ": stack/frame mismatch at CFG merge (sp=" + str(al_at(a, 0)) + " vs " + str(al_at(b, 0)) + ", framed=" + str(al_at(a, 1)) + " vs " + str(al_at(b, 1)) + ")"))
    elif al_truthy(xav_a64_st_eq_p(a, b)):
        return (True, a, "")
    else:
        nu, num = (
    ({}, 0)
    if al_num_eq((al_at(a, 7) & al_at(b, 7)), 0)
    else xav_a64_ubnd_merge_loop(map_keys(al_at(a, 6)), al_at(a, 6), al_at(b, 6), {}, 0)
)
        crec_a = (al_at(a, 19) | xav_a64_tc_crec_mask(map_keys(al_at(a, 14)), al_at(a, 14), 0))
        crec_b = (al_at(b, 19) | xav_a64_tc_crec_mask(map_keys(al_at(b, 14)), al_at(b, 14), 0))
        ncrec = (crec_a & crec_b)
        not_crec = (ncrec ^ 2147483647)
        diff_bm = (((al_at(a, 17) ^ al_at(b, 17)) | ((al_at(a, 18) ^ al_at(b, 18)) | (crec_a ^ crec_b))) & not_crec)
        unk0 = (((al_at(a, 16) | al_at(b, 16)) & not_crec) | diff_bm)
        ntc, unk1 = xav_a64_ptr_merge_a(map_keys(al_at(a, 14)), al_at(a, 14), al_at(b, 14), ncrec, {}, unk0)
        unk1b = (xav_a64_ptr_only_b_loop(map_keys(al_at(b, 14)), al_at(a, 14), unk1) & not_crec)
        nstk, unk2 = xav_a64_ptr_merge_a(map_keys(al_at(a, 15)), al_at(a, 15), al_at(b, 15), 0, {}, unk1b)
        unk3 = xav_a64_ptr_only_b_loop(map_keys(al_at(b, 15)), al_at(a, 15), unk2)
        cs_saves = (
            {}
            if (al_num_eq(al_len(al_at(a, 5)), 0) or al_num_eq(al_len(al_at(b, 5)), 0))
            else xav_a64_map_eq_inter_loop(map_keys(al_at(a, 5)), al_at(a, 5), al_at(b, 5), {})
        )
        hp_pre = (
            {}
            if (al_num_eq(al_len(al_at(a, 8)), 0) or al_num_eq(al_len(al_at(b, 8)), 0))
            else xav_a64_map_eq_inter_loop(map_keys(al_at(a, 8)), al_at(a, 8), al_at(b, 8), {})
        )
        consts = (
            {}
            if (al_num_eq(al_len(al_at(a, 13)), 0) or al_num_eq(al_len(al_at(b, 13)), 0))
            else xav_a64_map_eq_inter_loop(map_keys(al_at(a, 13)), al_at(a, 13), al_at(b, 13), {})
        )
        hp_rem = (al_at(a, 10) if (al_at(a, 10) < al_at(b, 10)) else al_at(b, 10))
        same_x9s = (al_bool((al_at(a, 21) < 0)) and al_bool(al_num_eq(al_at(a, 21), al_at(b, 21))))
        nx9s = (al_at(a, 21) if al_truthy(same_x9s) else 0)
        nflags = (lambda fm: (fm if al_truthy(same_x9s) else (fm & (4 ^ 63))))((al_at(a, 20) & al_at(b, 20)))
        return (True, xav_a64_mk_st(al_at(a, 0), al_at(a, 1), al_at(a, 2), al_at(a, 3), (al_at(a, 4) | al_at(b, 4)), cs_saves, nu, num, hp_pre, (al_at(a, 9) & al_at(b, 9)), hp_rem, (al_at(a, 11) & al_at(b, 11)), (al_at(a, 12) & al_at(b, 12)), consts, ntc, nstk, unk3, (al_at(a, 17) & al_at(b, 17)), (al_at(a, 18) & al_at(b, 18)), ncrec, nflags, nx9s), "")

# Return true when byte span `[elo, ehi)` is completely contained within audited public writable Thread-Context
# (`x28`) slots (Appendix B of docs/AIR.md: 200=extra-argc, 208=catch-top, 216=mv-count, 224=mv-marker,
# 232..263=mv-roots, 328=sandbox-fuel, 512..8703=extra-args [zero control/cap fields], 8704..8735=initial
# catch frame; FFI slots 70016/70024/70056 forbidden under --strict-unpriv). Rejects wide stores spilling out.
# local
def xav_a64_tc_store_span_ok_p(elo: int, ehi: int, strict_p: bool) -> bool:
    w = al_wrap((ehi - elo))
    return (
        (
            al_bool(al_num_eq(w, 8)) and
            (
                al_bool(al_num_eq(elo, 200)) or
                (
                    al_bool(al_num_eq(elo, 208)) or
                    (
                        al_bool(al_num_eq(elo, 216)) or
                        (
                            al_bool(al_num_eq(elo, 224)) or
                            (
                                al_bool(al_num_eq(elo, 328)) or
                                (
                                    al_bool((not al_truthy(strict_p))) and
                                    (
                                        al_bool(al_num_eq(elo, 70016)) or
                                        (al_bool(al_num_eq(elo, 70024)) or al_bool(al_num_eq(elo, 70056)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        ) or
        (
            (al_bool((elo >= 232)) and (al_bool((ehi <= 264)) and al_bool(al_num_eq((elo & 7), 0)))) or
            (
                (al_bool((elo >= 512)) and (al_bool((ehi <= 8704)) and al_bool(al_num_eq((elo & 7), 0)))) or
                (al_bool((elo >= 8704)) and (al_bool((ehi <= 8736)) and al_bool(al_num_eq((elo & 7), 0))))
            )
        )
    )

# Return true when byte offset `off` is a plain-data/GC-value Thread-Context (`x28`) load slot
# (any other TC load such as 0=base, 208=catch-top, 224=mv-marker, 504=stack-limit, 63424=arena-stack
# yields an internal pointer and must taint the loaded register into `unk-m`).
# local
def xav_a64_tc_plain_load_off_p(off: int) -> bool:
    return (
        al_bool(al_num_eq(off, 144)) or
        (
            al_bool(al_num_eq(off, 152)) or
            (
                al_bool(al_num_eq(off, 160)) or
                (
                    al_bool(al_num_eq(off, 168)) or
                    (
                        al_bool(al_num_eq(off, 200)) or
                        (
                            al_bool(al_num_eq(off, 216)) or
                            (
                                (al_bool((off >= 232)) and al_bool((off <= 256))) or
                                (
                                    (al_bool((off >= 320)) and al_bool((off < 400))) or
                                    (
                                        al_bool(al_num_eq(off, 496)) or
                                        ((al_bool((off >= 512)) and al_bool((off < 8704))) or al_bool(al_num_eq(off, 65496)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Compute `[lo, hi)` byte bounds of a memory store relative to its base register, or `(values nil -1 0 0)`.
# local
def xav_a64_store_span(ins: list[Any]) -> tuple[bool, int, int, int]:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("stur-x")) or al_equal(__xar_case_k, sym("str-x")) or al_equal(__xar_case_k, sym("stur-d")) or al_equal(__xar_case_k, sym("str-d")):
        o = nth(3, ins)
        return (True, nth(2, ins), o, al_wrap((o + 8)))
    elif al_equal(__xar_case_k, sym("stur-w")) or al_equal(__xar_case_k, sym("str-w")) or al_equal(__xar_case_k, sym("stur-s")) or al_equal(__xar_case_k, sym("str-s")):
        o = nth(3, ins)
        return (True, nth(2, ins), o, al_wrap((o + 4)))
    elif al_equal(__xar_case_k, sym("stur-h")) or al_equal(__xar_case_k, sym("str-h")):
        o = nth(3, ins)
        return (True, nth(2, ins), o, al_wrap((o + 2)))
    elif al_equal(__xar_case_k, sym("stur-b")) or al_equal(__xar_case_k, sym("str-b")):
        o = nth(3, ins)
        return (True, nth(2, ins), o, al_wrap((o + 1)))
    elif al_equal(__xar_case_k, sym("stur-q")) or al_equal(__xar_case_k, sym("str-q")):
        o = nth(3, ins)
        return (True, nth(2, ins), o, al_wrap((o + 16)))
    elif al_equal(__xar_case_k, sym("stp-off")) or al_equal(__xar_case_k, sym("stp-d-off")):
        o = al_wrap((8 * nth(4, ins)))
        return (True, nth(3, ins), o, al_wrap((o + 16)))
    elif al_equal(__xar_case_k, sym("stp-q-off")):
        o = al_wrap((16 * nth(4, ins)))
        return (True, nth(3, ins), o, al_wrap((o + 32)))
    elif al_equal(__xar_case_k, sym("stp-pre")):
        o = al_wrap((8 * nth(4, ins)))
        return (True, nth(3, ins), o, al_wrap((o + 16)))
    else:
        return (None, -1, 0, 0)

# Return base register for an indexed or atomic store (`str-r*`, `stlr-*`, `stlxr-*`, LSE atomics), or -1.
# local
def xav_a64_dyn_store_base(ins: list[Any]) -> int:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("str-rx")) or al_equal(__xar_case_k, sym("str-rw")) or al_equal(__xar_case_k, sym("str-rh")) or al_equal(__xar_case_k, sym("str-rb")) or al_equal(__xar_case_k, sym("str-rd")) or al_equal(__xar_case_k, sym("str-rs")) or al_equal(__xar_case_k, sym("str-rq")) or al_equal(__xar_case_k, sym("stlr-x")) or al_equal(__xar_case_k, sym("stlr-w")) or al_equal(__xar_case_k, sym("stlr-h")) or al_equal(__xar_case_k, sym("stlr-b")):
        return nth(2, ins)
    elif al_equal(__xar_case_k, sym("stlxr-x")) or al_equal(__xar_case_k, sym("stlxr-w")) or al_equal(__xar_case_k, sym("stlxr-h")) or al_equal(__xar_case_k, sym("stlxr-b")) or al_equal(__xar_case_k, sym("casal-x")) or al_equal(__xar_case_k, sym("casal-w")) or al_equal(__xar_case_k, sym("casal-h")) or al_equal(__xar_case_k, sym("casal-b")) or al_equal(__xar_case_k, sym("ldaddal-x")) or al_equal(__xar_case_k, sym("ldaddal-w")) or al_equal(__xar_case_k, sym("ldaddal-h")) or al_equal(__xar_case_k, sym("ldaddal-b")) or al_equal(__xar_case_k, sym("swpal-x")) or al_equal(__xar_case_k, sym("swpal-w")) or al_equal(__xar_case_k, sym("swpal-h")) or al_equal(__xar_case_k, sym("swpal-b")) or al_equal(__xar_case_k, sym("ldsetal-x")) or al_equal(__xar_case_k, sym("ldsetal-w")) or al_equal(__xar_case_k, sym("ldclral-x")) or al_equal(__xar_case_k, sym("ldclral-w")):
        return nth(3, ins)
    else:
        return -1

# Return the bitmask of all GPRs (bits 0..30) currently holding TC/stack/catch/unknown pointer provenance.
# local
def xav_a64_map_bitmask_loop(ks: XaiIntList, acc: int) -> int:
    if (ks is None):
        return acc
    else:
        r = head(ks)
        return xav_a64_map_bitmask_loop(tail(ks), ((acc | xav_bit(r)) if ((r >= 0) and (r < 31)) else acc))

# Return the bitmask of all GPRs (0..30) holding tracked or unknown TC/frame/stack/catch pointer provenance.
# local
def xav_a64_all_ptr_mask(st: list[Any]) -> int:
    return (xav_bit(28) | (xav_bit(29) | (al_at(st, 16) | (al_at(st, 17) | (al_at(st, 18) | (al_at(st, 19) | (xav_a64_map_bitmask_loop(map_keys(al_at(st, 14)), 0) | xav_a64_map_bitmask_loop(map_keys(al_at(st, 15)), 0))))))))

# Check whether a memory store attempts to leak a tracked TC/frame/stack/catch pointer into unchecked memory.
# local
def xav_a64_check_ptr_escape(ins: list[Any], st: list[Any], base: int, lo: int, fn_name: str, idx: int) -> str:
    op = head(ins)
    vrm = (lambda __xar_k: (xav_a64_reg_bit(nth(2, ins), None) if al_equal(__xar_k, sym("casal-x")) or al_equal(__xar_k, sym("casal-w")) or al_equal(__xar_k, sym("casal-h")) or al_equal(__xar_k, sym("casal-b")) else xav_a64_gpr_val_read_mask(ins)))(op)
    pm = xav_a64_all_ptr_mask(st)
    esc = (vrm & pm)
    if al_num_eq(esc, 0):
        return ""
    else:
        tc_ptrs = al_at(st, 14)
        crec_m = al_at(st, 19)
        is_tc = (al_bool(al_num_eq(base, 28)) or al_bool((base in tc_ptrs)))
        tc_off = (al_wrap(((0 if al_num_eq(base, 28) else tc_ptrs.get(base)) + lo)) if al_truthy(is_tc) else -1)
        is_crec = (
            True
            if ((base < 31) and (not al_num_eq((crec_m & xav_bit(base)), 0)))
            else ((al_bool((tc_off >= 8704)) and al_bool((tc_off <= 8728))) if al_truthy(is_tc) else None)
        )
        if al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2]):
            return ""
        elif (al_equal(ins, [sym("stp-pre"), 9, 30, 31, -2]) and (not al_num_eq((al_at(st, 20) & 2), 0))):
            return ""
        elif (al_eq(op, sym("str-x")) and
            al_truthy(is_tc) and
            al_num_eq(tc_off, 224) and
            ((nth(1, ins) in al_at(st, 15)) or al_num_eq(nth(1, ins), 29))):
            return ""
        elif (al_eq(op, sym("str-x")) and
            al_truthy(is_tc) and
            al_num_eq(tc_off, 208) and
            ((not al_num_eq(((crec_m | al_at(st, 17)) & xav_bit(nth(1, ins))), 0)) or
                ((nth(1, ins) in tc_ptrs) and al_num_eq(tc_ptrs.get(nth(1, ins)), 8704)))):
            return ""
        elif (al_eq(op, sym("str-x")) and
            al_truthy(is_crec) and
            ((al_num_eq(lo, 0) and (not al_num_eq((al_at(st, 17) & xav_bit(nth(1, ins))), 0))) or
                (al_num_eq(lo, 8) and al_num_eq(nth(1, ins), 29)) or
                (al_num_eq(lo, 16) and (nth(1, ins) in al_at(st, 15))))):
            return ""
        elif (al_eq(op, sym("stp-off")) and
            al_truthy(is_crec) and
            al_num_eq(lo, 0) and
            al_num_eq(nth(2, ins), 29) and
            (not al_num_eq((al_at(st, 17) & xav_bit(nth(1, ins))), 0))):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": forbidden store escaping TC/frame/stack pointer to memory")

# Resolve a stack base register (`31`=SP, `29`=FP when framed, or `stk-ptrs`) to its entry-SP-relative offset.
# local
def xav_a64_stk_base_off(base: int, st: list[Any]) -> tuple[bool, int]:
    if al_num_eq(base, 31):
        return (True, al_at(st, 0))
    elif (al_num_eq(base, 29) and al_truthy(al_at(st, 1))):
        return (True, al_at(st, 3))
    elif (base in al_at(st, 15)):
        return (True, (al_at(st, 15)).get(base))
    else:
        return (None, 0)

# Marker value in `consts` (slot 13) of a register holding a local code label address from `adr-lbl` (a catch
# handler); a far-negative fixnum, so arithmetic with it never yields an accepted offset or size.
# local
def xav_a64_code_lbl_mark() -> int:
    return -1152921504606846975

# True when register rt may be stored into catch record field f (byte offset): 0 the previous catch top (catch-top
# provenance), 8 the frame pointer x29, 16 a stack pointer, 24 a local code label (the handler).
# local
def xav_a64_crec_field_ok_p(rt: int, f: int, st: list[Any]) -> bool:
    if al_num_eq(f, 0):
        return (al_bool((rt < 31)) and al_bool((not al_num_eq((al_at(st, 17) & xav_bit(rt)), 0))))
    elif al_num_eq(f, 8):
        return al_bool(al_num_eq(rt, 29))
    elif al_num_eq(f, 16):
        return al_bool((rt in al_at(st, 15)))
    elif al_num_eq(f, 24):
        return (
            al_bool((rt in al_at(st, 13))) and
            al_bool(al_num_eq((al_at(st, 13)).get(rt), xav_a64_code_lbl_mark()))
        )
    else:
        return None

# True when store ins writes catch record fields from field offset f only with verified values: one `str-x` field,
# or the `stp-off` {previous top, x29} head at field 0.
# local
def xav_a64_crec_store_ok_p(ins: list[Any], f: int, st: list[Any]) -> bool:
    if al_eq(head(ins), sym("str-x")):
        return xav_a64_crec_field_ok_p(nth(1, ins), f, st)
    elif al_eq(head(ins), sym("stp-off")):
        return (
            (
                xav_a64_crec_field_ok_p(nth(2, ins), 8, st)
                if al_truthy(xav_a64_crec_field_ok_p(nth(1, ins), 0, st))
                else None
            )
            if al_num_eq(f, 0)
            else None
        )
    else:
        return None

# True when a store to the catch top [x28 + 208] installs a verified catch record, restores a previous catch top or
# installs the TC initial catch frame (x28 + 8704).
# local
def xav_a64_catch_top_src_ok_p(ins: list[Any], st: list[Any]) -> bool:
    rt = nth(1, ins)
    return (
        al_eq(head(ins), sym("str-x")) and
        (
            al_bool((rt < 31)) and
            (
                al_bool((not al_num_eq(((al_at(st, 17) | al_at(st, 19)) & xav_bit(rt)), 0))) or
                (al_bool((rt in al_at(st, 14))) and al_bool(al_num_eq((al_at(st, 14)).get(rt), 8704)))
            )
        )
    )

# Check a store through `sp` (31), `x29` (29), `x28` (28), `stk-ptrs`, `tc-ptrs`, `crec-m`, or `unk-m`
# for below-SP writes, saved FP/LR/caller-frame clobber, private TC writes, and pointer escape.
# local
def xav_a64_check_store(ins: list[Any], st: list[Any], strict_p: bool, fn_name: str, idx: int) -> str:
    op = head(ins)
    tc_ptrs = al_at(st, 14)
    stk_ptrs = al_at(st, 15)
    unk_m = al_at(st, 16)
    crec_m = al_at(st, 19)
    dbase = xav_a64_dyn_store_base(ins)
    if (dbase >= 0):
        if (al_num_eq(dbase, 28) or
            al_num_eq(dbase, 29) or
            al_num_eq(dbase, 31) or
            (dbase in tc_ptrs) or
            (dbase in stk_ptrs) or
            ((dbase < 31) and
                (not al_num_eq(((unk_m | (al_at(st, 17) | (al_at(st, 18) | crec_m))) & xav_bit(dbase)), 0)))):
            return (fn_name + "@" + str(idx) + ": forbidden indexed/atomic store through frame/stack/TC base x" + str(dbase))
        else:
            return xav_a64_check_ptr_escape(ins, st, dbase, 0, fn_name, idx)
    else:
        is_st, base, lo, hi = xav_a64_store_span(ins)
        if (not al_truthy(is_st)):
            return ""
        else:
            e_esc = xav_a64_check_ptr_escape(ins, st, base, lo, fn_name, idx)
            if (not al_equal(e_esc, "")):
                return e_esc
            elif al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2]):
                return ""
            elif (al_eq(op, sym("stp-pre")) and al_num_eq(base, 31)):
                nsp = al_wrap((al_at(st, 0) + lo))
                lim = (al_at(st, 3) if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))) else 0)
                if ((lo < 0) and al_num_eq((nsp & 15), 0) and (al_wrap((nsp + 16)) <= lim)):
                    return ""
                else:
                    return (fn_name + "@" + str(idx) + ": unbalanced or out-of-frame stp-pre on sp")
            elif (al_num_eq(base, 31) or al_num_eq(base, 29) or (base in stk_ptrs)):
                if (al_num_eq(base, 29) and (not al_truthy(al_at(st, 1)))):
                    return (fn_name + "@" + str(idx) + ": store through x29 in unframed function")
                else:
                    okb, boff = xav_a64_stk_base_off(base, st)
                    elo = al_wrap((boff + lo))
                    ehi = al_wrap((boff + hi))
                    lim = (al_at(st, 3) if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))) else 0)
                    if (al_num_eq(base, 31) and (not al_num_eq((al_at(st, 0) & 15), 0))):
                        return (fn_name + "@" + str(idx) + ": unaligned stack pointer sp on sp-relative store")
                    elif (elo < al_at(st, 0)):
                        return (fn_name + "@" + str(idx) + ": write below stack pointer sp at offset " + str(elo))
                    elif (ehi > lim):
                        return (fn_name + "@" + str(idx) + ": store overwrites saved x29/x30 or caller frame")
                    else:
                        return ""
            elif (al_num_eq(base, 28) or (base in tc_ptrs)):
                boff = (0 if al_num_eq(base, 28) else tc_ptrs.get(base))
                elo = al_wrap((boff + lo))
                ehi = al_wrap((boff + hi))
                if (not al_truthy(xav_a64_tc_store_span_ok_p(elo, ehi, strict_p))):
                    return (fn_name + "@" + str(idx) + ": forbidden write to private TC slot [x28 + " + str(elo) + "]")
                elif ((elo < 8736) and
                    (ehi > 8704) and
                    (not al_truthy(xav_a64_crec_store_ok_p(ins, al_wrap((elo - 8704)), st)))):
                    return (fn_name + "@" + str(idx) + ": unverified catch record field store at [x28 + " + str(elo) + "]")
                elif ((elo < 216) and
                    (ehi > 208) and
                    ((not al_num_eq(elo, 208)) or
                        (not al_num_eq(ehi, 216)) or
                        (not al_truthy(xav_a64_catch_top_src_ok_p(ins, st))))):
                    return (fn_name + "@" + str(idx) + ": catch top [x28 + 208] set to an unverified catch record")
                else:
                    return ""
            elif ((base < 31) and (not al_num_eq((crec_m & xav_bit(base)), 0))):
                if al_truthy(xav_a64_crec_store_ok_p(ins, lo, st)):
                    return ""
                else:
                    return (fn_name + "@" + str(idx) + ": unverified catch record field store at offset " + str(lo))
            elif ((base < 31) and
                (not al_num_eq(((unk_m | (al_at(st, 17) | al_at(st, 18))) & xav_bit(base)), 0))):
                return (fn_name + "@" + str(idx) + ": store through unknown-offset frame/TC pointer x" + str(base))
            else:
                return ""

# Invalidate any callee-saved slot entry in `cs-saves` whose 8-byte slot overlaps `[lo, hi)` (except `keep1`/`keep2`).
# local
def xav_a64_inval_cs_slots(ks: XaiIntList, cs: XaiIntIntMap, lo: int, hi: int, keep1: int, keep2: int) -> XaiIntIntMap:
    if (ks is None):
        return cs
    else:
        r = head(ks)
        off = cs.get(r)
        if ((not al_num_eq(r, keep1)) and
            (not al_num_eq(r, keep2)) and
            (off < hi) and
            (al_wrap((off + 8)) > lo)):
            return xav_a64_inval_cs_slots(tail(ks), map_del(cs, r), lo, hi, keep1, keep2)
        else:
            return xav_a64_inval_cs_slots(tail(ks), cs, lo, hi, keep1, keep2)

# Update callee-saved `(cs-dirty, cs-saves)` across one instruction in unified entry-SP-relative coordinates
# (covering `x29`, `sp`, and derived `stk-ptrs` saves, reloads, and clobbering stores).
# local
def xav_a64_step_cs(ins: list[Any], st: list[Any], wmask: int) -> tuple[int, XaiIntIntMap]:
    op = head(ins)
    dirty = al_at(st, 4)
    saves = al_at(st, 5)
    if (al_eq(op, sym("stur-x")) or al_eq(op, sym("str-x"))):
        is_stk, boff = xav_a64_stk_base_off(nth(2, ins), st)
        if (not al_truthy(is_stk)):
            return (dirty, saves)
        else:
            rt = nth(1, ins)
            off = al_wrap((boff + nth(3, ins)))
            is_save = (
                al_bool((rt >= 19)) and
                (al_bool((rt <= 25)) and al_bool(al_num_eq((dirty & xav_bit(al_wrap((rt - 19)))), 0)))
            )
            s1 = xav_a64_inval_cs_slots(map_keys(saves), saves, off, al_wrap((off + 8)), (rt if al_truthy(is_save) else -1), -1)
            return (dirty, (map_put(s1, rt, off) if al_truthy(is_save) else s1))
    elif al_eq(op, sym("stp-off")):
        is_stk, boff = xav_a64_stk_base_off(nth(3, ins), st)
        if (not al_truthy(is_stk)):
            return (dirty, saves)
        else:
            r1 = nth(1, ins)
            r2 = nth(2, ins)
            off = al_wrap((boff + al_wrap((8 * nth(4, ins)))))
            s1_ok = (
                al_bool((r1 >= 19)) and
                (al_bool((r1 <= 25)) and al_bool(al_num_eq((dirty & xav_bit(al_wrap((r1 - 19)))), 0)))
            )
            s2_ok = (
                al_bool((r2 >= 19)) and
                (al_bool((r2 <= 25)) and al_bool(al_num_eq((dirty & xav_bit(al_wrap((r2 - 19)))), 0)))
            )
            s0 = xav_a64_inval_cs_slots(map_keys(saves), saves, off, al_wrap((off + 16)), (r1 if al_truthy(s1_ok) else -1), (r2 if al_truthy(s2_ok) else -1))
            s1 = (map_put(s0, r1, off) if al_truthy(s1_ok) else s0)
            s2 = (map_put(s1, r2, al_wrap((off + 8))) if al_truthy(s2_ok) else s1)
            return (dirty, s2)
    elif (al_eq(op, sym("ldur-x")) or al_eq(op, sym("ldr-x"))):
        rt = nth(1, ins)
        is_stk, boff = xav_a64_stk_base_off(nth(2, ins), st)
        if (al_truthy(is_stk) and (rt >= 19) and (rt <= 25)):
            b = xav_bit(al_wrap((rt - 19)))
            off = al_wrap((boff + nth(3, ins)))
            if ((rt in saves) and al_num_eq(saves.get(rt), off)):
                return ((dirty & (b ^ 127)), saves)
            else:
                return ((dirty | b), saves)
        else:
            return ((dirty | ((wmask >> 19) & 127)), saves)
    elif al_eq(op, sym("ldp-off")):
        is_stk, boff = xav_a64_stk_base_off(nth(3, ins), st)
        if (not al_truthy(is_stk)):
            return ((dirty | ((wmask >> 19) & 127)), saves)
        else:
            r1 = nth(1, ins)
            r2 = nth(2, ins)
            off = al_wrap((boff + al_wrap((8 * nth(4, ins)))))
            d1 = (
                (
                    lambda b:
                        ((dirty & (b ^ 127)) if ((r1 in saves) and al_num_eq(saves.get(r1), off)) else (dirty | b))
                )(xav_bit(al_wrap((r1 - 19))))
                if ((r1 >= 19) and (r1 <= 25))
                else dirty
            )
            d2 = (
                (
                    lambda b:
                        (
                            (d1 & (b ^ 127))
                            if ((r2 in saves) and al_num_eq(saves.get(r2), al_wrap((off + 8))))
                            else (d1 | b)
                        )
                )(xav_bit(al_wrap((r2 - 19))))
                if ((r2 >= 19) and (r2 <= 25))
                else d1
            )
            return (d2, saves)
    else:
        is_st, base, lo, hi = xav_a64_store_span(ins)
        is_stk, boff = (xav_a64_stk_base_off(base, st) if al_truthy(is_st) else (None, 0))
        s1 = (
            xav_a64_inval_cs_slots(map_keys(saves), saves, al_wrap((boff + lo)), al_wrap((boff + hi)), -1, -1)
            if al_truthy(is_stk)
            else saves
        )
        cs_w = ((wmask >> 19) & 127)
        return ((dirty | cs_w), s1)

# Resolve a base register to its exact `x28` TC offset if it is `x28` or in `tc-ptrs`, else `(values nil 0)`.
# local
def xav_a64_tc_base_off(base: int, tc_ptrs: XaiIntIntMap) -> tuple[bool, int]:
    if al_num_eq(base, 28):
        return (True, 0)
    elif (base in tc_ptrs):
        return (True, tc_ptrs.get(base))
    else:
        return (None, 0)

# Verify heap/TC register (`x26`, `x27`, `x28`) and platform register (`x18`) write legality, returning
# `(values err new-hp-rem)` where every bump of `x27` must prove `x27' <= x26` via `hp-cand` or `hp-rem`.
# local
def xav_a64_check_reserved_writes(ins: list[Any], st: list[Any], wmask: int, strict_p: bool, fn_name: str, idx: int) -> tuple[str, int]:
    op = head(ins)
    hp_rem = al_at(st, 10)
    consts = al_at(st, 13)
    tc_ptrs = al_at(st, 14)
    flags = al_at(st, 20)
    if (not al_num_eq((wmask & xav_bit(18)), 0)):
        return ((fn_name + "@" + str(idx) + ": forbidden write to platform register x18"), 0)
    elif (not al_num_eq((wmask & xav_bit(28)), 0)):
        return ((fn_name + "@" + str(idx) + ": forbidden modification of TC register x28"), 0)
    elif (not al_num_eq((wmask & xav_bit(26)), 0)):
        if ((not al_truthy(strict_p)) and
            (al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x"))) and
            al_num_eq(nth(1, ins), 26)):
            is_tc, toff = xav_a64_tc_base_off(nth(2, ins), tc_ptrs)
            if (al_truthy(is_tc) and al_num_eq(al_wrap((toff + nth(3, ins))), 70024)):
                return ("", 0)
            else:
                return ((fn_name + "@" + str(idx) + ": forbidden modification of heap-limit register x26"), 0)
        else:
            return ((fn_name + "@" + str(idx) + ": forbidden modification of heap-limit register x26"), 0)
    elif (not al_num_eq((wmask & xav_bit(27)), 0)):
        if ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and
            al_num_eq(nth(1, ins), 27) and
            al_num_eq(nth(2, ins), 27)):
            step = (al_wrap((nth(3, ins) * 4096)) if al_eq(op, sym("add-i12")) else nth(3, ins))
            if ((step <= 0) or (not al_num_eq((step & 7), 0))):
                return ((fn_name + "@" + str(idx) + ": unaligned or non-positive heap pointer bump on x27"), 0)
            elif (step > hp_rem):
                return ((fn_name + "@" + str(idx) + ": unchecked heap pointer bump on x27 without x26 limit proof"), 0)
            else:
                return ("", al_wrap((hp_rem - step)))
        elif ((al_eq(op, sym("add-r")) or al_eq(op, sym("add-ext"))) and
            al_num_eq(nth(1, ins), 27) and
            al_num_eq(nth(2, ins), 27) and
            (nth(3, ins) in consts)):
            step = consts.get(nth(3, ins))
            if ((step > 0) and al_num_eq((step & 7), 0) and (step <= hp_rem)):
                return ("", al_wrap((hp_rem - step)))
            else:
                return ((fn_name + "@" + str(idx) + ": unchecked heap pointer bump on x27 without x26 limit proof"), 0)
        elif (al_eq(op, sym("mov-rr")) and
            al_num_eq(nth(1, ins), 27) and
            (nth(2, ins) < 31) and
            (not al_num_eq((al_at(st, 9) & xav_bit(nth(2, ins))), 0))):
            return ("", 0)
        elif ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and
            al_num_eq(nth(1, ins), 27) and
            al_num_eq(nth(2, ins), 0) and
            (not al_num_eq((flags & 1), 0))):
            step = (al_wrap((nth(3, ins) * 4096)) if al_eq(op, sym("add-i12")) else nth(3, ins))
            if ((step > 0) and al_num_eq((step & 7), 0) and (step <= hp_rem)):
                return ("", al_wrap((hp_rem - step)))
            else:
                return ((fn_name + "@" + str(idx) + ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0)
        elif (al_eq(op, sym("add-r")) and
            al_num_eq(nth(1, ins), 27) and
            al_num_eq(nth(2, ins), 0) and
            (not al_num_eq((flags & 1), 0)) and
            (nth(3, ins) in consts)):
            step = consts.get(nth(3, ins))
            if ((step > 0) and al_num_eq((step & 7), 0) and (step <= hp_rem)):
                return ("", al_wrap((hp_rem - step)))
            else:
                return ((fn_name + "@" + str(idx) + ": unaligned or unchecked batch bump on x27 after rt_alloc"), 0)
        elif ((not al_truthy(strict_p)) and
            (al_eq(op, sym("ldr-x")) or al_eq(op, sym("ldur-x"))) and
            al_num_eq(nth(1, ins), 27)):
            is_tc, toff = xav_a64_tc_base_off(nth(2, ins), tc_ptrs)
            if (al_truthy(is_tc) and al_num_eq(al_wrap((toff + nth(3, ins))), 70016)):
                return ("", 0)
            else:
                return ((fn_name + "@" + str(idx) + ": corrupted heap pointer x27"), 0)
        else:
            return ((fn_name + "@" + str(idx) + ": corrupted heap pointer x27"), 0)
    else:
        if (al_eq(op, sym("bl")) and al_equal(nth(1, ins), "rt_alloc")):
            return ("", (consts.get(0) if ((0 in consts) and (consts.get(0) > 0)) else 0))
        elif (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
            return ("", 0)
        else:
            return ("", hp_rem)

# Advance per-GPR unsigned upper bounds `(ubnds, um)` across one AArch64 instruction.
# local
def xav_a64_step_ubnds(ins: list[Any], ubnds: XaiIntIntMap, um: int, wmask: int) -> tuple[XaiIntIntMap, int]:
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("movz")):
        rd = nth(1, ins)
        imm = nth(2, ins)
        hw = nth(3, ins)
        if ((rd < 31) and al_num_eq(hw, 0)):
            return (map_put(ubnds, rd, al_wrap((imm + 1))), (um | xav_bit(rd)))
        else:
            return xav_a64_ubnd_kill(ubnds, um, wmask)
    elif al_equal(__xar_case_k, sym("mov-rr")):
        rd = nth(1, ins)
        rn = nth(2, ins)
        if ((rd < 31) and (rn < 31) and (not al_num_eq((um & xav_bit(rn)), 0))):
            return (map_put(ubnds, rd, ubnds.get(rn)), (um | xav_bit(rd)))
        else:
            return xav_a64_ubnd_kill(ubnds, um, wmask)
    elif al_equal(__xar_case_k, sym("and-bm")):
        rd = nth(1, ins)
        immr = nth(3, ins)
        imms = nth(4, ins)
        if ((rd < 31) and al_num_eq(immr, 0) and (imms >= 0) and (imms <= 30)):
            return (map_put(ubnds, rd, al_wrap((1 << (al_wrap((imms + 1)) & 63)))), (um | xav_bit(rd)))
        else:
            return xav_a64_ubnd_kill(ubnds, um, wmask)
    elif al_equal(__xar_case_k, sym("ubfm")):
        rd = nth(1, ins)
        immr = nth(3, ins)
        imms = nth(4, ins)
        if ((rd < 31) and al_num_eq(imms, 63) and (immr >= 33)):
            return (map_put(ubnds, rd, al_wrap((1 << (al_wrap((64 - immr)) & 63)))), (um | xav_bit(rd)))
        elif ((rd < 31) and (imms >= immr) and (al_wrap((imms - immr)) <= 30)):
            return (map_put(ubnds, rd, al_wrap((1 << (al_wrap((al_wrap((imms - immr)) + 1)) & 63)))), (um | xav_bit(rd)))
        else:
            return xav_a64_ubnd_kill(ubnds, um, wmask)
    elif al_equal(__xar_case_k, sym("ldr-b")) or al_equal(__xar_case_k, sym("ldur-b")) or al_equal(__xar_case_k, sym("ldr-rb")):
        rd = nth(1, ins)
        if (rd < 31):
            return (map_put(ubnds, rd, 256), (um | xav_bit(rd)))
        else:
            return (ubnds, um)
    elif al_equal(__xar_case_k, sym("ldr-h")) or al_equal(__xar_case_k, sym("ldur-h")) or al_equal(__xar_case_k, sym("ldr-rh")):
        rd = nth(1, ins)
        if (rd < 31):
            return (map_put(ubnds, rd, 65536), (um | xav_bit(rd)))
        else:
            return (ubnds, um)
    elif al_equal(__xar_case_k, sym("cset")):
        rd = nth(1, ins)
        if (rd < 31):
            return (map_put(ubnds, rd, 2), (um | xav_bit(rd)))
        else:
            return (ubnds, um)
    else:
        return xav_a64_ubnd_kill(ubnds, um, wmask)

# Advance tracked small GPR constants `consts` (used for large `sub-ext sp` and `add-r x27` checks).
# local
def xav_a64_step_consts(ins: list[Any], consts: XaiIntIntMap, wmask: int) -> XaiIntIntMap:
    op = head(ins)
    if (al_eq(op, sym("adr-lbl")) and
        (nth(1, ins) < 31) and
        al_truthy(xav_a64_local_lbl_p(nth(2, ins)))):
        return map_put(consts, nth(1, ins), xav_a64_code_lbl_mark())
    elif (al_eq(op, sym("movz")) and (nth(1, ins) < 31)):
        rd = nth(1, ins)
        imm = nth(2, ins)
        hw = nth(3, ins)
        if (hw <= 2):
            return map_put(consts, rd, al_wrap((imm << (al_wrap((hw * 16)) & 63))))
        else:
            return map_del(consts, rd)
    elif (al_eq(op, sym("movk")) and
        (nth(1, ins) < 31) and
        (nth(1, ins) in consts) and
        (nth(3, ins) <= 2)):
        rd = nth(1, ins)
        imm = nth(2, ins)
        sh = al_wrap((nth(3, ins) * 16))
        old = consts.get(rd)
        cleared = (old & (al_wrap((65535 << (sh & 63))) ^ 281474976710655))
        return map_put(consts, rd, (cleared | al_wrap((imm << (sh & 63)))))
    elif (al_eq(op, sym("mov-rr")) and
        (nth(1, ins) < 31) and
        (nth(2, ins) < 31) and
        (nth(2, ins) in consts)):
        return map_put(consts, nth(1, ins), consts.get(nth(2, ins)))
    else:
        return xav_a64_del_mask_loop(consts, wmask, 0)

# Advance stack/frame fields `(sp-off framed fp-saved fp-off)` and check `x29`/`x30`/`sp` invariants.
# local
def xav_a64_step_frame(ins: list[Any], st: list[Any], wmask: int, fn_name: str, idx: int, next_brk: bool) -> tuple[bool, int, bool, bool, int, str]:
    op = head(ins)
    sp = al_at(st, 0)
    fr = al_at(st, 1)
    fps = al_at(st, 2)
    fpo = al_at(st, 3)
    consts = al_at(st, 13)
    if al_equal(ins, [sym("stp-pre"), 29, 30, 31, -2]):
        if (al_truthy(fr) or al_truthy(fps)):
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": nested stp-pre x29/x30 while frame is active"))
        else:
            return (True, al_wrap((sp - 16)), None, True, al_wrap((sp - 16)), "")
    elif (al_eq(op, sym("stp-pre")) and al_num_eq(nth(3, ins), 31)):
        d = al_wrap((8 * nth(4, ins)))
        if ((d < 0) and al_num_eq((d & 15), 0)):
            return (True, al_wrap((sp + d)), fr, fps, fpo, "")
        else:
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unaligned or non-negative stp-pre on sp"))
    elif al_equal(ins, [sym("ldp-post"), 29, 30, 31, 2]):
        if (al_truthy(fps) and al_num_eq(sp, fpo)):
            return (True, al_wrap((sp + 16)), None, None, 0, "")
        else:
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unbalanced ldp-post x29/x30 (fps=" + str(fps) + " sp=" + str(sp) + " fp=" + str(fpo) + ")"))
    elif (al_eq(op, sym("ldp-post")) and al_num_eq(nth(3, ins), 31)):
        d = al_wrap((8 * nth(4, ins)))
        nsp = al_wrap((sp + d))
        if ((not al_num_eq((wmask & (xav_bit(29) | xav_bit(30))), 0)) and
            (not (al_equal(ins, [sym("ldp-post"), 9, 30, 31, 2]) and
                (not al_num_eq((al_at(st, 20) & 4), 0)) and
                (al_at(st, 21) < 0) and
                al_num_eq(sp, al_at(st, 21))))):
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": ldp-post reloads x29/x30 from an unverified stack slot"))
        elif ((d > 0) and
            al_num_eq((d & 15), 0) and
            (nsp <= (fpo if (al_truthy(fr) or al_truthy(fps)) else 0))):
            return (True, nsp, fr, fps, fpo, "")
        else:
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unbalanced ldp-post on sp"))
    elif al_equal(ins, [sym("mov-rr"), 29, 31]):
        if (al_truthy(fps) and (not al_truthy(fr)) and al_num_eq(sp, fpo)):
            return (True, sp, True, True, fpo, "")
        else:
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": corrupted frame pointer x29 setup"))
    elif al_equal(ins, [sym("mov-rr"), 31, 29]):
        if al_truthy(fr):
            return (True, fpo, fr, fps, fpo, "")
        else:
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": mov sp, x29 without active frame"))
    elif (al_eq(op, sym("mov-rr")) and al_num_eq(nth(1, ins), 31)):
        return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": untracked modification of sp"))
    elif ((al_eq(op, sym("sub-i")) or
            al_eq(op, sym("sub-i12")) or
            al_eq(op, sym("add-i")) or
            al_eq(op, sym("add-i12"))) and
        al_num_eq(nth(1, ins), 31)):
        if (not al_num_eq(nth(2, ins), 31)):
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": sp set from non-sp base register"))
        else:
            mag = (
                al_wrap((nth(3, ins) * 4096))
                if (al_eq(op, sym("sub-i12")) or al_eq(op, sym("add-i12")))
                else nth(3, ins)
            )
            nsp = (
                al_wrap((sp - mag))
                if (al_eq(op, sym("sub-i")) or al_eq(op, sym("sub-i12")))
                else al_wrap((sp + mag))
            )
            if (not al_num_eq((nsp & 15), 0)):
                return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unaligned stack pointer sp (" + str(nsp) + ")"))
            elif (nsp > (fpo if (al_truthy(fr) or al_truthy(fps)) else 0)):
                return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": stack pointer sp raised above frame base"))
            else:
                return (True, nsp, fr, fps, fpo, "")
    elif ((al_eq(op, sym("sub-ext")) or al_eq(op, sym("add-ext"))) and al_num_eq(nth(1, ins), 31)):
        if (al_num_eq(nth(2, ins), 31) and (nth(3, ins) in consts)):
            mag = consts.get(nth(3, ins))
            nsp = (al_wrap((sp - mag)) if al_eq(op, sym("sub-ext")) else al_wrap((sp + mag)))
            if ((mag > 0) and
                al_num_eq((nsp & 15), 0) and
                (nsp <= (fpo if (al_truthy(fr) or al_truthy(fps)) else 0))):
                return (True, nsp, fr, fps, fpo, "")
            else:
                return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unaligned or out-of-range sp ext adjustment"))
        else:
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unknown dynamic sp adjustment"))
    elif (not al_num_eq((wmask & xav_bit(29)), 0)):
        return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": corrupted frame pointer x29"))
    elif (al_eq(op, sym("bl")) or al_eq(op, sym("blr"))):
        noreturn_trap = (
            (next_brk if al_truthy(xav_a64_trap_lbl_p(nth(1, ins))) else None)
            if al_eq(op, sym("bl"))
            else None
        )
        if (not al_num_eq((sp & 15), 0)):
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": unaligned stack pointer sp at call"))
        elif ((not al_truthy(fps)) and (not al_truthy(noreturn_trap))):
            return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": call clobbers unsaved link register x30"))
        else:
            return (True, sp, fr, fps, fpo, "")
    elif (not al_num_eq((wmask & xav_bit(30)), 0)):
        return (None, sp, fr, fps, fpo, (fn_name + "@" + str(idx) + ": corrupted link register x30"))
    else:
        return (True, sp, fr, fps, fpo, "")

# Check function exit invariants at `ret`, non-trap tail-`b`, or closure tail-`br`.
# local
def xav_a64_check_exit(st: list[Any], fn_name: str, idx: int, what: str) -> str:
    if (al_truthy(al_at(st, 1)) or al_truthy(al_at(st, 2))):
        return (fn_name + "@" + str(idx) + ": " + what + " with unbalanced x29/x30 frame still active")
    elif (not al_num_eq(al_at(st, 0), 0)):
        return (fn_name + "@" + str(idx) + ": " + what + " with unbalanced stack pointer sp (" + str(al_at(st, 0)) + ")")
    elif (not al_num_eq(al_at(st, 4), 0)):
        return (fn_name + "@" + str(idx) + ": " + what + " with unrestored callee-saved register(s) mask=" + str(al_at(st, 4)))
    else:
        return ""

# Advance exact `tc-ptrs`, `stk-ptrs` (unified entry-SP-relative, framed or unframed), `unk-m`, and catch-record
# provenance `(ctop-m, ccand-m, crec-m)` using a strict whitelist: ANY non-whitelisted op reading a pointer value
# taints its written GPRs into `unk-m`, and non-plain TC loads taint their destination into `unk-m`.
# local
def xav_a64_step_ptrs(ins: list[Any], st: list[Any], wmask: int, framed: bool, sp_off: int, fp_off: int) -> tuple[XaiIntIntMap, XaiIntIntMap, int, int, int, int]:
    op = head(ins)
    keep = (wmask ^ 2147483647)
    tc_in = al_at(st, 14)
    stk_in = al_at(st, 15)
    unk_in = al_at(st, 16)
    ctop_in = al_at(st, 17)
    ccand_in = al_at(st, 18)
    crec_in = al_at(st, 19)
    tc0 = map_put(xav_a64_del_mask_loop(tc_in, wmask, 0), 28, 0)
    stk0 = xav_a64_del_mask_loop(stk_in, wmask, 0)
    unk0 = (unk_in & keep)
    ctop0 = (ctop_in & keep)
    ccand0 = (ccand_in & keep)
    crec0 = (crec_in & keep)
    consts = al_at(st, 13)
    rd = (nth(1, ins) if (pairp(tail(ins)) and al_truthy(fixnump(nth(1, ins)))) else -1)
    rbit = (xav_bit(rd) if ((rd >= 0) and (rd < 31)) else 0)
    if (al_equal(ins, [sym("ldp-post"), 9, 30, 31, 2]) and
        (not al_num_eq((al_at(st, 20) & 4), 0)) and
        (al_at(st, 21) < 0) and
        al_num_eq(al_at(st, 0), al_at(st, 21))):
        return (tc0, stk0, (unk0 | xav_bit(9)), (ctop0 | xav_bit(9)), ccand0, crec0)
    elif ((al_eq(op, sym("ldr-x")) or
            al_eq(op, sym("ldur-x")) or
            al_eq(op, sym("ldr-w")) or
            al_eq(op, sym("ldur-w")) or
            al_eq(op, sym("ldrsw-x")) or
            al_eq(op, sym("ldursw-x")) or
            al_eq(op, sym("ldr-h")) or
            al_eq(op, sym("ldur-h")) or
            al_eq(op, sym("ldrsh-x")) or
            al_eq(op, sym("ldursh-x")) or
            al_eq(op, sym("ldr-b")) or
            al_eq(op, sym("ldur-b")) or
            al_eq(op, sym("ldrsb-x")) or
            al_eq(op, sym("ldursb-x"))) and
        (rbit > 0)):
        is_tc, toff = xav_a64_tc_base_off(nth(2, ins), tc_in)
        if ((not al_truthy(is_tc)) and
            al_eq(op, sym("ldr-x")) and
            al_num_eq(nth(3, ins), 0) and
            (nth(2, ins) < 31) and
            (not al_num_eq(((ctop_in | crec_in) & xav_bit(nth(2, ins))), 0))):
            return (tc0, stk0, (unk0 | rbit), (ctop0 | rbit), ccand0, crec0)
        elif (not al_truthy(is_tc)):
            return (tc0, stk0, unk0, ctop0, ccand0, crec0)
        elif (al_eq(op, sym("ldr-x")) and al_num_eq(al_wrap((toff + nth(3, ins))), 208)):
            return (tc0, stk0, (unk0 | rbit), (ctop0 | rbit), ccand0, crec0)
        elif al_truthy(xav_a64_tc_plain_load_off_p(al_wrap((toff + nth(3, ins))))):
            return (tc0, stk0, unk0, ctop0, ccand0, crec0)
        else:
            return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
    elif ((al_eq(op, sym("ldp-off")) or al_eq(op, sym("ldp-post"))) and
        (al_num_eq(nth(3, ins), 28) or (nth(3, ins) in tc_in))):
        return (tc0, stk0, (unk0 | wmask), ctop0, ccand0, crec0)
    elif al_num_eq((wmask & 2147483647), 0):
        return (tc0, stk0, unk0, ctop0, ccand0, crec0)
    elif (al_eq(op, sym("mov-rr")) and (rbit > 0)):
        rn = nth(2, ins)
        if al_num_eq(rn, 28):
            return (map_put(tc0, rd, 0), stk0, unk0, ctop0, ccand0, crec0)
        elif (rn in tc_in):
            return (map_put(tc0, rd, tc_in.get(rn)), stk0, unk0, ctop0, ccand0, crec0)
        elif (al_truthy(framed) and al_num_eq(rn, 29)):
            return (tc0, map_put(stk0, rd, fp_off), unk0, ctop0, ccand0, crec0)
        elif al_num_eq(rn, 29):
            return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
        elif al_num_eq(rn, 31):
            return (tc0, map_put(stk0, rd, sp_off), unk0, ctop0, ccand0, crec0)
        elif (rn in stk_in):
            return (tc0, map_put(stk0, rd, stk_in.get(rn)), unk0, ctop0, ccand0, crec0)
        elif ((rn < 31) and (not al_num_eq((crec_in & xav_bit(rn)), 0))):
            return (tc0, stk0, unk0, ctop0, ccand0, (crec0 | rbit))
        elif ((rn < 31) and (not al_num_eq((ctop_in & xav_bit(rn)), 0))):
            return (tc0, stk0, (unk0 | rbit), (ctop0 | rbit), ccand0, crec0)
        elif ((rn < 31) and (not al_num_eq((ccand_in & xav_bit(rn)), 0))):
            return (tc0, stk0, (unk0 | rbit), ctop0, (ccand0 | rbit), crec0)
        elif ((rn < 31) and (not al_num_eq((unk_in & xav_bit(rn)), 0))):
            return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
        else:
            return (tc0, stk0, unk0, ctop0, ccand0, crec0)
    elif ((al_eq(op, sym("add-i")) or
            al_eq(op, sym("add-i12")) or
            al_eq(op, sym("sub-i")) or
            al_eq(op, sym("sub-i12"))) and
        (rbit > 0)):
        rn = nth(2, ins)
        mag = (
            al_wrap((nth(3, ins) * 4096))
            if (al_eq(op, sym("add-i12")) or al_eq(op, sym("sub-i12")))
            else nth(3, ins)
        )
        delta = (al_wrap((0 - mag)) if (al_eq(op, sym("sub-i")) or al_eq(op, sym("sub-i12"))) else mag)
        if (al_num_eq(rn, 28) or (rn in tc_in)):
            return (map_put(tc0, rd, al_wrap(((0 if al_num_eq(rn, 28) else tc_in.get(rn)) + delta))), stk0, unk0, ctop0, ccand0, crec0)
        elif ((al_truthy(framed) and al_num_eq(rn, 29)) or al_num_eq(rn, 31) or (rn in stk_in)):
            bo = (fp_off if al_num_eq(rn, 29) else (sp_off if al_num_eq(rn, 31) else stk_in.get(rn)))
            return (tc0, map_put(stk0, rd, al_wrap((bo + delta))), unk0, ctop0, ccand0, crec0)
        elif (al_eq(op, sym("add-i")) and
            al_num_eq(delta, 32) and
            (rn < 31) and
            (not al_num_eq((ctop_in & xav_bit(rn)), 0))):
            return (tc0, stk0, (unk0 | rbit), ctop0, (ccand0 | rbit), crec0)
        elif (al_num_eq(rn, 29) or
            ((rn < 31) and (not al_num_eq(((unk_in | (ctop_in | (ccand_in | crec_in))) & xav_bit(rn)), 0)))):
            return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
        else:
            return (tc0, stk0, unk0, ctop0, ccand0, crec0)
    elif ((al_eq(op, sym("add-r")) or
            al_eq(op, sym("sub-r")) or
            al_eq(op, sym("add-ext")) or
            al_eq(op, sym("sub-ext"))) and
        (rbit > 0)):
        rn = nth(2, ins)
        rm = nth(3, ins)
        is_sub = (al_eq(op, sym("sub-r")) or al_eq(op, sym("sub-ext")))
        has_c = al_bool((rm in consts))
        delta = (
            (al_wrap((0 - consts.get(rm))) if al_truthy(is_sub) else consts.get(rm))
            if al_truthy(has_c)
            else 0
        )
        pm = (xav_a64_all_ptr_mask(st) | (xav_bit(31) if (al_eq(op, sym("add-ext")) or al_eq(op, sym("sub-ext"))) else 0))
        rm_ptr = (al_bool((rm < 31)) and al_bool((not al_num_eq((pm & xav_bit(rm)), 0))))
        if ((not al_truthy(rm_ptr)) and (al_num_eq(rn, 28) or (rn in tc_in))):
            if al_truthy(has_c):
                return (map_put(tc0, rd, al_wrap(((0 if al_num_eq(rn, 28) else tc_in.get(rn)) + delta))), stk0, unk0, ctop0, ccand0, crec0)
            else:
                return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
        elif ((not al_truthy(rm_ptr)) and
            ((al_truthy(framed) and al_num_eq(rn, 29)) or
                ((al_eq(op, sym("add-ext")) or al_eq(op, sym("sub-ext"))) and al_num_eq(rn, 31)) or
                (rn in stk_in))):
            if al_truthy(has_c):
                bo = (fp_off if al_num_eq(rn, 29) else (sp_off if al_num_eq(rn, 31) else stk_in.get(rn)))
                return (tc0, map_put(stk0, rd, al_wrap((bo + delta))), unk0, ctop0, ccand0, crec0)
            else:
                return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
        elif (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & pm), 0)):
            return (tc0, stk0, (unk0 | rbit), ctop0, ccand0, crec0)
        else:
            return (tc0, stk0, unk0, ctop0, ccand0, crec0)
    else:
        pm = (xav_a64_all_ptr_mask(st) | xav_bit(31))
        reads_ptr = al_bool((not al_num_eq((xav_a64_gpr_val_read_mask(ins) & pm), 0)))
        return (tc0, stk0, ((unk0 | (wmask & 2147483647)) if al_truthy(reads_ptr) else unk0), ctop0, ccand0, crec0)

# Advance `hp-pre` (`r -> exact positive byte delta above x27`, or `-1` for dynamic size); clears completely
# whenever `x27` or `x26` is modified so stale pre-bump sums cannot re-lift `hp-rem`.
# local
def xav_a64_step_hp_pre(ins: list[Any], hp_pre: XaiIntIntMap, consts: XaiIntIntMap, wmask: int) -> XaiIntIntMap:
    if (not al_num_eq((wmask & (xav_bit(27) | xav_bit(26))), 0)):
        return {}
    else:
        op = head(ins)
        hp0 = xav_a64_del_mask_loop(hp_pre, wmask, 0)
        rd = (nth(1, ins) if (pairp(tail(ins)) and al_truthy(fixnump(nth(1, ins)))) else -1)
        if ((rd < 0) or (rd >= 31)):
            return hp0
        elif ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and al_num_eq(nth(2, ins), 27)):
            d = (al_wrap((nth(3, ins) * 4096)) if al_eq(op, sym("add-i12")) else nth(3, ins))
            if (d > 0):
                return map_put(hp0, rd, d)
            else:
                return hp0
        elif ((al_eq(op, sym("add-i")) or al_eq(op, sym("add-i12"))) and (nth(2, ins) in hp_pre)):
            b = hp_pre.get(nth(2, ins))
            d = (al_wrap((nth(3, ins) * 4096)) if al_eq(op, sym("add-i12")) else nth(3, ins))
            if ((b > 0) and (d > 0)):
                return map_put(hp0, rd, al_wrap((b + d)))
            else:
                return map_put(hp0, rd, -1)
        elif ((al_eq(op, sym("add-r")) or al_eq(op, sym("add-ext"))) and al_num_eq(nth(2, ins), 27)):
            rm = nth(3, ins)
            if ((rm in consts) and (consts.get(rm) > 0)):
                return map_put(hp0, rd, consts.get(rm))
            else:
                return map_put(hp0, rd, -1)
        else:
            return hp0

# Check per-instruction policy rules (calls, indirect calls, `adr-lbl`/`adr-str-x`, and FP/SIMD pointer escape).
# local
def xav_a64_check_inst_policy(ins: list[Any], st: list[Any], fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str, idx: int) -> str:
    op = head(ins)
    if al_eq(op, sym("bl")):
        return xav_a64_target_policy_err(nth(1, ins), fn_entries, strict_p, fn_name, idx)
    elif al_eq(op, sym("blr")):
        if (not al_num_eq((al_at(st, 12) & xav_bit(nth(1, ins))), 0)):
            return ""
        else:
            return (fn_name + "@" + str(idx) + ": unvalidated indirect call blr x" + str(nth(1, ins)))
    elif (al_eq(op, sym("adr-lbl")) or al_eq(op, sym("adr-lbl-add"))):
        return xav_a64_adr_policy_err(nth(2, ins), fn_entries, local_lbls, strict_p, fn_name, idx)
    elif al_eq(op, sym("adr-str-x")):
        glbl = nth(3, ins)
        if (not (stringp(glbl) and
            (al_truthy(xav_str_starts_with_p(glbl, "xglb_")) or
                al_truthy(xav_str_starts_with_p(glbl, "xpc_"))))):
            return (fn_name + "@" + str(idx) + ": forbidden adr-str-x to non-global/counter label: " + str(glbl))
        elif (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & xav_a64_all_ptr_mask(st)), 0)):
            return (fn_name + "@" + str(idx) + ": forbidden adr-str-x escaping TC/frame/stack pointer to global: " + glbl)
        else:
            return ""
    elif (al_eq(op, sym("fmov-dx")) or
        al_eq(op, sym("fmov-sx")) or
        al_eq(op, sym("scvtf-dx")) or
        al_eq(op, sym("v-dup-gpr"))):
        if (not al_num_eq((xav_a64_gpr_val_read_mask(ins) & xav_a64_all_ptr_mask(st)), 0)):
            return (fn_name + "@" + str(idx) + ": forbidden move of TC/frame/stack pointer into FP/SIMD register")
        else:
            return ""
    else:
        return ""

# Update saved catch-top spill tracking `(flags, x9-save-sp)` across one instruction, invalidating `x9-save-sp`
# if any stack store overlaps `[x9-save-sp, x9-save-sp + 16)` or if `sp` rises above it.
# local
def xav_a64_step_x9_save(ins: list[Any], st: list[Any], wmask: int, nsp: int, f1: int) -> tuple[int, int]:
    x9s = al_at(st, 21)
    if (al_equal(ins, [sym("stp-pre"), 9, 30, 31, -2]) and (not al_num_eq((f1 & 2), 0))):
        return ((f1 | 4), nsp)
    elif (al_equal(ins, [sym("ldp-post"), 9, 30, 31, 2]) and
        (not al_num_eq((f1 & 4), 0)) and
        (x9s < 0) and
        al_num_eq(al_at(st, 0), x9s)):
        return (((f1 & (4 ^ 63)) | 2), 0)
    else:
        f_w9 = ((f1 & (2 ^ 63)) if (not al_num_eq((wmask & xav_bit(9)), 0)) else f1)
        clob = (
            None
            if (x9s >= 0)
            else (
                True
                if (nsp > x9s)
                else (
                    lambda is_st, base, lo, hi:
                        (
                            None
                            if (not al_truthy(is_st))
                            else (
                                lambda is_stk, boff:
                                    (
                                        (
                                            al_bool((al_wrap((boff + lo)) < al_wrap((x9s + 16)))) and
                                            al_bool((al_wrap((boff + hi)) > x9s))
                                        )
                                        if al_truthy(is_stk)
                                        else None
                                    )
                            )(*(xav_a64_stk_base_off(base, st)))
                        )
                )(*(xav_a64_store_span(ins)))
            )
        )
        if al_truthy(clob):
            return ((f_w9 & (4 ^ 63)), 0)
        else:
            return (f_w9, x9s)

# Step one non-branch AArch64 instruction (including `bl`/`blr`), returning `(values ok next-st err)`.
# local
def xav_a64_step_inst(ins: list[Any], st: list[Any], fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str, idx: int, next_brk: bool) -> tuple[bool, list[Any], str]:
    op = head(ins)
    wmask = xav_a64_gpr_write_mask(ins)
    e_st = xav_a64_check_store(ins, st, strict_p, fn_name, idx)
    if (not al_equal(e_st, "")):
        return (None, st, e_st)
    else:
        e_res, nhp_rem = xav_a64_check_reserved_writes(ins, st, wmask, strict_p, fn_name, idx)
        e_pol = (
            xav_a64_check_inst_policy(ins, st, fn_entries, local_lbls, strict_p, fn_name, idx)
            if al_equal(e_res, "")
            else e_res
        )
        if (not al_equal(e_pol, "")):
            return (None, st, e_pol)
        else:
            okf, nsp, nfr, nfps, nfpo, ef = xav_a64_step_frame(ins, st, wmask, fn_name, idx, next_brk)
            if (not al_truthy(okf)):
                return (None, st, ef)
            else:
                ndirty, nsaves0 = xav_a64_step_cs(ins, st, wmask)
                nsaves = ({} if (al_truthy(al_at(st, 2)) and (not al_truthy(nfps))) else nsaves0)
                nub, num = xav_a64_step_ubnds(ins, al_at(st, 6), al_at(st, 7), wmask)
                ntc, nstk, nunk, nctop, nccand, ncrec = xav_a64_step_ptrs(ins, st, wmask, nfr, nsp, nfpo)
                nconsts = xav_a64_step_consts(ins, al_at(st, 13), wmask)
                nhp_pre = xav_a64_step_hp_pre(ins, al_at(st, 8), al_at(st, 13), wmask)
                keep = (wmask ^ 2147483647)
                hp_cand = (0 if (not al_num_eq((wmask & (xav_bit(27) | xav_bit(26))), 0)) else (al_at(st, 9) & keep))
                clo0 = (al_at(st, 11) & keep)
                clo_m = (
                    (clo0 | xav_bit(nth(1, ins)))
                    if (al_eq(op, sym("mov-rr")) and
                        (nth(1, ins) < 31) and
                        (nth(2, ins) < 31) and
                        (not al_num_eq((al_at(st, 11) & xav_bit(nth(2, ins))), 0)))
                    else clo0
                )
                clofn0 = (al_at(st, 12) & keep)
                clofn_m = (
                    (clofn0 | xav_bit(nth(1, ins)))
                    if (al_eq(op, sym("ldur-x")) and
                        (nth(1, ins) < 31) and
                        al_num_eq(nth(3, ins), 4) and
                        (not al_num_eq((al_at(st, 11) & xav_bit(nth(2, ins))), 0)) and
                        al_num_eq((xav_a64_all_ptr_mask(st) & xav_bit(nth(2, ins))), 0))
                    else clofn0
                )
                f0 = (al_at(st, 20) & (1 ^ 63))
                f1 = ((f0 | 1) if (al_eq(op, sym("bl")) and al_equal(nth(1, ins), "rt_alloc")) else f0)
                f2, nx9s = xav_a64_step_x9_save(ins, st, wmask, nsp, f1)
                return (True, xav_a64_mk_st(nsp, nfr, nfps, nfpo, ndirty, nsaves, nub, num, nhp_pre, hp_cand, nhp_rem, clo_m, clofn_m, nconsts, ntc, nstk, nunk, nctop, nccand, ncrec, f2, nx9s), "")

# Return true when AArch64 opcode `op` terminates a basic block.
# local
def xav_a64_term_op_p(op) -> bool:
    __xar_case_k = op
    if al_equal(__xar_case_k, sym("b")) or al_equal(__xar_case_k, sym("br")) or al_equal(__xar_case_k, sym("ret")) or al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")) or al_equal(__xar_case_k, sym("brk")):
        return True
    else:
        return None

# Build `(imap bmap l2b local-lbls)` for one AArch64 function's instruction list.
# local
def xav_a64_index_loop(insts: list[Any], idx: int, cur_s: int, nb: int, prev_term: bool, blks_rev: list[Any], l2b: XaiStrIntMap, llbls: XaiStrSet) -> list[Any]:
    if (insts is None):
        b2 = (cons(cons(cur_s, idx), blks_rev) if (idx > cur_s) else blks_rev)
        return [reverse(b2), l2b, llbls]
    else:
        ins = head(insts)
        op = (head(ins) if pairp(ins) else None)
        is_lbl = al_eq(op, sym("lbl"))
        split = ((is_lbl if al_truthy(is_lbl) else prev_term) if (idx > cur_s) else None)
        blks1 = (cons(cons(cur_s, idx), blks_rev) if al_truthy(split) else blks_rev)
        ns = (idx if al_truthy(split) else cur_s)
        nb1 = (al_wrap((nb + 1)) if al_truthy(split) else nb)
        lk = (xav_lbl_key(nth(1, ins)) if al_truthy(is_lbl) else None)
        l2b1 = (map_put(l2b, lk, nb1) if al_truthy(is_lbl) else l2b)
        ll1 = (map_put(llbls, lk, True) if al_truthy(is_lbl) else llbls)
        return xav_a64_index_loop(tail(insts), al_wrap((idx + 1)), ns, nb1, xav_a64_term_op_p(op), blks1, l2b1, ll1)

# Validate all instructions in `imap` linearly (opcode legality, operand bounds, `brk` placement, no dup labels).
# local
def xav_a64_precheck_loop(imap: list[Any], i: int, n: int, prev_trap_bl: bool, fn_name: str) -> str:
    if (i >= n):
        return ""
    else:
        ins = al_at(imap, i)
        e = xav_a64_check_inst_op(ins, fn_name, i, prev_trap_bl)
        if (not al_equal(e, "")):
            return e
        else:
            is_trap_bl = (
                (xav_a64_trap_lbl_p(nth(1, ins)) if al_eq(head(ins), sym("bl")) else None)
                if pairp(ins)
                else None
            )
            return xav_a64_precheck_loop(imap, al_wrap((i + 1)), n, is_trap_bl, fn_name)

# Clone an AArch64 22-slot abstract state vector for an edge refinement.
# local
def xav_a64_st_clone(st: list[Any]) -> list[Any]:
    return [
        al_at(st, 0),
        al_at(st, 1),
        al_at(st, 2),
        al_at(st, 3),
        al_at(st, 4),
        al_at(st, 5),
        al_at(st, 6),
        al_at(st, 7),
        al_at(st, 8),
        al_at(st, 9),
        al_at(st, 10),
        al_at(st, 11),
        al_at(st, 12),
        al_at(st, 13),
        al_at(st, 14),
        al_at(st, 15),
        al_at(st, 16),
        al_at(st, 17),
        al_at(st, 18),
        al_at(st, 19),
        al_at(st, 20),
        al_at(st, 21)
    ]

# Apply an unsigned upper-bound refinement `(r < u)` onto an AArch64 abstract state.
# local
def xav_a64_st_with_ubnd(st: list[Any], r: int, u: int) -> list[Any]:
    nu, nm = xav_a64_ubnd_tighten(al_at(st, 6), al_at(st, 7), r, u)
    nv = xav_a64_st_clone(st)
    return map_put(map_put(nv, 6, nu), 7, nm)

# Set bit `bit` on slot `slot` of an AArch64 abstract state (for `hp-cand`, `clo-m`, `flags` edge refinements).
# local
def xav_a64_st_set_bit(st: list[Any], slot: int, bit: int) -> list[Any]:
    nv = xav_a64_st_clone(st)
    return map_put(nv, slot, (al_at(st, slot) | bit))

# Promote `r` to verified catch-record `crec-m` (clearing `unk-m` and `ccand-m` bits) on a proven `< x28+63392` edge.
# local
def xav_a64_st_promote_crec(st: list[Any], r: int) -> list[Any]:
    b = xav_bit(r)
    clr = (b ^ 2147483647)
    nv = xav_a64_st_clone(st)
    return map_put(map_put(map_put(nv, 16, (al_at(st, 16) & clr)), 18, (al_at(st, 18) & clr)), 19, (al_at(st, 19) | b))

# Record a proven nursery limit check (`r <= x26`): set `hp-cand` bit and lift `hp-rem` if `hp-pre[r] > 0`.
# local
def xav_a64_st_prove_hp(st: list[Any], r: int) -> list[Any]:
    nv = xav_a64_st_set_bit(st, 9, xav_bit(r))
    d = al_map_get_or(al_at(st, 8), r, 0)
    if (d > al_at(st, 10)):
        return map_put(nv, 10, d)
    else:
        return nv

# Compute taken and fallthrough refined states for a conditional branch ending block `[s, e)`.
# local
def xav_a64_refine_branch(imap: list[Any], s: int, e: int, st: list[Any]) -> tuple[list[Any], list[Any]]:
    i0 = al_wrap((e - 1))
    ins0 = al_at(imap, i0)
    op0 = head(ins0)
    if al_eq(op0, sym("cbz")):
        r = nth(1, ins0)
        st_t = xav_a64_st_with_ubnd(st, r, 1)
        is_catch = (al_bool(al_num_eq(r, 9)) and al_bool((not al_num_eq((al_at(st, 17) & xav_bit(9)), 0))))
        st_f = (xav_a64_st_set_bit(st, 20, 2) if al_truthy(is_catch) else st)
        return (st_t, st_f)
    elif al_eq(op0, sym("bcond")):
        cc = nth(1, ins0)
        if (i0 < al_wrap((s + 1))):
            return (st, st)
        else:
            ins1 = al_at(imap, al_wrap((i0 - 1)))
            op1 = head(ins1)
            if (al_eq(op1, sym("cmp-i")) and (nth(1, ins1) < 31)):
                r = nth(1, ins1)
                k = nth(2, ins1)
                clo_src = (
                    (
                        lambda ins2:
                            (
                                nth(2, ins2)
                                if (al_eq(head(ins2), sym("and-bm")) and
                                    al_num_eq(nth(1, ins2), r) and
                                    (nth(2, ins2) < 31) and
                                    (not al_num_eq(nth(2, ins2), r)) and
                                    al_num_eq(nth(3, ins2), 0) and
                                    al_num_eq(nth(4, ins2), 2))
                                else -1
                            )
                    )(al_at(imap, al_wrap((i0 - 2))))
                    if (al_num_eq(k, 4) and (i0 >= al_wrap((s + 2))))
                    else -1
                )
                if ((al_equal(cc, "cs") or al_equal(cc, "hs") or al_equal(cc, "ae")) and (k >= 1)):
                    return (st, xav_a64_st_with_ubnd(st, r, k))
                elif (al_equal(cc, "hi") or al_equal(cc, "a")):
                    return (st, xav_a64_st_with_ubnd(st, r, al_wrap((k + 1))))
                elif ((al_equal(cc, "cc") or al_equal(cc, "lo") or al_equal(cc, "b")) and (k >= 1)):
                    return (xav_a64_st_with_ubnd(st, r, k), st)
                elif (al_equal(cc, "ls") or al_equal(cc, "be")):
                    return (xav_a64_st_with_ubnd(st, r, al_wrap((k + 1))), st)
                elif (al_equal(cc, "eq") or al_equal(cc, "e")):
                    st_t1 = xav_a64_st_with_ubnd(st, r, al_wrap((k + 1)))
                    return ((xav_a64_st_set_bit(st_t1, 11, xav_bit(clo_src)) if (clo_src >= 0) else st_t1), st)
                elif (al_equal(cc, "ne") and (clo_src >= 0)):
                    return (st, xav_a64_st_set_bit(st, 11, xav_bit(clo_src)))
                else:
                    return (st, st)
            elif (al_eq(op1, sym("cmp-r")) and
                al_num_eq(nth(2, ins1), 26) and
                (nth(1, ins1) < 31) and
                (nth(1, ins1) in al_at(st, 8))):
                r = nth(1, ins1)
                if (al_equal(cc, "hi") or al_equal(cc, "a")):
                    return (st, xav_a64_st_prove_hp(st, r))
                elif (al_equal(cc, "ls") or al_equal(cc, "be")):
                    return (xav_a64_st_prove_hp(st, r), st)
                else:
                    return (st, st)
            elif (al_eq(op1, sym("cmp-r")) and
                (nth(1, ins1) < 31) and
                (not al_num_eq((al_at(st, 18) & xav_bit(nth(1, ins1))), 0)) and
                (nth(2, ins1) in al_at(st, 14)) and
                al_num_eq((al_at(st, 14)).get(nth(2, ins1)), 63392)):
                r = nth(1, ins1)
                if (al_equal(cc, "cs") or al_equal(cc, "hs") or al_equal(cc, "ae")):
                    return (st, xav_a64_st_promote_crec(st, r))
                elif (al_equal(cc, "cc") or al_equal(cc, "lo") or al_equal(cc, "b")):
                    return (xav_a64_st_promote_crec(st, r), st)
                else:
                    return (st, st)
            else:
                return (st, st)
    else:
        return (st, st)

# Match a jump-table dispatch ending at `(br dst)` (`adr-lbl base xjtbl_*` -> `ldr-rx dst base idx 1` -> `br dst`),
# returning `(values t jtbl-lbl idx-reg)` or `(values nil nil -1)`.
# local
def xav_a64_match_jtbl_br(imap: list[Any], s: int, i0: int, dst: int) -> tuple[bool, str, int]:
    if (i0 < al_wrap((s + 2))):
        return (None, "", -1)
    else:
        ld = al_at(imap, al_wrap((i0 - 1)))
        ad = al_at(imap, al_wrap((i0 - 2)))
        if (al_eq(head(ld), sym("ldr-rx")) and
            al_num_eq(nth(1, ld), dst) and
            al_num_eq(nth(4, ld), 1) and
            (nth(3, ld) < 31) and
            (not al_num_eq(nth(2, ld), nth(3, ld))) and
            al_eq(head(ad), sym("adr-lbl")) and
            al_num_eq(nth(1, ad), nth(2, ld)) and
            stringp(nth(2, ad)) and
            al_truthy(xav_str_starts_with_p(nth(2, ad), "xjtbl_"))):
            return (True, nth(2, ad), nth(3, ld))
        else:
            return (None, "", -1)

# Return true when the final 5 instructions `[e-5, e)` of a block form the exact atomic `h.catch-ret`
# unwind tail: `ldr-x 29 9 8; ldr-x 16 9 16; mov-rr 31 16; ldr-x 16 9 24; br 16`.
# local
def xav_a64_match_catch_unwind_p(imap: list[Any], s: int, e: int) -> bool:
    return (
        al_bool((al_wrap((e - s)) >= 5)) and
        (
            al_equal(al_at(imap, al_wrap((e - 5))), [sym("ldr-x"), 29, 9, 8]) and
            (
                al_equal(al_at(imap, al_wrap((e - 4))), [sym("ldr-x"), 16, 9, 16]) and
                (
                    al_equal(al_at(imap, al_wrap((e - 3))), [sym("mov-rr"), 31, 16]) and
                    (
                        al_equal(al_at(imap, al_wrap((e - 2))), [sym("ldr-x"), 16, 9, 24]) and
                        al_equal(al_at(imap, al_wrap((e - 1))), [sym("br"), 16])
                    )
                )
            )
        )
    )

# Resolve every slot target in a jump-table manifest to its local block index, rejecting any non-local/undefined slot.
# local
def xav_a64_jtbl_targets(slots: list[Any], l2b: XaiStrIntMap, st: list[Any], tlbl: str, fn_name: str, idx: int, acc: list[Any]) -> tuple[bool, list[Any], str]:
    if (slots is None):
        return (True, acc, "")
    else:
        t0 = head(slots)
        tk = xav_lbl_key(t0)
        if (not (tk in l2b)):
            return (None, None, (fn_name + "@" + str(idx) + ": jump-table " + tlbl + " target " + str(t0) + " is not a local label"))
        else:
            return xav_a64_jtbl_targets(tail(slots), l2b, st, tlbl, fn_name, idx, cons(cons(l2b.get(tk), st), acc))

# Step all non-terminator instructions in block `[s, end-nonterm)`, returning `(values ok st err)`.
# local
def xav_a64_step_blk_body(imap: list[Any], i: int, lim: int, st: list[Any], fn_entries: XaiStrSet, local_lbls: XaiStrSet, strict_p: bool, fn_name: str) -> tuple[bool, list[Any], str]:
    if (i >= lim):
        return (True, st, "")
    else:
        ins = al_at(imap, i)
        next_brk = (
            al_bool((al_wrap((i + 1)) < al_len(imap))) and
            al_equal(al_at(imap, al_wrap((i + 1))), [sym("brk"), 0])
        )
        ok, nst, err = xav_a64_step_inst(ins, st, fn_entries, local_lbls, strict_p, fn_name, i, next_brk)
        if (not al_truthy(ok)):
            return (None, st, err)
        else:
            return xav_a64_step_blk_body(imap, al_wrap((i + 1)), lim, nst, fn_entries, local_lbls, strict_p, fn_name)

# Validate a block terminator and return its outgoing `(dst-blk . dst-st)` edge list.
# local
def xav_a64_step_term(imap: list[Any], b: int, nb: int, s: int, e: int, st: list[Any], l2b: XaiStrIntMap, jtbl_m: dict[str, list[Any]], fn_entries: XaiStrSet, strict_p: bool, fn_name: str) -> tuple[bool, list[Any], str]:
    i0 = al_wrap((e - 1))
    ins0 = al_at(imap, i0)
    op0 = head(ins0)
    __xar_case_k = op0
    if al_equal(__xar_case_k, sym("ret")):
        ee = xav_a64_check_exit(st, fn_name, i0, "ret")
        if al_equal(ee, ""):
            return (True, None, "")
        else:
            return (None, None, ee)
    elif al_equal(__xar_case_k, sym("brk")):
        return (True, None, "")
    elif al_equal(__xar_case_k, sym("b")):
        tgt = nth(1, ins0)
        tk = xav_lbl_key(tgt)
        if (tk in l2b):
            return (True, [cons(l2b.get(tk), st)], "")
        elif al_truthy(xav_a64_local_lbl_p(tgt)):
            return (None, None, (fn_name + "@" + str(i0) + ": branch to undefined local label: " + str(tgt)))
        else:
            pe = xav_a64_target_policy_err(tgt, fn_entries, strict_p, fn_name, i0)
            if (not al_equal(pe, "")):
                return (None, None, pe)
            elif al_truthy(xav_a64_trap_lbl_p(tgt)):
                return (True, None, "")
            else:
                ee = xav_a64_check_exit(st, fn_name, i0, ("tail branch to " + str(tgt)))
                if al_equal(ee, ""):
                    return (True, None, "")
                else:
                    return (None, None, ee)
    elif al_equal(__xar_case_k, sym("bcond")) or al_equal(__xar_case_k, sym("cbz")) or al_equal(__xar_case_k, sym("cbnz")) or al_equal(__xar_case_k, sym("tbz")) or al_equal(__xar_case_k, sym("tbnz")):
        if (al_wrap((b + 1)) >= nb):
            return (None, None, (fn_name + "@" + str(i0) + ": conditional branch falls off end of function"))
        else:
            tgt = (nth(3, ins0) if (al_eq(op0, sym("tbz")) or al_eq(op0, sym("tbnz"))) else nth(2, ins0))
            tk = xav_lbl_key(tgt)
            st_t, st_f = xav_a64_refine_branch(imap, s, e, st)
            if (tk in l2b):
                return (True, [cons(l2b.get(tk), st_t), cons(al_wrap((b + 1)), st_f)], "")
            elif al_truthy(xav_a64_local_lbl_p(tgt)):
                return (None, None, (fn_name + "@" + str(i0) + ": conditional branch to undefined local label: " + str(tgt)))
            else:
                pe = xav_a64_target_policy_err(tgt, fn_entries, strict_p, fn_name, i0)
                if (not al_equal(pe, "")):
                    return (None, None, pe)
                elif al_truthy(xav_a64_trap_lbl_p(tgt)):
                    return (True, [cons(al_wrap((b + 1)), st_f)], "")
                else:
                    ee = xav_a64_check_exit(st_t, fn_name, i0, ("conditional tail branch to " + str(tgt)))
                    if al_equal(ee, ""):
                        return (True, [cons(al_wrap((b + 1)), st_f)], "")
                    else:
                        return (None, None, ee)
    elif al_equal(__xar_case_k, sym("br")):
        r = nth(1, ins0)
        is_jt, tlbl, ireg = xav_a64_match_jtbl_br(imap, s, i0, r)
        if al_truthy(is_jt):
            slots = al_map_get_or(jtbl_m, tlbl, None)
            if (not pairp(slots)):
                return (None, None, (fn_name + "@" + str(i0) + ": missing jump-table metadata for " + str(tlbl)))
            else:
                span = xav_list_len(slots)
                ubnds = al_at(st, 6)
                um = al_at(st, 7)
                if al_num_eq((um & xav_bit(ireg)), 0):
                    return (None, None, (fn_name + "@" + str(i0) + ": jump-table " + str(tlbl) + " index x" + str(ireg) + " not proven in [0, " + str(span) + ")"))
                elif (ubnds.get(ireg) > span):
                    return (None, None, (fn_name + "@" + str(i0) + ": jump-table " + str(tlbl) + " index x" + str(ireg) + " bound " + str(ubnds.get(ireg)) + " exceeds table span " + str(span)))
                else:
                    return xav_a64_jtbl_targets(slots, l2b, st, tlbl, fn_name, i0, None)
        elif (not al_num_eq((al_at(st, 12) & xav_bit(r)), 0)):
            ee = xav_a64_check_exit(st, fn_name, i0, "closure tail br")
            if al_equal(ee, ""):
                return (True, None, "")
            else:
                return (None, None, ee)
        else:
            return (None, None, (fn_name + "@" + str(i0) + ": unvalidated indirect branch br x" + str(r)))
    else:
        if (al_wrap((b + 1)) >= nb):
            return (None, None, (fn_name + "@" + str(i0) + ": control falls off end of function"))
        else:
            return (True, [cons(al_wrap((b + 1)), st)], "")

# Push outgoing CFG edges into the worklist, merging states at already-visited blocks.
# local
def xav_a64_push_edges(edges: list[Any], in_map: dict[int, list[Any]], wl: list[Any], fn_name: str) -> tuple[bool, dict[int, list[Any]], list[Any], str]:
    if (edges is None):
        return (True, in_map, wl, "")
    else:
        ed = head(edges)
        dst = head(ed)
        nst = tail(ed)
        if (not (dst in in_map)):
            return xav_a64_push_edges(tail(edges), map_put(in_map, dst, nst), cons(dst, wl), fn_name)
        else:
            old = in_map.get(dst)
            okm, mst, em = xav_a64_st_merge(old, nst, fn_name, dst)
            if (not al_truthy(okm)):
                return (None, in_map, None, em)
            elif al_truthy(xav_a64_st_eq_p(old, mst)):
                return xav_a64_push_edges(tail(edges), in_map, wl, fn_name)
            else:
                return xav_a64_push_edges(tail(edges), map_put(in_map, dst, mst), cons(dst, wl), fn_name)

# Run worklist fixpoint dataflow verification over all reachable AArch64 basic blocks.
# local
def xav_a64_wl_loop(wl: list[Any], in_map: dict[int, list[Any]], bmap: list[Any], imap: list[Any], l2b: XaiStrIntMap, llbls: XaiStrSet, jtbl_m: dict[str, list[Any]], fn_entries: XaiStrSet, strict_p: bool, fn_name: str, steps: int, max_steps: int) -> tuple[bool, str]:
    if (wl is None):
        return (True, "OK")
    elif (steps > max_steps):
        return (None, (fn_name + ": AArch64 CFG dataflow exceeded step budget"))
    else:
        b = head(wl)
        nb = al_len(bmap)
        rng = al_at(bmap, b)
        s = head(rng)
        e = tail(rng)
        st0 = in_map.get(b)
        is_catch_tail = xav_a64_match_catch_unwind_p(imap, s, e)
        last_op = head(al_at(imap, al_wrap((e - 1))))
        body_end = (al_wrap((e - 5)) if al_truthy(is_catch_tail) else (al_wrap((e - 1)) if al_truthy(xav_a64_term_op_p(last_op)) else e))
        okb, st1, eb = xav_a64_step_blk_body(imap, s, body_end, st0, fn_entries, llbls, strict_p, fn_name)
        if (not al_truthy(okb)):
            return (None, eb)
        elif al_truthy(is_catch_tail):
            if ((not al_num_eq((al_at(st1, 20) & 2), 0)) and (not al_num_eq((al_at(st1, 17) & xav_bit(9)), 0))):
                return xav_a64_wl_loop(tail(wl), in_map, bmap, imap, l2b, llbls, jtbl_m, fn_entries, strict_p, fn_name, al_wrap((steps + 1)), max_steps)
            else:
                return (None, (fn_name + "@" + str(al_wrap((e - 5))) + ": catch unwind tail without verified non-null catch-top in x9"))
        else:
            okt, edges, et = xav_a64_step_term(imap, b, nb, s, e, st1, l2b, jtbl_m, fn_entries, strict_p, fn_name)
            if (not al_truthy(okt)):
                return (None, et)
            else:
                okp, nim, nwl, ep = xav_a64_push_edges(edges, in_map, tail(wl), fn_name)
                if (not al_truthy(okp)):
                    return (None, ep)
                else:
                    return xav_a64_wl_loop(nwl, nim, bmap, imap, l2b, llbls, jtbl_m, fn_entries, strict_p, fn_name, al_wrap((steps + 1)), max_steps)

# Build a map `xjtbl-lbl -> ordered slot target list` from a function's 6th-element jump-table manifest.
# local
def xav_a64_build_jtbl_map(jtbls, acc: dict[str, list[Any]]) -> dict[str, list[Any]]:
    if (not pairp(jtbls)):
        return acc
    else:
        jt = head(jtbls)
        if (pairp(jt) and stringp(head(jt))):
            return xav_a64_build_jtbl_map(tail(jtbls), map_put(acc, head(jt), tail(jt)))
        else:
            return xav_a64_build_jtbl_map(tail(jtbls), acc)

# Collect all declared function entry labels from an AArch64 MIR function list.
# local
def xav_a64_collect_entries(fents, m: XaiStrSet) -> XaiStrSet:
    if (not pairp(fents)):
        return m
    else:
        fe = head(fents)
        if (pairp(fe) and stringp(head(fe))):
            return xav_a64_collect_entries(tail(fents), map_put(m, head(fe), True))
        else:
            return xav_a64_collect_entries(tail(fents), m)

# Check for duplicate function entry labels in an AArch64 MIR dump.
# local
def xav_a64_dup_entry_err(fents, seen: XaiStrSet) -> str | None:
    if (not pairp(fents)):
        return None
    else:
        fe = head(fents)
        if (not (pairp(fe) and stringp(head(fe)))):
            return "malformed AArch64 MIR function entry"
        elif (head(fe) in seen):
            return ("duplicate AArch64 MIR function label: " + head(fe))
        else:
            return xav_a64_dup_entry_err(tail(fents), map_put(seen, head(fe), True))

# Verify one AArch64 MIR function entry `(fn-lbl n-gc tot-bytes noguard insts [jtbls])`.
def xav_a64_verify_fn(fent: list[Any], fn_entries: XaiStrSet, strict_p: bool) -> tuple[bool, str, int]:
    flen = xav_list_len(fent)
    if (not ((al_num_eq(flen, 5) or al_num_eq(flen, 6)) and
        stringp(nth(0, fent)) and
        al_truthy(fixnump(nth(1, fent))) and
        al_truthy(fixnump(nth(2, fent))) and
        pairp(nth(4, fent)))):
        return (None, "malformed AArch64 MIR function entry shape", 0)
    else:
        fn_name = nth(0, fent)
        insts = nth(4, fent)
        jtbls = (nth(5, fent) if al_num_eq(flen, 6) else None)
        n = xav_list_len(insts)
        if (n <= 0):
            return (None, (fn_name + ": empty or dotted AArch64 instruction list"), 0)
        else:
            imap = vec(*insts)
            i0 = al_at(imap, 0)
            has_align = (pairp(i0) and (al_eq(head(i0), sym("align32")) and al_bool((n > 1))))
            entry_ins = (al_at(imap, 1) if al_truthy(has_align) else i0)
            if (not (pairp(entry_ins) and
                al_eq(head(entry_ins), sym("lbl")) and
                al_equal(nth(1, entry_ins), fn_name))):
                return (None, (fn_name + ": AArch64 function must start with (lbl \"" + fn_name + "\")"), 0)
            else:
                pe = xav_a64_precheck_loop(imap, 0, n, None, fn_name)
                if (not al_equal(pe, "")):
                    return (None, pe, 0)
                else:
                    ix = xav_a64_index_loop(insts, 0, 0, 0, None, None, {}, {})
                    bmap = vec(*(nth(0, ix)))
                    l2b = nth(1, ix)
                    llbls = nth(2, ix)
                    nb = al_len(bmap)
                    jtbl_m = xav_a64_build_jtbl_map(jtbls, {})
                    in_map = map_put({}, 0, xav_a64_entry_st())
                    ok, msg = xav_a64_wl_loop([0], in_map, bmap, imap, l2b, llbls, jtbl_m, fn_entries, strict_p, fn_name, 0, al_wrap((256 + al_wrap((nb * 32)))))
                    return (ok, msg, n)

# Verify all AArch64 MIR functions in a dump sequentially, totaling verified instruction count.
# local
def xav_a64_verify_fns_loop(fents, fn_entries: XaiStrSet, strict_p: bool, nf: int, ni: int) -> tuple[bool, str, int, int]:
    if (fents is None):
        return (True, "OK", nf, ni)
    else:
        ok, msg, cnt = xav_a64_verify_fn(head(fents), fn_entries, strict_p)
        if (not al_truthy(ok)):
            return (None, msg, nf, ni)
        else:
            return xav_a64_verify_fns_loop(tail(fents), fn_entries, strict_p, al_wrap((nf + 1)), al_wrap((ni + cnt)))

# Verify a `(xa-air-a64-mir-dump <mode> <air-h> <air-l> <mir-fns>)` S-expression form.
def xav_a64_verify_form_rt(form, rt_tbls: list[Any]) -> tuple[bool, str, int, int, int]:
    if (not (pairp(form) and
        al_num_eq(xav_list_len(form), 5) and
        al_equal(xav_air_id(head(form)), "xa-air-a64-mir-dump") and
        stringp(nth(1, form)))):
        return (None, "malformed xa-air-a64-mir-dump root form", 0, 0, 0)
    elif ((nth(2, form) is None) and (nth(3, form) is None) and (nth(4, form) is None)):
        return (None, "empty xa-air-a64-mir-dump (no AIR or AArch64 MIR input)", 0, 0, 0)
    else:
        mode = nth(1, form)
        hmod = nth(2, form)
        lmod = nth(3, form)
        mir_fns = nth(4, form)
        strict_p = xav_rt_strict_unpriv_p(rt_tbls)
        ok_h, msg_h, nf_h = (
    (True, "OK", 0)
    if (hmod is None)
    else xav_air_verify_mod_opts(hmod, al_bool((mir_fns is None)))
)
        if (ok_h is None):
            return (None, ("[" + mode + " AIR-H] " + msg_h), 0, 0, 0)
        else:
            ok_l, msg_l, nf_l = (
    (True, "OK", 0)
    if (lmod is None)
    else xav_air_verify_mod_opts(lmod, al_bool((mir_fns is None)))
)
            if (ok_l is None):
                return (None, ("[" + mode + " AIR-L] " + msg_l), nf_h, 0, 0)
            elif ((not (mir_fns is None)) and (xav_list_len(mir_fns) < 0)):
                return (None, ("[" + mode + " A64-MIR] malformed mir-fns list"), al_wrap((nf_h + nf_l)), 0, 0)
            elif (mir_fns is None):
                return (True, "OK", al_wrap((nf_h + nf_l)), 0, 0)
            else:
                dup = xav_a64_dup_entry_err(mir_fns, {})
                if (not (dup is None)):
                    return (None, ("[" + mode + " A64-MIR] " + dup), al_wrap((nf_h + nf_l)), 0, 0)
                else:
                    entries = xav_a64_collect_entries(mir_fns, {})
                    ok_m, msg_m, mf, mi = xav_a64_verify_fns_loop(mir_fns, entries, strict_p, 0, 0)
                    if (not al_truthy(ok_m)):
                        return (None, ("[" + mode + " A64-MIR] " + msg_m), al_wrap((nf_h + nf_l)), mf, mi)
                    else:
                        return (True, "OK", al_wrap((nf_h + nf_l)), mf, mi)

# Verify a parsed dump file containing either an AArch64 MIR dump or a standard AIR/x86-64 MIR dump.
# !caps: (!fs-ro !try)
def xav_a64_verify_air_file_rt(air_path: str, rt_tbls: list[Any]) -> tuple[bool, str, int, int, int]:
    if (not al_truthy(xav_file_exists_p(air_path))):
        return (None, ("AIR file not found: " + air_path), 0, 0, 0)
    else:
        rf = xa_try((lambda : read_file(air_path)))
        if (not (vecp(rf) and al_eq(al_at(rf, 0), sym("ok")))):
            return (None, ("AIR read error in " + air_path + ": " + str(al_at(rf, 1))), 0, 0, 0)
        else:
            pr = xa_try((lambda : parse_lisp(al_at(rf, 1))))
            if (not (vecp(pr) and al_eq(al_at(pr, 0), sym("ok")))):
                return (None, ("AIR parse error in " + air_path + ": " + str(al_at(pr, 1))), 0, 0, 0)
            else:
                forms = al_at(pr, 1)
                if (forms is None):
                    return (None, ("empty AIR file: " + air_path), 0, 0, 0)
                elif (not (tail(forms) is None)):
                    return (None, ("unexpected top-level forms after the AIR dump in " + air_path), 0, 0, 0)
                elif (pairp(head(forms)) and al_equal(xav_air_id(head(head(forms))), "xa-air-a64-mir-dump")):
                    return xav_a64_verify_form_rt(head(forms), rt_tbls)
                else:
                    return xav_verify_air_forms_rt(forms, rt_tbls, air_path)

# Dump and verify a `.aln` source file through AArch64 MIR at `-O1` or `-O2`.
# !caps: (!fs-ro !exec !try)
def xav_a64_verify_lisp_rt(comp: str, lisp_path: str, td: str, tag: str, o2: bool, rt_tbls: list[Any]) -> tuple[bool, str, int, int, int]:
    ap = xav_path_join(td, (tag + ".a64dump"))
    fn_name = ("xa-dump-air-a64-mir-o2-to" if al_truthy(o2) else "xa-dump-air-a64-mir-to")
    ok_d, msg_d = xav_run_cmd(
    [comp, "--call", fn_name, "--aln-file-arg", lisp_path, "--arg", ap],
    ("dump-a64 " + tag)
)
    if (ok_d is None):
        return (None, msg_d, 0, 0, 0)
    else:
        return xav_a64_verify_air_file_rt(ap, rt_tbls)

# Dump and verify a Typed Alien-S `.aln` module file through AArch64 MIR.
# !caps: (!fs-ro !exec !try)
def xav_a64_verify_s_lisp_rt(comp: str, s_path: str, td: str, tag: str, rt_tbls: list[Any]) -> tuple[bool, str, int, int, int]:
    ap = xav_path_join(td, (tag + ".a64sdump"))
    ok_d, msg_d = xav_run_cmd(
    [comp, "--call", "xa-dump-air-a64-s-mir-to", "--aln-file-arg", s_path, "--arg", ap],
    ("dump-a64-s " + tag)
)
    if (ok_d is None):
        return (None, msg_d, 0, 0, 0)
    else:
        return xav_a64_verify_air_file_rt(ap, rt_tbls)

# CLI `--arch aarch64 --file <aln>` mode: verify AArch64 MIR at both `-O1` and `-O2`.
# !caps: (!io !fs-ro !exec !try)
def xav_a64_run_file_mode(cfg: XaiCfgMap, td: str, t0) -> int:
    comp = cfg.get("compiler")
    lp = cfg.get("file")
    if (not al_truthy(xav_file_exists_p(lp))):
        return xav_finish(td, t0, None, ("source file not found: " + lp))
    else:
        rt_tbls = xav_make_rt_tables_opts(cfg.get("strict-unpriv"))
        ok1, m1, af1, mf1, mi1 = xav_a64_verify_lisp_rt(comp, lp, td, "file_a64_o1", None, rt_tbls)
        if (ok1 is None):
            return xav_finish(td, t0, None, (lp + " (AArch64 -O1): " + m1))
        else:
            ok2, m2, af2, mf2, mi2 = xav_a64_verify_lisp_rt(comp, lp, td, "file_a64_o2", True, rt_tbls)
            if (ok2 is None):
                return xav_finish(td, t0, None, (lp + " (AArch64 -O2): " + m2))
            else:
                return xav_finish(
                    td,
                    t0,
                    True,
                    ("file=" + lp + " a64-o1(air_fns=" + str(af1) + ",mir_fns=" + str(mf1) + ",mir_insts=" + str(mi1) + ")" + " a64-o2(air_fns=" + str(af2) + ",mir_fns=" + str(mf2) + ",mir_insts=" + str(mi2) + ")")
                )

