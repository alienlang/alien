# [Alien pure view (python) | 73 fns, 0 structs | 0 effectful]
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
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_map_fold(fn, init, m):  # unordered fold calling fn(acc, k, v) for each entry
    if not callable(fn): raise TypeError("map-fold: expected function")
    if not isinstance(m, dict): raise TypeError("map-fold: expected map")
    acc = init
    for k, v in m.items(): acc = fn(acc, k, v)
    return acc
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Table of all 38 zero-copy C-ABI crypto exports: (c-sym fast-rt alien-export nargs).
def xcl_shim_ops():
    return [
        ["alien_aes128_gcm_seal", "rt_zc_aes128_gcm_seal_ctx", "crypto_cabi/alien-aes128-gcm-seal", 12],
        ["alien_aes128_gcm_open", "rt_zc_aes128_gcm_open_ctx", "crypto_cabi/alien-aes128-gcm-open", 12],
        [
            "alien_aes128_gcm_open_noclobb",
            "rt_zc_aes128_gcm_open_noclobb_ctx",
            "crypto_cabi/alien-aes128-gcm-open-noclobb",
            12
        ],
        ["alien_aes256_gcm_seal", "rt_zc_aes256_gcm_seal_ctx", "crypto_cabi/alien-aes256-gcm-seal", 12],
        ["alien_aes256_gcm_open", "rt_zc_aes256_gcm_open_ctx", "crypto_cabi/alien-aes256-gcm-open", 12],
        [
            "alien_aes256_gcm_open_noclobb",
            "rt_zc_aes256_gcm_open_noclobb_ctx",
            "crypto_cabi/alien-aes256-gcm-open-noclobb",
            12
        ],
        [
            "alien_chacha20_poly1305_seal",
            "rt_zc_chacha20_poly1305_seal_ctx",
            "crypto_cabi/alien-chacha20-poly1305-seal",
            12
        ],
        [
            "alien_chacha20_poly1305_open",
            "rt_zc_chacha20_poly1305_open_ctx",
            "crypto_cabi/alien-chacha20-poly1305-open",
            12
        ],
        [
            "alien_chacha20_poly1305_open_noclobb",
            "rt_zc_chacha20_poly1305_open_noclobb_ctx",
            "crypto_cabi/alien-chacha20-poly1305-open-noclobb",
            12
        ],
        ["alien_sha256", "rt_zc_sha256_raw", "crypto_cabi/alien-sha256", 4],
        ["alien_hmac_sha256", "rt_zc_hmac_sha256_raw", "crypto_cabi/alien-hmac-sha256", 6],
        ["alien_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw", "crypto_cabi/alien-hmac-sha256-trunc", 6],
        ["alien_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw", "crypto_cabi/alien-aes128-ecb-block", 6],
        ["alien_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw", "crypto_cabi/alien-aes256-ecb-block", 6],
        ["alien_chacha20_block", "rt_zc_chacha20_block_raw", "crypto_cabi/alien-chacha20-block", 7],
        ["alien_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw", "crypto_cabi/alien-chacha20-hp-mask", 6],
        ["alien_chacha20_xor", "rt_zc_chacha20_xor_raw", "crypto_cabi/alien-chacha20-xor", 9],
        [
            "alien_aes128_ecb_ctx_init",
            "rt_zc_aes128_ecb_ctx_init",
            "crypto_cabi/alien-aes128-ecb-ctx-init",
            3
        ],
        [
            "alien_aes128_ecb_ctx_encrypt_block",
            "rt_zc_aes128_ecb_ctx_encrypt_block",
            "crypto_cabi/alien-aes128-ecb-ctx-encrypt-block",
            5
        ],
        [
            "alien_aes128_ecb_ctx_hp_mask",
            "rt_zc_aes128_ecb_ctx_hp_mask",
            "crypto_cabi/alien-aes128-ecb-ctx-hp-mask",
            5
        ],
        [
            "alien_aes128_ecb_ctx_wipe",
            "rt_zc_aes128_ecb_ctx_wipe",
            "crypto_cabi/alien-aes128-ecb-ctx-wipe",
            1
        ],
        [
            "alien_aes256_ecb_ctx_init",
            "rt_zc_aes256_ecb_ctx_init",
            "crypto_cabi/alien-aes256-ecb-ctx-init",
            3
        ],
        [
            "alien_aes256_ecb_ctx_encrypt_block",
            "rt_zc_aes256_ecb_ctx_encrypt_block",
            "crypto_cabi/alien-aes256-ecb-ctx-encrypt-block",
            5
        ],
        [
            "alien_aes256_ecb_ctx_hp_mask",
            "rt_zc_aes256_ecb_ctx_hp_mask",
            "crypto_cabi/alien-aes256-ecb-ctx-hp-mask",
            5
        ],
        [
            "alien_aes256_ecb_ctx_wipe",
            "rt_zc_aes256_ecb_ctx_wipe",
            "crypto_cabi/alien-aes256-ecb-ctx-wipe",
            1
        ],
        [
            "alien_aes128_gcm_ctx_init",
            "rt_zc_aes128_gcm_ctx_init",
            "crypto_cabi/alien-aes128-gcm-ctx-init",
            3
        ],
        [
            "alien_aes128_gcm_ctx_seal",
            "rt_zc_aes128_gcm_ctx_seal_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-seal",
            11
        ],
        [
            "alien_aes128_gcm_ctx_open",
            "rt_zc_aes128_gcm_ctx_open_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-open",
            11
        ],
        [
            "alien_aes128_gcm_ctx_open_noclobb",
            "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-open-noclobb",
            11
        ],
        [
            "alien_aes128_gcm_ctx_wipe",
            "rt_zc_aes128_gcm_ctx_wipe",
            "crypto_cabi/alien-aes128-gcm-ctx-wipe",
            1
        ],
        [
            "alien_aes256_gcm_ctx_init",
            "rt_zc_aes256_gcm_ctx_init",
            "crypto_cabi/alien-aes256-gcm-ctx-init",
            3
        ],
        [
            "alien_aes256_gcm_ctx_seal",
            "rt_zc_aes256_gcm_ctx_seal_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-seal",
            11
        ],
        [
            "alien_aes256_gcm_ctx_open",
            "rt_zc_aes256_gcm_ctx_open_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-open",
            11
        ],
        [
            "alien_aes256_gcm_ctx_open_noclobb",
            "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-open-noclobb",
            11
        ],
        [
            "alien_aes256_gcm_ctx_wipe",
            "rt_zc_aes256_gcm_ctx_wipe",
            "crypto_cabi/alien-aes256-gcm-ctx-wipe",
            1
        ],
        [
            "alien_hkdf_sha256_extract",
            "rt_zc_hkdf_sha256_extract_raw",
            "crypto_cabi/alien-hkdf-sha256-extract",
            6
        ],
        [
            "alien_hkdf_sha256_expand",
            "rt_zc_hkdf_sha256_expand_raw",
            "crypto_cabi/alien-hkdf-sha256-expand",
            6
        ],
        [
            "alien_hkdf_sha256_expand_label",
            "rt_zc_hkdf_sha256_expand_label_raw",
            "crypto_cabi/alien-hkdf-sha256-expand-label",
            8
        ]
    ]

# Build single-source-of-truth HAMT map `base-c-sym -> op-row` directly from `xcl-shim-ops` (O(1) per lookup, zero duplication).
def xcl_shim_ops_map() -> dict[Any, Any]:
    return xav_list_fold((lambda m, row: map_put(m, head(row), row)), {}, xcl_shim_ops())

# Linear fallback lookup for an entry in `xcl-shim-ops` by base C symbol name.
# local
def xcl_shim_op_find_in(rows, base: str):
    if (rows is None):
        return None
    elif al_equal(caar(rows), base):
        return head(rows)
    else:
        return xcl_shim_op_find_in(tail(rows), base)

# Resolve `base` against precomputed `xcl-shim-ops-map` `smap` (O(1)) or directly from `xcl-shim-ops` (single source of truth).
# local
def xcl_shim_op_lookup(base: str, smap):
    if mapp(smap):
        return smap.get(base)
    else:
        return xcl_shim_op_find_in(xcl_shim_ops(), base)

# True when `v` is an incoming callee-saved register / link-register identity (`k == 7`, `v >= 23`).
def xcl_cs_p(v: int) -> bool:
    return (al_bool(al_num_eq((v & 7), 7)) and al_bool((v >= 23)))

# Encode incoming identity for register key `r`.
def xcl_cs_id(r: int) -> int:
    return al_wrap((23 + al_wrap((8 * r))))

# True when `v` is a verdict-tainted scalar (`22` raw or `30` tagged-fixnum).
def xcl_verdict_p(v: int) -> bool:
    return (al_bool(al_num_eq(v, 22)) or al_bool(al_num_eq(v, 30)))

# True when `v` is a `TCB_HI` pointer (plain `51` or offset-tagged `51 + 64*(off+1)`).
def xcl_tcb_hi_p(v: int) -> bool:
    return al_bool(al_num_eq((v & 63), 51))

# Tag `TCB_HI` with exact byte offset `off >= 0`.
def xcl_tcb_hi_with_off(off: int) -> int:
    return al_wrap((51 + al_wrap((64 * al_wrap((off + 1))))))

# Extract exact TCB base offset from `TCB_HI(off)`, or -1 if untagged.
def xcl_tcb_hi_off(v: int) -> int:
    if (al_truthy(xcl_tcb_hi_p(v)) and (v > 51)):
        return al_wrap(((v >> 6) - 1))
    else:
        return -1

# Exact byte offset into TCB for effective address `ea` (`sub == 11` or offset-tagged `TCB_HI`), or -1.
def xcl_ea_tcb_off(ea) -> int:
    if ((ea is None) or (not al_num_eq(al_at(ea, 0), 2))):
        return -1
    else:
        d = al_at(ea, 1)
        sub = al_at(ea, 2)
        if al_num_eq(sub, 11):
            return d
        elif al_truthy(xcl_tcb_hi_p(sub)):
            bo = xcl_tcb_hi_off(sub)
            if (bo >= 0):
                return al_wrap((bo + d))
            else:
                return -1
        else:
            return -1

# Canonical 15-slot AArch64 `TC_SAVE_BUF` slot index (`0..14`, `buf_off = 8*slot`) -> exact TCB byte offset, or -1.
def xcl_a64_tc_slot_tcb(slot: int) -> int:
    __xar_case_k = slot
    if al_equal(__xar_case_k, 0):
        return 208
    elif al_equal(__xar_case_k, 1):
        return 63392
    elif al_equal(__xar_case_k, 2):
        return 320
    elif al_equal(__xar_case_k, 3):
        return 504
    elif al_equal(__xar_case_k, 4):
        return 344
    elif al_equal(__xar_case_k, 5):
        return 352
    elif al_equal(__xar_case_k, 6):
        return 360
    elif al_equal(__xar_case_k, 7):
        return 376
    elif al_equal(__xar_case_k, 8):
        return 384
    elif al_equal(__xar_case_k, 9):
        return 392
    elif al_equal(__xar_case_k, 10):
        return 65496
    elif al_equal(__xar_case_k, 11):
        return 200
    elif al_equal(__xar_case_k, 12):
        return 216
    elif al_equal(__xar_case_k, 13):
        return 224
    elif al_equal(__xar_case_k, 14):
        return 70064
    else:
        return -1

# Inverse of `xcl-a64-tc-slot-tcb`: exact TCB byte offset -> canonical `TC_SAVE_BUF` slot index `0..14`, or -1.
def xcl_a64_tcb_to_slot(tcb_off: int) -> int:
    __xar_case_k = tcb_off
    if al_equal(__xar_case_k, 208):
        return 0
    elif al_equal(__xar_case_k, 63392):
        return 1
    elif al_equal(__xar_case_k, 320):
        return 2
    elif al_equal(__xar_case_k, 504):
        return 3
    elif al_equal(__xar_case_k, 344):
        return 4
    elif al_equal(__xar_case_k, 352):
        return 5
    elif al_equal(__xar_case_k, 360):
        return 6
    elif al_equal(__xar_case_k, 376):
        return 7
    elif al_equal(__xar_case_k, 384):
        return 8
    elif al_equal(__xar_case_k, 392):
        return 9
    elif al_equal(__xar_case_k, 65496):
        return 10
    elif al_equal(__xar_case_k, 200):
        return 11
    elif al_equal(__xar_case_k, 216):
        return 12
    elif al_equal(__xar_case_k, 224):
        return 13
    elif al_equal(__xar_case_k, 70064):
        return 14
    else:
        return -1

# True when `d` is one of the 5 fast-path `TC_SAVE_BUF` byte offsets written unconditionally by `__xa_a64_tramp_entry`.
def xcl_a64_fast_save_off_p(d: int) -> bool:
    return (
        al_bool(al_num_eq(d, 16)) or
        (
            al_bool(al_num_eq(d, 24)) or
            (al_bool(al_num_eq(d, 80)) or (al_bool(al_num_eq(d, 96)) or al_bool(al_num_eq(d, 128))))
        )
    )

# Callee-saved register keys tracked for identity preservation on shim policy `pol` (excluding `x28=TCB` on `pk >= 7`,
# `x29` caller FP on `pk == 8`, and `x19..x22` GC nil-cleared by `catch-f`/`catch-r`).
def xcl_shim_cs_regs(arch: str, pol):
    pk = al_at(pol, 0)
    sub = (al_at(pol, 2) if (al_len(pol) > 2) else None)
    if (pk < 4):
        return None
    elif al_equal(arch, "aarch64"):
        if al_num_eq(pk, 7):
            return [19, 20, 21, 22, 23, 24, 25, 26, 27, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        elif (al_num_eq(pk, 8) and (al_eq(sub, sym("catch-f")) or al_eq(sub, sym("catch-r")))):
            return [23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        elif al_num_eq(pk, 8):
            return [19, 20, 21, 22, 23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47]
        else:
            return [19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47]
    else:
        return [3, 5, 12, 13, 14, 15]

# Initial `(key . cs-id)` entry bindings for shim policy `pol`.
def xcl_shim_cs_init(arch: str, pol):
    return xcl_mapl((lambda r: cons(r, xcl_cs_id(r))), xcl_shim_cs_regs(arch, pol))

# Verify every callee-saved register (and `x30`, plus special pointer identities `x28`/`x29`/`x9` on AArch64
# `pk 7..8` helpers) still holds its exact incoming identity at exit.
def xcl_shim_cs_check(cx, i: int, st):
    pol = cx.get("pol")
    pk = al_at(pol, 0)
    bad = xcl_shim_cs_bad(st, xcl_shim_cs_regs(cx.get("arch"), pol), None)
    cx1 = (
        cx
        if (bad is None)
        else xcl_err_k(
            cx,
            i,
            "cs-id",
            ("callee-saved/link register not preserved at shim exit: " + string_join(xcl_mapl((lambda k: xcl_kname(cx, k)), bad), ","))
        )
    )
    if (al_num_eq(pk, 7) and
        ((not al_num_eq(xcl_rv(st, 28), 11)) or (not al_num_eq(xcl_rv(st, 9), 35)))):
        return xcl_err_k(cx1, i, "cs-sp", "special pointer register (x28/x9) not preserved at TC helper exit")
    elif (al_num_eq(pk, 8) and
        ((not al_num_eq(xcl_rv(st, 28), 11)) or (not al_num_eq(xcl_rv(st, 29), 59)))):
        return xcl_err_k(
            cx1,
            i,
            "cs-sp",
            "special pointer register (x28/x29) not preserved at outlined helper exit"
        )
    else:
        return cx1

# Accumulate register keys in `ks` whose value in `st` does not equal `xcl-cs-id(k)`.
# local
def xcl_shim_cs_bad(st, ks, acc):
    if (ks is None):
        return reverse(acc)
    elif al_num_eq(xcl_rv(st, head(ks)), xcl_cs_id(head(ks))):
        return xcl_shim_cs_bad(st, tail(ks), acc)
    else:
        return xcl_shim_cs_bad(st, tail(ks), cons(head(ks), acc))

# Track exact canonical 15-slot `(buf_off, tcb_off)` transfers in `pk == 7` (`__xa_a64_tramp_tc_{save,rest}`):
# `st[88]` holds the exact loaded canonical slot index `0..14` in `x16`; `st[87]` sets bit `s` ONLY when `x16`
# is stored to the matching destination offset (`xcl-a64-tc-slot-tcb(s)` / `8*s`). Swapping any two slots fails.
def xcl_shim_tc_helper_track(st_pre, st_post, ins, sym_2: str):
    mem = al_at(ins, 4)
    dsts = al_at(ins, 2)
    zd = (None if (al_at(ins, 8) is None) else al_at(ins, 8))
    srcs = al_at(ins, 3)
    ea = (None if (mem is None) else xcl_ea(st_pre, mem))
    save_p = al_equal(sym_2, "__xa_a64_tramp_tc_save")
    rest_p = al_equal(sym_2, "__xa_a64_tramp_tc_rest")
    if ((not (ea is None)) and
        al_num_eq(al_at(ea, 0), 2) and
        al_num_eq(al_at(mem, 4), 1) and
        al_num_eq(al_at(mem, 3), 8) and
        al_equal(dsts, [16])):
        sub = al_at(ea, 2)
        d = al_at(ea, 1)
        if (al_truthy(save_p) and (al_num_eq(sub, 11) or al_truthy(xcl_tcb_hi_p(sub)))):
            return xcl_set(st_post, 88, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(ea)))
        elif (al_truthy(rest_p) and al_num_eq(sub, 35) and (d >= 0) and (d < 120) and al_num_eq((d & 7), 0)):
            return xcl_set(st_post, 88, (d >> 3))
        else:
            return xcl_set(st_post, 88, -1)
    elif ((not (ea is None)) and
        al_num_eq(al_at(ea, 0), 2) and
        al_num_eq(al_at(mem, 4), 2) and
        al_num_eq(al_at(mem, 3), 8) and
        al_equal(srcs, [16])):
        sub = al_at(ea, 2)
        d = al_at(ea, 1)
        tag = xcl_rv(st_pre, 88)
        if (al_truthy(save_p) and
            al_num_eq(sub, 35) and
            (d >= 0) and
            (d < 120) and
            al_num_eq((d & 7), 0) and
            al_num_eq(tag, (d >> 3))):
            return xcl_set(st_post, 87, (xcl_rv(st_post, 87) | al_wrap((1 << (tag & 63)))))
        elif (al_truthy(rest_p) and
            (al_num_eq(sub, 11) or al_truthy(xcl_tcb_hi_p(sub))) and
            (tag >= 0) and
            (tag < 15) and
            al_num_eq(xcl_ea_tcb_off(ea), xcl_a64_tc_slot_tcb(tag))):
            return xcl_set(st_post, 87, (xcl_rv(st_post, 87) | al_wrap((1 << (tag & 63)))))
        else:
            return st_post
    elif (al_truthy(xcl_int_in_p(16, dsts)) or al_truthy(xcl_int_in_p(16, zd))):
        return xcl_set(st_post, 88, -1)
    else:
        return st_post

# Required `st[87]` progress bitmask at `ret` for each AArch64 `pk == 8` outlined trampoline helper subkind.
# Bits 0..14: exact TC slot transfers; 16: x9[128]; 17: TCB[70040]; 18: TCB[344/70016]; 19: TCB[352/70024];
# 20: TCB[360/70048]; 21: TCB[208]; 22: restore-complete; 23: entry-save-complete; 24..26: err/arena/unw cleanup.
def xcl_shim_p8_req_mask(sub) -> int:
    if al_eq(sub, sym("entry")):
        return 12522508
    elif al_eq(sub, sym("exit")):
        return 5111808
    elif al_eq(sub, sym("catch-f")):
        return 120460300
    elif al_eq(sub, sym("catch-r")):
        return 123600896
    else:
        return -1

# Clear bitmask `bits` from `m`.
# local
def xcl_bit_clr(m: int, bits: int) -> int:
    return (m & (-1 ^ bits))

# Invalidate the active `'tramp-entry` save-buffer token in cell `-3` if `[lo, end)` overlaps `[blo, blo+120)` or `[blo+128, blo+136)`.
def xcl_shim_inval_sb_tok(st, lo: int, end: int):
    bv3 = al_map_get_or(al_at(st, 1), -3, -1)
    hit = (
        (
            lambda blo:
                (
                    (al_bool((lo < al_wrap((blo + 120)))) and al_bool((end > blo))) or
                    (al_bool((lo < al_wrap((blo + 136)))) and al_bool((end > al_wrap((blo + 128)))))
                )
        )(xcl_splo(bv3))
        if al_num_eq(xcl_k(bv3), 5)
        else None
    )
    if al_truthy(hit):
        return [al_at(st, 0), map_del(al_at(st, 1), -3)]
    else:
        return st

# Validate a load of width `w` at byte offset `d` from `TC_SAVE_BUF (35)` under `pol`, returning an error string or nil.
def xcl_shim_p8_buf_load_err(st, pol, d: int, w: int):
    pk = (0 if (pol is None) else al_at(pol, 0))
    sub = (al_at(pol, 2) if ((not (pol is None)) and (al_len(pol) > 2)) else None)
    if al_num_eq(pk, 7):
        if ((d >= 0) and (al_wrap((d + w)) <= 120)):
            return None
        else:
            return "TC save buffer load outside valid range"
    elif (not al_num_eq(pk, 8)):
        return "TC save buffer load outside valid range"
    elif al_eq(sub, sym("entry")):
        return "TC save buffer load forbidden in outlined entry helper"
    elif (not (((d >= 0) and (al_wrap((d + w)) <= 120)) or ((d >= 128) and (al_wrap((d + w)) <= 136)))):
        return "TC save buffer load outside valid range"
    elif (al_eq(sub, sym("catch-f")) or (al_eq(sub, sym("exit")) and (not al_num_eq(xcl_rv(st, 85), 1)))):
        fast_ok = al_or(
            (xcl_a64_fast_save_off_p(d) if al_num_eq(w, 8) else None),
            lambda: (
                (xcl_a64_fast_save_off_p(al_wrap((d + 8))) if al_truthy(xcl_a64_fast_save_off_p(d)) else None)
                if al_num_eq(w, 16)
                else None
            )
        )
        if al_truthy(fast_ok):
            return None
        elif al_eq(sub, sym("exit")):
            return "non-fast-slot TC save buffer load without proven buf[128] != 0"
        else:
            return "TC save buffer load outside fast-path slots in catch_f"
    else:
        return None

# Validate a `pk == 8` `'entry` store overlapping `[TCB+360..368)` (`TCB_TRAP_IP`): requires exact 8B `x11` (`catch_f`)
# when `buf[128] == 0` (after 4 fast slots) and exact 8B `x12` (`catch_r`) when `buf[128] != 0` (after all 15 slots).
def xcl_shim_p8_tcb360_store(st, d: int, w: int, v: int):
    fl = xcl_rv(st, 85)
    m = xcl_rv(st, 87)
    if (not (al_num_eq(d, 360) and al_num_eq(w, 8))):
        return cons(st, "partial or misaligned store to TCB trap IP [TCB+360]")
    elif al_num_eq(fl, 3):
        if (not al_num_eq(v, 155)):
            return cons(st, "outlined entry fast path (buf[128]==0) must store incoming x11 (catch_f) to TCB[360]")
        elif (not al_num_eq((m & 5132), 5132)):
            return cons(
                st,
                "outlined entry fast path must save all 4 fast TC slots before storing x11 (catch_f) to TCB[360]"
            )
        else:
            return cons(xcl_set(st, 87, (m | 1048576)), None)
    elif al_num_eq(fl, 1):
        if (not al_num_eq(v, 219)):
            return cons(
                st,
                "outlined entry reentrant path (buf[128]!=0) must store incoming x12 (catch_r) to TCB[360]"
            )
        elif (not al_num_eq((m & 32767), 32767)):
            return cons(
                st,
                "outlined entry reentrant path must save all 15 TC slots before storing x12 (catch_r) to TCB[360]"
            )
        else:
            return cons(xcl_set(st, 87, (m | 1048576)), None)
    else:
        return cons(st, "outlined entry must write buf[128] (0 or !=0) before storing catch handler to TCB[360]")

# Validate a `pk == 8` store to `TC_SAVE_BUF (35)`: allowed only in `'entry`, tracking exact `buf[128]` (`st[85]`)
# and clearing overwritten slot bits (so only matching `xcl-shim-p8-track` TCB->buf transfers re-set them).
def xcl_shim_p8_buf_store(st, d: int, w: int, v: int, pub_sc: bool, sub):
    m0 = xcl_rv(st, 87)
    fl = xcl_rv(st, 85)
    if (not al_eq(sub, sym("entry"))):
        return cons(st, "TC save buffer store forbidden outside outlined entry helper")
    elif (al_num_eq(d, 128) and al_num_eq(w, 8)):
        if al_num_eq(v, xcl_pv(0)):
            return cons(xcl_set(xcl_set(st, 85, 3), 87, (xcl_bit_clr(m0, 1048576) | 8454144)), None)
        elif (al_num_eq(v, 6) or al_num_eq(v, 14)):
            m1 = (xcl_bit_clr(m0, 9437184) | 65536)
            m2 = ((m1 | 8388608) if al_num_eq((m1 & 32767), 32767) else m1)
            return cons(xcl_set(xcl_set(st, 85, 1), 87, m2), None)
        else:
            return cons(
                xcl_set(xcl_set(st, 85, 2), 87, xcl_bit_clr(m0, 9502720)),
                "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag"
            )
    elif ((d < 136) and (al_wrap((d + w)) > 128)):
        return cons(st, "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag")
    elif (not ((d >= 0) and (al_wrap((d + w)) <= 120))):
        return cons(st, "TC save buffer store outside valid range")
    elif (not ((al_num_eq(d, 0) and (al_num_eq(v, 19) or al_truthy(pub_sc))) or
        (al_num_eq(d, 48) and (al_truthy(xcl_global_p(v)) or al_truthy(pub_sc))) or
        al_truthy(pub_sc))):
        return cons(st, "invalid value stored to TC save buffer")
    else:
        s0 = (d >> 3)
        s1 = (al_wrap((d + al_wrap((w - 1)))) >> 3)
        smask = al_wrap((al_wrap((1 << (al_wrap((s1 + 1)) & 63))) - al_wrap((1 << (s0 & 63)))))
        clr = ((smask | 9437184) if al_num_eq(fl, 1) else smask)
        return cons(xcl_set(st, 87, xcl_bit_clr(m0, clr)), None)

# Map an exact TCB control-store offset to its `pk == 8` progress bit for helper subkind `sub`, or 0.
# local
def xcl_shim_p8_tcb_bit(sub, to: int) -> int:
    if al_num_eq(to, 70040):
        return 131072
    elif al_num_eq(to, 208):
        if al_eq(sub, sym("catch-r")):
            return 0
        else:
            return 2097152
    elif al_eq(sub, sym("entry")):
        if al_num_eq(to, 344):
            return 262144
        elif al_num_eq(to, 352):
            return 524288
        else:
            return 0
    else:
        if al_num_eq(to, 70016):
            return 262144
        elif al_num_eq(to, 70024):
            return 524288
        elif (al_eq(sub, sym("catch-r")) and al_num_eq(to, 70048)):
            return 1048576
        else:
            return 0

# Track exact `TC_SAVE_BUF` slot transfers and TCB control stores in `pk == 8` (`__xa_a64_tramp_{entry,exit,catch_*}`).
def xcl_shim_p8_track(st_pre, st_post, ins, sub):
    mem = al_at(ins, 4)
    dsts = al_at(ins, 2)
    zd = (None if (al_at(ins, 8) is None) else al_at(ins, 8))
    srcs = al_at(ins, 3)
    ea = (None if (mem is None) else xcl_ea(st_pre, mem))
    ent_p = al_eq(sub, sym("entry"))
    rst_p = (al_eq(sub, sym("exit")) or al_eq(sub, sym("catch-f")))
    if ((not (ea is None)) and
        al_num_eq(al_at(ea, 0), 2) and
        al_num_eq(al_at(mem, 4), 1) and
        al_num_eq(al_at(mem, 3), 8) and
        al_equal(dsts, [16])):
        s = al_at(ea, 2)
        d = al_at(ea, 1)
        if (al_truthy(ent_p) and (al_num_eq(s, 11) or al_truthy(xcl_tcb_hi_p(s)))):
            return xcl_set(st_post, 88, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(ea)))
        elif (al_truthy(rst_p) and al_num_eq(s, 35) and (d >= 0) and (d < 120) and al_num_eq((d & 7), 0)):
            return xcl_set(st_post, 88, (d >> 3))
        else:
            return xcl_set(st_post, 88, -1)
    elif ((not (ea is None)) and
        al_num_eq(al_at(ea, 0), 2) and
        al_num_eq(al_at(mem, 4), 2) and
        al_num_eq(al_at(mem, 3), 8)):
        s = al_at(ea, 2)
        d = al_at(ea, 1)
        tag = xcl_rv(st_pre, 88)
        m0 = xcl_rv(st_post, 87)
        if (al_truthy(ent_p) and
            al_num_eq(s, 35) and
            (d >= 0) and
            (d < 120) and
            al_num_eq((d & 7), 0) and
            al_equal(srcs, [16]) and
            al_num_eq(tag, (d >> 3))):
            m1 = (m0 | al_wrap((1 << (tag & 63))))
            return xcl_set(st_post, 87, ((m1 | 8388608) if al_num_eq((m1 & 32767), 32767) else m1))
        elif (al_num_eq(s, 11) or al_truthy(xcl_tcb_hi_p(s))):
            to = xcl_ea_tcb_off(ea)
            cb = xcl_shim_p8_tcb_bit(sub, to)
            sb = (
                al_wrap((1 << (tag & 63)))
                if (al_truthy(rst_p) and
                    al_equal(srcs, [16]) and
                    (tag >= 0) and
                    (tag < 15) and
                    al_num_eq(to, xcl_a64_tc_slot_tcb(tag)))
                else 0
            )
            m1 = (m0 | (cb | sb))
            m2 = (
                (m1 | 4194304)
                if (al_eq(sub, sym("exit")) and
                    al_num_eq(xcl_rv(st_pre, 85), 3) and
                    al_num_eq((m1 & 2102284), 2102284))
                else m1
            )
            if al_num_eq(m2, m0):
                return st_post
            else:
                return xcl_set(st_post, 87, m2)
        else:
            return st_post
    elif (al_truthy(xcl_int_in_p(16, dsts)) or al_truthy(xcl_int_in_p(16, zd))):
        return xcl_set(st_post, 88, -1)
    else:
        return st_post

# True when decoded instruction map `im[0..n)` contains an allowlisted call with tag `want-ck`.
def xcl_shim_has_call_kind_p(im, i: int, n: int, want_ck) -> bool:
    if (i >= n):
        return None
    elif al_truthy((
        lambda ins:
            (
                al_bool((not (ins is None))) and
                (al_bool(al_num_eq(al_at(ins, 1), 18)) and al_eq(al_at(ins, 10), want_ck))
            )
    )(im.get(i))):
        return True
    else:
        return xcl_shim_has_call_kind_p(im, al_wrap((i + 1)), n, want_ck)

# Resolve shim policy (vec pk 0 op-row) using optional precomputed `smap` (`xcl-shim-ops-map`), or nil.
def xcl_shim_policy_with(arch: str, name: str, smap):
    if (al_equal(arch, "aarch64") and
        (al_equal(name, "__xa_a64_tramp_tc_save") or al_equal(name, "__xa_a64_tramp_tc_rest"))):
        return [7, 0, None]
    elif (al_equal(arch, "aarch64") and al_equal(name, "__xa_a64_tramp_entry")):
        return [8, 0, sym("entry")]
    elif (al_equal(arch, "aarch64") and al_equal(name, "__xa_a64_tramp_exit")):
        return [8, 0, sym("exit")]
    elif (al_equal(arch, "aarch64") and al_equal(name, "__xa_a64_tramp_catch_f")):
        return [8, 0, sym("catch-f")]
    elif (al_equal(arch, "aarch64") and al_equal(name, "__xa_a64_tramp_catch_r")):
        return [8, 0, sym("catch-r")]
    elif ((al_len(name) > 11) and al_equal(al_sub(name, 0, 11), "xa_lf_fast_")):
        row = xcl_shim_op_lookup(al_sub(name, 11, al_len(name)), smap)
        if (row is None):
            return None
        else:
            return [5, 0, row]
    elif ((al_len(name) > 11) and al_equal(al_sub(name, 0, 11), "xa_lf_slow_")):
        row = xcl_shim_op_lookup(al_sub(name, 11, al_len(name)), smap)
        if (row is None):
            return None
        else:
            return [6, 0, row]
    else:
        row = xcl_shim_op_lookup(name, smap)
        if (row is None):
            return None
        else:
            return [4, 0, row]

# Resolve shim policy (vec pk 0 op-row) for a C-ABI shim or AArch64 TC/outlined trampoline helper, or nil.
def xcl_shim_policy(arch: str, name: str):
    return xcl_shim_policy_with(arch, name, None)

# List of all C-ABI shim symbol names (plus AArch64 TC and outlined trampoline helpers) for default `--ct-leaf` discovery.
def xcl_shim_known_names(arch: str):
    return xcl_shim_known_loop(xcl_shim_ops(), (
        [
            "__xa_a64_tramp_entry",
            "__xa_a64_tramp_exit",
            "__xa_a64_tramp_catch_f",
            "__xa_a64_tramp_catch_r",
            "__xa_a64_tramp_tc_save",
            "__xa_a64_tramp_tc_rest"
        ]
        if al_equal(arch, "aarch64")
        else None
    ))

# Accumulate `(base xa_lf_fast_<base> xa_lf_slow_<base>)` for every row of `xcl-shim-ops`.
# local
def xcl_shim_known_loop(rows, acc):
    if (rows is None):
        return acc
    else:
        b = caar(rows)
        return xcl_shim_known_loop(tail(rows), cons(b, cons(("xa_lf_fast_" + b), cons(("xa_lf_slow_" + b), acc))))

# True when `v` is a `GLOBAL` pointer (plain `27` or catch-tagged `27 + 64*(ci+1)`).
def xcl_global_p(v: int) -> bool:
    return al_bool(al_num_eq((v & 63), 27))

# Extract catch-handler instruction index from a catch-tagged `GLOBAL(ci)`, or -1 if untagged.
def xcl_global_ci(v: int) -> int:
    if (al_truthy(xcl_global_p(v)) and (v > 27)):
        return al_wrap(((v >> 6) - 1))
    else:
        return -1

# Tag `GLOBAL` with catch-handler instruction index `ci` (`ci >= 0`).
def xcl_global_with_ci(ci: int) -> int:
    return al_wrap((27 + al_wrap((64 * al_wrap((ci + 1))))))

# Build a section-scoped reverse map `(addr -> sym-name | 'dup)` over executable symbols in section `want-shndx`
# (or all executable sections when `want-shndx < 0` on linked ELFs). Collisions record `'dup` fail-closed.
def xcl_addr_sym_map_sec(syms, want_shndx: int):
    return al_map_fold((lambda acc, nm, e: (
        (
            lambda a:
                (
                    lambda prev:
                        (
                            lambda nv:
                                map_put(acc, a, nv)
                        )((nm if (prev is None) else (nm if al_equal(prev, nm) else sym("dup"))))
                )(acc.get(a))
        )(al_at(e, 1))
        if (vecp(e) and ((want_shndx < 0) or ((al_len(e) > 3) and al_num_eq(al_at(e, 3), want_shndx))))
        else acc
    )), {}, syms)

# Backwards-compatible wrapper over `xcl-addr-sym-map-sec` without section filtering.
def xcl_addr_sym_map(syms):
    return xcl_addr_sym_map_sec(syms, -1)

# Find section index matching `name` in ELF section header string table with strict bounds checking, or -1.
# local
def xcl_find_sec_named(s: str, shoff: int, shnum: int, shstr_off: int, i: int, name: str) -> int:
    if (i >= shnum):
        return -1
    else:
        noff = bytes_u32_at(s, al_wrap((shoff + al_wrap((i * 64)))))
        p = al_wrap((shstr_off + noff))
        if ((noff >= 0) and (p < al_len(s)) and al_equal(xcl_cstr(s, p), name)):
            return i
        else:
            return xcl_find_sec_named(s, shoff, shnum, shstr_off, al_wrap((i + 1)), name)

# Collect ALL `SHT_RELA` (and fail-closed `SHT_REL`) sections by their `sh_info` target section index, resolving
# each `SHT_RELA` section via its own validated `sh_link` `SHT_SYMTAB` and validating all `sh_entsize == 24` fields.
# Returns `(vec etype sec-map)` where `sec-map[shndx]` is the relocation list, `'bad`, or `'rel-bad`.
def xcl_elf_text_relas(s: str, shoff: int, shnum: int, etype: int):
    sym_idx = xcl_find_symtab(s, shoff, 0, shnum)
    if (sym_idx < 0):
        return [etype, {}]
    else:
        ssh = xcl_shdr(s, shoff, sym_idx)
        soff = al_at(ssh, 3)
        ssz = al_at(ssh, 4)
        sent = al_at(ssh, 7)
        if ((soff < 0) or
            (ssz < 0) or
            (not al_num_eq(sent, 24)) or
            (not al_num_eq((ssz % 24), 0)) or
            (al_wrap((soff + ssz)) > al_len(s))):
            return [etype, sym("bad")]
        else:
            return [etype, xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, 0, {})]

# Walk all section headers 0..shnum-1, indexing every `SHT_RELA (4)` / `SHT_REL (9)` section by `sh_info` and
# validating each `SHT_RELA`'s own `sh_link` symbol table and `sh_entsize == 24`.
# local
def xcl_elf_sec_relas_loop(s: str, shoff: int, shnum: int, sym_idx: int, i: int, acc):
    if (i >= shnum):
        return acc
    else:
        sh = xcl_shdr(s, shoff, i)
        sty = al_at(sh, 0)
        roff = al_at(sh, 3)
        rsz = al_at(sh, 4)
        lk = al_at(sh, 5)
        info = al_at(sh, 6)
        rent = al_at(sh, 7)
        if al_num_eq(sty, 9):
            return xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), map_put(acc, info, sym("rel-bad")))
        elif al_num_eq(sty, 4):
            prev = acc.get(info)
            lk_ok = (al_bool((lk >= 0)) and (al_bool((lk < shnum)) and al_bool(al_num_eq(lk, sym_idx))))
            lsh = (xcl_shdr(s, shoff, lk) if al_truthy(lk_ok) else None)
            l_ok = (
                (
                    al_bool(al_num_eq(al_at(lsh, 0), 2)) and
                    (
                        al_bool(al_num_eq(al_at(lsh, 7), 24)) and
                        (
                            al_bool((al_at(lsh, 3) >= 0)) and
                            (
                                al_bool((al_at(lsh, 4) >= 0)) and
                                (
                                    al_bool(al_num_eq((al_at(lsh, 4) % 24), 0)) and
                                    al_bool((al_wrap((al_at(lsh, 3) + al_at(lsh, 4))) <= al_len(s)))
                                )
                            )
                        )
                    )
                )
                if al_truthy(lk_ok)
                else None
            )
            r_ok = (
                al_bool(al_num_eq(rent, 24)) and
                (
                    al_bool((roff >= 0)) and
                    (
                        al_bool((rsz >= 0)) and
                        (al_bool(al_num_eq((rsz % 24), 0)) and al_bool((al_wrap((roff + rsz)) <= al_len(s))))
                    )
                )
            )
            if (al_eq(prev, sym("bad")) or
                al_eq(prev, sym("rel-bad")) or
                (not al_truthy(l_ok)) or
                (not al_truthy(r_ok))):
                return xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), map_put(acc, info, sym("bad")))
            else:
                rs = xcl_elf_rela_loop(s, roff, al_wrap((rsz // 24)), al_at(lsh, 3), al_wrap((al_at(lsh, 4) // 24)), 0, None)
                return xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), map_put(acc, info, (rs if (prev is None) else xav_append_fast(prev, rs))))
        else:
            return xcl_elf_sec_relas_loop(s, shoff, shnum, sym_idx, al_wrap((i + 1)), acc)

# Scan every `.rela.text` entry safely using `bytes-u32-at` (`r_type`, `r_sym`) and signed `bytes-i64-at` (`r_addend`).
# local
def xcl_elf_rela_loop(s: str, roff: int, rn: int, soff: int, sn: int, i: int, acc):
    if (i >= rn):
        return reverse(acc)
    else:
        e = al_wrap((roff + al_wrap((i * 24))))
        off = bytes_u64_at(s, e)
        rt = bytes_u32_at(s, al_wrap((e + 8)))
        si = bytes_u32_at(s, al_wrap((e + 12)))
        addend = bytes_i64_at(s, al_wrap((e + 16)))
        if (not (al_truthy(fixnump(off)) and
            al_truthy(fixnump(addend)) and
            (off >= 0) and
            (si >= 0) and
            (si < sn))):
            return xcl_elf_rela_loop(s, roff, rn, soff, sn, al_wrap((i + 1)), cons([-1, rt, -1, -1, 0, 0], acc))
        else:
            se = al_wrap((soff + al_wrap((si * 24))))
            st_type = (al_at(s, al_wrap((se + 4))) & 15)
            st_shndx = bytes_u16_at(s, al_wrap((se + 6)))
            st_val = bytes_u64_at(s, al_wrap((se + 8)))
            if (not al_truthy(fixnump(st_val))):
                return xcl_elf_rela_loop(s, roff, rn, soff, sn, al_wrap((i + 1)), cons([off, rt, -1, -1, 0, 0], acc))
            else:
                return xcl_elf_rela_loop(s, roff, rn, soff, sn, al_wrap((i + 1)), cons([off, rt, st_type, st_shndx, st_val, addend], acc))

# Binary search `im[lo..hi]` (strictly sorted by byte offset `ins[11]`) for instruction containing `rel-off`, or -1.
# local
def xcl_find_ins_bsearch(im, lo: int, hi: int, rel_off: int) -> int:
    if (lo > hi):
        return -1
    else:
        mid = (al_wrap((lo + hi)) >> 1)
        ins = im.get(mid)
        ioff = al_at(ins, 11)
        ilen = al_at(ins, 0)
        if (rel_off < ioff):
            return xcl_find_ins_bsearch(im, lo, al_wrap((mid - 1)), rel_off)
        elif (rel_off >= al_wrap((ioff + ilen))):
            return xcl_find_ins_bsearch(im, al_wrap((mid + 1)), hi, rel_off)
        else:
            return mid

# Find the instruction index containing byte offset `rel-off` (`0 <= rel-off < size`) in O(1) exact / O(log N) interior, or -1.
# local
def xcl_find_ins_at_off(im, om, n: int, rel_off: int) -> int:
    exact = om.get(rel_off)
    if al_truthy(fixnump(exact)):
        return exact
    else:
        return xcl_find_ins_bsearch(im, 0, al_wrap((n - 1)), rel_off)

# Validate EVERY `SHT_RELA` relocation targeting `sym-shndx` overlapping `[addr, addr + size)` in an `ET_REL` object
# (fail closed on any branch/call relocation, `SHT_REL`, symbol-targeted relocation, or unexpected type) and extract
# intra-function catch leaders for slow shims (`pk == 6`). Returns `(vec catch-map catch-leaders errs)`.
def xcl_shim_check_relas(rel_info, sym_shndx: int, im, om, n: int, addr: int, size: int, arch: str, pk: int, asym):
    if ((rel_info is None) or (not vecp(rel_info))):
        return [{}, None, None]
    else:
        etype = al_at(rel_info, 0)
        sec_map = al_at(rel_info, 1)
        if (not al_num_eq(etype, 1)):
            return [{}, None, None]
        elif al_eq(sec_map, sym("bad")):
            return [{}, None, [": corrupt relocation/symtab section in ET_REL object"]]
        elif (sym_shndx < 0):
            return [{}, None, None]
        else:
            relas = sec_map.get(sym_shndx)
            if al_eq(relas, sym("bad")):
                return [{}, None, [": corrupt SHT_RELA section in ET_REL object"]]
            elif al_eq(relas, sym("rel-bad")):
                return [{}, None, [": unsupported SHT_REL section targeting shim section (fail closed)"]]
            else:
                return xcl_shim_rela_loop(relas, sym_shndx, im, om, n, addr, al_wrap((addr + size)), arch, pk, asym, {}, {}, None, None)

# Conservative byte width patched by ELF64 relocation type `rt` on `arch` (used for boundary-overlap detection).
# local
def xcl_rela_patch_width(arch: str, rt: int) -> int:
    if al_num_eq(rt, 0):
        return 0
    elif al_equal(arch, "aarch64"):
        if (al_num_eq(rt, 258) or al_num_eq(rt, 262) or ((rt >= 273) and (rt <= 313))):
            return 4
        else:
            return 8
    elif (al_num_eq(rt, 14) or al_num_eq(rt, 15)):
        return 1
    elif (al_num_eq(rt, 12) or al_num_eq(rt, 13)):
        return 2
    elif (al_num_eq(rt, 2) or
        al_num_eq(rt, 3) or
        al_num_eq(rt, 4) or
        al_num_eq(rt, 9) or
        al_num_eq(rt, 10) or
        al_num_eq(rt, 11) or
        al_num_eq(rt, 41) or
        al_num_eq(rt, 42)):
        return 4
    else:
        return 8

# True when relocation `(rt, st-ty, st-sh)` at symbol-relative offset `rel-off` patches the exact allowed operand field
# of decoded instruction `ins` (`ioff..ioff+ilen`) without straddling instructions or touching opcodes.
# local
def xcl_shim_rela_field_ok_p(a64: bool, rt: int, st_ty: int, st_sh: int, text_idx: int, rel_off: int, pwid: int, ins) -> bool:
    if ((ins is None) or (not al_num_eq(st_ty, 3))):
        return None
    else:
        op = al_at(ins, 1)
        mem = al_at(ins, 4)
        txt = al_at(ins, 6)
        ioff = al_at(ins, 11)
        ilen = al_at(ins, 0)
        return (
            (
                (
                    (
                        al_bool(al_num_eq(rel_off, ioff)) and
                        (
                            al_bool(al_num_eq(ilen, 4)) and
                            (
                                (al_bool(al_num_eq(rt, 275)) and (al_bool(al_num_eq(op, 12)) and al_equal(txt, "adrp"))) or
                                (al_bool(al_num_eq(rt, 277)) and (al_bool(al_num_eq(op, 11)) and al_equal(txt, "add")))
                            )
                        )
                    )
                    if al_truthy(a64)
                    else (
                        al_bool(al_num_eq(rt, 2)) and
                        (
                            al_bool(al_num_eq(pwid, 4)) and
                            (
                                al_bool(al_num_eq(rel_off, al_wrap((al_wrap((ioff + ilen)) - 4)))) and
                                (
                                    al_bool((not (mem is None))) and
                                    (
                                        al_bool(al_num_eq(al_at(mem, 0), -2)) and
                                        (
                                            (
                                                al_bool(al_num_eq(op, 12)) or
                                                (al_bool(al_num_eq(op, 1)) or (al_bool(al_num_eq(op, 0)) and al_equal(txt, "mov")))
                                            ) and
                                            (al_bool((not al_num_eq(st_sh, text_idx))) or al_bool(al_num_eq(op, 12)))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
                if (al_wrap((rel_off + pwid)) <= al_wrap((ioff + ilen)))
                else None
            )
            if (rel_off >= ioff)
            else None
        )

# Fold `SHT_RELA` records whose patch span `[roff, roff+pwid)` overlaps `[addr, end)`, validating each relocation.
# local
def xcl_shim_rela_loop(relas, text_idx: int, im, om, n: int, addr: int, end: int, arch: str, pk: int, asym, cm, lset, leaders, errs):
    if (relas is None):
        return [cm, leaders, reverse(errs)]
    else:
        r = head(relas)
        roff = al_at(r, 0)
        rt = al_at(r, 1)
        st_ty = al_at(r, 2)
        st_sh = al_at(r, 3)
        st_val = al_at(r, 4)
        addend = al_at(r, 5)
        pwid = xcl_rela_patch_width(arch, rt)
        rend = (-1 if (roff < 0) else al_wrap((roff + pwid)))
        if (roff < 0):
            return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(": malformed SHT_RELA entry (out-of-range offset/sym/addend)", errs))
        elif ((pwid <= 0) or (roff >= end) or (rend <= addr)):
            return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs)
        elif ((roff < addr) or (rend > end)):
            return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
                (": SHT_RELA patch span [0x" + xcl_hex(roff) + "..0x" + xcl_hex(rend) + ") partially overlaps audited symbol boundary"),
                errs
            ))
        else:
            rel_off = al_wrap((roff - addr))
            ii = xcl_find_ins_at_off(im, om, n, rel_off)
            ins = (im.get(ii) if (ii >= 0) else None)
            op = (-1 if (ins is None) else al_at(ins, 1))
            a64 = al_equal(arch, "aarch64")
            kind_ok = xcl_shim_rela_field_ok_p(a64, rt, st_ty, st_sh, text_idx, rel_off, pwid, ins)
            if (not al_truthy(kind_ok)):
                return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(
                    ("+0x" + xcl_hex(rel_off) + ": forbidden or unmodeled SHT_RELA relocation (type " + str(rt) + ", sym-type " + str(st_ty) + ") on op " + str(op)),
                    errs
                ))
            elif al_num_eq(st_sh, text_idx):
                tgt = (al_wrap((st_val + addend)) if al_truthy(a64) else al_wrap((al_wrap((st_val + addend)) + 4)))
                tnm = (None if (asym is None) else asym.get(tgt))
                in_fn = (al_bool((tgt > addr)) and al_bool((tgt < end)))
                ti = (om.get(al_wrap((tgt - addr))) if al_truthy(in_fn) else None)
                if (not (al_num_eq(pk, 6) or al_num_eq(pk, 8))):
                    return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(("+0x" + xcl_hex(rel_off) + ": .text relocation forbidden outside slow shim"), errs))
                elif (al_truthy(in_fn) and (not (ti is None))):
                    seen_p = al_bool((ti in lset))
                    return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, map_put(cm, ii, ti), (lset if al_truthy(seen_p) else map_put(lset, ti, True)), (leaders if al_truthy(seen_p) else cons(ti, leaders)), errs)
                elif al_equal(tnm, "rt_bad_ret"):
                    return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs)
                else:
                    return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, cons(("+0x" + xcl_hex(rel_off) + ": unallowlisted .text relocation target 0x" + xcl_hex(tgt)), errs))
            else:
                return xcl_shim_rela_loop(tail(relas), text_idx, im, om, n, addr, end, arch, pk, asym, cm, lset, leaders, errs)

# Arity (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}) of a fast or slow C-ABI crypto shim policy `pol`, or 0.
def xcl_shim_nargs(pol) -> int:
    pk = al_at(pol, 0)
    if ((al_num_eq(pk, 5) or al_num_eq(pk, 6)) and (al_len(pol) > 2) and (not (al_at(pol, 2) is None))):
        return nth(3, al_at(pol, 2))
    else:
        return 0

# True when an incoming stack-arg read over `[lo, end)` is inside the exact caller stack-arg window for `pol`.
def xcl_shim_stack_arg_ok_p(arch: str, pol, lo: int, end: int) -> bool:
    na = xcl_shim_nargs(pol)
    if al_equal(arch, "aarch64"):
        return (
            al_bool((na > 8)) and
            (
                al_bool((lo >= 0)) and
                (
                    al_bool((end <= al_wrap((8 * al_wrap((na - 8)))))) and
                    (
                        al_bool(al_num_eq((lo & 7), 0)) and
                        (al_bool(al_num_eq(al_wrap((end - lo)), 8)) or al_bool(al_num_eq(al_wrap((end - lo)), 16)))
                    )
                )
            )
        )
    else:
        return (
            al_bool((na > 6)) and
            (
                al_bool((lo >= 8)) and
                (
                    al_bool((end <= al_wrap((8 + al_wrap((8 * al_wrap((na - 6)))))))) and
                    (al_bool(al_num_eq((lo & 7), 0)) and al_bool(al_num_eq(al_wrap((end - lo)), 8)))
                )
            )
        )

# Check whether an external branch (`op` in 3..5) to symbol `tnm` is exact-allowlisted for `pol`.
# Returns -2 (allowed external transfer checking balanced sp + zero secrets), -3 (noreturn trap), or -1 (reject).
def xcl_shim_ext_branch_kind(pol, op: int, tnm) -> int:
    pk = al_at(pol, 0)
    row = (al_at(pol, 2) if (al_len(pol) > 2) else None)
    if ((tnm is None) or (not stringp(tnm)) or (pk < 4)):
        return -1
    elif (al_num_eq(pk, 4) and
        (al_num_eq(op, 3) or al_num_eq(op, 4)) and
        (not (row is None)) and
        al_equal(tnm, ("xa_lf_slow_" + nth(0, row)))):
        return -2
    elif (al_num_eq(pk, 5) and
        al_num_eq(op, 5) and
        (not (row is None)) and
        (nth(3, row) <= 6) and
        al_equal(tnm, nth(1, row))):
        return -2
    elif ((al_num_eq(pk, 6) or al_num_eq(pk, 8)) and al_equal(tnm, "rt_err_catch_depth")):
        return -3
    else:
        return -1

# Check whether a direct `call`/`bl` to symbol `tnm` is exact-allowlisted for `pol`, returning its summary tag or nil.
# Distinguishes AEAD `*_open` exports (`'export-open`), integer unboxing (`'ffi-unbox`), and AArch64 outlined helpers.
def xcl_shim_call_kind(arch: str, pol, tnm):
    pk = al_at(pol, 0)
    row = (al_at(pol, 2) if (al_len(pol) > 2) else None)
    if ((tnm is None) or (not stringp(tnm))):
        return None
    elif (al_num_eq(pk, 5) and (not (row is None)) and (nth(3, row) > 6) and al_equal(tnm, nth(1, row))):
        return sym("rt-zc")
    elif (al_num_eq(pk, 8) and al_equal(arch, "aarch64")):
        sub = (al_at(pol, 2) if (al_len(pol) > 2) else None)
        if al_eq(sub, sym("entry")):
            return None
        elif (al_equal(tnm, "__xa_a64_tramp_tc_rest") and
            (al_eq(sub, sym("exit")) or al_eq(sub, sym("catch-r")))):
            return sym("tc-rest")
        elif ((al_equal(tnm, "rt_ffi_set_last_err_val") or al_equal(tnm, "rt_ffi_set_last_err_val_h")) and
            (al_eq(sub, sym("catch-f")) or al_eq(sub, sym("catch-r")))):
            return sym("cleanup-err")
        elif (al_equal(tnm, "rt_arena_unwind_to_depth") and
            (al_eq(sub, sym("catch-f")) or al_eq(sub, sym("catch-r")))):
            return sym("cleanup-arena")
        elif al_equal(tnm, "rt_ffi_cleanup_unwind"):
            return sym("cleanup-unw")
        elif (al_equal(tnm, "rt_lib_exit_maybe_trim") and al_eq(sub, sym("exit"))):
            return sym("cleanup-trim")
        else:
            return None
    elif (not al_num_eq(pk, 6)):
        return None
    elif (al_equal(tnm, "rt_lib_enter") or al_equal(tnm, "rt_lib_attach_tc")):
        return sym("tc-init")
    elif (al_equal(arch, "aarch64") and al_equal(tnm, "__xa_a64_tramp_tc_save")):
        return sym("tc-save")
    elif (al_equal(arch, "aarch64") and al_equal(tnm, "__xa_a64_tramp_tc_rest")):
        return sym("tc-rest")
    elif (al_equal(arch, "aarch64") and al_equal(tnm, "__xa_a64_tramp_entry")):
        return sym("tramp-entry")
    elif (al_equal(arch, "aarch64") and al_equal(tnm, "__xa_a64_tramp_exit")):
        return sym("tramp-exit")
    elif (al_equal(arch, "aarch64") and al_equal(tnm, "__xa_a64_tramp_catch_f")):
        return sym("tramp-catch-f")
    elif (al_equal(arch, "aarch64") and al_equal(tnm, "__xa_a64_tramp_catch_r")):
        return sym("tramp-catch-r")
    elif (al_equal(tnm, "rt_ffi_u64_to_val") or al_equal(tnm, "rt_ffi_i64_to_val")):
        return sym("ffi-box")
    elif al_equal(tnm, "rt_ffi_val_to_i64"):
        return sym("ffi-unbox")
    elif ((not (row is None)) and al_equal(tnm, nth(2, row))):
        if (al_truthy(xav_str_ends_with_p(tnm, "-open")) or
            al_truthy(xav_str_ends_with_p(tnm, "-open-noclobb"))):
            return sym("export-open")
        else:
            return sym("export")
    elif (al_equal(tnm, "rt_ffi_set_last_err_val") or al_equal(tnm, "rt_ffi_set_last_err_val_h")):
        return sym("cleanup-err")
    elif al_equal(tnm, "rt_arena_unwind_to_depth"):
        return sym("cleanup-arena")
    elif al_equal(tnm, "rt_ffi_cleanup_unwind"):
        return sym("cleanup-unw")
    else:
        return None

# Fast integer membership in short register-key list `xs` (zero generic `equal` dispatch).
def xcl_int_in_p(x: int, xs) -> bool:
    if (xs is None):
        return None
    elif al_num_eq(head(xs), x):
        return True
    else:
        return xcl_int_in_p(x, tail(xs))

# True when any element of `xs` equals `a` or `b`.
# local
def xcl_int_in2_p(a: int, b: int, xs) -> bool:
    if (xs is None):
        return None
    elif (al_num_eq(head(xs), a) or al_num_eq(head(xs), b)):
        return True
    else:
        return xcl_int_in2_p(a, b, tail(xs))

# Check TC-free register discipline on `pk in {4, 5}`: forbid ALL reads, writes, or memory references of
# `r15` (x86-64) or `x28`/`x18` (AArch64) with zero temporary list allocation.
def xcl_shim_tc_reg_err(arch: str, pk: int, ins):
    if (not (al_num_eq(pk, 4) or al_num_eq(pk, 5))):
        return None
    else:
        mem = al_at(ins, 4)
        ds = al_at(ins, 2)
        ss = al_at(ins, 3)
        if al_equal(arch, "aarch64"):
            if (al_truthy(xcl_int_in2_p(28, 18, ds)) or
                al_truthy(xcl_int_in2_p(28, 18, ss)) or
                ((not (mem is None)) and
                    (al_num_eq(al_at(mem, 0), 28) or
                        al_num_eq(al_at(mem, 0), 18) or
                        al_num_eq(al_at(mem, 1), 28) or
                        al_num_eq(al_at(mem, 1), 18)))):
                return "TC-free shim must not read or write x28/x18"
            else:
                return None
        elif (al_truthy(xcl_int_in_p(15, ds)) or
            al_truthy(xcl_int_in_p(15, ss)) or
            ((not (mem is None)) and (al_num_eq(al_at(mem, 0), 15) or al_num_eq(al_at(mem, 1), 15)))):
            return "TC-free shim must not read or write r15"
        else:
            return None

# Check register-preservation write-set contract on `pk == 7` (`x16/x17/flags`) and `pk == 8` `'entry`
# (`x9..x12/x16/x17/flags`, matching caller `'tramp-entry` clobber summary) with zero list allocation.
def xcl_shim_tc_helper_err(pol, ins):
    pk = al_at(pol, 0)
    sub = (al_at(pol, 2) if (al_len(pol) > 2) else None)
    ds = al_at(ins, 2)
    zd = (None if (al_at(ins, 8) is None) else al_at(ins, 8))
    if al_num_eq(pk, 7):
        if (al_truthy(xcl_shim_dsts_p7_ok(ds)) and al_truthy(xcl_shim_dsts_p7_ok(zd))):
            return None
        else:
            return "TC save/restore helper must only write x16/x17/flags"
    elif (al_num_eq(pk, 8) and al_eq(sub, sym("entry"))):
        if (al_truthy(xcl_shim_dsts_p8e_ok(ds)) and al_truthy(xcl_shim_dsts_p8e_ok(zd))):
            return None
        else:
            return "outlined tramp entry helper must only write x9..x12/x16/x17/flags"
    else:
        return None

# True when every destination key in `ds` is in `{16, 17, 80}`.
# local
def xcl_shim_dsts_p7_ok(ds) -> bool:
    if (ds is None):
        return True
    elif al_truthy((
        lambda k:
            (al_bool(al_num_eq(k, 16)) or (al_bool(al_num_eq(k, 17)) or al_bool(al_num_eq(k, 80))))
    )(head(ds))):
        return xcl_shim_dsts_p7_ok(tail(ds))
    else:
        return None

# True when every destination key in `ds` is in `{9, 10, 11, 12, 16, 17, 80}`.
# local
def xcl_shim_dsts_p8e_ok(ds) -> bool:
    if (ds is None):
        return True
    elif al_truthy((
        lambda k:
            (
                (al_bool((k >= 9)) and al_bool((k <= 12))) or
                (al_bool(al_num_eq(k, 16)) or (al_bool(al_num_eq(k, 17)) or al_bool(al_num_eq(k, 80))))
            )
    )(head(ds))):
        return xcl_shim_dsts_p8e_ok(tail(ds))
    else:
        return None

# Check whether falling off the end of symbol `sym` at `addr + size` is allowed (only `alien_<op>` -> `xa_lf_fast_<op>`).
def xcl_shim_fallthrough_ok_p(cx) -> bool:
    pol = cx.get("pol")
    pk = al_at(pol, 0)
    row = (al_at(pol, 2) if (al_len(pol) > 2) else None)
    asym = cx.get("asym")
    return (
        al_bool(al_num_eq(pk, 4)) and
        (
            al_bool((not (row is None))) and
            (
                al_bool((asym is None)) or
                al_equal(asym.get(al_wrap((cx.get("addr") + cx.get("size")))), ("xa_lf_fast_" + nth(0, row)))
            )
        )
    )

# Apply a caller-saved register clobber set (setting each key to `15` = UNDEF/clobbered) after an allowlisted call.
# local
def xcl_shim_clobber(st, ks):
    if (ks is None):
        return st
    else:
        return xcl_shim_clobber(xcl_set(st, head(ks), 15), tail(ks))

# Check that none of `ks` hold a secret (`2`), clobbered (`15`), or (unless allowed) verdict (`22`/`30`) before a call.
# local
def xcl_shim_arg_bad_p(st, ks, allow_vd: bool) -> bool:
    if (ks is None):
        return None
    elif al_truthy((
        lambda v:
            (
                True
                if al_num_eq(v, 2)
                else (True if al_num_eq(v, 15) else (xcl_verdict_p(v) if (not al_truthy(allow_vd)) else None))
            )
    )(xcl_rv(st, head(ks)))):
        return True
    else:
        return xcl_shim_arg_bad_p(st, tail(ks), allow_vd)

# All caller-saved GPRs + vector registers + flags for SysV x86-64 or AAPCS64.
# local
def xcl_shim_call_clob(a64: bool):
    if al_truthy(a64):
        return xav_append_fast(
            [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 30, 80],
            xav_append_fast(xcl_range(32, 40, None), xcl_range(48, 64, None))
        )
    else:
        return xav_append_fast([0, 1, 2, 6, 7, 8, 9, 10, 11, 80], xcl_range(16, 80, None))

# Invalidate all frame cells (`c >= 0`) strictly below `sp-off` across a call (no red zone survives a call;
# when `sp-ok` is false, drop all frame cells `c >= 0`). Preserves negative metadata cells `-1..-3` unless `-3` is below SP.
# local
def xcl_shim_kill_below_sp(st, sp_ok: bool, sp_off: int):
    cm = al_at(st, 1)
    cm1 = (
        cm
        if al_num_eq(al_len(cm), 0)
        else al_map_fold((lambda acc, c, v: (map_del(acc, c) if ((c >= 0) and ((not al_truthy(sp_ok)) or (xcl_coff(c) < sp_off))) else (map_del(acc, -3) if (al_num_eq(c, -3) and
            ((not al_truthy(sp_ok)) or (al_num_eq(xcl_k(v), 5) and (xcl_splo(v) < sp_off)))) else acc))), cm, cm)
    )
    return [al_at(st, 0), cm1]

# Exact argument register keys read by a C-ABI export (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}).
# local
def xcl_shim_export_arg_regs(a64: bool, pol):
    na = xcl_shim_nargs(pol)
    if al_num_eq(na, 1):
        if al_truthy(a64):
            return [0]
        else:
            return [7]
    elif al_num_eq(na, 3):
        if al_truthy(a64):
            return [0, 1, 2]
        else:
            return [7, 6, 2]
    elif al_num_eq(na, 4):
        if al_truthy(a64):
            return [0, 1, 2, 3]
        else:
            return [7, 6, 2, 1]
    elif al_num_eq(na, 5):
        if al_truthy(a64):
            return [0, 1, 2, 3, 4]
        else:
            return [7, 6, 2, 1, 8]
    elif al_num_eq(na, 6):
        if al_truthy(a64):
            return [0, 1, 2, 3, 4, 5]
        else:
            return [7, 6, 2, 1, 8, 9]
    elif al_num_eq(na, 7):
        if al_truthy(a64):
            return [0, 1, 2, 3, 4, 5, 6]
        else:
            return [7, 6, 2, 1, 8, 9]
    else:
        if al_truthy(a64):
            return [0, 1, 2, 3, 4, 5, 6, 7]
        else:
            return [7, 6, 2, 1, 8, 9]

# Mark ONLY the 5 fast-path slots `{16, 24, 80, 96, 128}` of `TC_SAVE_BUF` `[lo, lo+136)` public `1` and record
# the entry-called save-buffer base token in cell `-3` (leaving the 96 unwritten bytes absent/secret fail-closed).
# local
def xcl_shim_tramp_entry_st(st, lo: int, fpv: int, sp: int, ci_f: int, ci_r: int):
    st0 = xav_list_fold(
        (lambda acc, off: (
            lambda a:
                xcl_cstore(acc, xcl_ckey(a), xcl_ckey(al_wrap((a + 7))), a, al_wrap((a + 8)), 1, True)
        )(al_wrap((lo + off)))),
        st,
        [16, 24, 80, 96, 128]
    )
    st1 = xcl_cput(xcl_cput(xcl_cput(st0, -1, fpv), -2, sp), -3, xcl_spv(lo, lo))
    return xcl_set(xcl_set(st1, 86, ci_f), 88, ci_r)

# True when `[lo, lo+120)` and `[lo+128, lo+136)` (excluding caller's `ret_off` at `[lo+120, lo+128)`) match the
# active `'tramp-entry` token in cell `-3`, have all 5 fast-path slots public, and hold no secret/clobbered/verdict cells.
# local
def xcl_shim_tramp_exit_ok(st, lo: int) -> bool:
    return (
        (
            al_map_fold((lambda ok, c, v: (
                (
                    (
                        al_bool((not al_num_eq(v, 2))) and
                        (al_bool((not al_num_eq(v, 15))) and al_bool((not al_truthy(xcl_verdict_p(v)))))
                    )
                    if (((c >= xcl_ckey(lo)) and (c <= xcl_ckey(al_wrap((lo + 119))))) or
                        ((c >= xcl_ckey(al_wrap((lo + 128)))) and (c <= xcl_ckey(al_wrap((lo + 135))))))
                    else True
                )
                if al_truthy(ok)
                else None
            )), True, al_at(st, 1))
            if al_truthy(xav_list_all_p(
                (lambda off: (
                    lambda cj:
                        (
                            al_bool((not al_num_eq(cj, 2))) and
                            (al_bool((not al_num_eq(cj, 15))) and al_bool((not al_truthy(xcl_verdict_p(cj)))))
                        )
                )(xcl_cjoin_range(st, xcl_ckey(al_wrap((lo + off))), xcl_ckey(al_wrap((lo + al_wrap((off + 7))))), 1))),
                [16, 24, 80, 96, 128]
            ))
            else None
        )
        if al_num_eq(al_map_get_or(al_at(st, 1), -3, -1), xcl_spv(lo, lo))
        else None
    )

# Execute an allowlisted direct `call`/`bl` (`op == 18`) inside a fast or slow shim: returns `(cons st1 errs)`.
# Invalidates caller stack cells below call-site SP, sets clobbered caller-saved regs to `15` (UNDEF), preserves
# secret verdict taint (`30`->`22`) across `'export-open`/`'ffi-unbox`, enforces exact args & `st[87]` progress.
def xcl_shim_step_call(st, ins, cx):
    arch = cx.get("arch")
    a64 = al_equal(arch, "aarch64")
    pol = cx.get("pol")
    pk = al_at(pol, 0)
    ck = al_at(ins, 10)
    clob = xcl_shim_call_clob(a64)
    sp_k = (31 if al_truthy(a64) else 4)
    sp = xcl_rv(st, sp_k)
    sp_off = (xcl_splo(sp) if al_num_eq(xcl_k(sp), 5) else 1)
    sp_ok = (
        al_bool(al_num_eq(xcl_k(sp), 5)) and
        (
            al_bool(al_num_eq(sp_off, xcl_sphi(sp))) and
            (al_bool((sp_off <= 0)) and al_bool(al_num_eq((sp_off & 15), (0 if al_truthy(a64) else 8))))
        )
    )
    cs = xcl_sec_cells(st)
    vec_ks = xcl_sec_keys(st, al_at(cx.get("av"), 2), None)
    gpr_ks = xcl_sec_keys(st, xcl_range(0, (31 if al_truthy(a64) else 16), [80]), None)
    e0 = (["call with untracked, positive, or misaligned stack pointer"] if (not al_truthy(sp_ok)) else (["secret left on stack across shim call"] if (not (cs is None)) else (["secret left in vector register across shim call"] if (not (vec_ks is None)) else (["secret left in GPR/flags across shim call"] if (not (gpr_ks is None)) else None))))
    st_k = xcl_shim_kill_below_sp(st, sp_ok, sp_off)
    if al_eq(ck, sym("rt-zc")):
        argk = (0 if al_truthy(a64) else 7)
        av = xcl_rv(st, argk)
        lo = (xcl_splo(av) if al_num_eq(xcl_k(av), 5) else 1)
        csz = al_wrap((8 * xcl_shim_nargs(pol)))
        ctx_ok = (
            (
                (
                    (
                        (
                            al_bool((lo >= sp_off)) and
                            (
                                al_bool((al_wrap((lo + csz)) <= 0)) and
                                (
                                    al_bool(al_num_eq((lo & 3), 0)) and
                                    al_bool(al_num_eq(xcl_k(xcl_cjoin_range(st_k, xcl_ckey(lo), xcl_ckey(al_wrap((lo + al_wrap((csz - 1))))), 1)), 1))
                                )
                            )
                        )
                        if al_truthy(sp_ok)
                        else None
                    )
                    if al_num_eq(xcl_splo(av), xcl_sphi(av))
                    else None
                )
                if al_num_eq(xcl_k(av), 5)
                else None
            )
            if (csz > 0)
            else None
        )
        e1 = (
            e0
            if al_truthy(ctx_ok)
            else cons(
                ("untracked, out-of-frame, frame-aliasing, or uninitialized/secret " + str(csz) + "B ctx passed to rt_zc_*"),
                e0
            )
        )
        rv = (
            22
            if ((al_len(pol) > 2) and
                (not (al_at(pol, 2) is None)) and
                (al_truthy(xav_str_ends_with_p(nth(2, al_at(pol, 2)), "-open")) or
                    al_truthy(xav_str_ends_with_p(nth(2, al_at(pol, 2)), "-open-noclobb"))))
            else 1
        )
        st1 = xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, rv), 87, 1)
        return cons(xcl_set(st1, 81, -1), e1)
    elif al_eq(ck, sym("tc-init")):
        st0 = xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, 11), 87, 1)
        st1 = (st0 if al_truthy(a64) else xcl_set(xcl_set(st0, 2, 43), 85, 1))
        return cons(xcl_set(st1, 81, -1), e0)
    elif (al_eq(ck, sym("tc-save")) or al_eq(ck, sym("tc-rest"))):
        sv = xcl_rv(st, 9)
        sub = (al_at(pol, 2) if (al_len(pol) > 2) else None)
        is_p8_buf = (
            al_bool(al_num_eq(pk, 8)) and
            (
                al_eq(ck, sym("tc-rest")) and
                (al_bool(al_num_eq(sv, 35)) and (al_eq(sub, sym("exit")) or al_eq(sub, sym("catch-r"))))
            )
        )
        p8_reent_ok = (
            al_bool((not al_truthy(is_p8_buf))) or
            (al_bool((not al_eq(sub, sym("exit")))) or al_bool(al_num_eq(xcl_rv(st, 85), 1)))
        )
        lo = (xcl_splo(sv) if al_num_eq(xcl_k(sv), 5) else 1)
        buf_ok = (
            (
                is_p8_buf
                if al_truthy(is_p8_buf)
                else (
                    (
                        (
                            (
                                al_bool((lo >= sp_off)) and
                                (al_bool((al_wrap((lo + 120)) <= 0)) and al_bool(al_num_eq((lo & 7), 0)))
                            )
                            if al_truthy(sp_ok)
                            else None
                        )
                        if al_num_eq(xcl_splo(sv), xcl_sphi(sv))
                        else None
                    )
                    if al_num_eq(xcl_k(sv), 5)
                    else None
                )
            )
            if al_num_eq(xcl_rv(st, 28), 11)
            else None
        )
        rest_ok = (
            True
            if al_eq(ck, sym("tc-save"))
            else (
                is_p8_buf
                if al_truthy(is_p8_buf)
                else (
                    (
                        lambda cj:
                            (al_bool((not al_num_eq(cj, 2))) and al_bool((not al_num_eq(cj, 15))))
                    )(xcl_cjoin_range(st_k, xcl_ckey(lo), xcl_ckey(al_wrap((lo + 119))), 1))
                    if al_truthy(buf_ok)
                    else None
                )
            )
        )
        e1 = (cons("invalid x28 (must be TCB) or out-of-frame/unaligned x9 save buffer", e0) if (not al_truthy(buf_ok)) else (cons("__xa_a64_tramp_tc_rest called in __xa_a64_tramp_exit without proven buf[128] != 0", e0) if (not al_truthy(p8_reent_ok)) else (cons("uninitialized or secret save buffer passed to __xa_a64_tramp_tc_rest", e0) if (not al_truthy(rest_ok)) else e0)))
        st0 = (
            xcl_shim_inval_sb_tok(xcl_cstore(st_k, xcl_ckey(lo), xcl_ckey(al_wrap((lo + 119))), lo, al_wrap((lo + 120)), 1, True), lo, al_wrap((lo + 120)))
            if (al_eq(ck, sym("tc-save")) and al_truthy(buf_ok) and (not al_truthy(is_p8_buf)))
            else st_k
        )
        st0b = (
            xcl_set(st0, 87, (xcl_rv(st0, 87) | 4194304))
            if (al_truthy(is_p8_buf) and al_truthy(p8_reent_ok))
            else st0
        )
        st1 = xcl_shim_clobber(st0b, [16, 17, 30, 80])
        return cons(xcl_set(st1, 81, -1), e1)
    elif al_eq(ck, sym("tramp-entry")):
        sv = xcl_rv(st, 9)
        fpv = xcl_rv(st, 29)
        v11 = xcl_rv(st, 11)
        v12 = xcl_rv(st, 12)
        ci_f = xcl_global_ci(v11)
        ci_r = xcl_global_ci(v12)
        lo = (xcl_splo(sv) if al_num_eq(xcl_k(sv), 5) else 1)
        ok = (
            (
                (
                    (
                        (
                            (
                                al_bool((lo >= sp_off)) and
                                (
                                    al_bool((al_wrap((lo + 136)) <= 0)) and
                                    (al_bool(al_num_eq((lo & 7), 0)) and (al_bool((ci_f >= 0)) and al_bool((ci_r >= 0))))
                                )
                            )
                            if al_truthy(sp_ok)
                            else None
                        )
                        if al_num_eq(xcl_splo(sv), xcl_sphi(sv))
                        else None
                    )
                    if al_num_eq(xcl_k(sv), 5)
                    else None
                )
                if al_num_eq(xcl_k(fpv), 5)
                else None
            )
            if al_num_eq(xcl_rv(st, 28), 11)
            else None
        )
        e1 = (
            e0
            if al_truthy(ok)
            else cons("invalid TCB/save-buf/catch-target args to __xa_a64_tramp_entry", e0)
        )
        st2 = (xcl_shim_tramp_entry_st(st_k, lo, fpv, sp, ci_f, ci_r) if al_truthy(ok) else st_k)
        return cons(xcl_set(xcl_shim_clobber(st2, [9, 10, 11, 12, 16, 17, 30, 80]), 81, -1), e1)
    elif (al_eq(ck, sym("tramp-exit")) or
        al_eq(ck, sym("tramp-catch-f")) or
        al_eq(ck, sym("tramp-catch-r"))):
        sv = xcl_rv(st, 9)
        lo = (xcl_splo(sv) if al_num_eq(xcl_k(sv), 5) else 1)
        buf_ok = (
            (
                (
                    (
                        (
                            (
                                (xcl_shim_tramp_exit_ok(st_k, lo) if al_num_eq((lo & 7), 0) else None)
                                if (al_wrap((lo + 136)) <= 0)
                                else None
                            )
                            if (lo >= sp_off)
                            else None
                        )
                        if al_truthy(sp_ok)
                        else None
                    )
                    if al_num_eq(xcl_splo(sv), xcl_sphi(sv))
                    else None
                )
                if al_num_eq(xcl_k(sv), 5)
                else None
            )
            if al_num_eq(xcl_rv(st, 28), 11)
            else None
        )
        arg_bad = (xcl_shim_arg_bad_p(st, [0], None) if (not al_eq(ck, sym("tramp-exit"))) else None)
        e1 = (cons("invalid TCB or uninitialized/corrupted save buffer passed to __xa_a64_tramp_exit/catch", e0) if (not al_truthy(buf_ok)) else (cons("secret verdict or clobbered arg passed to __xa_a64_tramp_catch", e0) if al_truthy(arg_bad) else e0))
        clob2 = (clob if al_eq(ck, sym("tramp-exit")) else xav_append_fast([19, 20, 21, 22], clob))
        return cons(xcl_set(xcl_shim_clobber(st_k, clob2), 81, -1), e1)
    elif al_eq(ck, sym("ffi-unbox")):
        argk = (0 if al_truthy(a64) else 7)
        av = xcl_rv(st, argk)
        e1 = (cons("call-clobbered value passed to rt_ffi_val_to_i64", e0) if al_num_eq(av, 15) else e0)
        rv = (22 if (al_truthy(xcl_verdict_p(av)) or al_num_eq(av, 2)) else 1)
        return cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, rv), 81, -1), e1)
    elif (al_eq(ck, sym("export-open")) or al_eq(ck, sym("export"))):
        e1 = (
            cons("secret verdict or clobbered arg passed to crypto export call", e0)
            if al_truthy(xcl_shim_arg_bad_p(st, xcl_shim_export_arg_regs(a64, pol), None))
            else e0
        )
        rv = (30 if al_eq(ck, sym("export-open")) else 1)
        return cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, rv), 81, -1), e1)
    elif al_eq(ck, sym("ffi-box")):
        e1 = (
            cons("secret verdict or clobbered arg passed to public call", e0)
            if al_truthy(xcl_shim_arg_bad_p(st, ([0] if al_truthy(a64) else [7]), None))
            else e0
        )
        return cons(xcl_set(xcl_set(xcl_shim_clobber(st_k, clob), 0, 1), 81, -1), e1)
    elif (al_eq(ck, sym("cleanup-err")) or
        al_eq(ck, sym("cleanup-arena")) or
        al_eq(ck, sym("cleanup-unw")) or
        al_eq(ck, sym("cleanup-trim"))):
        aks = (None if al_eq(ck, sym("cleanup-trim")) else (([0, 1] if al_truthy(a64) else [7, 6]) if al_eq(ck, sym("cleanup-arena")) else ([0] if al_truthy(a64) else [7])))
        e1 = (
            cons("secret verdict or clobbered arg passed to cleanup call", e0)
            if al_truthy(xcl_shim_arg_bad_p(st, aks, None))
            else e0
        )
        bit = (16777216 if al_eq(ck, sym("cleanup-err")) else (33554432 if al_eq(ck, sym("cleanup-arena")) else (67108864 if al_eq(ck, sym("cleanup-unw")) else 0)))
        st1 = xcl_shim_clobber(st_k, clob)
        st2 = (xcl_set(st1, 87, (xcl_rv(st1, 87) | bit)) if (al_num_eq(pk, 8) and (bit > 0)) else st1)
        return cons(xcl_set(st2, 81, -1), e1)
    else:
        return cons(st_k, cons("unallowlisted call target in shim", e0))

# Propagate post-call throwing state to active slow-shim catch handler(s) in `st[86]` (and `st[88]` for A64 outlined entry).
def xcl_shim_prop_catch(cx, i: int, ins, st_post):
    pol = cx.get("pol")
    pk = al_at(pol, 0)
    ck = al_at(ins, 10)
    ci = xcl_rv(st_post, 86)
    ci2 = xcl_rv(st_post, 88)
    if (not (al_num_eq(pk, 6) and
        al_truthy((lambda __xar_k: (True if al_equal(__xar_k, sym("ffi-box")) or al_equal(__xar_k, sym("ffi-unbox")) or al_equal(__xar_k, sym("export")) or al_equal(__xar_k, sym("export-open")) or al_equal(__xar_k, sym("cleanup-err")) or al_equal(__xar_k, sym("cleanup-arena")) or al_equal(__xar_k, sym("cleanup-unw")) else None))(ck)) and
        (ci >= 0))):
        return cx
    else:
        a64 = al_equal(cx.get("arch"), "aarch64")
        tfp = al_map_get_or(al_at(st_post, 1), -1, 1)
        tsp = al_map_get_or(al_at(st_post, 1), -2, 1)
        if (not (al_num_eq(xcl_k(tfp), 5) and al_num_eq(xcl_k(tsp), 5))):
            return xcl_err(cx, i, "throwing call with untracked TCB_TRAP_FP/SP for catch handler")
        else:
            st0 = xcl_set(xcl_set(st_post, 0, 1), 81, -1)
            st1 = (st0 if al_truthy(a64) else xcl_set(xcl_set(st0, 5, tfp), 4, tsp))
            cx1 = xcl_prop(cx, ci, st1)
            if (al_truthy(a64) and (ci2 >= 0) and (not al_num_eq(ci2, ci))):
                return xcl_prop(cx1, ci2, st1)
            else:
                return cx1

# Verify the exact 3-instruction linear `arch_prctl(ARCH_SET_GS, old_gs)` syscall sequence at index `i`:
# `mov $0x9e, %eax; mov $0x1001, %edi; syscall` with `rsi == OLD_GS (43)` and zero secrets.
# local
def xcl_shim_step_syscall(st, i: int, cx):
    im = cx.get("ins")
    lead = cx.get("lead")
    i1 = (im.get(al_wrap((i - 1))) if (i >= 1) else None)
    i2 = (im.get(al_wrap((i - 2))) if (i >= 2) else None)
    seq_ok = (
        al_bool((not (i1 is None))) and
        (
            al_bool((not (i2 is None))) and
            (
                al_bool((not (i in lead))) and
                (
                    al_bool((not (al_wrap((i - 1)) in lead))) and
                    (
                        al_bool(al_num_eq(al_at(i2, 1), 2)) and
                        (
                            al_equal(al_at(i2, 2), [0]) and
                            (
                                al_bool(al_num_eq(al_at(i2, 9), 158)) and
                                (
                                    al_bool(al_num_eq(al_at(i1, 1), 2)) and
                                    (
                                        al_equal(al_at(i1, 2), [7]) and
                                        (al_bool(al_num_eq(al_at(i1, 9), 4097)) and al_bool(al_num_eq(xcl_rv(st, 6), 43)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
    cs = xcl_sec_cells(st)
    vs = xcl_sec_keys(st, al_at(cx.get("av"), 2), None)
    gs = xcl_sec_keys(st, xcl_range(0, 16, [80]), None)
    st1 = xcl_set(xcl_shim_clobber(st, [0, 1, 11, 80]), 85, (0 if al_truthy(seq_ok) else 2))
    if (not al_truthy(seq_ok)):
        return cons(st1, ["syscall must be exact linear arch_prctl(ARCH_SET_GS, old_gs)"])
    elif ((not (cs is None)) or (not (vs is None)) or (not (gs is None))):
        return cons(st1, ["secret live across arch_prctl syscall"])
    else:
        return cons(xcl_set(st1, 81, -1), None)

# Execute a validated `%gs:[disp32]` load or store (`op == 20`) inside a slow trampoline (`pk == 6`).
# local
def xcl_shim_step_gs(st, ins, av):
    mem = al_at(ins, 4)
    dir = al_at(mem, 4)
    disp = al_at(mem, 2)
    ss = al_at(ins, 3)
    if (not al_num_eq(xcl_rv(st, 85), 1)):
        return cons(st, ["%gs: access when %gs.base is not proven to be TCB"])
    elif al_num_eq(dir, 1):
        lv = (11 if al_num_eq(disp, 0) else (19 if al_num_eq(disp, 208) else (al_map_get_or(al_at(st, 1), -1, 1) if al_num_eq(disp, 344) else (al_map_get_or(al_at(st, 1), -2, 1) if al_num_eq(disp, 352) else (27 if al_num_eq(disp, 360) else (43 if al_num_eq(disp, 70032) else 1))))))
        return xcl_finish(st, vec_set(ins, 4, None), lv, av, None)
    else:
        sv = (xcl_pv(al_at(ins, 9)) if (ss is None) else xcl_jkeys(st, ss, -1))
        r = xcl_store_ex(st, [2, disp, 11], 8, sv, xcl_rv(st, 4), 6)
        return cons(head(r), (None if (tail(r) is None) else [tail(r)]))

# Execute shim-only ops `19..24` (`push imm8`, `%gs:` mov, `wrgsbase`/`syscall`/`lock xadd`, AArch64 `stp-pre`/`ldp-post`,
# `ldaxr`/`stlxr`, `ldar`/`ldarb`). Fails closed whenever `pk` does not admit the opcode.
def xcl_shim_step_op(st, ins, i: int, cx):
    op = al_at(ins, 1)
    pol = cx.get("pol")
    pk = al_at(pol, 0)
    av = cx.get("av")
    arch = cx.get("arch")
    txt = al_at(ins, 6)
    if al_num_eq(op, 19):
        if (not al_num_eq(pk, 6)):
            return cons(st, ["push imm8 is only permitted in slow trampolines"])
        else:
            sp = xcl_rv(st, 4)
            if (not (al_num_eq(xcl_k(sp), 5) and al_num_eq(xcl_splo(sp), xcl_sphi(sp)))):
                return cons(st, ["push imm8 with untracked stack pointer"])
            else:
                o = al_wrap((xcl_splo(sp) - 8))
                return xcl_finish(
                    xcl_set(st, 4, xcl_spv(o, o)),
                    [0, 0, None, None, [4, -1, 0, 8, 2, 1], -1, "", None, None, 0, None, 0],
                    xcl_pv(al_at(ins, 9)),
                    av,
                    None
                )
    elif al_num_eq(op, 20):
        if (not al_num_eq(pk, 6)):
            return cons(st, ["TC-free shim must not access %gs:"])
        else:
            return xcl_shim_step_gs(st, ins, av)
    elif al_num_eq(op, 21):
        if (not al_num_eq(pk, 6)):
            return cons(st, ["TC-free shim must not execute wrgsbase/syscall/lock"])
        elif al_equal(txt, "syscall"):
            return xcl_shim_step_syscall(st, i, cx)
        elif al_equal(txt, "wrgsbase"):
            sv = xcl_rv(st, head(al_at(ins, 3)))
            if (not al_num_eq(sv, 43)):
                return cons(xcl_set(st, 85, 2), ["wrgsbase requires OLD_GS provenance from rt_lib_enter"])
            else:
                return cons(xcl_set(st, 85, 0), None)
        elif al_equal(txt, "rdgsbase"):
            if (not al_num_eq(xcl_rv(st, 85), 0)):
                return cons(
                    st,
                    ["rdgsbase forbidden while Alien TCB is active or mixed on %gs.base (cannot forge OLD_GS)"]
                )
            else:
                return xcl_finish(st, vec_set(ins, 4, None), 43, av, None)
        elif al_equal(txt, "lock xadd"):
            mem = al_at(ins, 4)
            ea = xcl_ea(st, mem)
            sv = xcl_rv(st, head(al_at(ins, 3)))
            ok_m = (
                (al_bool(al_num_eq(al_at(ea, 1), 0)) if al_truthy(xcl_global_p(al_at(ea, 2))) else None)
                if al_num_eq(al_at(ea, 0), 2)
                else None
            )
            ok_v = (
                al_bool((not al_truthy(xcl_verdict_p(sv)))) and
                (
                    al_bool((not al_num_eq(sv, 15))) and
                    (
                        al_bool(al_num_eq(xcl_k(sv), 1)) or
                        (al_bool(al_num_eq(sv, 6)) or (al_bool(al_num_eq(sv, 14)) or al_bool(al_num_eq(sv, 38))))
                    )
                )
            )
            if (not al_truthy(ok_m)):
                return cons(st, ["lock xadd must target a public GLOBAL address"])
            elif (not al_truthy(ok_v)):
                return cons(st, ["lock xadd operand must be a public scalar"])
            else:
                return xcl_finish(st, vec_set(ins, 4, None), 1, av, None)
        else:
            return cons(st, [("unmodeled op 21: " + txt)])
    elif al_num_eq(op, 22):
        if (not (al_num_eq(pk, 5) or al_num_eq(pk, 6) or al_num_eq(pk, 8))):
            return cons(st, ["writeback stp/ldp is only permitted in shims"])
        else:
            return xcl_shim_step_a64_pair(st, ins, pol, arch)
    elif al_num_eq(op, 23):
        if (not (al_num_eq(pk, 6) or al_num_eq(pk, 8))):
            return cons(st, ["ldaxr/stlxr is only permitted in slow trampolines"])
        else:
            rn = head(al_at(ins, 3))
            bv = xcl_rv(st, rn)
            sv = (xcl_rv(st, head(tail(al_at(ins, 3)))) if pairp(tail(al_at(ins, 3))) else 1)
            ok_v = (
                al_bool((not al_truthy(xcl_verdict_p(sv)))) and
                (
                    al_bool((not al_num_eq(sv, 15))) and
                    (
                        al_bool(al_num_eq(xcl_k(sv), 1)) or
                        (al_bool(al_num_eq(sv, 6)) or (al_bool(al_num_eq(sv, 14)) or al_bool(al_num_eq(sv, 38))))
                    )
                )
            )
            if (not al_truthy(xcl_global_p(bv))):
                return cons(st, ["ldaxr/stlxr must target a public GLOBAL address"])
            elif (not al_truthy(ok_v)):
                return cons(st, ["stlxr operand must be a public scalar"])
            else:
                return xcl_finish(st, vec_set(ins, 4, None), 1, av, None)
    elif al_num_eq(op, 24):
        if (pk < 4):
            return cons(st, ["ldar/ldarb is only permitted in shims"])
        else:
            fe = xcl_a64_frame_err(st, ins, av)
            ml = xcl_mload_ex(st, ins, None, pol, arch)
            lv = head(ml)
            err = (fe if al_truthy(fe) else tail(ml))
            e0 = (None if (err is None) else [err])
            return xcl_finish(st, vec_set(ins, 4, None), (1 if al_num_eq(lv, -1) else lv), av, e0)
    else:
        return cons(st, [("unmodeled shim op " + str(op))])

# Execute AArch64 64-bit GPR `stp-pre` (dir=2) or `ldp-post` (dir=1) using exact raw `(vec rt rt2)` in `ins[10]`,
# enforcing 16-byte SP alignment, exact `xzr` (`31`) slot mapping, and frame / caller-stack-arg bounds.
# local
def xcl_shim_step_a64_pair(st, ins, pol, arch: str):
    mem = al_at(ins, 4)
    dir = al_at(mem, 4)
    imm = al_at(ins, 9)
    pair = al_at(ins, 10)
    pk = al_at(pol, 0)
    sp = xcl_rv(st, 31)
    if (not (vecp(pair) and
        al_num_eq(al_at(mem, 0), 31) and
        al_num_eq(xcl_k(sp), 5) and
        al_num_eq(xcl_splo(sp), xcl_sphi(sp)))):
        return cons(st, ["writeback stp/ldp with non-sp or untracked stack pointer"])
    else:
        cur = xcl_splo(sp)
        nlo = al_wrap((cur + imm))
        rt = al_at(pair, 0)
        rt2 = al_at(pair, 1)
        if (not (al_num_eq((cur & 15), 0) and al_num_eq((nlo & 15), 0) and (nlo <= 0))):
            return cons(st, ["writeback stp/ldp violates 16-byte SP alignment or entry_sp bound"])
        elif al_num_eq(dir, 2):
            if (imm >= 0):
                return cons(st, ["stp-pre must decrement sp"])
            else:
                st1 = xcl_set(st, 31, xcl_spv(nlo, nlo))
                v0 = (xcl_pv(0) if al_num_eq(rt, 31) else xcl_rv(st1, rt))
                v1 = (xcl_pv(0) if al_num_eq(rt2, 31) else xcl_rv(st1, rt2))
                r0 = xcl_store_pol(st1, [0, nlo, nlo], 8, v0, xcl_spv(nlo, nlo), pol)
                r1 = xcl_store_pol(head(r0), [0, al_wrap((nlo + 8)), al_wrap((nlo + 8))], 8, v1, xcl_spv(nlo, nlo), pol)
                e0 = (None if (tail(r0) is None) else [tail(r0)])
                e1 = (e0 if (tail(r1) is None) else cons(tail(r1), e0))
                return cons(head(r1), e1)
        else:
            rd_ok = (
                (
                    True
                    if (al_wrap((cur + 16)) <= 0)
                    else xcl_shim_stack_arg_ok_p(arch, pol, cur, al_wrap((cur + 16)))
                )
                if (imm > 0)
                else None
            )
            if (not al_truthy(rd_ok)):
                return cons(st, ["ldp-post reads outside frame/stack-arg window or has non-positive imm"])
            else:
                in_arg = al_bool((al_wrap((cur + 16)) > 0))
                v0a = (1 if al_truthy(in_arg) else xcl_load_ex(st, [0, cur, cur], 8, None, pk))
                v1a = (
                    1
                    if al_truthy(in_arg)
                    else xcl_load_ex(st, [0, al_wrap((cur + 8)), al_wrap((cur + 8))], 8, None, pk)
                )
                v0 = (1 if (al_num_eq(v0a, 6) and (not al_num_eq(pk, 6))) else v0a)
                v1 = (1 if (al_num_eq(v1a, 6) and (not al_num_eq(pk, 6))) else v1a)
                st1 = (st if al_num_eq(rt, 31) else xcl_set(st, rt, v0))
                st2 = (st1 if al_num_eq(rt2, 31) else xcl_set(st1, rt2, v1))
                return cons(xcl_set(xcl_set(st2, 31, xcl_spv(nlo, nlo)), 81, -1), None)

# Decode x86-64 `%gs:`-prefixed 64-bit `[disp32]` `mov` / `movq` (`89`, `8b`, `c7`) as shim op `20`, or fail closed.
# Rejects `0x66`/`0xF0`/`0xF2`/`0xF3` prefixes, non-REX.W partial-width forms, and any register base/index.
def xcl_x86_gs_dec(code: str, p0: int, q: int, end: int, pf: int, rex: int, b: int):
    if (not al_num_eq(pf, 8)):
        return xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "forbidden extra prefix with %gs:")
    elif al_num_eq((rex & 8), 0):
        return xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "non-64-bit %gs: mov (REX.W required)")
    elif (not (al_num_eq(b, 137) or al_num_eq(b, 139) or al_num_eq(b, 199))):
        return xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "unmodeled %gs:-prefixed instruction")
    else:
        mr = xcl_modrm(code, al_wrap((q + 1)), end, rex)
        if ((mr is None) or al_num_eq(al_at(mr, 1), 3)):
            return xcl_bad(0, "truncated or register %gs: mov")
        else:
            isz = (4 if al_num_eq(b, 199) else 0)
            ip = al_wrap((al_wrap((q + 1)) + al_at(mr, 0)))
            n = al_wrap((al_wrap((ip - p0)) + isz))
            gk = al_at(mr, 2)
            m = al_at(mr, 4)
            if (al_wrap((ip + isz)) > end):
                return xcl_bad(0, "truncated")
            elif (not (al_num_eq(al_at(m, 0), -1) and al_num_eq(al_at(m, 1), -1))):
                return xcl_bad(n, "%gs: mov must use absolute [disp32] addressing")
            elif (al_num_eq(b, 199) and (not al_num_eq((gk & 7), 0))):
                return xcl_bad(n, "unmodeled %gs: C7")
            elif al_num_eq(b, 139):
                return xcl_ins(n, 20, [gk], None, xcl_memw(m, 8, 1), -1, "mov %gs:,r")
            elif al_num_eq(b, 137):
                return xcl_ins(n, 20, None, [gk], xcl_memw(m, 8, 2), -1, "mov r,%gs:")
            else:
                return vec_set(xcl_ins(n, 20, None, None, xcl_memw(m, 8, 2), -1, "movq imm,%gs:"), 9, xcl_s32(code, ip))

# Decode x86-64 64-bit `lock xadd` (`f0 REX.W 0f c1 /r`) as shim op `21`, or fail closed.
def xcl_x86_lock_dec(code: str, p0: int, q: int, end: int, pf: int, rex: int):
    if (not al_num_eq(pf, 16)):
        return xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "forbidden extra prefix with lock")
    elif al_num_eq((rex & 8), 0):
        return xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "non-64-bit lock xadd (REX.W required)")
    elif ((al_wrap((q + 1)) >= end) or
        (not al_num_eq(al_at(code, q), 15)) or
        (not al_num_eq(al_at(code, al_wrap((q + 1))), 193))):
        return xcl_bad(al_wrap((al_wrap((q - p0)) + 1)), "unmodeled lock-prefixed instruction")
    else:
        mr = xcl_modrm(code, al_wrap((q + 2)), end, rex)
        if ((mr is None) or al_num_eq(al_at(mr, 1), 3)):
            return xcl_bad(0, "truncated or register lock xadd")
        else:
            n = al_wrap((al_wrap((q - p0)) + al_wrap((2 + al_at(mr, 0)))))
            gk = al_at(mr, 2)
            m = al_at(mr, 4)
            return xcl_ins(n, 21, [gk, 80], cons(gk, xcl_mregs(m)), xcl_memw(m, 8, 0), -1, "lock xadd")

