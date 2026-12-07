# [Alien pure view (python) | 57 fns, 0 structs | 0 effectful]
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

# Emit `dst = SubWord(src)` for a 32-bit word: broadcast it to all four columns so ShiftRows is the identity, then
# AESE against the zero key in v6 (clobbers v7).
# local
def xa_a64ae_subword(acc, dst, src):
    __th_1 = acc
    __th_2 = cons([sym("v-dup-gpr"), sym("s4"), 7, src], __th_1)
    __th_3 = cons([sym("v-aese"), 7, 6], __th_2)
    return cons([sym("v-umov-s"), dst, 7, 0], __th_3)

# Store 32-bit words from registers `regs` to consecutive `[sp + off]` slots.
# local
def xa_a64ae_store_words(acc, regs, off):
    if (regs is None):
        return acc
    else:
        return xa_a64ae_store_words(cons([sym("str-w"), head(regs), 31, off], acc), tail(regs), (off + 4))

# Load 32-bit words from `[base + off]` into registers `regs`.
# local
def xa_a64ae_load_words(acc, regs, base, off):
    if (regs is None):
        return acc
    else:
        return xa_a64ae_load_words(cons([sym("ldr-w"), head(regs), base, off], acc), tail(regs), base, (off + 4))

# Apply the FIPS 197 prefix chain `w[0] ^= t; w[i] ^= w[i-1]` over registers `regs`.
# local
def xa_a64ae_chain(acc, prev, regs):
    if (regs is None):
        return acc
    else:
        return xa_a64ae_chain(cons([sym("eor-r"), head(regs), head(regs), prev], acc), head(regs), tail(regs))

# Emit one expansion step: `t` = SubWord(`src`) (rotated with rcon when `rcon` > 0), chain over `regs`, store at
# `[sp + off]` (uses x9, x10).
# local
def xa_a64ae_exp_step(acc, src, rcon, regs, off):
    a0 = xa_a64ae_subword(acc, 9, src)
    a1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                cons([sym("eor-r"), 9, 9, 10], __th_3)
                        )(cons([sym("movz"), 10, rcon, 0], __th_2))
                )(cons([sym("ror-i32"), 9, 9, 8], __th_1))
        )(a0)
        if (rcon > 0)
        else a0
    )
    return xa_a64ae_store_words(xa_a64ae_chain(a1, 9, regs), regs, off)

# AES-128 schedule rounds from words x1..x4 into `[sp + off]`.
# local
def xa_a64ae_exp128_loop(acc, rcons, off):
    if (rcons is None):
        return acc
    else:
        return xa_a64ae_exp128_loop(xa_a64ae_exp_step(acc, 4, head(rcons), [1, 2, 3, 4], off), tail(rcons), (off + 16))

# AES-256 schedule rounds from words x1..x8: even keys from SubWord(RotWord(w7)) + rcon, odd keys from SubWord(w3).
# local
def xa_a64ae_exp256_loop(acc, rcons, off):
    a1 = xa_a64ae_exp_step(acc, 8, head(rcons), [1, 2, 3, 4], off)
    if (tail(rcons) is None):
        return a1
    else:
        return xa_a64ae_exp256_loop(xa_a64ae_exp_step(a1, 4, 0, [5, 6, 7, 8], (off + 16)), tail(rcons), (off + 32))

# Load round keys rk[i..nr] from `[sp + 16 * i]` into v(16 + i).
# local
def xa_a64ae_load_keys(acc, i, nr):
    if (i > nr):
        return acc
    else:
        return xa_a64ae_load_keys(cons([sym("ldr-q"), (16 + i), 31, (16 * i)], acc), (i + 1), nr)

# Expand the AES key at `[x11]` (`nr` = 10: 16 bytes, 14: 32 bytes) into `[sp + 0..]` and v16..v(16 + nr).
# Clobbers x1..x10, v6 and v7.
# local
def xa_a64ae_expand(acc, nr):
    a0 = cons([sym("v-movi0"), 6], acc)
    return xa_a64ae_load_keys((
        xa_a64ae_exp256_loop(xa_a64ae_store_words(xa_a64ae_load_words(a0, [1, 2, 3, 4, 5, 6, 7, 8], 11, 0), [1, 2, 3, 4, 5, 6, 7, 8], 0), [1, 2, 4, 8, 16, 32, 64], 32)
        if al_num_eq(nr, 14)
        else xa_a64ae_exp128_loop(xa_a64ae_store_words(xa_a64ae_load_words(a0, [1, 2, 3, 4], 11, 0), [1, 2, 3, 4], 0), [1, 2, 4, 8, 16, 32, 64, 128, 27, 54], 16)
    ), 0, nr)

# Apply AES rounds r..nr to block register `b` (AESE + AESMC pairs, final AESE + EOR with rk[nr]).
# local
def xa_a64ae_enc1_loop(acc, b, r, nr):
    if al_num_eq(r, (nr - 1)):
        return cons([sym("v-eor"), b, b, (16 + nr)], cons([sym("v-aese"), b, (16 + r)], acc))
    else:
        return xa_a64ae_enc1_loop(cons([sym("v-aesmc"), b, b], cons([sym("v-aese"), b, (16 + r)], acc)), b, (r + 1), nr)

# Encrypt block register `b` in place with `nr` rounds.
# local
def xa_a64ae_enc1(acc, b, nr):
    return xa_a64ae_enc1_loop(acc, b, 0, nr)

# Apply AES rounds r..nr to the 4 independent blocks v0..v3, keeping fusible AESE/AESMC pairs adjacent.
# local
def xa_a64ae_enc4_loop(acc, r, nr):
    if al_num_eq(r, (nr - 1)):
        __th_1 = acc
        __th_2 = cons([sym("v-aese"), 0, (16 + r)], __th_1)
        __th_3 = cons([sym("v-aese"), 1, (16 + r)], __th_2)
        __th_4 = cons([sym("v-aese"), 2, (16 + r)], __th_3)
        __th_5 = cons([sym("v-aese"), 3, (16 + r)], __th_4)
        __th_6 = cons([sym("v-eor"), 0, 0, (16 + nr)], __th_5)
        __th_7 = cons([sym("v-eor"), 1, 1, (16 + nr)], __th_6)
        __th_8 = cons([sym("v-eor"), 2, 2, (16 + nr)], __th_7)
        return cons([sym("v-eor"), 3, 3, (16 + nr)], __th_8)
    else:
        return xa_a64ae_enc4_loop((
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
                                                                        cons([sym("v-aesmc"), 3, 3], __th_8)
                                                                )(cons([sym("v-aese"), 3, (16 + r)], __th_7))
                                                        )(cons([sym("v-aesmc"), 2, 2], __th_6))
                                                )(cons([sym("v-aese"), 2, (16 + r)], __th_5))
                                        )(cons([sym("v-aesmc"), 1, 1], __th_4))
                                )(cons([sym("v-aese"), 1, (16 + r)], __th_3))
                        )(cons([sym("v-aesmc"), 0, 0], __th_2))
                )(cons([sym("v-aese"), 0, (16 + r)], __th_1))
        )(acc), (r + 1), nr)

# Start a 128x128 product of block register `a` by H power `h`: v4 = a.lo*h.lo, v5 = a.hi*h.hi,
# v6 = a.hi*h.lo ^ a.lo*h.hi (clobbers `a` and v7).
# local
def xa_a64ae_mul_first(acc, a, h):
    __th_1 = acc
    __th_2 = cons([sym("v-pmull"), 4, a, h], __th_1)
    __th_3 = cons([sym("v-pmull2"), 5, a, h], __th_2)
    __th_4 = cons([sym("v-ext"), a, a, a, 8], __th_3)
    __th_5 = cons([sym("v-pmull"), 6, a, h], __th_4)
    __th_6 = cons([sym("v-pmull2"), 7, a, h], __th_5)
    return cons([sym("v-eor"), 6, 6, 7], __th_6)

# Accumulate a further product `a * h` into v4/v5/v6 (clobbers `a` and v7).
# local
def xa_a64ae_mul_acc(acc, a, h):
    __th_1 = acc
    __th_2 = cons([sym("v-pmull"), 7, a, h], __th_1)
    __th_3 = cons([sym("v-eor"), 4, 4, 7], __th_2)
    __th_4 = cons([sym("v-pmull2"), 7, a, h], __th_3)
    __th_5 = cons([sym("v-eor"), 5, 5, 7], __th_4)
    __th_6 = cons([sym("v-ext"), a, a, a, 8], __th_5)
    __th_7 = cons([sym("v-pmull"), 7, a, h], __th_6)
    __th_8 = cons([sym("v-eor"), 6, 6, 7], __th_7)
    __th_9 = cons([sym("v-pmull2"), 7, a, h], __th_8)
    return cons([sym("v-eor"), 6, 6, 7], __th_9)

# Reduce the 256-bit product (lo v4, hi v5, middle v6) into `out`: fold word 3 then word 2 by 0x87 (v15).
# local
def xa_a64ae_reduce(acc, out):
    __th_1 = acc
    __th_2 = cons([sym("v-ext"), 7, 4, 5, 8], __th_1)
    __th_3 = cons([sym("v-eor"), 6, 6, 7], __th_2)
    __th_4 = cons([sym("v-pmull2"), 7, 5, 15], __th_3)
    __th_5 = cons([sym("v-eor"), 6, 6, 7], __th_4)
    __th_6 = cons([sym("v-pmull2"), 7, 6, 15], __th_5)
    __th_7 = cons([sym("v-zip1-d"), out, 4, 6], __th_6)
    return cons([sym("v-eor"), out, out, 7], __th_7)

# GHASH one raw block in v0 into X (v8): X = (X ^ rbit(v0)) * H.
# local
def xa_a64ae_hash1(acc):
    return xa_a64ae_reduce(xa_a64ae_mul_first((
        lambda __th_1:
            (lambda __th_2: cons([sym("v-eor"), 0, 0, 8], __th_2))(cons([sym("v-rbit"), 0, 0], __th_1))
    )(acc), 0, 11), 8)

# GHASH 4 raw blocks v0..v3 with one reduction: X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H.
# local
def xa_a64ae_hash4(acc):
    a0 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (lambda __th_5: cons([sym("v-eor"), 0, 0, 8], __th_5))(cons([sym("v-rbit"), 3, 3], __th_4))
                            )(cons([sym("v-rbit"), 2, 2], __th_3))
                    )(cons([sym("v-rbit"), 1, 1], __th_2))
            )(cons([sym("v-rbit"), 0, 0], __th_1))
    )(acc)
    a1 = xa_a64ae_mul_acc(xa_a64ae_mul_first(a0, 0, 14), 1, 13)
    return xa_a64ae_reduce(xa_a64ae_mul_acc(xa_a64ae_mul_acc(a1, 2, 12), 3, 11), 8)

# Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0. The up-counting
# frame index x16 = 240 + i < 240 + cnt bounds every stack store to the block (clobbers `src`, `cnt`, x16, x17).
# local
def xa_a64ae_partial(acc, lbl, src, cnt):
    __th_1 = acc
    __th_2 = cons([sym("str-x"), 31, 31, 240], __th_1)
    __th_3 = cons([sym("str-x"), 31, 31, 248], __th_2)
    __th_4 = cons([sym("movz"), 16, 240, 0], __th_3)
    __th_5 = cons([sym("sub-i"), src, src, 240], __th_4)
    __th_6 = cons([sym("add-i"), cnt, cnt, 240], __th_5)
    __th_7 = cons([sym("lbl"), lbl], __th_6)
    __th_8 = cons([sym("ldr-rb"), 17, src, 16, 0], __th_7)
    __th_9 = cons([sym("str-rb"), 17, 31, 16, 0], __th_8)
    __th_10 = cons([sym("add-i"), 16, 16, 1], __th_9)
    __th_11 = cons([sym("cmp-r"), 16, cnt], __th_10)
    __th_12 = cons([sym("bcond"), "lo", lbl], __th_11)
    return cons([sym("ldr-q"), 0, 31, 240], __th_12)

# GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
# `p` must be unique per call site. Clobbers `ptr` and `len` (the partial-block copy leaves them biased, not at
# the buffer end), so callers reload them before reuse.
# local
def xa_a64ae_hash_buf(acc, p, ptr, len_2):
    a0 = (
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
                                                                            cons([sym("sub-i"), len_2, len_2, 64], __th_9)
                                                                    )(cons([sym("add-i"), ptr, ptr, 64], __th_8))
                                                            )(cons([sym("ldr-q"), 3, ptr, 48], __th_7))
                                                    )(cons([sym("ldr-q"), 2, ptr, 32], __th_6))
                                            )(cons([sym("ldr-q"), 1, ptr, 16], __th_5))
                                    )(cons([sym("ldr-q"), 0, ptr, 0], __th_4))
                            )(cons([sym("bcond"), "lo", (p + "1")], __th_3))
                    )(cons([sym("cmp-i"), len_2, 64], __th_2))
            )(cons([sym("lbl"), (p + "4")], __th_1))
    )(acc)
    a1 = (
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
                                                            cons([sym("sub-i"), len_2, len_2, 16], __th_7)
                                                    )(cons([sym("add-i"), ptr, ptr, 16], __th_6))
                                            )(cons([sym("ldr-q"), 0, ptr, 0], __th_5))
                                    )(cons([sym("bcond"), "lo", (p + "r")], __th_4))
                            )(cons([sym("cmp-i"), len_2, 16], __th_3))
                    )(cons([sym("lbl"), (p + "1")], __th_2))
            )(cons([sym("b"), (p + "4")], __th_1))
    )(xa_a64ae_hash4(a0))
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            cons([sym("cbz"), len_2, (p + "d")], __th_3)
                    )(cons([sym("lbl"), (p + "r")], __th_2))
            )(cons([sym("b"), (p + "1")], __th_1))
    )(xa_a64ae_hash1(a1))
    return cons([sym("lbl"), (p + "d")], xa_a64ae_hash1(xa_a64ae_partial(a2, (p + "c"), ptr, len_2)))

# Advance the CTR state and write the next big-endian counter block into `b`.
# local
def xa_a64ae_ctr_next(acc, b):
    __th_1 = acc
    __th_2 = cons([sym("v-add"), sym("s4"), 9, 9, 10], __th_1)
    return cons([sym("v-rev32"), b, 9], __th_2)

# Emit the leaf prologue: frame, d8..d15 saves, ctx in x15, key schedule for `nr` rounds.
# local
def xa_a64ae_gcm_prologue(acc, nr):
    return xa_a64ae_expand((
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
                                                    (lambda __th_7: cons([sym("ldr-x"), 11, 15, 0], __th_7))(cons([sym("mov-rr"), 15, 0], __th_6))
                                            )(cons([sym("stp-d-off"), 14, 15, 31, 42], __th_5))
                                    )(cons([sym("stp-d-off"), 12, 13, 31, 40], __th_4))
                            )(cons([sym("stp-d-off"), 10, 11, 31, 38], __th_3))
                    )(cons([sym("stp-d-off"), 8, 9, 31, 36], __th_2))
            )(cons([sym("sub-i"), 31, 31, 352], __th_1))
    )(acc), nr)

# Emit GCM setup: G, H^1..H^4, J0, E(K, J0) at `[sp + 256]`, CTR state, increment, zero X, ctx fields in x2..x9.
# local
def xa_a64ae_gcm_setup(acc, nr):
    a0 = (
        lambda __th_1:
            (lambda __th_2: cons([sym("v-mov"), 0, 11], __th_2))(cons([sym("v-rbit"), 11, 0], __th_1))
    )(xa_a64ae_enc1((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                cons([sym("v-movi0"), 0], __th_3)
                        )(cons([sym("v-dup-gpr"), sym("d2"), 15, 9], __th_2))
                )(cons([sym("movz"), 9, 135, 0], __th_1))
        )(acc), 0, nr))
    a1 = xa_a64ae_reduce(xa_a64ae_mul_first(a0, 0, 11), 12)
    a2 = xa_a64ae_reduce(xa_a64ae_mul_first(cons([sym("v-mov"), 0, 12], a1), 0, 11), 13)
    a3 = xa_a64ae_reduce(xa_a64ae_mul_first(cons([sym("v-mov"), 0, 13], a2), 0, 11), 14)
    a4 = (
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
                                                                    (lambda __th_9: cons([sym("v-mov"), 0, 9], __th_9))(cons([sym("ldr-q"), 9, 31, 240], __th_8))
                                                            )(cons([sym("str-w"), 12, 31, 252], __th_7))
                                                    )(cons([sym("movz"), 12, 256, 1], __th_6))
                                            )(cons([sym("str-w"), 11, 31, 248], __th_5))
                                    )(cons([sym("str-x"), 10, 31, 240], __th_4))
                            )(cons([sym("ldr-w"), 11, 2, 8], __th_3))
                    )(cons([sym("ldr-x"), 10, 2, 0], __th_2))
            )(cons([sym("ldr-x"), 2, 15, 8], __th_1))
    )(a3)
    __th_1 = xa_a64ae_enc1(a4, 0, nr)
    __th_2 = cons([sym("str-q"), 0, 31, 256], __th_1)
    __th_3 = cons([sym("v-rev32"), 9, 9], __th_2)
    __th_4 = cons([sym("v-movi0"), 10], __th_3)
    __th_5 = cons([sym("movz"), 12, 1, 0], __th_4)
    __th_6 = cons([sym("v-ins-s"), 10, 12, 3], __th_5)
    __th_7 = cons([sym("v-movi0"), 8], __th_6)
    __th_8 = cons([sym("ldr-x"), 3, 15, 16], __th_7)
    __th_9 = cons([sym("ldr-x"), 4, 15, 24], __th_8)
    __th_10 = cons([sym("ldr-x"), 5, 15, 32], __th_9)
    __th_11 = cons([sym("ldr-x"), 6, 15, 40], __th_10)
    __th_12 = cons([sym("ldr-x"), 7, 15, 48], __th_11)
    __th_13 = cons([sym("ldr-x"), 8, 15, 56], __th_12)
    return cons([sym("ldr-x"), 9, 15, 64], __th_13)

# Emit the 4-block and 1-block CTR loops (x10 = in, x11 = remaining, x12 = out); seal hashes each ciphertext group.
# local
def xa_a64ae_gcm_ctr_bulk(acc, nr, p):
    a0 = (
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
                                                            cons([sym("bcond"), "lo", (p + "_b1")], __th_7)
                                                    )(cons([sym("cmp-i"), 11, 64], __th_6))
                                            )(cons([sym("lbl"), (p + "_b4")], __th_5))
                                    )(cons([sym("mov-rr"), 12, 7], __th_4))
                            )(cons([sym("mov-rr"), 11, 6], __th_3))
                    )(cons([sym("mov-rr"), 10, 5], __th_2))
            )(cons([sym("lbl"), (p + "_ctr")], __th_1))
    )(acc)
    a1 = xa_a64ae_ctr_next(xa_a64ae_ctr_next(xa_a64ae_ctr_next(xa_a64ae_ctr_next(a0, 0), 1), 2), 3)
    a2 = (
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
                                                                                                                                    cons([sym("cbnz"), 9, (p + "_b4")], __th_16)
                                                                                                                            )(cons([sym("sub-i"), 11, 11, 64], __th_15))
                                                                                                                    )(cons([sym("add-i"), 12, 12, 64], __th_14))
                                                                                                            )(cons([sym("add-i"), 10, 10, 64], __th_13))
                                                                                                    )(cons([sym("str-q"), 3, 12, 48], __th_12))
                                                                                            )(cons([sym("str-q"), 2, 12, 32], __th_11))
                                                                                    )(cons([sym("str-q"), 1, 12, 16], __th_10))
                                                                            )(cons([sym("str-q"), 0, 12, 0], __th_9))
                                                                    )(cons([sym("v-eor"), 3, 3, 7], __th_8))
                                                            )(cons([sym("v-eor"), 2, 2, 6], __th_7))
                                                    )(cons([sym("v-eor"), 1, 1, 5], __th_6))
                                            )(cons([sym("v-eor"), 0, 0, 4], __th_5))
                                    )(cons([sym("ldr-q"), 7, 10, 48], __th_4))
                            )(cons([sym("ldr-q"), 6, 10, 32], __th_3))
                    )(cons([sym("ldr-q"), 5, 10, 16], __th_2))
            )(cons([sym("ldr-q"), 4, 10, 0], __th_1))
    )(xa_a64ae_enc4_loop(a1, 0, nr))
    a3 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    cons([sym("bcond"), "lo", (p + "_rem")], __th_4)
                            )(cons([sym("cmp-i"), 11, 16], __th_3))
                    )(cons([sym("lbl"), (p + "_b1")], __th_2))
            )(cons([sym("b"), (p + "_b4")], __th_1))
    )(xa_a64ae_hash4(a2))
    a4 = (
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
                                                            cons([sym("cbnz"), 9, (p + "_b1")], __th_7)
                                                    )(cons([sym("sub-i"), 11, 11, 16], __th_6))
                                            )(cons([sym("add-i"), 12, 12, 16], __th_5))
                                    )(cons([sym("add-i"), 10, 10, 16], __th_4))
                            )(cons([sym("str-q"), 0, 12, 0], __th_3))
                    )(cons([sym("v-eor"), 0, 0, 4], __th_2))
            )(cons([sym("ldr-q"), 4, 10, 0], __th_1))
    )(xa_a64ae_enc1(xa_a64ae_ctr_next(a3, 0), 0, nr))
    return cons([sym("b"), (p + "_b1")], xa_a64ae_hash1(a4))

# Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal. The
# up-counting frame index x16 = 240 + i < 240 + x11 (x17 = x16 + 32) bounds every stack access to those blocks.
# local
def xa_a64ae_gcm_ctr_tail(acc, nr, p):
    a0 = (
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
                                                                                                                                                            cons([sym("ldr-q"), 0, 31, 272], __th_19)
                                                                                                                                                    )(cons([sym("cbnz"), 9, (p + "_ok")], __th_18))
                                                                                                                                            )(cons([sym("bcond"), "lo", (p + "_rlp")], __th_17))
                                                                                                                                    )(cons([sym("cmp-r"), 16, 11], __th_16))
                                                                                                                            )(cons([sym("add-i"), 16, 16, 1], __th_15))
                                                                                                                    )(cons([sym("str-rb"), 13, 31, 17, 0], __th_14))
                                                                                                            )(cons([sym("add-i"), 17, 16, 32], __th_13))
                                                                                                    )(cons([sym("str-rb"), 13, 12, 16, 0], __th_12))
                                                                                            )(cons([sym("eor-r"), 13, 13, 14], __th_11))
                                                                                    )(cons([sym("ldr-rb"), 14, 31, 16, 0], __th_10))
                                                                            )(cons([sym("ldr-rb"), 13, 10, 16, 0], __th_9))
                                                                    )(cons([sym("lbl"), (p + "_rlp")], __th_8))
                                                            )(cons([sym("add-i"), 11, 11, 240], __th_7))
                                                    )(cons([sym("sub-i"), 12, 12, 240], __th_6))
                                            )(cons([sym("sub-i"), 10, 10, 240], __th_5))
                                    )(cons([sym("movz"), 16, 240, 0], __th_4))
                            )(cons([sym("str-x"), 31, 31, 280], __th_3))
                    )(cons([sym("str-x"), 31, 31, 272], __th_2))
            )(cons([sym("str-q"), 0, 31, 240], __th_1))
    )(xa_a64ae_enc1(xa_a64ae_ctr_next((
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("cbz"), 11, (p + "_pdone")], __th_2)
                )(cons([sym("lbl"), (p + "_rem")], __th_1))
        )(acc), 0), 0, nr))
    __th_1 = xa_a64ae_hash1(a0)
    __th_2 = cons([sym("lbl"), (p + "_pdone")], __th_1)
    return cons([sym("cbnz"), 9, (p + "_ok")], __th_2)

# Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue, which
# restores d8..d15 and then zeroes v0..v7, v16..v31 and the key schedule / scratch frame [sp + 0, 288).
# local
def xa_a64ae_gcm_final(acc, p):
    a0 = (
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
                                                                                    cons([sym("ldr-q"), 0, 31, 240], __th_10)
                                                                            )(cons([sym("str-x"), 14, 31, 248], __th_9))
                                                                    )(cons([sym("str-x"), 13, 31, 240], __th_8))
                                                            )(cons([sym("rev"), 14, 14], __th_7))
                                                    )(cons([sym("rev"), 13, 13], __th_6))
                                            )(cons([sym("ubfm"), 14, 14, 61, 60], __th_5))
                                    )(cons([sym("ubfm"), 13, 13, 61, 60], __th_4))
                            )(cons([sym("ldr-x"), 14, 15, 40], __th_3))
                    )(cons([sym("ldr-x"), 13, 15, 24], __th_2))
            )(cons([sym("lbl"), (p + "_len")], __th_1))
    )(acc)
    __th_1 = xa_a64ae_hash1(a0)
    __th_2 = cons([sym("v-rbit"), 0, 8], __th_1)
    __th_3 = cons([sym("ldr-q"), 1, 31, 256], __th_2)
    __th_4 = cons([sym("v-eor"), 0, 0, 1], __th_3)
    __th_5 = cons([sym("cbz"), 9, (p + "_st")], __th_4)
    __th_6 = cons([sym("ldr-q"), 1, 8, 0], __th_5)
    __th_7 = cons([sym("v-eor"), 0, 0, 1], __th_6)
    __th_8 = cons([sym("v-umov-d"), 13, 0, 0], __th_7)
    __th_9 = cons([sym("v-umov-d"), 14, 0, 1], __th_8)
    __th_10 = cons([sym("orr-r"), 13, 13, 14], __th_9)
    __th_11 = cons([sym("cbz"), 13, (p + "_ctr")], __th_10)
    __th_12 = cons([sym("movz"), 0, 0, 0], __th_11)
    __th_13 = cons([sym("b"), (p + "_ret")], __th_12)
    __th_14 = cons([sym("lbl"), (p + "_st")], __th_13)
    __th_15 = cons([sym("str-q"), 0, 8, 0], __th_14)
    __th_16 = cons([sym("lbl"), (p + "_ok")], __th_15)
    __th_17 = cons([sym("movz"), 0, 1, 0], __th_16)
    __th_18 = cons([sym("lbl"), (p + "_ret")], __th_17)
    __th_19 = cons([sym("ldp-d-off"), 8, 9, 31, 36], __th_18)
    __th_20 = cons([sym("ldp-d-off"), 10, 11, 31, 38], __th_19)
    __th_21 = cons([sym("ldp-d-off"), 12, 13, 31, 40], __th_20)
    __th_22 = cons([sym("ldp-d-off"), 14, 15, 31, 42], __th_21)
    __th_23 = xa_a64ae_wipe_tail(288, __th_22)
    __th_24 = cons([sym("add-i"), 31, 31, 352], __th_23)
    __th_25 = cons([sym("str-x"), 31, 28, 224], __th_24)
    return cons([sym("ret")], __th_25)

# Emit a complete AES-GCM leaf at label `lbl` for `nr` rounds with local label prefix `p`.
# Flow: AAD hash; open hashes the ciphertext, verifies, then runs CTR; seal runs CTR + hash, then the tag.
# local
def xa_a64ae_gcm_ir(lbl, nr, p):
    a0 = xa_a64ae_gcm_setup(xa_a64ae_gcm_prologue([[sym("lbl"), lbl]], nr), nr)
    a1 = cons([sym("cbz"), 9, (p + "_ctr")], xa_a64ae_hash_buf(a0, (p + "_aad"), 3, 4))
    a2 = (
        lambda __th_1:
            (lambda __th_2: cons([sym("mov-rr"), 11, 6], __th_2))(cons([sym("mov-rr"), 10, 5], __th_1))
    )(a1)
    a3 = cons([sym("b"), (p + "_len")], xa_a64ae_hash_buf(a2, (p + "_auth"), 10, 11))
    a4 = xa_a64ae_gcm_ctr_tail(xa_a64ae_gcm_ctr_bulk(a3, nr, p), nr, p)
    return reverse(xa_a64ae_gcm_final(a4, p))

# Zero v0..v7 and v16..v31, then store v0 over the frame `[sp + 0, n)` (round keys and scratch blocks), so no key
# schedule, keystream or GHASH state survives a leaf's return.
# local
def xa_a64ae_wipe_tail(n, acc):
    return xa_a64ae_wipe_frame(xa_a64ae_zero_vregs(acc, [0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]), 0, n)

# Emit zero stores of v0 over `[sp + off, n)` in 16-byte steps.
# local
def xa_a64ae_wipe_frame(acc, off, n):
    if (off >= n):
        return acc
    else:
        return xa_a64ae_wipe_frame(cons([sym("str-q"), 0, 31, off], acc), (off + 16), n)

# Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only; the
# registers and the 176-byte key schedule frame are zeroed before return).
# local
def xa_a64ae_ecb_ir(lbl):
    a0 = xa_a64ae_expand((
        lambda __th_1:
            (
                lambda __th_2:
                    cons([sym("ldr-x"), 11, 0, 0], __th_2)
            )(cons([sym("sub-i"), 31, 31, 176], __th_1))
    )([[sym("lbl"), lbl]]), 10)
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
                                                        (lambda __th_7: cons([sym("ret")], __th_7))(cons([sym("str-x"), 31, 28, 224], __th_6))
                                                )(cons([sym("movz"), 0, 0, 0], __th_5))
                                        )(cons([sym("add-i"), 31, 31, 176], __th_4))
                                )(xa_a64ae_wipe_tail(176, __th_3))
                        )(cons([sym("str-q"), 0, 13, 0], __th_2))
                )(cons([sym("ldr-x"), 13, 0, 16], __th_1))
        )(xa_a64ae_enc1((
                lambda __th_1:
                    (lambda __th_2: cons([sym("ldr-q"), 0, 12, 0], __th_2))(cons([sym("ldr-x"), 12, 0, 8], __th_1))
            )(a0), 0, 10))
    )

# Little-endian 32-bit word of the bytes of `s` at `off..off+3`, zero past the end.
# local
def xa_a64ae_str_u32(s, off):
    b0 = (al_at(s, off) if (off < al_len(s)) else 0)
    b1 = (al_at(s, (off + 1)) if ((off + 1) < al_len(s)) else 0)
    b2 = (al_at(s, (off + 2)) if ((off + 2) < al_len(s)) else 0)
    b3 = (al_at(s, (off + 3)) if ((off + 3) < al_len(s)) else 0)
    return (b0 + (256 * (b1 + (256 * (b2 + (256 * b3))))))

# Materialize the NUL-terminated string `s` at `[sp + off..]` with movz/movk + str-w (uses x12).
# local
def xa_a64ae_stack_str(acc, s, off):
    if (off > al_len(s)):
        return acc
    else:
        return xa_a64ae_stack_str(cons([sym("str-w"), 12, 31, off], xa_be_a64_emit_imm64_onto(12, xa_a64ae_str_u32(s, off), acc)), s, (off + 4))

# Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, bit 5 (32) = NEON ChaCha20 keystream leaf
# (baseline Advanced SIMD), bit 1 (2) = AESE + PMULL usable. Walks the saved envp (an exact `ALIEN_NO_HW_AEAD=1`
# forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and 4 (PMULL). A zero `rt_cli_envp` (C-main
# embeddings) reports the portable path.
# local
def xa_a64ae_probe_ir(lbl):
    a0 = xa_a64ae_stack_str(cons([sym("sub-i"), 31, 31, 32], [[sym("lbl"), lbl]]), "ALIEN_NO_HW_AEAD=1", 0)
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
                                                                                                                                                                                                                                                                                (lambda __th_34: cons([sym("ret")], __th_34))(cons([sym("str-x"), 31, 28, 224], __th_33))
                                                                                                                                                                                                                                                                        )(cons([sym("add-i"), 31, 31, 32], __th_32))
                                                                                                                                                                                                                                                                )(cons([sym("lbl"), ".La_aeadp_ret"], __th_31))
                                                                                                                                                                                                                                                        )(cons([sym("movz"), 0, 35, 0], __th_30))
                                                                                                                                                                                                                                                )(cons([sym("tbz"), 11, 4, ".La_aeadp_ret"], __th_29))
                                                                                                                                                                                                                                        )(cons([sym("tbz"), 11, 3, ".La_aeadp_ret"], __th_28))
                                                                                                                                                                                                                                )(cons([sym("bcond"), "ne", ".La_aeadp_aux"], __th_27))
                                                                                                                                                                                                                        )(cons([sym("cmp-i"), 10, 16], __th_26))
                                                                                                                                                                                                                )(cons([sym("cbz"), 10, ".La_aeadp_ret"], __th_25))
                                                                                                                                                                                                        )(cons([sym("add-i"), 9, 9, 16], __th_24))
                                                                                                                                                                                                )(cons([sym("ldr-x"), 11, 9, 8], __th_23))
                                                                                                                                                                                        )(cons([sym("ldr-x"), 10, 9, 0], __th_22))
                                                                                                                                                                                )(cons([sym("lbl"), ".La_aeadp_aux"], __th_21))
                                                                                                                                                                        )(cons([sym("movz"), 0, 33, 0], __th_20))
                                                                                                                                                                )(cons([sym("lbl"), ".La_aeadp_aux0"], __th_19))
                                                                                                                                                        )(cons([sym("b"), ".La_aeadp_cmp"], __th_18))
                                                                                                                                                )(cons([sym("add-i"), 11, 11, 1], __th_17))
                                                                                                                                        )(cons([sym("add-i"), 10, 10, 1], __th_16))
                                                                                                                                )(cons([sym("cbz"), 13, ".La_aeadp_ret"], __th_15))
                                                                                                                        )(cons([sym("bcond"), "ne", ".La_aeadp_env"], __th_14))
                                                                                                                )(cons([sym("cmp-r"), 12, 13], __th_13))
                                                                                                        )(cons([sym("ldr-b"), 13, 11, 0], __th_12))
                                                                                                )(cons([sym("ldr-b"), 12, 10, 0], __th_11))
                                                                                        )(cons([sym("lbl"), ".La_aeadp_cmp"], __th_10))
                                                                                )(cons([sym("add-i"), 11, 31, 0], __th_9))
                                                                        )(cons([sym("cbz"), 10, ".La_aeadp_aux0"], __th_8))
                                                                )(cons([sym("add-i"), 9, 9, 8], __th_7))
                                                        )(cons([sym("ldr-x"), 10, 9, 0], __th_6))
                                                )(cons([sym("lbl"), ".La_aeadp_env"], __th_5))
                                        )(cons([sym("cbz"), 9, ".La_aeadp_ret"], __th_4))
                                )(cons([sym("movz"), 0, 1, 0], __th_3))
                        )(cons([sym("ldr-x"), 9, 9, 0], __th_2))
                )(cons([sym("adr-lbl"), 9, "rt_cli_envp"], __th_1))
        )(a0)
    )

# Emit `x = rotl(x, n)` on 4 lanes through the temporary `t` (rotate by 16 is one REV32 on halfwords).
# local
def xa_a64cc_rot(acc, x, t, n):
    if al_num_eq(n, 16):
        return cons([sym("v-rev32-h"), x, x], acc)
    else:
        __th_1 = acc
        __th_2 = cons([sym("v-shl-s4"), t, x, n], __th_1)
        __th_3 = cons([sym("v-sri-s4"), t, x, (32 - n)], __th_2)
        return cons([sym("v-mov"), x, t], __th_3)

# Emit `w[x] += w[y]` (4 lanes) for every quarter round in `qs`.
# local
def xa_a64cc_adds(acc, qs, x, y):
    if (qs is None):
        return acc
    else:
        return xa_a64cc_adds(cons([sym("v-add"), sym("s4"), nth(x, head(qs)), nth(x, head(qs)), nth(y, head(qs))], acc), tail(qs), x, y)

# Emit `w[z] ^= w[x]` for every quarter round in `qs`.
# local
def xa_a64cc_eors(acc, qs, z, x):
    if (qs is None):
        return acc
    else:
        return xa_a64cc_eors(cons([sym("v-eor"), nth(z, head(qs)), nth(z, head(qs)), nth(x, head(qs))], acc), tail(qs), z, x)

# Rotate word `z` of every quarter round in `qs` by `n`, each through its own temporary from v`t`.
# local
def xa_a64cc_rots(acc, qs, z, n, t):
    if (qs is None):
        return acc
    else:
        return xa_a64cc_rots(xa_a64cc_rot(acc, nth(z, head(qs)), t, n), tail(qs), z, n, (t + 1))

# Emit one ChaCha20 step `w[x] += w[y]; w[z] ^= w[x]; w[z] <<<= n` for every quarter round in `qs` (temporaries
# v16..v19).
# local
def xa_a64cc_step(acc, qs, x, y, z, n):
    return xa_a64cc_rots(xa_a64cc_eors(xa_a64cc_adds(acc, qs, x, y), qs, z, x), qs, z, n, 16)

# Emit the 4 quarter rounds `qs` (each (a b c d) word registers) interleaved step by step.
# local
def xa_a64cc_qr4(acc, qs):
    a0 = xa_a64cc_step(acc, qs, 0, 1, 3, 16)
    a1 = xa_a64cc_step(a0, qs, 2, 3, 1, 12)
    a2 = xa_a64cc_step(a1, qs, 0, 1, 3, 8)
    return xa_a64cc_step(a2, qs, 2, 3, 1, 7)

# Emit one double round: 4 column quarter rounds, then 4 diagonal ones.
# local
def xa_a64cc_dround(acc):
    return xa_a64cc_qr4(xa_a64cc_qr4(acc, [[0, 4, 8, 12], [1, 5, 9, 13], [2, 6, 10, 14], [3, 7, 11, 15]]), [[0, 5, 10, 15], [1, 6, 11, 12], [2, 7, 8, 13], [3, 4, 9, 14]])

# Emit `[sp + off] = splat(w9)` through v16.
# local
def xa_a64cc_splat(acc, off):
    __th_1 = acc
    __th_2 = cons([sym("v-dup-gpr"), sym("s4"), 16, 9], __th_1)
    return cons([sym("str-q"), 16, 31, off], __th_2)

# Emit the splats of the 32-bit words at `[base + 4 i]`, i = 0.., into frame slots from `off`.
# local
def xa_a64cc_splat_words(acc, base, i, n, off):
    if (i >= n):
        return acc
    else:
        return xa_a64cc_splat_words(xa_a64cc_splat(cons([sym("ldr-w"), 9, base, (4 * i)], acc), (off + (16 * i))), base, (i + 1), n, off)

# Emit the sigma constant splats into frame slots 0..3.
# local
def xa_a64cc_sigma(acc, ws, i):
    if (ws is None):
        return acc
    else:
        return xa_a64cc_sigma(xa_a64cc_splat(xa_be_a64_emit_imm64_onto(9, head(ws), acc), (16 * i)), tail(ws), (i + 1))

# Emit the frame setup: sigma, key, counter lanes (c, c + 1, c + 2, c + 3), nonce and the counter step (x15 = ctx).
# local
def xa_a64cc_setup(acc):
    a0 = xa_a64cc_sigma(acc, [1634760805, 857760878, 2036477234, 1797285236], 0)
    a1 = xa_a64cc_splat_words(cons([sym("ldr-x"), 10, 15, 0], a0), 10, 0, 8, 64)
    a2 = (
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
                                                                                            cons([sym("str-q"), 16, 31, 192], __th_11)
                                                                                    )(cons([sym("v-add"), sym("s4"), 16, 16, 17], __th_10))
                                                                            )(cons([sym("v-ins-s"), 17, 10, 3], __th_9))
                                                                    )(cons([sym("movz"), 10, 3, 0], __th_8))
                                                            )(cons([sym("v-ins-s"), 17, 10, 2], __th_7))
                                                    )(cons([sym("movz"), 10, 2, 0], __th_6))
                                            )(cons([sym("v-ins-s"), 17, 10, 1], __th_5))
                                    )(cons([sym("movz"), 10, 1, 0], __th_4))
                            )(cons([sym("v-movi0"), 17], __th_3))
                    )(cons([sym("v-dup-gpr"), sym("s4"), 16, 9], __th_2))
            )(cons([sym("ldr-w"), 9, 15, 16], __th_1))
    )(a1)
    a3 = xa_a64cc_splat_words(cons([sym("ldr-x"), 10, 15, 8], a2), 10, 0, 3, 208)
    return xa_a64cc_splat(cons([sym("movz"), 9, 4, 0], a3), 256)

# Emit `v_i (+)= [sp + 16 i]` for words i..15: a load when `add` is nil, else a feed-forward add through v16.
# local
def xa_a64cc_words(acc, i, add):
    if (i > 15):
        return acc
    else:
        return xa_a64cc_words((
            (
                lambda __th_1:
                    (
                        lambda __th_2:
                            cons([sym("v-add"), sym("s4"), i, i, 16], __th_2)
                    )(cons([sym("ldr-q"), 16, 31, (16 * i)], __th_1))
            )(acc)
            if al_truthy(add)
            else cons([sym("ldr-q"), i, 31, (16 * i)], acc)
        ), (i + 1), add)

# Emit the XOR + store of block rows v(20 + b), b = 0..3, at byte offset `64 b + off`.
# local
def xa_a64cc_out_rows(acc, off, b):
    if (b > 3):
        return acc
    else:
        return xa_a64cc_out_rows((
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                cons([sym("str-q"), 24, 11, (off + (64 * b))], __th_3)
                        )(cons([sym("v-eor"), 24, 24, (20 + b)], __th_2))
                )(cons([sym("ldr-q"), 24, 10, (off + (64 * b))], __th_1))
        )(acc), off, (b + 1))

# Emit the transpose of words 4g..4g+3 into 4 block rows and their XOR into `[x11 + 64 b + 16 g]` from `[x10 ..]`.
# local
def xa_a64cc_out_group(acc, g):
    w = (4 * g)
    off = (16 * g)
    a0 = (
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
                                                                    cons([sym("v-zip2-d"), 23, 17, 19], __th_8)
                                                            )(cons([sym("v-zip1-d"), 22, 17, 19], __th_7))
                                                    )(cons([sym("v-zip2-d"), 21, 16, 18], __th_6))
                                            )(cons([sym("v-zip1-d"), 20, 16, 18], __th_5))
                                    )(cons([sym("v-zip2-s4"), 19, (w + 2), (w + 3)], __th_4))
                            )(cons([sym("v-zip1-s4"), 18, (w + 2), (w + 3)], __th_3))
                    )(cons([sym("v-zip2-s4"), 17, w, (w + 1)], __th_2))
            )(cons([sym("v-zip1-s4"), 16, w, (w + 1)], __th_1))
    )(acc)
    return xa_a64cc_out_rows(a0, off, 0)

# Emit zero stores of v16 over the 288-byte frame from `[sp + off]`.
# local
def xa_a64cc_wipe(acc, off):
    if (off >= 288):
        return acc
    else:
        return xa_a64cc_wipe(cons([sym("str-q"), 16, 31, off], acc), (off + 16))

# Emit `rt_aead_chacha20_avx2` (AArch64 NEON keystream contract) at label `lbl`.
# local
def xa_a64cc_ir(lbl):
    a0 = (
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
                                                                                                                                            cons([sym("mov-rr"), 15, 0], __th_17)
                                                                                                                                    )(cons([sym("stp-d-off"), 14, 15, 31, 42], __th_16))
                                                                                                                            )(cons([sym("stp-d-off"), 12, 13, 31, 40], __th_15))
                                                                                                                    )(cons([sym("stp-d-off"), 10, 11, 31, 38], __th_14))
                                                                                                            )(cons([sym("stp-d-off"), 8, 9, 31, 36], __th_13))
                                                                                                    )(cons([sym("sub-i"), 31, 31, 352], __th_12))
                                                                                            )(cons([sym("bcond"), "hi", ".La_cc_zero"], __th_11))
                                                                                    )(cons([sym("cmp-r"), 12, 10], __th_10))
                                                                            )(cons([sym("ubfm"), 10, 10, 58, 57], __th_9))
                                                                    )(cons([sym("sub-r"), 10, 10, 9], __th_8))
                                                            )(cons([sym("bcond"), "hs", ".La_cc_zero"], __th_7))
                                                    )(cons([sym("cmp-r"), 9, 10], __th_6))
                                            )(cons([sym("movz"), 10, 1, 2], __th_5))
                                    )(cons([sym("ldr-x"), 9, 0, 16], __th_4))
                            )(cons([sym("bcond"), "lo", ".La_cc_zero"], __th_3))
                    )(cons([sym("cmp-i"), 12, 256], __th_2))
            )(cons([sym("ldr-x"), 12, 0, 32], __th_1))
    )([[sym("lbl"), lbl]])
    a1 = (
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
                                                    cons([sym("bcond"), "lo", ".La_cc_done"], __th_6)
                                            )(cons([sym("cmp-i"), 12, 256], __th_5))
                                    )(cons([sym("lbl"), ".La_cc_lp"], __th_4))
                            )(cons([sym("movz"), 13, 0, 0], __th_3))
                    )(cons([sym("ldr-x"), 11, 15, 40], __th_2))
            )(cons([sym("ldr-x"), 10, 15, 24], __th_1))
    )(xa_a64cc_setup(a0))
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    cons([sym("cbnz"), 14, ".La_cc_rnd"], __th_2)
            )(cons([sym("sub-i"), 14, 14, 1], __th_1))
    )(xa_a64cc_dround((
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("lbl"), ".La_cc_rnd"], __th_2)
                )(cons([sym("movz"), 14, 10, 0], __th_1))
        )(xa_a64cc_words(a1, 0, None))))
    a3 = xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_out_group(xa_a64cc_words(a2, 0, True), 0), 1), 2), 3)
    a4 = (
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
                                                                                            cons([sym("v-movi0"), 16], __th_11)
                                                                                    )(cons([sym("lbl"), ".La_cc_done"], __th_10))
                                                                            )(cons([sym("b"), ".La_cc_lp"], __th_9))
                                                                    )(cons([sym("add-i"), 13, 13, 256], __th_8))
                                                            )(cons([sym("sub-i"), 12, 12, 256], __th_7))
                                                    )(cons([sym("add-i"), 11, 11, 256], __th_6))
                                            )(cons([sym("add-i"), 10, 10, 256], __th_5))
                                    )(cons([sym("str-q"), 16, 31, 192], __th_4))
                            )(cons([sym("v-add"), sym("s4"), 16, 16, 17], __th_3))
                    )(cons([sym("ldr-q"), 17, 31, 256], __th_2))
            )(cons([sym("ldr-q"), 16, 31, 192], __th_1))
    )(a3)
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
                                                                                                (lambda __th_12: cons([sym("ret")], __th_12))(cons([sym("str-x"), 31, 28, 224], __th_11))
                                                                                        )(cons([sym("movz"), 0, 0, 0], __th_10))
                                                                                )(cons([sym("lbl"), ".La_cc_zero"], __th_9))
                                                                        )(cons([sym("ret")], __th_8))
                                                                )(cons([sym("str-x"), 31, 28, 224], __th_7))
                                                        )(cons([sym("mov-rr"), 0, 13], __th_6))
                                                )(cons([sym("add-i"), 31, 31, 352], __th_5))
                                        )(cons([sym("ldp-d-off"), 14, 15, 31, 42], __th_4))
                                )(cons([sym("ldp-d-off"), 12, 13, 31, 40], __th_3))
                        )(cons([sym("ldp-d-off"), 10, 11, 31, 38], __th_2))
                )(cons([sym("ldp-d-off"), 8, 9, 31, 36], __th_1))
        )(xa_a64ae_zero_vregs(xa_a64cc_wipe(a4, 0), [0, 1, 2, 3, 4, 5, 6, 7, 17, 18, 19, 20, 21, 22, 23, 24]))
    )

# Rotating working-state register roles (i0 i1 i2 i3 i4) of double round `d` (period 5).
# local
def xa_a64ae_sha512_roles(d):
    return nth((d % 5), [[0, 1, 2, 3, 4], [3, 0, 4, 2, 1], [2, 3, 1, 4, 0], [4, 2, 0, 1, 3], [1, 4, 3, 0, 2]])

# Message register holding words 2(d + k) and 2(d + k) + 1.
# local
def xa_a64ae_sha512_wreg(d, k):
    return (24 + ((d + k) % 8))

# Emit double round `d` (rounds 2d, 2d + 1): add K + W, SHA512H / SHA512H2, and for d < 32 the SHA512SU0 / SHA512SU1
# expansion of the message pair used 8 double rounds later (K table base in x4).
# local
def xa_a64ae_sha512_dround(acc, d):
    r = xa_a64ae_sha512_roles(d)
    i0 = nth(0, r)
    i1 = nth(1, r)
    i2 = nth(2, r)
    i3 = nth(3, r)
    i4 = nth(4, r)
    w0 = xa_a64ae_sha512_wreg(d, 0)
    w1 = xa_a64ae_sha512_wreg(d, 1)
    w2 = xa_a64ae_sha512_wreg(d, 7)
    w3 = xa_a64ae_sha512_wreg(d, 4)
    w4 = xa_a64ae_sha512_wreg(d, 5)
    su = al_bool((d < 32))
    a0 = (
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
                                                    cons([sym("v-add"), sym("d2"), i3, i3, 5], __th_6)
                                            )(cons([sym("v-ext"), 7, i1, i2, 8], __th_5))
                                    )(cons([sym("v-ext"), 5, 5, 5, 8], __th_4))
                            )(cons([sym("v-ext"), 6, i2, i3, 8], __th_3))
                    )(cons([sym("v-add"), sym("d2"), 5, 16, w0], __th_2))
            )(cons([sym("ldr-q"), 16, 4, (16 * d)], __th_1))
    )(acc)
    a1 = (
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("v-sha512su0"), w0, w1], __th_2)
                )(cons([sym("v-ext"), 5, w3, w4, 8], __th_1))
        )(a0)
        if al_truthy(su)
        else a0
    )
    a2 = cons([sym("v-sha512h"), i3, 6, 7], a1)
    a3 = (cons([sym("v-sha512su1"), w0, w2, 5], a2) if al_truthy(su) else a2)
    __th_1 = a3
    __th_2 = cons([sym("v-add"), sym("d2"), i4, i1, i3], __th_1)
    return cons([sym("v-sha512h2"), i3, i1, i0], __th_2)

# Emit double rounds d..39.
# local
def xa_a64ae_sha512_drounds(acc, d):
    if (d > 39):
        return acc
    else:
        return xa_a64ae_sha512_drounds(xa_a64ae_sha512_dround(acc, d), (d + 1))

# Load message pair i..7 from `[x1 + 16 i]` into v(24 + i) and byte-reverse each 64-bit word.
# local
def xa_a64ae_load_wq(acc, i):
    if (i > 7):
        return acc
    else:
        return xa_a64ae_load_wq((
            lambda __th_1:
                (
                    lambda __th_2:
                        cons([sym("v-rev64"), (24 + i), (24 + i)], __th_2)
                )(cons([sym("ldr-q"), (24 + i), 1, (16 * i)], __th_1))
        )(acc), (i + 1))

# Emit `movi vN.2d, #0` for each register in `regs`.
# local
def xa_a64ae_zero_vregs(acc, regs):
    if (regs is None):
        return acc
    else:
        return xa_a64ae_zero_vregs(cons([sym("v-movi0"), head(regs)], acc), tail(regs))

# Emit `rt_sha512_blocks_hw` at label `lbl`; the scratch vector registers are zeroed before return.
# local
def xa_a64ae_sha512_ir(lbl):
    a0 = (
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
                                                    cons([sym("lbl"), ".La_sha512_blk"], __th_6)
                                            )(cons([sym("mov-rr"), 4, 3], __th_5))
                                    )(cons([sym("ldr-q"), 23, 0, 48], __th_4))
                            )(cons([sym("ldr-q"), 22, 0, 32], __th_3))
                    )(cons([sym("ldr-q"), 21, 0, 16], __th_2))
            )(cons([sym("ldr-q"), 20, 0, 0], __th_1))
    )([[sym("lbl"), lbl]])
    a1 = xa_a64ae_load_wq(a0, 0)
    a2 = (
        lambda __th_1:
            (
                lambda __th_2:
                    (
                        lambda __th_3:
                            (
                                lambda __th_4:
                                    (lambda __th_5: cons([sym("v-mov"), 3, 23], __th_5))(cons([sym("v-mov"), 2, 22], __th_4))
                            )(cons([sym("v-mov"), 1, 21], __th_3))
                    )(cons([sym("v-mov"), 0, 20], __th_2))
            )(cons([sym("add-i"), 1, 1, 128], __th_1))
    )(a1)
    a3 = (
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
                                                                                    cons([sym("str-q"), 23, 0, 48], __th_10)
                                                                            )(cons([sym("str-q"), 22, 0, 32], __th_9))
                                                                    )(cons([sym("str-q"), 21, 0, 16], __th_8))
                                                            )(cons([sym("str-q"), 20, 0, 0], __th_7))
                                                    )(cons([sym("cbnz"), 2, ".La_sha512_blk"], __th_6))
                                            )(cons([sym("sub-i"), 2, 2, 1], __th_5))
                                    )(cons([sym("v-add"), sym("d2"), 23, 23, 3], __th_4))
                            )(cons([sym("v-add"), sym("d2"), 22, 22, 2], __th_3))
                    )(cons([sym("v-add"), sym("d2"), 21, 21, 1], __th_2))
            )(cons([sym("v-add"), sym("d2"), 20, 20, 0], __th_1))
    )(xa_a64ae_sha512_drounds(a2, 0))
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (lambda __th_3: cons([sym("ret")], __th_3))(cons([sym("str-x"), 31, 28, 224], __th_2))
                )(cons([sym("movz"), 0, 1, 0], __th_1))
        )(xa_a64ae_zero_vregs(a3, [0, 1, 2, 3, 4, 5, 6, 7, 16, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31]))
    )

# Emit `rt_sha512_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = SHA512H usable. Walks the saved envp (an
# exact `ALIEN_NO_HW_SHA=1` forces 1) and then the auxv after it for AT_HWCAP (16) bit 21 (SHA512).
# local
def xa_a64ae_sha_probe_ir(lbl):
    a0 = xa_a64ae_stack_str(cons([sym("sub-i"), 31, 31, 32], [[sym("lbl"), lbl]]), "ALIEN_NO_HW_SHA=1", 0)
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
                                                                                                                                                                                                                                                        (lambda __th_31: cons([sym("ret")], __th_31))(cons([sym("str-x"), 31, 28, 224], __th_30))
                                                                                                                                                                                                                                                )(cons([sym("add-i"), 31, 31, 32], __th_29))
                                                                                                                                                                                                                                        )(cons([sym("lbl"), ".La_shap_ret"], __th_28))
                                                                                                                                                                                                                                )(cons([sym("movz"), 0, 3, 0], __th_27))
                                                                                                                                                                                                                        )(cons([sym("tbz"), 11, 21, ".La_shap_ret"], __th_26))
                                                                                                                                                                                                                )(cons([sym("bcond"), "ne", ".La_shap_aux"], __th_25))
                                                                                                                                                                                                        )(cons([sym("cmp-i"), 10, 16], __th_24))
                                                                                                                                                                                                )(cons([sym("cbz"), 10, ".La_shap_ret"], __th_23))
                                                                                                                                                                                        )(cons([sym("add-i"), 9, 9, 16], __th_22))
                                                                                                                                                                                )(cons([sym("ldr-x"), 11, 9, 8], __th_21))
                                                                                                                                                                        )(cons([sym("ldr-x"), 10, 9, 0], __th_20))
                                                                                                                                                                )(cons([sym("lbl"), ".La_shap_aux"], __th_19))
                                                                                                                                                        )(cons([sym("b"), ".La_shap_cmp"], __th_18))
                                                                                                                                                )(cons([sym("add-i"), 11, 11, 1], __th_17))
                                                                                                                                        )(cons([sym("add-i"), 10, 10, 1], __th_16))
                                                                                                                                )(cons([sym("cbz"), 13, ".La_shap_ret"], __th_15))
                                                                                                                        )(cons([sym("bcond"), "ne", ".La_shap_env"], __th_14))
                                                                                                                )(cons([sym("cmp-r"), 12, 13], __th_13))
                                                                                                        )(cons([sym("ldr-b"), 13, 11, 0], __th_12))
                                                                                                )(cons([sym("ldr-b"), 12, 10, 0], __th_11))
                                                                                        )(cons([sym("lbl"), ".La_shap_cmp"], __th_10))
                                                                                )(cons([sym("add-i"), 11, 31, 0], __th_9))
                                                                        )(cons([sym("cbz"), 10, ".La_shap_aux"], __th_8))
                                                                )(cons([sym("add-i"), 9, 9, 8], __th_7))
                                                        )(cons([sym("ldr-x"), 10, 9, 0], __th_6))
                                                )(cons([sym("lbl"), ".La_shap_env"], __th_5))
                                        )(cons([sym("cbz"), 9, ".La_shap_ret"], __th_4))
                                )(cons([sym("movz"), 0, 1, 0], __th_3))
                        )(cons([sym("ldr-x"), 9, 9, 0], __th_2))
                )(cons([sym("adr-lbl"), 9, "rt_cli_envp"], __th_1))
        )(a0)
    )

# Hand-written AArch64 IR for the `a64-aead-hw` runtime stub `fname`, labelled `lbl`; raises for unknown names.
def xa_a64_aead_leaf_ir(fname, lbl):
    if al_equal(fname, "rt_aead_hw_probe"):
        return xa_a64ae_probe_ir(lbl)
    elif al_equal(fname, "rt_aead_aes128_ecb_hw"):
        return xa_a64ae_ecb_ir(lbl)
    elif al_equal(fname, "rt_aead_aes128_gcm_hw"):
        return xa_a64ae_gcm_ir(lbl, 10, ".La_g128")
    elif al_equal(fname, "rt_aead_aes256_gcm_hw"):
        return xa_a64ae_gcm_ir(lbl, 14, ".La_g256")
    elif al_equal(fname, "rt_aead_chacha20_avx2"):
        return xa_a64cc_ir(lbl)
    elif al_equal(fname, "rt_sha512_hw_probe"):
        return xa_a64ae_sha_probe_ir(lbl)
    elif al_equal(fname, "rt_sha512_blocks_hw"):
        return xa_a64ae_sha512_ir(lbl)
    else:
        raise RuntimeError(("xa-a64-aead-leaf-ir: unknown AEAD leaf " + fname))

