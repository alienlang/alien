# [Alien pure view (python) | 163 fns, 0 structs | 0 effectful]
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Map a known fixed call arity `k` (0..5) to the SysV GPR argument mask plus `r10`, `rsp`, `rbp`, `r12`, `r13`.
def xa_be_x64_lv_arity_use_mask(k):
    __xar_case_k = k
    if al_equal(__xar_case_k, 0):
        return 13360
    elif al_equal(__xar_case_k, 1):
        return 13488
    elif al_equal(__xar_case_k, 2):
        return 13552
    elif al_equal(__xar_case_k, 3):
        return 13556
    elif al_equal(__xar_case_k, 4):
        return 13558
    elif al_equal(__xar_case_k, 5):
        return 13814
    else:
        return 14326

# Return the exact conservative GPR use mask read by a direct call to `tgt` (using `call-arity-m` and known RT ABIs).
def xa_be_x64_lv_call_use_mask(tgt, call_arity_m):
    arity = (None if (call_arity_m is None) else call_arity_m.get(tgt))
    if (al_equal(tgt, "rt_tail_guard_chk") or al_equal(tgt, "rt_tail_guard")):
        return 65535
    elif (not (arity is None)):
        return xa_be_x64_lv_arity_use_mask(arity)
    elif (stringp(tgt) and (al_len(tgt) >= 4) and al_truthy(string_eq_at(tgt, 0, "rt_"))):
        if (al_equal(tgt, "rt_prim_oob") or
            al_equal(tgt, "rt_prim_oob_val") or
            al_equal(tgt, "rt_gc_oom") or
            al_equal(tgt, "rt_sandbox_fuel_err") or
            al_equal(tgt, "rt_sb_stack_err") or
            al_equal(tgt, "rt_err_catch_depth")):
            return 13360
        elif al_equal(tgt, "rt_fatal_str"):
            return 13488
        elif al_truthy(xa_be_x64_rt_variadic_p(tgt)):
            return 13552
        elif (al_equal(tgt, "rt_err_type") or
            al_equal(tgt, "rt_err_pair") or
            al_equal(tgt, "rt_err_not_num") or
            al_equal(tgt, "rt_err_i64_val") or
            al_equal(tgt, "rt_err_arity") or
            al_equal(tgt, "rt_err_i64raw_ovf") or
            al_equal(tgt, "rt_err_not_str") or
            al_equal(tgt, "rt_err_not_vec") or
            al_equal(tgt, "rt_err_not_map") or
            al_equal(tgt, "rt_err_not_slice") or
            al_equal(tgt, "rt_err_notfn") or
            al_equal(tgt, "rt_err_expects")):
            return 13552
        else:
            rk = xa_be_x64_rt_fixed_arity_1(tgt)
            if (rk >= 0):
                return xa_be_x64_lv_arity_use_mask(rk)
            else:
                return 14326
    elif (stringp(tgt) and (al_len(tgt) >= 4) and al_truthy(string_eq_at(tgt, 0, "xfn_"))):
        return 14326
    else:
        return 14327

# A lane of -1 was never written. Some cold-call root checks distinguish an absent lane from an explicit zero.
def xa_be_x64_lv_get(live_in, bid):
    v = al_vec_ref(live_in, bid)
    if (v < 0):
        return None
    else:
        return v

# Compute the 17-bit liveness mask (bits 0..15 = GPRs, bit 16 = RFLAGS) immediately BEFORE `ins` given `live` after.
# Conservatively over-approximates reads and under-approximates defs for every x86-64 IR opcode 0..176. A call also
# reads the GC root registers rbx/r14/r15 (49160): a callee saves them into GC-scanned slots, so the nil scrub of a
# dead arena pointer before `rt_arena_exit` (xa-be-x64-emit-arena-exit) must never be deleted as a dead def.
def xa_be_x64_lv_step(ins, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 186):
        return live
    elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
        tgt = nth(2, ins)
        tbid = lbl_to_bid.get(tgt)
        t_raw = (None if (tbid is None) else xa_be_x64_lv_get(live_in_m, tbid))
        t_in = ((0 if (t_raw is None) else t_raw) if (not (tbid is None)) else (13360 if al_equal(tgt, "rt_sb_stack_err") else 65535))
        return (live | (65536 | t_in))
    elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
        tgt = head(tail(ins))
        tbid = lbl_to_bid.get(tgt)
        if (not (tbid is None)):
            tr = xa_be_x64_lv_get(live_in_m, tbid)
            if (tr is None):
                return 0
            else:
                return tr
        else:
            return ((ret_mask & 49160) | xa_be_x64_lv_call_use_mask(tgt, call_arity_m))
    elif al_equal(__xar_case_k, 21):
        return ret_mask
    elif al_equal(__xar_case_k, 60):
        return 65535
    elif al_equal(__xar_case_k, 9):
        tgt = head(tail(ins))
        if al_equal(tgt, "rt_tail_guard_chk"):
            return 65535
        else:
            return ((live & 61496) | (49160 | xa_be_x64_lv_call_use_mask(tgt, call_arity_m)))
    elif al_equal(__xar_case_k, 59):
        return ((live & 61496) | (63486 | al_wrap((1 << (head(tail(ins)) & 63)))))
    elif al_equal(__xar_case_k, 1):
        return ((live & (131071 ^ al_wrap((1 << (head(tail(ins)) & 63))))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        return ((live & (131071 ^ al_wrap((1 << (head(tail(ins)) & 63))))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144):
        return (live | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 132):
        return (live & (131071 ^ al_wrap((1 << (head(tail(ins)) & 63)))))
    elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13):
        return ((live & 65535) | al_wrap((1 << (head(tail(ins)) & 63))))
    elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
        db = al_wrap((1 << (head(tail(ins)) & 63)))
        if al_truthy(xa_peep_nop_p(ins)):
            return (live | db)
        else:
            return ((live & 65535) | db)
    elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
        return (live | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 18):
        return (live | (16 | al_wrap((1 << (head(tail(ins)) & 63)))))
    elif al_equal(__xar_case_k, 19):
        return ((live & (131071 ^ al_wrap((1 << (head(tail(ins)) & 63))))) | 16)
    elif al_equal(__xar_case_k, 20):
        return (live | 16)
    elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
        return ((live & 65535) | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63)))))
    elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26):
        return ((live & 65535) | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63)))))
    elif al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 163):
        d = head(tail(ins))
        s = nth(2, ins)
        if al_num_eq(d, s):
            return (live & (131071 ^ (65536 | al_wrap((1 << (d & 63))))))
        else:
            return ((live & 65535) | (al_wrap((1 << (d & 63))) | al_wrap((1 << (s & 63)))))
    elif al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
        return (live | (65536 | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))))
    elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 141):
        return (live | al_wrap((1 << (head(tail(ins)) & 63))))
    elif al_equal(__xar_case_k, 37):
        return (live | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63)))))
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        return ((live & (131071 ^ al_wrap((1 << (head(tail(ins)) & 63))))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 248):
        return (live | (al_wrap((1 << (head(tail(ins)) & 63))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))))
    elif al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 210):
        return (live | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 211):
        return (live | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63)))))
    elif al_equal(__xar_case_k, 52):
        return ((live & (131071 ^ 4)) | 1)
    elif al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55):
        return (live | 194)
    elif al_equal(__xar_case_k, 243) or al_equal(__xar_case_k, 244):
        return (live | 131)
    elif al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 139):
        return ((live & (131071 ^ al_wrap((1 << (head(tail(ins)) & 63))))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67):
        return (live | (2 | al_wrap((1 << (head(tail(ins)) & 63)))))
    elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64):
        return ((live & (131071 ^ 5)) | (1 | al_wrap((1 << (head(tail(ins)) & 63)))))
    elif al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 238):
        return (live | (5 | al_wrap((1 << (head(tail(ins)) & 63)))))
    elif al_equal(__xar_case_k, 68):
        return (live & (131071 ^ 5))
    elif al_equal(__xar_case_k, 69):
        return ((live & (131071 ^ (65536 | al_wrap((1 << (head(tail(ins)) & 63)))))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73):
        return (live | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 74):
        return ((live & 65535) | (1 | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))))
    elif al_equal(__xar_case_k, 76):
        return (live | (65536 | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))))
    elif al_equal(__xar_case_k, 140):
        return (live | (65536 | al_wrap((1 << (nth(2, ins) & 63)))))
    elif al_equal(__xar_case_k, 142):
        return (live | al_wrap((1 << (head(tail(ins)) & 63))))
    elif al_equal(__xar_case_k, 145):
        return ((live & (131071 ^ al_wrap((1 << (nth(2, ins) & 63))))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 150):
        return live
    elif al_equal(__xar_case_k, 91):
        return (live & 65535)
    elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 171):
        return (live | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        return (live | al_wrap((1 << (head(tail(ins)) & 63))))
    elif al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 179) or al_equal(__xar_case_k, 180) or al_equal(__xar_case_k, 181) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 192) or al_equal(__xar_case_k, 193) or al_equal(__xar_case_k, 194) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 198) or al_equal(__xar_case_k, 199) or al_equal(__xar_case_k, 200) or al_equal(__xar_case_k, 201) or al_equal(__xar_case_k, 202) or al_equal(__xar_case_k, 203) or al_equal(__xar_case_k, 204) or al_equal(__xar_case_k, 205) or al_equal(__xar_case_k, 206) or al_equal(__xar_case_k, 208) or al_equal(__xar_case_k, 209) or al_equal(__xar_case_k, 212) or al_equal(__xar_case_k, 213) or al_equal(__xar_case_k, 214) or al_equal(__xar_case_k, 215) or al_equal(__xar_case_k, 216) or al_equal(__xar_case_k, 217) or al_equal(__xar_case_k, 218) or al_equal(__xar_case_k, 219) or al_equal(__xar_case_k, 220) or al_equal(__xar_case_k, 221) or al_equal(__xar_case_k, 222) or al_equal(__xar_case_k, 223) or al_equal(__xar_case_k, 224) or al_equal(__xar_case_k, 225) or al_equal(__xar_case_k, 226):
        return live
    else:
        return 131071

# Summarize reversed straight-line IR (calls read the GC roots just as in `lv-step`).
# Return packed `(use | kill << 17)`, or pair it with the unconsumed tail at the first conditional branch.
def xa_be_x64_lv_body_ud(rev_body, u, k, call_arity_m):
    if (rev_body is None):
        return (u | al_wrap((k << 17)))
    else:
        ins = head(rev_body)
        op = head(ins)
        rem = tail(rev_body)
        __xar_case_k = op
        if al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            return cons((u | al_wrap((k << 17))), rev_body)
        elif al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 186) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 179) or al_equal(__xar_case_k, 180) or al_equal(__xar_case_k, 181) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 192) or al_equal(__xar_case_k, 193) or al_equal(__xar_case_k, 194) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 198) or al_equal(__xar_case_k, 199) or al_equal(__xar_case_k, 200) or al_equal(__xar_case_k, 201) or al_equal(__xar_case_k, 202) or al_equal(__xar_case_k, 203) or al_equal(__xar_case_k, 204) or al_equal(__xar_case_k, 205) or al_equal(__xar_case_k, 206) or al_equal(__xar_case_k, 208) or al_equal(__xar_case_k, 209) or al_equal(__xar_case_k, 212) or al_equal(__xar_case_k, 213) or al_equal(__xar_case_k, 214) or al_equal(__xar_case_k, 215) or al_equal(__xar_case_k, 216) or al_equal(__xar_case_k, 217) or al_equal(__xar_case_k, 218) or al_equal(__xar_case_k, 219) or al_equal(__xar_case_k, 220) or al_equal(__xar_case_k, 221) or al_equal(__xar_case_k, 222) or al_equal(__xar_case_k, 223) or al_equal(__xar_case_k, 224) or al_equal(__xar_case_k, 225) or al_equal(__xar_case_k, 226):
            return xa_be_x64_lv_body_ud(rem, u, k, call_arity_m)
        elif al_equal(__xar_case_k, 9):
            tgt = head(tail(ins))
            if al_equal(tgt, "rt_tail_guard_chk"):
                return xa_be_x64_lv_body_ud(rem, 65535, (k | 65536), call_arity_m)
            else:
                return xa_be_x64_lv_body_ud(rem, ((u & 61496) | (49160 | xa_be_x64_lv_call_use_mask(tgt, call_arity_m))), (k | 69575), call_arity_m)
        elif al_equal(__xar_case_k, 59):
            return xa_be_x64_lv_body_ud(rem, ((u & 61496) | (63486 | al_wrap((1 << (head(tail(ins)) & 63))))), (k | 69575), call_arity_m)
        elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
            db = al_wrap((1 << (head(tail(ins)) & 63)))
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ db)) | al_wrap((1 << (nth(2, ins) & 63)))), (k | db), call_arity_m)
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73):
            return xa_be_x64_lv_body_ud(rem, (u | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 132):
            db = al_wrap((1 << (head(tail(ins)) & 63)))
            return xa_be_x64_lv_body_ud(rem, (u & (131071 ^ db)), (k | db), call_arity_m)
        elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13):
            return xa_be_x64_lv_body_ud(rem, ((u & 65535) | al_wrap((1 << (head(tail(ins)) & 63)))), (k | 65536), call_arity_m)
        elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33):
            db = al_wrap((1 << (head(tail(ins)) & 63)))
            if al_truthy(xa_peep_nop_p(ins)):
                return xa_be_x64_lv_body_ud(rem, (u | db), k, call_arity_m)
            else:
                return xa_be_x64_lv_body_ud(rem, ((u & 65535) | db), (k | 65536), call_arity_m)
        elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
            return xa_be_x64_lv_body_ud(rem, (u | al_wrap((1 << (nth(2, ins) & 63)))), k, call_arity_m)
        elif al_equal(__xar_case_k, 18):
            return xa_be_x64_lv_body_ud(rem, (u | (16 | al_wrap((1 << (head(tail(ins)) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 19):
            db = al_wrap((1 << (head(tail(ins)) & 63)))
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ db)) | 16), (k | db), call_arity_m)
        elif al_equal(__xar_case_k, 20):
            return xa_be_x64_lv_body_ud(rem, (u | 16), k, call_arity_m)
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 28):
            return xa_be_x64_lv_body_ud(rem, ((u & 65535) | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))), (k | 65536), call_arity_m)
        elif al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 163):
            d = head(tail(ins))
            s = nth(2, ins)
            if al_num_eq(d, s):
                db = (65536 | al_wrap((1 << (d & 63))))
                return xa_be_x64_lv_body_ud(rem, (u & (131071 ^ db)), (k | db), call_arity_m)
            else:
                return xa_be_x64_lv_body_ud(rem, ((u & 65535) | (al_wrap((1 << (d & 63))) | al_wrap((1 << (s & 63))))), (k | 65536), call_arity_m)
        elif al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30):
            return xa_be_x64_lv_body_ud(rem, (u | (65536 | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63)))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207):
            return xa_be_x64_lv_body_ud(rem, (u | al_wrap((1 << (head(tail(ins)) & 63)))), k, call_arity_m)
        elif al_equal(__xar_case_k, 141):
            d = head(tail(ins))
            if (pairp(rem) and al_num_eq(head(head(rem)), 140) and al_num_eq(nth(2, head(rem)), d)):
                db = al_wrap((1 << (d & 63)))
                return xa_be_x64_lv_body_ud(tail(rem), ((u & (131071 ^ db)) | 65536), (k | db), call_arity_m)
            else:
                return xa_be_x64_lv_body_ud(rem, (u | al_wrap((1 << (d & 63)))), k, call_arity_m)
        elif al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
            return xa_be_x64_lv_body_ud(rem, (u | al_wrap((1 << (head(tail(ins)) & 63)))), k, call_arity_m)
        elif al_equal(__xar_case_k, 37):
            return xa_be_x64_lv_body_ud(rem, (u | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
            db = al_wrap((1 << (head(tail(ins)) & 63)))
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ db)) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))), (k | db), call_arity_m)
        elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 248):
            return xa_be_x64_lv_body_ud(rem, (u | (al_wrap((1 << (head(tail(ins)) & 63))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 52):
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ 4)) | 1), (k | 4), call_arity_m)
        elif al_equal(__xar_case_k, 54) or al_equal(__xar_case_k, 55):
            return xa_be_x64_lv_body_ud(rem, (u | 194), k, call_arity_m)
        elif al_equal(__xar_case_k, 243) or al_equal(__xar_case_k, 244):
            return xa_be_x64_lv_body_ud(rem, (u | 131), k, call_arity_m)
        elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 67):
            return xa_be_x64_lv_body_ud(rem, (u | (2 | al_wrap((1 << (head(tail(ins)) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64):
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ 5)) | (1 | al_wrap((1 << (head(tail(ins)) & 63))))), (k | 5), call_arity_m)
        elif al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 238):
            return xa_be_x64_lv_body_ud(rem, (u | (5 | al_wrap((1 << (head(tail(ins)) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 68):
            return xa_be_x64_lv_body_ud(rem, (u & (131071 ^ 5)), (k | 5), call_arity_m)
        elif al_equal(__xar_case_k, 69):
            db = (65536 | al_wrap((1 << (head(tail(ins)) & 63))))
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ db)) | al_wrap((1 << (nth(2, ins) & 63)))), (k | db), call_arity_m)
        elif al_equal(__xar_case_k, 74):
            return xa_be_x64_lv_body_ud(rem, ((u & 65535) | (1 | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))), (k | 65536), call_arity_m)
        elif al_equal(__xar_case_k, 76):
            return xa_be_x64_lv_body_ud(rem, (u | (65536 | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 140):
            return xa_be_x64_lv_body_ud(rem, (u | (65536 | al_wrap((1 << (nth(2, ins) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 145):
            db = al_wrap((1 << (nth(2, ins) & 63)))
            return xa_be_x64_lv_body_ud(rem, ((u & (131071 ^ db)) | al_wrap((1 << (nth(3, ins) & 63)))), (k | db), call_arity_m)
        elif al_equal(__xar_case_k, 91):
            return xa_be_x64_lv_body_ud(rem, (u & 65535), (k | 65536), call_arity_m)
        elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 171):
            return xa_be_x64_lv_body_ud(rem, (u | al_wrap((1 << (nth(2, ins) & 63)))), k, call_arity_m)
        elif al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 210):
            return xa_be_x64_lv_body_ud(rem, (u | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))), k, call_arity_m)
        elif al_equal(__xar_case_k, 211):
            return xa_be_x64_lv_body_ud(rem, (u | (al_wrap((1 << (head(tail(ins)) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))), k, call_arity_m)
        else:
            return xa_be_x64_lv_body_ud(rem, 131071, k, call_arity_m)

# Split a flat x86-64 IR list into basic blocks at labels and unconditional terminators (keeping mid-block jccs
# inside their block to keep block counts small), dropping unreferenced local labels inline (preserving `cold-first`),
# tracking per-block `has-jcc-p` and whole-function `mv-ret-p` in a single pass.
# !unique: lbl_map: !map
def xa_be_x64_lv_split(xs, ref_m, cold_first, bid, cur_lbls, cur_rev, cur_jcc, mv_p, blks_acc, lbl_map: dict[Any, Any]):
    if (xs is None):
        b_final = (
            blks_acc
            if ((cur_lbls is None) and (cur_rev is None))
            else cons([bid, reverse(cur_lbls), cur_rev, None, cur_jcc], blks_acc)
        )
        return [reverse(b_final), lbl_map, mv_p]
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 0):
            lbl = nth(1, ins)
            if ((not (ref_m is None)) and
                al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) and
                (not (lbl in ref_m)) and
                (not al_equal(ins, cold_first))):
                return xa_be_x64_lv_split(tail(xs), ref_m, cold_first, bid, cur_lbls, cur_rev, cur_jcc, mv_p, blks_acc, lbl_map)
            elif (cur_rev is None):
                return xa_be_x64_lv_split(tail(xs), ref_m, cold_first, bid, cons(ins, cur_lbls), None, None, mv_p, blks_acc, map_put(lbl_map, lbl, bid))
            else:
                nbid = al_wrap((bid + 1))
                return xa_be_x64_lv_split(tail(xs), ref_m, cold_first, nbid, [ins], None, None, mv_p, cons([bid, reverse(cur_lbls), cur_rev, True, cur_jcc], blks_acc), map_put(lbl_map, lbl, nbid))
        elif (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 21) or al_num_eq(op, 60)):
            nbid = al_wrap((bid + 1))
            return xa_be_x64_lv_split(tail(xs), ref_m, cold_first, nbid, None, None, None, mv_p, cons([bid, reverse(cur_lbls), cons(ins, cur_rev), None, cur_jcc], blks_acc), lbl_map)
        elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
            return xa_be_x64_lv_split(tail(xs), ref_m, cold_first, bid, cur_lbls, cons(ins, cur_rev), True, mv_p, blks_acc, lbl_map)
        else:
            mv1 = (
                mv_p
                if al_truthy(mv_p)
                else (
                    (
                        al_bool(al_num_eq(op, 71)) and
                        (al_bool(al_num_eq(nth(1, ins), 216)) or al_bool(al_num_eq(nth(1, ins), 224)))
                    ) or
                    (al_bool(al_num_eq(op, 70)) and al_bool(al_num_eq(nth(2, ins), 224)))
                )
            )
            return xa_be_x64_lv_split(tail(xs), ref_m, cold_first, bid, cur_lbls, cons(ins, cur_rev), cur_jcc, mv1, blks_acc, lbl_map)

# Pre-resolve each mid-block conditional branch and summarize the straight-line segment after it.
# The segments are consumed backwards, in the same order as the original instruction transfers.
# local
def xa_be_x64_lv_jcc_segments(rev_body, lbl_to_bid, call_arity_m, acc):
    uk = xa_be_x64_lv_body_ud(rev_body, 0, 0, call_arity_m)
    if (not pairp(uk)):
        return cons(uk, reverse(acc))
    else:
        rest = tail(uk)
        tgt = nth(2, head(rest))
        bid = lbl_to_bid.get(tgt)
        edge = ((-13361 if al_equal(tgt, "rt_sb_stack_err") else -65536) if (bid is None) else bid)
        return xa_be_x64_lv_jcc_segments(tail(rest), lbl_to_bid, call_arity_m, cons(cons(head(uk), edge), acc))

# Prepare the terminal transfer and the ordered straight-line summaries of a block with internal branches.
# local
def xa_be_x64_lv_prep_jcc(rev_insts, lbl_to_bid, call_arity_m, ret_mask):
    ins = head(rev_insts)
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
        tgt = head(tail(ins))
        bid = lbl_to_bid.get(tgt)
        segs = xa_be_x64_lv_jcc_segments(tail(rev_insts), lbl_to_bid, call_arity_m, None)
        if (bid is None):
            return [head(segs), 3, ((ret_mask & 49160) | xa_be_x64_lv_call_use_mask(tgt, call_arity_m)), tail(segs)]
        else:
            return [head(segs), 2, bid, tail(segs)]
    elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60):
        segs = xa_be_x64_lv_jcc_segments(tail(rev_insts), lbl_to_bid, call_arity_m, None)
        return [head(segs), 3, (ret_mask if al_num_eq(op, 21) else 65535), tail(segs)]
    else:
        segs = xa_be_x64_lv_jcc_segments(rev_insts, lbl_to_bid, call_arity_m, None)
        return [head(segs), 0, 0, tail(segs)]

# Precompute body and terminal transfers once so the sweeps visit only blocks and conditional edges.
def xa_be_x64_lv_prep_blks(blks_list, lbl_to_bid, call_arity_m, ret_mask, acc):
    if (blks_list is None):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = head(blks_list)
        rev_insts = b[2]
        ft_p = b[3]
        has_jcc = b[4]
        if al_truthy(has_jcc):
            summary = xa_be_x64_lv_prep_jcc(rev_insts, lbl_to_bid, call_arity_m, ret_mask)
            uk = head(summary)
            return xa_be_x64_lv_prep_blks(tail(blks_list), lbl_to_bid, call_arity_m, ret_mask, cons([b[0], b[1], rev_insts, ft_p, (uk & 131071), (uk >> 17), 4, tail(summary)], acc))
        else:
            last_ins = (head(rev_insts) if pairp(rev_insts) else None)
            lop = (-1 if (last_ins is None) else head(last_ins))
            if (al_num_eq(lop, 7) or al_num_eq(lop, 8)):
                tgt = nth(1, last_ins)
                tbid = lbl_to_bid.get(tgt)
                uk = xa_be_x64_lv_body_ud(tail(rev_insts), 0, 0, call_arity_m)
                if (not (tbid is None)):
                    return xa_be_x64_lv_prep_blks(tail(blks_list), lbl_to_bid, call_arity_m, ret_mask, cons([b[0], b[1], rev_insts, None, (uk & 131071), (uk >> 17), 2, tbid], acc))
                else:
                    return xa_be_x64_lv_prep_blks(tail(blks_list), lbl_to_bid, call_arity_m, ret_mask, cons(
                        [
                            b[0],
                            b[1],
                            rev_insts,
                            None,
                            (uk & 131071),
                            (uk >> 17),
                            3,
                            ((ret_mask & 49160) | xa_be_x64_lv_call_use_mask(tgt, call_arity_m))
                        ],
                        acc
                    ))
            elif al_num_eq(lop, 21):
                uk = xa_be_x64_lv_body_ud(tail(rev_insts), 0, 0, call_arity_m)
                return xa_be_x64_lv_prep_blks(tail(blks_list), lbl_to_bid, call_arity_m, ret_mask, cons([b[0], b[1], rev_insts, None, (uk & 131071), (uk >> 17), 3, ret_mask], acc))
            elif al_num_eq(lop, 60):
                uk = xa_be_x64_lv_body_ud(tail(rev_insts), 0, 0, call_arity_m)
                return xa_be_x64_lv_prep_blks(tail(blks_list), lbl_to_bid, call_arity_m, ret_mask, cons([b[0], b[1], rev_insts, None, (uk & 131071), (uk >> 17), 3, 65535], acc))
            else:
                uk = xa_be_x64_lv_body_ud(rev_insts, 0, 0, call_arity_m)
                return xa_be_x64_lv_prep_blks(tail(blks_list), lbl_to_bid, call_arity_m, ret_mask, cons([b[0], b[1], rev_insts, ft_p, (uk & 131071), (uk >> 17), 0, 0], acc))

# Apply the precomputed straight-line transfer after the terminator or the last internal edge.
# local
def xa_be_x64_lv_block_in(blk, tail_in):
    return (blk[4] | (tail_in & (131071 ^ blk[5])))

# Apply each cached conditional edge, threading ownership back to the descending block sweep.
# local
# !unique: live_in: !i64-vec
def xa_be_x64_lv_sweep_jcc(blks, i, nb, live_in: list[int], iter, chg, segs, live):
    if (segs is None):
        old = al_vec_ref(live_in, i)
        new_in = xa_be_x64_lv_block_in(al_vec_ref(blks, i), live)
        if al_num_eq(new_in, (0 if (old < 0) else old)):
            return xa_be_x64_lv_sweep(blks, al_wrap((i - 1)), nb, live_in, iter, chg)
        else:
            return xa_be_x64_lv_sweep(blks, al_wrap((i - 1)), nb, i64_vec_set(live_in, i, new_in), iter, True)
    else:
        seg = head(segs)
        uk = head(seg)
        edge = tail(seg)
        edge_in = (al_wrap((-1 - edge)) if (edge < 0) else al_vec_ref(live_in, edge))
        v = ((uk & 131071) | (live & (131071 ^ (uk >> 17))))
        return xa_be_x64_lv_sweep_jcc(blks, i, nb, live_in, iter, chg, tail(segs), (65536 | (v | (0 if (edge_in < 0) else edge_in))))

# Sweep backwards using dense live-in masks. Keep the original update order and 24-sweep fail-closed bound.
# local
# !unique: live_in: !i64-vec
def xa_be_x64_lv_sweep(blks, i, nb, live_in: list[int], iter, chg):
    if (i < 0):
        if (not al_truthy(chg)):
            return live_in
        elif (iter >= 23):
            return None
        else:
            return xa_be_x64_lv_sweep(blks, al_wrap((nb - 1)), nb, live_in, al_wrap((iter + 1)), None)
    else:
        blk = al_vec_ref(blks, i)
        tk0 = blk[6]
        ta0 = blk[7]
        mixed_p = al_bool(al_num_eq(tk0, 4))
        tk = (head(ta0) if al_truthy(mixed_p) else tk0)
        ta = (nth(1, ta0) if al_truthy(mixed_p) else ta0)
        next = al_wrap((i + 1))
        raw = (lambda __xar_k: ((al_vec_ref(live_in, next) if (al_truthy(blk[3]) and (next < nb)) else 0) if al_equal(__xar_k, 0) else (al_vec_ref(live_in, ta) if al_equal(__xar_k, 2) else ta)))(tk)
        tail_in = (0 if (raw < 0) else raw)
        if al_truthy(mixed_p):
            return xa_be_x64_lv_sweep_jcc(blks, i, nb, live_in, iter, chg, nth(2, ta0), tail_in)
        else:
            old = al_vec_ref(live_in, i)
            new_in = xa_be_x64_lv_block_in(blk, tail_in)
            if al_num_eq(new_in, (0 if (old < 0) else old)):
                return xa_be_x64_lv_sweep(blks, al_wrap((i - 1)), nb, live_in, iter, chg)
            else:
                return xa_be_x64_lv_sweep(blks, al_wrap((i - 1)), nb, i64_vec_set(live_in, i, new_in), iter, True)

# Solve from an untouched live-in table; retain unwritten lanes for the cold-call root analysis.
def xa_be_x64_lv_solve(blks, nb):
    return xa_be_x64_lv_sweep(blks, al_wrap((nb - 1)), nb, ([-1] * nb), 0, None)

# Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination is dead
# (respecting stack-only loads for non-faulting safety and requiring flags dead for flag-setting ops).
def xa_be_x64_lv_dead_def_p(ins, live):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 148):
        d = nth(1, ins)
        return (
            al_bool((not al_num_eq(d, 4))) and
            (al_bool((not al_num_eq(d, 5))) and al_bool(al_num_eq((live & al_wrap((1 << (d & 63)))), 0)))
        )
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
        d = nth(2, ins)
        return (
            al_bool((not al_num_eq(d, 4))) and
            (al_bool((not al_num_eq(d, 5))) and al_bool(al_num_eq((live & al_wrap((1 << (d & 63)))), 0)))
        )
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        d = nth(1, ins)
        return (
            al_bool(al_num_eq(nth(2, ins), 5)) and
            (
                al_bool((not al_num_eq(d, 4))) and
                (al_bool((not al_num_eq(d, 5))) and al_bool(al_num_eq((live & al_wrap((1 << (d & 63)))), 0)))
            )
        )
    elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 163):
        d = nth(1, ins)
        return (
            al_bool((not al_num_eq(d, 4))) and
            (
                al_bool((not al_num_eq(d, 5))) and
                (
                    al_bool(al_num_eq((live & al_wrap((1 << (d & 63)))), 0)) and
                    al_bool(al_num_eq((live & 65536), 0))
                )
            )
        )
    else:
        return None

# Retarget a single-def producer instruction's destination GPR from `r` to `dst`, returning the rewritten
# instruction (or `'drop` if `(1 dst dst)`), or nil when `ins` is not a retargetable producer of `r`.
def xa_be_x64_lv_retarget_prod(ins, r, dst, flag_free_only_p):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1):
        if al_num_eq(nth(1, ins), r):
            if al_num_eq(dst, nth(2, ins)):
                return sym("drop")
            else:
                return [1, dst, nth(2, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 132):
        if al_num_eq(nth(1, ins), r):
            return [op, dst, nth(2, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        if al_num_eq(nth(1, ins), r):
            return [op, dst, nth(2, ins), nth(3, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 145):
        if al_num_eq(nth(2, ins), r):
            return [145, nth(1, ins), dst, nth(3, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 148):
        if al_num_eq(nth(1, ins), r):
            return [148, dst, nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        if al_num_eq(nth(1, ins), r):
            t4 = tail(tail(tail(tail(ins))))
            if pairp(t4):
                return [op, dst, nth(2, ins), nth(3, ins), head(t4)]
            else:
                return [op, dst, nth(2, ins), nth(3, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 163):
        if ((not al_truthy(flag_free_only_p)) and al_num_eq(nth(1, ins), r) and al_num_eq(nth(2, ins), r)):
            return [163, dst, dst]
        else:
            return None
    elif al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 139):
        if ((not al_truthy(flag_free_only_p)) and al_num_eq(nth(1, ins), r)):
            return [op, dst, nth(2, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 77):
        if ((not al_truthy(flag_free_only_p)) and al_num_eq(nth(1, ins), r)):
            return [77, dst, nth(2, ins), nth(3, ins)]
        else:
            return None
    else:
        return None

# Retarget a 2-op read-modify-write ALU instruction on `r` to operate on `dst` (when `dst` is not its rhs).
def xa_be_x64_lv_retarget_rmw(ins, r, dst):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36):
        if al_num_eq(nth(1, ins), r):
            return [op, dst, nth(2, ins)]
        else:
            return None
    elif al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62):
        if al_num_eq(nth(1, ins), r):
            return [op, dst]
        else:
            return None
    elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 37):
        if (al_num_eq(nth(1, ins), r) and (not al_num_eq(nth(2, ins), dst))):
            return [op, dst, (dst if al_num_eq(nth(2, ins), r) else nth(2, ins))]
        else:
            return None
    else:
        return None

# Extract the read GPR bitmask of a flag-free producer instruction (for 1-instruction commute hazard check).
def xa_be_x64_lv_prod_use_mask(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        return al_wrap((1 << (nth(2, ins) & 63)))
    elif al_equal(__xar_case_k, 145):
        return al_wrap((1 << (nth(3, ins) & 63)))
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        return (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    else:
        return 0

# Fold `(14 r base disp)` into a directly following memory op `ins1` whose base is `r` (when `r` is dead after `ins1`,
# even when `dst != r`), returning the folded memory op or nil.
def xa_be_x64_lv_fold_lea_mem(r, base, disp, ins1):
    op1 = head(ins1)
    if ((al_num_eq(op1, 2) or
            al_num_eq(op1, 38) or
            al_num_eq(op1, 135) or
            al_num_eq(op1, 143) or
            al_num_eq(op1, 245)) and
        al_num_eq(nth(2, ins1), r)):
        sum_2 = (disp + nth(3, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            return [op1, nth(1, ins1), base, sum_2]
        else:
            return None
    elif ((al_num_eq(op1, 3) or al_num_eq(op1, 39) or al_num_eq(op1, 136) or al_num_eq(op1, 144)) and
        al_num_eq(nth(1, ins1), r) and
        (not al_num_eq(nth(3, ins1), r))):
        sum_2 = (disp + nth(2, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            return [op1, base, sum_2, nth(3, ins1)]
        else:
            return None
    elif ((al_num_eq(op1, 40) or
            al_num_eq(op1, 42) or
            al_num_eq(op1, 44) or
            al_num_eq(op1, 187) or
            al_num_eq(op1, 120) or
            al_num_eq(op1, 246) or
            al_num_eq(op1, 247)) and
        al_num_eq(nth(2, ins1), r) and
        (not al_num_eq(nth(3, ins1), r)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1)))):
        t4 = tail(tail(tail(tail(ins1))))
        disp2 = (head(t4) if pairp(t4) else 0)
        sum_2 = (disp + disp2)
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            if al_num_eq(sum_2, 0):
                return [op1, nth(1, ins1), base, nth(3, ins1)]
            else:
                return [op1, nth(1, ins1), base, nth(3, ins1), sum_2]
        else:
            return None
    elif ((al_num_eq(op1, 41) or
            al_num_eq(op1, 43) or
            al_num_eq(op1, 45) or
            al_num_eq(op1, 188) or
            al_num_eq(op1, 248)) and
        al_num_eq(nth(1, ins1), r) and
        (not al_num_eq(nth(2, ins1), r)) and
        (not al_num_eq(nth(3, ins1), r)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(2, ins1)))):
        t4 = tail(tail(tail(tail(ins1))))
        disp2 = (head(t4) if pairp(t4) else 0)
        sum_2 = (disp + disp2)
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            if al_num_eq(sum_2, 0):
                return [op1, base, nth(2, ins1), nth(3, ins1)]
            else:
                return [op1, base, nth(2, ins1), nth(3, ins1), sum_2]
        else:
            return None
    elif (al_num_eq(op1, 148) and
        al_num_eq(nth(2, ins1), r) and
        (not al_num_eq(nth(3, ins1), r)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1)))):
        sum_2 = (disp + nth(5, ins1))
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) and (not (al_num_eq(base, 5) and (sum_2 < 0)))):
            return [148, nth(1, ins1), base, nth(3, ins1), nth(4, ins1), sum_2]
        else:
            return None
    else:
        return xa_be_x64_lv_fold_lea_idx(r, base, disp, ins1)

# True when the value a `lea r, ...` leaves in `r` is dead after memory op `o0` (`l0` = live after `o0`): `r` is not
# live there, or `o0` is a load or `lea-sib` overwriting `r` after forming its address from it.
def xa_be_x64_lv_lea_dies_p(r, o0, l0):
    return (
        True
        if al_num_eq((l0 & al_wrap((1 << (r & 63)))), 0)
        else (
            (lambda __xar_k: (al_bool(al_num_eq(nth(1, o0), r)) if al_equal(__xar_k, 2) or al_equal(__xar_k, 38) or al_equal(__xar_k, 135) or al_equal(__xar_k, 143) or al_equal(__xar_k, 245) or al_equal(__xar_k, 40) or al_equal(__xar_k, 42) or al_equal(__xar_k, 44) or al_equal(__xar_k, 187) or al_equal(__xar_k, 120) or al_equal(__xar_k, 148) or al_equal(__xar_k, 246) or al_equal(__xar_k, 247) else None))(head(o0))
            if pairp(o0)
            else None
        )
    )

# Index scale (1, 4 or 8) of indexed load or store opcode `op`, or 0 for any other opcode.
# local
def xa_be_x64_lv_idx_scale(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 248):
        return 1
    elif al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 120):
        return 4
    elif al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 45):
        return 8
    else:
        return 0

# Fold `(14 r base disp)` into a directly following indexed load, store or `lea-sib` `ins1` that uses `r` only as its
# index (the caller proves `r` dead after `ins1`): `[b + (base + disp) * sc + d2]` is `[b + base * sc + (d2 + disp * sc)]`
# in wrapping 64-bit address arithmetic. The new index is never rsp, rbp or r11 and the memory base is never rbp, so no
# frame-slot access shape changes. Returns the folded instruction or nil.
# local
def xa_be_x64_lv_fold_lea_idx(r, base, disp, ins1):
    op1 = head(ins1)
    sc = (al_wrap((1 << (nth(4, ins1) & 63))) if al_num_eq(op1, 148) else xa_be_x64_lv_idx_scale(op1))
    if (al_num_eq(sc, 0) or
        al_num_eq(base, 4) or
        al_num_eq(base, 5) or
        al_num_eq(base, 11) or
        (not numberp(disp))):
        return None
    elif ((al_num_eq(op1, 40) or
            al_num_eq(op1, 42) or
            al_num_eq(op1, 44) or
            al_num_eq(op1, 187) or
            al_num_eq(op1, 120) or
            al_num_eq(op1, 246) or
            al_num_eq(op1, 247)) and
        al_num_eq(nth(3, ins1), r) and
        (not al_num_eq(nth(2, ins1), r)) and
        (not al_num_eq(nth(2, ins1), 5)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(nth(2, ins1), base))):
        sum_2 = (xa_idx_disp(ins1) + (disp * sc))
        if (not al_truthy(xa_be_x64_i32_fits(sum_2))):
            return None
        elif al_num_eq(sum_2, 0):
            return [op1, nth(1, ins1), nth(2, ins1), base]
        else:
            return [op1, nth(1, ins1), nth(2, ins1), base, sum_2]
    elif ((al_num_eq(op1, 41) or
            al_num_eq(op1, 43) or
            al_num_eq(op1, 45) or
            al_num_eq(op1, 188) or
            al_num_eq(op1, 248)) and
        al_num_eq(nth(2, ins1), r) and
        (not al_num_eq(nth(1, ins1), r)) and
        (not al_num_eq(nth(3, ins1), r)) and
        (not al_num_eq(nth(1, ins1), 5)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(nth(1, ins1), base))):
        sum_2 = (xa_idx_disp(ins1) + (disp * sc))
        if (not al_truthy(xa_be_x64_i32_fits(sum_2))):
            return None
        elif al_num_eq(sum_2, 0):
            return [op1, nth(1, ins1), base, nth(3, ins1)]
        else:
            return [op1, nth(1, ins1), base, nth(3, ins1), sum_2]
    elif (al_num_eq(op1, 148) and
        al_num_eq(nth(3, ins1), r) and
        (not al_num_eq(nth(2, ins1), r)) and
        (not al_num_eq(nth(2, ins1), 5)) and
        al_truthy(xa_be_x64_sib_regs_ok_p(nth(2, ins1), base))):
        sum_2 = (nth(5, ins1) + (disp * sc))
        if al_truthy(xa_be_x64_i32_fits(sum_2)):
            return [148, nth(1, ins1), nth(2, ins1), base, nth(4, ins1), sum_2]
        else:
            return None
    else:
        return None

# Check whether a flag-free instruction `ins` touches (reads or writes) register `r` (for `setcc+cmovcc` collapse).
def xa_be_x64_lv_transp_touches_p(ins, r):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
        return al_bool(al_num_eq(nth(1, ins), r))
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        return (al_bool(al_num_eq(nth(1, ins), r)) or al_bool(al_num_eq(nth(2, ins), r)))
    elif al_equal(__xar_case_k, 148):
        return (
            al_bool(al_num_eq(nth(1, ins), r)) or
            (al_bool(al_num_eq(nth(2, ins), r)) or al_bool(al_num_eq(nth(3, ins), r)))
        )
    else:
        return True

# Check whether `ins` is a pure flag-free GPR/load op safe to keep across `setcc+movzx+test+cmovcc` collapse.
def xa_be_x64_lv_cmov_transp_p(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 148):
        return True
    else:
        return None

# Scan up to `rem` flag-transparent instructions after `test r, r` to find a `(76 "e"|"ne" dst src)` with flags dead.
def xa_be_x64_lv_find_cmov_post(xs, ls, rem, post_acc):
    if (xs is None):
        return None
    else:
        x = head(xs)
        lx = head(ls)
        op = head(x)
        if (al_num_eq(op, 76) and
            (al_equal(nth(1, x), "e") or al_equal(nth(1, x), "ne")) and
            al_num_eq((lx & 65536), 0)):
            return [reverse(post_acc), x, lx, tail(xs), tail(ls)]
        elif ((rem > 0) and al_truthy(xa_be_x64_lv_cmov_transp_p(x))):
            return xa_be_x64_lv_find_cmov_post(tail(xs), tail(ls), al_wrap((rem - 1)), cons(x, post_acc))
        else:
            return None

# Scan up to `rem` flag-transparent instructions (not touching `r`) after `movzx-rb r` to find `(28 r r)` + `cmovcc`.
def xa_be_x64_lv_find_cmov_pre(r, xs, ls, rem, pre_acc):
    if (xs is None):
        return None
    else:
        x = head(xs)
        lx = head(ls)
        op = head(x)
        if (al_num_eq(op, 28) and
            al_num_eq(nth(1, x), r) and
            al_num_eq(nth(2, x), r) and
            al_num_eq((lx & al_wrap((1 << (r & 63)))), 0)):
            post = xa_be_x64_lv_find_cmov_post(tail(xs), tail(ls), 2, None)
            if (post is None):
                return None
            else:
                return cons(reverse(pre_acc), post)
        elif ((rem > 0) and
            al_truthy(xa_be_x64_lv_cmov_transp_p(x)) and
            (not al_truthy(xa_be_x64_lv_transp_touches_p(x, r)))):
            return xa_be_x64_lv_find_cmov_pre(r, tail(xs), tail(ls), al_wrap((rem - 1)), cons(x, pre_acc))
        else:
            return None

# Prepend a reversed list of rewritten instructions onto `(out . out-lives)` recomputing exact live-after masks.
def xa_be_x64_lv_prepend_rewritten(rev_xs, live, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    if (rev_xs is None):
        return [live, out, out_lives]
    else:
        x = head(rev_xs)
        nl = xa_be_x64_lv_step(x, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        return xa_be_x64_lv_prepend_rewritten(tail(rev_xs), nl, cons(x, out), cons(live, out_lives), lbl_to_bid, live_in_m, call_arity_m, ret_mask)

# Return the bitmask of GPRs read or written by a straight-line instruction allowed inside spill-cache promotion, or -1 if disallowed.
def xa_be_x64_lv_sc_rw_mask(ins, off):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 163):
        return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 141):
        return al_wrap((1 << (nth(1, ins) & 63)))
    elif al_equal(__xar_case_k, 71):
        return al_wrap((1 << (nth(2, ins) & 63)))
    elif al_equal(__xar_case_k, 150):
        return 0
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 14):
        if (al_num_eq(nth(2, ins), 5) and (nth(3, ins) < 0)):
            return -1
        else:
            return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144):
        if (al_num_eq(nth(1, ins), 5) and
            (nth(2, ins) <= al_wrap((off + 7))) and
            (nth(2, ins) >= al_wrap((off - 7)))):
            return -1
        else:
            return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 142):
        if (al_num_eq(nth(1, ins), 5) and
            (nth(2, ins) <= al_wrap((off + 7))) and
            (nth(2, ins) >= al_wrap((off - 7)))):
            return -1
        else:
            return al_wrap((1 << (nth(1, ins) & 63)))
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        return (al_wrap((1 << (nth(1, ins) & 63))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 210):
        return (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 211):
        if (al_num_eq(nth(1, ins), 5) or al_num_eq(nth(2, ins), 5)):
            return -1
        else:
            return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 148):
        if (al_num_eq(nth(2, ins), 5) and (nth(5, ins) < 0)):
            return -1
        else:
            return (al_wrap((1 << (nth(1, ins) & 63))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 248):
        if al_num_eq(nth(1, ins), 5):
            return -1
        else:
            return (al_wrap((1 << (nth(1, ins) & 63))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 76):
        return (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 140):
        return al_wrap((1 << (nth(2, ins) & 63)))
    elif al_equal(__xar_case_k, 145):
        return (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    else:
        return -1

# Pick a free caller-saved GPR from `(10 0 1 2 6 7 8 9)` not set in `busy-m`, preferring `pref` when eligible.
def xa_be_x64_lv_pick_free_sc(pref, busy_m, cands):
    if ((pref >= 0) and
        (al_num_eq(pref, 0) or
            al_num_eq(pref, 1) or
            al_num_eq(pref, 2) or
            al_num_eq(pref, 6) or
            al_num_eq(pref, 7) or
            al_num_eq(pref, 8) or
            al_num_eq(pref, 9) or
            al_num_eq(pref, 10)) and
        al_num_eq((busy_m & al_wrap((1 << (pref & 63)))), 0)):
        return pref
    elif (cands is None):
        return -1
    elif al_num_eq((busy_m & al_wrap((1 << (head(cands) & 63)))), 0):
        return head(cands)
    else:
        return xa_be_x64_lv_pick_free_sc(-1, busy_m, tail(cands))

# Scan up to `steps` straight-line instructions after `(3 5 off 11)` for a reload `(2 r_use 5 off)` where a free
# caller-saved GPR can cache `[rbp+off]` in place of `r11`, avoiding the store-to-load reload stall.
def xa_be_x64_lv_sc_find(xs, ls, off, steps, busy_m, mid_rev):
    if ((xs is None) or (steps <= 0)):
        return None
    else:
        x = head(xs)
        lx = head(ls)
        xop = head(x)
        if (al_num_eq(xop, 2) and
            al_num_eq(nth(2, x), 5) and
            al_num_eq(nth(3, x), off) and
            (not al_num_eq(nth(1, x), 4)) and
            (not al_num_eq(nth(1, x), 5))):
            r_use = nth(1, x)
            rf = xa_be_x64_lv_pick_free_sc(r_use, busy_m, [10, 0, 1, 2, 6, 7, 8, 9])
            if (rf < 0):
                return None
            else:
                return [rf, r_use, mid_rev, lx, tail(xs), tail(ls)]
        else:
            rw = xa_be_x64_lv_sc_rw_mask(x, off)
            if (rw < 0):
                return None
            else:
                return xa_be_x64_lv_sc_find(tail(xs), tail(ls), off, al_wrap((steps - 1)), (busy_m | (lx | rw)), cons(x, mid_rev))

# Try Rule 5/5b/5c/6 when the next emitted instruction `o0` is a register move `(1 dst r)` with `r` dead in `l0`,
# returning `(list next-rem nlive new-out new-lives)` or nil.
def xa_be_x64_lv_try_mov_next(ins, op, rem, o0, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    dst = nth(1, o0)
    r = nth(2, o0)
    if (al_num_eq(dst, r) or
        al_num_eq(dst, 4) or
        al_num_eq(dst, 5) or
        al_num_eq(r, 4) or
        al_num_eq(r, 5) or
        (not al_num_eq((l0 & al_wrap((1 << (r & 63)))), 0))):
        return None
    else:
        rw1 = xa_be_x64_lv_retarget_prod(ins, r, dst, None)
        if (not (rw1 is None)):
            if al_eq(rw1, sym("drop")):
                return [rem, l0, tail(out), tail(out_lives)]
            else:
                nlive = xa_be_x64_lv_step(rw1, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                return [rem, nlive, cons(rw1, tail(out)), cons(l0, tail(out_lives))]
        elif ((al_num_eq(op, 23) or
                al_num_eq(op, 25) or
                al_num_eq(op, 26) or
                al_num_eq(op, 27) or
                al_num_eq(op, 37)) and
            al_num_eq(nth(1, ins), r) and
            al_num_eq(nth(2, ins), dst)):
            nins = [op, dst, r]
            nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(out_lives))]
        elif ((al_num_eq(op, 11) or al_num_eq(op, 12)) and
            al_num_eq(nth(1, ins), r) and
            al_num_eq((l0 & 65536), 0) and
            al_truthy((
                lambda disp:
                    xa_be_x64_i32_fits(disp)
            )((nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))))):
            disp = (nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))
            nins = ([1, dst, r] if al_num_eq(disp, 0) else [14, dst, r, disp])
            nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(out_lives))]
        elif (al_num_eq(op, 23) and
            al_num_eq(nth(1, ins), r) and
            al_num_eq((l0 & 65536), 0) and
            al_truthy((
                lambda s:
                    (
                        al_bool((not al_num_eq(s, 4))) and
                        (
                            al_bool((not al_num_eq(s, 5))) and
                            (al_bool((not al_num_eq((r & 7), 4))) or al_bool((not al_num_eq((s & 7), 4))))
                        )
                    )
            )(nth(2, ins)))):
            s = nth(2, ins)
            swp = al_bool(al_num_eq((s & 7), 4))
            nins = [148, dst, (s if al_truthy(swp) else r), (r if al_truthy(swp) else s), 0, 0]
            nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(out_lives))]
        elif (al_num_eq(op, 4) or al_num_eq(op, 15) or al_num_eq(op, 16)):
            return xa_be_x64_lv_fold_const_swap(
                ins,
                op,
                rem,
                o0,
                out,
                out_lives,
                lbl_to_bid,
                live_in_m,
                call_arity_m,
                ret_mask
            )
        elif pairp(rem):
            alu_rw = xa_be_x64_lv_retarget_rmw(ins, r, dst)
            if (alu_rw is None):
                return None
            else:
                prod_rw = xa_be_x64_lv_retarget_prod(head(rem), r, dst, None)
                if (prod_rw is None):
                    return None
                else:
                    l_mid = xa_be_x64_lv_step(alu_rw, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                    if al_eq(prod_rw, sym("drop")):
                        return [tail(rem), l_mid, cons(alu_rw, tail(out)), cons(l0, tail(out_lives))]
                    else:
                        l_pre = xa_be_x64_lv_step(prod_rw, l_mid, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                        return [tail(rem), l_pre, cons(prod_rw, cons(alu_rw, tail(out))), cons(l_mid, cons(l0, tail(out_lives)))]
        else:
            return None

# Destination GPR written by a retargetable single-def producer instruction, or -1 otherwise.
# local
def xa_be_x64_lv_prod_dst(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        return nth(1, ins)
    elif al_equal(__xar_case_k, 163):
        if al_num_eq(nth(1, ins), nth(2, ins)):
            return nth(1, ins)
        else:
            return -1
    elif al_equal(__xar_case_k, 145):
        return nth(2, ins)
    else:
        return -1

# Scan up to 3 independent straight-line ops past `ins` (producing `r`) for a terminal `(1 dst r)` with `r` dead,
# retargeting `ins` in place without reordering loads/stores. Returns `(list nlive new-out new-lives)` or nil.
# local
def xa_be_x64_lv_retarget_scan(ins, r, xs, ls, touched, steps, mid_rev, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    if (xs is None):
        return None
    else:
        x = head(xs)
        lx = head(ls)
        if (pairp(mid_rev) and
            al_num_eq(head(x), 1) and
            al_num_eq(nth(2, x), r) and
            al_truthy((
                lambda dst:
                    (
                        al_bool((not al_num_eq(dst, r))) and
                        (
                            al_bool((not al_num_eq(dst, 4))) and
                            (
                                al_bool((not al_num_eq(dst, 5))) and
                                (
                                    al_bool(al_num_eq((lx & al_wrap((1 << (r & 63)))), 0)) and
                                    al_bool(al_num_eq((touched & (al_wrap((1 << (r & 63))) | al_wrap((1 << (dst & 63))))), 0))
                                )
                            )
                        )
                    )
            )(nth(1, x)))):
            rw = xa_be_x64_lv_retarget_prod(ins, r, nth(1, x), None)
            if (rw is None):
                return None
            else:
                all_rev = (mid_rev if al_eq(rw, sym("drop")) else xa_append_fast(mid_rev, [rw]))
                return xa_be_x64_lv_prepend_rewritten(all_rev, lx, tail(xs), tail(ls), lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        elif (steps <= 0):
            return None
        else:
            mw = xa_be_x64_lv_straight_rw_mask(x)
            if ((mw < 0) or (not al_num_eq((mw & al_wrap((1 << (r & 63)))), 0))):
                return None
            else:
                return xa_be_x64_lv_retarget_scan(ins, r, tail(xs), tail(ls), (touched | mw), al_wrap((steps - 1)), cons(x, mid_rev), lbl_to_bid, live_in_m, call_arity_m, ret_mask)

# Try Rule 5d/7 (1-op add/sub->lea commute past `o0`, or in-place producer retarget across 1..3 independent ops),
# returning `(list nlive new-out new-lives)` or nil.
def xa_be_x64_lv_try_mov_next2(ins, op, o0, o1, l1, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    op0 = head(o0)
    dst = (nth(1, o1) if pairp(o1) else -1)
    r = (nth(2, o1) if pairp(o1) else -1)
    if (pairp(o1) and
        al_num_eq(head(o1), 1) and
        (not al_num_eq(dst, r)) and
        (not al_num_eq(dst, 4)) and
        (not al_num_eq(dst, 5)) and
        (not al_num_eq(r, 4)) and
        (not al_num_eq(r, 5)) and
        al_num_eq((l1 & al_wrap((1 << (r & 63)))), 0) and
        (al_num_eq(op, 11) or al_num_eq(op, 12)) and
        al_num_eq(nth(1, ins), r) and
        al_num_eq((l1 & 65536), 0) and
        (al_num_eq(op0, 1) or al_num_eq(op0, 2) or al_num_eq(op0, 4) or al_num_eq(op0, 14)) and
        (not al_num_eq(nth(1, o0), r)) and
        (not al_num_eq(nth(1, o0), dst)) and
        (al_num_eq(op0, 4) or (not al_num_eq(nth(2, o0), r))) and
        al_truthy(xa_be_x64_i32_fits((nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))))):
        disp = (nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))
        nins = ([1, dst, r] if al_num_eq(disp, 0) else [14, dst, r, disp])
        l_mid = xa_be_x64_lv_step(nins, l1, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        nlive = xa_be_x64_lv_step(o0, l_mid, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        return [nlive, cons(o0, cons(nins, tail(tail(out)))), cons(l_mid, cons(l1, tail(tail(out_lives))))]
    else:
        pr = xa_be_x64_lv_prod_dst(ins)
        if ((pr < 0) or al_num_eq(pr, 4) or al_num_eq(pr, 5)):
            return None
        else:
            return xa_be_x64_lv_retarget_scan(ins, pr, out, out_lives, 0, 3, None, lbl_to_bid, live_in_m, call_arity_m, ret_mask)

# Return the 16-bit GPR read/write mask for a straight-line instruction with no implicit GPRs, or -1 otherwise.
def xa_be_x64_lv_straight_rw_mask(ins):
    __xar_case_k = head(ins)
    if al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 163):
        return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 151):
        return al_wrap((1 << (nth(1, ins) & 63)))
    elif al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 171):
        return al_wrap((1 << (nth(2, ins) & 63)))
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144):
        return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 248):
        return (al_wrap((1 << (nth(1, ins) & 63))) | (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63)))))
    elif al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 210):
        return (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 211):
        return (al_wrap((1 << (nth(1, ins) & 63))) | al_wrap((1 << (nth(2, ins) & 63))))
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 145):
        return (al_wrap((1 << (nth(2, ins) & 63))) | al_wrap((1 << (nth(3, ins) & 63))))
    elif al_equal(__xar_case_k, 150):
        return 0
    else:
        return -1

# True when `(145 w r r)` is followed within `steps` straight-line instructions not touching `r` by an equal-or-narrower
# store of `r` (not using `r` as base or index) after which `r` is dead in `ls`.
# local
def xa_be_x64_lv_dead_sext_p(w, r, xs, ls, steps):
    if (xs is None):
        return None
    else:
        x = head(xs)
        lx = head(ls)
        xop = head(x)
        rbit = al_wrap((1 << (r & 63)))
        if ((al_num_eq(xop, 39) or
                (al_num_eq(xop, 144) and (w >= 16)) or
                (al_num_eq(xop, 136) and (w >= 32))) and
            al_num_eq(nth(3, x), r) and
            (not al_num_eq(nth(1, x), r))):
            return al_bool(al_num_eq((lx & rbit), 0))
        elif ((al_num_eq(xop, 41) or (al_num_eq(xop, 43) and (w >= 32))) and
            al_num_eq(nth(3, x), r) and
            (not al_num_eq(nth(1, x), r)) and
            (not al_num_eq(nth(2, x), r))):
            return al_bool(al_num_eq((lx & rbit), 0))
        elif (steps <= 0):
            return None
        else:
            rw = xa_be_x64_lv_straight_rw_mask(x)
            if ((rw >= 0) and al_num_eq((rw & rbit), 0)):
                return xa_be_x64_lv_dead_sext_p(w, r, tail(xs), tail(ls), al_wrap((steps - 1)))
            else:
                return None

# Return the GPR tested against zero by `(28 r r)` or `(10 r 0)`, or -1 otherwise.
# local
def xa_be_x64_lv_nz_test_reg(ins):
    op = head(ins)
    if (al_num_eq(op, 28) and al_num_eq(nth(1, ins), nth(2, ins))):
        return nth(1, ins)
    elif (al_num_eq(op, 10) and numberp(nth(2, ins)) and al_num_eq(nth(2, ins), 0)):
        return nth(1, ins)
    else:
        return -1

# True when `(xs, ls)` begins with `mov $imm, r11; bsf/bsr dst, src; cmove dst, r11` with `src/dst != r11` and `r11` dead after `cmove`.
# local
def xa_be_x64_lv_ctz_guard_match_p(src, xs, ls):
    if ((src >= 0) and
        (not al_num_eq(src, 11)) and
        pairp(xs) and
        pairp(tail(xs)) and
        pairp(tail(tail(xs)))):
        x0 = nth(0, xs)
        x1 = nth(1, xs)
        x2 = nth(2, xs)
        l2 = nth(2, ls)
        return (
            (
                (
                    (
                        (
                            lambda dst:
                                (
                                    al_bool((not al_num_eq(dst, 11))) and
                                    (
                                        al_bool(al_num_eq(head(x2), 76)) and
                                        (
                                            al_equal(nth(1, x2), "e") and
                                            (
                                                al_bool(al_num_eq(nth(2, x2), dst)) and
                                                (al_bool(al_num_eq(nth(3, x2), 11)) and al_bool(al_num_eq((l2 & 2048), 0)))
                                            )
                                        )
                                    )
                                )
                        )(nth(1, x1))
                        if al_num_eq(nth(2, x1), src)
                        else None
                    )
                    if (al_num_eq(head(x1), 78) or al_num_eq(head(x1), 139))
                    else None
                )
                if al_num_eq(nth(1, x0), 11)
                else None
            )
            if al_num_eq(head(x0), 4)
            else None
        )
    else:
        return None

# Drop redundant `mov $imm, r11; ...; cmove dst, r11` around `bsf`/`bsr` immediately after `test/cmp src, 0; je lbl`.
# local
def xa_be_x64_lv_rw_nz_ctz(ins, rem, o0, o0_op, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    src = xa_be_x64_lv_nz_test_reg(ins)
    if ((src >= 0) and
        (al_num_eq(o0_op, 5) or al_num_eq(o0_op, 6)) and
        al_equal(nth(1, o0), "e") and
        al_truthy(xa_be_x64_lv_ctz_guard_match_p(src, tail(out), tail(out_lives)))):
        o2 = nth(2, out)
        l3 = nth(3, out_lives)
        tail_o = tail(tail(tail(tail(out))))
        tail_l = tail(tail(tail(tail(out_lives))))
        l0_new = xa_be_x64_lv_step(o2, l3, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        l_ins = xa_be_x64_lv_step(o0, l0_new, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        nlive = xa_be_x64_lv_step(ins, l_ins, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
        return [rem, nlive, cons(ins, cons(o0, cons(o2, tail_o))), cons(l_ins, cons(l0_new, cons(l3, tail_l)))]
    else:
        return None

# Finalize a rewritten block, stripping a leading `mov $imm, r11; ...; cmove dst, r11` when `nz-r` is proven non-zero on entry.
# local
def xa_be_x64_lv_finish_blk(nz_r, out, out_lives):
    if al_truthy(xa_be_x64_lv_ctz_guard_match_p(nz_r, out, out_lives)):
        return cons(nth(1, out), tail(tail(tail(out))))
    else:
        return out

# Live-in mask of local jump target `lbl`, or -1 when it is not a block of this function or liveness is unsolved.
def xa_be_x64_lv_tgt_in(lbl, lbl_to_bid, live_in_m):
    tbid = (None if ((live_in_m is None) or (lbl_to_bid is None)) else lbl_to_bid.get(lbl))
    if (tbid is None):
        return -1
    else:
        v = xa_be_x64_lv_get(live_in_m, tbid)
        if (v is None):
            return 0
        else:
            return v

# True when RFLAGS (bit 65536) is dead at jump target `lbl` (local block or external non-local ABI/trap label).
# local
def xa_be_x64_lv_tgt_fl_dead_p(lbl, lbl_to_bid, live_in_m):
    tin = xa_be_x64_lv_tgt_in(lbl, lbl_to_bid, live_in_m)
    if (tin >= 0):
        return al_bool(al_num_eq((tin & 65536), 0))
    else:
        return al_bool((not al_truthy(xa_be_x64_peep_local_lbl_p(lbl))))

# True when flags consumer `o0` (jcc, setcc or cmovcc) reads only ZF or SF (`e`, `ne`, `s`, `ns`) and RFLAGS is dead
# after it on every path (`l0` = live after `o0`; a jcc needs a local or external target whose live-in lacks RFLAGS).
# local
def xa_be_x64_lv_zs_use_p(o0, l0, lbl_to_bid, live_in_m):
    return (
        (
            (lambda __xar_k: (xa_be_x64_lv_tgt_fl_dead_p(nth(2, o0), lbl_to_bid, live_in_m) if al_equal(__xar_k, 5) or al_equal(__xar_k, 6) else (True if al_equal(__xar_k, 76) or al_equal(__xar_k, 140) else None)))(head(o0))
            if al_truthy((
                lambda cc:
                    (al_equal(cc, "e") or (al_equal(cc, "ne") or (al_equal(cc, "s") or al_equal(cc, "ns"))))
            )(nth(1, o0)))
            else None
        )
        if al_num_eq((l0 & 65536), 0)
        else None
    )

# True when `p` leaves ZF and SF exactly as `test r, r` on its 64-bit result in `r` would: add, sub, and, or, xor, neg,
# or a shift by a count that is nonzero mod 64 (a zero count leaves RFLAGS untouched). Immediate forms with a zero
# operand are excluded because the assembler peepholes may delete them; `imul` leaves ZF and SF undefined.
# local
def xa_be_x64_lv_zs_src_p(p, r):
    return (
        (lambda __xar_k: (al_bool(al_num_eq(nth(1, p), r)) if al_equal(__xar_k, 23) or al_equal(__xar_k, 24) or al_equal(__xar_k, 25) or al_equal(__xar_k, 26) or al_equal(__xar_k, 27) or al_equal(__xar_k, 61) else ((
            al_bool(al_num_eq(nth(1, p), r)) and
            (numberp(nth(2, p)) and al_bool((not al_equal(nth(2, p), 0))))
        ) if al_equal(__xar_k, 11) or al_equal(__xar_k, 12) or al_equal(__xar_k, 31) or al_equal(__xar_k, 32) or al_equal(__xar_k, 33) else ((
            al_bool(al_num_eq(nth(1, p), r)) and
            (numberp(nth(2, p)) and al_bool((not al_num_eq((nth(2, p) & 63), 0))))
        ) if al_equal(__xar_k, 34) or al_equal(__xar_k, 35) or al_equal(__xar_k, 36) else None))))(head(p))
        if pairp(p)
        else None
    )

# `shr t, 63` (after an optional `mov t, r`) right before `test t, t` whose jcc `o0` reads ZF only: when `t` is dead
# after the jcc on both paths, returns `(cons src rest)` (the register whose sign bit the jcc can test directly and the
# instructions before the idiom), else nil.
# local
def xa_be_x64_lv_sign_src(tr, rem, o0, l0, lbl_to_bid, live_in_m):
    p = head(rem)
    if ((al_num_eq(head(o0), 5) or al_num_eq(head(o0), 6)) and
        (al_equal(nth(1, o0), "e") or al_equal(nth(1, o0), "ne")) and
        al_num_eq(head(p), 35) and
        al_num_eq(nth(1, p), tr) and
        al_equal(nth(2, p), 63) and
        al_num_eq((l0 & al_wrap((1 << (tr & 63)))), 0) and
        al_num_eq((xa_be_x64_lv_tgt_in(nth(2, o0), lbl_to_bid, live_in_m) & al_wrap((1 << (tr & 63)))), 0)):
        q = (nth(1, rem) if pairp(tail(rem)) else None)
        if (pairp(q) and
            al_num_eq(head(q), 1) and
            al_num_eq(nth(1, q), tr) and
            (not al_num_eq(nth(2, q), tr)) and
            (not al_num_eq(nth(2, q), 4)) and
            (not al_num_eq(nth(2, q), 5))):
            return cons(nth(2, q), tail(tail(rem)))
        else:
            return cons(tr, tail(rem))
    else:
        return None

# Zero-test elision at `ins` = `test r, r` / `cmp r, 0` feeding only the ZF/SF consumer `o0`: the test vanishes when
# the instruction before it already set ZF and SF from `r`, and `mov t, r; shr t, 63; test t, t; jne/je L` with `t`
# dead becomes `test r, r; js/jns L`. Returns the rewrite continuation `(rem live out out-lives)` or nil.
# local
def xa_be_x64_lv_rw_test_elide(ins, rem, live, o0, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    r = xa_be_x64_lv_nz_test_reg(ins)
    if ((r < 0) or
        al_num_eq(r, 4) or
        al_num_eq(r, 5) or
        (not pairp(rem)) or
        (not al_truthy(xa_be_x64_lv_zs_use_p(o0, l0, lbl_to_bid, live_in_m)))):
        return None
    else:
        sg = xa_be_x64_lv_sign_src(r, rem, o0, l0, lbl_to_bid, live_in_m)
        if (not (sg is None)):
            nt = [28, head(sg), head(sg)]
            nj = [head(o0), ("s" if al_equal(nth(1, o0), "ne") else "ns"), nth(2, o0)]
            lj = xa_be_x64_lv_step(nj, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [
                tail(sg),
                xa_be_x64_lv_step(nt, lj, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                cons(nt, cons(nj, tail(out))),
                cons(lj, cons(l0, tail(out_lives)))
            ]
        elif al_truthy(xa_be_x64_lv_zs_src_p(head(rem), r)):
            return [rem, live, out, out_lives]
        else:
            return None

# Zero-test rewrites at `ins` = `test r, r` / `cmp r, 0`: the guarded `bsf`/`bsr` cleanup, else zero-test elision.
# local
def xa_be_x64_lv_rw_test(ins, rem, live, o0, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    h = xa_be_x64_lv_rw_nz_ctz(ins, rem, o0, head(o0), out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
    if (h is None):
        return xa_be_x64_lv_rw_test_elide(ins, rem, live, o0, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
    else:
        return h

# Merge label `lbl`'s incoming non-zero register provenance (`r >= 0` or `-1` for mixed/poisoned) into `m`.
# local
def xa_be_x64_lv_nz_lbl_merge(m, lbl, r):
    cur = m.get(lbl)
    if (cur is None):
        return map_put(m, lbl, r)
    elif al_num_eq(cur, r):
        return m
    else:
        return map_put(m, lbl, -1)

# Scan one block's reversed instructions for `test/cmp r, 0; jne lbl` provenance, poisoning all other label uses;
# returns `nil` if an indirect `jmp-r` (op 60) is present.
# local
def xa_be_x64_lv_nz_scan_rev(xs, m):
    if (xs is None):
        return m
    else:
        ins = head(xs)
        op = head(ins)
        rest = tail(xs)
        __xar_case_k = op
        if al_equal(__xar_case_k, 60):
            return None
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            r = (xa_be_x64_lv_nz_test_reg(head(rest)) if (al_equal(nth(1, ins), "ne") and pairp(rest)) else -1)
            return xa_be_x64_lv_nz_scan_rev(rest, xa_be_x64_lv_nz_lbl_merge(m, nth(2, ins), r))
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            return xa_be_x64_lv_nz_scan_rev(rest, map_put(m, nth(1, ins), -1))
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 180):
            return xa_be_x64_lv_nz_scan_rev(rest, map_put(m, nth(2, ins), -1))
        else:
            return xa_be_x64_lv_nz_scan_rev(rest, m)

# Build a map from local labels to a GPR guaranteed non-zero on every incoming edge, or `nil` if indirect jumps exist.
# local
def xa_be_x64_lv_nz_lbls(blks, i, nb, m):
    if (i >= nb):
        return m
    else:
        m1 = xa_be_x64_lv_nz_scan_rev((al_vec_ref(blks, i))[2], m)
        if (m1 is None):
            return None
        else:
            return xa_be_x64_lv_nz_lbls(blks, al_wrap((i + 1)), nb, m1)

# Rewrite one basic block backwards using exact 17-bit liveness (`out-lives` parallels `out`, holding the exact
# live-after mask of each instruction in `out`): dead-def deletion, zero-idiom `xor32`, dead-dst `and->test`,
# `setcc+movzx+test+jcc/cmovcc` collapse, zero-test elision, `lea`/`add`/`shl`/`lea-sib` SIB folding, multi-cmp
# `movzx/movl+shl+cmp` elision, spill-cache promotion, and producer-to-copy retargeting.
def xa_be_x64_lv_rewrite_blk(rev_insts, live, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r):
    if (rev_insts is None):
        return xa_be_x64_lv_finish_blk(nz_r, out, out_lives)
    else:
        ins0 = head(rev_insts)
        rem = tail(rev_insts)
        op0_in = head(ins0)
        ins = ([163, nth(1, ins0), nth(1, ins0)] if (al_num_eq(op0_in, 4) and al_equal(nth(2, ins0), 0) and al_num_eq((live & 65536), 0)) else ([13, nth(1, ins0), nth(2, ins0)] if (al_num_eq(op0_in, 31) and
            al_truthy((
                lambda r, imm:
                    (
                        (
                            (
                                (
                                    al_bool(al_num_eq((live & al_wrap((1 << (r & 63)))), 0)) and
                                    al_bool((not al_num_eq((live & 65536), 0)))
                                )
                                if al_truthy((
                                    True
                                    if ((imm >= 0) and (imm <= 127))
                                    else (xa_be_x64_i32_fits(imm) if (not al_num_eq(r, 0)) else None)
                                ))
                                else None
                            )
                            if (not al_num_eq(r, 5))
                            else None
                        )
                        if (not al_num_eq(r, 4))
                        else None
                    )
            )(nth(1, ins0), nth(2, ins0)))) else ([28, nth(1, ins0), nth(2, ins0)] if (al_num_eq(op0_in, 26) and
            (not al_num_eq(nth(1, ins0), 4)) and
            (not al_num_eq(nth(1, ins0), 5)) and
            al_num_eq((live & al_wrap((1 << (nth(1, ins0) & 63)))), 0) and
            (not al_num_eq((live & 65536), 0))) else ([148, nth(1, ins0), nth(2, ins0), nth(2, ins0), xa_be_x64_mul_lea_sc(nth(3, ins0)), 0] if (al_num_eq(op0_in, 77) and
            al_num_eq((live & 65536), 0) and
            al_truthy((
                lambda d, s:
                    (
                        al_bool((not al_num_eq(d, 4))) and
                        (
                            al_bool((not al_num_eq(d, 5))) and
                            (
                                al_bool((not al_num_eq(s, 4))) and
                                (
                                    al_bool((not al_num_eq(s, 5))) and
                                    (al_bool((not al_num_eq((s & 7), 4))) and al_bool((xa_be_x64_mul_lea_sc(nth(3, ins0)) > 0)))
                                )
                            )
                        )
                    )
            )(nth(1, ins0), nth(2, ins0)))) else ins0))))
        op = head(ins)
        if (al_truthy(xa_be_x64_lv_dead_def_p(ins, live)) or
            (al_num_eq(op, 145) and
                al_num_eq(nth(2, ins), nth(3, ins)) and
                al_truthy((
                    lambda w:
                        (
                            xa_be_x64_lv_dead_sext_p(w, nth(2, ins), out, out_lives, 8)
                            if (al_num_eq(w, 8) or al_num_eq(w, 16) or al_num_eq(w, 32))
                            else None
                        )
                )(nth(1, ins))))):
            return xa_be_x64_lv_rewrite_blk(rem, live, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
        elif (out is None):
            nlive = xa_be_x64_lv_step(ins, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return xa_be_x64_lv_rewrite_blk(rem, nlive, cons(ins, out), cons(live, out_lives), lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
        else:
            o0 = head(out)
            o0_op = head(o0)
            l0 = head(out_lives)
            res_sp = (
                xa_be_x64_lv_sc_find(tail(out), tail(out_lives), nth(2, o0), 6, l0, None)
                if (al_num_eq(o0_op, 3) and
                    (not (safe_slot_min is None)) and
                    al_num_eq(nth(1, o0), 5) and
                    al_num_eq(nth(3, o0), 11) and
                    (nth(2, o0) < 0) and
                    (nth(2, o0) >= safe_slot_min) and
                    al_num_eq((l0 & 2048), 0) and
                    (not (xa_be_x64_lv_retarget_prod(ins, 11, 10, True) is None)))
                else None
            )
            if (not (res_sp is None)):
                off = nth(2, o0)
                rf = nth(0, res_sp)
                r_use = nth(1, res_sp)
                mid_rev = nth(2, res_sp)
                l_ld = nth(3, res_sp)
                tail_o = nth(4, res_sp)
                tail_l = nth(5, res_sp)
                ins_rw = xa_be_x64_lv_retarget_prod(ins, 11, rf, True)
                o0_rw = [3, 5, off, rf]
                pre_rev = (mid_rev if al_num_eq(rf, r_use) else cons([1, r_use, rf], mid_rev))
                all_rev = (
                    lambda w0:
                        (w0 if al_eq(ins_rw, sym("drop")) else xa_append_fast(w0, [ins_rw]))
                )(xa_append_fast(pre_rev, [o0_rw]))
                res = xa_be_x64_lv_prepend_rewritten(all_rev, l_ld, tail_o, tail_l, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                return xa_be_x64_lv_rewrite_blk(rem, nth(0, res), nth(1, res), nth(2, res), lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
            else:
                op_hit = (lambda __xar_k: (xa_be_x64_lv_rw_test(ins, rem, live, o0, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask) if al_equal(__xar_k, 10) or al_equal(__xar_k, 28) else (xa_be_x64_lv_rw_setcc(ins, rem, o0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask) if al_equal(__xar_k, 140) else ((
                    lambda r:
                        ((
                            lambda nd:
                                (
                                    lambda nins:
                                        [
                                            rem,
                                            xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                                            cons(nins, tail(out)),
                                            cons(l0, tail(out_lives))
                                        ]
                                )((
                                        [120, nd, nth(2, ins), nth(3, ins), nth(4, ins)]
                                        if pairp(tail(tail(tail(tail(ins)))))
                                        else [120, nd, nth(2, ins), nth(3, ins)]
                                    ))
                        )(nth(2, o0)) if (al_num_eq(op, 42) and
                            al_num_eq(o0_op, 145) and
                            al_num_eq(nth(1, o0), 32) and
                            al_num_eq(nth(3, o0), r) and
                            (al_num_eq(nth(2, o0), r) or al_num_eq((l0 & al_wrap((1 << (r & 63)))), 0))) else ((
                            lambda k:
                                (
                                    lambda ch:
                                        (
                                            None
                                            if (ch is None)
                                            else (
                                                lambda res:
                                                    [rem, nth(0, res), nth(1, res), nth(2, res)]
                                            )(xa_be_x64_lv_prepend_rewritten(xa_append_fast(nth(0, ch), [ins]), nth(1, ch), nth(2, ch), nth(3, ch), lbl_to_bid, live_in_m, call_arity_m, ret_mask))
                                        )
                                )(xa_be_x64_lv_shl_cmp_chain(
                                        r,
                                        k,
                                        al_wrap((al_wrap((1 << (k & 63))) - 1)),
                                        tail(out),
                                        tail(out_lives),
                                        lbl_to_bid,
                                        live_in_m,
                                        8,
                                        None
                                    ))
                        )(nth(2, o0)) if (al_num_eq(o0_op, 34) and
                            al_num_eq(nth(1, o0), r) and
                            (not al_num_eq(r, 4)) and
                            (not al_num_eq(r, 5)) and
                            numberp(nth(2, o0)) and
                            (nth(2, o0) >= 1) and
                            (nth(2, o0) <= 3)) else None))
                )(nth(1, ins)) if al_equal(__xar_k, 38) or al_equal(__xar_k, 40) or al_equal(__xar_k, 135) or al_equal(__xar_k, 42) else ((
                    lambda r:
                        (
                            (
                                lambda lbl:
                                    (
                                        lambda nins:
                                            (
                                                lambda nlive:
                                                    [rem, nlive, cons(nins, tail(out)), cons(l0, tail(out_lives))]
                                            )(xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask))
                                    )(([16, nth(1, o0), lbl] if al_num_eq(o0_op, 2) else [17, lbl, nth(3, o0)]))
                            )(nth(2, ins))
                            if (al_num_eq((l0 & al_wrap((1 << (r & 63)))), 0) and
                                ((al_num_eq(o0_op, 2) and al_num_eq(nth(2, o0), r) and al_num_eq(nth(3, o0), 0)) or
                                    (al_num_eq(o0_op, 3) and
                                        al_num_eq(nth(1, o0), r) and
                                        al_num_eq(nth(2, o0), 0) and
                                        (not al_num_eq(nth(3, o0), r)) and
                                        (not al_num_eq(nth(3, o0), 11)) and
                                        al_num_eq((l0 & 2048), 0))))
                            else None
                        )
                )(nth(1, ins)) if al_equal(__xar_k, 15) else ((
                    lambda d, dp:
                        (
                            (
                                lambda f:
                                    [
                                        rem,
                                        xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                                        cons(f, tail(out)),
                                        cons(l0, tail(out_lives))
                                    ]
                            )([148, d, d, nth(2, o0), 0, dp])
                            if (al_num_eq(o0_op, 23) and
                                al_num_eq(nth(1, o0), d) and
                                (not al_num_eq(d, 4)) and
                                (not al_num_eq(d, 5)) and
                                al_truthy((
                                    lambda s:
                                        (
                                            al_bool((not al_num_eq(s, d))) and
                                            (al_bool((not al_num_eq(s, 4))) and al_bool((not al_num_eq(s, 5))))
                                        )
                                )(nth(2, o0))) and
                                al_num_eq((l0 & 65536), 0) and
                                al_truthy(xa_be_x64_i32_fits(dp)))
                            else None
                        )
                )(nth(1, ins), (nth(2, ins) if al_num_eq(op, 11) else al_wrap((0 - nth(2, ins))))) if al_equal(__xar_k, 11) or al_equal(__xar_k, 12) else (xa_be_x64_lv_rw_lea(
                    ins,
                    rem,
                    o0,
                    o0_op,
                    l0,
                    out,
                    out_lives,
                    lbl_to_bid,
                    live_in_m,
                    call_arity_m,
                    ret_mask
                ) if al_equal(__xar_k, 14) else ((
                    lambda f:
                        (
                            None
                            if (f is None)
                            else [
                                rem,
                                xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                                cons(f, tail(out)),
                                cons(l0, tail(out_lives))
                            ]
                        )
                )(xa_be_x64_lv_fold_add_sib(nth(1, ins), nth(2, ins), o0, l0)) if al_equal(__xar_k, 23) else ((
                    lambda f:
                        (
                            None
                            if (f is None)
                            else [
                                rem,
                                xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                                cons(f, tail(out)),
                                cons(l0, tail(out_lives))
                            ]
                        )
                )(xa_be_x64_lv_fold_shl_add(nth(1, ins), nth(2, ins), o0, l0)) if al_equal(__xar_k, 34) else ((
                    lambda f:
                        (
                            None
                            if (f is None)
                            else [
                                rem,
                                xa_be_x64_lv_step(f, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask),
                                cons(f, tail(out)),
                                cons(l0, tail(out_lives))
                            ]
                        )
                )(xa_be_x64_lv_fold_leasib(ins, o0, l0)) if al_equal(__xar_k, 148) else (xa_be_x64_lv_rw_mov(ins, rem, o0, o0_op, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask) if al_equal(__xar_k, 1) else None)))))))))))(op)
                if (not (op_hit is None)):
                    return xa_be_x64_lv_rewrite_blk(nth(0, op_hit), nth(1, op_hit), nth(2, op_hit), nth(3, op_hit), lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
                else:
                    mv1 = (
                        xa_be_x64_lv_try_mov_next(ins, op, rem, o0, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                        if al_num_eq(o0_op, 1)
                        else None
                    )
                    if (not (mv1 is None)):
                        return xa_be_x64_lv_rewrite_blk(nth(0, mv1), nth(1, mv1), nth(2, mv1), nth(3, mv1), lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
                    else:
                        mv2 = (
                            xa_be_x64_lv_try_mov_next2(ins, op, o0, nth(1, out), nth(1, out_lives), out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                            if pairp(tail(out))
                            else None
                        )
                        if (not (mv2 is None)):
                            return xa_be_x64_lv_rewrite_blk(rem, nth(0, mv2), nth(1, mv2), nth(2, mv2), lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
                        else:
                            nlive = (
                                ((l0 & (131071 ^ al_wrap((1 << (nth(2, ins) & 63))))) | 65536)
                                if (al_num_eq(op, 140) and al_num_eq(o0_op, 141) and al_num_eq(nth(1, o0), nth(2, ins)))
                                else xa_be_x64_lv_step(ins, live, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                            )
                            return xa_be_x64_lv_rewrite_blk(rem, nlive, cons(ins, out), cons(live, out_lives), lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)

# Setcc-after-movzx-rb peephole: when the current `setcc r` is followed by a `movzx r, r` and a test/jcc on r,
# collapse into a direct `jcc` (materializing fallthrough constant 0/1 after `jcc` when `r` is dead at target for
# macro-fusion, or propagating through a subsequent `cmov`).
def xa_be_x64_lv_rw_setcc(ins, rem, o0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    if (al_num_eq(head(o0), 141) and al_num_eq(nth(1, o0), nth(2, ins))):
        r = nth(2, ins)
        if (pairp(tail(out)) and
            pairp(tail(tail(out))) and
            al_truthy((
                lambda o1, o2, l2:
                    (
                        (
                            (
                                (
                                    (
                                        xa_be_x64_lv_tgt_fl_dead_p(nth(2, o2), lbl_to_bid, live_in_m)
                                        if al_num_eq((l2 & 65536), 0)
                                        else None
                                    )
                                    if al_truthy((True if al_equal(nth(1, o2), "ne") else xa_be_x64_invertible_cc_p(nth(1, ins))))
                                    else None
                                )
                                if (al_equal(nth(1, o2), "e") or al_equal(nth(1, o2), "ne"))
                                else None
                            )
                            if (al_num_eq(head(o2), 5) or al_num_eq(head(o2), 6))
                            else None
                        )
                        if ((al_num_eq(head(o1), 28) and al_num_eq(nth(1, o1), r) and al_num_eq(nth(2, o1), r)) or
                            (al_num_eq(head(o1), 10) and al_num_eq(nth(1, o1), r) and al_equal(nth(2, o1), 0)))
                        else None
                    )
            )(nth(1, out), nth(2, out), nth(2, out_lives)))):
            o2 = nth(2, out)
            l1 = nth(1, out_lives)
            l2 = nth(2, out_lives)
            cc = nth(1, ins)
            eff_cc = (xa_be_x64_invert_cc(cc) if al_equal(nth(1, o2), "e") else cc)
            njcc = [head(o2), eff_cc, nth(2, o2)]
            tail_o = tail(tail(tail(out)))
            tail_l = tail(tail(tail(out_lives)))
            tin = xa_be_x64_lv_tgt_in(nth(2, o2), lbl_to_bid, live_in_m)
            if al_num_eq((l1 & al_wrap((1 << (r & 63)))), 0):
                nlive = xa_be_x64_lv_step(njcc, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                return [rem, nlive, cons(njcc, tail_o), cons(l2, tail_l)]
            elif ((tin >= 0) and
                al_num_eq((tin & al_wrap((1 << (r & 63)))), 0) and
                (not al_num_eq(r, 4)) and
                (not al_num_eq(r, 5))):
                fv = (1 if al_equal(nth(1, o2), "e") else 0)
                mi = ([163, r, r] if (al_num_eq(fv, 0) and al_num_eq((l2 & 65536), 0)) else [4, r, fv])
                lm = xa_be_x64_lv_step(mi, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                nlive = xa_be_x64_lv_step(njcc, lm, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                return [rem, nlive, cons(njcc, cons(mi, tail_o)), cons(lm, cons(l2, tail_l))]
            else:
                lj = xa_be_x64_lv_step(njcc, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                lzx = xa_be_x64_lv_step(o0, lj, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                nlive = ((lj & (131071 ^ al_wrap((1 << (r & 63))))) | 65536)
                return [rem, nlive, cons(ins, cons(o0, cons(njcc, tail_o))), cons(lzx, cons(lj, cons(l2, tail_l)))]
        else:
            m = xa_be_x64_lv_find_cmov_pre(r, tail(out), tail(out_lives), 2, None)
            if (m is None):
                return None
            else:
                pre_ts = nth(0, m)
                post_ts = nth(1, m)
                cmov = nth(2, m)
                l_cmov = nth(3, m)
                tail_o = nth(4, m)
                tail_l = nth(5, m)
                eff_cc = (xa_be_x64_invert_cc(nth(1, ins)) if al_equal(nth(1, cmov), "e") else nth(1, ins))
                cmov_rw = [76, eff_cc, nth(2, cmov), nth(3, cmov)]
                rev_seq = cons(cmov_rw, xa_append_fast(reverse(post_ts), reverse(pre_ts)))
                res = xa_be_x64_lv_prepend_rewritten(rev_seq, l_cmov, tail_o, tail_l, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
                return [rem, nth(0, res), nth(1, res), nth(2, res)]
    else:
        return None

# True when `o0` unconditionally overwrites `r` after reading it (so `mov r, s` can substitute `s` even if `r` is live).
# local
def xa_be_x64_lv_mov_ovw_p(o0, o0_op, r):
    __xar_case_k = o0_op
    if al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 189):
        return al_bool(al_num_eq(nth(1, o0), r))
    elif al_equal(__xar_case_k, 145):
        return al_bool(al_num_eq(nth(2, o0), r))
    else:
        return None

# `mov r, s` peephole: fold `and r,m; cmp r,k; jcc` into `test s,m; jcc` (for k=0 or single-bit k=m) or
# `lea r,[s-k]; test r,m; jcc`, and substitute source `s` into `o0` when `r` dies or `o0` overwrites `r`.
def xa_be_x64_lv_rw_mov(ins, rem, o0, o0_op, l0, out, out_lives, lbl_to_bid, live_in_m, call_arity_m, ret_mask):
    r = nth(1, ins)
    s = nth(2, ins)
    if ((not al_num_eq(r, s)) and
        (not al_num_eq(r, 4)) and
        (not al_num_eq(r, 5)) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(s, 5)) and
        al_num_eq(o0_op, 31) and
        al_num_eq(nth(1, o0), r) and
        numberp(nth(2, o0)) and
        pairp(tail(out)) and
        pairp(tail(tail(out))) and
        al_truthy((
            lambda o1, o2, l1, l2:
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            xa_be_x64_lv_tgt_fl_dead_p(nth(2, o2), lbl_to_bid, live_in_m)
                                            if al_num_eq((l2 & 65536), 0)
                                            else None
                                        )
                                        if (al_equal(nth(1, o2), "e") or al_equal(nth(1, o2), "ne"))
                                        else None
                                    )
                                    if (al_num_eq(head(o2), 5) or al_num_eq(head(o2), 6))
                                    else None
                                )
                                if al_num_eq((l1 & al_wrap((1 << (r & 63)))), 0)
                                else None
                            )
                            if numberp(nth(2, o1))
                            else None
                        )
                        if al_num_eq(nth(1, o1), r)
                        else None
                    )
                    if al_num_eq(head(o1), 10)
                    else None
                )
        )(nth(1, out), nth(2, out), nth(1, out_lives), nth(2, out_lives)))):
        m = nth(2, o0)
        k = nth(2, nth(1, out))
        o2 = nth(2, out)
        l2 = nth(2, out_lives)
        tail_o = tail(tail(tail(out)))
        tail_l = tail(tail(tail(out_lives)))
        tok = (
            True
            if ((m >= 0) and (m <= 127))
            else (xa_be_x64_i32_fits(m) if (not al_num_eq(s, 0)) else None)
        )
        if (al_truthy(tok) and al_num_eq(k, 0)):
            nt = [13, s, m]
            lo2 = xa_be_x64_lv_step(o2, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            nlive = xa_be_x64_lv_step(nt, lo2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nt, cons(o2, tail_o)), cons(lo2, cons(l2, tail_l))]
        elif (al_truthy(tok) and (m > 0) and al_equal(k, m) and al_num_eq((m & al_wrap((m - 1))), 0)):
            nt = [13, s, m]
            nj = [head(o2), xa_be_x64_invert_cc(nth(1, o2)), nth(2, o2)]
            lo2 = xa_be_x64_lv_step(nj, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            nlive = xa_be_x64_lv_step(nt, lo2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nt, cons(nj, tail_o)), cons(lo2, cons(l2, tail_l))]
        elif ((m > 0) and (m <= 127) and al_num_eq((m & al_wrap((m + 1))), 0) and (k > 0) and (k <= m)):
            nlea = [14, r, s, al_wrap((0 - k))]
            ntst = [13, r, m]
            lo2 = xa_be_x64_lv_step(o2, l2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            ltst = xa_be_x64_lv_step(ntst, lo2, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            nlive = xa_be_x64_lv_step(nlea, ltst, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nlea, cons(ntst, cons(o2, tail_o))), cons(ltst, cons(lo2, cons(l2, tail_l)))]
        else:
            return None
    elif ((not al_num_eq(r, s)) and
        (not al_num_eq(r, 4)) and
        (not al_num_eq(r, 5)) and
        (not al_num_eq(s, 4)) and
        (not al_num_eq(s, 5)) and
        (al_num_eq((l0 & al_wrap((1 << (r & 63)))), 0) or
            al_truthy(xa_be_x64_lv_mov_ovw_p(o0, o0_op, r)))):
        nins = xa_be_x64_lv_rw_mov_subst(o0, o0_op, r, s, al_bool(al_num_eq((l0 & al_wrap((1 << (r & 63)))), 0)))
        if (nins is None):
            return None
        else:
            nlive = xa_be_x64_lv_step(nins, l0, lbl_to_bid, live_in_m, call_arity_m, ret_mask)
            return [rem, nlive, cons(nins, tail(out)), cons(l0, tail(out_lives))]
    else:
        return None

# Attempt to rewrite `o0` by substituting source `s` for `r` (when `r` is dead in `l0`, or `o0` overwrites `r`).
def xa_be_x64_lv_rw_mov_subst(o0, o0_op, r, s, r_dead_p):
    __xar_case_k = o0_op
    if al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13):
        if (al_truthy(r_dead_p) and al_num_eq(nth(1, o0), r)):
            return [o0_op, s, nth(2, o0)]
        else:
            return None
    elif al_equal(__xar_case_k, 31):
        if (al_truthy(r_dead_p) and
            al_num_eq(nth(1, o0), r) and
            (((nth(2, o0) >= 0) and (nth(2, o0) <= 127)) or
                ((not al_num_eq(s, 0)) and al_truthy(xa_be_x64_i32_fits(nth(2, o0)))))):
            return [13, s, nth(2, o0)]
        else:
            return None
    elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
        if (al_truthy(r_dead_p) and (al_num_eq(nth(1, o0), r) or al_num_eq(nth(2, o0), r))):
            return [
                o0_op,
                (s if al_num_eq(nth(1, o0), r) else nth(1, o0)),
                (s if al_num_eq(nth(2, o0), r) else nth(2, o0))
            ]
        else:
            return None
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        if (al_num_eq(nth(2, o0), r) and (al_truthy(r_dead_p) or al_num_eq(nth(1, o0), r))):
            return [o0_op, nth(1, o0), s, nth(3, o0)]
        else:
            return None
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        b = nth(2, o0)
        ix = nth(3, o0)
        if ((al_num_eq(b, r) or al_num_eq(ix, r)) and (al_truthy(r_dead_p) or al_num_eq(nth(1, o0), r))):
            nb = (s if al_num_eq(b, r) else b)
            nix = (s if al_num_eq(ix, r) else ix)
            t4 = tail(tail(tail(tail(o0))))
            if pairp(t4):
                return [o0_op, nth(1, o0), nb, nix, head(t4)]
            else:
                return [o0_op, nth(1, o0), nb, nix]
        else:
            return None
    elif al_equal(__xar_case_k, 148):
        b = nth(2, o0)
        ix = nth(3, o0)
        if ((al_num_eq(b, r) or al_num_eq(ix, r)) and (al_truthy(r_dead_p) or al_num_eq(nth(1, o0), r))):
            return [
                148,
                nth(1, o0),
                (s if al_num_eq(b, r) else b),
                (s if al_num_eq(ix, r) else ix),
                nth(4, o0),
                nth(5, o0)
            ]
        else:
            return None
    elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 248):
        b = nth(1, o0)
        ix = nth(2, o0)
        v = nth(3, o0)
        if (al_truthy(r_dead_p) and (al_num_eq(b, r) or al_num_eq(ix, r) or al_num_eq(v, r))):
            nb = (s if al_num_eq(b, r) else b)
            nix = (s if al_num_eq(ix, r) else ix)
            nv = (s if al_num_eq(v, r) else v)
            t4 = tail(tail(tail(tail(o0))))
            if pairp(t4):
                return [o0_op, nb, nix, nv, head(t4)]
            else:
                return [o0_op, nb, nix, nv]
        else:
            return None
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144):
        if (al_truthy(r_dead_p) and (al_num_eq(nth(1, o0), r) or al_num_eq(nth(3, o0), r))):
            return [
                o0_op,
                (s if al_num_eq(nth(1, o0), r) else nth(1, o0)),
                nth(2, o0),
                (s if al_num_eq(nth(3, o0), r) else nth(3, o0))
            ]
        else:
            return None
    elif al_equal(__xar_case_k, 142):
        if (al_truthy(r_dead_p) and al_num_eq(nth(1, o0), r)):
            return [142, s, nth(2, o0), nth(3, o0)]
        else:
            return None
    elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 37):
        if (al_truthy(r_dead_p) and al_num_eq(nth(2, o0), r) and (not al_num_eq(nth(1, o0), r))):
            return [o0_op, nth(1, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 189):
        if (al_num_eq(nth(2, o0), r) and (al_truthy(r_dead_p) or al_num_eq(nth(1, o0), r))):
            return [o0_op, nth(1, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139):
        if (al_truthy(r_dead_p) and al_num_eq(nth(2, o0), r) and (not al_num_eq(nth(1, o0), r))):
            return [o0_op, nth(1, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 77):
        if (al_num_eq(nth(2, o0), r) and (al_truthy(r_dead_p) or al_num_eq(nth(1, o0), r))):
            return [77, nth(1, o0), s, nth(3, o0)]
        else:
            return None
    elif al_equal(__xar_case_k, 76):
        if (al_truthy(r_dead_p) and al_num_eq(nth(3, o0), r) and (not al_num_eq(nth(2, o0), r))):
            return [76, nth(1, o0), nth(2, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 145):
        if (al_num_eq(nth(3, o0), r) and (al_truthy(r_dead_p) or al_num_eq(nth(2, o0), r))):
            return [145, nth(1, o0), nth(2, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 17):
        if (al_truthy(r_dead_p) and al_num_eq(nth(2, o0), r) and (not al_num_eq(s, 11))):
            return [17, nth(1, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 92):
        if (al_truthy(r_dead_p) and al_num_eq(nth(2, o0), r)):
            return [o0_op, nth(1, o0), s]
        else:
            return None
    elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 171):
        if (al_truthy(r_dead_p) and al_num_eq(nth(2, o0), r)):
            return [o0_op, nth(1, o0), s, nth(3, o0)]
        else:
            return None
    elif al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 151):
        if (al_truthy(r_dead_p) and al_num_eq(nth(1, o0), r)):
            return [o0_op, s, nth(2, o0), nth(3, o0)]
        else:
            return None
    else:
        return None

# Rewrite from the last block to the first, prepending each rewritten body once.
# Keep the accumulated suffix out of the block rewriter so its local folds cannot cross labels.
# local
def xa_be_x64_lv_emit_blks(blks, i, nb, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_m, acc):
    if (i < 0):
        return acc
    else:
        blk = al_vec_ref(blks, i)
        next = al_wrap((i + 1))
        ft_raw = (xa_be_x64_lv_get(live_in_m, next) if (al_truthy(blk[3]) and (next < nb)) else None)
        live_out = (0 if (ft_raw is None) else ft_raw)
        lbls = blk[1]
        nz_r = (
            (lambda v: (-1 if (v is None) else v))(nz_m.get(nth(1, head(lbls))))
            if ((not (nz_m is None)) and
                (i > 0) and
                (not al_truthy((al_vec_ref(blks, al_wrap((i - 1))))[3])) and
                pairp(lbls) and
                (tail(lbls) is None) and
                al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(lbls)))))
            else -1
        )
        rw_insts = xa_be_x64_lv_rewrite_blk(blk[2], live_out, None, None, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_r)
        return xa_be_x64_lv_emit_blks(blks, al_wrap((i - 1)), nb, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_m, xa_append_fast(lbls, xa_append_fast(rw_insts, acc)))

# Exact 17-bit (16 GPR + RFLAGS) backward liveness and dead-def/copy-retarget optimization over one function's IR,
# stripping unreferenced local labels inline (preserving `cold-first`), fast-pathing single-block leaf functions,
# seeding `mv-ret-p` so `raw-mv` and multi-return `no-tc` functions keep `rdx`/`rcx`/`r8` live at `ret`,
# and using pre-summarized O(1) block fixpoint sweeps for multi-block functions.
def xa_be_x64_liveness_opt_r3(ir_list, ref_m, cold_first, call_arity_m, safe_slot_min, mv_ret_p):
    if (ir_list is None):
        return ir_list
    else:
        sp = xa_be_x64_lv_split(ir_list, ref_m, cold_first, 0, None, None, None, mv_ret_p, None, {})
        blks_raw = nth(0, sp)
        lbl_to_bid = nth(1, sp)
        ret_mask = (61759 if al_truthy(nth(2, sp)) else 61497)
        if (blks_raw is None):
            return ir_list
        elif ((tail(blks_raw) is None) and (not al_truthy(al_at(head(blks_raw), 4)))):
            b0 = head(blks_raw)
            rev0 = b0[2]
            lop = (head(head(rev0)) if pairp(rev0) else -1)
            self_jmp = (
                (al_bool(al_num_eq(lop, 7)) or al_bool(al_num_eq(lop, 8))) and
                al_bool((nth(1, head(rev0)) in lbl_to_bid))
            )
            if (not al_truthy(self_jmp)):
                rw0 = xa_be_x64_lv_rewrite_blk(rev0, 0, None, None, lbl_to_bid, None, call_arity_m, ret_mask, safe_slot_min, -1)
                return xa_append_fast(b0[1], rw0)
            else:
                blks = xa_be_x64_lv_prep_blks(blks_raw, lbl_to_bid, call_arity_m, ret_mask, None)
                live_in_m = xa_be_x64_lv_solve(blks, 1)
                if (live_in_m is None):
                    return ir_list
                else:
                    return xa_be_x64_lv_emit_blks(blks, 0, 1, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, None, None)
        else:
            blks = xa_be_x64_lv_prep_blks(blks_raw, lbl_to_bid, call_arity_m, ret_mask, None)
            nb = al_len(blks)
            live_in_m = xa_be_x64_lv_solve(blks, nb)
            if (live_in_m is None):
                return ir_list
            else:
                nz_m = (xa_be_x64_lv_nz_lbls(blks, 0, nb, {}) if (nb > 1) else None)
                return xa_be_x64_lv_emit_blks(blks, al_wrap((nb - 1)), nb, lbl_to_bid, live_in_m, call_arity_m, ret_mask, safe_slot_min, nz_m, None)

# Backwards-compatible 5-argument liveness pass entry point (`mv-ret-p` inferred from TC ops only).
def xa_be_x64_liveness_opt_r2(ir_list, ref_m, cold_first, call_arity_m, safe_slot_min):
    return xa_be_x64_liveness_opt_r3(ir_list, ref_m, cold_first, call_arity_m, safe_slot_min, None)

# Backwards-compatible 4-argument liveness pass entry point (spill-cache promotion disabled).
def xa_be_x64_liveness_opt_ex(ir_list, ref_m, cold_first, call_arity_m):
    return xa_be_x64_liveness_opt_r2(ir_list, ref_m, cold_first, call_arity_m, None)

# Backwards-compatible 1-argument liveness pass entry point.
def xa_be_x64_liveness_opt(ir_list):
    return xa_be_x64_liveness_opt_ex(ir_list, None, None, None)

# Copy the unchanged run up to `stop` onto the reversed edited prefix, only when an edit needs it.
# local
def xa_be_x64_br_flush(xs, stop, acc):
    if al_eq(xs, stop):
        return acc
    else:
        return xa_be_x64_br_flush(tail(xs), stop, cons(head(xs), acc))

# Trim exposed fallthrough branches, sharing the untouched suffix. `prev` is the last emitted instruction,
# whether it lives in the pending original run or the already edited prefix.
# local
def xa_be_x64_br_clean_loop(xs, pending, prev, has_lj, acc):
    if (xs is None):
        return cons(xa_rev_prepend(acc, pending), has_lj)
    else:
        ins = head(xs)
        r1 = tail(xs)
        __xar_case_k = head(ins)
        if al_equal(__xar_case_k, 5):
            dst = nth(2, ins)
            if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, dst)):
                return xa_be_x64_br_clean_loop(r1, r1, prev, has_lj, xa_be_x64_br_flush(pending, xs, acc))
            elif (pairp(r1) and
                al_num_eq(caar(r1), 7) and
                al_truthy(xa_be_x64_peep_local_lbl_p(head(tail(head(r1))))) and
                al_truthy(xa_be_x64_peep_leading_lbl_p(tail(r1), dst))):
                dst2 = head(tail(head(r1)))
                rest = tail(r1)
                pre = xa_be_x64_br_flush(pending, xs, acc)
                if al_truthy(xa_be_x64_peep_leading_lbl_p(rest, dst2)):
                    return xa_be_x64_br_clean_loop(rest, rest, prev, has_lj, pre)
                else:
                    j = [5, xa_be_x64_invert_cc(head(tail(ins))), dst2]
                    return xa_be_x64_br_clean_loop(rest, rest, j, has_lj, cons(j, pre))
            else:
                return xa_be_x64_br_clean_loop(r1, pending, ins, has_lj, acc)
        elif al_equal(__xar_case_k, 7):
            dst = head(tail(ins))
            if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, dst)):
                return xa_be_x64_br_clean_loop(r1, r1, prev, has_lj, xa_be_x64_br_flush(pending, xs, acc))
            elif (pairp(prev) and
                al_num_eq(head(prev), 5) and
                al_truthy(xa_be_x64_peep_local_lbl_p(dst)) and
                al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(2, prev)))):
                j = [5, xa_be_x64_invert_cc(head(tail(prev))), dst]
                pre = xa_be_x64_br_flush(pending, xs, acc)
                return xa_be_x64_br_clean_loop(r1, r1, j, has_lj, cons(j, tail(pre)))
            else:
                return xa_be_x64_br_clean_loop(r1, pending, ins, (has_lj if al_truthy(has_lj) else xa_be_x64_peep_local_lbl_p(dst)), acc)
        else:
            return xa_be_x64_br_clean_loop(r1, pending, ins, has_lj, acc)

# Return `(cleaned-ir . has-local-jmp)` to let the caller skip stub analysis on straight-line code.
# local
def xa_be_x64_br_clean(ir):
    return xa_be_x64_br_clean_loop(ir, ir, None, None, None)

# Scan IR to count direct branch refs to local labels, detect fallthrough/aliased labels, and mark indirect targets.
def xa_be_x64_stub_scan(xs, prev_term_p, ref_cnt, fall_m, bad_m):
    if (xs is None):
        return [ref_cnt, fall_m, bad_m]
    else:
        ins = head(xs)
        r1 = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = nth(1, ins)
            next_lbl = (pairp(r1) and al_bool(al_num_eq(head(head(r1)), 0)))
            fm1 = (map_put(fall_m, l, True) if ((not al_truthy(prev_term_p)) or al_truthy(next_lbl)) else fall_m)
            return xa_be_x64_stub_scan(r1, None, ref_cnt, fm1, bad_m)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6):
            l = nth(2, ins)
            c = ref_cnt.get(l)
            return xa_be_x64_stub_scan(r1, None, map_put(ref_cnt, l, (1 if (c is None) else al_wrap((c + 1)))), fall_m, bad_m)
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8):
            l = nth(1, ins)
            c = ref_cnt.get(l)
            return xa_be_x64_stub_scan(r1, True, map_put(ref_cnt, l, (1 if (c is None) else al_wrap((c + 1)))), fall_m, bad_m)
        elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60):
            return xa_be_x64_stub_scan(r1, True, ref_cnt, fall_m, bad_m)
        elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
            return xa_be_x64_stub_scan(r1, None, ref_cnt, fall_m, map_put(bad_m, nth(2, ins), True))
        elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            return xa_be_x64_stub_scan(r1, None, ref_cnt, fall_m, map_put(bad_m, nth(1, ins), True))
        else:
            return xa_be_x64_stub_scan(r1, None, ref_cnt, fall_m, bad_m)

# Extract a 1..4-instruction straight-line stub body followed by `(7 tgt)`, returning `(cons body tgt)` or nil.
def xa_be_x64_stub_body(xs, k, acc):
    if (xs is None):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 7) and (k > 0)):
            return cons(reverse(acc), nth(1, ins))
        elif ((k >= 4) or
            al_num_eq(op, 0) or
            al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 9) or
            al_num_eq(op, 21) or
            al_num_eq(op, 51) or
            al_num_eq(op, 191) or
            al_num_eq(op, 59) or
            al_num_eq(op, 60) or
            al_num_eq(op, 75) or
            al_num_eq(op, 186)):
            return None
        else:
            return xa_be_x64_stub_body(tail(xs), al_wrap((k + 1)), cons(ins, acc))

# Find possible hoistable stubs before allocating the full reference and fallthrough tables.
# A stub must follow a terminator, cannot alias the next label, and ends in a local direct jump.
# local
def xa_be_x64_stub_candidates(xs, prev_term, keep_lbl, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        rest = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = head(tail(ins))
            sb = (
                xa_be_x64_stub_body(rest, 0, None)
                if (al_truthy(prev_term) and
                    al_truthy(xa_be_x64_peep_local_lbl_p(l)) and
                    (not al_equal(l, keep_lbl)))
                else None
            )
            dst = (tail(sb) if al_truthy(sb) else None)
            return xa_be_x64_stub_candidates(rest, None, keep_lbl, (
                cons(cons(l, sb), acc)
                if (al_truthy(sb) and
                    al_truthy(xa_be_x64_peep_local_lbl_p(dst)) and
                    (not al_equal(l, dst)) and
                    (not al_equal(dst, keep_lbl)))
                else acc
            ))
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60):
            return xa_be_x64_stub_candidates(rest, True, keep_lbl, acc)
        else:
            return xa_be_x64_stub_candidates(rest, None, keep_lbl, acc)

# Select stubs with one destination predecessor and neither fallthrough nor address-taken aliases.
# Process them in source order so conflicting candidates keep the original winner.
# local
def xa_be_x64_stub_collect(cands, ref_cnt, fall_m, bad_m, drop_m, redir_m, splice_m, used_m):
    if (cands is None):
        return [drop_m, redir_m, splice_m]
    else:
        entry = head(cands)
        ls = head(entry)
        sb = tail(entry)
        lt = tail(sb)
        sc = ref_cnt.get(ls)
        if ((not (sc is None)) and
            (sc >= 1) and
            al_equal(ref_cnt.get(lt), 1) and
            (not (ls in fall_m)) and
            (not (ls in bad_m)) and
            (not (ls in used_m)) and
            (not (lt in fall_m)) and
            (not (lt in bad_m)) and
            (not (lt in used_m))):
            return xa_be_x64_stub_collect(tail(cands), ref_cnt, fall_m, bad_m, map_put(drop_m, ls, True), map_put(redir_m, ls, lt), map_put(splice_m, lt, head(sb)), map_put(map_put(used_m, ls, True), lt, True))
        else:
            return xa_be_x64_stub_collect(tail(cands), ref_cnt, fall_m, bad_m, drop_m, redir_m, splice_m, used_m)

# Skip a dropped stub's instructions up through its terminating `(7 tgt)`.
def xa_be_x64_stub_skip(xs):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 7):
        return tail(xs)
    else:
        return xa_be_x64_stub_skip(tail(xs))

# Apply single-predecessor stub hoisting: drop hoisted stubs, redirect branches to `L_tgt`, and splice body at `L_tgt`.
def xa_be_x64_stub_rewrite(xs, drop_m, redir_m, splice_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 0) and (nth(1, ins) in drop_m)):
            return xa_be_x64_stub_rewrite(xa_be_x64_stub_skip(tail(xs)), drop_m, redir_m, splice_m, acc)
        elif (al_num_eq(op, 0) and (nth(1, ins) in splice_m)):
            return xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, xa_rev_prepend(splice_m.get(nth(1, ins)), cons(ins, acc)))
        elif ((al_num_eq(op, 5) or al_num_eq(op, 6)) and (nth(2, ins) in redir_m)):
            return xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, cons([op, nth(1, ins), redir_m.get(nth(2, ins))], acc))
        elif ((al_num_eq(op, 7) or al_num_eq(op, 8)) and (nth(1, ins) in redir_m)):
            return xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, cons([op, redir_m.get(nth(1, ins))], acc))
        else:
            return xa_be_x64_stub_rewrite(tail(xs), drop_m, redir_m, splice_m, cons(ins, acc))

# Collect branch/address references and the only label shapes that may need CFG cleanup.
# Keep candidate trampolines until all RIP-relative references are known, including forward ones.
# local
def xa_be_x64_ddb_index(xs, after_term, all_m, addr_m, dead, tramps):
    if (xs is None):
        return [all_m, addr_m, dead, tramps]
    else:
        ins = head(xs)
        rest = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = nth(1, ins)
            if al_truthy(xa_be_x64_peep_local_lbl_p(l)):
                next = (None if (rest is None) else head(rest))
                dst = (nth(1, next) if (pairp(next) and al_num_eq(head(next), 7)) else None)
                return xa_be_x64_ddb_index(rest, after_term, all_m, addr_m, (cons(l, dead) if (al_truthy(after_term) and (not (l in all_m))) else dead), (
                    map_put(tramps, l, dst)
                    if ((not (dst is None)) and al_truthy(xa_be_x64_peep_local_lbl_p(dst)) and (not al_equal(l, dst)))
                    else tramps
                ))
            else:
                return xa_be_x64_ddb_index(rest, None, all_m, addr_m, dead, tramps)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            l = (
                nth(2, ins)
                if (al_num_eq(op, 5) or al_num_eq(op, 6) or al_num_eq(op, 15) or al_num_eq(op, 16))
                else nth(1, ins)
            )
            loc_p = xa_be_x64_peep_local_lbl_p(l)
            all1 = (map_put(all_m, l, True) if (al_truthy(loc_p) and (not (l in all_m))) else all_m)
            addr1 = (
                map_put(addr_m, l, True)
                if (al_truthy(loc_p) and
                    (al_num_eq(op, 15) or al_num_eq(op, 16) or al_num_eq(op, 17) or al_num_eq(op, 47)) and
                    (not (l in addr_m)))
                else addr_m
            )
            dead1 = (
                cons(sym("unlabeled-dead"), dead)
                if (al_truthy(after_term) and ((dead is None) or (not al_eq(head(dead), sym("unlabeled-dead")))))
                else dead
            )
            return xa_be_x64_ddb_index(rest, (al_bool(al_num_eq(op, 7)) or al_bool(al_num_eq(op, 8))), all1, addr1, dead1, tramps)
        elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 75):
            return xa_be_x64_ddb_index(rest, True, all_m, addr_m, (
                cons(sym("unlabeled-dead"), dead)
                if (al_truthy(after_term) and ((dead is None) or (not al_eq(head(dead), sym("unlabeled-dead")))))
                else dead
            ), tramps)
        elif al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191):
            return xa_be_x64_ddb_index(rest, after_term, all_m, addr_m, dead, tramps)
        else:
            return xa_be_x64_ddb_index(rest, None, all_m, addr_m, (
                cons(sym("unlabeled-dead"), dead)
                if (al_truthy(after_term) and ((dead is None) or (not al_eq(head(dead), sym("unlabeled-dead")))))
                else dead
            ), tramps)

# xa-be-x64-ddb-index with each referenced fixnum label of `lo..hi` marked in slot `l - lo` of `sb` (filled in place)
# instead of `all-m`, which keeps every other referenced label; returns `(list all-m addr-m dead tramps sb)`.
# local
# !unique: sb: !i64-vec
def xa_be_x64_ddb_index_bs(xs, after_term, all_m, sb: list[int], lo: int, hi: int, addr_m, dead, tramps):
    if (xs is None):
        return [all_m, addr_m, dead, tramps, sb]
    else:
        ins = head(xs)
        rest = tail(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 0):
            l = nth(1, ins)
            if al_truthy(xa_be_x64_peep_local_lbl_p(l)):
                next = (None if (rest is None) else head(rest))
                dst = (nth(1, next) if (pairp(next) and al_num_eq(head(next), 7)) else None)
                dead1 = (
                    cons(l, dead)
                    if (al_truthy(after_term) and
                        (not al_truthy((
                            al_bool(al_num_eq(al_vec_ref(sb, al_wrap((l - lo))), 1))
                            if (numberp(l) and (l >= lo) and (l <= hi))
                            else al_bool((l in all_m))
                        ))))
                    else dead
                )
                return xa_be_x64_ddb_index_bs(rest, after_term, all_m, sb, lo, hi, addr_m, dead1, (
                    map_put(tramps, l, dst)
                    if ((not (dst is None)) and al_truthy(xa_be_x64_peep_local_lbl_p(dst)) and (not al_equal(l, dst)))
                    else tramps
                ))
            else:
                return xa_be_x64_ddb_index_bs(rest, None, all_m, sb, lo, hi, addr_m, dead, tramps)
        elif al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            l = (
                nth(2, ins)
                if (al_num_eq(op, 5) or al_num_eq(op, 6) or al_num_eq(op, 15) or al_num_eq(op, 16))
                else nth(1, ins)
            )
            term_p = (al_bool(al_num_eq(op, 7)) or al_bool(al_num_eq(op, 8)))
            dead1 = (
                cons(sym("unlabeled-dead"), dead)
                if (al_truthy(after_term) and ((dead is None) or (not al_eq(head(dead), sym("unlabeled-dead")))))
                else dead
            )
            addr_m1 = (
                (
                    map_put(addr_m, l, True)
                    if (al_truthy(xa_be_x64_peep_local_lbl_p(l)) and (not (l in addr_m)))
                    else addr_m
                )
                if (al_num_eq(op, 15) or al_num_eq(op, 16) or al_num_eq(op, 17) or al_num_eq(op, 47))
                else addr_m
            )
            if (numberp(l) and (l >= lo) and (l <= hi)):
                return xa_be_x64_ddb_index_bs(rest, term_p, all_m, i64_vec_set(sb, al_wrap((l - lo)), 1), lo, hi, addr_m1, dead1, tramps)
            else:
                return xa_be_x64_ddb_index_bs(rest, term_p, (
                    map_put(all_m, l, True)
                    if (al_truthy(xa_be_x64_peep_local_lbl_p(l)) and (not (l in all_m)))
                    else all_m
                ), sb, lo, hi, addr_m1, dead1, tramps)
        elif al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 75):
            return xa_be_x64_ddb_index_bs(rest, True, all_m, sb, lo, hi, addr_m, (
                cons(sym("unlabeled-dead"), dead)
                if (al_truthy(after_term) and ((dead is None) or (not al_eq(head(dead), sym("unlabeled-dead")))))
                else dead
            ), tramps)
        elif al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191):
            return xa_be_x64_ddb_index_bs(rest, after_term, all_m, sb, lo, hi, addr_m, dead, tramps)
        else:
            return xa_be_x64_ddb_index_bs(rest, None, all_m, sb, lo, hi, addr_m, (
                cons(sym("unlabeled-dead"), dead)
                if (al_truthy(after_term) and ((dead is None) or (not al_eq(head(dead), sym("unlabeled-dead")))))
                else dead
            ), tramps)

# Marks the fixnum labels of `ks` within `lo..hi` in `sb` (the jump-table seed labels of xa-be-x64-ddb-index-bs).
# local
# !unique: sb: !i64-vec, -> !i64-vec
def xa_be_x64_ddb_seed_bits(ks, sb: list[int], lo: int, hi: int) -> list[int]:
    if (ks is None):
        return sb
    elif al_truthy((lambda k: (numberp(k) and (al_bool((k >= lo)) and al_bool((k <= hi)))))(head(ks))):
        return xa_be_x64_ddb_seed_bits(tail(ks), i64_vec_set(sb, al_wrap((head(ks) - lo)), 1), lo, hi)
    else:
        return xa_be_x64_ddb_seed_bits(tail(ks), sb, lo, hi)

# xa-be-x64-ddb-unreferenced-p over the referenced set of xa-be-x64-ddb-index-bs (`sb` for `lo..hi`, else `refs`).
def xa_be_x64_ddb_unreferenced_bs_p(candidates, refs, sb, lo, hi):
    if (candidates is None):
        return None
    elif al_truthy((
        lambda c:
            al_bool((not al_truthy((
                al_bool(al_num_eq(al_vec_ref(sb, al_wrap((c - lo))), 1))
                if (numberp(c) and (c >= lo) and (c <= hi))
                else al_bool((c in refs))
            ))))
    )(head(candidates))):
        return True
    else:
        return xa_be_x64_ddb_unreferenced_bs_p(tail(candidates), refs, sb, lo, hi)

# If every candidate is referenced, no local block can trigger dead-block reachability.
# local
def xa_be_x64_ddb_unreferenced_p(candidates, refs):
    if (candidates is None):
        return None
    elif (not (head(candidates) in refs)):
        return True
    else:
        return xa_be_x64_ddb_unreferenced_p(tail(candidates), refs)

# True if any label in `lbls` is non-local or present in `root-m` (jump-table target or address-taken handler).
def xa_be_x64_ddb_root_lbls_p(lbls, root_m):
    if (lbls is None):
        return None
    elif al_truthy((
        lambda l:
            (al_bool((not al_truthy(xa_be_x64_peep_local_lbl_p(l)))) or al_bool((l in root_m)))
    )(nth(1, head(lbls)))):
        return True
    else:
        return xa_be_x64_ddb_root_lbls_p(tail(lbls), root_m)

# Seed BFS worklist and reachable `!map` with entry block 0 plus all non-local/data-ref/address-taken root blocks,
# then run `xa-be-x64-ddb-bfs` directly to keep `reach` uniquely owned (`!map`).
# !unique: reach: !map
def xa_be_x64_ddb_seed(blks, i, nb, root_m, l2b, work, reach: dict[Any, Any]):
    if (i >= nb):
        return xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach)
    elif (al_num_eq(i, 0) or al_truthy(xa_be_x64_ddb_root_lbls_p(al_at(al_vec_ref(blks, i), 1), root_m))):
        return xa_be_x64_ddb_seed(blks, al_wrap((i + 1)), nb, root_m, l2b, cons(i, work), map_put(reach, i, True))
    else:
        return xa_be_x64_ddb_seed(blks, al_wrap((i + 1)), nb, root_m, l2b, work, reach)

# Iterative BFS over local CFG edges computing the exact `!map` of reachable block ids.
# !unique: reach: !map
def xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach: dict[Any, Any]):
    if (work is None):
        return reach
    else:
        bid = head(work)
        b = al_vec_ref(blks, bid)
        return xa_be_x64_ddb_bfs_ins(al_at(b, 2), al_at(b, 3), al_wrap((bid + 1)), blks, nb, l2b, tail(work), reach)

# Walks one block's reversed instructions pushing unseen local branch/jump targets onto BFS `work` and `!map` `reach`.
# local
# !unique: reach: !map
def xa_be_x64_ddb_bfs_ins(rev_ins, ft_p, ft_id, blks, nb, l2b, work, reach: dict[Any, Any]):
    if (rev_ins is None):
        if (al_truthy(ft_p) and (ft_id < nb) and (not (ft_id in reach))):
            return xa_be_x64_ddb_bfs(blks, nb, l2b, cons(ft_id, work), map_put(reach, ft_id, True))
        else:
            return xa_be_x64_ddb_bfs(blks, nb, l2b, work, reach)
    else:
        ins = head(rev_ins)
        op = head(ins)
        tgt = (nth(2, ins) if (al_num_eq(op, 5) or al_num_eq(op, 6)) else (nth(1, ins) if (al_num_eq(op, 7) or al_num_eq(op, 8)) else None))
        tbid = (None if (tgt is None) else l2b.get(tgt))
        if ((not (tbid is None)) and (not (tbid in reach))):
            return xa_be_x64_ddb_bfs_ins(tail(rev_ins), ft_p, ft_id, blks, nb, l2b, cons(tbid, work), map_put(reach, tbid, True))
        else:
            return xa_be_x64_ddb_bfs_ins(tail(rev_ins), ft_p, ft_id, blks, nb, l2b, work, reach)

# Emit reachable blocks back into a flat x86-64 IR list, keeping any bare `(51)` alignment directive
# that `lv-split` separated immediately before a reachable block header.
def xa_be_x64_ddb_emit(blks, i, nb, reach, acc):
    if (i >= nb):
        return reverse(acc)
    elif (i in reach):
        b = al_vec_ref(blks, i)
        __th_1 = acc
        __th_2 = xa_rev_prepend(al_at(b, 1), __th_1)
        __th_3 = xa_rev_prepend(reverse(al_at(b, 2)), __th_2)
        return xa_be_x64_ddb_emit(blks, al_wrap((i + 1)), nb, reach, __th_3)
    elif ((al_wrap((i + 1)) < nb) and
        (al_wrap((i + 1)) in reach) and
        al_truthy((
            lambda b:
                (
                    al_bool((al_at(b, 1) is None)) and
                    (al_equal(al_at(b, 2), [[51]]) or al_equal(al_at(b, 2), [[191]]))
                )
        )(al_vec_ref(blks, i)))):
        return xa_be_x64_ddb_emit(blks, al_wrap((i + 1)), nb, reach, cons(head(al_at(al_vec_ref(blks, i), 2)), acc))
    else:
        return xa_be_x64_ddb_emit(blks, al_wrap((i + 1)), nb, reach, acc)

# Exclude address-taken trampoline labels and caller-supplied roots from threading.
# local
def xa_be_x64_ddb_prune_tramps(labels, root_m, tramps):
    if (labels is None):
        return tramps
    else:
        l = head(labels)
        return xa_be_x64_ddb_prune_tramps(tail(labels), root_m, (map_del(tramps, l) if (l in root_m) else tramps))

# Resolve local trampoline chain `L -> tramp-m[L] -> ...` with bounded fuel (safe on cycles).
def xa_be_x64_ddb_resolve(lbl, tramp_m, fuel):
    if ((fuel <= 0) or (not (lbl in tramp_m))):
        return lbl
    else:
        nxt = tramp_m.get(lbl)
        if al_equal(nxt, lbl):
            return lbl
        else:
            return xa_be_x64_ddb_resolve(nxt, tramp_m, al_wrap((fuel - 1)))

# Rewrite `(5/6 cc L)` and `(7/8 L)` through `tramp-m`, returning `(cons rewritten-ir changed-p)`.
def xa_be_x64_ddb_apply_tramps(xs, tramp_m, chg, acc):
    if (xs is None):
        return cons(reverse(acc), chg)
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 5) or al_num_eq(op, 6)) and (nth(2, ins) in tramp_m)):
            nt = xa_be_x64_ddb_resolve(nth(2, ins), tramp_m, 8)
            if al_equal(nt, nth(2, ins)):
                return xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, chg, cons(ins, acc))
            else:
                return xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, True, cons([op, nth(1, ins), nt], acc))
        elif ((al_num_eq(op, 7) or al_num_eq(op, 8)) and (nth(1, ins) in tramp_m)):
            nt = xa_be_x64_ddb_resolve(nth(1, ins), tramp_m, 8)
            if al_equal(nt, nth(1, ins)):
                return xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, chg, cons(ins, acc))
            else:
                return xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, True, cons([op, nt], acc))
        else:
            return xa_be_x64_ddb_apply_tramps(tail(xs), tramp_m, chg, cons(ins, acc))

# Thread empty local trampolines and remove unreachable local basic blocks (such as 0-indegree trampolines or dead
# exits left after branch folding, jump threading, shrink-wrapping, or external-tailcall rewrites) so ACR CFG
# verification sees no orphan roots and `xa-peephole-o2` leaves no dead trampoline blocks behind.
def xa_be_x64_drop_dead_blks(ir, ref0):
    if (ir is None):
        return ir
    else:
        r0 = ({} if (ref0 is None) else ref0)
        rg = xa_be_x64_peep_def_lbl_span(ir, 0, 0, None)
        bs_p = (al_bool((not (rg is None))) and al_bool((al_wrap((tail(rg) - head(rg))) <= 65535)))
        lo = (head(rg) if al_truthy(bs_p) else 0)
        hi = (tail(rg) if al_truthy(bs_p) else -1)
        idx = (
            xa_be_x64_ddb_index_bs(ir, None, r0, xa_be_x64_ddb_seed_bits((None if al_num_eq(al_len(r0), 0) else map_keys(r0)), ([0] * (al_wrap((al_wrap((hi - lo)) + 1)))), lo, hi), lo, hi, r0, None, {})
            if al_truthy(bs_p)
            else xa_be_x64_ddb_index(ir, None, r0, r0, None, {})
        )
        tm0 = nth(3, idx)
        tm = (
            tm0
            if al_num_eq(al_len(tm0), 0)
            else xa_be_x64_ddb_prune_tramps(map_keys(tm0), nth(1, idx), tm0)
        )
        tr = (cons(ir, None) if al_num_eq(al_len(tm), 0) else xa_be_x64_ddb_apply_tramps(ir, tm, None, None))
        ir1 = head(tr)
        if (not (al_truthy(tail(tr)) or
            al_truthy((
                xa_be_x64_ddb_unreferenced_bs_p(nth(2, idx), nth(0, idx), nth(4, idx), lo, hi)
                if al_truthy(bs_p)
                else xa_be_x64_ddb_unreferenced_p(nth(2, idx), nth(0, idx))
            )))):
            return ir1
        else:
            sp = xa_be_x64_lv_split(ir1, None, None, 0, None, None, None, None, None, {})
            blks_raw = nth(0, sp)
            l2b = nth(1, sp)
            if (blks_raw is None):
                return ir1
            else:
                blks = xa_air_list_to_vec(blks_raw)
                nb = al_len(blks)
                reach = xa_be_x64_ddb_seed(blks, 0, nb, nth(1, idx), l2b, None, {})
                if al_num_eq(al_len(reach), nb):
                    return ir1
                else:
                    return xa_be_x64_ddb_emit(blks, 0, nb, reach, None)

# Hoist single-predecessor cold edge stubs into their unique target blocks and collapse exposed fallthrough branches.
def xa_be_x64_post_lv_br_clean(ir, ref0, cold_first, counted_p):
    keep_lbl = (nth(1, cold_first) if (pairp(cold_first) and al_num_eq(head(cold_first), 0)) else None)
    bc1 = xa_be_x64_br_clean(ir)
    ir1 = head(bc1)
    cands = (xa_be_x64_stub_candidates(ir1, None, keep_lbl, None) if al_truthy(tail(bc1)) else None)
    ir2 = (
        ir1
        if (cands is None)
        else (
            lambda sc:
                (
                    lambda col:
                        (
                            ir1
                            if al_num_eq(al_len(nth(0, col)), 0)
                            else head(xa_be_x64_br_clean(xa_be_x64_stub_rewrite(ir1, nth(0, col), nth(1, col), nth(2, col), None)))
                        )
                )(xa_be_x64_stub_collect(cands, nth(0, sc), nth(1, sc), nth(2, sc), {}, {}, {}, {}))
        )(xa_be_x64_stub_scan(ir1, None, {}, {}, ref0))
    )
    return xa_be_x64_drop_dead_blks(ir2, (ref0 if (keep_lbl is None) else map_put(({} if (ref0 is None) else ref0), keep_lbl, True)))

# Mark an 8-byte aligned range `[off .. off + n - 8]` in `used-m` for dead stack-slot store analysis.
def xa_be_x64_dss_mark_span(off, n, used_m):
    if (n <= 0):
        return used_m
    else:
        return xa_be_x64_dss_mark_span(al_wrap((off + 8)), al_wrap((n - 8)), (used_m if (off in used_m) else map_put(used_m, off, True)))

# Mark the `[rbp - 8q]` save slot of one no-heap-regs header field `q` (`2..6`, `0` = none) in `used-m`.
# local
def xa_be_x64_dss_nhr_q(q, used_m):
    if ((q >= 2) and (q <= 6)):
        return map_put(used_m, al_wrap((0 - al_wrap((q << 3)))), True)
    else:
        return used_m

# Mark the `r12`/`r13` save slots a `push-i` no-heap-regs header `0x5A5A5A00 | (q12 << 4) | q13` declares: on an error
# trap rt_restore_heap_regs reloads `r12`/`r13` from them, so their saves stay live after the epilogue reload is folded.
# local
def xa_be_x64_dss_nhr_mark(h, used_m):
    if (numberp(h) and al_num_eq((h & -256), 1515870720)):
        return xa_be_x64_dss_nhr_q((h & 15), xa_be_x64_dss_nhr_q(((h >> 4) & 15), used_m))
    else:
        return used_m

# Scan IR for all read/address-taken `[rbp + off]` slots (including the no-heap-regs header save slots, see
# xa-be-x64-dss-nhr-mark); returns `'bail` if any negative-rbp address escapes or is unaligned.
def xa_be_x64_dss_scan(xs, used_m):
    if (xs is None):
        return used_m
    else:
        ins = head(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 20):
            return xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_nhr_mark(nth(1, ins), used_m))
        elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
            if al_num_eq(nth(2, ins), 5):
                off = nth(3, ins)
                if (off < 0):
                    if (not al_num_eq((off & 7), 0)):
                        return sym("bail")
                    else:
                        return xa_be_x64_dss_scan(tail(xs), (used_m if (off in used_m) else map_put(used_m, off, True)))
                else:
                    return xa_be_x64_dss_scan(tail(xs), used_m)
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 114):
            if (al_num_eq(nth(2, ins), 5) and (nth(3, ins) < 0)):
                if (not al_num_eq((nth(3, ins) & 7), 0)):
                    return sym("bail")
                else:
                    return xa_be_x64_dss_scan(tail(xs), map_put(used_m, nth(3, ins), True))
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 171):
            if (al_num_eq(nth(2, ins), 5) and (nth(3, ins) < 0)):
                if (not al_num_eq((nth(3, ins) & 7), 0)):
                    return sym("bail")
                else:
                    return xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(3, ins), 16, used_m))
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 127):
            if (al_num_eq(nth(2, ins), 5) and (nth(3, ins) < 0)):
                if (not al_num_eq((nth(3, ins) & 7), 0)):
                    return sym("bail")
                else:
                    return xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(3, ins), 32, used_m))
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 151):
            if (al_num_eq(nth(1, ins), 5) and (nth(2, ins) < 0)):
                if (not al_num_eq((nth(2, ins) & 7), 0)):
                    return sym("bail")
                else:
                    return xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(2, ins), 16, used_m))
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 128):
            if (al_num_eq(nth(1, ins), 5) and (nth(2, ins) < 0)):
                if (not al_num_eq((nth(2, ins) & 7), 0)):
                    return sym("bail")
                else:
                    return xa_be_x64_dss_scan(tail(xs), xa_be_x64_dss_mark_span(nth(2, ins), 32, used_m))
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 115):
            if (al_num_eq(nth(1, ins), 5) and (nth(2, ins) < 0)):
                if (not al_num_eq((nth(2, ins) & 7), 0)):
                    return sym("bail")
                else:
                    return xa_be_x64_dss_scan(tail(xs), map_put(used_m, nth(2, ins), True))
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 148):
            if (al_num_eq(nth(2, ins), 5) and ((nth(3, ins) if al_num_eq(op, 14) else nth(5, ins)) < 0)):
                return sym("bail")
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
            if al_num_eq(nth(2, ins), 5):
                return sym("bail")
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 248) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
            if al_num_eq(nth(1, ins), 5):
                return sym("bail")
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 210):
            if (al_num_eq(nth(2, ins), 5) or al_num_eq(nth(3, ins), 5)):
                return sym("bail")
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        elif al_equal(__xar_case_k, 211):
            if (al_num_eq(nth(1, ins), 5) or al_num_eq(nth(2, ins), 5)):
                return sym("bail")
            else:
                return xa_be_x64_dss_scan(tail(xs), used_m)
        else:
            return xa_be_x64_dss_scan(tail(xs), used_m)

# Drop stores `(3 5 off r)` / `(142 5 off imm)` to raw/tmp slots strictly below `gc-floor` that are never read.
def xa_be_x64_dss_filter(xs, gc_floor, safe_slot_min, used_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 3) or al_num_eq(op, 142)) and
            al_num_eq(nth(1, ins), 5) and
            al_truthy((
                lambda off:
                    (
                        al_bool((off < gc_floor)) and
                        (al_bool((off >= safe_slot_min)) and al_bool((not (off in used_m))))
                    )
            )(nth(2, ins)))):
            return xa_be_x64_dss_filter(tail(xs), gc_floor, safe_slot_min, used_m, acc)
        else:
            return xa_be_x64_dss_filter(tail(xs), gc_floor, safe_slot_min, used_m, cons(ins, acc))

# Eliminate dead stores to non-GC raw/scratch stack slots (`off < gc-floor`, `off >= safe-slot-min`) with zero reads.
def xa_be_x64_dead_slot_stores(ir, fr, safe_slot_min, has_fp_get_p):
    gc_floor = (
        al_wrap((-8 - al_wrap((8 * xa_be_x64_fr_n_tot(fr)))))
        if al_truthy(xa_be_x64_fr_counted_p(fr))
        else -8
    )
    if (al_truthy(has_fp_get_p) or
        al_truthy(xa_be_x64_fr_frameless_p(fr)) or
        (safe_slot_min >= gc_floor) or
        (al_wrap((0 - xa_be_x64_fr_tot_bytes(fr))) >= gc_floor)):
        return ir
    else:
        used_m = xa_be_x64_dss_scan(ir, {})
        if (al_eq(used_m, sym("bail")) or
            (not al_truthy(xa_be_x64_dss_any_dead_p(ir, gc_floor, safe_slot_min, used_m)))):
            return ir
        else:
            return xa_be_x64_dss_filter(ir, gc_floor, safe_slot_min, used_m, None)

# True when some store of `xs` is one `xa-be-x64-dss-filter` drops (so a function without any keeps its list).
def xa_be_x64_dss_any_dead_p(xs, gc_floor, safe_slot_min, used_m):
    if (xs is None):
        return None
    elif al_truthy((
        lambda ins:
            (
                lambda op:
                    (
                        (
                            (
                                lambda off:
                                    (
                                        al_bool((off < gc_floor)) and
                                        (al_bool((off >= safe_slot_min)) and al_bool((not (off in used_m))))
                                    )
                            )(nth(2, ins))
                            if al_num_eq(nth(1, ins), 5)
                            else None
                        )
                        if (al_num_eq(op, 3) or al_num_eq(op, 142))
                        else None
                    )
            )(head(ins))
    )(head(xs))):
        return True
    else:
        return xa_be_x64_dss_any_dead_p(tail(xs), gc_floor, safe_slot_min, used_m)

# Drop every lea fact `(d . (s . disp))` of alist `lm` that defines or reads register `r`.
def xa_be_x64_lcse_kill(lm, r, acc):
    if (lm is None):
        return acc
    elif (al_num_eq(head(head(lm)), r) or al_num_eq(head(tail(head(lm))), r)):
        return xa_be_x64_lcse_kill(tail(lm), r, acc)
    else:
        return xa_be_x64_lcse_kill(tail(lm), r, cons(head(lm), acc))

# One pre-scan for the post-forward passes: returns `(list has-align16 lea-cse-worth jmp-targets)`, where
# lea-cse-worth is true once `n` register-based `lea d, [s + disp]` (d != s, the only shape `xa-be-x64-lea-cse`
# drops) have been seen and jmp-targets maps every label an unconditional `(7 L)` targets.
def xa_be_x64_ll_prescan(xs, n, a16, jm):
    if (xs is None):
        return [a16, al_bool((n <= 0)), jm]
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 7):
            return xa_be_x64_ll_prescan(tail(xs), n, a16, map_put(jm, nth(1, ins), True))
        elif (al_num_eq(op, 51) or al_num_eq(op, 191)):
            return xa_be_x64_ll_prescan(tail(xs), n, True, jm)
        elif (al_num_eq(op, 14) and
            (not al_num_eq(nth(1, ins), nth(2, ins))) and
            (not al_num_eq(nth(2, ins), 4)) and
            (not al_num_eq(nth(2, ins), 5))):
            return xa_be_x64_ll_prescan(tail(xs), al_wrap((n - 1)), a16, jm)
        else:
            return xa_be_x64_ll_prescan(tail(xs), n, a16, jm)

# Forward redundant-`lea` elimination over the peepholed IR: `lea d, [s + disp]` is dropped when d already holds
# exactly s + disp (the same lea executed earlier on every path, with neither d nor s written since). Facts survive
# fallthrough-only labels and the fallthrough of a jcc, and are dropped at referenced labels, unconditional
# transfers, calls and any instruction whose GPR writes are not known exactly.
def xa_be_x64_lea_cse(xs, ref, lm, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        r1 = tail(xs)
        if (al_num_eq(op, 1) or al_num_eq(op, 2) or al_num_eq(op, 4)):
            return xa_be_x64_lea_cse(r1, ref, (lm if (lm is None) else xa_be_x64_lcse_kill(lm, nth(1, ins), None)), cons(ins, acc))
        elif al_num_eq(op, 3):
            return xa_be_x64_lea_cse(r1, ref, lm, cons(ins, acc))
        elif al_num_eq(op, 0):
            return xa_be_x64_lea_cse(r1, ref, (
                None
                if ((nth(1, ins) in ref) or (not al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, ins)))))
                else lm
            ), cons(ins, acc))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, 5) or al_equal(__xar_k, 6) or al_equal(__xar_k, 10) or al_equal(__xar_k, 13) or al_equal(__xar_k, 22) or al_equal(__xar_k, 28) or al_equal(__xar_k, 51) or al_equal(__xar_k, 191) or al_equal(__xar_k, 91) else None))(op)):
            return xa_be_x64_lea_cse(r1, ref, lm, cons(ins, acc))
        elif al_num_eq(op, 14):
            d = nth(1, ins)
            b = nth(2, ins)
            disp = nth(3, ins)
            if ((not al_num_eq(d, b)) and
                (not al_num_eq(b, 4)) and
                (not al_num_eq(b, 5)) and
                al_truthy((
                    lambda h:
                        (pairp(h) and (al_bool(al_num_eq(head(h), b)) and al_equal(tail(h), disp)))
                )(xa_be_x64_peep_al_get(d, lm)))):
                return xa_be_x64_lea_cse(r1, ref, lm, acc)
            elif (al_num_eq(d, b) or al_num_eq(b, 4) or al_num_eq(b, 5) or al_num_eq(d, 4) or al_num_eq(d, 5)):
                return xa_be_x64_lea_cse(r1, ref, xa_be_x64_lcse_kill(lm, d, None), cons(ins, acc))
            else:
                return xa_be_x64_lea_cse(r1, ref, cons(cons(d, cons(b, disp)), xa_be_x64_lcse_kill(lm, d, None)), cons(ins, acc))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, 39) or al_equal(__xar_k, 41) or al_equal(__xar_k, 43) or al_equal(__xar_k, 45) or al_equal(__xar_k, 188) or al_equal(__xar_k, 190) or al_equal(__xar_k, 248) or al_equal(__xar_k, 71) or al_equal(__xar_k, 96) or al_equal(__xar_k, 98) or al_equal(__xar_k, 107) or al_equal(__xar_k, 115) or al_equal(__xar_k, 122) or al_equal(__xar_k, 128) or al_equal(__xar_k, 136) or al_equal(__xar_k, 142) or al_equal(__xar_k, 144) or al_equal(__xar_k, 150) or al_equal(__xar_k, 151) else None))(op)):
            return xa_be_x64_lea_cse(r1, ref, lm, cons(ins, acc))
        elif (al_truthy(xa_be_x64_peep_single_gpr_def_p(op)) or al_num_eq(op, 163)):
            return xa_be_x64_lea_cse(r1, ref, (lm if (lm is None) else xa_be_x64_lcse_kill(lm, nth(1, ins), None)), cons(ins, acc))
        elif (al_num_eq(op, 76) or al_num_eq(op, 140) or al_num_eq(op, 145)):
            return xa_be_x64_lea_cse(r1, ref, (lm if (lm is None) else xa_be_x64_lcse_kill(lm, nth(2, ins), None)), cons(ins, acc))
        elif al_truthy((lambda __xar_k: (True if al_equal(__xar_k, 79) or al_equal(__xar_k, 81) or al_equal(__xar_k, 82) or al_equal(__xar_k, 83) or al_equal(__xar_k, 85) or al_equal(__xar_k, 86) or al_equal(__xar_k, 87) or al_equal(__xar_k, 88) or al_equal(__xar_k, 89) or al_equal(__xar_k, 90) or al_equal(__xar_k, 92) or al_equal(__xar_k, 94) or al_equal(__xar_k, 95) or al_equal(__xar_k, 97) or al_equal(__xar_k, 99) or al_equal(__xar_k, 100) or al_equal(__xar_k, 101) or al_equal(__xar_k, 102) or al_equal(__xar_k, 105) or al_equal(__xar_k, 106) or al_equal(__xar_k, 108) or al_equal(__xar_k, 109) or al_equal(__xar_k, 110) or al_equal(__xar_k, 111) or al_equal(__xar_k, 112) or al_equal(__xar_k, 113) or al_equal(__xar_k, 114) or al_equal(__xar_k, 116) or al_equal(__xar_k, 117) or al_equal(__xar_k, 118) or al_equal(__xar_k, 119) or al_equal(__xar_k, 121) or al_equal(__xar_k, 123) or al_equal(__xar_k, 124) or al_equal(__xar_k, 125) or al_equal(__xar_k, 126) or al_equal(__xar_k, 127) or al_equal(__xar_k, 129) or al_equal(__xar_k, 130) or al_equal(__xar_k, 131) or al_equal(__xar_k, 133) or al_equal(__xar_k, 134) or al_equal(__xar_k, 152) or al_equal(__xar_k, 153) or al_equal(__xar_k, 154) or al_equal(__xar_k, 155) or al_equal(__xar_k, 156) or al_equal(__xar_k, 157) or al_equal(__xar_k, 158) or al_equal(__xar_k, 159) or al_equal(__xar_k, 160) or al_equal(__xar_k, 161) or al_equal(__xar_k, 162) or al_equal(__xar_k, 164) or al_equal(__xar_k, 165) or al_equal(__xar_k, 166) or al_equal(__xar_k, 167) or al_equal(__xar_k, 168) or al_equal(__xar_k, 169) or al_equal(__xar_k, 170) or al_equal(__xar_k, 171) or al_equal(__xar_k, 172) or al_equal(__xar_k, 173) or al_equal(__xar_k, 174) or al_equal(__xar_k, 175) or al_equal(__xar_k, 176) or al_equal(__xar_k, 179) or al_equal(__xar_k, 180) or al_equal(__xar_k, 181) or al_equal(__xar_k, 184) or al_equal(__xar_k, 185) or al_equal(__xar_k, 192) or al_equal(__xar_k, 193) or al_equal(__xar_k, 194) or al_equal(__xar_k, 195) or al_equal(__xar_k, 196) or al_equal(__xar_k, 197) or al_equal(__xar_k, 198) or al_equal(__xar_k, 199) or al_equal(__xar_k, 200) or al_equal(__xar_k, 201) or al_equal(__xar_k, 202) or al_equal(__xar_k, 203) or al_equal(__xar_k, 204) or al_equal(__xar_k, 205) or al_equal(__xar_k, 206) or al_equal(__xar_k, 208) or al_equal(__xar_k, 209) or al_equal(__xar_k, 210) or al_equal(__xar_k, 211) or al_equal(__xar_k, 212) or al_equal(__xar_k, 213) or al_equal(__xar_k, 214) or al_equal(__xar_k, 215) or al_equal(__xar_k, 216) or al_equal(__xar_k, 217) or al_equal(__xar_k, 218) or al_equal(__xar_k, 219) or al_equal(__xar_k, 220) or al_equal(__xar_k, 221) or al_equal(__xar_k, 222) or al_equal(__xar_k, 223) or al_equal(__xar_k, 224) or al_equal(__xar_k, 225) or al_equal(__xar_k, 226) else None))(op)):
            return xa_be_x64_lea_cse(r1, ref, lm, cons(ins, acc))
        else:
            return xa_be_x64_lea_cse(r1, ref, None, cons(ins, acc))

# True for the condition codes `xa-be-x64-invert-cc` accepts (integer and overflow/sign flags; never parity).
def xa_be_x64_invertible_cc_p(cc):
    return (
        stringp(cc) and
        (
            al_equal(cc, "e") or
            (
                al_equal(cc, "ne") or
                (
                    al_equal(cc, "l") or
                    (
                        al_equal(cc, "ge") or
                        (
                            al_equal(cc, "le") or
                            (
                                al_equal(cc, "g") or
                                (
                                    al_equal(cc, "b") or
                                    (
                                        al_equal(cc, "ae") or
                                        (
                                            al_equal(cc, "be") or
                                            (
                                                al_equal(cc, "a") or
                                                (al_equal(cc, "o") or (al_equal(cc, "no") or (al_equal(cc, "s") or al_equal(cc, "ns"))))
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

# True for straight-line ops a moved or duplicated loop test or return block may contain: anything but a label,
# branch, call, return, pause, syscall, data or alignment directive.
def xa_be_x64_rot_plain_op_p(op):
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 46) or al_equal(__xar_case_k, 47) or al_equal(__xar_case_k, 48) or al_equal(__xar_case_k, 49) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 53) or al_equal(__xar_case_k, 59) or al_equal(__xar_case_k, 60) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 186):
        return None
    else:
        return True

# Parse a loop-header test right after its label: 1..12 straight-line instructions, one `(5 cc E)` exit with an
# invertible integer cc to a local label, then the body's local label `(0 B1)`. Returns
# `(list rev-code cc E B1 rest)` (rest follows the `(0 B1)`), or nil.
def xa_be_x64_rot_hdr(xs, k, acc):
    if ((xs is None) or (k > 12)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 5) and
            (k > 0) and
            al_truthy(xa_be_x64_invertible_cc_p(nth(1, ins))) and
            al_truthy(xa_be_x64_peep_local_lbl_p(nth(2, ins))) and
            pairp(tail(xs)) and
            al_num_eq(head(head(tail(xs))), 0) and
            al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(tail(xs))))) and
            (not al_equal(nth(1, head(tail(xs))), nth(2, ins)))):
            return [acc, nth(1, ins), nth(2, ins), nth(1, head(tail(xs))), tail(tail(xs))]
        elif al_truthy(xa_be_x64_rot_plain_op_p(op)):
            return xa_be_x64_rot_hdr(tail(xs), al_wrap((k + 1)), cons(ins, acc))
        else:
            return None

# Scan the hot remainder `xs` (stopping at `cold-first`) for the LAST unconditional back edge `(7 h)`, counting
# calls before it. Returns `(list idx calls-before)` for that jump, or nil when there is none.
def xa_be_x64_rot_last_back(xs, h, cold_first, i, calls, best):
    if ((xs is None) or
        (pairp(cold_first) and
            al_eq(head(head(xs)), head(cold_first)) and
            al_equal(head(xs), cold_first))):
        return best
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 7) and al_equal(nth(1, ins), h)):
            return xa_be_x64_rot_last_back(tail(xs), h, cold_first, al_wrap((i + 1)), calls, [i, calls])
        elif (al_num_eq(op, 9) or al_num_eq(op, 59)):
            return xa_be_x64_rot_last_back(tail(xs), h, cold_first, al_wrap((i + 1)), al_wrap((calls + 1)), best)
        else:
            return xa_be_x64_rot_last_back(tail(xs), h, cold_first, al_wrap((i + 1)), calls, best)

# Split `xs` after `n` elements, returning `(cons reversed-prefix suffix)`.
def xa_be_x64_rot_split(xs, n, acc):
    if ((n <= 0) or (xs is None)):
        return cons(acc, xs)
    else:
        return xa_be_x64_rot_split(tail(xs), al_wrap((n - 1)), cons(head(xs), acc))

# True when the last emitted instruction `(car acc)` can fall through into what follows it.
def xa_be_x64_rot_falls_p(acc):
    if (acc is None):
        return True
    else:
        op = head(head(acc))
        return al_bool((not (al_num_eq(op, 7) or al_num_eq(op, 8) or al_num_eq(op, 21) or al_num_eq(op, 60))))

# Turn the reversed loop body `rev` into forward order, replacing every other latch `(7 h)` by the inverted test copy
# `test; j!cc B1; jmp E` (`rtest` is the reversed test code), so no iteration pays a jump to the bottom test plus the
# jump back.
def xa_be_x64_rot_latches(rev, h, rtest, inv_cc, b1, e_lbl, acc):
    if (rev is None):
        return acc
    elif (al_num_eq(head(head(rev)), 7) and al_equal(nth(1, head(rev)), h)):
        return xa_be_x64_rot_latches(tail(rev), h, rtest, inv_cc, b1, e_lbl, xa_rev_prepend(rtest, cons([5, inv_cc, b1], cons([7, e_lbl], acc))))
    else:
        return xa_be_x64_rot_latches(tail(rev), h, rtest, inv_cc, b1, e_lbl, cons(head(rev), acc))

# Rotate aligned loops of the forward-peepholed IR (before liveness) so their exit test sits at the bottom:
#   [P] (51) H: test; jcc E; B1: body; jmp H          ->  [P] [jmp H] (51) B1: body; H: test; j!cc B1; jmp E
# Every CFG edge is kept (H's exit and fallthrough edges become the inverted jcc and the explicit jmp E; the old
# fallthrough into H becomes jmp H), so the back-edge jmp disappears from every iteration and the 16-byte padding
# now follows an unconditional jump instead of executing on loop entry. Other latches `jmp H` inside the body get
# their own copy of a test of at most 6 instructions (`test; j!cc B1; jmp E`). Loops whose body (up to the last back
# edge) contains a call are not rotated and lose their alignment padding, which only costs NOPs there. Only the hot
# region (before `cold-first`) is searched for back edges. Returns `(cons ir referenced-label-map)`.
def xa_be_x64_rotate_loops(xs, ref, cold_first, acc):
    if (xs is None):
        return cons(reverse(acc), ref)
    elif (al_num_eq(head(head(xs)), 51) and
        pairp(tail(xs)) and
        al_num_eq(head(head(tail(xs))), 0) and
        al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(tail(xs)))))):
        h = nth(1, head(tail(xs)))
        hdr = xa_be_x64_rot_hdr(tail(tail(xs)), 0, None)
        scan_from = (tail(tail(xs)) if (hdr is None) else nth(4, hdr))
        lb = xa_be_x64_rot_last_back(scan_from, h, cold_first, 0, 0, None)
        if ((not (lb is None)) and (nth(1, lb) > 0)):
            return xa_be_x64_rotate_loops(tail(xs), ref, cold_first, acc)
        elif ((hdr is None) or (lb is None)):
            return xa_be_x64_rotate_loops(tail(xs), ref, cold_first, cons(head(xs), acc))
        else:
            cc = nth(1, hdr)
            e_lbl = nth(2, hdr)
            b1 = nth(3, hdr)
            sp = xa_be_x64_rot_split(nth(4, hdr), nth(0, lb), None)
            tail_2 = tail(tail(sp))
            acc1 = (cons([7, h], acc) if al_truthy(xa_be_x64_rot_falls_p(acc)) else acc)
            acc2 = cons([0, b1], cons([51], acc1))
            inv = xa_be_x64_invert_cc(cc)
            body = (
                reverse(head(sp))
                if al_truthy(xa_be_x64_list_longer_p(nth(0, hdr), 6))
                else xa_be_x64_rot_latches(head(sp), h, nth(0, hdr), inv, b1, e_lbl, None)
            )
            moved = cons([0, h], xa_rev_prepend(nth(0, hdr), cons([5, inv, b1], cons([7, e_lbl], tail_2))))
            return xa_be_x64_rotate_loops(xa_append_fast(body, moved), map_put(ref, b1, True), cold_first, acc2)
    else:
        return xa_be_x64_rotate_loops(tail(xs), ref, cold_first, cons(head(xs), acc))

# True when list `xs` has more than `n` elements (stops after n + 1).
def xa_be_x64_list_longer_p(xs, n):
    if (xs is None):
        return None
    elif (n <= 0):
        return True
    else:
        return xa_be_x64_list_longer_p(tail(xs), al_wrap((n - 1)))

# True when inverted loop body starting at `xs` reaches back-edge `(7 h)` within `k` ops without calls or indirect jumps.
# local
def xa_be_x64_tight_b1_p(xs, h, k):
    if ((xs is None) or (k <= 0)):
        return None
    elif (al_num_eq(head(head(xs)), 7) and al_equal(nth(1, head(xs)), h)):
        return True
    elif al_truthy((
        lambda op:
            (al_bool(al_num_eq(op, 9)) or (al_bool(al_num_eq(op, 59)) or al_bool(al_num_eq(op, 60))))
    )(head(head(xs)))):
        return None
    else:
        return xa_be_x64_tight_b1_p(tail(xs), h, al_wrap((k - 1)))

# Replace each hot back-edge `jmp H` to a collected unaligned loop header by a copy of H's test that branches back
# into the body: `H-test; j!cc B1; jmp E` (loop inversion by duplication), aligning tight `B1` bodies to 16 bytes.
def xa_be_x64_dup_back_edges(xs, hdrs, seen, cold_first, in_cold, acc, ref):
    if (xs is None):
        return cons(reverse(acc), ref)
    else:
        ins = head(xs)
        op = head(ins)
        cold1 = (
            in_cold
            if al_truthy(in_cold)
            else (pairp(cold_first) and (al_eq(head(ins), head(cold_first)) and al_equal(ins, cold_first)))
        )
        if al_truthy(cold1):
            return cons(xa_rev_prepend(acc, xs), ref)
        elif (al_num_eq(op, 0) and (nth(1, ins) in hdrs)):
            lbl = nth(1, ins)
            b1 = nth(3, hdrs.get(lbl))
            s0 = map_put(seen, lbl, True)
            s1 = (
                s0
                if ((sym("no-align") in s0) or al_eq(s0.get(b1), True))
                else map_put(s0, b1, cons(sym("b1"), lbl))
            )
            return xa_be_x64_dup_back_edges(tail(xs), hdrs, s1, cold_first, cold1, cons(ins, acc), ref)
        elif (al_num_eq(op, 0) and
            pairp(seen.get(nth(1, ins))) and
            al_eq(head(seen.get(nth(1, ins))), sym("b1")) and
            (not (pairp(acc) and (al_num_eq(head(head(acc)), 51) or al_num_eq(head(head(acc)), 191)))) and
            al_truthy(xa_be_x64_tight_b1_p(tail(xs), tail(seen.get(nth(1, ins))), 64))):
            return xa_be_x64_dup_back_edges(tail(xs), hdrs, seen, cold_first, cold1, cons(ins, cons([51], acc)), ref)
        elif (al_num_eq(op, 7) and (not al_truthy(cold1)) and al_eq(seen.get(nth(1, ins)), True)):
            h = hdrs.get(nth(1, ins))
            b1 = nth(3, h)
            acc1 = cons([7, nth(2, h)], cons([5, xa_be_x64_invert_cc(nth(1, h)), b1], xa_append_fast(nth(0, h), acc)))
            return xa_be_x64_dup_back_edges(tail(xs), hdrs, seen, cold_first, cold1, acc1, map_put(ref, b1, True))
        else:
            return xa_be_x64_dup_back_edges(tail(xs), hdrs, seen, cold_first, cold1, cons(ins, acc), ref)

# One walk collecting both halves of the layout pass's label survey: `label -> (list rev-code cc E B1)` for unaligned
# loop-header candidates (a local label some `jmp` targets, per `jm`, whose block is a 1..6 instruction straight-line
# test, one invertible `jcc E`, then the body label B1) and `label -> code` for every local label whose block is a
# small return block (a local label followed by at most 4 straight-line instructions and `ret`, the `ret`
# included). Headers stop at `cold-first` (rotation never moves cold code); return
# blocks span the whole list and are collected for all local labels, not only the jmp-targeted ones, because header
# duplication grows the jump-target set with the header exits and must not pay a second traversal to see them.
# Back-edge duplication only rewrites `jmp H` edges, which `xa-be-x64-ret-body` already refuses, so no return block
# it collected here changes and none appears. Returns `(hdrs . rets)`.
# local
def xa_be_x64_hdr_ret_scan(xs, cold_first, prev_op: int, in_cold, jm, hdrs, rets):
    if (xs is None):
        return cons(hdrs, rets)
    else:
        ins = head(xs)
        cold1 = (
            in_cold
            if al_truthy(in_cold)
            else (pairp(cold_first) and (al_eq(head(ins), head(cold_first)) and al_equal(ins, cold_first)))
        )
        if (al_num_eq(head(ins), 0) and al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, ins)))):
            lbl = nth(1, ins)
            tgt_p = al_bool((lbl in jm))
            hdr = (
                None
                if (al_truthy(cold1) or al_num_eq(prev_op, 51) or (not al_truthy(tgt_p)))
                else xa_be_x64_rot_hdr(tail(xs), 0, None)
            )
            body = xa_be_x64_ret_body(tail(xs), 0, None)
            return xa_be_x64_hdr_ret_scan(tail(xs), cold_first, 0, cold1, jm, (
                map_put(hdrs, lbl, [nth(0, hdr), nth(1, hdr), nth(2, hdr), nth(3, hdr)])
                if ((not (hdr is None)) and (not al_truthy(xa_be_x64_list_longer_p(nth(0, hdr), 6))))
                else hdrs
            ), (rets if (body is None) else map_put(rets, lbl, body)))
        else:
            return xa_be_x64_hdr_ret_scan(tail(xs), cold_first, head(ins), cold1, jm, hdrs, rets)

# Keep only the surveyed return blocks whose label some `jmp` targets (per `jm`): the set xa-be-x64-dup-ret-jumps
# may copy, so no edge is lost by duplicating a block that only ends a function path.
# local
def xa_be_x64_rets_for_tgts(ks, rets, jm, m):
    if (ks is None):
        return m
    else:
        k = head(ks)
        return xa_be_x64_rets_for_tgts(tail(ks), rets, jm, (map_put(m, k, rets.get(k)) if (k in jm) else m))

# Return the forward code of a return block body (up to and including `ret`, at most 4 plain instructions), or nil.
def xa_be_x64_ret_body(xs, k, acc):
    if ((xs is None) or (k > 4)):
        return None
    elif al_num_eq(head(head(xs)), 21):
        return reverse(cons(head(xs), acc))
    elif al_truthy(xa_be_x64_rot_plain_op_p(head(head(xs)))):
        return xa_be_x64_ret_body(tail(xs), al_wrap((k + 1)), cons(head(xs), acc))
    else:
        return None

# Replace hot `jmp L` to a small return block by a copy of that block (saving the jump on every such exit).
def xa_be_x64_dup_ret_jumps(xs, rets, cold_first, in_cold, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        cold1 = (
            in_cold
            if al_truthy(in_cold)
            else (pairp(cold_first) and (al_eq(head(ins), head(cold_first)) and al_equal(ins, cold_first)))
        )
        if al_truthy(cold1):
            return xa_rev_prepend(acc, xs)
        elif (al_num_eq(head(ins), 7) and (nth(1, ins) in rets)):
            return xa_be_x64_dup_ret_jumps(tail(xs), rets, cold_first, cold1, xa_rev_prepend(rets.get(nth(1, ins)), acc))
        else:
            return xa_be_x64_dup_ret_jumps(tail(xs), rets, cold_first, cold1, cons(ins, acc))

# Collect local jump/address references for liveness label stripping. Global labels are never stripped.
def xa_be_x64_collect_ref_lbls(xs, m):
    if (xs is None):
        return m
    else:
        ins = head(xs)
        op = head(ins)
        __xar_case_k = op
        if al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
            lbl = nth(2, ins)
            return xa_be_x64_collect_ref_lbls(tail(xs), (map_put(m, lbl, True) if al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) else m))
        elif al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 47):
            lbl = head(tail(ins))
            return xa_be_x64_collect_ref_lbls(tail(xs), (map_put(m, lbl, True) if al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) else m))
        else:
            return xa_be_x64_collect_ref_lbls(tail(xs), m)

# Collect the labels targeted by an unconditional `(7 L)` into map `m`.
def xa_be_x64_jmp_tgts(xs, m):
    if (xs is None):
        return m
    elif al_num_eq(head(head(xs)), 7):
        return xa_be_x64_jmp_tgts(tail(xs), map_put(m, nth(1, head(xs)), True))
    else:
        return xa_be_x64_jmp_tgts(tail(xs), m)

# Add the exit label E of every collected header (`label -> (list rev-code cc E B1)`) to map `m`.
def xa_be_x64_hdr_exits(ks, hdrs, m):
    if (ks is None):
        return m
    else:
        return xa_be_x64_hdr_exits(tail(ks), hdrs, map_put(m, nth(2, hdrs.get(head(ks))), True))

# Loop layout and exit cleanup between the forward passes and liveness: rotate aligned loops, invert small unaligned
# loops by duplicating their test at each back edge, then copy small return blocks over the jumps that reach them.
# `jm0` maps the `jmp` targets of `xs`. Returns `(cons ir referenced-label-map)`; the IR is the input list itself
# (`eq`) when nothing applied.
def xa_be_x64_loop_layout(xs, ref, cold_first, has51_p, jm0):
    rot = (xa_be_x64_rotate_loops(xs, ref, cold_first, None) if al_truthy(has51_p) else cons(xs, ref))
    jm = (xa_be_x64_jmp_tgts(head(rot), {}) if al_truthy(has51_p) else jm0)
    hr = (
        cons(jm, jm)
        if al_num_eq(al_len(jm), 0)
        else xa_be_x64_hdr_ret_scan(head(rot), cold_first, 0, None, jm, {}, {})
    )
    hdrs = head(hr)
    rets0 = tail(hr)
    no_hdr = al_bool(al_num_eq(al_len(hdrs), 0))
    dup = (
        rot
        if al_truthy(no_hdr)
        else xa_be_x64_dup_back_edges(head(rot), hdrs, (
            map_put({}, sym("no-align"), True)
            if (pairp(xs) and
                al_num_eq(head(head(xs)), 0) and
                stringp(nth(1, head(xs))) and
                al_truthy(string_eq_at(nth(1, head(xs)), 0, "rt_")))
            else {}
        ), cold_first, None, None, tail(rot))
    )
    jm2 = (jm if al_truthy(no_hdr) else xa_be_x64_hdr_exits(map_keys(hdrs), hdrs, jm))
    rets = (jm2 if al_num_eq(al_len(jm2), 0) else xa_be_x64_rets_for_tgts(map_keys(rets0), rets0, jm2, {}))
    if al_num_eq(al_len(rets), 0):
        return dup
    else:
        return cons(xa_be_x64_dup_ret_jumps(head(dup), rets, cold_first, None, None), tail(dup))

# Bitmask of callee-saved GPRs (`rbx=3, r12..r15`) written by `ins`, or `61448` (all five) for unlisted ops.
# Returning direct calls (op 9) preserve `saved-cs` in uncounted frames (`r12`/`r13` only enter `saved-cs` in NHR).
# local
def xa_be_x64_fcs_write_cs_mask(ins):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 18) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 238) or al_equal(__xar_case_k, 71) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 79) or al_equal(__xar_case_k, 81) or al_equal(__xar_case_k, 82) or al_equal(__xar_case_k, 83) or al_equal(__xar_case_k, 85) or al_equal(__xar_case_k, 86) or al_equal(__xar_case_k, 87) or al_equal(__xar_case_k, 88) or al_equal(__xar_case_k, 89) or al_equal(__xar_case_k, 90) or al_equal(__xar_case_k, 91) or al_equal(__xar_case_k, 92) or al_equal(__xar_case_k, 94) or al_equal(__xar_case_k, 95) or al_equal(__xar_case_k, 96) or al_equal(__xar_case_k, 97) or al_equal(__xar_case_k, 98) or al_equal(__xar_case_k, 99) or al_equal(__xar_case_k, 100) or al_equal(__xar_case_k, 101) or al_equal(__xar_case_k, 102) or al_equal(__xar_case_k, 105) or al_equal(__xar_case_k, 106) or al_equal(__xar_case_k, 107) or al_equal(__xar_case_k, 108) or al_equal(__xar_case_k, 109) or al_equal(__xar_case_k, 110) or al_equal(__xar_case_k, 111) or al_equal(__xar_case_k, 112) or al_equal(__xar_case_k, 113) or al_equal(__xar_case_k, 114) or al_equal(__xar_case_k, 115) or al_equal(__xar_case_k, 116) or al_equal(__xar_case_k, 117) or al_equal(__xar_case_k, 118) or al_equal(__xar_case_k, 119) or al_equal(__xar_case_k, 121) or al_equal(__xar_case_k, 122) or al_equal(__xar_case_k, 123) or al_equal(__xar_case_k, 124) or al_equal(__xar_case_k, 125) or al_equal(__xar_case_k, 126) or al_equal(__xar_case_k, 127) or al_equal(__xar_case_k, 128) or al_equal(__xar_case_k, 129) or al_equal(__xar_case_k, 130) or al_equal(__xar_case_k, 131) or al_equal(__xar_case_k, 133) or al_equal(__xar_case_k, 134) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 142) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 151) or al_equal(__xar_case_k, 152) or al_equal(__xar_case_k, 153) or al_equal(__xar_case_k, 154) or al_equal(__xar_case_k, 155) or al_equal(__xar_case_k, 156) or al_equal(__xar_case_k, 157) or al_equal(__xar_case_k, 158) or al_equal(__xar_case_k, 159) or al_equal(__xar_case_k, 160) or al_equal(__xar_case_k, 161) or al_equal(__xar_case_k, 162) or al_equal(__xar_case_k, 164) or al_equal(__xar_case_k, 165) or al_equal(__xar_case_k, 166) or al_equal(__xar_case_k, 167) or al_equal(__xar_case_k, 168) or al_equal(__xar_case_k, 169) or al_equal(__xar_case_k, 170) or al_equal(__xar_case_k, 171) or al_equal(__xar_case_k, 172) or al_equal(__xar_case_k, 173) or al_equal(__xar_case_k, 174) or al_equal(__xar_case_k, 175) or al_equal(__xar_case_k, 176) or al_equal(__xar_case_k, 178) or al_equal(__xar_case_k, 179) or al_equal(__xar_case_k, 180) or al_equal(__xar_case_k, 181) or al_equal(__xar_case_k, 184) or al_equal(__xar_case_k, 185) or al_equal(__xar_case_k, 186) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 191) or al_equal(__xar_case_k, 192) or al_equal(__xar_case_k, 248) or al_equal(__xar_case_k, 193) or al_equal(__xar_case_k, 194) or al_equal(__xar_case_k, 195) or al_equal(__xar_case_k, 196) or al_equal(__xar_case_k, 197) or al_equal(__xar_case_k, 198) or al_equal(__xar_case_k, 199) or al_equal(__xar_case_k, 200) or al_equal(__xar_case_k, 201) or al_equal(__xar_case_k, 202) or al_equal(__xar_case_k, 203) or al_equal(__xar_case_k, 204) or al_equal(__xar_case_k, 205) or al_equal(__xar_case_k, 206) or al_equal(__xar_case_k, 208) or al_equal(__xar_case_k, 209) or al_equal(__xar_case_k, 210) or al_equal(__xar_case_k, 211) or al_equal(__xar_case_k, 212) or al_equal(__xar_case_k, 213) or al_equal(__xar_case_k, 214) or al_equal(__xar_case_k, 215) or al_equal(__xar_case_k, 216) or al_equal(__xar_case_k, 217) or al_equal(__xar_case_k, 218) or al_equal(__xar_case_k, 219) or al_equal(__xar_case_k, 220) or al_equal(__xar_case_k, 221) or al_equal(__xar_case_k, 222) or al_equal(__xar_case_k, 223) or al_equal(__xar_case_k, 224) or al_equal(__xar_case_k, 225) or al_equal(__xar_case_k, 226):
        return 0
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 19) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 70) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 80) or al_equal(__xar_case_k, 84) or al_equal(__xar_case_k, 93) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 132) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 163) or al_equal(__xar_case_k, 177) or al_equal(__xar_case_k, 183) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
        r = nth(1, ins)
        if (al_num_eq(r, 3) or
            al_num_eq(r, 12) or
            al_num_eq(r, 13) or
            al_num_eq(r, 14) or
            al_num_eq(r, 15)):
            return al_wrap((1 << (r & 63)))
        else:
            return 0
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 140) or al_equal(__xar_case_k, 145):
        r = nth(2, ins)
        if (al_num_eq(r, 3) or
            al_num_eq(r, 12) or
            al_num_eq(r, 13) or
            al_num_eq(r, 14) or
            al_num_eq(r, 15)):
            return al_wrap((1 << (r & 63)))
        else:
            return 0
    elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        r = nth(3, ins)
        if (al_num_eq(r, 3) or
            al_num_eq(r, 12) or
            al_num_eq(r, 13) or
            al_num_eq(r, 14) or
            al_num_eq(r, 15)):
            return al_wrap((1 << (r & 63)))
        else:
            return 0
    else:
        return 61448

# Skip leading entry labels and match canonical uncounted prologue; returns `(list rev-prefix saves tail)` or nil.
def xa_be_x64_fcs_split_pro(xs, acc):
    if (xs is None):
        return None
    elif al_num_eq(head(head(xs)), 0):
        return xa_be_x64_fcs_split_pro(tail(xs), cons(head(xs), acc))
    elif (al_equal(head(xs), [18, 5]) and
        pairp(tail(xs)) and
        al_equal(head(tail(xs)), [1, 5, 4]) and
        pairp(tail(tail(xs))) and
        pairp(head(tail(tail(xs)))) and
        al_num_eq(head(head(tail(tail(xs)))), 20)):
        a1 = cons(head(tail(tail(xs))), cons(head(tail(xs)), cons(head(xs), acc)))
        r0 = tail(tail(tail(xs)))
        has_sub = (
            pairp(r0) and
            (
                pairp(head(r0)) and
                (al_bool(al_num_eq(head(head(r0)), 12)) and al_bool(al_num_eq(nth(1, head(r0)), 4)))
            )
        )
        a2 = (cons(head(r0), a1) if al_truthy(has_sub) else a1)
        r1 = (tail(r0) if al_truthy(has_sub) else r0)
        return xa_be_x64_fcs_match_saves(r1, {}, None, a2)
    else:
        return None

# Match consecutive callee-saved prologue stores `(3 5 off cs)` into `(list rev-prefix saves tail)`.
# local
def xa_be_x64_fcs_match_saves(xs, seen, saves, acc):
    if (pairp(xs) and
        pairp(head(xs)) and
        al_num_eq(head(head(xs)), 3) and
        al_num_eq(nth(1, head(xs)), 5) and
        (nth(2, head(xs)) < -8) and
        al_truthy((
            lambda r:
                (
                    (
                        al_bool(al_num_eq(r, 3)) or
                        (
                            al_bool(al_num_eq(r, 12)) or
                            (al_bool(al_num_eq(r, 13)) or (al_bool(al_num_eq(r, 14)) or al_bool(al_num_eq(r, 15))))
                        )
                    ) and
                    al_bool((not (r in seen)))
                )
        )(nth(3, head(xs))))):
        off = nth(2, head(xs))
        r = nth(3, head(xs))
        return xa_be_x64_fcs_match_saves(tail(xs), map_put(seen, r, True), cons(cons(off, r), saves), cons(head(xs), acc))
    elif (saves is None):
        return None
    else:
        return [acc, reverse(saves), xs]

# Walk consecutive entry `(3 5 off src)` spills, `(1 dst src)` moves, and unreferenced entry labels recording origins
# and chronological `cs-ord` (so duplicate coalescing always keeps the earliest-defined callee-saved register).
# local
def xa_be_x64_fcs_scan_entry(xs, ref_lbls, saved_cs, saved_offs, safe_min, val_m, slot_m, cs_m, cs_ord, acc):
    if (xs is None):
        return [acc, slot_m, cs_m, xs, reverse(cs_ord)]
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 0) and (not (nth(1, ins) in ref_lbls))):
            return xa_be_x64_fcs_scan_entry(tail(xs), ref_lbls, saved_cs, saved_offs, safe_min, val_m, slot_m, cs_m, cs_ord, cons(ins, acc))
        elif (al_num_eq(op, 3) and
            al_num_eq(nth(1, ins), 5) and
            (nth(2, ins) < -8) and
            (nth(2, ins) >= safe_min) and
            (not (nth(2, ins) in saved_offs)) and
            (not al_num_eq(nth(3, ins), 4)) and
            (not al_num_eq(nth(3, ins), 5))):
            off = nth(2, ins)
            src = nth(3, ins)
            orig = (val_m.get(src) if (src in val_m) else src)
            sm1 = map_put(slot_m, off, (-1 if (off in slot_m) else orig))
            return xa_be_x64_fcs_scan_entry(tail(xs), ref_lbls, saved_cs, saved_offs, safe_min, val_m, sm1, cs_m, cs_ord, cons(ins, acc))
        elif (al_num_eq(op, 1) and
            (not al_num_eq(nth(1, ins), 4)) and
            (not al_num_eq(nth(1, ins), 5)) and
            (not al_num_eq(nth(2, ins), 4)) and
            (not al_num_eq(nth(2, ins), 5))):
            dst = nth(1, ins)
            src = nth(2, ins)
            orig = (val_m.get(src) if (src in val_m) else src)
            vm1 = map_put(val_m, dst, orig)
            is_cs = al_bool((dst in saved_cs))
            cm1 = (map_put(cs_m, dst, (-1 if (dst in cs_m) else orig)) if al_truthy(is_cs) else cs_m)
            co1 = (cons(dst, cs_ord) if (al_truthy(is_cs) and (not (dst in cs_m))) else cs_ord)
            return xa_be_x64_fcs_scan_entry(tail(xs), ref_lbls, saved_cs, saved_offs, safe_min, vm1, slot_m, cm1, co1, cons(ins, acc))
        else:
            return [acc, slot_m, cs_m, xs, reverse(cs_ord)]

# Build initial `off -> cs` candidate map from entry spills and callee-saved moves sharing an entry origin.
# local
def xa_be_x64_fcs_build_cands(offs, slot_m, cs_ks, cs_m, acc):
    if (offs is None):
        return acc
    else:
        off = head(offs)
        orig = slot_m.get(off)
        hit = (-1 if (orig < 0) else xa_be_x64_fcs_find_cs(cs_ks, cs_m, orig))
        return xa_be_x64_fcs_build_cands(tail(offs), slot_m, cs_ks, cs_m, (map_put(acc, off, hit) if (hit >= 0) else acc))

# Find a callee-saved register in `cs-ks` whose entry origin equals `orig`, or -1.
# local
def xa_be_x64_fcs_find_cs(ks, cs_m, orig):
    if (ks is None):
        return -1
    elif al_num_eq(cs_m.get(head(ks)), orig):
        return head(ks)
    else:
        return xa_be_x64_fcs_find_cs(tail(ks), cs_m, orig)

# Match an epilogue restore suffix (0..6 restores matching `save-m` followed by `mov rsp,rbp; pop rbp; ret`).
# local
def xa_be_x64_fcs_epi_tail(xs, save_m, n):
    if (n > 6):
        return None
    elif (pairp(xs) and
        al_equal(head(xs), [1, 4, 5]) and
        pairp(tail(xs)) and
        al_equal(head(tail(xs)), [19, 5]) and
        pairp(tail(tail(xs))) and
        al_equal(head(tail(tail(xs))), [21])):
        return tail(tail(tail(xs)))
    elif (pairp(xs) and
        al_num_eq(head(head(xs)), 2) and
        al_num_eq(nth(2, head(xs)), 5) and
        al_truthy((
            lambda r, off:
                (al_bool((r in save_m)) and al_bool(al_num_eq(save_m.get(r), off)))
        )(nth(1, head(xs)), nth(3, head(xs))))):
        return xa_be_x64_fcs_epi_tail(tail(xs), save_m, al_wrap((n + 1)))
    else:
        return None

# Drop every `off -> cs` entry in `cands` whose slot overlaps `[d, d+sz)` or whose register bit is in `wmask`.
# local
def xa_be_x64_fcs_prune(ks, cands, d, sz, wmask, acc):
    if (ks is None):
        return acc
    else:
        off = head(ks)
        cs = cands.get(off)
        slot_hit = (
            al_bool((not (d is None))) and
            (al_bool((al_wrap((d + sz)) > off)) and al_bool((d < al_wrap((off + 8)))))
        )
        reg_hit = al_bool((not al_num_eq((wmask & al_wrap((1 << (cs & 63)))), 0)))
        return xa_be_x64_fcs_prune(tail(ks), cands, d, sz, wmask, (acc if (al_truthy(slot_hit) or al_truthy(reg_hit)) else map_put(acc, off, cs)))

# Validate `cands` over the entire post-entry body, dropping any candidate whose slot or callee-saved reg is written.
# local
def xa_be_x64_fcs_validate(xs, cands, save_m):
    if ((xs is None) or al_num_eq(al_len(cands), 0)):
        return cands
    elif (not (xa_be_x64_fcs_epi_tail(xs, save_m, 0) is None)):
        return xa_be_x64_fcs_validate(xa_be_x64_fcs_epi_tail(xs, save_m, 0), cands, save_m)
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 14) and al_num_eq(nth(2, ins), 5)):
            return {}
        elif (al_num_eq(op, 148) and (al_num_eq(nth(2, ins), 5) or al_num_eq(nth(3, ins), 5))):
            return {}
        elif ((al_num_eq(op, 41) or
                al_num_eq(op, 43) or
                al_num_eq(op, 45) or
                al_num_eq(op, 188) or
                al_num_eq(op, 190) or
                al_num_eq(op, 211) or
                al_num_eq(op, 248)) and
            (al_num_eq(nth(1, ins), 5) or al_num_eq(nth(2, ins), 5))):
            return {}
        else:
            st_bp = (
                al_bool(al_num_eq(nth(1, ins), 5))
                if al_truthy((lambda __xar_k: (True if al_equal(__xar_k, 3) or al_equal(__xar_k, 39) or al_equal(__xar_k, 136) or al_equal(__xar_k, 144) or al_equal(__xar_k, 142) or al_equal(__xar_k, 72) or al_equal(__xar_k, 73) or al_equal(__xar_k, 74) or al_equal(__xar_k, 96) or al_equal(__xar_k, 98) or al_equal(__xar_k, 115) or al_equal(__xar_k, 151) or al_equal(__xar_k, 107) or al_equal(__xar_k, 122) or al_equal(__xar_k, 128) else None))(op))
                else None
            )
            d = (nth(2, ins) if al_truthy(st_bp) else None)
            sz = (0 if (not al_truthy(st_bp)) else (32 if (al_num_eq(op, 107) or al_num_eq(op, 122) or al_num_eq(op, 128)) else (16 if (al_num_eq(op, 98) or al_num_eq(op, 151)) else 8)))
            wm = xa_be_x64_fcs_write_cs_mask(ins)
            c1 = (
                xa_be_x64_fcs_prune(map_keys(cands), cands, d, sz, wm, {})
                if (al_truthy(st_bp) or (not al_num_eq(wm, 0)))
                else cands
            )
            return xa_be_x64_fcs_validate(tail(xs), c1, save_m)

# Rewrite `(2 dst 5 off)` reloads in `xs` to `(1 dst cs)` for each proven invariant `off -> cs` in `cands`.
# local
def xa_be_x64_fcs_rewrite(xs, cands, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        if (al_num_eq(head(ins), 2) and al_num_eq(nth(2, ins), 5) and (nth(3, ins) in cands)):
            return xa_be_x64_fcs_rewrite(tail(xs), cands, cons([1, nth(1, ins), cands.get(nth(3, ins))], acc))
        else:
            return xa_be_x64_fcs_rewrite(tail(xs), cands, cons(ins, acc))

# Build maps `saved-cs` (`cs -> off`) and `saved-offs` (`off -> t`) from prologue `saves`.
def xa_be_x64_fcs_save_maps(saves, csm, offm):
    if (saves is None):
        return cons(csm, offm)
    else:
        return xa_be_x64_fcs_save_maps(tail(saves), map_put(csm, tail(head(saves)), head(head(saves))), map_put(offm, head(head(saves)), True))

# Build `cs1 -> cs2` duplicate map for pairs of invariant entry callee-saved registers sharing the same origin.
# local
def xa_be_x64_fcs_build_dup_cs(ks, cs_m, seen, acc):
    if (ks is None):
        return acc
    else:
        cs = head(ks)
        orig = cs_m.get(cs)
        if (orig < 0):
            return xa_be_x64_fcs_build_dup_cs(tail(ks), cs_m, seen, acc)
        elif (orig in seen):
            return xa_be_x64_fcs_build_dup_cs(tail(ks), cs_m, seen, map_put(acc, cs, seen.get(orig)))
        else:
            return xa_be_x64_fcs_build_dup_cs(tail(ks), cs_m, map_put(seen, orig, cs), acc)

# Substitute every register occurrence of key `cs1` -> `cs2` in `dup-m` across straight-line/body instruction `ins`.
# local
def xa_be_x64_fcs_subst_reg(r, dup_m):
    if (numberp(r) and (r in dup_m)):
        return dup_m.get(r)
    else:
        return r

# Substitute register operands of `ins` using `dup-m` (returns `(cons ok new-ins)`; `ok=nil` on unmodeled op).
# Passthrough ops (`0 5 6 7 8 9 20 21 50 51 52 75 150 186 191`) have zero callee-saved GPR operands per xa_ir_asm_enc;
# `18` (`push r`) and `19` (`pop r`) intentionally bail out via `else`.
# local
def xa_be_x64_fcs_subst_ins(ins, dup_m):
    op = head(ins)
    __xar_case_k = op
    if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 9) or al_equal(__xar_case_k, 20) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 150) or al_equal(__xar_case_k, 186) or al_equal(__xar_case_k, 191):
        return cons(True, ins)
    elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 28) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139) or al_equal(__xar_case_k, 189) or al_equal(__xar_case_k, 163):
        return cons(
            True,
            [op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)]
        )
    elif al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245):
        return cons(
            True,
            [
                op,
                xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                nth(3, ins)
            ]
        )
    elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73) or al_equal(__xar_case_k, 74):
        return cons(
            True,
            [
                op,
                xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                nth(2, ins),
                xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)
            ]
        )
    elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 183):
        return cons(True, [op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), nth(2, ins)])
    elif al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 238) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 141):
        return cons(True, [op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m)])
    elif al_equal(__xar_case_k, 142):
        return cons(True, [op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), nth(2, ins), nth(3, ins)])
    elif al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16) or al_equal(__xar_case_k, 70):
        return cons(True, [op, xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m), nth(2, ins)])
    elif al_equal(__xar_case_k, 17) or al_equal(__xar_case_k, 71):
        return cons(True, [op, nth(1, ins), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)])
    elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247) or al_equal(__xar_case_k, 248):
        a1 = xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m)
        a2 = xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)
        a3 = xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)
        return cons(
            True,
            ([op, a1, a2, a3, nth(4, ins)] if pairp(tail(tail(tail(tail(ins))))) else [op, a1, a2, a3])
        )
    elif al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 190):
        return cons(
            True,
            [
                op,
                xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m),
                nth(4, ins),
                nth(5, ins)
            ]
        )
    elif al_equal(__xar_case_k, 76) or al_equal(__xar_case_k, 145):
        return cons(
            True,
            [
                op,
                nth(1, ins),
                xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)
            ]
        )
    elif al_equal(__xar_case_k, 77):
        return cons(
            True,
            [
                op,
                xa_be_x64_fcs_subst_reg(nth(1, ins), dup_m),
                xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m),
                nth(3, ins)
            ]
        )
    elif al_equal(__xar_case_k, 140):
        return cons(True, [op, nth(1, ins), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)])
    else:
        return cons(None, ins)

# Prune any `cs1 -> cs2` pair from `dup-m` where either `cs1` or `cs2` is written in `xs` (outside epilogues).
# local
def xa_be_x64_fcs_val_dup(xs, dup_m, save_m):
    if ((xs is None) or al_num_eq(al_len(dup_m), 0)):
        return dup_m
    elif (not (xa_be_x64_fcs_epi_tail(xs, save_m, 0) is None)):
        return xa_be_x64_fcs_val_dup(xa_be_x64_fcs_epi_tail(xs, save_m, 0), dup_m, save_m)
    else:
        ins = head(xs)
        wm = xa_be_x64_fcs_write_cs_mask(ins)
        d1 = (dup_m if al_num_eq(wm, 0) else xa_be_x64_fcs_prune_dup(map_keys(dup_m), dup_m, wm, {}))
        return xa_be_x64_fcs_val_dup(tail(xs), d1, save_m)

# Filter `dup-m` dropping any `cs1 -> cs2` where either `cs1` or `cs2` appears in `wmask`.
# local
def xa_be_x64_fcs_prune_dup(ks, dup_m, wmask, acc):
    if (ks is None):
        return acc
    else:
        c1 = head(ks)
        c2 = dup_m.get(c1)
        return xa_be_x64_fcs_prune_dup(tail(ks), dup_m, wmask, (
            map_put(acc, c1, c2)
            if (al_num_eq((wmask & al_wrap((1 << (c1 & 63)))), 0) and
                al_num_eq((wmask & al_wrap((1 << (c2 & 63)))), 0))
            else acc
        ))

# Rewrite body `xs` substituting `dup-m` (leaving epilogues intact); returns rewritten list or nil on unmodeled op.
# local
def xa_be_x64_fcs_rewrite_dup(xs, dup_m, save_m, acc):
    if (xs is None):
        return reverse(acc)
    elif (not (xa_be_x64_fcs_epi_tail(xs, save_m, 0) is None)):
        et = xa_be_x64_fcs_epi_tail(xs, save_m, 0)
        return xa_be_x64_fcs_rewrite_dup(et, dup_m, save_m, xa_be_x64_fcs_push_until(xs, et, acc))
    else:
        sr = xa_be_x64_fcs_subst_ins(head(xs), dup_m)
        if (head(sr) is None):
            return None
        else:
            return xa_be_x64_fcs_rewrite_dup(tail(xs), dup_m, save_m, cons(tail(sr), acc))

# Push elements of `xs` onto `acc` until `eq` to `stop`.
# local
def xa_be_x64_fcs_push_until(xs, stop, acc):
    if ((xs is None) or al_eq(xs, stop)):
        return acc
    else:
        return xa_be_x64_fcs_push_until(tail(xs), stop, cons(head(xs), acc))

# Drop entry `(1 cs1 src)` moves in reversed post-prologue `rev-ent` for eliminated duplicate regs in `dup-m`,
# and substitute `cs1 -> cs2` in any remaining entry move/spill reading `cs1`.
# local
def xa_be_x64_fcs_drop_dup_entry(rev_ent, dup_m, acc):
    if (rev_ent is None):
        return acc
    else:
        ins = head(rev_ent)
        op = head(ins)
        if (al_num_eq(op, 1) and (nth(1, ins) in dup_m)):
            return xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, acc)
        elif al_num_eq(op, 1):
            return xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, cons([1, nth(1, ins), xa_be_x64_fcs_subst_reg(nth(2, ins), dup_m)], acc))
        elif al_num_eq(op, 3):
            return xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, cons([3, nth(1, ins), nth(2, ins), xa_be_x64_fcs_subst_reg(nth(3, ins), dup_m)], acc))
        else:
            return xa_be_x64_fcs_drop_dup_entry(tail(rev_ent), dup_m, cons(ins, acc))

# Forward function-invariant entry spill slots `[rbp+off]` to callee-saved registers holding the same entry value,
# and coalesce duplicate invariant entry callee-saved registers (`cs1 -> cs2`) so `trim-framed-cs` can drop `cs1`.
# Runs only on uncounted framed functions (`counted-p == nil` strictly implies `n-tot == 0`, zero GC-rooted slots per
# `xa-be-x64-build-frame-opts`) without `l.fp.get`, before forward peephole copy propagation.
def xa_be_x64_fwd_const_slots(ir_list, ref_lbls, fr, safe_slot_min, has_fp_get_p):
    if ((ir_list is None) or
        al_truthy(has_fp_get_p) or
        al_truthy(xa_be_x64_fr_counted_p(fr)) or
        (not al_num_eq(xa_be_x64_fr_n_tot(fr), 0)) or
        al_truthy(xa_be_x64_fr_frameless_p(fr))):
        return ir_list
    else:
        sp = xa_be_x64_fcs_split_pro(ir_list, None)
        if (sp is None):
            return ir_list
        else:
            sms = xa_be_x64_fcs_save_maps(nth(1, sp), {}, {})
            er = xa_be_x64_fcs_scan_entry(nth(2, sp), ref_lbls, head(sms), tail(sms), safe_slot_min, {}, {}, {}, None, None)
            cs_ord = nth(4, er)
            c0 = xa_be_x64_fcs_build_cands(map_keys(nth(1, er)), nth(1, er), cs_ord, nth(2, er), {})
            c1 = (c0 if al_num_eq(al_len(c0), 0) else xa_be_x64_fcs_validate(nth(3, er), c0, head(sms)))
            b1 = (nth(3, er) if al_num_eq(al_len(c1), 0) else xa_be_x64_fcs_rewrite(nth(3, er), c1, None))
            d0 = xa_be_x64_fcs_build_dup_cs(cs_ord, nth(2, er), {}, {})
            d1 = (d0 if al_num_eq(al_len(d0), 0) else xa_be_x64_fcs_val_dup(b1, d0, head(sms)))
            b2 = (None if al_num_eq(al_len(d1), 0) else xa_be_x64_fcs_rewrite_dup(b1, d1, head(sms), None))
            if (not (b2 is None)):
                return xa_rev_prepend(nth(0, sp), xa_append_fast(xa_be_x64_fcs_drop_dup_entry(nth(0, er), d1, None), b2))
            elif (al_len(c1) > 0):
                return xa_rev_prepend(nth(0, sp), xa_rev_prepend(nth(0, er), b1))
            else:
                return ir_list

# True when `(0 lbl)` is followed within `fuel` call-free instructions by a backward branch to `lbl` (tight inner loop).
def xa_be_x64_pp_tight_loop_p(lbl, xs, fuel: int):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 5) or al_num_eq(op, 6)) and al_equal(nth(2, ins), lbl)):
            return True
        elif ((al_num_eq(op, 7) or al_num_eq(op, 8)) and al_equal(nth(1, ins), lbl)):
            return True
        elif (al_num_eq(op, 9) or al_num_eq(op, 21) or al_num_eq(op, 59) or al_num_eq(op, 60)):
            return None
        else:
            return xa_be_x64_pp_tight_loop_p(lbl, tail(xs), al_wrap((fuel - 1)))

# Bit contribution of a GPR read of `r` for CRF `cs -> r11` analysis: bit 0 = reads `cs`, bit 3 = reads `r11`.
# local
def xa_be_x64_crf_rd(r, cs):
    if al_num_eq(r, cs):
        return 1
    elif al_num_eq(r, 11):
        return 8
    else:
        return 0

# Bit contribution of an unconditional 64-bit write of `r` (write + kill): bits 1..2 for `cs`, bits 4..5 for `r11`.
# local
def xa_be_x64_crf_wk(r, cs):
    if al_num_eq(r, cs):
        return 6
    elif al_num_eq(r, 11):
        return 48
    else:
        return 0

# Bit contribution of a partial or conditional write of `r` (write, no kill): bit 1 for `cs`, bit 4 for `r11`.
# local
def xa_be_x64_crf_wr(r, cs):
    if al_num_eq(r, cs):
        return 2
    elif al_num_eq(r, 11):
        return 16
    else:
        return 0

# Classify `ins` with respect to `(cs, r11)` for CRF demotion: bits 0..2 = read/write/kill `cs`,
# bits 3..5 = read/write/kill `r11`, bit 6 = returning call, or `-1` on any unmodeled or disallowed op.
# local
def xa_be_x64_crf_rw11(ins, cs, save_off):
    op = head(ins)
    if (al_num_eq(op, 3) and
        al_num_eq(nth(1, ins), 5) and
        al_num_eq(nth(2, ins), save_off) and
        al_num_eq(nth(3, ins), cs)):
        return 0
    elif (al_num_eq(op, 2) and
        al_num_eq(nth(1, ins), cs) and
        al_num_eq(nth(2, ins), 5) and
        al_num_eq(nth(3, ins), save_off)):
        return 0
    elif (al_equal(ins, [18, 5]) or al_equal(ins, [19, 5]) or al_num_eq(op, 20)):
        return 0
    else:
        __xar_case_k = op
        if al_equal(__xar_case_k, 0) or al_equal(__xar_case_k, 5) or al_equal(__xar_case_k, 6) or al_equal(__xar_case_k, 7) or al_equal(__xar_case_k, 8) or al_equal(__xar_case_k, 21) or al_equal(__xar_case_k, 50) or al_equal(__xar_case_k, 51) or al_equal(__xar_case_k, 52) or al_equal(__xar_case_k, 75) or al_equal(__xar_case_k, 186) or al_equal(__xar_case_k, 191):
            return 0
        elif al_equal(__xar_case_k, 9):
            tgt = nth(1, ins)
            if al_truthy(xa_be_x64_noreturn_rt_p(tgt)):
                return 0
            elif (al_equal(tgt, "rt_tail_guard") or al_equal(tgt, "rt_tail_guard_chk")):
                return -1
            else:
                return 112
        elif al_equal(__xar_case_k, 27) or al_equal(__xar_case_k, 163):
            d = nth(1, ins)
            s = nth(2, ins)
            if al_num_eq(d, s):
                return xa_be_x64_crf_wk(d, cs)
            else:
                return (xa_be_x64_crf_wk(d, cs) | (xa_be_x64_crf_rd(d, cs) | xa_be_x64_crf_rd(s, cs)))
        elif al_equal(__xar_case_k, 4) or al_equal(__xar_case_k, 15) or al_equal(__xar_case_k, 16):
            return xa_be_x64_crf_wk(nth(1, ins), cs)
        elif al_equal(__xar_case_k, 1) or al_equal(__xar_case_k, 2) or al_equal(__xar_case_k, 14) or al_equal(__xar_case_k, 38) or al_equal(__xar_case_k, 56) or al_equal(__xar_case_k, 69) or al_equal(__xar_case_k, 77) or al_equal(__xar_case_k, 135) or al_equal(__xar_case_k, 143) or al_equal(__xar_case_k, 245) or al_equal(__xar_case_k, 189):
            return (xa_be_x64_crf_wk(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs))
        elif al_equal(__xar_case_k, 78) or al_equal(__xar_case_k, 139):
            return (xa_be_x64_crf_wr(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs)))
        elif al_equal(__xar_case_k, 40) or al_equal(__xar_case_k, 42) or al_equal(__xar_case_k, 44) or al_equal(__xar_case_k, 120) or al_equal(__xar_case_k, 148) or al_equal(__xar_case_k, 187) or al_equal(__xar_case_k, 246) or al_equal(__xar_case_k, 247):
            return (xa_be_x64_crf_wk(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs)))
        elif al_equal(__xar_case_k, 23) or al_equal(__xar_case_k, 24) or al_equal(__xar_case_k, 25) or al_equal(__xar_case_k, 26) or al_equal(__xar_case_k, 29) or al_equal(__xar_case_k, 30) or al_equal(__xar_case_k, 37):
            return (xa_be_x64_crf_wk(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs)))
        elif al_equal(__xar_case_k, 11) or al_equal(__xar_case_k, 12) or al_equal(__xar_case_k, 31) or al_equal(__xar_case_k, 32) or al_equal(__xar_case_k, 33) or al_equal(__xar_case_k, 34) or al_equal(__xar_case_k, 35) or al_equal(__xar_case_k, 36) or al_equal(__xar_case_k, 57) or al_equal(__xar_case_k, 58) or al_equal(__xar_case_k, 61) or al_equal(__xar_case_k, 62) or al_equal(__xar_case_k, 67) or al_equal(__xar_case_k, 137) or al_equal(__xar_case_k, 138) or al_equal(__xar_case_k, 207) or al_equal(__xar_case_k, 141) or al_equal(__xar_case_k, 183):
            return (xa_be_x64_crf_wk(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(1, ins), cs))
        elif al_equal(__xar_case_k, 10) or al_equal(__xar_case_k, 13) or al_equal(__xar_case_k, 63) or al_equal(__xar_case_k, 64) or al_equal(__xar_case_k, 65) or al_equal(__xar_case_k, 66) or al_equal(__xar_case_k, 238) or al_equal(__xar_case_k, 142):
            return xa_be_x64_crf_rd(nth(1, ins), cs)
        elif al_equal(__xar_case_k, 22) or al_equal(__xar_case_k, 28):
            return (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs))
        elif al_equal(__xar_case_k, 3) or al_equal(__xar_case_k, 39) or al_equal(__xar_case_k, 136) or al_equal(__xar_case_k, 144) or al_equal(__xar_case_k, 74):
            return (xa_be_x64_crf_rd(nth(1, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs))
        elif al_equal(__xar_case_k, 41) or al_equal(__xar_case_k, 43) or al_equal(__xar_case_k, 45) or al_equal(__xar_case_k, 188) or al_equal(__xar_case_k, 190) or al_equal(__xar_case_k, 248):
            return (xa_be_x64_crf_rd(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs)))
        elif al_equal(__xar_case_k, 17):
            if al_num_eq(nth(2, ins), cs):
                return -1
            else:
                return xa_be_x64_crf_rd(nth(2, ins), cs)
        elif al_equal(__xar_case_k, 72) or al_equal(__xar_case_k, 73):
            return (xa_be_x64_crf_rd(nth(1, ins), cs) | (xa_be_x64_crf_rd(nth(3, ins), cs) | xa_be_x64_crf_wk(nth(3, ins), cs)))
        elif al_equal(__xar_case_k, 76):
            return (xa_be_x64_crf_wr(nth(2, ins), cs) | (xa_be_x64_crf_rd(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs)))
        elif al_equal(__xar_case_k, 140):
            return (xa_be_x64_crf_wr(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(2, ins), cs))
        elif al_equal(__xar_case_k, 145):
            return (xa_be_x64_crf_wk(nth(2, ins), cs) | xa_be_x64_crf_rd(nth(3, ins), cs))
        else:
            return -1

# Build `lbl -> index` map for instruction vector `v`; returns nil if any label is duplicated.
# local
def xa_be_x64_crf_lbl_idx(v, i, n, lbl_m):
    if (i >= n):
        return lbl_m
    else:
        ins = al_vec_ref(v, i)
        if al_num_eq(head(ins), 0):
            lbl = nth(1, ins)
            if (lbl in lbl_m):
                return None
            else:
                return xa_be_x64_crf_lbl_idx(v, al_wrap((i + 1)), n, map_put(lbl_m, lbl, i))
        else:
            return xa_be_x64_crf_lbl_idx(v, al_wrap((i + 1)), n, lbl_m)

# Populate per-instruction `(cs, r11)` rw masks in `rw`; returns nil on any unmodeled op or same-ins `cs`+`r11` touch.
# local
# !unique: rw: !i64-vec
def xa_be_x64_crf_fill_rw(v, i, n, cs, save_off, rw: list[int]):
    if (i >= n):
        return rw
    else:
        m = xa_be_x64_crf_rw11(al_vec_ref(v, i), cs, save_off)
        if ((m < 0) or ((not al_num_eq((m & 7), 0)) and (not al_num_eq((m & 56), 0)))):
            return None
        else:
            return xa_be_x64_crf_fill_rw(v, al_wrap((i + 1)), n, cs, save_off, i64_vec_set(rw, i, m))

# Compute 2-bit live-out mask `(bit0=cs, bit1=r11)` after instruction `i` in `v`, or `-1` on invalid control flow.
# local
def xa_be_x64_crf_live_out(v, i, n, lbl_m, live_in):
    ins = al_vec_ref(v, i)
    op = head(ins)
    next = al_wrap((i + 1))
    if al_num_eq(op, 21):
        return 0
    elif (al_num_eq(op, 9) and al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
        return 0
    elif (al_num_eq(op, 7) or al_num_eq(op, 8)):
        tgt = nth(1, ins)
        if (tgt in lbl_m):
            return al_vec_ref(live_in, lbl_m.get(tgt))
        elif al_truthy(xa_be_x64_noreturn_rt_p(tgt)):
            return 0
        else:
            return -1
    elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
        tgt = nth(2, ins)
        t_in = (al_vec_ref(live_in, lbl_m.get(tgt)) if (tgt in lbl_m) else (0 if al_truthy(xa_be_x64_noreturn_rt_p(tgt)) else -1))
        if ((t_in < 0) or (next >= n)):
            return -1
        else:
            return (al_vec_ref(live_in, next) | t_in)
    elif (next < n):
        return al_vec_ref(live_in, next)
    elif al_num_eq(op, 75):
        return 0
    else:
        return -1

# Backward fixed-point liveness sweep for `(cs, r11)` across `v[n-1..0]`; returns converged `live-in` or nil.
# local
# !unique: live_in: !i64-vec
def xa_be_x64_crf_lv_sweep(v, i, n, lbl_m, rw, live_in: list[int], iter, chg):
    if (i < 0):
        if (not al_truthy(chg)):
            return live_in
        elif (iter >= al_wrap((n + 4))):
            return None
        else:
            return xa_be_x64_crf_lv_sweep(v, al_wrap((n - 1)), n, lbl_m, rw, live_in, al_wrap((iter + 1)), None)
    else:
        ins = al_vec_ref(v, i)
        op = head(ins)
        next = al_wrap((i + 1))
        out = (0 if al_num_eq(op, 21) else (0 if (al_num_eq(op, 9) and al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))) else ((
            lambda tgt:
                (al_vec_ref(live_in, lbl_m.get(tgt)) if (tgt in lbl_m) else (0 if al_truthy(xa_be_x64_noreturn_rt_p(tgt)) else -1))
        )(nth(1, ins)) if (al_num_eq(op, 7) or al_num_eq(op, 8)) else ((
            lambda tgt:
                (
                    lambda t_in:
                        (-1 if ((t_in < 0) or (next >= n)) else (al_vec_ref(live_in, next) | t_in))
                )((al_vec_ref(live_in, lbl_m.get(tgt)) if (tgt in lbl_m) else (0 if al_truthy(xa_be_x64_noreturn_rt_p(tgt)) else -1)))
        )(nth(2, ins)) if (al_num_eq(op, 5) or al_num_eq(op, 6)) else (al_vec_ref(live_in, next) if (next < n) else (0 if al_num_eq(op, 75) else -1))))))
        if (out < 0):
            return None
        else:
            m = al_vec_ref(rw, i)
            rd = ((1 if (not al_num_eq((m & 1), 0)) else 0) | (2 if (not al_num_eq((m & 8), 0)) else 0))
            kl = ((1 if (not al_num_eq((m & 4), 0)) else 0) | (2 if (not al_num_eq((m & 32), 0)) else 0))
            nin = ((out & (kl ^ 3)) | rd)
            old = al_vec_ref(live_in, i)
            if al_num_eq(nin, old):
                return xa_be_x64_crf_lv_sweep(v, al_wrap((i - 1)), n, lbl_m, rw, live_in, iter, chg)
            else:
                return xa_be_x64_crf_lv_sweep(v, al_wrap((i - 1)), n, lbl_m, rw, i64_vec_set(live_in, i, nin), iter, True)

# Verify zero interference between `cs` and `r11` (and zero returning calls with `cs` live-out) across `v[i..n)`.
# local
def xa_be_x64_crf_no_conflict_p(v, i, n, lbl_m, rw, live_in):
    if (i >= n):
        return True
    else:
        in_ = al_vec_ref(live_in, i)
        out = xa_be_x64_crf_live_out(v, i, n, lbl_m, live_in)
        m = al_vec_ref(rw, i)
        if ((out < 0) or
            al_num_eq(in_, 3) or
            al_num_eq(out, 3) or
            ((not al_num_eq((m & 2), 0)) and (not al_num_eq((out & 2), 0))) or
            ((not al_num_eq((m & 16), 0)) and (not al_num_eq((out & 1), 0))) or
            ((not al_num_eq((m & 64), 0)) and (not al_num_eq((out & 1), 0)))):
            return None
        else:
            return xa_be_x64_crf_no_conflict_p(v, al_wrap((i + 1)), n, lbl_m, rw, live_in)

# Rewrite every body occurrence of `cs` to `r11` (11), keeping prologue save `(3 5 save-off cs)`, epilogue restore
# `(2 cs 5 save-off)`, and frame push/pop `(18 5)` / `(19 5)` intact for `xa-be-x64-crf-rewrite`.
# local
def xa_be_x64_crf_subst_all(xs, cs, save_off, dup_m, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if ((al_num_eq(op, 3) and
                al_num_eq(nth(1, ins), 5) and
                al_num_eq(nth(2, ins), save_off) and
                al_num_eq(nth(3, ins), cs)) or
            (al_num_eq(op, 2) and
                al_num_eq(nth(1, ins), cs) and
                al_num_eq(nth(2, ins), 5) and
                al_num_eq(nth(3, ins), save_off)) or
            al_equal(ins, [18, 5]) or
            al_equal(ins, [19, 5])):
            return xa_be_x64_crf_subst_all(tail(xs), cs, save_off, dup_m, cons(ins, acc))
        else:
            sr = xa_be_x64_fcs_subst_ins(ins, dup_m)
            if al_truthy(head(sr)):
                return xa_be_x64_crf_subst_all(tail(xs), cs, save_off, dup_m, cons(tail(sr), acc))
            else:
                return None

# True when RFLAGS is dead (overwritten before any flag-reading op) in straight-line `xs` (up to `fuel` ops).
def xa_be_x64_pp_flags_dead_p(xs, fuel: int):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 9) or
            al_num_eq(op, 21) or
            al_num_eq(op, 10) or
            al_num_eq(op, 11) or
            al_num_eq(op, 12) or
            al_num_eq(op, 13) or
            al_num_eq(op, 22) or
            al_num_eq(op, 23) or
            al_num_eq(op, 24) or
            al_num_eq(op, 25) or
            al_num_eq(op, 26) or
            al_num_eq(op, 27) or
            al_num_eq(op, 28) or
            al_num_eq(op, 31) or
            al_num_eq(op, 32) or
            al_num_eq(op, 33) or
            al_num_eq(op, 163)):
            return True
        elif (al_num_eq(op, 5) or
            al_num_eq(op, 6) or
            al_num_eq(op, 7) or
            al_num_eq(op, 8) or
            al_num_eq(op, 76) or
            al_num_eq(op, 140) or
            al_num_eq(op, 29) or
            al_num_eq(op, 30)):
            return None
        elif (al_num_eq(op, 0) or
            al_num_eq(op, 1) or
            al_num_eq(op, 2) or
            al_num_eq(op, 3) or
            al_num_eq(op, 4) or
            al_num_eq(op, 14) or
            al_num_eq(op, 38) or
            al_num_eq(op, 39) or
            al_num_eq(op, 40) or
            al_num_eq(op, 41) or
            al_num_eq(op, 42) or
            al_num_eq(op, 43) or
            al_num_eq(op, 44) or
            al_num_eq(op, 45) or
            al_num_eq(op, 51) or
            al_num_eq(op, 186) or
            al_num_eq(op, 191) or
            al_num_eq(op, 135) or
            al_num_eq(op, 136) or
            al_num_eq(op, 142) or
            al_num_eq(op, 143) or
            al_num_eq(op, 144) or
            al_num_eq(op, 148) or
            al_num_eq(op, 187) or
            al_num_eq(op, 188) or
            al_num_eq(op, 245) or
            al_num_eq(op, 246) or
            al_num_eq(op, 247) or
            al_num_eq(op, 248)):
            return xa_be_x64_pp_flags_dead_p(tail(xs), al_wrap((fuel - 1)))
        else:
            return None

# Scan a framed `no-tc`+`noguard` body collecting callee-saved regs referenced outside exact save/restore slots.
# local
def xa_be_x64_framed_used_cs(xs, save_m, used):
    if (xs is None):
        return used
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 2) and
            al_num_eq(nth(2, ins), 5) and
            (nth(1, ins) in save_m) and
            al_num_eq(save_m.get(nth(1, ins)), nth(3, ins))):
            return xa_be_x64_framed_used_cs(tail(xs), save_m, used)
        elif (al_equal(ins, [1, 4, 5]) or al_equal(ins, [19, 5]) or al_equal(ins, [18, 5])):
            return xa_be_x64_framed_used_cs(tail(xs), save_m, used)
        else:
            return xa_be_x64_framed_used_cs(tail(xs), save_m, (used | xa_be_x64_crf_ins_cs_mask(ins)))

# Rewrite a callee-saved reg `cs` to `r11` (11) across `xs` when exact CFG liveness proves `cs` is never live on
# entry, never live across a returning call, and never interferes with `r11`. Returns rewritten `xs` or nil.
# local
def xa_be_x64_crf_demote_one(xs, cs, save_off, _lt_m, _acc):
    v = xa_air_list_to_vec(xs)
    n = al_len(v)
    lbl_m = (None if (n <= 0) else xa_be_x64_crf_lbl_idx(v, 0, n, {}))
    rw = (None if (lbl_m is None) else xa_be_x64_crf_fill_rw(v, 0, n, cs, save_off, ([0] * n)))
    live_in = (
        None
        if (rw is None)
        else xa_be_x64_crf_lv_sweep(v, al_wrap((n - 1)), n, lbl_m, rw, ([0] * n), 0, None)
    )
    if ((not (live_in is None)) and
        al_num_eq(live_in[0], 0) and
        al_truthy(xa_be_x64_crf_no_conflict_p(v, 0, n, lbl_m, rw, live_in))):
        return xa_be_x64_crf_subst_all(xs, cs, save_off, map_put({}, cs, 11), None)
    else:
        return None

# Try to demote each callee-saved reg in `kept` to `r11` (eliminating `push`/`pop`); returns `(cons new-ir new-kept)`.
def xa_be_x64_crf_demote_loop(ir, kept, lt_m, acc_kept):
    if (kept is None):
        return cons(ir, reverse(acc_kept))
    else:
        sv = head(kept)
        dem = xa_be_x64_crf_demote_one(ir, tail(sv), head(sv), lt_m, None)
        if (dem is None):
            return xa_be_x64_crf_demote_loop(ir, tail(kept), lt_m, cons(sv, acc_kept))
        else:
            return xa_be_x64_crf_demote_loop(dem, tail(kept), lt_m, acc_kept)

# Drop unused callee-saved saves/restores from a framed `no-tc`+`noguard` function and update its `(20 hdr)` tag.
# local
def xa_be_x64_framed_strip_cs(xs, drop_m, new_hdr, done_pro, acc):
    if (xs is None):
        return reverse(acc)
    else:
        ins = head(xs)
        op = head(ins)
        if ((not al_truthy(done_pro)) and al_num_eq(op, 20)):
            return xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, True, cons([20, new_hdr], acc))
        elif (al_num_eq(op, 3) and
            al_num_eq(nth(1, ins), 5) and
            (nth(3, ins) in drop_m) and
            al_num_eq(drop_m.get(nth(3, ins)), nth(2, ins))):
            return xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, done_pro, acc)
        elif (al_num_eq(op, 2) and
            al_num_eq(nth(2, ins), 5) and
            (nth(1, ins) in drop_m) and
            al_num_eq(drop_m.get(nth(1, ins)), nth(3, ins))):
            return xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, done_pro, acc)
        else:
            return xa_be_x64_framed_strip_cs(tail(xs), drop_m, new_hdr, done_pro, cons(ins, acc))

# Build `cs -> off` map for unused saves (absent from `used-cs`) and `kept` `(reg-name . off)` pairs for hdr tag.
# Names all 5 callee-saved GPRs (`rbx`, `r12`..`r15`) and returns nil if any kept register or `r12`/`r13` slot is unsupported.
# local
def xa_be_x64_framed_split_cs(saves, used_cs, drop_m, kept):
    if (saves is None):
        return cons(drop_m, reverse(kept))
    else:
        sv = head(saves)
        off = head(sv)
        r = tail(sv)
        if al_num_eq((used_cs & al_wrap((1 << (r & 63)))), 0):
            return xa_be_x64_framed_split_cs(tail(saves), used_cs, map_put(drop_m, r, off), kept)
        else:
            rn = ("rbx" if al_num_eq(r, 3) else ("r12" if al_num_eq(r, 12) else ("r13" if al_num_eq(r, 13) else ("r14" if al_num_eq(r, 14) else ("r15" if al_num_eq(r, 15) else None)))))
            q = (al_wrap((0 - off)) >> 3)
            if ((rn is None) or
                ((al_num_eq(r, 12) or al_num_eq(r, 13)) and
                    ((not al_num_eq((off & 7), 0)) or (q < 2) or (q > 6)))):
                return None
            else:
                return xa_be_x64_framed_split_cs(tail(saves), used_cs, drop_m, cons(cons(rn, off), kept))

# Trim unused callee-saved saves/restores in a framed `no-tc`+`noguard` function (when `crf` could not fire).
def xa_be_x64_trim_framed_cs(ir):
    sp = xa_be_x64_fcs_split_pro(ir, None)
    if (sp is None):
        return ir
    else:
        saves = nth(1, sp)
        sm = head(xa_be_x64_fcs_save_maps(saves, {}, {}))
        used = xa_be_x64_framed_used_cs(nth(2, sp), sm, 0)
        sd = xa_be_x64_framed_split_cs(saves, used, {}, None)
        if ((sd is None) or al_num_eq(al_len(head(sd)), 0)):
            return ir
        else:
            return xa_be_x64_framed_strip_cs(ir, head(sd), xa_be_x64_nhr_hdr_tag(tail(sd)), None, None)

# True when GPR `r` (non-callee-saved caller reg) is dead at label `lbl`: the target returns a constant
# (`mov r0, imm` / `xor r0, r0`) after optional callee-saved pops (`19`), `add rsp` (`11 4`), or rbp epilogue.
def xa_be_x64_pp_dead_at_lbl_p(r, lbl, lt_m, single_ret_p):
    tail_2 = lt_m.get(lbl)
    if ((tail_2 is None) or
        al_num_eq(r, 3) or
        al_num_eq(r, 4) or
        al_num_eq(r, 5) or
        al_num_eq(r, 12) or
        al_num_eq(r, 13) or
        al_num_eq(r, 14) or
        al_num_eq(r, 15)):
        return None
    else:
        return xa_be_x64_pp_const_ret_p(r, tail_2, 12, single_ret_p)

# True when GPR `r` is a caller-saved scratch register never used as a SysV argument (only rax=0, r10=10, r11=11).
# local
def xa_be_x64_pp_non_arg_p(r):
    return (al_bool(al_num_eq(r, 0)) or (al_bool(al_num_eq(r, 10)) or al_bool(al_num_eq(r, 11))))

# Walk up to `fuel` instructions at a target checking that `r` is never read before `ret` or an overwrite of `r`.
def xa_be_x64_pp_const_ret_p(r, xs, fuel: int, single_ret_p):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if al_num_eq(op, 21):
            if al_truthy(single_ret_p):
                return al_bool((not al_num_eq(r, 0)))
            else:
                return (al_bool(al_num_eq(r, 10)) or al_bool(al_num_eq(r, 11)))
        elif ((al_num_eq(op, 7) or al_num_eq(op, 9)) and al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
            return xa_be_x64_pp_non_arg_p(r)
        elif (al_num_eq(op, 4) and al_num_eq(head(tail(ins)), r)):
            return True
        elif ((al_num_eq(op, 27) or al_num_eq(op, 163)) and
            al_num_eq(head(tail(ins)), r) and
            al_num_eq(nth(2, ins), r)):
            return True
        elif (al_num_eq(op, 4) or
            ((al_num_eq(op, 27) or al_num_eq(op, 163)) and al_num_eq(head(tail(ins)), nth(2, ins)))):
            return xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        elif (al_num_eq(op, 2) and al_num_eq(nth(2, ins), 5) and (not al_num_eq(head(tail(ins)), r))):
            return xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        elif (al_num_eq(op, 33) and (not al_num_eq(head(tail(ins)), r))):
            return xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        elif (al_num_eq(op, 190) and
            (not al_num_eq(nth(1, ins), r)) and
            (not al_num_eq(nth(2, ins), r)) and
            (not al_num_eq(nth(3, ins), r))):
            return xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        elif (al_equal(ins, [1, 4, 5]) or
            al_num_eq(op, 19) or
            (al_num_eq(op, 11) and al_num_eq(head(tail(ins)), 4))):
            return xa_be_x64_pp_const_ret_p(r, tail(xs), al_wrap((fuel - 1)), single_ret_p)
        else:
            return None

# True when the first non-label instruction at label `lbl` in `lt-m` immediately overwrites GPR `a` without reading it.
def xa_be_x64_pp_lbl_overwrites_p(a, lbl, lt_m):
    return xa_be_x64_pp_first_ow_p(a, lt_m.get(lbl), 4)

# Walk up to `fuel` leading labels/NOPs checking if the first real instruction overwrites `a` without reading `a`.
# Single-base `[base+disp]` ops (`2, 14, 135`) check `base=(nth 2)`; indexed ops (`40, 42, 44, 120, 148, 187`) check both `base` and `idx`.
# local
def xa_be_x64_pp_first_ow_p(a, xs, fuel: int):
    if ((xs is None) or (fuel <= 0)):
        return None
    else:
        ins = head(xs)
        op = head(ins)
        if (al_num_eq(op, 0) or al_num_eq(op, 51) or al_num_eq(op, 191)):
            return xa_be_x64_pp_first_ow_p(a, tail(xs), al_wrap((fuel - 1)))
        elif (al_num_eq(op, 4) and al_num_eq(head(tail(ins)), a)):
            return True
        elif ((al_num_eq(op, 27) or al_num_eq(op, 163)) and
            al_num_eq(head(tail(ins)), a) and
            al_num_eq(nth(2, ins), a)):
            return True
        elif ((al_num_eq(op, 1) or
                al_num_eq(op, 2) or
                al_num_eq(op, 14) or
                al_num_eq(op, 38) or
                al_num_eq(op, 135) or
                al_num_eq(op, 143) or
                al_num_eq(op, 245)) and
            al_num_eq(head(tail(ins)), a) and
            (not al_num_eq(nth(2, ins), a))):
            return True
        elif ((al_num_eq(op, 40) or
                al_num_eq(op, 42) or
                al_num_eq(op, 44) or
                al_num_eq(op, 120) or
                al_num_eq(op, 148) or
                al_num_eq(op, 187) or
                al_num_eq(op, 246) or
                al_num_eq(op, 247)) and
            al_num_eq(head(tail(ins)), a) and
            (not al_num_eq(nth(2, ins), a)) and
            (not al_num_eq(nth(3, ins), a))):
            return True
        else:
            return None

# Tail-recursive worklist proving GPR `a` is overwritten before any read along every `(xs . fuel)` branch path.
# At `ret` (21) `r10`/`r11` are always dead; volatile non-return GPRs (`rcx,rdx,r8,r9`) are dead only when `single-ret-p` is true.
# local
def xa_be_x64_pp_ow_work(a, work, lt_m, single_ret_p):
    if (work is None):
        return True
    else:
        item = head(work)
        xs = head(item)
        fuel = tail(item)
        rest_w = tail(work)
        if ((xs is None) or (fuel <= 0)):
            return None
        else:
            ins = head(xs)
            op = head(ins)
            if (al_num_eq(op, 0) or al_num_eq(op, 51) or al_num_eq(op, 191) or al_num_eq(op, 186)):
                return xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
            elif al_num_eq(op, 21):
                if (al_num_eq(a, 10) or
                    al_num_eq(a, 11) or
                    (al_truthy(single_ret_p) and
                        (al_num_eq(a, 1) or al_num_eq(a, 2) or al_num_eq(a, 8) or al_num_eq(a, 9)))):
                    return xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p)
                else:
                    return None
            elif ((al_num_eq(op, 7) or al_num_eq(op, 9)) and al_truthy(xa_be_x64_noreturn_rt_p(nth(1, ins)))):
                if al_truthy(xa_be_x64_pp_non_arg_p(a)):
                    return xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p)
                else:
                    return None
            elif ((al_num_eq(op, 7) or al_num_eq(op, 8)) and (nth(1, ins) in lt_m)):
                return xa_be_x64_pp_ow_work(a, cons(cons(lt_m.get(nth(1, ins)), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
            elif (((al_num_eq(op, 1) or
                        al_num_eq(op, 2) or
                        al_num_eq(op, 14) or
                        al_num_eq(op, 38) or
                        al_num_eq(op, 135) or
                        al_num_eq(op, 143) or
                        al_num_eq(op, 245)) and
                    al_num_eq(head(tail(ins)), a) and
                    (not al_num_eq(nth(2, ins), a))) or
                ((al_num_eq(op, 40) or
                        al_num_eq(op, 42) or
                        al_num_eq(op, 44) or
                        al_num_eq(op, 120) or
                        al_num_eq(op, 148) or
                        al_num_eq(op, 187) or
                        al_num_eq(op, 246) or
                        al_num_eq(op, 247)) and
                    al_num_eq(head(tail(ins)), a) and
                    (not al_num_eq(nth(2, ins), a)) and
                    (not al_num_eq(nth(3, ins), a))) or
                (al_num_eq(op, 4) and al_num_eq(head(tail(ins)), a)) or
                ((al_num_eq(op, 27) or al_num_eq(op, 163)) and
                    al_num_eq(head(tail(ins)), a) and
                    al_num_eq(nth(2, ins), a))):
                return xa_be_x64_pp_ow_work(a, rest_w, lt_m, single_ret_p)
            elif (((al_num_eq(op, 1) or
                        al_num_eq(op, 2) or
                        al_num_eq(op, 14) or
                        al_num_eq(op, 38) or
                        al_num_eq(op, 135) or
                        al_num_eq(op, 143) or
                        al_num_eq(op, 245)) and
                    (not al_num_eq(head(tail(ins)), a)) and
                    (not al_num_eq(nth(2, ins), a))) or
                ((al_num_eq(op, 40) or
                        al_num_eq(op, 42) or
                        al_num_eq(op, 44) or
                        al_num_eq(op, 120) or
                        al_num_eq(op, 148) or
                        al_num_eq(op, 187) or
                        al_num_eq(op, 246) or
                        al_num_eq(op, 247)) and
                    (not al_num_eq(head(tail(ins)), a)) and
                    (not al_num_eq(nth(2, ins), a)) and
                    (not al_num_eq(nth(3, ins), a))) or
                ((al_num_eq(op, 4) or
                        al_num_eq(op, 10) or
                        al_num_eq(op, 11) or
                        al_num_eq(op, 12) or
                        al_num_eq(op, 13) or
                        al_num_eq(op, 31) or
                        al_num_eq(op, 32) or
                        al_num_eq(op, 33) or
                        al_num_eq(op, 34) or
                        al_num_eq(op, 35) or
                        al_num_eq(op, 36) or
                        al_num_eq(op, 61) or
                        al_num_eq(op, 62) or
                        al_num_eq(op, 137) or
                        al_num_eq(op, 138) or
                        al_num_eq(op, 207) or
                        al_num_eq(op, 141) or
                        al_num_eq(op, 142) or
                        al_num_eq(op, 183)) and
                    (not al_num_eq(head(tail(ins)), a))) or
                (al_num_eq(op, 140) and (not al_num_eq(nth(2, ins), a))) or
                ((al_num_eq(op, 22) or
                        al_num_eq(op, 25) or
                        al_num_eq(op, 26) or
                        al_num_eq(op, 27) or
                        al_num_eq(op, 23) or
                        al_num_eq(op, 24) or
                        al_num_eq(op, 28) or
                        al_num_eq(op, 163)) and
                    (not al_num_eq(head(tail(ins)), a)) and
                    (not al_num_eq(nth(2, ins), a))) or
                ((al_num_eq(op, 3) or al_num_eq(op, 39) or al_num_eq(op, 136) or al_num_eq(op, 144)) and
                    (not al_num_eq(head(tail(ins)), a)) and
                    (not al_num_eq(nth(3, ins), a))) or
                ((al_num_eq(op, 188) or al_num_eq(op, 190) or al_num_eq(op, 248)) and
                    (not al_num_eq(nth(1, ins), a)) and
                    (not al_num_eq(nth(2, ins), a)) and
                    (not al_num_eq(nth(3, ins), a))) or
                (al_num_eq(op, 77) and (not al_num_eq(head(tail(ins)), a)) and (not al_num_eq(nth(2, ins), a)))):
                return xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
            elif (al_num_eq(op, 5) or al_num_eq(op, 6)):
                tgt = nth(2, ins)
                if (al_truthy(xa_be_x64_pp_dead_at_lbl_p(a, tgt, lt_m, single_ret_p)) or
                    al_truthy(xa_be_x64_pp_lbl_overwrites_p(a, tgt, lt_m))):
                    return xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), rest_w), lt_m, single_ret_p)
                elif ((fuel > 12) and (tgt in lt_m)):
                    return xa_be_x64_pp_ow_work(a, cons(cons(tail(xs), al_wrap((fuel - 1))), cons(cons(lt_m.get(tgt), al_wrap((fuel - 12))), rest_w)), lt_m, single_ret_p)
                else:
                    return None
            else:
                return None

# True when `xs` overwrites GPR `a` without reading it (conservative: only `r10`/`r11` dead at `ret`).
def xa_be_x64_pp_overwrites_soon_p(a, xs, lt_m, fuel: int):
    return xa_be_x64_pp_ow_work(a, [cons(xs, fuel)], lt_m, None)

# Single-return-aware variant: treats volatile non-return GPRs (`rcx,rdx,r8,r9`) as dead at `ret` only when `single-ret-p` is true.
def xa_be_x64_pp_overwrites_soon_sr_p(a, xs, lt_m, fuel: int, single_ret_p):
    return xa_be_x64_pp_ow_work(a, [cons(xs, fuel)], lt_m, single_ret_p)

# True when `r` is dead at branch target `lbl` (either returning a constant or overwritten before any read).
def xa_be_x64_pp_dead_at_tgt_p(r, lbl, lt_m, single_ret_p):
    return al_or(
        xa_be_x64_pp_dead_at_lbl_p(r, lbl, lt_m, single_ret_p),
        lambda: al_or(
            xa_be_x64_pp_lbl_overwrites_p(r, lbl, lt_m),
            lambda: xa_be_x64_pp_overwrites_soon_sr_p(r, lt_m.get(lbl), lt_m, 36, single_ret_p)
        )
    )

# Scan reversed cmod data list `xs` (up to `lim` items) for an immutable 16B constant pool entry matching `(lo, hi)`
# whose label carries prefix `pfx` (`"xbx_dfk_"` or `"xbx_vb16_"`), returning the existing label or nil.
# local
def xa_be_x64_find_fp_pool_lbl(xs, lo, hi, pfx, lim):
    if ((xs is None) or (lim <= 0)):
        return None
    else:
        d0 = head(xs)
        r1 = tail(xs)
        if (pairp(d0) and
            al_eq(head(d0), 46) and
            al_equal(head(tail(d0)), hi) and
            pairp(r1) and
            pairp(head(r1)) and
            al_eq(head(head(r1)), 46) and
            al_equal(head(tail(head(r1))), lo)):
            r2 = tail(r1)
            if (pairp(r2) and
                pairp(head(r2)) and
                al_eq(head(head(r2)), 0) and
                stringp(head(tail(head(r2)))) and
                al_truthy((lambda p: (numberp(p) and al_bool((p >= 0))))(string_find(head(tail(head(r2))), pfx, 0))) and
                pairp(tail(r2)) and
                al_equal(head(tail(r2)), [50])):
                return head(tail(head(r2)))
            else:
                return xa_be_x64_find_fp_pool_lbl(r1, lo, hi, pfx, al_wrap((lim - 1)))
        else:
            return xa_be_x64_find_fp_pool_lbl(r1, lo, hi, pfx, al_wrap((lim - 1)))

# Load a deduplicated 16-byte static data constant `(lo, hi)` into `xreg` via RIP-relative `movdqu` (op 180),
# reusing any matching `pfx` pool slot already emitted in `cmod`.
def xa_be_x64_emit_pool_v16_load(lo, hi, pfx, xreg, st):
    hit = xa_be_x64_find_fp_pool_lbl(xa_cmod_xcmdata(nth(2, st)), lo, hi, pfx, 512)
    if (not (hit is None)):
        return xa_be_x64_emit([180, xreg, hit], st)
    else:
        lp = xa_be_x64_new_data_lbl(pfx, st)
        lbl = head(lp)
        st1 = tail(lp)
        cm1 = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (lambda __th_4: xa_cmod_emit_data([46, hi], __th_4))(xa_cmod_emit_data([46, lo], __th_3))
                        )(xa_cmod_emit_data([0, lbl], __th_2))
                )(xa_cmod_emit_data([50], __th_1))
        )(nth(2, st1))
        return xa_be_x64_emit([180, xreg, lbl], [nth(0, st1), nth(1, st1), cm1])

# Materialize 64-bit IEEE-754 bits into `xreg`: `pxor` for +0.0 (never -0.0), else deduplicated RIP-relative `movdqu`.
def xa_be_x64_emit_f64_bits_xmm(bits, xreg, st):
    if al_equal(bits, 0):
        return xa_be_x64_emit([168, xreg, xreg], st)
    else:
        return xa_be_x64_emit_pool_v16_load(bits, 0, "xbx_dfk_", xreg, st)

# Load an AIR operand into `xreg`, pooling `imm-f` constants via `xa-be-x64-emit-f64-bits-xmm` and narrowing to f32
# via `cvtsd2ss` when `ety` is `"f32"` (skipping `cvtsd2ss` for +0.0).
def xa_be_x64_load_op_xmm_pooled(op, ety, xreg, loc_map, vmap, fr, data_map, st):
    if al_eq(xa_air_v_op_tag(op), sym("imm-f")):
        bits = xa_be_a64_imm_f_bits(xa_air_v_op_arg1(op))
        if al_equal(bits, 0):
            return xa_be_x64_emit([168, xreg, xreg], st)
        else:
            st1 = xa_be_x64_emit_pool_v16_load(bits, 0, "xbx_dfk_", xreg, st)
            if al_equal(ety, "f32"):
                return xa_be_x64_emit([117, xreg, xreg], st1)
            else:
                return st1
    else:
        st1 = xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st)
        if (al_equal(ety, "f32") and (not al_eq(xa_air_v_op_tag(op), sym("var")))):
            return xa_be_x64_emit([117, xreg, xreg], st1)
        else:
            return st1

