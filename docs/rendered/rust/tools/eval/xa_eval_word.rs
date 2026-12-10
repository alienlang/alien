// [Alien pure view (rust) | 13 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }

/// XXH32, exact XXH64 or XXH64 low word (`mode` h32, h64 or low) of bytes start..end-1 of a string. The native
/// builtin checks the string, then the three exact integers, then 0 <= start <= end <= (len s), so it raises the
/// compiled-code errors ("Expected string", "Expected integer", "Index out of bounds") in the compiled order.
pub fn xae_b_bytes_xxh(args: Val, name: Val, mode: Val) -> Val {
    xae_arity4(args, name);
    let s = head(args);
    let a = head(tail(args));
    let b = nth(2, args);
    let k = nth(3, args);
    if al_eq(mode, sym("h32")) {
        bytes_xxh32(s, a, b, k)
    } else if al_eq(mode, sym("h64")) {
        bytes_xxh64(s, a, b, k)
    } else {
        bytes_xxh64_low(s, a, b, k)
    }
}

/// Seeded IEEE 802.3 CRC-32 over a string slice, delegating all checks to the native builtin.
pub fn xae_b_crc32_ieee_str(args: Val, genv: Val) -> Val {
    xae_arity4(args, "crc32-ieee-str");
    crc32_ieee_str(head(args), head(tail(args)), nth(2, args), nth(3, args))
}

/// Seeded IEEE 802.3 CRC-32 over a u8-vec slice, delegating all checks to the native builtin.
pub fn xae_b_crc32_ieee_u8_vec(args: Val, genv: Val) -> Val {
    xae_arity4(args, "crc32-ieee-u8-vec");
    crc32_ieee_u8_vec(head(args), head(tail(args)), nth(2, args), nth(3, args))
}

/// RFC 1950 Adler-32 update over a string or u8-vec slice, delegating all checks to the native builtin.
pub fn xae_b_adler32_update(args: Val, genv: Val) -> Val {
    xae_arity4(args, "adler32-update");
    adler32_update(head(args), head(tail(args)), nth(2, args), nth(3, args))
}

/// RFC 1950 Adler-32 combine over two canonical checksums and non-negative suffix length.
pub fn xae_b_adler32_combine(args: Val, genv: Val) -> Val {
    xae_arity3(args, "adler32-combine");
    adler32_combine(head(args), head(tail(args)), nth(2, args))
}

/// Little-endian unsigned word read on a u8-vec (width 2, 4, or 7) with compiled check order.
// local
fn xae_u8_word_at(args: Val, name: Val, width: i64, op: Val) -> Val {
    xae_arity2(args, name);
    let v = xae_expect_u8vec(head(args), name);
    let off = xae_expect_cidx(head(tail(args)), name);
    let n = v.len();
    if ((off < 0) || (off > n) || (width > (n - off))) {
        xae_raise("Index out of bounds")
    } else {
        op(v, off)
    }
}

/// Little-endian word write on a u8-vec (width 2, 4, or 7), validating bounds and fixnum val before calling native.
// local
fn xae_u8_set_word(args: Val, name: Val, width: i64, op: Val) -> Val {
    xae_arity3(args, name);
    let v = xae_expect_u8vec(head(args), name);
    let off = xae_expect_cidx(head(tail(args)), name);
    let n = v.len();
    if ((off < 0) || (off > n) || (width > (n - off))) {
        xae_raise("Index out of bounds")
    } else {
        let val = xae_expect_idx(nth(2, args), name);
        op(v, off, val)
    }
}

/// Overlap-safe memmove copy between u8-vecs with compiled check order and persistent evaluator semantics.
pub fn xae_b_u8_vec_copy(args: Val, genv: Val) -> Val {
    xae_arity_exact(args, 5, "u8-vec-copy");
    let d = xae_expect_u8vec(head(args), "u8-vec-copy");
    let s = xae_expect_u8vec(nth(2, args), "u8-vec-copy");
    let doff = xae_expect_cidx(nth(1, args), "u8-vec-copy");
    let soff = xae_expect_cidx(nth(3, args), "u8-vec-copy");
    let cnt = xae_expect_cidx(nth(4, args), "u8-vec-copy");
    let dl = d.len();
    let sl = s.len();
    if ((doff < 0) ||
        (soff < 0) ||
        (cnt < 0) ||
        (doff > dl) ||
        (soff > sl) ||
        (cnt > (dl - doff)) ||
        (cnt > (sl - soff))) {
        xae_raise("Index out of bounds")
    } else {
        u8_vec_copy(d, doff, s, soff, cnt)
    }
}

/// Bulk byte fill on a u8-vec validating receiver, bounds, and fixnum byte before calling native.
pub fn xae_b_u8_vec_fill(args: Val, genv: Val) -> Val {
    xae_arity4(args, "u8-vec-fill");
    let d = xae_expect_u8vec(head(args), "u8-vec-fill");
    let off = xae_expect_cidx(nth(1, args), "u8-vec-fill");
    let cnt = xae_expect_cidx(nth(2, args), "u8-vec-fill");
    let dl = d.len();
    if ((off < 0) || (cnt < 0) || (off > dl) || (cnt > (dl - off))) {
        xae_raise("Index out of bounds")
    } else {
        let b = xae_expect_idx(nth(3, args), "u8-vec-fill");
        u8_vec_fill(d, off, cnt, b)
    }
}

/// Recursive byte-range comparison helper for xae-b-u8-vec-eq-range.
pub fn xae_u8_eq_range_loop(a: Val, aoff: Val, b: Val, boff: Val, i: Val, cnt: Val) -> Val {
    if (i >= cnt) {
        true
    } else if (!(al_vec_ref(a, (aoff + i)) == al_vec_ref(b, (boff + i)))) {
        None
    } else {
        xae_u8_eq_range_loop(a, aoff, b, boff, (i + 1), cnt)
    }
}

/// Checked byte-range equality between two u8-vecs validating receivers and bounds.
pub fn xae_b_u8_vec_eq_range(args: Val, genv: Val) -> Val {
    xae_arity_exact(args, 5, "u8-vec-eq-range");
    let a = xae_expect_u8vec(head(args), "u8-vec-eq-range");
    let b = xae_expect_u8vec(nth(2, args), "u8-vec-eq-range");
    let aoff = xae_expect_cidx(nth(1, args), "u8-vec-eq-range");
    let boff = xae_expect_cidx(nth(3, args), "u8-vec-eq-range");
    let cnt = xae_expect_cidx(nth(4, args), "u8-vec-eq-range");
    let al = a.len();
    let bl = b.len();
    if ((aoff < 0) ||
        (boff < 0) ||
        (cnt < 0) ||
        (aoff > al) ||
        (boff > bl) ||
        (cnt > (al - aoff)) ||
        (cnt > (bl - boff))) {
        xae_raise("Index out of bounds")
    } else {
        xae_u8_eq_range_loop(a, aoff, b, boff, 0, cnt)
    }
}

/// Registers the word builtins in the global binding map built by xae-make-env-ex.
pub fn xae_word_reg_builtins(m: XaeSymMap) -> XaeSymMap {
    xae_reg_builtins(
        m,
        vec![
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
}

/// Last pure dispatch stage: the word builtins, else the unknown-builtin error.
pub fn xae_dispatch_word(bname: Val, arg_vals: Val, genv: Val) -> Val {
    let __xar_case_k = bname;
    if __xar_case_k == sym("bytes-u16-at") {
        xae_b_bytes_u16_at(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u56-at") {
        xae_b_bytes_u56_at(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u16be-at") {
        xae_b_bytes_u16be_at(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-u32be-at") {
        xae_b_bytes_u32be_at(arg_vals, genv)
    } else if __xar_case_k == sym("fxmulhi") {
        xae_b_fxmulhi(arg_vals, genv)
    } else if __xar_case_k == sym("strbuf-push-u16!") {
        xae_b_strbuf_push_u16(arg_vals, genv)
    } else if __xar_case_k == sym("strbuf-push-u32!") {
        xae_b_strbuf_push_u32(arg_vals, genv)
    } else if __xar_case_k == sym("strbuf-push-u56!") {
        xae_b_strbuf_push_u56(arg_vals, genv)
    } else if __xar_case_k == sym("strbuf-push-u64!") {
        xae_b_strbuf_push_u64(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-f64-at") {
        xae_b_bytes_f64_at(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-f32-at") {
        xae_b_bytes_f32_at(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-f64be-at") {
        xae_b_bytes_f64be_at(arg_vals, genv)
    } else if __xar_case_k == sym("f64-vec-make") {
        xae_b_f64_vec_make(arg_vals, genv)
    } else if __xar_case_k == sym("vec-make") {
        xae_b_vec_make(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-ascii-upcase") {
        xae_b_bytes_ascii_upcase(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-ascii-downcase") {
        xae_b_bytes_ascii_downcase(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-xxh32") {
        xae_b_bytes_xxh(arg_vals, "bytes-xxh32", sym("h32"))
    } else if __xar_case_k == sym("bytes-xxh64") {
        xae_b_bytes_xxh(arg_vals, "bytes-xxh64", sym("h64"))
    } else if __xar_case_k == sym("bytes-xxh64-low") {
        xae_b_bytes_xxh(arg_vals, "bytes-xxh64-low", sym("low"))
    } else if __xar_case_k == sym("strbuf-push-f64!") {
        xae_b_strbuf_push_f64(arg_vals, genv)
    } else if __xar_case_k == sym("strbuf-push-f32!") {
        xae_b_strbuf_push_f32(arg_vals, genv)
    } else if __xar_case_k == sym("f64->bits") {
        xae_b_f64_to_bits(arg_vals, genv)
    } else if __xar_case_k == sym("bits->f64") {
        xae_b_bits_to_f64(arg_vals, genv)
    } else if __xar_case_k == sym("i64-popcnt") {
        xae_b_i64_popcnt(arg_vals, genv)
    } else if __xar_case_k == sym("i64-ctz") {
        xae_b_i64_ctz(arg_vals, genv)
    } else if __xar_case_k == sym("i64-clz") {
        xae_b_i64_clz(arg_vals, genv)
    } else if __xar_case_k == sym("crc32-ieee-str") {
        xae_b_crc32_ieee_str(arg_vals, genv)
    } else if __xar_case_k == sym("crc32-ieee-u8-vec") {
        xae_b_crc32_ieee_u8_vec(arg_vals, genv)
    } else if __xar_case_k == sym("adler32-update") {
        xae_b_adler32_update(arg_vals, genv)
    } else if __xar_case_k == sym("adler32-combine") {
        xae_b_adler32_combine(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-u16-at") {
        xae_u8_word_at(arg_vals, "u8-vec-u16-at", 2, u8_vec_u16_at)
    } else if __xar_case_k == sym("u8-vec-u32-at") {
        xae_u8_word_at(arg_vals, "u8-vec-u32-at", 4, u8_vec_u32_at)
    } else if __xar_case_k == sym("u8-vec-u56-at") {
        xae_u8_word_at(arg_vals, "u8-vec-u56-at", 7, u8_vec_u56_at)
    } else if __xar_case_k == sym("u8-vec-set-u16") {
        xae_u8_set_word(arg_vals, "u8-vec-set-u16", 2, u8_vec_set_u16)
    } else if __xar_case_k == sym("u8-vec-set-u32") {
        xae_u8_set_word(arg_vals, "u8-vec-set-u32", 4, u8_vec_set_u32)
    } else if __xar_case_k == sym("u8-vec-set-u56") {
        xae_u8_set_word(arg_vals, "u8-vec-set-u56", 7, u8_vec_set_u56)
    } else if __xar_case_k == sym("u8-vec-copy") {
        xae_b_u8_vec_copy(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-fill") {
        xae_b_u8_vec_fill(arg_vals, genv)
    } else if __xar_case_k == sym("u8-vec-eq-range") {
        xae_b_u8_vec_eq_range(arg_vals, genv)
    } else {
        xae_raise(concat("Unknown builtin: ", bname.to_string()))
    }
}

pub fn al_toplevel() {
    xae_def_b_bytes_at(xae_b_bytes_u16_at, "bytes-u16-at", 2, bytes_u16_at);
    xae_def_b_bytes_at(xae_b_bytes_u56_at, "bytes-u56-at", 7, bytes_u56_at);
    xae_def_b_bytes_at(xae_b_bytes_u16be_at, "bytes-u16be-at", 2, bytes_u16be_at);
    xae_def_b_bytes_at(xae_b_bytes_u32be_at, "bytes-u32be-at", 4, bytes_u32be_at);
    xae_def_b(xae_b_fxmulhi, "fxmulhi", fxmulhi, idx, idx);
    xae_def_b(xae_b_strbuf_push_u16, "strbuf-push-u16!", strbuf_push_u16_bang, any, any);
    xae_def_b(xae_b_strbuf_push_u32, "strbuf-push-u32!", strbuf_push_u32_bang, any, any);
    xae_def_b(xae_b_strbuf_push_u56, "strbuf-push-u56!", strbuf_push_u56_bang, any, any);
    xae_def_b(xae_b_strbuf_push_u64, "strbuf-push-u64!", strbuf_push_u64_bang, any, any);
    xae_def_b(xae_b_strbuf_push_f64, "strbuf-push-f64!", strbuf_push_f64_bang, any, any);
    xae_def_b(xae_b_strbuf_push_f32, "strbuf-push-f32!", strbuf_push_f32_bang, any, any);
    xae_def_b_bytes_at(xae_b_bytes_f64_at, "bytes-f64-at", 8, bytes_f64_at);
    xae_def_b_bytes_at(xae_b_bytes_f32_at, "bytes-f32-at", 4, bytes_f32_at);
    xae_def_b_bytes_at(xae_b_bytes_f64be_at, "bytes-f64be-at", 8, bytes_f64be_at);
    xae_def_b(xae_b_f64_vec_make, "f64-vec-make", f64_vec_make, any, any);
    xae_def_b(xae_b_vec_make, "vec-make", vec_make, any, any);
    xae_def_b(xae_b_bytes_ascii_upcase, "bytes-ascii-upcase", bytes_ascii_upcase, str);
    xae_def_b(xae_b_bytes_ascii_downcase, "bytes-ascii-downcase", bytes_ascii_downcase, str);
    xae_def_b(xae_b_f64_to_bits, "f64->bits", f64_to_bits, f64);
    xae_def_b(xae_b_bits_to_f64, "bits->f64", bits_to_f64, any);
    xae_def_b(xae_b_i64_popcnt, "i64-popcnt", i64_popcnt, any);
    xae_def_b(xae_b_i64_ctz, "i64-ctz", i64_ctz, any);
    xae_def_b(xae_b_i64_clz, "i64-clz", i64_clz, any);
}

