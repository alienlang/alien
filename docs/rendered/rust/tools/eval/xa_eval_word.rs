// [Alien pure view (rust) | 7 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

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
            sym("adler32-combine")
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

