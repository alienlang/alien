# [Alien pure view (python) | 78 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
# entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
def xa_word_builtin_info(name):
    if al_equal(name, "bytes-u16-at"):
        return [2, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"]
    elif al_equal(name, "bytes-u56-at"):
        return [2, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"]
    elif al_equal(name, "bytes-u16be-at"):
        return [2, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"]
    elif al_equal(name, "bytes-u32be-at"):
        return [2, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"]
    elif al_equal(name, "fxmulhi"):
        return [2, "rt_b_fxmulhi", "rt_clo_fxmulhi"]
    elif al_equal(name, "strbuf-push-u16!"):
        return [2, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"]
    elif al_equal(name, "strbuf-push-u32!"):
        return [2, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"]
    elif al_equal(name, "strbuf-push-u56!"):
        return [2, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"]
    elif al_equal(name, "strbuf-push-u64!"):
        return [2, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"]
    elif al_equal(name, "bytes-f64-at"):
        return [2, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"]
    elif al_equal(name, "bytes-f32-at"):
        return [2, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"]
    elif al_equal(name, "bytes-f64be-at"):
        return [2, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"]
    elif al_equal(name, "f64-vec-make"):
        return [2, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"]
    elif al_equal(name, "vec-make"):
        return [2, "rt_b_vec_make", "rt_clo_vec_make"]
    elif al_equal(name, "bytes-ascii-upcase"):
        return [1, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"]
    elif al_equal(name, "bytes-ascii-downcase"):
        return [1, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"]
    elif al_equal(name, "bytes-xxh32"):
        return [4, "rt_b_bytes_xxh32", "rt_clo_bytes_xxh32"]
    elif al_equal(name, "bytes-xxh64"):
        return [4, "rt_b_bytes_xxh64", "rt_clo_bytes_xxh64"]
    elif al_equal(name, "bytes-xxh64-low"):
        return [4, "rt_b_bytes_xxh64_low", "rt_clo_bytes_xxh64_low"]
    elif al_equal(name, "strbuf-push-f64!"):
        return [2, "rt_b_strbuf_push_f64", "rt_clo_strbuf_push_f64"]
    elif al_equal(name, "strbuf-push-f32!"):
        return [2, "rt_b_strbuf_push_f32", "rt_clo_strbuf_push_f32"]
    elif al_equal(name, "bytes-aes128-ecb-block"):
        return [2, "rt_b_bytes_aes128_ecb_block", "rt_clo_bytes_aes128_ecb_block"]
    elif al_equal(name, "bytes-aes128-gcm-seal"):
        return [4, "rt_b_bytes_aes128_gcm_seal", "rt_clo_bytes_aes128_gcm_seal"]
    elif al_equal(name, "bytes-aes128-gcm-open"):
        return [4, "rt_b_bytes_aes128_gcm_open", "rt_clo_bytes_aes128_gcm_open"]
    elif al_equal(name, "bytes-aes256-gcm-seal"):
        return [4, "rt_b_bytes_aes256_gcm_seal", "rt_clo_bytes_aes256_gcm_seal"]
    elif al_equal(name, "bytes-aes256-gcm-open"):
        return [4, "rt_b_bytes_aes256_gcm_open", "rt_clo_bytes_aes256_gcm_open"]
    elif al_equal(name, "bytes-aes128-gcm-seal-iv"):
        return [4, "rt_b_bytes_aes128_gcm_seal_iv", "rt_clo_bytes_aes128_gcm_seal_iv"]
    elif al_equal(name, "bytes-aes128-gcm-open-iv"):
        return [4, "rt_b_bytes_aes128_gcm_open_iv", "rt_clo_bytes_aes128_gcm_open_iv"]
    elif al_equal(name, "bytes-aes256-gcm-seal-iv"):
        return [4, "rt_b_bytes_aes256_gcm_seal_iv", "rt_clo_bytes_aes256_gcm_seal_iv"]
    elif al_equal(name, "bytes-aes256-gcm-open-iv"):
        return [4, "rt_b_bytes_aes256_gcm_open_iv", "rt_clo_bytes_aes256_gcm_open_iv"]
    elif al_equal(name, "bytes-chacha20-poly1305-seal"):
        return [4, "rt_b_bytes_chacha20_poly1305_seal", "rt_clo_bytes_chacha20_poly1305_seal"]
    elif al_equal(name, "bytes-chacha20-poly1305-open"):
        return [4, "rt_b_bytes_chacha20_poly1305_open", "rt_clo_bytes_chacha20_poly1305_open"]
    elif al_equal(name, "bytes-aes256-gcm-siv-seal"):
        return [4, "rt_b_bytes_aes256_gcm_siv_seal", "rt_clo_bytes_aes256_gcm_siv_seal"]
    elif al_equal(name, "bytes-aes256-gcm-siv-open"):
        return [4, "rt_b_bytes_aes256_gcm_siv_open", "rt_clo_bytes_aes256_gcm_siv_open"]
    elif al_equal(name, "secret-slot-from-bytes"):
        return [1, "rt_b_secret_slot_from_bytes", "rt_clo_secret_slot_from_bytes"]
    elif al_equal(name, "secret-slot-random"):
        return [1, "rt_b_secret_slot_random", "rt_clo_secret_slot_random"]
    elif al_equal(name, "secret-slot-len"):
        return [1, "rt_b_secret_slot_len", "rt_clo_secret_slot_len"]
    elif al_equal(name, "secret-slot-live-p"):
        return [1, "rt_b_secret_slot_live_p", "rt_clo_secret_slot_live_p"]
    elif al_equal(name, "secret-slot-slice"):
        return [3, "rt_b_secret_slot_slice", "rt_clo_secret_slot_slice"]
    elif al_equal(name, "secret-slot-concat"):
        return [2, "rt_b_secret_slot_concat", "rt_clo_secret_slot_concat"]
    elif al_equal(name, "secret-slot-wipe!"):
        return [1, "rt_b_secret_slot_wipe", "rt_clo_secret_slot_wipe"]
    elif al_equal(name, "secret-slot-aead-seal"):
        return [5, "rt_b_secret_slot_aead_seal", "rt_clo_secret_slot_aead_seal"]
    elif al_equal(name, "secret-slot-aead-open"):
        return [5, "rt_b_secret_slot_aead_open", "rt_clo_secret_slot_aead_open"]
    elif al_equal(name, "secret-slot-aead-seal-into"):
        return [7, "rt_b_secret_slot_aead_seal_into", "rt_clo_secret_slot_aead_seal_into"]
    elif al_equal(name, "secret-slot-aead-open-into"):
        return [7, "rt_b_secret_slot_aead_open_into", "rt_clo_secret_slot_aead_open_into"]
    elif al_equal(name, "secret-slot-hmac-into"):
        return [3, "rt_b_secret_slot_hmac_into", "rt_clo_secret_slot_hmac_into"]
    elif al_equal(name, "secret-slot-hkdf-expand"):
        return [4, "rt_b_secret_slot_hkdf_expand", "rt_clo_secret_slot_hkdf_expand"]
    elif al_equal(name, "secret-slot-hkdf-iv12"):
        return [3, "rt_b_secret_slot_hkdf_iv12", "rt_clo_secret_slot_hkdf_iv12"]
    elif al_equal(name, "secret-slot-aes128-ecb"):
        return [2, "rt_b_secret_slot_aes128_ecb", "rt_clo_secret_slot_aes128_ecb"]
    elif al_equal(name, "secret-slot-ct-eq"):
        return [2, "rt_b_secret_slot_ct_eq", "rt_clo_secret_slot_ct_eq"]
    elif al_equal(name, "bytes-keccak-f1600"):
        return [1, "rt_b_bytes_keccak_f1600", "rt_clo_bytes_keccak_f1600"]
    elif al_equal(name, "bytes-sha512"):
        return [1, "rt_b_bytes_sha512", "rt_clo_bytes_sha512"]
    elif al_equal(name, "bytes-sha384"):
        return [1, "rt_b_bytes_sha384", "rt_clo_bytes_sha384"]
    elif al_equal(name, "bytes-sha1"):
        return [1, "rt_b_bytes_sha1", "rt_clo_bytes_sha1"]
    elif al_equal(name, "bytes-hmac-sha1"):
        return [2, "rt_b_bytes_hmac_sha1", "rt_clo_bytes_hmac_sha1"]
    elif al_equal(name, "bytes-hmac-sha256-init"):
        return [1, "rt_b_bytes_hmac_sha256_init", "rt_clo_bytes_hmac_sha256_init"]
    elif al_equal(name, "bytes-hmac-sha256-mac"):
        return [2, "rt_b_bytes_hmac_sha256_mac", "rt_clo_bytes_hmac_sha256_mac"]
    elif al_equal(name, "bytes-blake2b"):
        return [3, "rt_b_bytes_blake2b", "rt_clo_bytes_blake2b"]
    elif al_equal(name, "bytes-blake2b-param"):
        return [5, "rt_b_bytes_blake2b_param", "rt_clo_bytes_blake2b_param"]
    elif al_equal(name, "bytes-modexp-ct"):
        return [3, "rt_b_bytes_modexp_ct", "rt_clo_bytes_modexp_ct"]
    elif al_equal(name, "bytes-keccak-absorb"):
        return [3, "rt_b_bytes_keccak_absorb", "rt_clo_bytes_keccak_absorb"]
    elif al_equal(name, "bytes-keccak-sponge"):
        return [4, "rt_b_bytes_keccak_sponge", "rt_clo_bytes_keccak_sponge"]
    elif al_equal(name, "bytes-keccak-f1600-4x"):
        return [1, "rt_b_bytes_keccak_f1600_4x", "rt_clo_bytes_keccak_f1600_4x"]
    elif al_equal(name, "bytes-keccak-xof4x"):
        return [4, "rt_b_bytes_keccak_xof4x", "rt_clo_bytes_keccak_xof4x"]
    elif al_equal(name, "f64->bits"):
        return [1, "rt_b_f64_to_bits", "rt_clo_f64_to_bits"]
    elif al_equal(name, "bits->f64"):
        return [1, "rt_b_bits_to_f64", "rt_clo_bits_to_f64"]
    elif al_equal(name, "f16-bits->f32"):
        return [1, "rt_b_f16_bits_to_f32", "rt_clo_f16_bits_to_f32"]
    elif al_equal(name, "f32->f16-bits"):
        return [1, "rt_b_f32_to_f16_bits", "rt_clo_f32_to_f16_bits"]
    elif al_equal(name, "i64-popcnt"):
        return [1, "rt_b_i64_popcnt", "rt_clo_i64_popcnt"]
    elif al_equal(name, "i64-ctz"):
        return [1, "rt_b_i64_ctz", "rt_clo_i64_ctz"]
    elif al_equal(name, "i64-clz"):
        return [1, "rt_b_i64_clz", "rt_clo_i64_clz"]
    elif al_equal(name, "crc32-ieee-str"):
        return [4, "rt_b_crc32_ieee_str", "rt_clo_crc32_ieee_str"]
    elif al_equal(name, "crc32-ieee-u8-vec"):
        return [4, "rt_b_crc32_ieee_u8_vec", "rt_clo_crc32_ieee_u8_vec"]
    elif al_equal(name, "adler32-update"):
        return [4, "rt_b_adler32_update", "rt_clo_adler32_update"]
    elif al_equal(name, "adler32-combine"):
        return [3, "rt_b_adler32_combine", "rt_clo_adler32_combine"]
    else:
        return None

# The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
def xa_word_push_p(hn):
    return xa_str_in(hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!")

# The strbuf float appends, shaped like the integer ones: the 8 IEEE-754 bytes of a number as f64, or the 4 of its
# single rounding.
def xa_word_pushf_p(hn):
    return xa_str_in(hn, "strbuf-push-f64!", "strbuf-push-f32!")

# Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
# fixnum (static type `i64`).
def xa_word_pure2_p(hn):
    return xa_str_in(
        hn,
        "bytes-u16-at",
        "bytes-u32-at",
        "bytes-u56-at",
        "bytes-u16be-at",
        "bytes-u32be-at",
        "fxmulhi",
        "u8-vec-u16-at",
        "u8-vec-u32-at",
        "u8-vec-u56-at"
    )

# The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64.
def xa_word_f64load_p(hn):
    return xa_str_in(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at")

# The ASCII case maps, each returning its argument itself when no byte changes.
def xa_word_case_p(hn):
    return xa_str_in(hn, "bytes-ascii-upcase", "bytes-ascii-downcase")

# The range hashes `(s start end seed)`: XXH32, the exact XXH64 and the low 32 bits of the XXH64.
def xa_word_xxh_p(hn):
    return xa_str_in(hn, "bytes-xxh32", "bytes-xxh64", "bytes-xxh64-low")

# The 4-argument AEAD seal/open builtins `(key nonce aad data)`.
def xa_word_aead4_p(hn):
    return xa_str_in(
        hn,
        "bytes-aes128-gcm-seal",
        "bytes-aes128-gcm-open",
        "bytes-aes256-gcm-seal",
        "bytes-aes256-gcm-open",
        "bytes-aes128-gcm-seal-iv",
        "bytes-aes128-gcm-open-iv",
        "bytes-aes256-gcm-seal-iv",
        "bytes-aes256-gcm-open-iv",
        "bytes-chacha20-poly1305-seal",
        "bytes-chacha20-poly1305-open",
        "bytes-aes256-gcm-siv-seal",
        "bytes-aes256-gcm-siv-open"
    )

# The Keccak builtins `(bytes-keccak-f1600 st)`, `(bytes-keccak-absorb msg rate ds)`,
# `(bytes-keccak-sponge msg rate ds outlen)` and the 4-way `(bytes-keccak-f1600-4x st4)` and
# `(bytes-keccak-xof4x msgs rate ds outlen)`, keyed by their exact arity.
def xa_word_keccak_p(hn, argc):
    if al_equal(hn, "bytes-keccak-f1600"):
        return al_equal(argc, 1)
    elif al_equal(hn, "bytes-keccak-absorb"):
        return al_equal(argc, 3)
    elif al_equal(hn, "bytes-keccak-sponge"):
        return al_equal(argc, 4)
    elif al_equal(hn, "bytes-keccak-f1600-4x"):
        return al_equal(argc, 1)
    elif al_equal(hn, "bytes-keccak-xof4x"):
        return al_equal(argc, 4)
    else:
        return None

# The one-argument SHA-2 builtins `(bytes-sha512 s)` and `(bytes-sha384 s)`.
def xa_word_sha512_p(hn):
    return xa_str_in(hn, "bytes-sha512", "bytes-sha384")

# The RFC 7693 BLAKE2b builtins `(bytes-blake2b data out-len key)` and `(bytes-blake2b-param data out-len key salt personal)`.
def xa_word_blake2b_p(hn, argc):
    if al_equal(hn, "bytes-blake2b"):
        return al_equal(argc, 3)
    elif al_equal(hn, "bytes-blake2b-param"):
        return al_equal(argc, 5)
    else:
        return None

# The FIPS 180-4 SHA-1 and RFC 2104 HMAC-SHA1 builtins `(bytes-sha1 data)` and `(bytes-hmac-sha1 key msg)`.
def xa_word_sha1_p(hn, argc):
    if al_equal(hn, "bytes-sha1"):
        return al_equal(argc, 1)
    elif al_equal(hn, "bytes-hmac-sha1"):
        return al_equal(argc, 2)
    else:
        return None

# The keyed HMAC-SHA256 midstate builtins `(bytes-hmac-sha256-init key)` and `(bytes-hmac-sha256-mac state64 msg)`.
def xa_word_hmac_keyed_p(hn, argc):
    if al_equal(hn, "bytes-hmac-sha256-init"):
        return al_equal(argc, 1)
    elif al_equal(hn, "bytes-hmac-sha256-mac"):
        return al_equal(argc, 2)
    else:
        return None

# The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`.
def xa_word_modexp_p(hn, argc):
    return (al_equal(hn, "bytes-modexp-ct") and al_equal(argc, 3))

# Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
# f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
# XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
# f64 (`bits->f64`).
def xa_word_ret_type(hn, argc):
    if (al_equal(argc, 2) and al_truthy(xa_word_f64load_p(hn))):
        return "f64"
    elif (al_equal(argc, 2) and al_equal(hn, "f64-vec-make")):
        return "f64-vec"
    elif (al_equal(argc, 2) and al_equal(hn, "vec-make")):
        return "vec"
    elif (al_equal(argc, 2) and al_equal(hn, "bytes-aes128-ecb-block")):
        return "str"
    elif (al_equal(argc, 1) and al_truthy(xa_word_case_p(hn))):
        return "str"
    elif (al_equal(argc, 4) and al_truthy(xa_word_xxh_p(hn))):
        if al_equal(hn, "bytes-xxh64"):
            return "int"
        else:
            return 1
    elif (al_equal(argc, 4) and
        al_truthy(xa_str_in(
            hn,
            "bytes-aes128-gcm-seal",
            "bytes-aes256-gcm-seal",
            "bytes-aes128-gcm-seal-iv",
            "bytes-aes256-gcm-seal-iv",
            "bytes-chacha20-poly1305-seal",
            "bytes-aes256-gcm-siv-seal"
        ))):
        return "str"
    elif (al_equal(argc, 1) and
        al_truthy(xa_str_in(hn, "secret-slot-from-bytes", "secret-slot-random", "secret-slot-len"))):
        return 1
    elif (al_equal(argc, 2) and al_equal(hn, "secret-slot-concat")):
        return 1
    elif (al_equal(argc, 3) and al_equal(hn, "secret-slot-slice")):
        return 1
    elif (al_equal(argc, 5) and al_equal(hn, "secret-slot-aead-seal")):
        return "str"
    elif (al_equal(argc, 7) and al_equal(hn, "secret-slot-aead-seal-into")):
        return "u8-vec"
    elif (al_equal(argc, 7) and al_equal(hn, "secret-slot-aead-open-into")):
        return "opt:u8-vec"
    elif (al_equal(argc, 7) and al_equal(hn, "i32-vec-argon2-fill-block")):
        return "i32-vec"
    elif (al_equal(argc, 3) and al_equal(hn, "secret-slot-hmac-into")):
        return 1
    elif (al_equal(argc, 4) and al_equal(hn, "secret-slot-hkdf-expand")):
        return 1
    elif (al_equal(argc, 3) and al_equal(hn, "secret-slot-hkdf-iv12")):
        return "str"
    elif (al_equal(argc, 2) and al_equal(hn, "secret-slot-aes128-ecb")):
        return "str"
    elif (al_equal(argc, 1) and al_equal(hn, "f64->bits")):
        return "int"
    elif (al_equal(argc, 1) and al_truthy(xa_str_in(hn, "bits->f64", "f16-bits->f32"))):
        return "f64"
    elif (al_equal(argc, 1) and al_equal(hn, "f32->f16-bits")):
        return 1
    elif (al_equal(argc, 3) and al_truthy(xa_str_in(hn, "f64-fma", "f32-fma"))):
        return "f64"
    elif al_truthy(xa_word_keccak_p(hn, argc)):
        return "str"
    elif (al_equal(argc, 1) and al_truthy(xa_word_sha512_p(hn))):
        return "str"
    elif al_truthy(xa_word_blake2b_p(hn, argc)):
        return "str"
    elif al_truthy(xa_word_sha1_p(hn, argc)):
        return "str"
    elif al_truthy(xa_word_hmac_keyed_p(hn, argc)):
        return "str"
    elif al_truthy(xa_word_modexp_p(hn, argc)):
        return "str"
    elif (al_equal(argc, 4) and al_truthy(xa_str_in(hn, "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc"))):
        return "i64-vec"
    elif ((al_equal(argc, 4) and
            al_truthy(xa_str_in(hn, "crc32-ieee-str", "crc32-ieee-u8-vec", "adler32-update"))) or
        (al_equal(argc, 3) and al_equal(hn, "adler32-combine"))):
        return 1
    else:
        return 0

# Static argument type of a wave-2 or wave-3 builtin call (0 = any): the loads take a string and an integer
# offset, f64-vec-make an integer count and any number, vec-make an integer count and any fill, the ASCII case maps
# and AEAD builtins take strings, the range hashes a string, two fixnum bounds and an exact integer seed, and
# `bits->f64` an exact integer (`f64->bits` is typed with the other unary f64 builtins in xa_comp_types.aln).
def xa_word_arg_type(hn, argc, idx):
    if (al_equal(argc, 2) and al_truthy(xa_word_f64load_p(hn))):
        if al_equal(idx, 0):
            return "str"
        else:
            return 1
    elif (al_equal(argc, 2) and al_truthy(xa_str_in(hn, "f64-vec-make", "vec-make"))):
        if al_equal(idx, 0):
            return 1
        else:
            return 0
    elif (al_equal(argc, 2) and al_equal(hn, "bytes-aes128-ecb-block")):
        return "str"
    elif (al_equal(argc, 1) and al_truthy(xa_word_case_p(hn))):
        return "str"
    elif (al_equal(argc, 4) and al_truthy(xa_word_xxh_p(hn))):
        if al_equal(idx, 0):
            return "str"
        elif al_equal(idx, 3):
            return "int"
        else:
            return 1
    elif (al_equal(argc, 4) and al_truthy(xa_word_aead4_p(hn))):
        return "str"
    elif (al_equal(argc, 1) and al_equal(hn, "secret-slot-from-bytes")):
        return "str"
    elif (al_equal(argc, 1) and
        al_truthy(xa_str_in(hn, "secret-slot-random", "secret-slot-len", "secret-slot-live-p", "secret-slot-wipe!"))):
        return 1
    elif (al_equal(argc, 2) and al_equal(hn, "secret-slot-concat")):
        return 1
    elif (al_equal(argc, 3) and al_equal(hn, "secret-slot-slice")):
        return 1
    elif (al_equal(argc, 5) and
        al_truthy(xa_str_in(hn, "secret-slot-aead-seal", "secret-slot-aead-open"))):
        if (idx < 2):
            return 1
        else:
            return "str"
    elif (al_equal(argc, 7) and
        al_truthy(xa_str_in(hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into"))):
        if (al_equal(idx, 0) or al_equal(idx, 5)):
            return "u8-vec"
        elif (al_equal(idx, 3) or al_equal(idx, 4)):
            return "str"
        else:
            return 1
    elif (al_equal(argc, 7) and al_equal(hn, "i32-vec-argon2-fill-block")):
        if al_equal(idx, 0):
            return "i32-vec"
        elif (al_equal(idx, 2) or al_equal(idx, 4)):
            return 0
        else:
            return 1
    elif (al_equal(argc, 3) and
        al_truthy(xa_str_in(hn, "secret-slot-hmac-into", "secret-slot-hkdf-iv12"))):
        if (idx < 2):
            return 1
        else:
            return "str"
    elif (al_equal(argc, 4) and al_equal(hn, "secret-slot-hkdf-expand")):
        if al_equal(idx, 2):
            return "str"
        else:
            return 1
    elif (al_equal(argc, 2) and al_equal(hn, "secret-slot-aes128-ecb")):
        if al_equal(idx, 0):
            return 1
        else:
            return "str"
    elif (al_equal(argc, 2) and al_equal(hn, "secret-slot-ct-eq")):
        return 1
    elif (al_equal(argc, 1) and al_truthy(xa_str_in(hn, "bits->f64", "f16-bits->f32"))):
        return "int"
    elif al_truthy(xa_word_keccak_p(hn, argc)):
        if al_equal(idx, 0):
            return "str"
        else:
            return 1
    elif (al_equal(argc, 1) and al_truthy(xa_word_sha512_p(hn))):
        return "str"
    elif al_truthy(xa_word_blake2b_p(hn, argc)):
        if al_equal(idx, 1):
            return 1
        else:
            return "str"
    elif al_truthy(xa_word_sha1_p(hn, argc)):
        return "str"
    elif al_truthy(xa_word_hmac_keyed_p(hn, argc)):
        return "str"
    elif al_truthy(xa_word_modexp_p(hn, argc)):
        return "str"
    elif (al_equal(argc, 4) and al_equal(hn, "i64-vec-ntt")):
        if al_equal(idx, 0):
            return "i64-vec"
        else:
            return 1
    elif (al_equal(argc, 4) and al_equal(hn, "i64-vec-pqmul")):
        if (idx < 3):
            return "i64-vec"
        else:
            return 1
    elif (al_equal(argc, 4) and al_equal(hn, "i64-vec-ecc")):
        if al_equal(idx, 0):
            return "i64-vec"
        elif al_equal(idx, 1):
            return "str"
        else:
            return 1
    elif (al_equal(argc, 4) and al_equal(hn, "crc32-ieee-str")):
        if al_equal(idx, 1):
            return "str"
        else:
            return 1
    elif (al_equal(argc, 4) and al_equal(hn, "crc32-ieee-u8-vec")):
        if al_equal(idx, 1):
            return "u8-vec"
        else:
            return 1
    elif (al_equal(argc, 4) and al_equal(hn, "adler32-update")):
        if al_equal(idx, 1):
            return 0
        else:
            return 1
    elif (al_equal(argc, 3) and al_equal(hn, "adler32-combine")):
        return 1
    else:
        return 0

# Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed.
def xa_word_rt_f64_p(rtn):
    return xa_str_in(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at")

# Runtime labels of the 64-bit bit-manipulation builtins (`i64-popcnt`, `i64-ctz`, `i64-clz`).
def xa_word_rt_bitop_p(rtn):
    return xa_str_in(rtn, "rt_b_i64_popcnt", "rt_b_i64_ctz", "rt_b_i64_clz")

# AIR-L opcode for a 64-bit bit-manipulation runtime label, or nil.
def xa_word_bitop_lop(rtn):
    if al_equal(rtn, "rt_b_i64_popcnt"):
        return "l.popcnt"
    elif al_equal(rtn, "rt_b_i64_ctz"):
        return "l.ctz"
    elif al_equal(rtn, "rt_b_i64_clz"):
        return "l.clz"
    else:
        return None

# Runtime labels of the IEEE-754 bit casts: `rt_b_f64_to_bits` (an exact integer) and `rt_b_bits_to_f64` (an f64).
def xa_word_rt_bits_p(rtn):
    return xa_str_in(rtn, "rt_b_f64_to_bits", "rt_b_bits_to_f64")

# Proven result kind of a wave-2 or wave-3 runtime label for the AIR-H facts and the H-to-L kind map, or nil
# (XXH32 and the XXH64 low word always return a fixnum or raise; `rt_b_bits_to_f64` an f64 or raises; a builder
# routine returns a builder or raises).
def xa_word_rt_kind(rtn):
    if (al_truthy(xa_word_rt_f64_p(rtn)) or al_equal(rtn, "rt_b_bits_to_f64")):
        return "f64"
    elif al_equal(rtn, "rt_b_f64_vec_make"):
        return "f64-vec"
    elif (al_equal(rtn, "rt_b_vec_make") or al_equal(rtn, "rt_b_list_to_vec")):
        return "vec"
    elif al_truthy(xa_str_in(
        rtn,
        "rt_b_bytes_ascii_upcase",
        "rt_b_bytes_ascii_downcase",
        "rt_b_bytes_aes128_ecb_block",
        "rt_b_bytes_aes128_gcm_seal",
        "rt_b_bytes_aes256_gcm_seal",
        "rt_b_bytes_aes128_gcm_seal_iv",
        "rt_b_bytes_aes256_gcm_seal_iv",
        "rt_b_bytes_chacha20_poly1305_seal",
        "rt_b_bytes_aes256_gcm_siv_seal",
        "rt_b_secret_slot_aead_seal",
        "rt_b_secret_slot_aes128_ecb",
        "rt_b_secret_slot_hkdf_iv12",
        "rt_b_strbuf_to_str",
        "rt_fbip_strbuf_to_str",
        "rt_b_bytes_keccak_f1600",
        "rt_b_bytes_keccak_absorb",
        "rt_b_bytes_keccak_sponge",
        "rt_b_bytes_sha512",
        "rt_b_bytes_sha384",
        "rt_b_bytes_sha1",
        "rt_b_bytes_hmac_sha1",
        "rt_b_bytes_hmac_sha256_init",
        "rt_b_bytes_hmac_sha256_mac",
        "rt_b_bytes_blake2b",
        "rt_b_bytes_blake2b_param",
        "rt_b_bytes_modexp_ct",
        "rt_b_bytes_keccak_f1600_4x",
        "rt_b_bytes_keccak_xof4x"
    )):
        return "string"
    elif (al_truthy(xa_word_rt_bitop_p(rtn)) or
        al_truthy(xa_str_in(
            rtn,
            "rt_b_bytes_xxh32",
            "rt_b_bytes_xxh64_low",
            "rt_b_crc32_ieee_str",
            "rt_b_crc32_ieee_u8_vec",
            "rt_b_adler32_update",
            "rt_b_adler32_combine",
            "rt_b_secret_slot_from_bytes",
            "rt_b_secret_slot_random",
            "rt_b_secret_slot_len",
            "rt_b_secret_slot_slice",
            "rt_b_secret_slot_concat",
            "rt_b_secret_slot_hmac_into",
            "rt_b_secret_slot_hkdf_expand"
        ))):
        return "fix"
    elif al_truthy(xa_str_in(
        rtn,
        "rt_b_u8_vec_set_u16",
        "rt_fbip_u8_vec_set_u16",
        "rt_b_u8_vec_set_u32",
        "rt_fbip_u8_vec_set_u32",
        "rt_b_u8_vec_set_u56",
        "rt_fbip_u8_vec_set_u56",
        "rt_b_u8_vec_copy",
        "rt_fbip_u8_vec_copy",
        "rt_b_u8_vec_fill",
        "rt_fbip_u8_vec_fill",
        "rt_b_secret_slot_aead_seal_into",
        "rt_fbip_secret_slot_aead_seal_into",
        "rt_b_u8_vec_byte_op",
        "rt_fbip_u8_vec_byte_op",
        "rt_b_u8_vec_lut256",
        "rt_fbip_u8_vec_lut256",
        "rt_b_u8_vec_swizzle4",
        "rt_fbip_u8_vec_swizzle4",
        "rt_b_u8_vec_deinterleave",
        "rt_fbip_u8_vec_deinterleave",
        "rt_b_u8_vec_interleave",
        "rt_fbip_u8_vec_interleave",
        "rt_b_u8_vec_macc_u8",
        "rt_fbip_u8_vec_macc_u8",
        "rt_b_u8_vec_resample_v16",
        "rt_fbip_u8_vec_resample_v16"
    )):
        return "u8-vec"
    elif al_truthy(xa_str_in(
        rtn,
        "rt_b_u8_vec_resample_h",
        "rt_fbip_u8_vec_resample_h",
        "rt_b_i32_vec_argon2_fill_block",
        "rt_fbip_i32_vec_argon2_fill_block"
    )):
        return "i32-vec"
    elif al_truthy(xa_word_strbuf_rt_p(rtn)):
        return "strbuf"
    else:
        return None

# Runtime labels whose every normal return is a string builder: `strbuf-new` and the shared and affine appends and
# clears, each of which validates its builder (or allocates a fresh one) before returning it and raises otherwise.
def xa_word_strbuf_rt_p(rtn):
    return (
        al_or(
            string_eq_at(rtn, 0, "rt_b_strbuf_push_"),
            lambda: al_or(
                string_eq_at(rtn, 0, "rt_fbip_strbuf_push_"),
                lambda: xa_str_in(rtn, "rt_b_strbuf_new", "rt_b_strbuf_clear", "rt_fbip_strbuf_clear")
            )
        )
        if stringp(rtn)
        else None
    )

# AIR-H proven `kind` fact of a heap result that xa-air-opt-h-rt-proven-fact does not list itself (vec-make's
# fresh boxed vector, a string builder, or a u8-vec word/copy/fill update), else nil.
def xa_word_rt_kind_fact(rtn):
    k = xa_word_rt_kind(rtn)
    if (al_equal(k, "vec") or al_equal(k, "strbuf") or al_equal(k, "u8-vec") or al_equal(k, "i32-vec")):
        return ["kind", k]
    else:
        return None

# Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
def xa_word_rt_fix_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_fxmulhi",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at"
    )

# Runtime labels whose result is always a fixnum (the AIR-H `fix` fact): the pure word builtins, plus the wave-3
# labels of proven kind `fix` (XXH32 and the XXH64 low word, which raise rather than return anything else).
def xa_word_rt_fixres_p(rtn):
    return al_or(xa_word_rt_fix_p(rtn), lambda: al_equal(xa_word_rt_kind(rtn), "fix"))

# Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins, the
# 64-bit bitops, the in-place writability probe of the inline appends, and the hand-assembled AEAD hardware leaves.
def xa_word_rt_nogc_p(rtn):
    return al_or(
        xa_word_rt_fix_p(rtn),
        lambda: al_or(
            xa_word_rt_bitop_p(rtn),
            lambda: (
                True
                if al_equal(rtn, "rt_b_i64_bit_raw")
                else xa_str_in(
                    rtn,
                    "rt_w1d_strbuf_writable",
                    "rt_aead_hw_probe",
                    "rt_aead_aes128_ecb_hw",
                    "rt_aead_aes128_gcm_hw",
                    "rt_aead_aes256_gcm_hw",
                    "rt_aead_chacha20_avx2",
                    "rt_aead_chacha20_avx512",
                    "rt_aead_aes256_gcm_siv_hw",
                    "rt_argon2_fill_block_avx512",
                    "rt_argon2_fill_block_avx2",
                    "rt_media_hw_probe",
                    "rt_crc32_ieee_hw",
                    "rt_adler32_hw",
                    "rt_r4_byte_op_hw",
                    "rt_r4_swizzle4_hw",
                    "rt_r4_deinterleave_hw",
                    "rt_r4_interleave_hw",
                    "rt_r4_macc_u8_hw",
                    "rt_r4_resample_h_hw",
                    "rt_r4_resample_v16_hw",
                    "rt_b_crc32_ieee_str",
                    "rt_b_crc32_ieee_u8_vec",
                    "rt_b_adler32_update",
                    "rt_b_adler32_combine",
                    "rt_ext_bytes_len",
                    "rt_ext_bytes_u8_at",
                    "rt_ext_bytes_u16_at",
                    "rt_ext_bytes_u32_at",
                    "rt_ext_bytes_eq",
                    "rt_ext_bytes_eq_str_at",
                    "rt_ext_bytes_cmp_str_range",
                    "rt_ext_bytes_crc32c"
                )
            )
        )
    )

# Runtime labels of the word builtins, their integer and float appends, the float loads, f64-vec-make, vec-make and
# AES-ECB, all of fixed arity two (backend ABI descriptors).
def xa_word_rt_arity2_p(rtn):
    return al_or(
        xa_word_rt_fix_p(rtn),
        lambda: (
            True
            if (xa_word_push_rt_width(rtn) > 0)
            else (
                True
                if (xa_word_pushf_rt_width(rtn) > 0)
                else al_or(
                    xa_word_rt_f64_p(rtn),
                    lambda: al_or(
                        xa_str_in(
                            rtn,
                            "rt_b_f64_vec_make",
                            "rt_b_vec_make",
                            "rt_b_bytes_aes128_ecb_block",
                            "rt_b_bytes_hmac_sha1",
                            "rt_b_bytes_hmac_sha256_mac",
                            "rt_b_secret_slot_aes128_ecb",
                            "rt_b_secret_slot_ct_eq",
                            "rt_b_secret_slot_concat",
                            "rt_ext_bytes_u8_at",
                            "rt_ext_bytes_u16_at",
                            "rt_ext_bytes_u32_at",
                            "rt_ext_bytes_i64_at",
                            "rt_ext_bytes_u64_at",
                            "rt_ext_bytes_eq"
                        ),
                        lambda: (
                            al_equal(rtn, "rt_keccak4x_hw") or
                            (al_equal(rtn, "rt_keccak1x_hw") or al_equal(rtn, "rt_keccak1x_avx512"))
                        )
                    )
                )
            )
        )
    )

# Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps, the IEEE-754 bit
# casts, the 64-bit bitops, the inline FBIP ownership probes (AArch64 calls them; x86-64 expands `rt_w1d_in_nursery`
# and `rt_w1d_vec_writable` inline), the AEAD hardware leaf entrypoints, the SHA-2 builtins and the SHA-512 HW probe.
def xa_word_rt_arity1_p(rtn):
    return al_or(
        xa_word_rt_bits_p(rtn),
        lambda: al_or(
            xa_word_rt_bitop_p(rtn),
            lambda: (
                True
                if al_equal(rtn, "rt_b_i64_bit_raw")
                else xa_str_in(
                    rtn,
                    "rt_b_bytes_ascii_upcase",
                    "rt_b_bytes_ascii_downcase",
                    "rt_b_list_to_vec",
                    "rt_w1d_strbuf_writable",
                    "rt_w1d_vec_writable",
                    "rt_w1d_in_nursery",
                    "rt_aead_hw_probe",
                    "rt_aead_aes128_ecb_hw",
                    "rt_aead_aes128_gcm_hw",
                    "rt_aead_aes256_gcm_hw",
                    "rt_aead_chacha20_avx2",
                    "rt_aead_chacha20_avx512",
                    "rt_aead_aes256_gcm_siv_hw",
                    "rt_b_bytes_keccak_f1600",
                    "rt_b_bytes_sha512",
                    "rt_b_bytes_sha384",
                    "rt_b_bytes_sha1",
                    "rt_b_bytes_hmac_sha256_init",
                    "rt_sha512_hw_probe",
                    "rt_b_bytes_keccak_f1600_4x",
                    "rt_pqc_hw_probe",
                    "rt_media_hw_probe",
                    "rt_ext_bytes_from_str",
                    "rt_ext_bytes_len",
                    "rt_ffi_ext_bytes_wrap",
                    "rt_b_secret_slot_from_bytes",
                    "rt_b_secret_slot_random",
                    "rt_b_secret_slot_len",
                    "rt_b_secret_slot_live_p",
                    "rt_b_secret_slot_wipe"
                )
            )
        )
    )

# The `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` runtime labels: the copying `rt_b_` forms and the in-place `rt_fbip_`
# forms, each returning an i64-vec or raising.
def xa_word_ntt_rt_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_i64_vec_ntt",
        "rt_fbip_i64_vec_ntt",
        "rt_b_i64_vec_pqmul",
        "rt_fbip_i64_vec_pqmul",
        "rt_b_i64_vec_ecc",
        "rt_fbip_i64_vec_ecc"
    )

# Runtime labels taking exactly three arguments for the backend ABI descriptors: Keccak absorb, BLAKE2b, modexp,
# SecretSlot HMAC/IV12, Adler-32 combine, the IEEE CRC-32 HW leaf, and u8-vec LE word stores.
def xa_word_rt_arity3_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_bytes_keccak_absorb",
        "rt_b_bytes_blake2b",
        "rt_b_bytes_modexp_ct",
        "rt_b_adler32_combine",
        "rt_crc32_ieee_hw",
        "rt_b_secret_slot_hmac_into",
        "rt_b_secret_slot_hkdf_iv12",
        "rt_b_secret_slot_slice",
        "rt_b_u8_vec_set_u16",
        "rt_fbip_u8_vec_set_u16",
        "rt_b_u8_vec_set_u32",
        "rt_fbip_u8_vec_set_u32",
        "rt_b_u8_vec_set_u56",
        "rt_fbip_u8_vec_set_u56",
        "rt_ext_bytes_slice",
        "rt_ext_bytes_to_str",
        "rt_ext_bytes_eq_str_at"
    )

# Runtime labels taking exactly five arguments for the backend ABI descriptors: parameterized BLAKE2b, SecretSlot AEAD,
# u8-vec-copy, and R4 5-arg hardware leaves.
def xa_word_rt_arity5_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_bytes_blake2b_param",
        "rt_b_secret_slot_aead_seal",
        "rt_b_secret_slot_aead_open",
        "rt_b_u8_vec_copy",
        "rt_fbip_u8_vec_copy",
        "rt_b_u8_vec_eq_range",
        "rt_keccak1x_absorb_avx512",
        "rt_r4_swizzle4_hw",
        "rt_r4_macc_u8_hw"
    )

# Runtime labels taking exactly six arguments for the backend ABI descriptors: R4 6-arg builtins and HW leaves.
def xa_word_rt_arity6_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_u8_vec_lut256",
        "rt_fbip_u8_vec_lut256",
        "rt_b_u8_vec_swizzle4",
        "rt_fbip_u8_vec_swizzle4",
        "rt_r4_byte_op_hw",
        "rt_r4_deinterleave_hw",
        "rt_r4_interleave_hw",
        "rt_r4_resample_h_hw",
        "rt_r4_resample_v16_hw"
    )

# Runtime labels taking exactly seven arguments for the backend ABI descriptors: R4 deinterleave/interleave.
def xa_word_rt_arity7_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_u8_vec_deinterleave",
        "rt_fbip_u8_vec_deinterleave",
        "rt_b_u8_vec_interleave",
        "rt_fbip_u8_vec_interleave",
        "rt_b_i32_vec_argon2_fill_block",
        "rt_fbip_i32_vec_argon2_fill_block"
    )

# Runtime labels taking exactly eight arguments for the backend ABI descriptors: R4 8-arg builtins.
def xa_word_rt_arity8_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_u8_vec_byte_op",
        "rt_fbip_u8_vec_byte_op",
        "rt_b_u8_vec_macc_u8",
        "rt_fbip_u8_vec_macc_u8",
        "rt_b_u8_vec_resample_h",
        "rt_fbip_u8_vec_resample_h",
        "rt_b_u8_vec_resample_v16",
        "rt_fbip_u8_vec_resample_v16"
    )

# Runtime labels taking exactly four arguments for the backend ABI descriptors: the range hashes, AEAD seal/open, the
# Keccak sponge, the NTT, the SHA-512 hardware compressor, IEEE CRC-32 / Adler-32 checksums, and u8-vec-fill.
def xa_word_rt_arity4_p(rtn):
    return xa_str_in(
        rtn,
        "rt_b_bytes_xxh32",
        "rt_b_bytes_xxh64",
        "rt_b_bytes_xxh64_low",
        "rt_b_bytes_aes128_gcm_seal",
        "rt_b_bytes_aes128_gcm_open",
        "rt_b_bytes_aes256_gcm_seal",
        "rt_b_bytes_aes256_gcm_open",
        "rt_b_bytes_aes128_gcm_seal_iv",
        "rt_b_bytes_aes128_gcm_open_iv",
        "rt_b_bytes_aes256_gcm_seal_iv",
        "rt_b_bytes_aes256_gcm_open_iv",
        "rt_b_bytes_chacha20_poly1305_seal",
        "rt_b_bytes_chacha20_poly1305_open",
        "rt_b_bytes_aes256_gcm_siv_seal",
        "rt_b_bytes_aes256_gcm_siv_open",
        "rt_ext_bytes_crc32c",
        "rt_ext_bytes_cmp_str_range",
        "rt_b_secret_slot_hkdf_expand",
        "rt_b_bytes_keccak_sponge",
        "rt_b_i64_vec_ntt",
        "rt_fbip_i64_vec_ntt",
        "rt_sha512_blocks_hw",
        "rt_sha512_blocks_avx512",
        "rt_argon2_fill_block_avx512",
        "rt_argon2_fill_block_avx2",
        "rt_b_bytes_keccak_xof4x",
        "rt_ntt_avx2",
        "rt_b_i64_vec_pqmul",
        "rt_fbip_i64_vec_pqmul",
        "rt_b_i64_vec_ecc",
        "rt_fbip_i64_vec_ecc",
        "rt_b_crc32_ieee_str",
        "rt_b_crc32_ieee_u8_vec",
        "rt_b_adler32_update",
        "rt_adler32_hw",
        "rt_b_u8_vec_fill",
        "rt_fbip_u8_vec_fill"
    )

# True when both backend kits give runtime label `rtn` the fixed arity `n`.
def xa_word_abi_arity_ok_p(rtn, n):
    return (
        al_bool(al_num_eq(xa_be_x64_rt_fixed_arity_1(rtn), n)) and
        al_bool(al_num_eq(xa_be_a64_rt_fixed_arity_1(rtn), n))
    )

# Backend ABI regression check run by xa-be-x64-selftest: both kits give the range hashes arity 4, the float
# appends arity 2 and the IEEE-754 bit casts arity 1; raises on any mismatch.
def xa_word_abi_selftest():
    if (al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh32", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64_low", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_strbuf_push_f64", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_strbuf_push_f32", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_f64_to_bits", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bits_to_f64", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_popcnt", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_ctz", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_clz", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_bit_raw", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b_param", 5)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_sha1", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha1", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_init", 1)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_mac", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_modexp_ct", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_str", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_u8_vec", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_adler32_update", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_adler32_combine", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u16_at", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u32_at", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u56_at", 2)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u16", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u16", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u32", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u32", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u56", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u56", 3)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_copy", 5)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_copy", 5)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_fill", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_fill", 4)) and
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_eq_range", 5))):
        return True
    else:
        raise RuntimeError("x64 selftest: word builtin runtime arity regression (range hashes 4, float appends 2, bit casts 1)")

# Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
def xa_word_push_rt_width(rtn):
    if al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16")):
        return 2
    elif al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32")):
        return 4
    elif al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56")):
        return 7
    elif al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64")):
        return 8
    else:
        return 0

# Byte width of a float append routine (`rt_b_` or `rt_fbip_strbuf_push_f64` / `_f32`), or 0 for any other label.
def xa_word_pushf_rt_width(rtn):
    if al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_f64", "rt_fbip_strbuf_push_f64")):
        return 8
    elif al_truthy(xa_str_in(rtn, "rt_b_strbuf_push_f32", "rt_fbip_strbuf_push_f32")):
        return 4
    else:
        return 0

# Byte width of an inline u8-vec little-endian word load (`rt_b_u8_vec_u{16,32,56}_at`), or 0.
def xa_word_u8load_width(rtn):
    if al_equal(rtn, "rt_b_u8_vec_u16_at"):
        return 2
    elif al_equal(rtn, "rt_b_u8_vec_u32_at"):
        return 4
    elif al_equal(rtn, "rt_b_u8_vec_u56_at"):
        return 7
    else:
        return 0

# Byte width of an affine inline u8-vec little-endian word store (`rt_fbip_u8_vec_set_u{16,32,56}`), or 0.
def xa_word_u8set_width(rtn):
    if al_equal(rtn, "rt_fbip_u8_vec_set_u16"):
        return 2
    elif al_equal(rtn, "rt_fbip_u8_vec_set_u32"):
        return 4
    elif al_equal(rtn, "rt_fbip_u8_vec_set_u56"):
        return 7
    else:
        return 0

# Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. The 64-bit
# loads (`i64s` signed, `u64` unsigned) return a BigInt for a word outside the fixnum range.
def xa_word_load_rt_kind(rtn):
    if al_equal(rtn, "rt_b_bytes_u32_at"):
        return "i32"
    elif al_equal(rtn, "rt_b_bytes_u16_at"):
        return "i16"
    elif al_equal(rtn, "rt_b_bytes_u56_at"):
        return "u56"
    elif al_equal(rtn, "rt_b_bytes_u16be_at"):
        return "be16"
    elif al_equal(rtn, "rt_b_bytes_u32be_at"):
        return "be32"
    elif al_equal(rtn, "rt_b_bytes_i64_at"):
        return "i64s"
    elif al_equal(rtn, "rt_b_bytes_u64_at"):
        return "u64"
    else:
        return None

# Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
# a u8-vec LE word load, an affine integer or float append (`rt_fbip_strbuf_push_uN`, `_f64`, `_f32`) and `fxmulhi`,
# each with two tagged `val` arguments.
def xa_air_h2l_word_p(cname, args, orig_args, ak1, kmap, valtbl, dst):
    return (
        (
            (
                (xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "string") if (not (xa_word_load_rt_kind(cname) is None)) else ((al_bool((not (dst is None))) and al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))) if (xa_word_u8load_width(cname) > 0) else (al_bool((not (dst is None))) if al_equal(cname, "rt_b_fxmulhi") else ((
                    (al_bool((not (dst is None))) and al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")))
                    if al_truthy(string_eq_at(cname, 0, "rt_fbip_"))
                    else None
                ) if (xa_word_push_rt_width(cname) > 0) else (xa_air_h2l_word_pushf_p(cname, args, valtbl, dst) if (xa_word_pushf_rt_width(cname) > 0) else None)))))
                if al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")
                else None
            )
            if al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")
            else None
        )
        if al_num_eq(xa_list_len(args), 3)
        else None
    )

# Selects the affine float appends lowered inline (`rt_fbip_strbuf_push_f64` / `_f32` on a named builder, with two
# tagged arguments and a destination). The H-to-L box-elision scan applies the same test, since such a site reads
# its value from `f64-unbox-map` when the producer's box was elided.
def xa_air_h2l_word_pushf_p(cname, args, valtbl, dst):
    return (
        (
            al_bool((xa_word_pushf_rt_width(cname) > 0)) and
            (
                al_bool(al_num_eq(xa_list_len(args), 3)) and
                (
                    al_bool((not (dst is None))) and
                    (
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
                        (
                            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
                            al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")
                        )
                    )
                )
            )
        )
        if al_truthy(string_eq_at(cname, 0, "rt_fbip_"))
        else None
    )

# Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
def xa_air_h2l_word_emit(cname, args, orig_args, ak1, ak2, kmap, valtbl, blocks, dst, st):
    a1 = nth(1, args)
    a2 = nth(2, args)
    c2 = xa_air_h2l_const_fixnum(a2, valtbl, blocks)
    kf2 = (
        True
        if al_equal(ak2, "fix")
        else al_or(
            xa_air_h2l_op_is_kind_p(a2, kmap, "fix"),
            lambda: xa_air_h2l_op_known_fix_p(a2, valtbl, blocks)
        )
    )
    lk = xa_word_load_rt_kind(cname)
    u8w = xa_word_u8load_width(cname)
    if (not (lk is None)):
        ck = xa_air_h2l_const_nonneg_idx(a2, None, c2, 268435450)
        return xa_air_h2l_emit_str_word(a1, a2, None, True, kf2, ck, lk, cname, dst, st)
    elif (u8w > 0):
        ck = xa_air_h2l_const_nonneg_idx(a2, None, c2, 268435450)
        kv = xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "u8-vec")
        return xa_air_h2l_word_emit_u8load(a1, a2, kv, kf2, ck, u8w, cname, dst, st)
    elif al_equal(cname, "rt_b_fxmulhi"):
        c1 = xa_air_h2l_const_fixnum(a1, valtbl, blocks)
        return xa_air_h2l_word_emit_mulhi(a1, a2, (
            True
            if (not (c1 is None))
            else xa_air_h2l_arg_fix_p(1, ak1, orig_args, args, kmap, valtbl, blocks)
        ), (True if (not (c2 is None)) else kf2), c1, c2, dst, st)
    elif (xa_word_pushf_rt_width(cname) > 0):
        return xa_air_h2l_word_emit_push(args, xa_word_pushf_rt_width(cname), xa_air_h2l_arg_kind_p(2, ak2, orig_args, args, kmap, "f64"), True, xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "strbuf"), dst, st)
    else:
        return xa_air_h2l_word_emit_push(args, xa_word_push_rt_width(cname), kf2, None, xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "strbuf"), dst, st)

# `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
# three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
# equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
def xa_air_h2l_word_emit_mulhi(a_op, b_op, a_fix, b_fix, a_const, b_const, dst, st):
    gr = xa_air_h2l_guard_fx2(a_op, b_op, a_fix, b_fix, a_const, b_const, st)
    hr = xa_air_h2l_emit_fresh("i64", "l.mulh", [nth(0, gr), nth(1, gr)], nth(2, gr))
    sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(hr)], [sym("imm-i"), 1]], tail(hr))
    mr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(sr)], [sym("imm-i"), -8]], tail(sr))
    return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(mr)]], [["tag0", True]], tail(mr))

# Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
def xa_air_h2l_word_guard(cmp, args, fail, src, st):
    test = xa_air_h2l_emit_fresh("b1", cmp, args, st)
    next = xa_air_h2l_fresh_blk(tail(test))
    __th_1 = tail(next)
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(test), head(next), None, fail, None, src), __th_1)
    return xa_air_h2l_open_blk(head(next), None, None, __th_2)

# In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
# packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
# arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
# `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
# the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
# branches to `fail`.
def xa_air_h2l_word_owner_guard(v_op, fail, src, st):
    vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [v_op], st)
    obj = xa_air_h2l_emit_fresh("i64", "l.sub", [[sym("var"), head(vw)], [sym("imm-i"), 5]], tail(vw))
    own = xa_air_h2l_emit_fresh(
        "i64",
        "call.rt",
        [[sym("imm-sym"), "rt_w1d_vec_writable"], [sym("var"), head(obj)]],
        tail(obj)
    )
    return xa_air_h2l_word_guard("l.ne", [[sym("var"), head(own)], [sym("imm-i"), 0]], fail, src, tail(own))

# Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
# one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
def xa_air_h2l_word_push_store(sb_op, n_op, raw_op, k, st):
    sty = ("i16" if al_num_eq(k, 2) else ("i32" if al_num_eq(k, 4) else "i64"))
    vr = (
        cons(raw_op, st)
        if al_equal(sty, "i64")
        else (
            lambda tr:
                cons([sym("var"), head(tr)], tail(tr))
        )(xa_air_h2l_emit_fresh(sty, "l.trunc", [[sym("imm-type"), sty], raw_op], st))
    )
    return xa_air_h2l_emit_facts(
        None,
        "l.storex",
        [[sym("imm-type"), sty], sb_op, n_op, [sym("imm-i"), 1], [sym("imm-i"), 19], head(vr)],
        None,
        None,
        tail(vr)
    )

# Inline an affine strbuf integer or float append into a writable builder with room for the store
# (xa-air-h2l-word-owner-guard: the nursery or current arena, or old space outside arenas, so large builders stay
# inline): length and capacity loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short
# builder and a value outside the inline case (a non-fixnum for the integer appends, BigInts included; anything but
# an f64 for the float appends, integers included) branch to the cold `rt_fbip_strbuf_push_*` routine, which owns
# those cases. `kf` proves the value a fixnum (integer) or an f64 (`float`), and `ksb` the builder (its tag and
# subtag guards are skipped). The value check comes first, so the sandbox check heads the checks the writable-flag
# pass (xa-air-opt-pwf-fn) elides.
def xa_air_h2l_word_emit_push(args, k, kf, float_2, ksb, dst, st):
    sb_op = nth(1, args)
    x_op = nth(2, args)
    uv = (xa_air_h2l_lookup_unboxed_f64(x_op, st) if al_truthy(float_2) else None)
    src = xa_air_h2l_st_src(st)
    slow = xa_air_h2l_fresh_blk(st)
    fail = head(slow)
    join = xa_air_h2l_fresh_blk(tail(slow))
    xr = xa_air_h2l_word_push_val(x_op, float_2, kf, fail, src, tail(join))
    sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
        tail(xr)
    )
    s0 = xa_air_h2l_word_guard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2]], fail, src, tail(sbm))
    s1 = (s0 if al_truthy(ksb) else xa_air_h2l_emit_subtag_guard(sb_op, 208, fail, src, s0))
    s3 = xa_air_h2l_word_owner_guard(sb_op, fail, src, s1)
    nr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], sb_op, [sym("imm-i"), 3]], s3)
    capr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        [[sym("imm-type"), "i64"], sb_op, [sym("imm-i"), 11]],
        tail(nr)
    )
    endr = xa_air_h2l_emit_fresh(
        "i64",
        "l.add",
        [[sym("var"), head(nr)], [sym("imm-i"), (8 if al_num_eq(k, 7) else k)]],
        tail(capr)
    )
    s4 = xa_air_h2l_word_guard("l.ule", [[sym("var"), head(endr)], [sym("var"), head(capr)]], fail, src, tail(endr))
    rw = xa_air_h2l_word_push_raw(x_op, (k if al_truthy(float_2) else 0), head(xr), s4)
    s5 = xa_air_h2l_word_push_store(sb_op, [sym("var"), head(nr)], head(rw), k, tail(rw))
    n1 = xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), head(nr)], [sym("imm-i"), k]], s5)
    s6 = xa_air_h2l_emit_facts(
        None,
        "l.store",
        [[sym("imm-type"), "i64"], sb_op, [sym("imm-i"), 3], [sym("var"), head(n1)]],
        None,
        None,
        tail(n1)
    )
    s7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [xa_air_v_op_arg1(sb_op)], src), s6)
    s8 = xa_air_h2l_open_blk(fail, None, ["cold"], s7)
    ret = xa_air_h2l_word_push_cold(args, uv, s8)
    s9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [head(ret)], src), tail(ret))
    return xa_air_h2l_open_blk(head(join), [[dst, "val", None]], None, s9)

# Value check of an inline append, as `(f64-var . state)`: the fixnum tag guard of an integer append (skipped when
# `kf` proves it; no f64), or the unboxed f64 of a float append (the elided box's value, a proven f64's payload or a
# checked f64 box; anything else, an integer included, branches to `fail`).
def xa_air_h2l_word_push_val(x_op, float_2, kf, fail, src, st):
    if al_truthy(float_2):
        return xa_air_h2l_unbox_f64_chk(x_op, kf, fail, src, st)
    elif al_truthy(kf):
        return cons(None, st)
    else:
        return cons(None, xa_air_h2l_emit_fix_guard(x_op, fail, src, st))

# Raw little-endian word an inline append stores, as `(operand . state)`: the untagged fixnum `x-op` (`fk` 0), the
# bits of the f64 `fv` (`fk` 8), or the zero-extended bits of its single rounding (`fk` 4, like f32-vec-set).
def xa_air_h2l_word_push_raw(x_op, fk, fv, st):
    if al_num_eq(fk, 8):
        b = xa_air_h2l_emit_fresh("i64", "l.bitcast", [[sym("imm-type"), "i64"], [sym("var"), fv]], st)
        return cons([sym("var"), head(b)], tail(b))
    elif al_num_eq(fk, 4):
        c = xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", [[sym("var"), fv]], st)
        b = xa_air_h2l_emit_fresh(
            "i32",
            "l.bitcast",
            [[sym("imm-type"), "i32"], [sym("var"), head(c)]],
            tail(c)
        )
        z = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(b)]], tail(b))
        return cons([sym("var"), head(z)], tail(z))
    else:
        xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
        raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3]], tail(xw))
        return cons([sym("var"), head(raw)], tail(raw))

# Cold call of an inline append: the original runtime call, re-boxing an elided f64 operand from its unboxed value
# `uv` (nil when the operand is an ordinary tagged value).
def xa_air_h2l_word_push_cold(args, uv, st):
    if (uv is None):
        return xa_air_h2l_emit_fresh("val", "call.rt", args, st)
    else:
        bx = xa_air_h2l_box_f64_to(uv, None, None, None, st)
        return xa_air_h2l_emit_fresh(
            "val",
            "call.rt",
            [nth(0, args), nth(1, args), [sym("var"), head(bx)]],
            tail(bx)
        )

# Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
def xa_air_h2l_word_span(ty):
    if al_equal(ty, "i8"):
        return 1
    elif al_truthy(xa_str_in(ty, "i16", "be16")):
        return 2
    elif al_equal(ty, "u56"):
        return 7
    elif al_truthy(xa_str_in(ty, "i64s", "u64")):
        return 8
    else:
        return 4

# `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
# pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
# neither touches a byte past the string (both stay inside the length word at offset 0).
def xa_air_h2l_word_mem(ty):
    if al_equal(ty, "u56"):
        return cons("i64", 13)
    elif al_equal(ty, "be16"):
        return cons("i32", 12)
    elif al_equal(ty, "be32"):
        return cons("i32", 14)
    elif al_truthy(xa_str_in(ty, "i64s", "u64")):
        return cons("i64", 14)
    else:
        return cons(ty, 14)

# Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty` (the 64-bit kinds keep
# the whole word): `(var . state)`.
def xa_air_h2l_word_value(ty, mty, wv, st):
    if al_truthy(xa_str_in(ty, "i64s", "u64")):
        return cons(wv, st)
    elif al_equal(ty, "u56"):
        return xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), wv], [sym("imm-i"), 8]], st)
    elif al_truthy(xa_str_in(ty, "be16", "be32")):
        sw = xa_air_h2l_emit_fresh(mty, "l.bswap", [[sym("var"), wv]], st)
        zr = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(sw)]], tail(sw))
        if al_equal(ty, "be32"):
            return zr
        else:
            return xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(zr)], [sym("imm-i"), 65535]], tail(zr))
    else:
        return xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), wv]], st)

# Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
# positioned in the block where both passed; a failed check branches to `sblk`.
def xa_air_h2l_word_str_guards(s_op, idx_op, known_str, idx_known, sblk, src, st1):
    if (al_truthy(known_str) and al_truthy(idx_known)):
        return st1
    elif al_truthy(known_str):
        brl = xa_air_h2l_fresh_blk(st1)
        lblk = head(brl)
        wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], tail(brl))
        itr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir))
        ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr))
        s0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
        return xa_air_h2l_open_blk(lblk, None, None, s0)
    else:
        brl = xa_air_h2l_fresh_blk(st1)
        lblk = head(brl)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [s_op], tail(brl))
        tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        i2r = xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(tgr)], [sym("imm-i"), 2]], tail(tgr))
        s0 = (
            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), lblk, None, sblk, None, src), tail(i2r))
            if al_truthy(idx_known)
            else (
                lambda brix:
                    (
                        lambda ixblk:
                            (
                                lambda s0a:
                                    (
                                        lambda s0b:
                                            (
                                                lambda wir:
                                                    (
                                                        lambda itr:
                                                            (
                                                                lambda ifr:
                                                                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(ifr), lblk, None, sblk, None, src), tail(ifr))
                                                            )(xa_air_h2l_emit_fresh("b1", "l.eq", [[sym("var"), head(itr)], [sym("imm-i"), 0]], tail(itr)))
                                                    )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wir)], [sym("imm-i"), 7]], tail(wir)))
                                            )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], s0b))
                                    )(xa_air_h2l_open_blk(ixblk, None, None, s0a))
                            )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(i2r), ixblk, None, sblk, None, src), tail(brix)))
                    )(head(brix))
            )(xa_air_h2l_fresh_blk(tail(i2r)))
        )
        return xa_air_h2l_open_blk(lblk, None, None, s0)

# The 64-bit loads keep only fixnum-range words inline, `raw` being the loaded word and `sh` its tagged shift:
# `i64s` when shifting the tag back out restores the signed word, `u64` when the top four bits are clear. Any other
# word branches to `sblk`, whose runtime call boxes the exact BigInt. Every narrower kind fits and passes `st` on.
def xa_air_h2l_word_fix_check(ty, raw, sh, sblk, src, st):
    if al_equal(ty, "i64s"):
        back = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), sh], [sym("imm-i"), 3]], st)
        return xa_air_h2l_word_guard("l.eq", [[sym("var"), head(back)], [sym("var"), raw]], sblk, src, tail(back))
    elif al_equal(ty, "u64"):
        top = xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), raw], [sym("imm-i"), 60]], st)
        return xa_air_h2l_word_guard("l.eq", [[sym("var"), head(top)], [sym("imm-i"), 0]], sblk, src, tail(top))
    else:
        return st

# Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
# reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
# 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
def xa_air_h2l_emit_str_word(s_op, idx_op, is_i64_idx, known_str, known_fix_idx, const_k, ty, rtn, dst, st):
    src = xa_air_h2l_st_src(st)
    has_const_k = al_bool((not (const_k is None)))
    span = xa_air_h2l_word_span(ty)
    mem = xa_air_h2l_word_mem(ty)
    idx_known = (
        is_i64_idx
        if al_truthy(is_i64_idx)
        else (known_fix_idx if al_truthy(known_fix_idx) else has_const_k)
    )
    brg = xa_air_h2l_fresh_blk(st)
    brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(brg))
    st4 = xa_air_h2l_word_str_guards(s_op, idx_op, known_str, idx_known, head(brg), src, tail(brt))
    uir = xa_air_h2l_word_raw_idx(idx_op, is_i64_idx, const_k, st4)
    lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        [[sym("imm-type"), "i64"], s_op, [sym("imm-i"), 6]],
        tail(uir)
    )
    cr = xa_air_h2l_word_bounds_tr(head(uir), head(lr), span, (al_bool(al_num_eq(span, 1)) and al_bool((not al_truthy(has_const_k)))), head(brt), src, tail(lr))
    st5 = (
        lambda __th_1:
            (
                lambda __th_2:
                    xa_air_h2l_word_guard_trap((idx_known if al_truthy(known_str) else None), head(brg), s_op, idx_op, is_i64_idx, rtn, src, __th_2)
            )(xa_air_h2l_finish_local_trap_blk("bounds", head(brt), src, __th_1))
    )(tail(tail(cr)))
    st6 = xa_air_h2l_open_blk(
        head(cr),
        (None if (nth(1, cr) is None) else [[nth(1, cr), "i64", None]]),
        None,
        st5
    )
    ui_op = (head(uir) if (nth(1, cr) is None) else [sym("var"), nth(1, cr)])
    b8r = (
        xa_air_h2l_emit_fresh(
            head(mem),
            "l.load",
            [[sym("imm-type"), head(mem)], s_op, [sym("imm-i"), (tail(mem) + const_k)]],
            st6
        )
        if al_truthy(has_const_k)
        else xa_air_h2l_emit_fresh(
            head(mem),
            "l.loadx",
            [[sym("imm-type"), head(mem)], s_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), tail(mem)]],
            st6
        )
    )
    zr = xa_air_h2l_word_value(ty, head(mem), head(b8r), tail(b8r))
    shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3]], tail(zr))
    if al_truthy(xa_str_in(ty, "i64s", "u64")):
        return xa_air_h2l_word_emit_wide(ty, head(zr), head(shr), s_op, idx_op, is_i64_idx, rtn, dst, src, tail(shr))
    else:
        return xa_air_h2l_emit_dst(
            dst,
            "val",
            "l.fix.word",
            [[sym("var"), head(shr)]],
            [["tag0", True]],
            tail(shr)
        )

# Tags the 64-bit word `raw` (tagged shift `sh`) into `dst` when it fits a fixnum (xa-air-h2l-word-fix-check); any
# other word joins from a cold `rtn` call on the original operands, which returns the exact BigInt.
def xa_air_h2l_word_emit_wide(ty, raw, sh, s_op, idx_op, is_i64_idx, rtn, dst, src, st):
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    stf = xa_air_h2l_word_fix_check(ty, raw, sh, sblk, src, tail(brj))
    fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[sym("var"), sh]], [["tag0", True]], stf)
    st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
    st8 = xa_air_h2l_open_blk(sblk, None, ["cold"], st7)
    boxr = (xa_air_h2l_box_i64_idx(idx_op, st8) if al_truthy(is_i64_idx) else cons(idx_op, st8))
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), rtn], s_op, head(boxr)], tail(boxr))
    st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(svr)], src), tail(svr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st9)

# Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
# `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
def xa_air_h2l_word_bounds_tr(ui_op, n, span, rebase, tblk, src, st):
    brl = xa_air_h2l_fresh_blk(st)
    pr = (xa_air_h2l_fresh_val(tail(brl)) if al_truthy(rebase) else cons(None, tail(brl)))
    st1 = ((
        lambda ar:
            (
                lambda c2:
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c2), head(brl), [head(ar)], tblk, None, src), tail(c2))
            )(xa_air_h2l_emit_fresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), n]], tail(ar)))
    )(xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), n], ui_op], tail(pr))) if (al_truthy(rebase) and (not al_eq(xa_air_v_op_tag(ui_op), sym("var")))) else ((
        lambda c1:
            (
                lambda brn:
                    (
                        lambda s0:
                            (
                                lambda ar:
                                    (
                                        lambda c2:
                                            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c2), head(brl), [head(ar)], tblk, None, src), tail(c2))
                                    )(xa_air_h2l_emit_fresh("b1", "l.ult", [[sym("var"), head(ar)], [sym("var"), n]], tail(ar)))
                            )(xa_air_h2l_emit_fresh("i64", "l.add", [ui_op, [sym("var"), n]], s0))
                    )((
                            lambda __th_1:
                                (
                                    lambda __th_2:
                                        xa_air_h2l_open_blk(head(brn), None, ["cold"], __th_2)
                                )(xa_air_h2l_close_blk(
                                        xa_air_h2l_br_term(head(c1), head(brl), [xa_air_v_op_arg1(ui_op)], head(brn), None, src),
                                        __th_1
                                    ))
                        )(tail(brn)))
            )(xa_air_h2l_fresh_blk(tail(c1)))
    )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), n]], tail(pr))) if al_truthy(rebase) else (
        lambda c1:
            (
                lambda more:
                    (
                        lambda c2:
                            xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c2), head(brl), None, tblk, None, src), tail(c2))
                    )((
                            cons(head(c1), tail(more))
                            if al_num_eq(span, 1)
                            else (
                                lambda s0:
                                    (
                                        lambda last:
                                            xa_air_h2l_emit_fresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), n]], tail(last))
                                    )(xa_air_h2l_emit_fresh("i64", "l.add", [ui_op, [sym("imm-i"), al_wrap((span - 1))]], s0))
                            )((
                                    lambda __th_1:
                                        (
                                            lambda __th_2:
                                                xa_air_h2l_open_blk(head(more), None, None, __th_2)
                                        )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c1), head(more), None, tblk, None, src), __th_1))
                                )(tail(more)))
                        ))
            )(xa_air_h2l_fresh_blk(tail(c1)))
    )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), n]], tail(pr)))))
    return cons(head(brl), cons(head(pr), st1))

# Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
# i64 index boxed, saturating) raises the exact error.
def xa_air_h2l_word_guard_trap(skip, gblk, s_op, idx_op, is_i64_idx, rtn, src, st):
    if al_truthy(skip):
        return st
    else:
        st1 = xa_air_h2l_open_blk(gblk, None, ["cold"], st)
        boxr = (xa_air_h2l_box_i64_idx(idx_op, st1) if al_truthy(is_i64_idx) else cons(idx_op, st1))
        return xa_air_h2l_close_trap_call(rtn, s_op, head(boxr), src, tail(boxr))

# Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
# index, as `(operand . state)`.
def xa_air_h2l_word_raw_idx(idx_op, is_i64_idx, const_k, st):
    if (not (const_k is None)):
        return cons([sym("imm-i"), const_k], st)
    elif al_truthy(is_i64_idx):
        return cons(idx_op, st)
    else:
        wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx_op], st)
        sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wir)], [sym("imm-i"), 3]], tail(wir))
        return cons([sym("var"), head(sr)], tail(sr))

# Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
# then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
# opened in `fblk`, where both held; a failure branches to `sblk`.
def xa_air_h2l_word_bounds(s_op, ui_op, span, fblk, sblk, src, st):
    lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], s_op, [sym("imm-i"), 6]], st)
    bndr = (
        xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr))
        if al_num_eq(span, 1)
        else (
            lambda first:
                (
                    lambda more:
                        (
                            lambda sb:
                                (
                                    lambda last:
                                        xa_air_h2l_emit_fresh("b1", "l.ult", [[sym("var"), head(last)], [sym("var"), head(lr)]], tail(last))
                                )(xa_air_h2l_emit_fresh("i64", "l.add", [ui_op, [sym("imm-i"), al_wrap((span - 1))]], sb))
                        )((
                                lambda __th_1:
                                    (
                                        lambda __th_2:
                                            xa_air_h2l_open_blk(head(more), None, None, __th_2)
                                    )(xa_air_h2l_close_blk(xa_air_h2l_br_term(head(first), head(more), None, sblk, None, src), __th_1))
                            )(tail(more)))
                )(xa_air_h2l_fresh_blk(tail(first)))
        )(xa_air_h2l_emit_fresh("b1", "l.ult", [ui_op, [sym("var"), head(lr)]], tail(lr)))
    )
    __th_1 = tail(bndr)
    __th_2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(head(bndr), fblk, None, sblk, None, src), __th_1)
    return xa_air_h2l_open_blk(fblk, None, None, __th_2)

# Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
# the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
def xa_air_h2l_word_f64_p(cname, args, valtbl):
    return (
        (
            al_bool(al_num_eq(xa_list_len(args), 3)) and
            (
                al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val") and
                al_equal(xa_air_v_op_type(nth(2, args), valtbl), "val")
            )
        )
        if al_truthy(xa_word_rt_f64_p(cname))
        else None
    )

# Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
# an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
def xa_air_h2l_word_f64_load(cname, s_op, ui_op, ck, st):
    mty = ("f64" if al_equal(cname, "rt_b_bytes_f64_at") else ("f32" if al_equal(cname, "rt_b_bytes_f32_at") else "i64"))
    lr = (
        xa_air_h2l_emit_fresh(
            mty,
            "l.loadx",
            [[sym("imm-type"), mty], s_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 14]],
            st
        )
        if (ck is None)
        else xa_air_h2l_emit_fresh(mty, "l.load", [[sym("imm-type"), mty], s_op, [sym("imm-i"), (14 + ck)]], st)
    )
    if al_equal(mty, "f64"):
        return lr
    elif al_equal(mty, "f32"):
        return xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[sym("var"), head(lr)]], tail(lr))
    else:
        sw = xa_air_h2l_emit_fresh("i64", "l.bswap", [[sym("var"), head(lr)]], tail(lr))
        return xa_air_h2l_emit_fresh(
            "f64",
            "l.bitcast",
            [[sym("imm-type"), "f64"], [sym("var"), head(sw)]],
            tail(sw)
        )

# Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
# bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
# calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
def xa_air_h2l_word_emit_f64(cname, args, orig_args, ak1, ak2, kmap, valtbl, blocks, dst, facts, attrs, st):
    s_op = nth(1, args)
    idx_op = nth(2, args)
    ck = xa_air_h2l_const_nonneg_idx(
        idx_op,
        None,
        xa_air_h2l_const_fixnum(idx_op, valtbl, blocks),
        268435450
    )
    kf = (
        True
        if (not (ck is None))
        else (
            True
            if al_equal(ak2, "fix")
            else al_or(
                xa_air_h2l_op_is_kind_p(idx_op, kmap, "fix"),
                lambda: xa_air_h2l_op_known_fix_p(idx_op, valtbl, blocks)
            )
        )
    )
    src = xa_air_h2l_st_src(st)
    brf = xa_air_h2l_fresh_blk(st)
    brs = xa_air_h2l_fresh_blk(tail(brf))
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    st4 = xa_air_h2l_word_str_guards(s_op, idx_op, xa_air_h2l_arg_kind_p(1, ak1, orig_args, args, kmap, "string"), kf, sblk, src, tail(brj))
    uir = xa_air_h2l_word_raw_idx(idx_op, None, ck, st4)
    st6 = xa_air_h2l_word_bounds(s_op, head(uir), (4 if al_equal(cname, "rt_b_bytes_f32_at") else 8), head(brf), sblk, src, tail(uir))
    fr = xa_air_h2l_word_f64_load(cname, s_op, head(uir), ck, st6)
    st7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fr)], src), tail(fr))
    st8 = xa_air_h2l_open_blk(sblk, None, ["cold"], st7)
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), cname], s_op, idx_op], st8)
    uvr = xa_air_h2l_emit_fresh(
        "f64",
        "call.rt",
        [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
        tail(svr)
    )
    st9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(uvr)], src), tail(uvr))
    fvr = xa_air_h2l_fresh_val(st9)
    st10 = xa_air_h2l_open_blk(jblk, [[head(fvr), "f64", None]], None, tail(fvr))
    return tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st10))

# Selects the `rt_b_f64_to_bits` sites lowered inline (one tagged argument and a destination). The H-to-L
# box-elision scan applies the same test, since such a site reads its operand from `f64-unbox-map` when the
# producer's box was elided.
def xa_air_h2l_word_f2b_p(cname, args, valtbl, dst):
    return (
        al_equal(cname, "rt_b_f64_to_bits") and
        (
            al_bool(al_num_eq(xa_list_len(args), 2)) and
            (al_bool((not (dst is None))) and al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val"))
        )
    )

# Lowers `(f64->bits x)` inline: the unboxed f64 (an elided box's value, a proven f64's payload or a checked box),
# its raw bits by `l.bitcast`, tagged in place when the top four bits are clear. Anything but an f64 (the runtime
# raises) and a pattern from 2^60 up (the runtime returns the exact BigInt) join from a cold `rt_b_f64_to_bits`
# call, which re-boxes an elided operand.
def xa_air_h2l_word_emit_f2b(x_op, kf, dst, st):
    uv = xa_air_h2l_lookup_unboxed_f64(x_op, st)
    src = xa_air_h2l_st_src(st)
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brj = xa_air_h2l_fresh_blk(tail(brs))
    jblk = head(brj)
    fr = xa_air_h2l_unbox_f64_chk(x_op, kf, sblk, src, tail(brj))
    br = xa_air_h2l_emit_fresh(
        "i64",
        "l.bitcast",
        [[sym("imm-type"), "i64"], [sym("var"), head(fr)]],
        tail(fr)
    )
    st1 = xa_air_h2l_word_fix_check("u64", head(br), None, sblk, src, tail(br))
    shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(br)], [sym("imm-i"), 3]], st1)
    fwr = xa_air_h2l_emit_fresh_attrs(
        "val",
        "l.fix.word",
        [[sym("var"), head(shr)]],
        [["tag0", True]],
        tail(shr)
    )
    st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
    st3 = xa_air_h2l_open_blk(sblk, None, ["cold"], st2)
    ar = (
        cons(x_op, st3)
        if (uv is None)
        else (
            lambda bx:
                cons([sym("var"), head(bx)], tail(bx))
        )(xa_air_h2l_box_f64_to(uv, None, None, None, st3))
    )
    cr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_f64_to_bits"], head(ar)], tail(ar))
    st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(cr)], src), tail(cr))
    return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st4)

# Selects the `rt_b_bits_to_f64` sites lowered inline (one tagged argument). The H-to-L box-elision scan uses the
# same test, since every such site joins an unboxed f64 under its (elidable) box.
def xa_air_h2l_word_b2f_p(cname, args, valtbl):
    return (
        al_equal(cname, "rt_b_bits_to_f64") and
        (
            al_bool(al_num_eq(xa_list_len(args), 2)) and
            al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val")
        )
    )

# The BigInt half of the inline `bits->f64`, from its own block: a two-limb BigInt with a non-negative sign (the
# canonical form of every pattern from 2^60 up) is the pattern itself, one 64-bit load of its limbs; any other value
# branches to `sblk`. Returns `(f64-var . state)`.
def xa_air_h2l_word_b2f_big(x_op, w, sblk, src, st):
    tg = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), w], [sym("imm-i"), 7]], st)
    st1 = xa_air_h2l_word_guard("l.eq", [[sym("var"), head(tg)], [sym("imm-i"), 6]], sblk, src, tail(tg))
    nl = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 10]], st1)
    st2 = xa_air_h2l_word_guard("l.eq", [[sym("var"), head(nl)], [sym("imm-i"), 2]], sblk, src, tail(nl))
    sg = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 2]], st2)
    sh = xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), head(sg)], [sym("imm-i"), 63]], tail(sg))
    st3 = xa_air_h2l_word_guard("l.eq", [[sym("var"), head(sh)], [sym("imm-i"), 0]], sblk, src, tail(sh))
    lr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], x_op, [sym("imm-i"), 18]], st3)
    return xa_air_h2l_emit_fresh(
        "f64",
        "l.bitcast",
        [[sym("imm-type"), "f64"], [sym("var"), head(lr)]],
        tail(lr)
    )

# Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
# proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
# to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
# the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
def xa_air_h2l_word_emit_b2f(x_op, kf, dst, facts, attrs, st):
    src = xa_air_h2l_st_src(st)
    brs = xa_air_h2l_fresh_blk(st)
    sblk = head(brs)
    brb = (cons(sblk, tail(brs)) if al_truthy(kf) else xa_air_h2l_fresh_blk(tail(brs)))
    bblk = head(brb)
    brj = xa_air_h2l_fresh_blk(tail(brb))
    jblk = head(brj)
    wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], tail(brj))
    sg = xa_air_h2l_emit_fresh("i64", "l.shr", [[sym("var"), head(wr)], [sym("imm-i"), 63]], tail(wr))
    tr = (
        cons(head(sg), tail(sg))
        if al_truthy(kf)
        else (
            lambda tg:
                xa_air_h2l_emit_fresh("i64", "l.or", [[sym("var"), head(tg)], [sym("var"), head(sg)]], tail(tg))
        )(xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(sg)))
    )
    st1 = xa_air_h2l_word_guard("l.eq", [[sym("var"), head(tr)], [sym("imm-i"), 0]], bblk, src, tail(tr))
    rr = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3]], st1)
    fr = xa_air_h2l_emit_fresh(
        "f64",
        "l.bitcast",
        [[sym("imm-type"), "f64"], [sym("var"), head(rr)]],
        tail(rr)
    )
    st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fr)], src), tail(fr))
    st3 = (
        st2
        if al_truthy(kf)
        else (
            lambda gr:
                xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(gr)], src), tail(gr))
        )(xa_air_h2l_word_b2f_big(x_op, head(wr), sblk, src, xa_air_h2l_open_blk(bblk, None, None, st2)))
    )
    st4 = xa_air_h2l_open_blk(sblk, None, ["cold"], st3)
    svr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), "rt_b_bits_to_f64"], x_op], st4)
    uvr = xa_air_h2l_emit_fresh(
        "f64",
        "call.rt",
        [[sym("imm-sym"), "rt_f64_unbox"], [sym("var"), head(svr)]],
        tail(svr)
    )
    st5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(uvr)], src), tail(uvr))
    fvr = xa_air_h2l_fresh_val(st5)
    st6 = xa_air_h2l_open_blk(jblk, [[head(fvr), "f64", None]], None, tail(fvr))
    return tail(xa_air_h2l_box_f64_to(head(fvr), dst, facts, attrs, st6))

# Selects the `rt_b_i64_{popcnt,ctz,clz}` sites lowered inline (one tagged argument and a destination).
def xa_air_h2l_word_bitop_p(cname, args, valtbl, dst):
    return (
        (
            al_bool(al_num_eq(xa_list_len(args), 2)) and
            (al_bool((not (dst is None))) and al_equal(xa_air_v_op_type(nth(1, args), valtbl), "val"))
        )
        if al_truthy(xa_word_rt_bitop_p(cname))
        else None
    )

# Lowers `(i64-popcnt x)` / `(i64-ctz x)` / `(i64-clz x)` inline to native `l.popcnt`/`l.ctz`/`l.clz`.
# Proven fixnums emit zero branches and zero calls; unproven values guard tag 0 and delegate BigInt/errors cold.
def xa_air_h2l_word_emit_bitop(cname, x_op, kf, dst, st):
    lop = xa_word_bitop_lop(cname)
    if al_truthy(kf):
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], st)
        ur = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3]], tail(wr))
        br = xa_air_h2l_emit_fresh("i64", lop, [[sym("var"), head(ur)]], tail(ur))
        sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(br)], [sym("imm-i"), 3]], tail(br))
        return xa_air_h2l_emit_dst(dst, "val", "l.fix.word", [[sym("var"), head(sr)]], [["tag0", True]], tail(sr))
    else:
        src = xa_air_h2l_st_src(st)
        brs = xa_air_h2l_fresh_blk(st)
        sblk = head(brs)
        brj = xa_air_h2l_fresh_blk(tail(brs))
        jblk = head(brj)
        wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x_op], tail(brj))
        tg = xa_air_h2l_emit_fresh("i64", "l.and", [[sym("var"), head(wr)], [sym("imm-i"), 7]], tail(wr))
        st1 = xa_air_h2l_word_guard("l.eq", [[sym("var"), head(tg)], [sym("imm-i"), 0]], sblk, src, tail(tg))
        ur = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(wr)], [sym("imm-i"), 3]], st1)
        br = xa_air_h2l_emit_fresh("i64", lop, [[sym("var"), head(ur)]], tail(ur))
        sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(br)], [sym("imm-i"), 3]], tail(br))
        fwr = xa_air_h2l_emit_fresh_attrs(
            "val",
            "l.fix.word",
            [[sym("var"), head(sr)]],
            [["tag0", True]],
            tail(sr)
        )
        st2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(fwr)], src), tail(fwr))
        st3 = xa_air_h2l_open_blk(sblk, None, ["cold"], st2)
        cr = xa_air_h2l_emit_fresh("val", "call.rt", [[sym("imm-sym"), cname], x_op], st3)
        st4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(jblk, [head(cr)], src), tail(cr))
        return xa_air_h2l_open_blk(jblk, [[dst, "val", None]], None, st4)

# Emit exact little-endian load of `width` (2, 4, or 7) bytes from u8-vec `v-op` at raw index `ui-op` or constant
# `const-k`; width 7 composes i32 + i16 + i8 so byte `off + 7` is never read. Returns `(i64-var . state)`.
def xa_air_h2l_word_u8load_raw(v_op, ui_op, const_k, width, st):
    has_ck = al_bool((not (const_k is None)))
    if al_num_eq(width, 2):
        lr = (
            xa_air_h2l_emit_fresh(
                "i16",
                "l.load",
                [[sym("imm-type"), "i16"], v_op, [sym("imm-i"), (11 + const_k)]],
                st
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_fresh(
                "i16",
                "l.loadx",
                [[sym("imm-type"), "i16"], v_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 11]],
                st
            )
        )
        return xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(lr)]], tail(lr))
    elif al_num_eq(width, 4):
        lr = (
            xa_air_h2l_emit_fresh(
                "i32",
                "l.load",
                [[sym("imm-type"), "i32"], v_op, [sym("imm-i"), (11 + const_k)]],
                st
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_fresh(
                "i32",
                "l.loadx",
                [[sym("imm-type"), "i32"], v_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 11]],
                st
            )
        )
        return xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(lr)]], tail(lr))
    else:
        l0 = (
            xa_air_h2l_emit_fresh(
                "i32",
                "l.load",
                [[sym("imm-type"), "i32"], v_op, [sym("imm-i"), (11 + const_k)]],
                st
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_fresh(
                "i32",
                "l.loadx",
                [[sym("imm-type"), "i32"], v_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 11]],
                st
            )
        )
        z0 = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(l0)]], tail(l0))
        l1 = (
            xa_air_h2l_emit_fresh(
                "i16",
                "l.load",
                [[sym("imm-type"), "i16"], v_op, [sym("imm-i"), (15 + const_k)]],
                tail(z0)
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_fresh(
                "i16",
                "l.loadx",
                [[sym("imm-type"), "i16"], v_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 15]],
                tail(z0)
            )
        )
        z1 = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(l1)]], tail(l1))
        s1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(z1)], [sym("imm-i"), 32]], tail(z1))
        o1 = xa_air_h2l_emit_fresh("i64", "l.or", [[sym("var"), head(z0)], [sym("var"), head(s1)]], tail(s1))
        l2 = (
            xa_air_h2l_emit_fresh(
                "i8",
                "l.load",
                [[sym("imm-type"), "i8"], v_op, [sym("imm-i"), (17 + const_k)]],
                tail(o1)
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_fresh(
                "i8",
                "l.loadx",
                [[sym("imm-type"), "i8"], v_op, ui_op, [sym("imm-i"), 1], [sym("imm-i"), 17]],
                tail(o1)
            )
        )
        z2 = xa_air_h2l_emit_fresh("i64", "l.zext", [[sym("imm-type"), "i64"], [sym("var"), head(l2)]], tail(l2))
        s2 = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(z2)], [sym("imm-i"), 48]], tail(z2))
        return xa_air_h2l_emit_fresh("i64", "l.or", [[sym("var"), head(o1)], [sym("var"), head(s2)]], tail(s2))

# Checked inline u8-vec little-endian word read (`u8-vec-u{16,32,56}-at`) into fixnum `dst`: bad offsets hit the
# shared `bounds` trap and wrong receivers delegate cold to `rtn`, keeping zero calls and zero joins on the hot path.
def xa_air_h2l_word_emit_u8load(v_op, idx_op, known_v, known_fix, const_k, width, rtn, dst, st):
    src = xa_air_h2l_st_src(st)
    has_ck = al_bool((not (const_k is None)))
    brg = (cons(None, st) if al_truthy(known_v) else xa_air_h2l_fresh_blk(st))
    brt = xa_air_h2l_ensure_type_trap_blk("bounds", src, tail(brg))
    tblk = head(brt)
    st1 = (
        tail(brt)
        if al_truthy(known_v)
        else xa_air_h2l_emit_subtag_guard(v_op, 248, head(brg), src, tail(brt))
    )
    st2 = (
        st1
        if (al_truthy(has_ck) or al_truthy(known_fix))
        else xa_air_h2l_emit_fix_guard(idx_op, tblk, src, st1)
    )
    uir = xa_air_h2l_word_raw_idx(idx_op, None, const_k, st2)
    lr = xa_air_h2l_emit_fresh(
        "i64",
        "l.load",
        [[sym("imm-type"), "i64"], v_op, [sym("imm-i"), 3]],
        tail(uir)
    )
    cr = (
        (
            lambda c1:
                (
                    lambda brl:
                        cons(
                            head(brl),
                            cons(
                                None,
                                xa_air_h2l_close_blk(xa_air_h2l_br_term(head(c1), head(brl), None, tblk, None, src), tail(brl))
                            )
                        )
                )(xa_air_h2l_fresh_blk(tail(c1)))
        )(xa_air_h2l_emit_fresh(
                "b1",
                "l.ult",
                [[sym("imm-i"), (const_k + (width - 1))], [sym("var"), head(lr)]],
                tail(lr)
            ))
        if al_truthy(has_ck)
        else xa_air_h2l_word_bounds_tr(head(uir), head(lr), width, None, tblk, src, tail(lr))
    )
    st5 = xa_air_h2l_finish_local_trap_blk("bounds", tblk, src, tail(tail(cr)))
    st6 = (
        st5
        if al_truthy(known_v)
        else xa_air_h2l_close_trap_call(
            rtn,
            v_op,
            idx_op,
            src,
            xa_air_h2l_open_blk(head(brg), None, ["cold"], st5)
        )
    )
    st7 = xa_air_h2l_open_blk(head(cr), None, None, st6)
    zr = xa_air_h2l_word_u8load_raw(v_op, head(uir), const_k, width, st7)
    shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[sym("var"), head(zr)], [sym("imm-i"), 3]], tail(zr))
    return xa_air_h2l_emit_dst(
        dst,
        "val",
        "l.fix.word",
        [[sym("var"), head(shr)]],
        [["tag0", True]],
        tail(shr)
    )

# Emit exact little-endian store of the low `width` (2, 4, or 7) bytes of `raw-op` into u8-vec `v-op` at raw index
# `ui-op` or constant `const-k`; width 7 uses exact 4+2+1 stores so byte `off + 7` is never touched.
def xa_air_h2l_word_u8set_store(v_op, ui_op, const_k, raw_op, width, st):
    has_ck = al_bool((not (const_k is None)))
    if al_num_eq(width, 2):
        t16 = xa_air_h2l_emit_fresh("i16", "l.trunc", [[sym("imm-type"), "i16"], raw_op], st)
        if al_truthy(has_ck):
            return xa_air_h2l_emit_facts(
                None,
                "l.store",
                [[sym("imm-type"), "i16"], v_op, [sym("imm-i"), (11 + const_k)], [sym("var"), head(t16)]],
                None,
                None,
                tail(t16)
            )
        else:
            return xa_air_h2l_emit_facts(
                None,
                "l.storex",
                [
                    [sym("imm-type"), "i16"],
                    v_op,
                    ui_op,
                    [sym("imm-i"), 1],
                    [sym("imm-i"), 11],
                    [sym("var"), head(t16)]
                ],
                None,
                None,
                tail(t16)
            )
    elif al_num_eq(width, 4):
        t32 = xa_air_h2l_emit_fresh("i32", "l.trunc", [[sym("imm-type"), "i32"], raw_op], st)
        if al_truthy(has_ck):
            return xa_air_h2l_emit_facts(
                None,
                "l.store",
                [[sym("imm-type"), "i32"], v_op, [sym("imm-i"), (11 + const_k)], [sym("var"), head(t32)]],
                None,
                None,
                tail(t32)
            )
        else:
            return xa_air_h2l_emit_facts(
                None,
                "l.storex",
                [
                    [sym("imm-type"), "i32"],
                    v_op,
                    ui_op,
                    [sym("imm-i"), 1],
                    [sym("imm-i"), 11],
                    [sym("var"), head(t32)]
                ],
                None,
                None,
                tail(t32)
            )
    else:
        t32 = xa_air_h2l_emit_fresh("i32", "l.trunc", [[sym("imm-type"), "i32"], raw_op], st)
        s1 = (
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                [[sym("imm-type"), "i32"], v_op, [sym("imm-i"), (11 + const_k)], [sym("var"), head(t32)]],
                None,
                None,
                tail(t32)
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_facts(
                None,
                "l.storex",
                [
                    [sym("imm-type"), "i32"],
                    v_op,
                    ui_op,
                    [sym("imm-i"), 1],
                    [sym("imm-i"), 11],
                    [sym("var"), head(t32)]
                ],
                None,
                None,
                tail(t32)
            )
        )
        r32 = xa_air_h2l_emit_fresh("i64", "l.shr", [raw_op, [sym("imm-i"), 32]], s1)
        t16 = xa_air_h2l_emit_fresh(
            "i16",
            "l.trunc",
            [[sym("imm-type"), "i16"], [sym("var"), head(r32)]],
            tail(r32)
        )
        s2 = (
            xa_air_h2l_emit_facts(
                None,
                "l.store",
                [[sym("imm-type"), "i16"], v_op, [sym("imm-i"), (15 + const_k)], [sym("var"), head(t16)]],
                None,
                None,
                tail(t16)
            )
            if al_truthy(has_ck)
            else xa_air_h2l_emit_facts(
                None,
                "l.storex",
                [
                    [sym("imm-type"), "i16"],
                    v_op,
                    ui_op,
                    [sym("imm-i"), 1],
                    [sym("imm-i"), 15],
                    [sym("var"), head(t16)]
                ],
                None,
                None,
                tail(t16)
            )
        )
        r48 = xa_air_h2l_emit_fresh("i64", "l.shr", [raw_op, [sym("imm-i"), 48]], s2)
        t8 = xa_air_h2l_emit_fresh(
            "i8",
            "l.trunc",
            [[sym("imm-type"), "i8"], [sym("var"), head(r48)]],
            tail(r48)
        )
        if al_truthy(has_ck):
            return xa_air_h2l_emit_facts(
                None,
                "l.store",
                [[sym("imm-type"), "i8"], v_op, [sym("imm-i"), (17 + const_k)], [sym("var"), head(t8)]],
                None,
                None,
                tail(t8)
            )
        else:
            return xa_air_h2l_emit_facts(
                None,
                "l.storex",
                [
                    [sym("imm-type"), "i8"],
                    v_op,
                    ui_op,
                    [sym("imm-i"), 1],
                    [sym("imm-i"), 17],
                    [sym("var"), head(t8)]
                ],
                None,
                None,
                tail(t8)
            )

# Inline affine FBIP u8-vec word store (`rt_fbip_u8_vec_set_u{16,32,56}`), structured for `xa-air-opt-pwf` writable-flag
# threading: checks sandbox != 2, subtag 248 (when unproven), `rt_w1d_vec_writable`, overflow-safe bounds, and fixnum
# value BEFORE any byte store; non-writable, sandboxed, or invalid calls delegate cold to the runtime entry.
def xa_air_h2l_word_emit_u8set(width, args, known_v, known_i, known_x, const_k, dst, st):
    v = nth(1, args)
    idx = nth(2, args)
    x = nth(3, args)
    has_ck = al_bool((not (const_k is None)))
    src = xa_air_h2l_st_src(st)
    slow = xa_air_h2l_fresh_blk(st)
    fail = head(slow)
    join = xa_air_h2l_fresh_blk(tail(slow))
    sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [[sym("imm-type"), "i64"], [sym("imm-sym"), "sandbox"]],
        tail(join)
    )
    s0 = xa_air_h2l_word_guard("l.ne", [[sym("var"), head(sbm)], [sym("imm-i"), 2]], fail, src, tail(sbm))
    s1 = (s0 if al_truthy(known_v) else xa_air_h2l_emit_subtag_guard(v, 248, fail, src, s0))
    s3 = xa_air_h2l_word_owner_guard(v, fail, src, s1)
    s4 = (
        s3
        if (al_truthy(has_ck) or al_truthy(known_i))
        else xa_air_h2l_emit_fix_guard(idx, fail, src, s3)
    )
    lenr = xa_air_h2l_emit_fresh("i64", "l.load", [[sym("imm-type"), "i64"], v, [sym("imm-i"), 3]], s4)
    br = (
        cons(
            None,
            xa_air_h2l_word_guard("l.ult", [[sym("imm-i"), (const_k + (width - 1))], [sym("var"), head(lenr)]], fail, src, tail(lenr))
        )
        if al_truthy(has_ck)
        else (
            lambda iw:
                (
                    lambda ui:
                        (
                            lambda sb1:
                                (
                                    lambda lst:
                                        cons(
                                            [sym("var"), head(ui)],
                                            xa_air_h2l_word_guard("l.ult", [[sym("var"), head(lst)], [sym("var"), head(lenr)]], fail, src, tail(lst))
                                        )
                                )(xa_air_h2l_emit_fresh("i64", "l.add", [[sym("var"), head(ui)], [sym("imm-i"), (width - 1)]], sb1))
                        )(xa_air_h2l_word_guard("l.ult", [[sym("var"), head(ui)], [sym("var"), head(lenr)]], fail, src, tail(ui)))
                )(xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(iw)], [sym("imm-i"), 3]], tail(iw)))
        )(xa_air_h2l_emit_fresh("i64", "l.val.bits", [idx], tail(lenr)))
    )
    s6 = (tail(br) if al_truthy(known_x) else xa_air_h2l_emit_fix_guard(x, fail, src, tail(br)))
    xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [x], s6)
    raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[sym("var"), head(xw)], [sym("imm-i"), 3]], tail(xw))
    s7 = xa_air_h2l_word_u8set_store(v, head(br), const_k, [sym("var"), head(raw)], width, tail(raw))
    s8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [xa_air_v_op_arg1(v)], src), s7)
    s9 = xa_air_h2l_open_blk(fail, None, ["cold"], s8)
    ret = xa_air_h2l_emit_fresh("val", "call.rt", args, s9)
    s10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(head(join), [head(ret)], src), tail(ret))
    return xa_air_h2l_open_blk(head(join), [[dst, "val", None]], None, s10)

