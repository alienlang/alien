# [Alien pure view (python) | 13 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error

xae_def_b_bytes_at(xae_b_bytes_u16_at, "bytes-u16-at", 2, bytes_u16_at)

xae_def_b_bytes_at(xae_b_bytes_u56_at, "bytes-u56-at", 7, bytes_u56_at)

xae_def_b_bytes_at(xae_b_bytes_u16be_at, "bytes-u16be-at", 2, bytes_u16be_at)

xae_def_b_bytes_at(xae_b_bytes_u32be_at, "bytes-u32be-at", 4, bytes_u32be_at)

xae_def_b(xae_b_fxmulhi, "fxmulhi", fxmulhi, idx, idx)

xae_def_b(xae_b_strbuf_push_u16, "strbuf-push-u16!", strbuf_push_u16_bang, any, any)

xae_def_b(xae_b_strbuf_push_u32, "strbuf-push-u32!", strbuf_push_u32_bang, any, any)

xae_def_b(xae_b_strbuf_push_u56, "strbuf-push-u56!", strbuf_push_u56_bang, any, any)

xae_def_b(xae_b_strbuf_push_u64, "strbuf-push-u64!", strbuf_push_u64_bang, any, any)

xae_def_b(xae_b_strbuf_push_f64, "strbuf-push-f64!", strbuf_push_f64_bang, any, any)

xae_def_b(xae_b_strbuf_push_f32, "strbuf-push-f32!", strbuf_push_f32_bang, any, any)

xae_def_b_bytes_at(xae_b_bytes_f64_at, "bytes-f64-at", 8, bytes_f64_at)

xae_def_b_bytes_at(xae_b_bytes_f32_at, "bytes-f32-at", 4, bytes_f32_at)

xae_def_b_bytes_at(xae_b_bytes_f64be_at, "bytes-f64be-at", 8, bytes_f64be_at)

xae_def_b(xae_b_f64_vec_make, "f64-vec-make", f64_vec_make, any, any)

xae_def_b(xae_b_vec_make, "vec-make", vec_make, any, any)

xae_def_b(xae_b_bytes_ascii_upcase, "bytes-ascii-upcase", bytes_ascii_upcase, str)

xae_def_b(xae_b_bytes_ascii_downcase, "bytes-ascii-downcase", bytes_ascii_downcase, str)

xae_def_b(xae_b_f64_to_bits, "f64->bits", f64_to_bits, f64)

xae_def_b(xae_b_bits_to_f64, "bits->f64", bits_to_f64, any)

xae_def_b(xae_b_i64_popcnt, "i64-popcnt", i64_popcnt, any)

xae_def_b(xae_b_i64_ctz, "i64-ctz", i64_ctz, any)

xae_def_b(xae_b_i64_clz, "i64-clz", i64_clz, any)

# XXH32, exact XXH64 or XXH64 low word (`mode` h32, h64 or low) of bytes start..end-1 of a string. The native
# builtin checks the string, then the three exact integers, then 0 <= start <= end <= (len s), so it raises the
# compiled-code errors ("Expected string", "Expected integer", "Index out of bounds") in the compiled order.
def xae_b_bytes_xxh(args, name, mode):
    xae_arity4(args, name)
    s = head(args)
    a = head(tail(args))
    b = nth(2, args)
    k = nth(3, args)
    if al_eq(mode, sym("h32")):
        return bytes_xxh32(s, a, b, k)
    elif al_eq(mode, sym("h64")):
        return bytes_xxh64(s, a, b, k)
    else:
        return bytes_xxh64_low(s, a, b, k)

# Seeded IEEE 802.3 CRC-32 over a string slice, delegating all checks to the native builtin.
def xae_b_crc32_ieee_str(args, genv):
    xae_arity4(args, "crc32-ieee-str")
    return crc32_ieee_str(head(args), head(tail(args)), nth(2, args), nth(3, args))

# Seeded IEEE 802.3 CRC-32 over a u8-vec slice, delegating all checks to the native builtin.
def xae_b_crc32_ieee_u8_vec(args, genv):
    xae_arity4(args, "crc32-ieee-u8-vec")
    return crc32_ieee_u8_vec(head(args), head(tail(args)), nth(2, args), nth(3, args))

# RFC 1950 Adler-32 update over a string or u8-vec slice, delegating all checks to the native builtin.
def xae_b_adler32_update(args, genv):
    xae_arity4(args, "adler32-update")
    return adler32_update(head(args), head(tail(args)), nth(2, args), nth(3, args))

# RFC 1950 Adler-32 combine over two canonical checksums and non-negative suffix length.
def xae_b_adler32_combine(args, genv):
    xae_arity3(args, "adler32-combine")
    return adler32_combine(head(args), head(tail(args)), nth(2, args))

# Little-endian unsigned word read on a u8-vec (width 2, 4, or 7) with compiled check order.
# local
def xae_u8_word_at(args, name, width: int, op):
    xae_arity2(args, name)
    v = xae_expect_u8vec(head(args), name)
    off = xae_expect_cidx(head(tail(args)), name)
    n = al_len(v)
    if ((off < 0) or (off > n) or (width > (n - off))):
        return xae_raise("Index out of bounds")
    else:
        return op(v, off)

# Little-endian word write on a u8-vec (width 2, 4, or 7), validating bounds and fixnum val before calling native.
# local
def xae_u8_set_word(args, name, width: int, op):
    xae_arity3(args, name)
    v = xae_expect_u8vec(head(args), name)
    off = xae_expect_cidx(head(tail(args)), name)
    n = al_len(v)
    if ((off < 0) or (off > n) or (width > (n - off))):
        return xae_raise("Index out of bounds")
    else:
        val = xae_expect_idx(nth(2, args), name)
        return op(v, off, val)

# Overlap-safe memmove copy between u8-vecs with compiled check order and persistent evaluator semantics.
def xae_b_u8_vec_copy(args, genv):
    xae_arity_exact(args, 5, "u8-vec-copy")
    d = xae_expect_u8vec(head(args), "u8-vec-copy")
    s = xae_expect_u8vec(nth(2, args), "u8-vec-copy")
    doff = xae_expect_cidx(nth(1, args), "u8-vec-copy")
    soff = xae_expect_cidx(nth(3, args), "u8-vec-copy")
    cnt = xae_expect_cidx(nth(4, args), "u8-vec-copy")
    dl = al_len(d)
    sl = al_len(s)
    if ((doff < 0) or
        (soff < 0) or
        (cnt < 0) or
        (doff > dl) or
        (soff > sl) or
        (cnt > (dl - doff)) or
        (cnt > (sl - soff))):
        return xae_raise("Index out of bounds")
    else:
        return u8_vec_copy(d, doff, s, soff, cnt)

# Bulk byte fill on a u8-vec validating receiver, bounds, and fixnum byte before calling native.
def xae_b_u8_vec_fill(args, genv):
    xae_arity4(args, "u8-vec-fill")
    d = xae_expect_u8vec(head(args), "u8-vec-fill")
    off = xae_expect_cidx(nth(1, args), "u8-vec-fill")
    cnt = xae_expect_cidx(nth(2, args), "u8-vec-fill")
    dl = al_len(d)
    if ((off < 0) or (cnt < 0) or (off > dl) or (cnt > (dl - off))):
        return xae_raise("Index out of bounds")
    else:
        b = xae_expect_idx(nth(3, args), "u8-vec-fill")
        return u8_vec_fill(d, off, cnt, b)

# Recursive byte-range comparison helper for xae-b-u8-vec-eq-range.
def xae_u8_eq_range_loop(a, aoff, b, boff, i, cnt):
    if (i >= cnt):
        return True
    elif (not al_num_eq(al_vec_ref(a, (aoff + i)), al_vec_ref(b, (boff + i)))):
        return None
    else:
        return xae_u8_eq_range_loop(a, aoff, b, boff, (i + 1), cnt)

# Checked byte-range equality between two u8-vecs validating receivers and bounds.
def xae_b_u8_vec_eq_range(args, genv):
    xae_arity_exact(args, 5, "u8-vec-eq-range")
    a = xae_expect_u8vec(head(args), "u8-vec-eq-range")
    b = xae_expect_u8vec(nth(2, args), "u8-vec-eq-range")
    aoff = xae_expect_cidx(nth(1, args), "u8-vec-eq-range")
    boff = xae_expect_cidx(nth(3, args), "u8-vec-eq-range")
    cnt = xae_expect_cidx(nth(4, args), "u8-vec-eq-range")
    al = al_len(a)
    bl = al_len(b)
    if ((aoff < 0) or
        (boff < 0) or
        (cnt < 0) or
        (aoff > al) or
        (boff > bl) or
        (cnt > (al - aoff)) or
        (cnt > (bl - boff))):
        return xae_raise("Index out of bounds")
    else:
        return xae_u8_eq_range_loop(a, aoff, b, boff, 0, cnt)

# Registers the word builtins in the global binding map built by xae-make-env-ex.
def xae_word_reg_builtins(m: XaeSymMap) -> XaeSymMap:
    return xae_reg_builtins(
        m,
        [
            sym("bytes-u16-at"),
            sym("bytes-u56-at"),
            sym("bytes-u16be-at"),
            sym("bytes-u32be-at"),
            sym("fxmulhi"),
            sym("strbuf-push-u16!"),
            sym("strbuf-push-u32!"),
            sym("strbuf-push-u56!"),
            sym("strbuf-push-u64!"),
            sym("bytes-f64-at"),
            sym("bytes-f32-at"),
            sym("bytes-f64be-at"),
            sym("f64-vec-make"),
            sym("vec-make"),
            sym("bytes-ascii-upcase"),
            sym("bytes-ascii-downcase"),
            sym("bytes-xxh32"),
            sym("bytes-xxh64"),
            sym("bytes-xxh64-low"),
            sym("strbuf-push-f64!"),
            sym("strbuf-push-f32!"),
            sym("f64->bits"),
            sym("bits->f64"),
            sym("i64-popcnt"),
            sym("i64-ctz"),
            sym("i64-clz"),
            sym("crc32-ieee-str"),
            sym("crc32-ieee-u8-vec"),
            sym("adler32-update"),
            sym("adler32-combine"),
            sym("u8-vec-u16-at"),
            sym("u8-vec-u32-at"),
            sym("u8-vec-u56-at"),
            sym("u8-vec-set-u16"),
            sym("u8-vec-set-u32"),
            sym("u8-vec-set-u56"),
            sym("u8-vec-copy"),
            sym("u8-vec-fill"),
            sym("u8-vec-eq-range")
        ]
    )

# Last pure dispatch stage: the word builtins, else the unknown-builtin error.
def xae_dispatch_word(bname, arg_vals, genv):
    __xar_case_k = bname
    if al_equal(__xar_case_k, sym("bytes-u16-at")):
        return xae_b_bytes_u16_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u56-at")):
        return xae_b_bytes_u56_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u16be-at")):
        return xae_b_bytes_u16be_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-u32be-at")):
        return xae_b_bytes_u32be_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("fxmulhi")):
        return xae_b_fxmulhi(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u16!")):
        return xae_b_strbuf_push_u16(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u32!")):
        return xae_b_strbuf_push_u32(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u56!")):
        return xae_b_strbuf_push_u56(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-u64!")):
        return xae_b_strbuf_push_u64(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-f64-at")):
        return xae_b_bytes_f64_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-f32-at")):
        return xae_b_bytes_f32_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-f64be-at")):
        return xae_b_bytes_f64be_at(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64-vec-make")):
        return xae_b_f64_vec_make(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("vec-make")):
        return xae_b_vec_make(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-ascii-upcase")):
        return xae_b_bytes_ascii_upcase(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-ascii-downcase")):
        return xae_b_bytes_ascii_downcase(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bytes-xxh32")):
        return xae_b_bytes_xxh(arg_vals, "bytes-xxh32", sym("h32"))
    elif al_equal(__xar_case_k, sym("bytes-xxh64")):
        return xae_b_bytes_xxh(arg_vals, "bytes-xxh64", sym("h64"))
    elif al_equal(__xar_case_k, sym("bytes-xxh64-low")):
        return xae_b_bytes_xxh(arg_vals, "bytes-xxh64-low", sym("low"))
    elif al_equal(__xar_case_k, sym("strbuf-push-f64!")):
        return xae_b_strbuf_push_f64(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("strbuf-push-f32!")):
        return xae_b_strbuf_push_f32(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("f64->bits")):
        return xae_b_f64_to_bits(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("bits->f64")):
        return xae_b_bits_to_f64(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-popcnt")):
        return xae_b_i64_popcnt(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-ctz")):
        return xae_b_i64_ctz(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("i64-clz")):
        return xae_b_i64_clz(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("crc32-ieee-str")):
        return xae_b_crc32_ieee_str(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("crc32-ieee-u8-vec")):
        return xae_b_crc32_ieee_u8_vec(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("adler32-update")):
        return xae_b_adler32_update(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("adler32-combine")):
        return xae_b_adler32_combine(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-u16-at")):
        return xae_u8_word_at(arg_vals, "u8-vec-u16-at", 2, u8_vec_u16_at)
    elif al_equal(__xar_case_k, sym("u8-vec-u32-at")):
        return xae_u8_word_at(arg_vals, "u8-vec-u32-at", 4, u8_vec_u32_at)
    elif al_equal(__xar_case_k, sym("u8-vec-u56-at")):
        return xae_u8_word_at(arg_vals, "u8-vec-u56-at", 7, u8_vec_u56_at)
    elif al_equal(__xar_case_k, sym("u8-vec-set-u16")):
        return xae_u8_set_word(arg_vals, "u8-vec-set-u16", 2, u8_vec_set_u16)
    elif al_equal(__xar_case_k, sym("u8-vec-set-u32")):
        return xae_u8_set_word(arg_vals, "u8-vec-set-u32", 4, u8_vec_set_u32)
    elif al_equal(__xar_case_k, sym("u8-vec-set-u56")):
        return xae_u8_set_word(arg_vals, "u8-vec-set-u56", 7, u8_vec_set_u56)
    elif al_equal(__xar_case_k, sym("u8-vec-copy")):
        return xae_b_u8_vec_copy(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-fill")):
        return xae_b_u8_vec_fill(arg_vals, genv)
    elif al_equal(__xar_case_k, sym("u8-vec-eq-range")):
        return xae_b_u8_vec_eq_range(arg_vals, genv)
    else:
        return xae_raise(("Unknown builtin: " + str(bname)))

