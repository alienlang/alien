// [Alien pure view (rust) | 2 fns, 0 structs | 0 effectful]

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
            sym("bytes-ascii-upcase"),
            sym("bytes-ascii-downcase")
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
    } else if __xar_case_k == sym("bytes-ascii-upcase") {
        xae_b_bytes_ascii_upcase(arg_vals, genv)
    } else if __xar_case_k == sym("bytes-ascii-downcase") {
        xae_b_bytes_ascii_downcase(arg_vals, genv)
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
    xae_def_b_bytes_at(xae_b_bytes_f64_at, "bytes-f64-at", 8, bytes_f64_at);
    xae_def_b_bytes_at(xae_b_bytes_f32_at, "bytes-f32-at", 4, bytes_f32_at);
    xae_def_b_bytes_at(xae_b_bytes_f64be_at, "bytes-f64be-at", 8, bytes_f64be_at);
    xae_def_b(xae_b_f64_vec_make, "f64-vec-make", f64_vec_make, any, any);
    xae_def_b(xae_b_bytes_ascii_upcase, "bytes-ascii-upcase", bytes_ascii_upcase, str);
    xae_def_b(xae_b_bytes_ascii_downcase, "bytes-ascii-downcase", bytes_ascii_downcase, str);
}

