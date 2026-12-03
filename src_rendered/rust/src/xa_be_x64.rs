// [Alien pure view (rust) | 477 fns, 0 structs | 3 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Backend x86-64 type aliases (Wave 1+2 parameterized containers).
pub type XaBeX64StrList = Vec<String>;

pub type XaBeX64I64List = Vec<i64>;

pub type XaBeX64I64Pair = (i64, i64);

pub type XaBeX64SlotMap = HashMap<i64, i64>;

pub type XaBeX64RegOffList = Vec<(String, i64)>;

pub type XaBeX64Alist<K, V> = Vec<(K, V)>;

/// Check whether a signed integer fits in Alien's 61-bit tagged fixnum range
/// ([-2^60, 2^60 - 1]) so immediate constants can avoid heap bigint boxing.
pub fn xa_be_x64_fixnum_fits(n: Val) -> Val {
    ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

/// Check whether a signed integer fits in x86-64's sign-extended imm32/disp32
/// encoding window ([-2^31, 2^31 - 1]) for compact ALU and memory forms.
pub fn xa_be_x64_i32_fits(n: Val) -> Val {
    ((n >= -2147483648) && (n <= 2147483647))
}

/// Round a non-negative byte size up to the next multiple of the alignment
/// boundary for stack frames, SIMD spill slots, and static data objects.
pub fn xa_be_x64_align_up(n: i64, align: i64) -> i64 {
    if ((align <= 1) || (n <= 0)) {
        if (n < 0) {
            0
        } else {
            n
        }
    } else {
        let rem = al_mod(n, align);
        if (rem == 0) {
            n
        } else {
            al_wrap((n + al_wrap((align - rem))))
        }
    }
}

/// Return the larger of two fixnums; used when sizing per-function staging slots.
pub fn xa_be_x64_max2(a: i64, b: i64) -> i64 {
    if (a >= b) {
        a
    } else {
        b
    }
}

/// Structural membership predicate over a list; used to avoid forbidden scratch
/// registers when picking temporary GPRs or XMM registers.
pub fn xa_be_x64_in_list_p<A>(x: A, xs: Vec<A>) -> bool {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_be_x64_in_list_p(x, tail(xs))
    }
}

/// Tail-recursive accumulator that joins diagnostic items with "; " separators.
pub fn xa_be_x64_join_errs_loop(errs: Val, acc: Val) -> Val {
    if errs.is_none() {
        acc
    } else if pairp(errs) {
        let s = (if stringp(head(errs)) { head(errs) } else { format_sexp(head(errs)) });
        xa_be_x64_join_errs_loop(tail(errs), (if (acc == "") { s } else { xa_cat3(acc, "; ", s) }))
    } else {
        if stringp(errs) {
            errs
        } else {
            format_sexp(errs)
        }
    }
}

/// Format a list of verification or checker error objects into one diagnostic string.
pub fn xa_be_x64_join_errs(errs: Val) -> Val {
    xa_be_x64_join_errs_loop(errs, "")
}

/// Convert an ASCII code point for '0'-'9', 'a'-'f', or 'A'-'F' to 0..15, or -1.
pub fn xa_be_x64_hex_digit(cc: i64) -> i64 {
    if ((cc >= 48) && (cc <= 57)) {
        al_wrap((cc - 48))
    } else if ((cc >= 97) && (cc <= 102)) {
        al_wrap((10 + al_wrap((cc - 97))))
    } else if ((cc >= 65) && (cc <= 70)) {
        al_wrap((10 + al_wrap((cc - 65))))
    } else {
        -1
    }
}

/// Tail-recursively parse hexadecimal digits into an unsigned integer accumulator.
pub fn xa_be_x64_parse_hex_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let d = xa_be_x64_hex_digit(al_at(s, i));
        if (d < 0) {
            acc
        } else {
            xa_be_x64_parse_hex_loop(s, al_wrap((i + 1)), n, ((acc * 16) + d))
        }
    }
}

/// Reinterpret an unsigned 64-bit integer above INT64_MAX as a signed two's-complement i64.
pub fn xa_be_x64_u64_to_i64(u: Val) -> Val {
    if (u > 9223372036854775807) {
        (u - bigint("18446744073709551616"))
    } else {
        u
    }
}

/// Parse a "0x..." hex float bit-pattern literal into a signed 64-bit bit pattern.
pub fn xa_be_x64_parse_hex_i64(s: Val) -> Val {
    xa_be_x64_u64_to_i64(xa_be_x64_parse_hex_loop(s, 2, s.len(), 0))
}

/// Map symbolic IEEE-754 special float literals (+inf, -inf, nan) to their
/// signed 64-bit bit patterns for static f64 boxing and immediate loads.
pub fn xa_be_x64_float_special_bits(s: Val) -> Val {
    let low = string_downcase(s);
    if ((low == "inf") || (low == "+inf")) {
        9218868437227405312
    } else if (low == "-inf") {
        -4503599627370496
    } else if (low == "nan") {
        9221120237041090560
    } else {
        None
    }
}

/// Push vector elements in reverse index order onto the quote-normalizer work stack.
pub fn xa_be_x64_norm_qval_push_vec(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        xa_be_x64_norm_qval_push_vec(v, al_wrap((i - 1)), n, cons(vec![sym("eval"), al_vec_ref(v, i)], stk))
    }
}

/// Convert a compile-time map literal into an association list for quote serialization.
pub fn xa_be_x64_norm_qval_map_alist<Tk, Tv>(ks: Vec<Tk>, m: HashMap<Tk, Tv>, acc: XaBeX64Alist<Tk, Tv>) -> XaBeX64Alist<Tk, Tv> {
    if ks.is_none() {
        reverse(acc)
    } else {
        let k = head(ks);
        xa_be_x64_norm_qval_map_alist(tail(ks), m, cons(cons(k, m.get(k)), acc))
    }
}

/// Iterative stack machine that rewrites maps and vectors inside quoted AIR data
/// into tagged __xa_map_lit / __xa_vec_lit lists consumable by xa-cmod-add-quote.
pub fn xa_be_x64_norm_qval_loop(stk: Val, valstk: Val) -> Val {
    if stk.is_none() {
        if pairp(valstk) {
            head(valstk)
        } else {
            None
        }
    } else {
        let cmd = head(stk);
        let rem = tail(stk);
        let tag = head(cmd);
        if al_eq(tag, sym("eval")) {
            let x = nth(1, cmd);
            if mapp(x) {
                let alist = xa_be_x64_norm_qval_map_alist(map_keys(x), x, None);
                xa_be_x64_norm_qval_loop(cons(vec![sym("eval"), alist], cons(vec![sym("mkmap")], rem)), valstk)
            } else if vecp(x) {
                let n = x.len();
                xa_be_x64_norm_qval_loop(xa_be_x64_norm_qval_push_vec(x, al_wrap((n - 1)), n, cons(vec![sym("mkvec"), n], rem)), valstk)
            } else if pairp(x) {
                xa_be_x64_norm_qval_loop(cons(vec![sym("eval"), head(x)], cons(vec![sym("eval"), tail(x)], cons(vec![sym("mkcons")], rem))), valstk)
            } else {
                xa_be_x64_norm_qval_loop(rem, cons(x, valstk))
            }
        } else if al_eq(tag, sym("mkcons")) {
            let d = head(valstk);
            let a = head(tail(valstk));
            xa_be_x64_norm_qval_loop(rem, cons(cons(a, d), tail(tail(valstk))))
        } else if al_eq(tag, sym("mkmap")) {
            xa_be_x64_norm_qval_loop(rem, cons(cons(sym("__xa_map_lit"), head(valstk)), tail(valstk)))
        } else if al_eq(tag, sym("mkvec")) {
            xa_be_x64_norm_qval_take(nth(1, cmd), rem, valstk, None)
        } else {
            xa_be_x64_norm_qval_loop(rem, valstk)
        }
    }
}

/// Pop k normalized elements off the value stack and wrap them in a __xa_vec_lit form.
pub fn xa_be_x64_norm_qval_take(k: Val, rem: Val, valstk: Val, acc: Val) -> Val {
    if (k <= 0) {
        xa_be_x64_norm_qval_loop(rem, cons(cons(sym("__xa_vec_lit"), acc), valstk))
    } else {
        xa_be_x64_norm_qval_take(al_wrap((k - 1)), rem, tail(valstk), cons(head(valstk), acc))
    }
}

/// Normalize a quoted constant datum (pairs, vectors, maps) for module quote interning.
pub fn xa_be_x64_norm_qval(x: Val) -> Val {
    xa_be_x64_norm_qval_loop(vec![vec![sym("eval"), x]], None)
}

/// Resolve an AIR function name to its x86-64 code label, defaulting to "xfn_<name>".
pub fn xa_be_x64_fn_lbl(fname: Val, fn_lbl_map: Val) -> Val {
    let h = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
    if h.is_none() {
        concat("xfn_", fname)
    } else {
        nth(0, h)
    }
}

/// Resolve a function or __xa_b_ builtin name to its static closure label, keeping
/// builtin closure lookup immune to user-function label map hijacking.
pub fn xa_be_x64_clo_lbl(fname: Val, fn_lbl_map: Val) -> Val {
    if ((fname.len() >= 7) &&
        ((&fname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
        let bi = xa_builtin_info((&fname[7..fname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if (!bi.is_none()) {
            nth(2, bi)
        } else {
            None
        }
    } else {
        let h = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
        if (!h.is_none()) {
            nth(1, h)
        } else {
            let bi = xa_builtin_info(fname);
            if (!bi.is_none()) {
                nth(2, bi)
            } else {
                concat("xclo_", fname)
            }
        }
    }
}

/// Look up a compiled function's declared fixed arity in the function label table, or -1.
pub fn xa_be_x64_fn_arity(fname: Val, fn_lbl_map: Val) -> Val {
    let h = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
    if h.is_none() {
        -1
    } else {
        nth(2, h)
    }
}

/// Return all 25 caller-saved x86-64 registers (9 GPRs + 16 XMMs) clobbered
/// across C/runtime ABI calls.
pub fn xa_be_x64_c_clobbers() -> XaBeX64StrList {
    vec![
        "rax",
        "rcx",
        "rdx",
        "rsi",
        "rdi",
        "r8",
        "r9",
        "r10",
        "r11",
        "xmm0",
        "xmm1",
        "xmm2",
        "xmm3",
        "xmm4",
        "xmm5",
        "xmm6",
        "xmm7",
        "xmm8",
        "xmm9",
        "xmm10",
        "xmm11",
        "xmm12",
        "xmm13",
        "xmm14",
        "xmm15"
    ]
}

/// Identify runtime entry points that use the variadic (argc, argv_ptr) ABI
/// instead of fixed SysV argument registers.
pub fn xa_be_x64_rt_variadic_p(rt_name: String) -> bool {
    (
        (rt_name == "rt_b_vec") ||
        (
            (rt_name == "rt_b_list") ||
            (
                (rt_name == "rt_b_append") ||
                (
                    (rt_name == "rt_b_string_append") ||
                    (
                        (rt_name == "rt_b_print") ||
                        (
                            (rt_name == "rt_b_print_err") ||
                            (
                                (rt_name == "rt_b_funcall") ||
                                (
                                    (rt_name == "rt_b_apply") ||
                                    (
                                        (rt_name == "rt_b_error") ||
                                        (
                                            (rt_name == "rt_b_add") ||
                                            (
                                                (rt_name == "rt_b_sub") ||
                                                (
                                                    (rt_name == "rt_b_mul") ||
                                                    (
                                                        (rt_name == "rt_b_fx_sub_v") ||
                                                        (
                                                            (rt_name == "rt_b_xa_jit_sandbox") ||
                                                            ((rt_name == "rt_b_xa_jit_sandbox_stats") || (rt_name == "rt_b_xa_jit_sandbox_isolated"))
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
}

/// Whitelist runtime routines proven not to trigger GC so call.rt sites can omit
/// safepoint flags and avoid forcing a counted GC frame.
pub fn xa_be_x64_rt_nogc_p(rt_name: String) -> bool {
    (
        (rt_name == "rt_b_fx_add") ||
        (
            (rt_name == "rt_b_fx_sub") ||
            (
                (rt_name == "rt_b_fx_mul") ||
                (
                    (rt_name == "rt_b_fx_div") ||
                    (
                        (rt_name == "rt_b_fx_mod") ||
                        (
                            (rt_name == "rt_b_fx_lt") ||
                            (
                                (rt_name == "rt_b_fx_gt") ||
                                (
                                    (rt_name == "rt_b_fx_le") ||
                                    (
                                        (rt_name == "rt_b_fx_ge") ||
                                        (
                                            (rt_name == "rt_b_fx_eq") ||
                                            (
                                                (rt_name == "rt_b_fxand") ||
                                                (
                                                    (rt_name == "rt_b_fxor") ||
                                                    (
                                                        (rt_name == "rt_b_fxxor") ||
                                                        (
                                                            (rt_name == "rt_b_fxshl") ||
                                                            (
                                                                (rt_name == "rt_b_fxshr") ||
                                                                (
                                                                    (rt_name == "rt_b_fx_sub_v") ||
                                                                    (
                                                                        (rt_name == "rt_b_null") ||
                                                                        (
                                                                            (rt_name == "rt_b_not") ||
                                                                            (
                                                                                (rt_name == "rt_b_pairp") ||
                                                                                (
                                                                                    (rt_name == "rt_b_symbolp") ||
                                                                                    (
                                                                                        (rt_name == "rt_b_stringp") ||
                                                                                        (
                                                                                            (rt_name == "rt_b_numberp") ||
                                                                                            (
                                                                                                (rt_name == "rt_b_functionp") ||
                                                                                                (
                                                                                                    (rt_name == "rt_b_vecp") ||
                                                                                                    (
                                                                                                        (rt_name == "rt_b_mapp") ||
                                                                                                        (
                                                                                                            (rt_name == "rt_b_pidp") ||
                                                                                                            (
                                                                                                                (rt_name == "rt_b_slicep") ||
                                                                                                                (
                                                                                                                    (rt_name == "rt_b_futurep") ||
                                                                                                                    (
                                                                                                                        (rt_name == "rt_b_f64p") ||
                                                                                                                        (
                                                                                                                            (rt_name == "rt_b_f64_vecp") ||
                                                                                                                            (
                                                                                                                                (rt_name == "rt_b_i64_vecp") ||
                                                                                                                                (
                                                                                                                                    (rt_name == "rt_b_f32_vecp") ||
                                                                                                                                    (
                                                                                                                                        (rt_name == "rt_b_i32_vecp") ||
                                                                                                                                        (
                                                                                                                                            (rt_name == "rt_b_u8_vecp") ||
                                                                                                                                            (
                                                                                                                                                (rt_name == "rt_b_eq") ||
                                                                                                                                                (
                                                                                                                                                    (rt_name == "rt_b_equal") ||
                                                                                                                                                    (
                                                                                                                                                        (rt_name == "rt_equal_bool") ||
                                                                                                                                                        (
                                                                                                                                                            (rt_name == "rt_cmp") ||
                                                                                                                                                            (
                                                                                                                                                                (rt_name == "rt_cmp_i") ||
                                                                                                                                                                (
                                                                                                                                                                    (rt_name == "rt_b_len") ||
                                                                                                                                                                    (
                                                                                                                                                                        (rt_name == "rt_b_length") ||
                                                                                                                                                                        (
                                                                                                                                                                            (rt_name == "rt_b_vec_len") ||
                                                                                                                                                                            (
                                                                                                                                                                                (rt_name == "rt_b_string_length") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (rt_name == "rt_b_slice_len") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (rt_name == "rt_b_map_len") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (rt_name == "rt_b_f64_vec_len") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (rt_name == "rt_b_i64_vec_len") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (rt_name == "rt_b_f32_vec_len") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (rt_name == "rt_b_i32_vec_len") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (rt_name == "rt_b_u8_vec_len") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (rt_name == "rt_b_char_code") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (rt_name == "rt_b_char_code_at") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (rt_name == "rt_b_string_eq_at") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (rt_name == "rt_b_string_find") ||
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (rt_name == "rt_b_f64_lt") ||
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (rt_name == "rt_b_f64_gt") ||
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (rt_name == "rt_b_f64_eq") ||
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (rt_name == "rt_b_i32_vec_ref") ||
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (rt_name == "rt_b_u8_vec_ref") ||
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (rt_name == "rt_b_u8_vec_find") ||
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        (rt_name == "rt_b_u8_vec_sum") ||
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            (rt_name == "rt_b_slice_ref") ||
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                (rt_name == "rt_b_slice_eq") ||
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    (rt_name == "rt_slice_chk") ||
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        (rt_name == "rt_map_get_str_range") ||
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            (rt_name == "rt_str_range_eq") ||
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                (rt_name == "rt_b_map_has") ||
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    (rt_name == "rt_b_map_get") ||
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        (rt_name == "rt_b_map_get_raw") ||
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            (rt_name == "rt_b_map_has_raw") ||
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                (rt_name == "rt_b_map_get_sym_raw") ||
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    (rt_name == "rt_b_map_has_sym_raw") ||
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        (rt_name == "rt_b_bytes_byte") ||
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            (rt_name == "rt_b_bytes_u32_at") ||
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                (rt_name == "rt_b_bytes_find_byte") ||
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    (rt_name == "rt_b_bytes_skip_ws") ||
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        (rt_name == "rt_b_unix_close") ||
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            (rt_name == "rt_rem_slot") ||
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                (rt_name == "rt_arena_enter") ||
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    (rt_name == "rt_arena_exit_mv") ||
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        (rt_name == "rt_arena_unwind_to") ||
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            (rt_name == "rt_arena_unwind_to_depth") ||
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                (rt_name == "rt_f64_unbox") ||
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    (rt_name == "rt_val_to_i64") ||
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        (rt_name == "rt_val_to_raw_i64") ||
                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                            (rt_name == "rt_b_recv_stash_take") ||
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                (rt_name == "rt_b_recv_stash_put") ||
                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                    (rt_name == "rt_b_recv_deadline") ||
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        (rt_name == "rt_b_lt") ||
                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                            (rt_name == "rt_b_gt") ||
                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                (rt_name == "rt_b_le") ||
                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                    (rt_name == "rt_b_ge") ||
                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                        (rt_name == "rt_b_num_eq") ||
                                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                                            (rt_name == "rt_b_nth") ||
                                                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                                                (rt_name == "rt_f64_both") ||
                                                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                                                    (rt_name == "rt_big_cmp_abs") ||
                                                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                                                        (rt_name == "rt_el_core") ||
                                                                                                                                                                                                                                                                                                                                                                                                        ((rt_name == "rt_ryu_ent_mv") || (rt_name == "rt_sha256_blocks_shani"))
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
}

/// Lookup table for 0- and 1-argument fixed-arity runtime helpers (delegates >=2 to -2).
pub fn xa_be_x64_rt_fixed_arity_1(rt_name: Val) -> Val {
    if ((rt_name == "rt_b_make_map") ||
        (rt_name == "rt_b_read_line") ||
        (rt_name == "rt_b_cli_args") ||
        (rt_name == "rt_b_sys_argv") ||
        (rt_name == "rt_b_sys_time_ns") ||
        (rt_name == "rt_b_sys_getcwd") ||
        (rt_name == "rt_b_self") ||
        (rt_name == "rt_b_recv") ||
        (rt_name == "rt_b_recv_stash_take") ||
        (rt_name == "rt_arena_enter") ||
        (rt_name == "rt_arena_exit_mv")) {
        0
    } else if ((rt_name == "rt_b_car") ||
        (rt_name == "rt_b_cdr") ||
        (rt_name == "rt_b_cadr") ||
        (rt_name == "rt_b_cddr") ||
        (rt_name == "rt_b_caar") ||
        (rt_name == "rt_b_cdar") ||
        (rt_name == "rt_b_null") ||
        (rt_name == "rt_b_not") ||
        (rt_name == "rt_b_pairp") ||
        (rt_name == "rt_b_symbolp") ||
        (rt_name == "rt_b_stringp") ||
        (rt_name == "rt_b_numberp") ||
        (rt_name == "rt_b_functionp") ||
        (rt_name == "rt_b_vecp") ||
        (rt_name == "rt_b_mapp") ||
        (rt_name == "rt_b_pidp") ||
        (rt_name == "rt_b_slicep") ||
        (rt_name == "rt_b_futurep") ||
        (rt_name == "rt_b_f64p") ||
        (rt_name == "rt_b_f64_vecp") ||
        (rt_name == "rt_b_i64_vecp") ||
        (rt_name == "rt_b_f32_vecp") ||
        (rt_name == "rt_b_i32_vecp") ||
        (rt_name == "rt_b_u8_vecp") ||
        (rt_name == "rt_b_len") ||
        (rt_name == "rt_b_length") ||
        (rt_name == "rt_b_vec_len") ||
        (rt_name == "rt_b_string_length") ||
        (rt_name == "rt_b_slice_len") ||
        (rt_name == "rt_b_map_len") ||
        (rt_name == "rt_b_map_keys") ||
        (rt_name == "rt_b_map_from_pairs") ||
        (rt_name == "rt_b_reverse") ||
        (rt_name == "rt_b_str") ||
        (rt_name == "rt_b_sym") ||
        (rt_name == "rt_b_int") ||
        (rt_name == "rt_b_char_code") ||
        (rt_name == "rt_b_string_downcase") ||
        (rt_name == "rt_b_string_to_symbol") ||
        (rt_name == "rt_b_symbol_to_string") ||
        (rt_name == "rt_b_string_to_number") ||
        (rt_name == "rt_b_number_to_string") ||
        (rt_name == "rt_b_f64") ||
        (rt_name == "rt_b_f64_to_int") ||
        (rt_name == "rt_b_f64_to_str") ||
        (rt_name == "rt_f64_to_str_raw") ||
        (rt_name == "rt_b_f64_sqrt") ||
        (rt_name == "rt_b_format_sexp") ||
        (rt_name == "rt_b_format_program") ||
        (rt_name == "rt_b_parse_lisp") ||
        (rt_name == "rt_b_sha256") ||
        (rt_name == "rt_b_read_file") ||
        (rt_name == "rt_b_mmap_file") ||
        (rt_name == "rt_b_write_stdout") ||
        (rt_name == "rt_b_sys_stat") ||
        (rt_name == "rt_b_sys_lstat") ||
        (rt_name == "rt_b_sys_readlink") ||
        (rt_name == "rt_b_sys_mkdir") ||
        (rt_name == "rt_b_sys_unlink") ||
        (rt_name == "rt_b_sys_readdir") ||
        (rt_name == "rt_b_xa_try") ||
        (rt_name == "rt_b_force") ||
        (rt_name == "rt_b_future") ||
        (rt_name == "rt_b_par_run") ||
        (rt_name == "rt_b_monitor") ||
        (rt_name == "rt_b_recv_timeout") ||
        (rt_name == "rt_b_recv_deadline") ||
        (rt_name == "rt_b_recv_mbox_raw") ||
        (rt_name == "rt_b_recv_stash_put") ||
        (rt_name == "rt_b_unix_listen") ||
        (rt_name == "rt_b_unix_accept") ||
        (rt_name == "rt_b_unix_connect") ||
        (rt_name == "rt_b_unix_read_line") ||
        (rt_name == "rt_b_unix_close") ||
        (rt_name == "rt_b_proc_spawn") ||
        (rt_name == "rt_b_proc_read_line") ||
        (rt_name == "rt_b_proc_wait") ||
        (rt_name == "rt_b_bytes_byte") ||
        (rt_name == "rt_b_bytes_u32") ||
        (rt_name == "rt_b_bytes_u64") ||
        (rt_name == "rt_b_bytes_concat") ||
        (rt_name == "rt_b_slice_to_string") ||
        (rt_name == "rt_b_slice_to_symbol") ||
        (rt_name == "rt_b_f64_vec_from_list") ||
        (rt_name == "rt_b_f64_vec_len") ||
        (rt_name == "rt_b_f64_vec_sum") ||
        (rt_name == "rt_b_i64_vec_from_list") ||
        (rt_name == "rt_b_i64_vec_len") ||
        (rt_name == "rt_b_i64_vec_sum") ||
        (rt_name == "rt_b_f32_vec_from_list") ||
        (rt_name == "rt_b_f32_vec_len") ||
        (rt_name == "rt_b_f32_vec_sum") ||
        (rt_name == "rt_b_i32_vec_from_list") ||
        (rt_name == "rt_b_i32_vec_len") ||
        (rt_name == "rt_b_i32_vec_sum") ||
        (rt_name == "rt_b_u8_vec_from_list") ||
        (rt_name == "rt_b_u8_vec_len") ||
        (rt_name == "rt_b_u8_vec_sum") ||
        (rt_name == "rt_alloc") ||
        (rt_name == "rt_neg") ||
        (rt_name == "rt_arena_exit") ||
        (rt_name == "rt_f64_unbox") ||
        (rt_name == "rt_f64_box") ||
        (rt_name == "rt_f64_box_slow") ||
        (rt_name == "rt_val_to_i64") ||
        (rt_name == "rt_val_to_raw_i64") ||
        (rt_name == "rt_i64_to_val") ||
        (rt_name == "rt_unwind_return") ||
        (rt_name == "rt_fbip_reverse") ||
        (rt_name == "rt_sb_longjmp") ||
        (rt_name == "rt_u64_to_val")) {
        1
    } else {
        xa_be_x64_rt_fixed_arity_2(rt_name)
    }
}

/// Lookup table for 2-, 3-, 4-, and 7-argument fixed-arity runtime helpers, or -1 if unknown.
pub fn xa_be_x64_rt_fixed_arity_2(rt_name: Val) -> Val {
    if ((rt_name == "rt_b_cons") ||
        (rt_name == "rt_b_eq") ||
        (rt_name == "rt_b_equal") ||
        (rt_name == "rt_b_at") ||
        (rt_name == "rt_b_nth") ||
        (rt_name == "rt_b_elt") ||
        (rt_name == "rt_b_assoc") ||
        (rt_name == "rt_b_member") ||
        (rt_name == "rt_b_vec_ref") ||
        (rt_name == "rt_b_map_get") ||
        (rt_name == "rt_b_map_has") ||
        (rt_name == "rt_b_map_del") ||
        (rt_name == "rt_b_map_get_raw") ||
        (rt_name == "rt_b_map_has_raw") ||
        (rt_name == "rt_b_map_get_sym_raw") ||
        (rt_name == "rt_b_map_has_sym_raw") ||
        (rt_name == "rt_b_map_merge") ||
        (rt_name == "rt_b_char_code_at") ||
        (rt_name == "rt_b_string_ref") ||
        (rt_name == "rt_b_string_join") ||
        (rt_name == "rt_b_write_file") ||
        (rt_name == "rt_b_append_file") ||
        (rt_name == "rt_b_write_elf_raw") ||
        (rt_name == "rt_b_make_pid") ||
        (rt_name == "rt_b_spawn") ||
        (rt_name == "rt_b_send") ||
        (rt_name == "rt_b_node_listen") ||
        (rt_name == "rt_b_pmap") ||
        (rt_name == "rt_b_pmap_vec") ||
        (rt_name == "rt_b_sys_rename") ||
        (rt_name == "rt_b_sys_exec") ||
        (rt_name == "rt_b_proc_write") ||
        (rt_name == "rt_b_unix_write") ||
        (rt_name == "rt_b_slice_ref") ||
        (rt_name == "rt_b_slice_eq") ||
        (rt_name == "rt_b_hmac_sha256") ||
        (rt_name == "rt_b_bytes_u32_at") ||
        (rt_name == "rt_b_bytes_u64_at") ||
        (rt_name == "rt_b_bytes_i64_at") ||
        (rt_name == "rt_b_bytes_skip_ws") ||
        (rt_name == "rt_b_bytes_scan_atom") ||
        (rt_name == "rt_b_fx_add") ||
        (rt_name == "rt_b_fx_sub") ||
        (rt_name == "rt_b_fx_mul") ||
        (rt_name == "rt_b_fx_div") ||
        (rt_name == "rt_b_fx_mod") ||
        (rt_name == "rt_b_fx_lt") ||
        (rt_name == "rt_b_fx_gt") ||
        (rt_name == "rt_b_fx_le") ||
        (rt_name == "rt_b_fx_ge") ||
        (rt_name == "rt_b_fx_eq") ||
        (rt_name == "rt_b_fxand") ||
        (rt_name == "rt_b_fxor") ||
        (rt_name == "rt_b_fxxor") ||
        (rt_name == "rt_b_fxshl") ||
        (rt_name == "rt_b_fxshr") ||
        (rt_name == "rt_b_lt") ||
        (rt_name == "rt_b_gt") ||
        (rt_name == "rt_b_le") ||
        (rt_name == "rt_b_ge") ||
        (rt_name == "rt_b_num_eq") ||
        (rt_name == "rt_b_f64_add") ||
        (rt_name == "rt_b_f64_sub") ||
        (rt_name == "rt_b_f64_mul") ||
        (rt_name == "rt_b_f64_div") ||
        (rt_name == "rt_b_f64_lt") ||
        (rt_name == "rt_b_f64_gt") ||
        (rt_name == "rt_b_f64_eq") ||
        (rt_name == "rt_b_f64_vec_ref") ||
        (rt_name == "rt_b_f64_vec_dot") ||
        (rt_name == "rt_b_f64_vec_add") ||
        (rt_name == "rt_b_f64_vec_mul") ||
        (rt_name == "rt_b_f64_vec_scale") ||
        (rt_name == "rt_b_i64_vec_make") ||
        (rt_name == "rt_b_i64_vec_ref") ||
        (rt_name == "rt_b_f32_vec_make") ||
        (rt_name == "rt_b_f32_vec_ref") ||
        (rt_name == "rt_b_f32_vec_dot") ||
        (rt_name == "rt_b_f32_vec_add") ||
        (rt_name == "rt_b_f32_vec_scale") ||
        (rt_name == "rt_b_i32_vec_make") ||
        (rt_name == "rt_b_i32_vec_ref") ||
        (rt_name == "rt_b_i32_vec_add") ||
        (rt_name == "rt_b_i32_vec_dot") ||
        (rt_name == "rt_b_u8_vec_make") ||
        (rt_name == "rt_b_u8_vec_ref") ||
        (rt_name == "rt_add2") ||
        (rt_name == "rt_sub2") ||
        (rt_name == "rt_mul2") ||
        (rt_name == "rt_div2") ||
        (rt_name == "rt_mod2") ||
        (rt_name == "rt_cmp") ||
        (rt_name == "rt_cmp_i") ||
        (rt_name == "rt_equal_bool") ||
        (rt_name == "rt_str_append2") ||
        (rt_name == "rt_rem_slot") ||
        (rt_name == "rt_arena_unwind_to") ||
        (rt_name == "rt_arena_unwind_to_depth") ||
        (rt_name == "rt_vref_f64s") ||
        (rt_name == "rt_vref_i64s") ||
        (rt_name == "rt_cstr_to_num") ||
        (rt_name == "rt_call_clo_vec")) {
        2
    } else if ((rt_name == "rt_b_vec_set") ||
        (rt_name == "rt_b_map_put") ||
        (rt_name == "rt_b_put") ||
        (rt_name == "rt_b_substring") ||
        (rt_name == "rt_b_string_eq_at") ||
        (rt_name == "rt_b_string_find") ||
        (rt_name == "rt_b_slice") ||
        (rt_name == "rt_b_node_connect") ||
        (rt_name == "rt_b_xa_jit_call") ||
        (rt_name == "rt_b_bytes_patch_u32") ||
        (rt_name == "rt_b_bytes_write_file") ||
        (rt_name == "rt_b_bytes_find_byte") ||
        (rt_name == "rt_b_unix_read_line_bounded") ||
        (rt_name == "rt_b_unix_write_bounded") ||
        (rt_name == "rt_b_f64_vec_axpy") ||
        (rt_name == "rt_b_f64_vec_set") ||
        (rt_name == "rt_b_i64_vec_set") ||
        (rt_name == "rt_b_f32_vec_set") ||
        (rt_name == "rt_b_i32_vec_set") ||
        (rt_name == "rt_b_u8_vec_set") ||
        (rt_name == "rt_b_u8_vec_find") ||
        (rt_name == "rt_call_clo") ||
        (rt_name == "rt_fbip_vec_set") ||
        (rt_name == "rt_fbip_map_put") ||
        (rt_name == "rt_slice_chk") ||
        (rt_name == "rt_str_range_to_str") ||
        (rt_name == "rt_str_range_to_sym") ||
        (rt_name == "rt_sha256_blocks_shani")) {
        3
    } else if ((rt_name == "rt_b_pfold") ||
        (rt_name == "rt_alloc_clo") ||
        (rt_name == "rt_map_get_str_range") ||
        (rt_name == "rt_str_range_eq") ||
        (rt_name == "rt_clone_thread")) {
        4
    } else if (rt_name == "rt_jit_invoke_tramp") {
        7
    } else {
        -1
    }
}

/// Build the runtime ABI descriptor (name, arity, variadic-p, gc-p, clobbers, kind)
/// driving MIR safepoint flags and call.rt / tailcall.rt lowering.
pub fn xa_be_x64_rt_abi(rt_name: Val) -> Val {
    let var_p = xa_be_x64_rt_variadic_p(rt_name);
    let arity = (if al_truthy(var_p) { -1 } else { xa_be_x64_rt_fixed_arity_1(rt_name) });
    let gc_p = (!al_truthy(xa_be_x64_rt_nogc_p(rt_name)));
    let clobs = xa_be_x64_c_clobbers();
    let kind = (if al_truthy(var_p) { sym("variadic") } else { sym("fixed") });
    vec![rt_name, arity, var_p, gc_p, clobs, kind]
}

/// Map an x86-64 GPR name ("rax".."r15") to its hardware encoding index 0..15, or -1.
pub fn xa_be_x64_gpr_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if (n == 3) {
            if (!(al_at(rname, 0) == 114)) {
                -1
            } else {
                match al_at(rname, 1) {
                    97 => {
                        if (al_at(rname, 2) == 120) {
                            0
                        } else {
                            -1
                        }
                    }
                    99 => {
                        if (al_at(rname, 2) == 120) {
                            1
                        } else {
                            -1
                        }
                    }
                    100 => {
                        match al_at(rname, 2) {
                            120 => {
                                2
                            }
                            105 => {
                                7
                            }
                            _ => {
                                -1
                            }
                        }
                    }
                    98 => {
                        match al_at(rname, 2) {
                            120 => {
                                3
                            }
                            112 => {
                                5
                            }
                            _ => {
                                -1
                            }
                        }
                    }
                    115 => {
                        match al_at(rname, 2) {
                            112 => {
                                4
                            }
                            105 => {
                                6
                            }
                            _ => {
                                -1
                            }
                        }
                    }
                    49 => {
                        let c2 = al_at(rname, 2);
                        if ((c2 >= 48) && (c2 <= 53)) {
                            al_wrap((10 + al_wrap((c2 - 48))))
                        } else {
                            -1
                        }
                    }
                    _ => {
                        -1
                    }
                }
            }
        } else if (n == 2) {
            if (!(al_at(rname, 0) == 114)) {
                -1
            } else {
                match al_at(rname, 1) {
                    56 => {
                        8
                    }
                    57 => {
                        9
                    }
                    _ => {
                        -1
                    }
                }
            }
        } else {
            -1
        }
    }
}

/// Map an x86-64 XMM register name ("xmm0".."xmm15") to its index 0..15, or -1.
pub fn xa_be_x64_xmm_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if ((n == 4) && (al_at(rname, 0) == 120) && (al_at(rname, 1) == 109) && (al_at(rname, 2) == 109)) {
            let c3 = al_at(rname, 3);
            if ((c3 >= 48) && (c3 <= 57)) {
                al_wrap((c3 - 48))
            } else {
                -1
            }
        } else if ((n == 5) &&
            (al_at(rname, 0) == 120) &&
            (al_at(rname, 1) == 109) &&
            (al_at(rname, 2) == 109) &&
            (al_at(rname, 3) == 49)) {
            let c4 = al_at(rname, 4);
            if ((c4 >= 48) && (c4 <= 53)) {
                al_wrap((10 + al_wrap((c4 - 48))))
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Parse a 256-bit "ymmN" edge-copy location name (tagged by `xa-be-x64-ymm-loc` for 32-byte vector vregs) to its
/// register id, or -1.
pub fn xa_be_x64_ymm_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if ((n == 4) && (al_at(rname, 0) == 121) && (al_at(rname, 1) == 109) && (al_at(rname, 2) == 109)) {
            let c3 = al_at(rname, 3);
            if ((c3 >= 48) && (c3 <= 57)) {
                al_wrap((c3 - 48))
            } else {
                -1
            }
        } else if ((n == 5) &&
            (al_at(rname, 0) == 121) &&
            (al_at(rname, 1) == 109) &&
            (al_at(rname, 2) == 109) &&
            (al_at(rname, 3) == 49)) {
            let c4 = al_at(rname, 4);
            if ((c4 >= 48) && (c4 <= 53)) {
                al_wrap((10 + al_wrap((c4 - 48))))
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Retag an XMM register location of a 32-byte vector vreg as "ymmN" so parallel copies move all 256 bits; a
/// 256-bit vector is never spilled (its 16-byte slots cannot hold it), so any other location fails closed.
pub fn xa_be_x64_ymm_loc(loc: Val) -> Val {
    let xid = xa_be_x64_xmm_id(loc);
    if (xid >= 0) {
        concat("ymm", xid.to_string())
    } else {
        panic!("{}", concat("x64 SIMD: 256-bit vector not register-resident at a block edge: ", format_sexp(loc)));
    }
}

/// Frame descriptor:
/// (vec 'x64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
///      stage-start saved-roots-regs saved-raw-offs raw-off-map
///      tmp0-off tmp1-off tmp2-off tmp3-off raw-sub total-frame-bytes vrep-m has-simd live-m
///      prof-fid prof-off alloca-base alloca-map
///      pos-after-prof top-used xloc-map)
/// Frame accessor: whether the prologue emits a GC-scanned counted slot header.
pub fn xa_be_x64_fr_counted_p(fr: Val) -> Val {
    al_at(fr, 1)
}

/// Frame accessor: whether the function omits push rbp / mov rbp, rsp completely.
pub fn xa_be_x64_fr_frameless_p(fr: Val) -> Val {
    al_at(fr, 2)
}

/// Frame accessor: count of RA-assigned GC spill slots plus saved callee-root slots.
pub fn xa_be_x64_fr_n_gc_ra(fr: Val) -> Val {
    al_at(fr, 3)
}

/// Frame accessor: peak GC-rooted call/closure/arena staging slots needed in this function.
pub fn xa_be_x64_fr_max_stage(fr: Val) -> Val {
    al_at(fr, 4)
}

/// Frame accessor: total GC-scanned qwords pushed below rbp (RA GC slots + staging slots).
pub fn xa_be_x64_fr_n_tot(fr: Val) -> Val {
    al_at(fr, 5)
}

/// Frame accessor: starting GC-slot index of the reusable call/closure staging area.
pub fn xa_be_x64_fr_stage_start(fr: Val) -> Val {
    al_at(fr, 6)
}

/// Frame accessor: ordered list of callee-saved root GPR names preserved across the call.
pub fn xa_be_x64_fr_saved_roots(fr: Val) -> Val {
    al_at(fr, 7)
}

/// Frame accessor: (reg . rbp-disp) pairs for saving callee-saved roots in uncounted frames.
pub fn xa_be_x64_fr_saved_raw_offs(fr: Val) -> Val {
    al_at(fr, 8)
}

/// Frame accessor: map from RA raw/SIMD spill slot index to negative rbp byte displacement.
pub fn xa_be_x64_fr_raw_map(fr: Val) -> Val {
    al_at(fr, 9)
}

/// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp0.
pub fn xa_be_x64_fr_tmp0(fr: Val) -> Val {
    al_at(fr, 10)
}

/// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp1.
pub fn xa_be_x64_fr_tmp1(fr: Val) -> Val {
    al_at(fr, 11)
}

/// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp2.
pub fn xa_be_x64_fr_tmp2(fr: Val) -> Val {
    al_at(fr, 12)
}

/// Frame accessor: rbp offset of 16B-aligned backend scratch region tmp3.
pub fn xa_be_x64_fr_tmp3(fr: Val) -> Val {
    al_at(fr, 13)
}

/// Frame accessor: bytes to subtract from rsp below the pushed GC header+slots.
pub fn xa_be_x64_fr_raw_sub(fr: Val) -> Val {
    al_at(fr, 14)
}

/// Frame accessor: total 16B-aligned frame bytes allocated below saved rbp.
pub fn xa_be_x64_fr_tot_bytes(fr: Val) -> Val {
    al_at(fr, 15)
}

/// Frame accessor: map from vreg id to normalized representation (e.g. "simd", "f64", "val").
pub fn xa_be_x64_fr_vrep_m(fr: Val) -> Val {
    al_at(fr, 16)
}

/// Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte XMM save/restore.
pub fn xa_be_x64_fr_has_simd(fr: Val) -> Val {
    al_at(fr, 17)
}

/// Frame accessor: set of vreg ids with non-negative live intervals (filters dead defs/params).
pub fn xa_be_x64_fr_live_m(fr: Val) -> Val {
    al_at(fr, 18)
}

/// Frame accessor: numeric profiler function id from (prof-fid N), or nil when unprofiled.
pub fn xa_be_x64_fr_prof_fid(fr: Val) -> Val {
    al_at(fr, 19)
}

/// Frame accessor: rbp offset of the 8-byte RDTSC entry timestamp slot when profiling is enabled.
pub fn xa_be_x64_fr_prof_off(fr: Val) -> Val {
    al_at(fr, 20)
}

/// Frame accessor: lowest negative rbp displacement anchoring l.alloca raw stack buffers.
pub fn xa_be_x64_fr_alloca_base(fr: Val) -> Val {
    al_at(fr, 21)
}

/// Frame accessor: map from l.alloca destination vreg name to byte offset from alloca-base.
pub fn xa_be_x64_fr_alloca_map(fr: Val) -> Val {
    al_at(fr, 22)
}

/// Frame accessor: frame byte offset immediately after the optional profiler timestamp slot.
pub fn xa_be_x64_fr_pos_after_prof(fr: Val) -> Val {
    al_at(fr, 23)
}

/// Frame accessor: total bytes occupied by GC header and slots above the raw frame area.
pub fn xa_be_x64_fr_top_used(fr: Val) -> Val {
    al_at(fr, 24)
}

/// Frame accessor: pre-resolved map from AIR vreg name directly to its concrete x86-64 operand.
pub fn xa_be_x64_fr_xloc_map(fr: Val) -> Val {
    al_at(fr, 25)
}

/// Test whether an AIR attribute list carries a truthy boolean flag (bare or (key val)).
pub fn xa_be_x64_attr_flag_p(attrs: Val, key: Val) -> Val {
    let h = xa_air_v_get_attr(attrs, key);
    if h.is_none() {
        xa_air_v_has_attr_p(attrs, key)
    } else {
        (!tail(h).is_none())
    }
}

/// True when operand `op` is a vreg defined by `l.shl x k` with a constant 3 <= k < 64: its low three bits are
/// already zero, so an `l.fix.word` tag mask on it is a no-op.
pub fn xa_be_x64_op_shl3_p(op: Val, air_fn: Val) -> Val {
    if (!(al_eq(xa_air_v_op_tag(op), sym("var")))) {
        None
    } else {
        let ve = xa_air_v_val_entry(xa_air_v_op_arg1(op), xa_air_fn_valtbl(air_fn));
        if (ve.is_none() ||
            (!((nth(5, ve)).to_string() == "l.shl")) ||
            (!(numberp(nth(3, ve)))) ||
            (!(numberp(nth(4, ve)))) ||
            (nth(3, ve) < 0) ||
            (nth(4, ve) < 0) ||
            (nth(3, ve) >= xa_air_v_nblks(xa_air_fn_blocks(air_fn)))) {
            None
        } else {
            let blk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), nth(3, ve));
            let insts = xa_air_blk_insts(blk);
            let dins = (if (nth(4, ve) < xa_air_v_ninsts(insts)) { xa_air_v_inst_at(insts, nth(4, ve)) } else { None });
            let dds = (if dins.is_none() { None } else { xa_air_inst_dsts(dins) });
            let a = (if dins.is_none() { None } else { xa_air_inst_args(dins) });
            (
                (!dins.is_none()) &&
                (
                    (xa_air_inst_op(dins).to_string() == "l.shl") &&
                    (
                        pairp(dds) &&
                        (
                            tail(dds).is_none() &&
                            (
                                (xa_air_v_dst_name(head(dds)) == xa_air_v_op_arg1(op)) &&
                                (
                                    (xa_air_v_dst_type(head(dds)).to_string() == "i64") &&
                                    (
                                        pairp(a) &&
                                        (
                                            pairp(tail(a)) &&
                                            (
                                                al_eq(xa_air_v_op_tag(nth(1, a)), sym("imm-i")) &&
                                                (
                                                    numberp(xa_air_v_op_arg1(nth(1, a))) &&
                                                    ((xa_air_v_op_arg1(nth(1, a)) >= 3) && (xa_air_v_op_arg1(nth(1, a)) < 64))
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
        }
    }
}

/// Verify all switch arm keys are fixnum-sized integers and find their [min, max] bounds.
pub fn xa_be_x64_switch_jtbl_scan(arms: Val, scrut_val_p: Val, mn: Val, mx: Val, n: Val) -> Val {
    if arms.is_none() {
        vec![n, mn, mx]
    } else {
        let key = xa_air_v_op_arg1(head(arms));
        if ((!numberp(key)) || f64p(key) || (!al_truthy(xa_be_x64_fixnum_fits(key)))) {
            None
        } else {
            let nmn = (if (mn.is_none() || (key < mn)) { key } else { mn });
            let nmx = (if (mx.is_none() || (key > mx)) { key } else { mx });
            xa_be_x64_switch_jtbl_scan(tail(arms), scrut_val_p, nmn, nmx, al_wrap((n + 1)))
        }
    }
}

/// Decide whether a switch terminator qualifies for dense jump-table lowering
/// (>=4 integer arms, span <= 256, density <= 2*n + 8) and extract its dispatch descriptor.
pub fn xa_be_x64_switch_jtbl_info(args: Val, valtbl: Val) -> Val {
    if (!pairp(args)) {
        None
    } else {
        let op_scrut = head(args);
        let sty = xa_air_v_op_type(op_scrut, valtbl);
        let scrut_val_p = xa_air_v_type_is_p(sty, "val");
        let rev_rest = reverse(tail(args));
        let def_bref = head(rev_rest);
        let arms = reverse(tail(rev_rest));
        let sc = xa_be_x64_switch_jtbl_scan(arms, scrut_val_p, None, None, 0);
        if sc.is_none() {
            None
        } else {
            let n = nth(0, sc);
            let mn = nth(1, sc);
            let mx = nth(2, sc);
            let span = ((mx - mn) + 1);
            if ((n >= 4) && (span > 0) && (span <= 256) && (span <= (al_wrap((2 * n)) + 8))) {
                vec![op_scrut, scrut_val_p, mn, span, arms, def_bref]
            } else {
                None
            }
        }
    }
}

/// Scan allocated vregs to find the highest raw-slot index and mark which slots hold 16B SIMD values.
pub fn xa_be_x64_scan_raw_slots(vregs: Val, i: Val, n: Val, loc_map: Val, simd_m: Val, max_idx: Val) -> Val {
    if (i >= n) {
        cons(simd_m, max_idx)
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = xa_air_ra_vreg_id(vr);
        let rep = xa_air_ra_vreg_rep(vr);
        let loc = loc_map.get(vid);
        if ((!loc.is_none()) && al_truthy(xa_air_ra_raw_slot_p(loc))) {
            let sidx = nth(1, loc);
            let nmax = (if (sidx > max_idx) { sidx } else { max_idx });
            let nsm = (if (rep == "simd") { map_put(simd_m, sidx, true) } else { simd_m });
            xa_be_x64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, nsm, nmax)
        } else {
            xa_be_x64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, simd_m, max_idx)
        }
    }
}

/// Detect whether any MIR vreg has "simd" representation so XMM helpers preserve full 128-bit lanes.
pub fn xa_be_x64_vregs_has_simd_p(vregs: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if (xa_air_ra_vreg_rep(al_vec_ref(vregs, i)) == "simd") {
        true
    } else {
        xa_be_x64_vregs_has_simd_p(vregs, al_wrap((i + 1)), n)
    }
}

/// Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
pub fn xa_be_x64_split_raw_slots(i: i64, max_idx: i64, simd_m: Val, s16_acc: XaBeX64I64List, s8_acc: XaBeX64I64List) -> (XaBeX64I64List, XaBeX64I64List) {
    if (i > max_idx) {
        cons(reverse(s16_acc), reverse(s8_acc))
    } else if simd_m.contains_key(i) {
        xa_be_x64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, cons(i, s16_acc), s8_acc)
    } else {
        xa_be_x64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, s16_acc, cons(i, s8_acc))
    }
}

/// Assign 16-byte-aligned negative rbp offsets to each SIMD raw spill slot.
pub fn xa_be_x64_map_16b_slots(slots: XaBeX64I64List, base_pos: i64, m: XaBeX64SlotMap) -> XaBeX64SlotMap {
    if slots.is_none() {
        m
    } else {
        let npos = al_wrap((base_pos + 16));
        xa_be_x64_map_16b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))
    }
}

/// Assign 8-byte negative rbp offsets to each scalar raw spill slot.
pub fn xa_be_x64_map_8b_slots(slots: XaBeX64I64List, base_pos: i64, m: XaBeX64SlotMap) -> XaBeX64SlotMap {
    if slots.is_none() {
        m
    } else {
        let npos = al_wrap((base_pos + 8));
        xa_be_x64_map_8b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))
    }
}

/// Unwrap RA saved-root entries into a plain list of callee-saved GPR names.
pub fn xa_be_x64_extract_root_regs(saved_roots: Val, acc: XaBeX64StrList) -> XaBeX64StrList {
    if saved_roots.is_none() {
        reverse(acc)
    } else {
        let it = head(saved_roots);
        let r = (if pairp(it) { tail(it) } else { it });
        xa_be_x64_extract_root_regs(tail(saved_roots), cons(r, acc))
    }
}

/// Assign 8-byte negative rbp save offsets for callee-saved roots in uncounted frames.
pub fn xa_be_x64_map_saved_regs(regs: XaBeX64StrList, base_pos: i64, acc: XaBeX64RegOffList) -> XaBeX64RegOffList {
    if regs.is_none() {
        reverse(acc)
    } else {
        let npos = al_wrap((base_pos + 8));
        xa_be_x64_map_saved_regs(tail(regs), npos, cons(cons(head(regs), al_wrap((0 - npos))), acc))
    }
}

/// Count GPR versus FP/SIMD function parameters to detect SysV register overflow (>6 GPR or >8 XMM).
pub fn xa_be_x64_count_params_kinds(params: Val, gcnt: i64, fcnt: i64) -> XaBeX64I64Pair {
    if params.is_none() {
        cons(gcnt, fcnt)
    } else {
        let pty = xa_air_v_param_type(head(params));
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if pty.is_none() { "val" } else { pty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_x64_count_params_kinds(tail(params), gcnt, al_wrap((fcnt + 1)))
        } else {
            xa_be_x64_count_params_kinds(tail(params), al_wrap((gcnt + 1)), fcnt)
        }
    }
}

/// Count GPR versus FP/SIMD call arguments to detect extra-arg staging needs.
pub fn xa_be_x64_count_args_kinds(args: Val, gcnt: i64, fcnt: i64, valtbl: Val) -> XaBeX64I64Pair {
    if args.is_none() {
        cons(gcnt, fcnt)
    } else {
        let oty = xa_air_v_op_type(head(args), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_x64_count_args_kinds(tail(args), gcnt, al_wrap((fcnt + 1)), valtbl)
        } else {
            xa_be_x64_count_args_kinds(tail(args), al_wrap((gcnt + 1)), fcnt, valtbl)
        }
    }
}

/// Return true if a call's arguments exceed x86-64's 6 GPR or 8 XMM argument registers.
pub fn xa_be_x64_extra_args_need_p(args: Val, valtbl: Val) -> Val {
    let kc = xa_be_x64_count_args_kinds(args, 0, 0, valtbl);
    ((head(kc) > 6) || (tail(kc) > 8))
}

/// Check whether a resolved parallel-copy sequence touches frame-relative scratch slots.
pub fn xa_be_x64_movs_need_tmp_p(movs: Val) -> Val {
    if movs.is_none() {
        None
    } else if al_truthy({
        let d = nth(1, head(movs));
        let s = nth(2, head(movs));
        (
            (
                pairp(d) &&
                (
                    al_eq(head(d), sym("scratch-slot")) ||
                    (
                        al_eq(head(d), sym("fp-tmp")) ||
                        (
                            al_eq(head(d), sym("fp-tmp2")) ||
                            (
                                al_eq(head(d), sym("simd-tmp")) ||
                                (al_eq(head(d), sym("simd-tmp2")) || al_eq(head(d), sym("ymm-tmp")))
                            )
                        )
                    )
                )
            ) ||
            (
                pairp(s) &&
                (
                    al_eq(head(s), sym("scratch-slot")) ||
                    (
                        al_eq(head(s), sym("fp-tmp")) ||
                        (
                            al_eq(head(s), sym("fp-tmp2")) ||
                            (
                                al_eq(head(s), sym("simd-tmp")) ||
                                (al_eq(head(s), sym("simd-tmp2")) || al_eq(head(s), sym("ymm-tmp")))
                            )
                        )
                    )
                )
            )
        )
    }) {
        true
    } else {
        xa_be_x64_movs_need_tmp_p(tail(movs))
    }
}

/// Check whether any RA-generated parallel copy in the function requires frame scratch slots.
pub fn xa_be_x64_parcopies_need_tmp_p(pcs: Val) -> Val {
    if pcs.is_none() {
        None
    } else if al_truthy(xa_be_x64_movs_need_tmp_p(nth(2, head(pcs)))) {
        true
    } else {
        xa_be_x64_parcopies_need_tmp_p(tail(pcs))
    }
}

/// Scan all blocks to determine if any instruction or terminator can invoke a runtime/callee
/// (disqualifying frameless leaf emission).
pub fn xa_be_x64_fn_has_any_call_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let term = xa_air_blk_term(blk);
        let tm_op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        if (al_truthy(xa_be_x64_insts_have_call_p(insts, 0, ni)) ||
            (tm_op == "tailcall.clo") ||
            (tm_op == "tailcall.rt") ||
            (tm_op == "h.catch-ret") ||
            ((tm_op == "trap") &&
                pairp(xa_air_term_args(term)) &&
                (xa_air_v_op_arg1(head(xa_air_term_args(term))).to_string() == "user"))) {
            true
        } else {
            xa_be_x64_fn_has_any_call_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Check whether a block's instruction vector contains any call, allocation, WB, arena, catch, or memset op.
pub fn xa_be_x64_insts_have_call_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        if ((op == "call") ||
            (op == "call.u") ||
            (op == "call.clo") ||
            (op == "call.rt") ||
            (op == "h.mv.call") ||
            (op == "l.alloc") ||
            (op == "l.alloc.fill") ||
            (op == "l.store.wb") ||
            (op == "h.arena.enter") ||
            (op == "h.arena.exit") ||
            (op == "h.catch.enter") ||
            (op == "l.memset") ||
            ((op == "h.clo.new") && (xa_list_len(args) > 1))) {
            true
        } else {
            xa_be_x64_insts_have_call_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Compute how many GC-rooted staging qwords one instruction needs across a safepoint
/// (closure/variadic argv, multi-value arena exit, closure env capture, or alloc.fill).
pub fn xa_be_x64_inst_stage_need(ins: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    if ((op == "call.clo") || (op == "h.mv.call")) {
        xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
    } else if (op == "call.rt") {
        let rt_name = xa_air_v_callee_name(args);
        if (stringp(rt_name) && al_truthy(xa_be_x64_rt_variadic_p(rt_name))) {
            xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
        } else {
            0
        }
    } else if (op == "h.arena.exit") {
        if (xa_list_len(dsts) > 1) {
            xa_list_len(args)
        } else {
            0
        }
    } else if ((op == "h.clo.new") && (xa_list_len(args) > 1)) {
        xa_list_len(args)
    } else if (op == "l.alloc.fill") {
        1
    } else {
        0
    }
}

/// Compute GC-rooted staging qwords required by tailcall.clo, variadic tailcall.rt, or user trap.
pub fn xa_be_x64_term_stage_need(term: Val) -> Val {
    if term.is_none() {
        0
    } else {
        let op = xa_air_term_op(term).to_string();
        let args = xa_air_term_args(term);
        if (op == "tailcall.clo") {
            xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
        } else if (op == "tailcall.rt") {
            let rt_name = xa_air_v_callee_name(args);
            if (stringp(rt_name) && al_truthy(xa_be_x64_rt_variadic_p(rt_name))) {
                xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
            } else {
                0
            }
        } else if (op == "trap") {
            if (pairp(args) && (xa_air_v_op_arg1(head(args)).to_string() == "user")) {
                xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Compute the maximum staging slot requirement across a single block's instructions.
pub fn xa_be_x64_blk_max_stage(insts: Val, i: Val, n: Val, mx: Val) -> Val {
    if (i >= n) {
        mx
    } else {
        let need = xa_be_x64_inst_stage_need(xa_air_v_inst_at(insts, i));
        xa_be_x64_blk_max_stage(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need))
    }
}

/// Conservatively detect instructions whose lowering may spill a register to [rbp+tmp0..tmp3].
pub fn xa_be_x64_inst_may_use_tmp_p(ins: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    (
        (op == "l.bswap") ||
        (
            (op == "l.rotr32") ||
            (
                (op == "l.cpu.has") ||
                (
                    (op == "l.fence") ||
                    (
                        (op == "l.sys") ||
                        (
                            (op == "l.xchg") ||
                            (
                                (op == "l.xadd") ||
                                (
                                    (op == "l.cas") ||
                                    (
                                        (op == "l.fma") ||
                                        (
                                            (op == "l.fsqrt") ||
                                            (
                                                (op == "l.fadd") ||
                                                (
                                                    (op == "l.fsub") ||
                                                    (
                                                        (op == "l.fmul") ||
                                                        (
                                                            (op == "l.fdiv") ||
                                                            (
                                                                (op == "l.fcmp") ||
                                                                (
                                                                    (op == "l.cvt.i64.f64") ||
                                                                    (
                                                                        (op == "l.cvt.f64.i64") ||
                                                                        (
                                                                            (op == "l.cvt.f32.f64") ||
                                                                            (
                                                                                (op == "l.cvt.f64.f32") ||
                                                                                (
                                                                                    (op == "l.shl") ||
                                                                                    (
                                                                                        (op == "l.shr") ||
                                                                                        (
                                                                                            (op == "l.sar") ||
                                                                                            (
                                                                                                (op == "l.add.ovf") ||
                                                                                                (
                                                                                                    (op == "l.sub.ovf") ||
                                                                                                    (
                                                                                                        (op == "l.mul.ovf") ||
                                                                                                        (
                                                                                                            (op == "l.add.c") ||
                                                                                                            (
                                                                                                                (op == "l.sub.c") ||
                                                                                                                (
                                                                                                                    (op == "l.load") ||
                                                                                                                    (
                                                                                                                        (op == "l.load.imm") ||
                                                                                                                        (
                                                                                                                            (op == "l.load.vol") ||
                                                                                                                            (
                                                                                                                                (op == "l.load.acq") ||
                                                                                                                                (
                                                                                                                                    (op == "l.load.sc") ||
                                                                                                                                    (
                                                                                                                                        (op == "l.loadx") ||
                                                                                                                                        (
                                                                                                                                            (op == "l.store") ||
                                                                                                                                            (
                                                                                                                                                (op == "l.store.rel") ||
                                                                                                                                                (
                                                                                                                                                    (op == "l.store.sc") ||
                                                                                                                                                    (
                                                                                                                                                        (op == "l.storex") ||
                                                                                                                                                        (
                                                                                                                                                            (op == "l.tc.load") ||
                                                                                                                                                            (
                                                                                                                                                                (op == "l.tc.store") ||
                                                                                                                                                                (
                                                                                                                                                                    (op == "v.load") ||
                                                                                                                                                                    (
                                                                                                                                                                        (op == "v.store") ||
                                                                                                                                                                        (
                                                                                                                                                                            (op == "v.add") ||
                                                                                                                                                                            (
                                                                                                                                                                                (op == "v.mul") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (op == "v.fma") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (op == "v.cmpeq") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (op == "v.movemask") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (op == "v.broadcast") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (op == "v.reduce") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (op == "l.eq") ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (op == "l.ne") ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (op == "l.lt") ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (op == "l.le") ||
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (op == "l.gt") ||
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (op == "l.ge") ||
                                                                                                                                                                                                                            ((op == "l.ult") || ((op == "l.ule") || ((op == "l.ugt") || (op == "l.uge"))))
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
                )
            )
        )
    )
}

/// Conservatively detect terminators (multi-arg tailcalls, jump-table switches, MV ret)
/// that may require rbp-relative scratch slots.
pub fn xa_be_x64_term_may_use_tmp_p(tm: Val, valtbl: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        al_or(
            if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
                if pairp(args) {
                    {
                        let kc = xa_be_x64_count_args_kinds(tail(args), 0, 0, valtbl);
                        ((head(kc) > 6) || (tail(kc) >= 2))
                    }
                } else {
                    None
                }
            } else {
                None
            },
            || (
                (
                    (op == "switch") &&
                    (
                        pairp(args) &&
                        (
                            (!(al_eq(xa_air_v_op_tag(head(args)), sym("var")))) ||
                            (!(xa_be_x64_switch_jtbl_info(args, valtbl)).is_none())
                        )
                    )
                ) ||
                ((op == "ret") && (xa_list_len(args) > 1))
            )
        )
    }
}

/// Check whether any instruction in a block may use frame scratch slots.
pub fn xa_be_x64_blk_uses_tmp_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(xa_be_x64_inst_may_use_tmp_p(xa_air_v_inst_at(insts, i))) {
        true
    } else {
        xa_be_x64_blk_uses_tmp_p(insts, al_wrap((i + 1)), n)
    }
}

/// Check whether any block or terminator in a function may require rbp-relative scratch slots.
pub fn xa_be_x64_fn_uses_tmp_p(blks: Val, i: Val, n: Val, valtbl: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        if (al_truthy(xa_be_x64_blk_uses_tmp_p(insts, 0, xa_air_v_ninsts(insts))) ||
            al_truthy(xa_be_x64_term_may_use_tmp_p(xa_air_blk_term(blk), valtbl))) {
            true
        } else {
            xa_be_x64_fn_uses_tmp_p(blks, al_wrap((i + 1)), n, valtbl)
        }
    }
}

/// Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
pub fn xa_be_x64_fn_max_stage(blks: Val, i: Val, n: Val, mx: Val) -> Val {
    if (i >= n) {
        mx
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_be_x64_blk_max_stage(insts, 0, xa_air_v_ninsts(insts), mx);
        let m2 = xa_be_x64_term_stage_need(xa_air_blk_term(blk));
        xa_be_x64_fn_max_stage(blks, al_wrap((i + 1)), n, xa_be_x64_max2(m1, m2))
    }
}

/// Single-pass scan for (cons max-stage has-call) over all blocks/instructions
pub fn xa_be_x64_scan_blk_frame(insts: Val, i: Val, n: Val, mx: Val, hc: Val) -> Val {
    if (i >= n) {
        cons(mx, hc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let c0 = (if (op.len() > 0) { al_at(op, 0) } else { 0 });
        if (c0 == 99) {
            let need = (if (op == "call.clo") { xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1))) } else { (if (op == "call.rt") { {
                let args = xa_air_inst_args(ins);
                let rt_name = xa_air_v_callee_name(args);
                if (stringp(rt_name) && al_truthy(xa_be_x64_rt_variadic_p(rt_name))) {
                    xa_be_x64_max2(0, al_wrap((xa_list_len(args) - 1)))
                } else {
                    0
                }
            } } else { 0 }) });
            xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), true)
        } else if (c0 == 104) {
            if (op == "h.mv.call") {
                let need = xa_be_x64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)));
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), true)
            } else if (op == "h.arena.exit") {
                let need = (if (xa_list_len(xa_air_inst_dsts(ins)) > 1) { xa_list_len(xa_air_inst_args(ins)) } else { 0 });
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, need), true)
            } else if (op == "h.clo.new") {
                let na = xa_list_len(xa_air_inst_args(ins));
                if (na > 1) {
                    xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, na), true)
                } else {
                    xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
                }
            } else if ((op == "h.arena.enter") || (op == "h.catch.enter")) {
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
            } else {
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            }
        } else if (c0 == 108) {
            let c2 = (if (op.len() > 2) { al_at(op, 2) } else { 0 });
            if (c2 == 97) {
                if (op == "l.alloc.fill") {
                    xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_x64_max2(mx, 1), true)
                } else if (op == "l.alloc") {
                    xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
                } else {
                    xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
                }
            } else if ((c2 == 115) && (op == "l.store.wb")) {
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
            } else if ((c2 == 109) && (op == "l.memset")) {
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true)
            } else {
                xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
            }
        } else {
            xa_be_x64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc)
        }
    }
}

pub fn xa_be_x64_scan_fn_frame(blks: Val, i: Val, n: Val, mx: Val, hc: Val) -> Val {
    if (i >= n) {
        cons(mx, hc)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let r1 = xa_be_x64_scan_blk_frame(insts, 0, xa_air_v_ninsts(insts), mx, hc);
        let mx1 = head(r1);
        let hc1 = tail(r1);
        let term = xa_air_blk_term(blk);
        if term.is_none() {
            xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
        } else {
            let tm_op0 = xa_air_term_op(term);
            let tm_op = (if stringp(tm_op0) { tm_op0 } else { tm_op0.to_string() });
            let c0 = (if (tm_op.len() > 0) { al_at(tm_op, 0) } else { 0 });
            if (c0 == 116) {
                let targs = xa_air_term_args(term);
                let tneed = xa_be_x64_term_stage_need(term);
                let thc = if al_truthy(hc1) {
                    hc1
                } else {
                    (
                        (tm_op == "tailcall.clo") ||
                        (
                            (tm_op == "tailcall.rt") ||
                            ((tm_op == "trap") && (pairp(targs) && (xa_air_v_op_arg1(head(targs)).to_string() == "user")))
                        )
                    )
                };
                xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_x64_max2(mx1, tneed), thc)
            } else if ((c0 == 104) && (tm_op == "h.catch-ret")) {
                xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, true)
            } else {
                xa_be_x64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1)
            }
        }
    }
}

/// Pre-resolve every allocated vreg's concrete x86-64 operand into a single `vname -> xloc` map once per function.
pub fn xa_be_x64_build_xloc_map(vregs: Val, i: Val, n: Val, loc_map: Val, rmap1: Val, tmp0: Val, tmp1: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = xa_air_ra_vreg_id(vr);
        let loc = loc_map.get(vid);
        if loc.is_none() {
            xa_be_x64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, acc)
        } else {
            let vname = xa_air_ra_vreg_name(vr);
            let xloc = (if stringp(loc) { {
                let gid = xa_be_x64_gpr_id(loc);
                if (gid >= 0) {
                    cons(sym("gpr"), gid)
                } else {
                    let xid = xa_be_x64_xmm_id(loc);
                    if (xid >= 0) {
                        cons(sym("xmm"), xid)
                    } else {
                        None
                    }
                }
            } } else { (if pairp(loc) { {
                let tag = head(loc);
                if al_eq(tag, sym("gc-slot")) {
                    cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
                } else if al_eq(tag, sym("raw-slot")) {
                    let off = rmap1.get(nth(1, loc));
                    if off.is_none() {
                        None
                    } else {
                        cons((if (xa_air_ra_vreg_rep(vr) == "simd") { sym("mem-simd") } else { sym("mem") }), off)
                    }
                } else if al_eq(tag, sym("simd-slot")) {
                    let off = rmap1.get(nth(1, loc));
                    if off.is_none() {
                        None
                    } else {
                        cons(sym("mem-simd"), off)
                    }
                } else if al_eq(tag, sym("scratch-slot")) {
                    cons(sym("mem"), tmp0)
                } else if al_eq(tag, sym("fp-tmp")) {
                    cons(sym("mem-16tmp"), tmp0)
                } else if al_eq(tag, sym("fp-tmp2")) {
                    cons(sym("mem-16tmp"), tmp1)
                } else if al_eq(tag, sym("simd-tmp")) {
                    cons(sym("mem-simd"), tmp0)
                } else if al_eq(tag, sym("simd-tmp2")) {
                    cons(sym("mem-simd"), tmp1)
                } else {
                    None
                }
            } } else { None }) });
            let nacc = (if xloc.is_none() { acc } else { map_put(acc, vname, xloc) });
            xa_be_x64_build_xloc_map(vregs, al_wrap((i + 1)), n, loc_map, rmap1, tmp0, tmp1, nacc)
        }
    }
}

/// Compute the complete x86-64 stack frame layout (counted vs uncounted vs frameless,
/// GC header/slots, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area).
pub fn xa_be_x64_build_frame_opts(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val, frameless_mode: Val) -> Val {
    let blks = xa_air_fn_blocks(air_fn);
    let nb = xa_air_v_nblks(blks);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let vregs = xa_air_ra_mfn_vregs(mfn);
    let nv = vregs.len();
    let loc_map = xa_air_ra_res_loc_map(ra_res);
    let ra_counted = xa_air_ra_res_counted_p(ra_res);
    let ra_ngc = xa_air_ra_res_n_gc_slots(ra_res);
    let fscan = xa_be_x64_scan_fn_frame(blks, 0, nb, 0, None);
    let max_stage = head(fscan);
    let has_call = tail(fscan);
    let has_simd = xa_be_x64_vregs_has_simd_p(vregs, 0, nv);
    let live_m = xa_be_x64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(ra_res)), HashMap::new());
    let pc_tmp = xa_be_x64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(ra_res));
    let saved_roots = xa_be_x64_extract_root_regs(xa_air_ra_res_saved_roots(ra_res), None);
    let k_roots = xa_list_len(saved_roots);
    let eff_counted = (if al_truthy(ra_counted) { ra_counted } else { (max_stage > 0) });
    let eff_ngc_ra = if al_truthy(eff_counted) {
        (if al_truthy(ra_counted) { ra_ngc } else { k_roots })
    } else {
        0
    };
    let n_tot = (if al_truthy(eff_counted) { al_wrap((eff_ngc_ra + max_stage)) } else { 0 });
    let stage_start = eff_ngc_ra;
    let rscan = xa_be_x64_scan_raw_slots(vregs, 0, nv, loc_map, HashMap::new(), -1);
    let simd_m = head(rscan);
    let max_raw_idx = xa_be_x64_plan_max_raw(xa_air_ra_res_save_plan(ra_res), tail(rscan));
    let has_raw = (max_raw_idx >= 0);
    let prof_h = xa_air_v_get_attr(xa_air_fn_attrs(air_fn), "prof-fid");
    let prof_fid = (if ((!prof_h.is_none()) && numberp(tail(prof_h))) { tail(prof_h) } else { None });
    let alloca_scan = xa_air_ra_scan_allocas(air_fn);
    let total_alloca_bytes = head(alloca_scan);
    let alloca_offs_map = tail(alloca_scan);
    let has_alloca = (total_alloca_bytes > 0);
    let has_mv_extras = (xa_list_len(xa_air_fn_rets(air_fn)) > 4);
    let can_frameless_base = (
        (!al_truthy(eff_counted)) &&
        (
            (!al_truthy(has_call)) &&
            (
                saved_roots.is_none() &&
                (
                    (!al_truthy(has_raw)) &&
                    (prof_fid.is_none() && ((!al_truthy(has_alloca)) && (!al_truthy(has_mv_extras))))
                )
            )
        )
    );
    let frameless_p = (if al_eq(frameless_mode, sym("force-frame")) { None } else { (if al_eq(frameless_mode, sym("try-frameless")) { (if al_truthy(can_frameless_base) { (!al_truthy(pc_tmp)) } else { None }) } else { if al_truthy(can_frameless_base) {
        if (!al_truthy(pc_tmp)) {
            if (!al_truthy(has_simd)) {
                if al_truthy({
                        let pk = xa_be_x64_count_params_kinds(xa_air_fn_params(air_fn), 0, 0);
                        ((head(pk) <= 6) && (tail(pk) < 2))
                    }) {
                    (!(al_truthy(xa_be_x64_fn_uses_tmp_p(blks, 0, nb, valtbl))))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    } }) });
    let rsplit = if al_truthy(has_raw) {
        xa_be_x64_split_raw_slots(0, max_raw_idx, simd_m, None, None)
    } else {
        cons(None, None)
    };
    let s16 = head(rsplit);
    let s8 = tail(rsplit);
    let n16 = xa_list_len(s16);
    let n8 = xa_list_len(s8);
    let top_used = al_wrap((8 * al_wrap((1 + n_tot))));
    let saved_raw_regs = (if al_truthy(eff_counted) { None } else { saved_roots });
    let n_saved_raw = xa_list_len(saved_raw_regs);
    let pos_after_16 = if (n16 > 0) {
        {
            let first16 = xa_be_x64_align_up(top_used, 16);
            al_wrap((first16 + al_wrap((16 * n16))))
        }
    } else {
        top_used
    };
    let rmap0 = if (n16 > 0) {
        xa_be_x64_map_16b_slots(s16, xa_be_x64_align_up(top_used, 16), HashMap::new())
    } else {
        HashMap::new()
    };
    let saved_raw_offs = xa_be_x64_map_saved_regs(saved_raw_regs, pos_after_16, None);
    let pos_after_saved = al_wrap((pos_after_16 + al_wrap((8 * n_saved_raw))));
    let rmap1 = xa_be_x64_map_8b_slots(s8, pos_after_saved, rmap0);
    let pos_after_8 = al_wrap((pos_after_saved + al_wrap((8 * n8))));
    let prof_off = (if prof_fid.is_none() { 0 } else { al_wrap((0 - al_wrap((pos_after_8 + 8)))) });
    let pos_after_prof = (if prof_fid.is_none() { pos_after_8 } else { al_wrap((pos_after_8 + 8)) });
    let tmp_base = xa_be_x64_align_up(pos_after_prof, 16);
    let tmp0_off = al_wrap((0 - al_wrap((tmp_base + 16))));
    let tmp1_off = al_wrap((0 - al_wrap((tmp_base + 32))));
    let tmp2_off = al_wrap((0 - al_wrap((tmp_base + 48))));
    let tmp3_off = al_wrap((0 - al_wrap((tmp_base + 64))));
    let alloca_start_pos = xa_be_x64_align_up(al_wrap((tmp_base + 64)), 16);
    let alloca_end_pos = xa_be_x64_align_up(al_wrap((alloca_start_pos + total_alloca_bytes)), 16);
    let alloca_base_rbp_off = (if al_truthy(has_alloca) { al_wrap((0 - alloca_end_pos)) } else { 0 });
    let total_below = (if al_truthy(frameless_p) { 0 } else { (if al_truthy(has_alloca) { alloca_end_pos } else { xa_be_x64_align_up(al_wrap((tmp_base + 64)), 16) }) });
    let raw_sub = (if al_truthy(frameless_p) { 0 } else { al_wrap((total_below - top_used)) });
    let xloc_map = xa_be_x64_build_xloc_map(vregs, 0, nv, loc_map, rmap1, tmp0_off, tmp1_off, HashMap::new());
    vec![
        sym("x64-frame"),
        eff_counted,
        frameless_p,
        eff_ngc_ra,
        max_stage,
        n_tot,
        stage_start,
        saved_roots,
        saved_raw_offs,
        rmap1,
        tmp0_off,
        tmp1_off,
        tmp2_off,
        tmp3_off,
        raw_sub,
        total_below,
        vrep_m,
        has_simd,
        live_m,
        prof_fid,
        prof_off,
        alloca_base_rbp_off,
        alloca_offs_map,
        pos_after_prof,
        top_used,
        xloc_map
    ]
}

/// Build the default x86-64 frame descriptor using conservative frameless eligibility.
pub fn xa_be_x64_build_frame(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val) -> Val {
    xa_be_x64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, None)
}

/// Convert RA loc -> concrete x64 operand:
/// (cons 'gpr id) | (cons 'xmm id) | (cons 'mem off) | (cons 'mem-simd off) | (cons 'mem-16tmp off)
pub fn xa_be_x64_resolve_loc_typed(loc: Val, simd_p: Val, fr: Val) -> Val {
    if stringp(loc) {
        let gid = xa_be_x64_gpr_id(loc);
        if (gid >= 0) {
            cons(sym("gpr"), gid)
        } else {
            let xid = xa_be_x64_xmm_id(loc);
            if (xid >= 0) {
                cons(sym("xmm"), xid)
            } else {
                let yid = xa_be_x64_ymm_id(loc);
                if (yid >= 0) {
                    cons(sym("ymm"), yid)
                } else {
                    panic!("{}", concat("Unknown x64 register: ", loc));
                }
            }
        }
    } else if pairp(loc) {
        let tag = head(loc);
        if al_eq(tag, sym("gc-slot")) {
            cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
        } else if al_eq(tag, sym("raw-slot")) {
            let off = xa_be_x64_fr_raw_map(fr).get(nth(1, loc));
            if off.is_none() {
                panic!("{}", concat("Missing raw-slot offset: ", (nth(1, loc)).to_string()));
            } else {
                cons((if al_truthy(simd_p) { sym("mem-simd") } else { sym("mem") }), off)
            }
        } else if al_eq(tag, sym("simd-slot")) {
            let off = xa_be_x64_fr_raw_map(fr).get(nth(1, loc));
            if off.is_none() {
                panic!("{}", concat("Missing simd-slot offset: ", (nth(1, loc)).to_string()));
            } else {
                cons(sym("mem-simd"), off)
            }
        } else if al_eq(tag, sym("scratch-slot")) {
            cons(sym("mem"), xa_be_x64_fr_tmp0(fr))
        } else if al_eq(tag, sym("fp-tmp")) {
            cons(sym("mem-16tmp"), xa_be_x64_fr_tmp0(fr))
        } else if al_eq(tag, sym("fp-tmp2")) {
            cons(sym("mem-16tmp"), xa_be_x64_fr_tmp1(fr))
        } else if al_eq(tag, sym("simd-tmp")) {
            cons(sym("mem-simd"), xa_be_x64_fr_tmp0(fr))
        } else if al_eq(tag, sym("simd-tmp2")) {
            cons(sym("mem-simd"), xa_be_x64_fr_tmp1(fr))
        } else if al_eq(tag, sym("ymm-tmp")) {
            cons(sym("mem-ymm"), xa_be_x64_fr_tmp3(fr))
        } else {
            panic!("{}", concat("Unsupported loc: ", format_sexp(loc)));
        }
    } else {
        panic!("{}", concat("Invalid loc: ", format_sexp(loc)));
    }
}

/// Resolve an RA location to a non-SIMD concrete x86-64 operand (gpr, xmm, or rbp-relative mem).
pub fn xa_be_x64_resolve_loc(loc: Val, fr: Val) -> Val {
    xa_be_x64_resolve_loc_typed(loc, None, fr)
}

/// Compute the rbp displacement for counted GC slot s: -16 - 8*s (below saved rbp and slot-count header).
pub fn xa_be_x64_gc_slot_off(s: Val) -> Val {
    al_wrap((-16 - al_wrap((8 * s))))
}

/// Compute the rbp displacement for reusable GC staging slot idx.
pub fn xa_be_x64_stage_slot_off(fr: Val, idx: Val) -> Val {
    xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + idx)))
}

/// Return the lowest rbp displacement of a reversed-order staged argv array so [argv + 8*j] ascends.
pub fn xa_be_x64_stage_argv_off(fr: Val, argc: Val) -> Val {
    xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((argc - 1)))))
}

/// State threaded through codegen:
/// (list acc cold-acc cmod)
/// Prepend one x86-64 IR instruction onto the hot code accumulator in codegen state.
pub fn xa_be_x64_emit(ins: Val, st: Val) -> Val {
    cons(cons(ins, head(st)), tail(st))
}

/// Prepend one x86-64 IR instruction onto the out-of-line cold code accumulator.
pub fn xa_be_x64_emit_cold(ins: Val, st: Val) -> Val {
    vec![nth(0, st), cons(ins, nth(1, st)), nth(2, st)]
}

/// Allocate a fresh local code label from the module state while preserving accumulators.
pub fn xa_be_x64_new_lbl(pfx: Val, st: Val) -> Val {
    let lp = xa_cmod_label(pfx, nth(2, st));
    cons(head(lp), vec![nth(0, st), nth(1, st), tail(lp)])
}

/// Extract the hardware GPR id (0..15) from a resolved operand, or -1 if memory/XMM.
pub fn xa_be_x64_op_gpr_id(xloc: Val) -> Val {
    if (pairp(xloc) && al_eq(head(xloc), sym("gpr"))) {
        tail(xloc)
    } else {
        -1
    }
}

/// Extract the hardware XMM id (0..15) from a resolved operand, or -1 if memory/GPR.
pub fn xa_be_x64_op_xmm_id(xloc: Val) -> Val {
    if (pairp(xloc) && al_eq(head(xloc), sym("xmm"))) {
        tail(xloc)
    } else {
        -1
    }
}

/// Return the first candidate register id not present in the forbidden set.
pub fn xa_be_x64_pick_temp_loop(cands: XaBeX64I64List, forbid: XaBeX64I64List) -> i64 {
    if cands.is_none() {
        0
    } else if al_truthy(xa_be_x64_in_list_p(head(cands), forbid)) {
        xa_be_x64_pick_temp_loop(tail(cands), forbid)
    } else {
        head(cands)
    }
}

/// Pick a temporary GPR outside the forbidden list (preferring caller-saved regs) for save/restore use.
pub fn xa_be_x64_pick_gpr_temp(forbid: XaBeX64I64List) -> i64 {
    xa_be_x64_pick_temp_loop(vec![0, 1, 2, 6, 7, 8, 9, 10], forbid)
}

/// Pick a temporary XMM register outside the forbidden list (preferring xmm15/xmm14 first).
pub fn xa_be_x64_pick_xmm_temp(forbid: XaBeX64I64List) -> i64 {
    xa_be_x64_pick_temp_loop(vec![15, 14, 0, 1, 2, 3], forbid)
}

/// Emit a move loading a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand into a target GPR; a dead
/// (nil) location is a no-op and any other location fails closed.
pub fn xa_be_x64_load_gpr(xloc: Val, reg: Val, st: Val) -> Val {
    let tag = (if pairp(xloc) { head(xloc) } else { None });
    let val = (if pairp(xloc) { tail(xloc) } else { None });
    if al_eq(tag, sym("gpr")) {
        if (val == reg) {
            st
        } else {
            xa_be_x64_emit(vec![1, reg, val], st)
        }
    } else if (al_eq(tag, sym("mem")) ||
        al_eq(tag, sym("mem-simd")) ||
        al_eq(tag, sym("mem-16tmp")) ||
        al_eq(tag, sym("mem-ymm"))) {
        xa_be_x64_emit(vec![2, reg, 5, val], st)
    } else if al_eq(tag, sym("xmm")) {
        xa_be_x64_emit(vec![80, reg, val], st)
    } else if tag.is_none() {
        st
    } else {
        panic!("{}", concat("x64: GPR load from unsupported location ", format_sexp(xloc)));
    }
}

/// Emit a move storing a GPR value into a resolved GPR, any rbp-relative slot (8 bytes), or XMM operand; a dead
/// (nil) location is a no-op and any other location fails closed.
pub fn xa_be_x64_store_gpr(xloc: Val, reg: Val, st: Val) -> Val {
    let tag = (if pairp(xloc) { head(xloc) } else { None });
    let val = (if pairp(xloc) { tail(xloc) } else { None });
    if al_eq(tag, sym("gpr")) {
        if (val == reg) {
            st
        } else {
            xa_be_x64_emit(vec![1, val, reg], st)
        }
    } else if (al_eq(tag, sym("mem")) ||
        al_eq(tag, sym("mem-simd")) ||
        al_eq(tag, sym("mem-16tmp")) ||
        al_eq(tag, sym("mem-ymm"))) {
        xa_be_x64_emit(vec![3, 5, val, reg], st)
    } else if al_eq(tag, sym("xmm")) {
        xa_be_x64_emit(vec![79, val, reg], st)
    } else if tag.is_none() {
        st
    } else {
        panic!("{}", concat("x64: GPR store to unsupported location ", format_sexp(xloc)));
    }
}

/// Load a resolved operand into an XMM register, preserving full 128-bit lanes via tmp3
/// when the function uses SIMD (since movsd only copies the low 64 bits).
pub fn xa_be_x64_load_xmm(xloc: Val, xreg: Val, fr: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("xmm")) {
        if (val == xreg) {
            st
        } else if al_truthy(xa_be_x64_fr_has_simd(fr)) {
            let tmp3 = xa_be_x64_fr_tmp3(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![98, 5, tmp3, val], __th_1);
            xa_be_x64_emit(vec![97, xreg, 5, tmp3], __th_2)
        } else {
            xa_be_x64_emit(vec![94, xreg, val], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_x64_emit(vec![95, xreg, 5, val], st)
    } else if (al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_x64_emit(vec![97, xreg, 5, val], st)
    } else if al_eq(tag, sym("gpr")) {
        xa_be_x64_emit(vec![79, xreg, val], st)
    } else if (al_eq(tag, sym("ymm")) || al_eq(tag, sym("mem-ymm"))) {
        panic!("{}", concat("x64 SIMD: 128-bit load from a 256-bit location ", format_sexp(xloc)));
    } else {
        st
    }
}

/// Construct a width-appropriate XMM save instruction (movups if SIMD is active, else movsd).
pub fn xa_be_x64_xmm_save_ins(fr: Val, base: Val, disp: Val, xreg: Val) -> Val {
    vec![(if al_truthy(xa_be_x64_fr_has_simd(fr)) { 98 } else { 96 }), base, disp, xreg]
}

/// Construct a width-appropriate XMM restore instruction (movups if SIMD is active, else movsd).
pub fn xa_be_x64_xmm_rest_ins(fr: Val, xreg: Val, base: Val, disp: Val) -> Val {
    vec![(if al_truthy(xa_be_x64_fr_has_simd(fr)) { 97 } else { 95 }), xreg, base, disp]
}

/// Store an XMM register into a resolved destination, preserving 128-bit SIMD lanes when active.
pub fn xa_be_x64_store_xmm(xloc: Val, xreg: Val, fr: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("xmm")) {
        if (val == xreg) {
            st
        } else if al_truthy(xa_be_x64_fr_has_simd(fr)) {
            let tmp3 = xa_be_x64_fr_tmp3(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![98, 5, tmp3, xreg], __th_1);
            xa_be_x64_emit(vec![97, val, 5, tmp3], __th_2)
        } else {
            xa_be_x64_emit(vec![94, val, xreg], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_x64_emit(vec![96, 5, val, xreg], st)
    } else if (al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_x64_emit(vec![98, 5, val, xreg], st)
    } else if al_eq(tag, sym("gpr")) {
        xa_be_x64_emit(vec![80, val, xreg], st)
    } else if (al_eq(tag, sym("ymm")) || al_eq(tag, sym("mem-ymm"))) {
        panic!("{}", concat("x64 SIMD: 128-bit store to a 256-bit location ", format_sexp(xloc)));
    } else {
        st
    }
}

/// Narrow a widened 256-bit location to its 128-bit view: `ymm` -> `xmm` register, `mem-ymm` temp -> `mem-simd`.
pub fn xa_be_x64_narrow_xloc(xloc: Val) -> Val {
    if al_eq(head(xloc), sym("ymm")) {
        cons(sym("xmm"), tail(xloc))
    } else if al_eq(head(xloc), sym("mem-ymm")) {
        cons(sym("mem-simd"), tail(xloc))
    } else {
        xloc
    }
}

/// Emit a move between any two resolved x86-64 locations, routing mem-to-mem copies through
/// unallocated scratch r11 (two 8-byte moves for 16-byte SIMD slots). 256-bit `ymm` registers move to each other
/// (`vmovapd`) and to the 32-byte `mem-ymm` cycle temp (`vmovupd`); any other `ymm`/`mem-ymm` move is narrowed.
pub fn xa_be_x64_mov_xloc(dst_xloc: Val, src_xloc: Val, fr: Val, st: Val) -> Val {
    if (dst_xloc == src_xloc) {
        st
    } else {
        let dt = head(dst_xloc);
        let dv = tail(dst_xloc);
        let s_t = head(src_xloc);
        let sv = tail(src_xloc);
        if (al_eq(dt, sym("ymm")) ||
            al_eq(s_t, sym("ymm")) ||
            al_eq(dt, sym("mem-ymm")) ||
            al_eq(s_t, sym("mem-ymm"))) {
            if (al_eq(dt, sym("ymm")) && al_eq(s_t, sym("ymm"))) {
                xa_be_x64_emit(vec![164, dv, sv], st)
            } else if (al_eq(dt, sym("ymm")) && al_eq(s_t, sym("mem-ymm"))) {
                xa_be_x64_emit(vec![106, dv, 5, sv], st)
            } else if (al_eq(dt, sym("mem-ymm")) && al_eq(s_t, sym("ymm"))) {
                xa_be_x64_emit(vec![107, 5, dv, sv], st)
            } else if (al_eq(dt, sym("mem-ymm")) && al_eq(s_t, sym("mem-ymm"))) {
                panic!("{}", "x64 SIMD: 256-bit cycle temp copied onto itself");
            } else {
                xa_be_x64_mov_xloc(xa_be_x64_narrow_xloc(dst_xloc), xa_be_x64_narrow_xloc(src_xloc), fr, st)
            }
        } else if al_eq(dt, sym("gpr")) {
            xa_be_x64_load_gpr(src_xloc, dv, st)
        } else if al_eq(s_t, sym("gpr")) {
            xa_be_x64_store_gpr(dst_xloc, sv, st)
        } else if al_eq(dt, sym("xmm")) {
            xa_be_x64_load_xmm(src_xloc, dv, fr, st)
        } else if al_eq(s_t, sym("xmm")) {
            xa_be_x64_store_xmm(dst_xloc, sv, fr, st)
        } else if ((al_eq(dt, sym("mem-simd")) || al_eq(dt, sym("mem-16tmp"))) &&
            (al_eq(s_t, sym("mem-simd")) || al_eq(s_t, sym("mem-16tmp")))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, sv], __th_1);
            let __th_3 = xa_be_x64_emit(vec![3, 5, dv, 11], __th_2);
            let __th_4 = xa_be_x64_emit(vec![2, 11, 5, al_wrap((sv + 8))], __th_3);
            xa_be_x64_emit(vec![3, 5, al_wrap((dv + 8)), 11], __th_4)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, sv], __th_1);
            xa_be_x64_emit(vec![3, 5, dv, 11], __th_2)
        }
    }
}

/// Lower a cycle-free sequence of RA parallel-copy moves into concrete x86-64 instructions.
pub fn xa_be_x64_emit_parcopy_movs(movs: Val, fr: Val, st: Val) -> Val {
    if movs.is_none() {
        st
    } else {
        let m = head(movs);
        let dloc = xa_be_x64_resolve_loc(nth(1, m), fr);
        let sloc = xa_be_x64_resolve_loc(nth(2, m), fr);
        xa_be_x64_emit_parcopy_movs(tail(movs), fr, xa_be_x64_mov_xloc(dloc, sloc, fr, st))
    }
}

/// Allocate a parallel-safe, unique static data label prefixed with the module's object prefix.
pub fn xa_be_x64_new_data_lbl(pfx: Val, st: Val) -> Val {
    let lp = xa_cmod_next_id(nth(2, st));
    let cm1 = tail(lp);
    cons(xa_obj_sym(pfx, head(lp), cm1), vec![nth(0, st), nth(1, st), cm1])
}

/// Emit an 8B-aligned immutable static f64 heap box (header 4312 + raw bits) in .data
/// and load its tag-5 pointer into reg.
pub fn xa_be_x64_emit_static_f64_box(bits: Val, reg: Val, st: Val) -> Val {
    let lp = xa_be_x64_new_data_lbl("xbx_df64_", st);
    let lbl = head(lp);
    let st1 = tail(lp);
    let __th_1 = {
        let __th_1 = nth(2, st1);
        let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
        let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
        let __th_4 = xa_cmod_emit_data(vec![46, 4312], __th_3);
        xa_cmod_emit_data(vec![46, bits], __th_4)
    };
    let __th_2 = vec![nth(0, st1), nth(1, st1), __th_1];
    let __th_3 = xa_be_x64_emit(vec![15, reg, lbl], __th_2);
    xa_be_x64_emit(vec![11, reg, 5], __th_3)
}

/// Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
/// 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
pub fn xa_be_x64_emit_raw_str_data(lbl: Val, payload: Val, cm: Val) -> Val {
    let n = payload.len();
    let __th_1 = cm;
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![48, payload], __th_3);
    xa_cmod_emit_data(vec![49, al_wrap((xa_be_x64_align_up(al_wrap((n + 1)), 8) - n))], __th_4)
}

/// Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-x64-load-const-reg and laid
/// out from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
pub fn xa_be_x64_raw_str_align_ok_p(n: Val) -> Val {
    if (n < 0) {
        true
    } else {
        let dm = map_put(HashMap::new(), "rs", vec![
            "raw",
            (&"0123456789abcdefghijklmnopqrstuvwxyz"[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        ]);
        let st = xa_be_x64_load_const_reg(vec![sym("imm-data"), "rs"], 0, None, dm, vec![None, None, xa_cmod_new()]);
        let items = reverse(xa_cmod_xcmdata(nth(2, st)));
        let p1 = xa_pass1_loop(items, 3, 0, None);
        let li = nth(1, items);
        if ((head(li) == 0) &&
            (xa_lookup_label(nth(1, li), tail(p1)) == 8) &&
            (head(p1) == al_wrap((8 + xa_be_x64_align_up(al_wrap((n + 1)), 8))))) {
            xa_be_x64_raw_str_align_ok_p(al_wrap((n - 1)))
        } else {
            None
        }
    }
}

/// Self-test helper: an xa-rt-data-bclo static closure record laid out from an odd offset must self-align to 8 (its
/// tagged value is address + 4) and span exactly 40 bytes.
pub fn xa_be_x64_bclo_align_ok_p() -> Val {
    let p1 = xa_pass1_loop(reverse(xa_rt_data_bclo("c", "f", 1, None)), 3, 0, None);
    ((xa_lookup_label("c", tail(p1)) == 8) && (head(p1) == 48))
}

/// Pack a list of byte values little-endian into 64-bit data words in the module data section.
pub fn xa_be_x64_emit_byte_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        let b0 = (head(xs) & 255);
        let r1 = tail(xs);
        let b1 = (if pairp(r1) { (head(r1) & 255) } else { 0 });
        let r2 = (if pairp(r1) { tail(r1) } else { None });
        let b2 = (if pairp(r2) { (head(r2) & 255) } else { 0 });
        let r3 = (if pairp(r2) { tail(r2) } else { None });
        let b3 = (if pairp(r3) { (head(r3) & 255) } else { 0 });
        let r4 = (if pairp(r3) { tail(r3) } else { None });
        let b4 = (if pairp(r4) { (head(r4) & 255) } else { 0 });
        let r5 = (if pairp(r4) { tail(r4) } else { None });
        let b5 = (if pairp(r5) { (head(r5) & 255) } else { 0 });
        let r6 = (if pairp(r5) { tail(r5) } else { None });
        let b6 = (if pairp(r6) { (head(r6) & 255) } else { 0 });
        let r7 = (if pairp(r6) { tail(r6) } else { None });
        let b7 = (if pairp(r7) { (head(r7) & 255) } else { 0 });
        let rest = (if pairp(r7) { tail(r7) } else { None });
        let lo32 = (b0 + ((b1 * 256) + ((b2 * 65536) + (b3 * 16777216))));
        let hi32 = (b4 + ((b5 * 256) + ((b6 * 65536) + (b7 * 16777216))));
        let qw = xa_be_x64_u64_to_i64((lo32 + (hi32 * 4294967296)));
        xa_be_x64_emit_byte_list_data(rest, xa_cmod_emit_data(vec![46, qw], cm))
    }
}

/// Emit a sequence of 64-bit integer words into the module data section.
pub fn xa_be_x64_emit_i64_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        xa_be_x64_emit_i64_list_data(tail(xs), xa_cmod_emit_data(vec![46, head(xs)], cm))
    }
}

/// Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
pub fn xa_be_x64_emit_i32_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        let w0 = al_mod((head(xs) + 4294967296), 4294967296);
        let w1 = (if pairp(tail(xs)) { al_mod((head(tail(xs)) + 4294967296), 4294967296) } else { 0 });
        let rest = (if pairp(tail(xs)) { tail(tail(xs)) } else { None });
        let qw = xa_be_x64_u64_to_i64((w0 + (w1 * 4294967296)));
        xa_be_x64_emit_i32_list_data(rest, xa_cmod_emit_data(vec![46, qw], cm))
    }
}

/// Tail-recursively convert a vector slice to a list.
pub fn xa_be_x64_vec_to_list_loop<A>(v: Vec<A>, i: i64, n: i64, acc: Vec<A>) -> Vec<A> {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_x64_vec_to_list_loop(v, al_wrap((i + 1)), n, cons(al_vec_ref(v, i), acc))
    }
}

/// Normalize a compile-time vector or list datum into a plain list for static data emission.
pub fn xa_be_x64_vec_to_list(v: Val) -> Val {
    if vecp(v) {
        xa_be_x64_vec_to_list_loop(v, 0, v.len(), None)
    } else {
        v
    }
}

/// Load constant operand into GPR `reg`, updating `cmod` in `st`
pub fn xa_be_x64_load_const_reg(op: Val, reg: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    let a1 = xa_air_v_op_arg1(op);
    if al_eq(tag, sym("imm-nil")) {
        xa_be_x64_emit(vec![4, reg, 7], st)
    } else if al_eq(tag, sym("imm-t")) {
        xa_be_x64_emit(vec![16, reg, "rt_val_t"], st)
    } else if al_eq(tag, sym("imm-i")) {
        if al_truthy(box_int_p) {
            if al_truthy(xa_be_x64_fixnum_fits(a1)) {
                xa_be_x64_emit(vec![4, reg, (a1 * 8)], st)
            } else {
                let pair = xa_cmod_intern_big(number_to_string(a1), nth(2, st));
                let lbl = xa_obj_sym("xbig_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                xa_be_x64_emit(vec![16, reg, lbl], st1)
            }
        } else {
            xa_be_x64_emit(vec![4, reg, a1], st)
        }
    } else if al_eq(tag, sym("imm-sym")) {
        let low = string_downcase(a1);
        if (low == "t") {
            xa_be_x64_emit(vec![16, reg, "rt_val_t"], st)
        } else {
            let pair = xa_cmod_intern_sym(low, nth(2, st));
            let lbl = xa_obj_sym("xsym_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            xa_be_x64_emit(vec![16, reg, lbl], st1)
        }
    } else if al_eq(tag, sym("imm-str")) {
        if (a1.len() == 0) {
            xa_be_x64_emit(vec![16, reg, "rt_val_empty_str"], st)
        } else {
            let pair = xa_cmod_intern_str(a1, nth(2, st));
            let lbl = xa_obj_sym("xstr_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![15, reg, lbl], __th_1);
            xa_be_x64_emit(vec![11, reg, 2], __th_2)
        }
    } else if al_eq(tag, sym("imm-f")) {
        let spbits = xa_be_x64_float_special_bits(a1);
        if (!spbits.is_none()) {
            if al_truthy(box_int_p) {
                xa_be_x64_emit_static_f64_box(spbits, reg, st)
            } else {
                xa_be_x64_emit(vec![4, reg, spbits], st)
            }
        } else if al_truthy(xa_air_hex_imm_p(a1)) {
            let hbits = xa_be_x64_parse_hex_i64(a1);
            if al_truthy(box_int_p) {
                xa_be_x64_emit_static_f64_box(hbits, reg, st)
            } else {
                xa_be_x64_emit(vec![4, reg, hbits], st)
            }
        } else {
            let fv = f64(a1);
            let pair = xa_cmod_add_quote(fv, nth(2, st));
            let lbl = xa_obj_sym("xq_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            if al_truthy(box_int_p) {
                xa_be_x64_emit(vec![16, reg, lbl], st1)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![16, reg, lbl], __th_1);
                xa_be_x64_emit(vec![2, reg, reg, 3], __th_2)
            }
        }
    } else if al_eq(tag, sym("imm-data")) {
        let entry = (if data_map.is_none() { None } else { data_map.get(a1) });
        if entry.is_none() {
            xa_be_x64_emit(vec![4, reg, 7], st)
        } else {
            let kind = nth(0, entry);
            let payload = nth(1, entry);
            if (kind == "string") {
                xa_be_x64_load_const_reg(vec![sym("imm-str"), payload], reg, box_int_p, data_map, st)
            } else if (kind == "bytes") {
                if stringp(payload) {
                    xa_be_x64_load_const_reg(vec![sym("imm-str"), payload], reg, box_int_p, data_map, st)
                } else {
                    let lp = xa_be_x64_new_data_lbl("xbx_db_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let bs = xa_be_x64_vec_to_list(payload);
                    let n = xa_list_len(bs);
                    let aligned = xa_be_x64_align_up((17 + n), 8);
                    let hdr = (16 + (aligned * 256));
                    let cm0 = {
                        let __th_1 = nth(2, st1);
                        let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
                        let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
                        let __th_4 = xa_cmod_emit_data(vec![46, hdr], __th_3);
                        let __th_5 = xa_cmod_emit_data(vec![46, n], __th_4);
                        xa_be_x64_emit_byte_list_data(bs, __th_5)
                    };
                    let cm1 = (if (al_mod(n, 8) == 0) { xa_cmod_emit_data(vec![46, 0], cm0) } else { cm0 });
                    let __th_1 = vec![nth(0, st1), nth(1, st1), cm1];
                    let __th_2 = xa_be_x64_emit(vec![15, reg, lbl], __th_1);
                    xa_be_x64_emit(vec![11, reg, 2], __th_2)
                }
            } else if (kind == "raw") {
                if numberp(payload) {
                    xa_be_x64_emit(vec![4, reg, payload], st)
                } else if stringp(payload) {
                    let lp = xa_be_x64_new_data_lbl("xbx_dr_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let cm1 = xa_be_x64_emit_raw_str_data(lbl, payload, nth(2, st1));
                    xa_be_x64_emit(vec![15, reg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
                } else if (pairp(payload) || vecp(payload)) {
                    let lp = xa_be_x64_new_data_lbl("xbx_dr_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let bs = xa_be_x64_vec_to_list(payload);
                    let cm1 = xa_be_x64_emit_byte_list_data(bs, xa_cmod_emit_data(vec![0, lbl], xa_cmod_emit_data(vec![50], nth(2, st1))));
                    xa_be_x64_emit(vec![15, reg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
                } else {
                    xa_be_x64_emit(vec![4, reg, 0], st)
                }
            } else if (kind == "symbol") {
                xa_be_x64_load_const_reg(vec![sym("imm-sym"), payload.to_string()], reg, box_int_p, data_map, st)
            } else if (kind == "bigint") {
                let dec = (if stringp(payload) { payload } else { number_to_string(payload) });
                let pair = xa_cmod_intern_big(dec, nth(2, st));
                let lbl = xa_obj_sym("xbig_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                xa_be_x64_emit(vec![16, reg, lbl], st1)
            } else if (kind == "f64") {
                let s = (if f64p(payload) { f64_to_str(payload) } else { payload.to_string() });
                xa_be_x64_load_const_reg(vec![sym("imm-f"), s], reg, box_int_p, data_map, st)
            } else if ((kind == "u8-vec") || (kind == "i32-vec") || (kind == "i64-vec")) {
                let lp = xa_be_x64_new_data_lbl("xbx_dtv_", st);
                let lbl = head(lp);
                let st1 = tail(lp);
                let xs = (if payload.is_none() { None } else { xa_be_x64_vec_to_list(payload) });
                let n = xa_list_len(xs);
                let knum = (if (kind == "u8-vec") { 248 } else { (if (kind == "i32-vec") { 184 } else { 136 }) });
                let eb = (if (kind == "u8-vec") { 1 } else { (if (kind == "i32-vec") { 4 } else { 8 }) });
                let aligned = xa_be_x64_align_up((16 + (n * eb)), 8);
                let hdr = (knum + (aligned * 256));
                let cm1 = {
                    let __th_1 = nth(2, st1);
                    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
                    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
                    let __th_4 = xa_cmod_emit_data(vec![46, hdr], __th_3);
                    xa_cmod_emit_data(vec![46, n], __th_4)
                };
                let __th_1 = (if (kind == "u8-vec") { xa_be_x64_emit_byte_list_data(xs, cm1) } else { (if (kind == "i32-vec") { xa_be_x64_emit_i32_list_data(xs, cm1) } else { xa_be_x64_emit_i64_list_data(xs, cm1) }) });
                let __th_2 = vec![nth(0, st1), nth(1, st1), __th_1];
                let __th_3 = xa_be_x64_emit(vec![15, reg, lbl], __th_2);
                xa_be_x64_emit(vec![11, reg, 5], __th_3)
            } else if ((kind == "pair") || (kind == "vec") || (kind == "map")) {
                let qv = xa_be_x64_norm_qval(payload);
                let pair = xa_cmod_add_quote(qv, nth(2, st));
                let lbl = xa_obj_sym("xq_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                xa_be_x64_emit(vec![16, reg, lbl], st1)
            } else {
                xa_be_x64_emit(vec![4, reg, 7], st)
            }
        }
    } else {
        xa_be_x64_emit(vec![4, reg, 7], st)
    }
}

/// Look up an AIR vreg's pre-resolved concrete x86-64 operand in O(1), falling back to exact error diagnostics on miss.
pub fn xa_be_x64_vreg_loc(vname: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    let xloc = (al_at(fr, 25)).get(vname);
    if (!xloc.is_none()) {
        xloc
    } else {
        let vid = vmap.get(vname);
        if vid.is_none() {
            panic!("{}", concat("Unknown AIR vreg: ", vname));
        } else {
            let loc = loc_map.get(vid);
            if loc.is_none() {
                panic!("{}", concat("Unallocated AIR vreg: ", vname));
            } else if stringp(loc) {
                let gid = xa_be_x64_gpr_id(loc);
                if (gid >= 0) {
                    cons(sym("gpr"), gid)
                } else {
                    let xid = xa_be_x64_xmm_id(loc);
                    if (xid >= 0) {
                        cons(sym("xmm"), xid)
                    } else {
                        panic!("{}", concat("Unknown x64 register: ", loc));
                    }
                }
            } else {
                let rep = xa_be_x64_fr_vrep_m(fr).get(vid);
                let simd_p = ((!rep.is_none()) && (rep == "simd"));
                xa_be_x64_resolve_loc_typed(loc, simd_p, fr)
            }
        }
    }
}

/// Load either a vreg or a constant AIR operand into a target GPR.
pub fn xa_be_x64_load_op_gpr(op: Val, reg: Val, loc_map: Val, vmap: Val, fr: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_x64_load_gpr(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), reg, st)
    } else {
        xa_be_x64_load_const_reg(op, reg, box_int_p, data_map, st)
    }
}

/// Load a vreg or constant AIR operand into an XMM register (routing immediates via r11 + movq).
pub fn xa_be_x64_load_op_xmm(op: Val, xreg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    if al_eq(tag, sym("var")) {
        xa_be_x64_load_xmm(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), xreg, fr, st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_const_reg(op, 11, None, data_map, __th_1);
        xa_be_x64_emit(vec![79, xreg, 11], __th_2)
    }
}

/// Extract a sign-extended imm32 value for direct mov qword [mem], imm32 stores, or nil if unencodable.
pub fn xa_be_x64_const_i32_if_ok(op: Val, box_int_p: Val, data_map: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    let a1 = xa_air_v_op_arg1(op);
    if al_eq(tag, sym("imm-nil")) {
        7
    } else if al_eq(tag, sym("imm-i")) {
        if al_truthy(box_int_p) {
            if al_truthy(xa_be_x64_fixnum_fits(a1)) {
                let v = (a1 * 8);
                if al_truthy(xa_be_x64_i32_fits(v)) {
                    v
                } else {
                    None
                }
            } else {
                None
            }
        } else if al_truthy(xa_be_x64_i32_fits(a1)) {
            a1
        } else {
            None
        }
    } else if al_eq(tag, sym("imm-data")) {
        let entry = (if data_map.is_none() { None } else { data_map.get(a1) });
        if ((!entry.is_none()) &&
            (nth(0, entry) == "raw") &&
            numberp(nth(1, entry)) &&
            al_truthy(xa_be_x64_i32_fits(nth(1, entry)))) {
            nth(1, entry)
        } else {
            None
        }
    } else {
        None
    }
}

/// Materialize a constant AIR operand directly into a GPR or memory slot (using mov-mi64 when imm32 fits).
pub fn xa_be_x64_store_const_xloc(dst_xloc: Val, op: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(head(dst_xloc), sym("gpr")) {
        xa_be_x64_load_const_reg(op, tail(dst_xloc), box_int_p, data_map, st)
    } else {
        let imm32 = if al_eq(head(dst_xloc), sym("mem")) {
            xa_be_x64_const_i32_if_ok(op, box_int_p, data_map)
        } else {
            None
        };
        if (!imm32.is_none()) {
            xa_be_x64_emit(vec![142, 5, tail(dst_xloc), imm32], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_const_reg(op, 11, box_int_p, data_map, __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    }
}

/// Move any AIR operand (vreg or constant) into any resolved destination (GPR, XMM, or memory).
pub fn xa_be_x64_move_op_to_xloc(dst_xloc: Val, op: Val, loc_map: Val, vmap: Val, fr: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        let sloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr);
        xa_be_x64_mov_xloc(dst_xloc, sloc, fr, st)
    } else if al_eq(head(dst_xloc), sym("xmm")) {
        xa_be_x64_load_op_xmm(op, tail(dst_xloc), loc_map, vmap, fr, data_map, st)
    } else {
        xa_be_x64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st)
    }
}

pub fn xa_be_x64_mir_use_kind(opstr: Val) -> Val {
    let n = opstr.len();
    if ((n < 4) || (!(al_at(opstr, 0) == 108))) {
        0
    } else {
        match al_at(opstr, 2) {
            115 => {
                if ((opstr == "l.sdiv") || (opstr == "l.srem")) {
                    1
                } else if ((opstr == "l.shl") || (opstr == "l.shr") || (opstr == "l.sar")) {
                    2
                } else if (opstr == "l.sys") {
                    5
                } else {
                    0
                }
            }
            117 => {
                if ((opstr == "l.udiv") || (opstr == "l.urem") || (opstr == "l.umulh")) {
                    1
                } else {
                    0
                }
            }
            109 => {
                if (opstr == "l.mulh") {
                    1
                } else if (opstr == "l.memcpy") {
                    4
                } else {
                    0
                }
            }
            99 => {
                if (opstr == "l.cas") {
                    3
                } else {
                    0
                }
            }
            _ => {
                0
            }
        }
    }
}

/// Pack per-instruction register-constraint configuration (op name, arg/ret regs, CAS index)
/// for MIR use-list construction.
pub fn xa_be_x64_mir_mk_use_cfg(opstr: Val, raw_args: Val, target: Val, fixed_call_p: Val, ret_p: Val) -> Val {
    let ukind = (if al_truthy(fixed_call_p) { 0 } else { xa_be_x64_mir_use_kind(opstr) });
    let arg_regs = if al_truthy(fixed_call_p) {
        (if al_truthy(ret_p) { xa_air_ra_tgt_rets(target) } else { xa_air_ra_tgt_args(target) })
    } else {
        None
    };
    let n_targs = (if arg_regs.is_none() { 0 } else { xa_list_len(arg_regs) });
    let tfp = (if al_truthy(fixed_call_p) { xa_air_ra_tgt_fp(target) } else { None });
    let cas_old_idx = if ((ukind == 3) && pairp(raw_args) && al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type"))) {
        3
    } else {
        2
    };
    vec![ukind, arg_regs, tfp, fixed_call_p, cas_old_idx, n_targs]
}

/// Fast path when an instruction has NO fixed-register operand constraints (90%+ of MIR instructions)
pub fn xa_be_x64_mir_add_uses_nofixed(raw_args: Val, vmap: Val, vrep_m: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
        } else {
            let vid = vmap.get(xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
            } else {
                let rep0 = vrep_m.get(vid);
                let con = if ((!rep0.is_none()) && ((rep0 == "f64") || (rep0 == "f32") || (rep0 == "simd"))) {
                    sym("fp")
                } else {
                    sym("any")
                };
                xa_be_x64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Translate AIR operand uses into MIR RA use constraints (SysV call/ret regs, rax for div/mulh/cas,
/// rcx for shifts, rdi/rsi/rdx for memcpy, Linux syscall regs), relaxing duplicate fixed uses of one vreg.
pub fn xa_be_x64_mir_add_uses_raw(raw_args: Val, raw_idx: Val, vmap: Val, vrep_m: Val, ucfg: Val, gidx: Val, fidx: Val, fixed_seen: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
        } else {
            let vid = vmap.get(xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
            } else {
                let rep0 = vrep_m.get(vid);
                let fp_or_simd = ((!rep0.is_none()) && ((rep0 == "f64") || ((rep0 == "f32") || (rep0 == "simd"))));
                let ukind = nth(0, ucfg);
                let targs = nth(1, ucfg);
                let tfp = nth(2, ucfg);
                let fixed_call_p = nth(3, ucfg);
                let cas_old_idx = nth(4, ucfg);
                let n_targs = nth(5, ucfg);
                let con_raw = (if al_truthy(fixed_call_p) { (if al_truthy(fp_or_simd) { (if (fidx < 8) { vec![sym("fixed"), nth(fidx, tfp)] } else { sym("fp") }) } else { (if (gidx < n_targs) { vec![sym("fixed"), nth(gidx, targs)] } else { sym("any") }) }) } else { (if ((ukind == 1) && (raw_idx == 0)) { vec![sym("fixed"), "rax"] } else { (if ((ukind == 2) && (raw_idx == 1)) { vec![sym("fixed"), "rcx"] } else { (if ((ukind == 3) && (raw_idx == cas_old_idx)) { vec![sym("fixed"), "rax"] } else { (if ((ukind == 4) && (raw_idx == 0)) { vec![sym("fixed"), "rdi"] } else { (if ((ukind == 4) && (raw_idx == 1)) { vec![sym("fixed"), "rsi"] } else { (if ((ukind == 4) && (raw_idx == 2)) { vec![sym("fixed"), "rdx"] } else { (if ((ukind == 5) && (raw_idx < 7)) { vec![sym("fixed"), nth(raw_idx, vec!["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"])] } else { (if al_truthy(fp_or_simd) { sym("fp") } else { sym("any") }) }) }) }) }) }) }) }) });
                let is_fixed = (pairp(con_raw) && al_eq(head(con_raw), sym("fixed")));
                let dup_fixed = if al_truthy(is_fixed) {
                    ((!fixed_seen.is_none()) && fixed_seen.contains_key(vid))
                } else {
                    None
                };
                let con = if al_truthy(dup_fixed) {
                    (if al_truthy(fp_or_simd) { sym("fp") } else { sym("any") })
                } else {
                    con_raw
                };
                let fseen1 = if (al_truthy(is_fixed) && (!al_truthy(dup_fixed))) {
                    map_put((if fixed_seen.is_none() { HashMap::new() } else { fixed_seen }), vid, true)
                } else {
                    fixed_seen
                };
                let gidx1 = (if (al_truthy(fixed_call_p) && (!al_truthy(fp_or_simd))) { al_wrap((gidx + 1)) } else { gidx });
                let fidx1 = (if (al_truthy(fixed_call_p) && al_truthy(fp_or_simd)) { al_wrap((fidx + 1)) } else { fidx });
                xa_be_x64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx1, fidx1, fseen1, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Identify x86-64 two-address ALU/FP ops whose destination prefers tying to operand 0 in RA.
pub fn xa_be_x64_mir_2addr_p(opstr: Val) -> Val {
    if ((opstr.len() < 4) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        match al_at(opstr, 2) {
            97 => {
                ((opstr == "l.add") || ((opstr == "l.and") || (opstr == "l.add.ovf")))
            }
            115 => {
                (
                    (opstr == "l.sub") ||
                    ((opstr == "l.shl") || ((opstr == "l.shr") || ((opstr == "l.sar") || (opstr == "l.sub.ovf"))))
                )
            }
            111 => {
                (opstr == "l.or")
            }
            120 => {
                (opstr == "l.xor")
            }
            102 => {
                ((opstr == "l.fadd") || ((opstr == "l.fsub") || ((opstr == "l.fmul") || (opstr == "l.fdiv"))))
            }
            112 => {
                (opstr == "l.ptr.add")
            }
            _ => {
                None
            }
        }
    }
}

/// Use index the destination of a SIMD op prefers to share (RA `tied` hint), or nil: `v.fma` accumulates into its
/// addend (vfmadd231 dst = a*b + dst), 128-bit `v.add`/`v.mul`/`v.cmpeq` are 2-address SSE (dst op= src), and a
/// `v.extract`/`v.widen` reusing its dying source register needs no copy.
pub fn xa_be_x64_mir_v_tie_idx(opstr: Val, raw_args: Val, dsts: Val) -> Val {
    if (opstr == "v.fma") {
        if ((xa_list_len(raw_args) == 3) &&
            al_eq(xa_air_v_op_tag(nth(0, raw_args)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(1, raw_args)), sym("var")) &&
            al_eq(xa_air_v_op_tag(nth(2, raw_args)), sym("var"))) {
            2
        } else {
            None
        }
    } else if ((opstr == "v.add") || (opstr == "v.mul") || (opstr == "v.cmpeq") || (opstr == "v.or")) {
        if (pairp(raw_args) &&
            al_eq(xa_air_v_op_tag(head(raw_args)), sym("var")) &&
            pairp(dsts) &&
            (xa_air_type_bytes(xa_air_v_dst_type(head(dsts))) <= 16)) {
            0
        } else {
            None
        }
    } else if ((opstr == "v.extract") || (opstr == "v.widen")) {
        let src = if (pairp(raw_args) && al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type"))) {
            tail(raw_args)
        } else {
            raw_args
        };
        if (pairp(src) && al_eq(xa_air_v_op_tag(head(src)), sym("var"))) {
            0
        } else {
            None
        }
    } else {
        None
    }
}

/// Attach x86-64 RA definition constraints (fixed rax/rdx for div/rem/mulh/cas/cycles/sys,
/// tied-0 for 2-address ops, ABI return registers for calls) to an instruction's defs.
pub fn xa_be_x64_mir_def_fixed0(opstr: Val) -> Val {
    if ((opstr.len() < 4) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        match al_at(opstr, 2) {
            115 => {
                if (opstr == "l.sdiv") {
                    "rax"
                } else if (opstr == "l.srem") {
                    "rdx"
                } else if (opstr == "l.sys") {
                    "rax"
                } else {
                    None
                }
            }
            117 => {
                if (opstr == "l.udiv") {
                    "rax"
                } else if ((opstr == "l.urem") || (opstr == "l.umulh")) {
                    "rdx"
                } else {
                    None
                }
            }
            99 => {
                if ((opstr == "l.cas") || (opstr == "l.cycles")) {
                    "rax"
                } else {
                    None
                }
            }
            109 => {
                if (opstr == "l.mulh") {
                    "rdx"
                } else {
                    None
                }
            }
            _ => {
                None
            }
        }
    }
}

pub fn xa_be_x64_mir_build_defs_loop(dvids: Val, idx: Val, vrep_m: Val, fixed0: Val, trets: Val, n_trets: Val, tfp: Val, call_or_ret: Val, tied0_ok: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    if dvids.is_none() {
        reverse(acc)
    } else {
        let vid = head(dvids);
        let rep0 = vrep_m.get(vid);
        let fp_or_simd = ((!rep0.is_none()) && ((rep0 == "f64") || ((rep0 == "f32") || (rep0 == "simd"))));
        let con = (if ((idx == 0) && (!fixed0.is_none())) { vec![sym("fixed"), fixed0] } else { (if ((idx == 0) && al_truthy(tied0_ok)) { vec![sym("tied"), (if numberp(tied0_ok) { tied0_ok } else { 0 })] } else { (if al_truthy(call_or_ret) { (if al_truthy(fp_or_simd) { (if (fidx < 8) { vec![sym("fixed"), nth(fidx, tfp)] } else { sym("fp") }) } else { (if (gidx < n_trets) { vec![sym("fixed"), nth(gidx, trets)] } else { sym("any") }) }) } else { (if al_truthy(fp_or_simd) { sym("fp") } else { sym("any") }) }) }) });
        let gidx1 = (if (al_truthy(call_or_ret) && (!al_truthy(fp_or_simd))) { al_wrap((gidx + 1)) } else { gidx });
        let fidx1 = (if (al_truthy(call_or_ret) && al_truthy(fp_or_simd)) { al_wrap((fidx + 1)) } else { fidx });
        xa_be_x64_mir_build_defs_loop(tail(dvids), al_wrap((idx + 1)), vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc))
    }
}

pub fn xa_be_x64_mir_build_defs(dvids: Val, idx: Val, vrep_m: Val, opstr: Val, target: Val, call_p: Val, ret_p: Val, tied0_ok: Val, gidx: Val, fidx: Val, acc: Val) -> Val {
    let call_or_ret = (if al_truthy(call_p) { call_p } else { ret_p });
    let fixed0 = (if al_truthy(call_or_ret) { None } else { xa_be_x64_mir_def_fixed0(opstr) });
    let trets = (if al_truthy(call_or_ret) { xa_air_ra_tgt_rets(target) } else { None });
    let n_trets = (if al_truthy(call_or_ret) { xa_list_len(trets) } else { 0 });
    let tfp = (if al_truthy(call_or_ret) { xa_air_ra_tgt_fp(target) } else { None });
    xa_be_x64_mir_build_defs_loop(dvids, idx, vrep_m, fixed0, trets, n_trets, tfp, call_or_ret, tied0_ok, gidx, fidx, acc)
}

/// Lower one AIR instruction to an RA MIR instruction with exact safepoint/call/arena/catch
/// flags, hardware clobber sets, and fixed/tied operand constraints.
pub fn xa_be_x64_mir_inst(ins: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let opstr = (if stringp(op0) { op0 } else { op0.to_string() });
    let c0 = (if (opstr.len() > 0) { al_at(opstr, 0) } else { 0 });
    let raw_args = xa_air_inst_args(ins);
    let def_vids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None);
    if (c0 == 108) {
        let c2 = (if (opstr.len() > 2) { al_at(opstr, 2) } else { 0 });
        let alloc_p = ((c2 == 97) && ((opstr == "l.alloc") || (opstr == "l.alloc.fill")));
        let cold_alloc_p = (if al_truthy(alloc_p) { (opstr == "l.alloc") } else { None });
        let wb_p = ((c2 == 115) && (opstr == "l.store.wb"));
        let memset_p = ((c2 == 109) && (opstr == "l.memset"));
        let flags = (if al_truthy(cold_alloc_p) { 257 } else { (if al_truthy(alloc_p) { 1 } else { 0 }) });
        let clobbers = (if al_truthy(cold_alloc_p) { vec!["rax", "rcx"] } else { (if (al_truthy(alloc_p) || al_truthy(wb_p) || al_truthy(memset_p)) { all_caller_clobs } else { (if (c2 == 115) { (if (opstr == "l.sys") { vec!["rax", "rcx", "r11", "rdi", "rsi", "rdx", "r10", "r8", "r9"] } else { (if ((opstr == "l.sdiv") || (opstr == "l.srem")) { vec!["rax", "rdx"] } else { None }) }) } else { (if (c2 == 117) { if ((opstr == "l.udiv") || (opstr == "l.urem") || (opstr == "l.umulh")) {
            vec!["rax", "rdx"]
        } else {
            None
        } } else { (if (c2 == 99) { (if (opstr == "l.cas") { vec!["rax"] } else { (if (opstr == "l.cpu.has") { vec!["rax", "rcx", "rdx"] } else { (if (opstr == "l.cycles") { vec!["rax", "rdx"] } else { None }) }) }) } else { (if (c2 == 109) { (if (opstr == "l.memcpy") { vec!["rdi", "rsi", "rdx", "rcx"] } else { (if (opstr == "l.mulh") { vec!["rax", "rdx"] } else { None }) }) } else { None }) }) }) }) }) });
        let ukind = xa_be_x64_mir_use_kind(opstr);
        let uses = if (ukind == 0) {
            xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        } else {
            {
                let cas_old_idx = if ((ukind == 3) && pairp(raw_args) && al_eq(xa_air_v_op_tag(head(raw_args)), sym("imm-type"))) {
                    3
                } else {
                    2
                };
                xa_be_x64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, vec![ukind, None, None, None, cas_old_idx, 0], 0, 0, None, None)
            }
        };
        let tied0_ok = if al_truthy(xa_be_x64_mir_2addr_p(opstr)) {
            if al_truthy(xa_air_ra_bridge_raw_arg0_var_p(raw_args)) {
                (pairp(uses) && pairp(def_vids))
            } else {
                None
            }
        } else {
            None
        };
        let defs = (if ((c2 == 99) && (opstr == "l.clo.self")) { None } else { (if def_vids.is_none() { None } else { {
            let fixed0 = xa_be_x64_mir_def_fixed0(opstr);
            xa_be_x64_mir_build_defs_loop(def_vids, 0, vrep_m, fixed0, None, 0, None, None, tied0_ok, 0, 0, None)
        } }) });
        xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    } else if (c0 == 118) {
        let uses = xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
        let tie = if (pairp(uses) && pairp(def_vids)) {
            xa_be_x64_mir_v_tie_idx(opstr, raw_args, xa_air_inst_dsts(ins))
        } else {
            None
        };
        let defs = if def_vids.is_none() {
            None
        } else {
            xa_be_x64_mir_build_defs_loop(def_vids, 0, vrep_m, None, None, 0, None, None, tie, 0, 0, None)
        };
        xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
    } else {
        let attrs = xa_air_inst_attrs(ins);
        let call_p = if (c0 == 99) {
            ((opstr == "call") || ((opstr == "call.u") || ((opstr == "call.clo") || (opstr == "call.rt"))))
        } else {
            (opstr == "h.mv.call")
        };
        let clo_call_p = ((opstr == "call.clo") || (opstr == "h.mv.call"));
        let rt_call_p = ((c0 == 99) && (opstr == "call.rt"));
        let rt_callee = (if (al_truthy(rt_call_p) && pairp(raw_args)) { xa_air_v_callee_name(raw_args) } else { None });
        let rt_gc_p = (if rt_callee.is_none() { true } else { (!al_truthy(xa_be_x64_rt_nogc_p(rt_callee))) });
        let nogc_call_p = if al_truthy(rt_call_p) {
            if al_truthy(if (!al_truthy(rt_gc_p)) {
                    true
                } else {
                    if pairp(attrs) {
                        {
                            let ng_attr = xa_air_v_get_attr(attrs, "nogc");
                            (
                                (!ng_attr.is_none()) &&
                                ((!tail(ng_attr).is_none()) && ((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28) == 0))
                            )
                        }
                    } else {
                        None
                    }
                }) {
                (attrs.is_none() || (xa_air_v_has_attr_p(attrs, "safepoint")).is_none())
            } else {
                None
            }
        } else {
            None
        };
        let arena_enter_p = ((c0 == 104) && (opstr == "h.arena.enter"));
        let arena_exit_p = ((c0 == 104) && (opstr == "h.arena.exit"));
        let catch_enter_p = ((c0 == 104) && (opstr == "h.catch.enter"));
        let catch_exit_p = ((c0 == 104) && (opstr == "h.catch.exit"));
        let clo_new_sp_p = ((c0 == 104) && ((opstr == "h.clo.new") && (xa_list_len(raw_args) > 1)));
        let safepoint_p = al_or(
            (if al_truthy(call_p) { (!al_truthy(nogc_call_p)) } else { None }),
            || if al_truthy(arena_exit_p) {
                arena_exit_p
            } else {
                if al_truthy(catch_enter_p) {
                    catch_enter_p
                } else {
                    if al_truthy(clo_new_sp_p) {
                        clo_new_sp_p
                    } else {
                        (if (c0 == 104) { xa_air_ra_bridge_is_h_gc_op_p(opstr) } else { None })
                    }
                }
            }
        );
        let f0 = (if al_truthy(safepoint_p) { 1 } else { 0 });
        let f1 = (if al_truthy(call_p) { (f0 | 2) } else { f0 });
        let f4 = (if al_truthy(arena_enter_p) { (f1 | 16) } else { f1 });
        let f5 = (if al_truthy(arena_exit_p) { (f4 | 32) } else { f4 });
        let f6 = (if al_truthy(catch_enter_p) { (f5 | 64) } else { f5 });
        let flags = (if al_truthy(catch_exit_p) { (f6 | 128) } else { f6 });
        let clobbers = if (al_truthy(call_p) ||
                al_truthy(arena_exit_p) ||
                al_truthy(safepoint_p) ||
                al_truthy(arena_enter_p)) {
            all_caller_clobs
        } else {
            None
        };
        let var_rt_p = if al_truthy(rt_call_p) {
            (if (!rt_callee.is_none()) { xa_be_x64_rt_variadic_p(rt_callee) } else { None })
        } else {
            None
        };
        let fixed_call_p = (if al_truthy(call_p) { ((!al_truthy(clo_call_p)) && (!al_truthy(var_rt_p))) } else { None });
        let uses = if al_truthy(fixed_call_p) {
            {
                let ucfg = xa_be_x64_mir_mk_use_cfg(opstr, raw_args, target, true, None);
                xa_be_x64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, ucfg, 0, 0, None, None)
            }
        } else {
            xa_be_x64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        };
        let defs = if def_vids.is_none() {
            None
        } else {
            xa_be_x64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, None, 0, 0, None)
        };
        xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    }
}

/// Collect vreg ids defined by l.clo.self in a block so they are captured from r10 at function entry.
pub fn xa_be_x64_collect_clo_self_insts(insts: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (al_eq(op, sym("l.clo.self")) || (op == "l.clo.self")) {
            let dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None);
            xa_be_x64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, xa_rev_prepend(dvids, acc))
        } else {
            xa_be_x64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, acc)
        }
    }
}

/// Scan all blocks for l.clo.self destinations so entry block parameters keep closure-self live.
pub fn xa_be_x64_collect_clo_self_blks(blocks: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let acc1 = xa_be_x64_collect_clo_self_insts(insts, 0, xa_air_v_ninsts(insts), vmap, acc);
        xa_be_x64_collect_clo_self_blks(blocks, al_wrap((i + 1)), n, vmap, acc1)
    }
}

/// Convert a block's AIR instructions into a list of RA MIR instructions.
pub fn xa_be_x64_mir_insts_loop(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_x64_mir_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(xa_be_x64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs), acc))
    }
}

pub fn xa_be_x64_mir_insts_rev(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val, fmask: Val) -> Val {
    if (i >= n) {
        cons(acc, fmask)
    } else {
        let mi = xa_be_x64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs);
        xa_be_x64_mir_insts_rev(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(mi, acc), (fmask | xa_air_ra_minst_flags(mi)))
    }
}

/// Runtime error routines (rt_err_* and fatal/OOB diagnostics) that mark a calling block as an error path; only a
/// layout/spill-weight hint, so a wrong or missing name costs speed, never correctness.
pub fn xa_be_x64_noreturn_rt_p(nm: Val) -> Val {
    (
        stringp(nm) &&
        (
            (
                (nm.len() > 7) &&
                ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_err_")
            ) ||
            (
                (nm == "rt_prim_oob") ||
                (
                    (nm == "rt_prim_oob_val") ||
                    (
                        (nm == "rt_div_zero") ||
                        (
                            (nm == "rt_fatal_str") ||
                            (
                                (nm == "rt_gc_oom") ||
                                ((nm == "rt_sb_stack_err") || ((nm == "rt_b_error") || (nm == "rt_sandbox_fuel_err")))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// True when an AIR block calls a never-returning runtime routine (so the RA lays it out and weighs it as cold).
pub fn xa_be_x64_blk_noreturn_call_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        if (((op == "call.rt") || (op == "call") || (op == "call.u")) &&
            al_truthy(xa_be_x64_noreturn_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins))))) {
            true
        } else {
            xa_be_x64_blk_noreturn_call_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Lower every AIR block and terminator into RA MIR blocks, marking frame-retaining
/// tailcalls (tailcall.clo, variadic tailcall.rt) as safepoint calls and wiring abnormal catch edges.
pub fn xa_be_x64_mir_blocks_loop(blocks: Val, i: Val, n: Val, bmap: Val, bpvids: Val, vmap: Val, vrep_m: Val, abn_edges_m: Val, target: Val, all_caller_clobs: Val, clo_self_vids: Val, blk_acc: Val, sp_p: Val, catch_p: Val) -> Val {
    if (i >= n) {
        vec![xa_air_list_to_vec(reverse(blk_acc)), sp_p, catch_p]
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let cold_p = al_or(
            (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "cold") } else { None }),
            || (if (i > 0) { xa_be_x64_blk_noreturn_call_p(insts, 0, ni) } else { None })
        );
        let handler_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "handler") } else { None });
        let params0 = al_vec_ref(bpvids, i);
        let params = if ((i == 0) && pairp(clo_self_vids)) {
            xa_append_fast(params0, clo_self_vids)
        } else {
            params0
        };
        let mi_res = xa_be_x64_mir_insts_rev(insts, 0, ni, vmap, vrep_m, target, all_caller_clobs, None, 0);
        let minsts_rev = head(mi_res);
        let body_fmask = tail(mi_res);
        let tm = xa_air_blk_term(blk);
        let tm_op0 = xa_air_term_op(tm);
        let tm_op = (if stringp(tm_op0) { tm_op0 } else { tm_op0.to_string() });
        let tm_args = xa_air_term_args(tm);
        let tcall_p = xa_air_v_tailcall_op_p(tm_op);
        let clo_tcall_p = (tm_op == "tailcall.clo");
        let ret_p = (tm_op == "ret");
        let cret_p = (tm_op == "h.catch-ret");
        let user_trap_p = (
            (tm_op == "trap") &&
            (pairp(tm_args) && (xa_air_v_op_arg1(head(tm_args)).to_string() == "user"))
        );
        let var_trt_p = if (tm_op == "tailcall.rt") {
            (if pairp(tm_args) { xa_be_x64_rt_variadic_p(xa_air_v_callee_name(tm_args)) } else { None })
        } else {
            None
        };
        let tm_fixed_call_p = if al_truthy((if al_truthy(ret_p) { ret_p } else { tcall_p })) {
            ((!al_truthy(clo_tcall_p)) && (!al_truthy(var_trt_p)))
        } else {
            None
        };
        let tm_uses = if al_truthy(tm_fixed_call_p) {
            {
                let tm_ucfg = xa_be_x64_mir_mk_use_cfg(tm_op, tm_args, target, true, ret_p);
                xa_be_x64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None)
            }
        } else {
            xa_be_x64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None)
        };
        let retaining_call_p = (if al_truthy(clo_tcall_p) { clo_tcall_p } else { var_trt_p });
        let tm_flags = ((if al_truthy(retaining_call_p) { 2 } else { 0 }) | if (al_truthy(retaining_call_p) || al_truthy(cret_p) || al_truthy(user_trap_p)) {
            1
        } else {
            0
        });
        let tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags);
        let minsts = reverse(cons(tm_minst, minsts_rev));
        let all_fmask = (body_fmask | tm_flags);
        let hcase_refs = xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None);
        let trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None);
        let abn_succs = abn_edges_m.get(i);
        let succs = xa_air_ra_iset_from_list(xa_append_fast(abn_succs, xa_append_fast(head(hcase_refs), head(trefs))));
        let ecs = xa_append_fast(tail(hcase_refs), tail(trefs));
        let blk_catch = if al_truthy(handler_p) {
            handler_p
        } else {
            (if (!((all_fmask & 192) == 0)) { true } else { cret_p })
        };
        let blk_sp = (if al_truthy(blk_catch) { blk_catch } else { (!((all_fmask & 1) == 0)) });
        let mblk = xa_air_ra_mk_mblk_h(i, bname, cold_p, handler_p, params, minsts, succs, ecs);
        xa_be_x64_mir_blocks_loop(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, cons(mblk, blk_acc), (if al_truthy(sp_p) { sp_p } else { blk_sp }), (if al_truthy(catch_p) { catch_p } else { blk_catch }))
    }
}

/// Build the x86-64 MIR function, vreg/block maps, representation map, and closure-self
/// vreg list needed to drive register allocation.
pub fn xa_be_x64_build_mir(air_fn: Val, target: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    let nblks = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let vars = xa_air_v_ordered_vars(air_fn);
    let vr = xa_air_ra_bridge_vregs_loop(vars, valtbl, 0, HashMap::new(), HashMap::new(), None);
    let vmap = nth(0, vr);
    let vrep_m = nth(1, vr);
    let vregs = nth(2, vr);
    let bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, HashMap::new());
    let bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None);
    let clo_self_vids = xa_be_x64_collect_clo_self_blks(blocks, 0, nblks, vmap, None);
    let all_caller_clobs = xa_air_ra_tgt_all_caller(target);
    let abn_edges_m = if ((nblks == 0) || (!(al_truthy(xa_air_ra_blocks_have_handler_p(blocks, 0, nblks))))) {
        HashMap::new()
    } else {
        xa_air_ra_bridge_catch_wl(
            xa_air_ra_q_push(0, cons(None, None)),
            map_put(HashMap::new(), 0, true),
            blocks,
            bmap,
            map_put(HashMap::new(), 0, None),
            HashMap::new()
        )
    };
    let bres = xa_be_x64_mir_blocks_loop(blocks, 0, nblks, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, clo_self_vids, None, None, None);
    vec![
        xa_air_ra_mk_mfn(
            xa_air_fn_name(air_fn),
            vregs,
            nth(0, bres),
            nth(1, bres),
            nth(2, bres),
            xa_air_fn_attrs(air_fn)
        ),
        vmap,
        vrep_m,
        bmap,
        clo_self_vids
    ]
}

/// Emit prologue + entry parameter setup
/// Push `cnt` tagged-nil (7) qwords in a counted prologue to zero-initialize GC spill/staging slots.
pub fn xa_be_x64_push_nil_slots(cnt: Val, st: Val) -> Val {
    if (cnt <= 0) {
        st
    } else {
        xa_be_x64_push_nil_slots(al_wrap((cnt - 1)), xa_be_x64_emit(vec![20, 7], st))
    }
}

/// Push callee-saved root GPRs directly into the counted GC frame area so GC scans and updates them.
pub fn xa_be_x64_push_roots(regs: Val, st: Val) -> Val {
    if regs.is_none() {
        st
    } else {
        xa_be_x64_push_roots(tail(regs), xa_be_x64_emit(vec![18, xa_be_x64_gpr_id(head(regs))], st))
    }
}

/// Save callee-saved GPRs to their raw rbp-relative slots in uncounted (non-GC) frames.
pub fn xa_be_x64_save_raw_roots(pairs: Val, st: Val) -> Val {
    if pairs.is_none() {
        st
    } else {
        let p = head(pairs);
        let rid = xa_be_x64_gpr_id(head(p));
        let off = tail(p);
        xa_be_x64_save_raw_roots(tail(pairs), xa_be_x64_emit(vec![3, 5, off, rid], st))
    }
}

/// Reload callee-saved root GPRs from the counted GC slots [rbp - 16 - 8*idx] during epilogue or catch entry.
pub fn xa_be_x64_restore_roots_counted(regs: Val, idx: Val, st: Val) -> Val {
    if regs.is_none() {
        st
    } else {
        let rid = xa_be_x64_gpr_id(head(regs));
        let off = xa_be_x64_gc_slot_off(idx);
        xa_be_x64_restore_roots_counted(tail(regs), al_wrap((idx + 1)), xa_be_x64_emit(vec![2, rid, 5, off], st))
    }
}

/// Reload callee-saved GPRs from their raw rbp-relative save slots in uncounted epilogues.
pub fn xa_be_x64_restore_roots_raw(pairs: Val, st: Val) -> Val {
    if pairs.is_none() {
        st
    } else {
        let p = head(pairs);
        let rid = xa_be_x64_gpr_id(head(p));
        let off = tail(p);
        xa_be_x64_restore_roots_raw(tail(pairs), xa_be_x64_emit(vec![2, rid, 5, off], st))
    }
}

/// When (prof-fid N) is set, increment call counter xpc_N_c and record entry RDTSC into the frame.
pub fn xa_be_x64_emit_prof_entry(fr: Val, st: Val) -> Val {
    let fid = xa_be_x64_fr_prof_fid(fr);
    if fid.is_none() {
        st
    } else {
        let clbl = concat("xpc_", fid.to_string(), "_c");
        let poff = xa_be_x64_fr_prof_off(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![16, 11, clbl], __th_1);
        let __th_3 = xa_be_x64_emit(vec![11, 11, 1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![17, clbl, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![18, 2], __th_4);
        let __th_6 = xa_be_x64_emit(vec![18, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![68], __th_6);
        let __th_8 = xa_be_x64_emit(vec![34, 2, 32], __th_7);
        let __th_9 = xa_be_x64_emit(vec![25, 0, 2], __th_8);
        let __th_10 = xa_be_x64_emit(vec![3, 5, poff, 0], __th_9);
        let __th_11 = xa_be_x64_emit(vec![19, 0], __th_10);
        xa_be_x64_emit(vec![19, 2], __th_11)
    }
}

/// When (prof-fid N) is set, add elapsed RDTSC cycles since entry into accumulator xpc_N_t.
pub fn xa_be_x64_emit_prof_exit(fr: Val, st: Val) -> Val {
    let fid = xa_be_x64_fr_prof_fid(fr);
    if fid.is_none() {
        st
    } else {
        let tlbl = concat("xpc_", fid.to_string(), "_t");
        let poff = xa_be_x64_fr_prof_off(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![18, 2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![18, 0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![68], __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, 2, 32], __th_4);
        let __th_6 = xa_be_x64_emit(vec![25, 0, 2], __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, 11, 5, poff], __th_6);
        let __th_8 = xa_be_x64_emit(vec![24, 0, 11], __th_7);
        let __th_9 = xa_be_x64_emit(vec![16, 11, tlbl], __th_8);
        let __th_10 = xa_be_x64_emit(vec![23, 11, 0], __th_9);
        let __th_11 = xa_be_x64_emit(vec![17, tlbl, 11], __th_10);
        let __th_12 = xa_be_x64_emit(vec![19, 0], __th_11);
        xa_be_x64_emit(vec![19, 2], __th_12)
    }
}

/// Flatten string/symbol/list entry alias specifications into a list of assembly label names.
pub fn xa_be_x64_collect_entry_names(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let x = head(xs);
        if stringp(x) {
            xa_be_x64_collect_entry_names(tail(xs), cons(x, acc))
        } else if symbolp(x) {
            xa_be_x64_collect_entry_names(tail(xs), cons(symbol_to_string(x), acc))
        } else if pairp(x) {
            if al_truthy(xa_air_proper_list_p(x)) {
                xa_be_x64_collect_entry_names(xa_append_fast(x, tail(xs)), acc)
            } else {
                xa_be_x64_collect_entry_names(tail(xs), acc)
            }
        } else {
            xa_be_x64_collect_entry_names(tail(xs), acc)
        }
    }
}

/// Extract additional public entry labels declared via (entry ...) function attributes.
pub fn xa_be_x64_fn_entry_aliases(attrs: Val, acc: Val) -> Val {
    if attrs.is_none() {
        reverse(acc)
    } else {
        let it = head(attrs);
        if (pairp(it) && (head(it).to_string() == "entry") && pairp(tail(it))) {
            xa_be_x64_fn_entry_aliases(tail(attrs), xa_be_x64_collect_entry_names(tail(it), acc))
        } else {
            xa_be_x64_fn_entry_aliases(tail(attrs), acc)
        }
    }
}

/// Emit label definitions for all extra function entry aliases at the function's start address.
pub fn xa_be_x64_emit_entry_aliases(aliases: Val, st: Val) -> Val {
    if aliases.is_none() {
        st
    } else {
        xa_be_x64_emit_entry_aliases(tail(aliases), xa_be_x64_emit(vec![0, head(aliases)], st))
    }
}

/// Emit the sandbox fuel tick: decrement the gs:[328] budget through r11 and `jl rt_sandbox_fuel_err` once it goes
/// negative (direct jump: only valid where rsp == 8 mod 16, i.e. a function entry or a frameless body).
pub fn xa_be_x64_emit_sb_fuel(st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![70, 11, 328], __th_1);
    let __th_3 = xa_be_x64_emit(vec![12, 11, 1], __th_2);
    let __th_4 = xa_be_x64_emit(vec![71, 328, 11], __th_3);
    xa_be_x64_emit(vec![5, "l", "rt_sandbox_fuel_err"], __th_4)
}

/// Loop-header sandbox fuel tick: frameless functions keep rsp == 8 (mod 16) so the direct `jl` matches the callee
/// ABI; framed bodies sit at rsp == 0 (mod 16), so branch to a cold stub that CALLs rt_sandbox_fuel_err instead.
pub fn xa_be_x64_emit_sb_fuel_loop(frameless_p: Val, st: Val) -> Val {
    if al_truthy(frameless_p) {
        xa_be_x64_emit_sb_fuel(st)
    } else {
        let lr = xa_be_x64_new_lbl(".Lsbf_", st);
        let lsbf = head(lr);
        let __th_1 = tail(lr);
        let __th_2 = xa_be_x64_emit(vec![70, 11, 328], __th_1);
        let __th_3 = xa_be_x64_emit(vec![12, 11, 1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![71, 328, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![5, "l", lsbf], __th_4);
        let __th_6 = xa_be_x64_emit_cold(vec![0, lsbf], __th_5);
        let __th_7 = xa_be_x64_emit_cold(vec![9, "rt_sandbox_fuel_err"], __th_6);
        xa_be_x64_emit_cold(vec![75], __th_7)
    }
}

/// Emit the function entry label(s), gs:[504] stack overflow guard (unless noguard), the sandbox frame-size cap and
/// fuel tick (sandbox JIT units), counted/uncounted/frameless frame setup, callee-root saves, and optional profiler hook.
pub fn xa_be_x64_emit_prologue_opts(fn_lbl: Val, aliases: Val, noguard_p: Val, fr: Val, st: Val) -> Val {
    let counted_p = xa_be_x64_fr_counted_p(fr);
    let frameless_p = xa_be_x64_fr_frameless_p(fr);
    let n_tot = xa_be_x64_fr_n_tot(fr);
    let saved_roots = xa_be_x64_fr_saved_roots(fr);
    let k_roots = xa_list_len(saved_roots);
    let raw_sub = xa_be_x64_fr_raw_sub(fr);
    let sb_p = (if (!al_truthy(noguard_p)) { xa_cmod_sandbox_p(nth(2, st)) } else { None });
    let _sb_fchk = if (al_truthy(sb_p) && (xa_be_x64_fr_tot_bytes(fr) > 32768)) {
        panic!("{}", "Sandbox frame size limit exceeded")
    } else {
        true
    };
    let st0 = xa_be_x64_emit_entry_aliases(aliases, xa_be_x64_emit(vec![0, fn_lbl], st));
    let st1a = if al_truthy(noguard_p) {
        st0
    } else {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![70, 11, 504], __th_1);
            let __th_3 = xa_be_x64_emit(vec![22, 4, 11], __th_2);
            xa_be_x64_emit(vec![5, "be", "rt_sb_stack_err"], __th_3)
        }
    };
    let st1 = (if al_truthy(sb_p) { xa_be_x64_emit_sb_fuel(st1a) } else { st1a });
    if al_truthy(frameless_p) {
        st1
    } else if al_truthy(counted_p) {
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![18, 5], __th_1);
            let __th_3 = xa_be_x64_emit(vec![1, 5, 4], __th_2);
            xa_be_x64_emit(vec![20, n_tot], __th_3)
        };
        let st3 = xa_be_x64_push_roots(saved_roots, st2);
        let st4 = xa_be_x64_push_nil_slots(al_wrap((n_tot - k_roots)), st3);
        let st5 = (if (raw_sub > 0) { xa_be_x64_emit(vec![12, 4, raw_sub], st4) } else { st4 });
        xa_be_x64_emit_prof_entry(fr, st5)
    } else {
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![18, 5], __th_1);
            let __th_3 = xa_be_x64_emit(vec![1, 5, 4], __th_2);
            xa_be_x64_emit(vec![20, 0], __th_3)
        };
        let __th_1 = (if (raw_sub > 0) { xa_be_x64_emit(vec![12, 4, raw_sub], st2) } else { st2 });
        let __th_2 = xa_be_x64_save_raw_roots(xa_be_x64_fr_saved_raw_offs(fr), __th_1);
        xa_be_x64_emit_prof_entry(fr, __th_2)
    }
}

/// Emit the standard guarded prologue with no extra entry aliases.
pub fn xa_be_x64_emit_prologue(fn_lbl: Val, fr: Val, st: Val) -> Val {
    xa_be_x64_emit_prologue_opts(fn_lbl, None, None, fr, st)
}

/// Restore callee-saved roots and tear down the rbp/rsp stack frame (no-op for frameless leaves).
pub fn xa_be_x64_emit_epilogue(fr: Val, st: Val) -> Val {
    if al_truthy(xa_be_x64_fr_frameless_p(fr)) {
        st
    } else if al_truthy(xa_be_x64_fr_counted_p(fr)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 4, 5], __th_2);
        xa_be_x64_emit(vec![19, 5], __th_3)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_restore_roots_raw(xa_be_x64_fr_saved_raw_offs(fr), __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 4, 5], __th_2);
        xa_be_x64_emit(vec![19, 5], __th_3)
    }
}

/// Build a fast lookup set of vreg ids whose RA live interval has a valid start position.
pub fn xa_be_x64_live_vids_map(ivs: Val, m: Val) -> Val {
    if ivs.is_none() {
        m
    } else {
        let iv = head(ivs);
        let s = xa_air_ra_iv_start(iv);
        xa_be_x64_live_vids_map(tail(ivs), (if (s >= 0) { map_put(m, xa_air_ra_iv_vid(iv), true) } else { m }))
    }
}

/// Bounds-check an overflow argument slot against the 1024-qword gs:[512..] thread-context buffer.
pub fn xa_be_x64_extra_arg_slot_ok_p(eidx: Val, rk: Val) -> Val {
    let nq = (if al_eq(rk, sym("simd")) { 2 } else { 1 });
    (al_wrap((eidx + nq)) <= 1024)
}

/// Split incoming parameters into SysV register parcopy pairs (6 GPR, 8 XMM) and gs:[512..]
/// overflow loads, skipping dead parameters.
pub fn xa_be_x64_entry_param_split(params: Val, gidx: Val, fidx: Val, eidx: Val, loc_map: Val, vmap: Val, live_m: Val, target: Val, reg_pairs: Val, extras: Val) -> Val {
    if params.is_none() {
        if (eidx > 1024) {
            panic!("{}", concat("x64 entry extra-args overflow: max 1024 qwords, got ", eidx.to_string()));
        } else {
            vec![reverse(reg_pairs), reverse(extras)]
        }
    } else {
        let p = head(params);
        let pname = xa_air_v_param_name(p);
        let pty = xa_air_v_param_type(p);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(pty));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let simd_p = al_eq(rk, sym("simd"));
        let vid0 = vmap.get(pname);
        let vid = (if vid0.is_none() { -1 } else { vid0 });
        let live_p = ((vid >= 0) && live_m.contains_key(vid));
        let loc_raw = (if (!al_truthy(live_p)) { None } else { loc_map.get(vid) });
        let loc = if ((!loc_raw.is_none()) && al_truthy(simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc_raw))) {
            vec![sym("simd-slot"), nth(1, loc_raw)]
        } else {
            loc_raw
        };
        let targs = xa_air_ra_tgt_args(target);
        let tfp = xa_air_ra_tgt_fp(target);
        if al_truthy(fp_or_simd) {
            if (fidx < 8) {
                xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), eidx, loc_map, vmap, live_m, target, (if loc.is_none() { reg_pairs } else { cons(cons(loc, nth(fidx, tfp)), reg_pairs) }), extras)
            } else {
                let next_eidx = al_wrap((eidx + (if al_truthy(simd_p) { 2 } else { 1 })));
                if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)))) {
                    panic!("{}", concat("x64 entry extra-args overflow at slot ", eidx.to_string()));
                } else {
                    xa_be_x64_entry_param_split(tail(params), gidx, al_wrap((fidx + 1)), next_eidx, loc_map, vmap, live_m, target, reg_pairs, (if loc.is_none() { extras } else { cons(vec![eidx, rk, loc], extras) }))
                }
            }
        } else if (gidx < 6) {
            xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, eidx, loc_map, vmap, live_m, target, (if loc.is_none() { reg_pairs } else { cons(cons(loc, nth(gidx, targs)), reg_pairs) }), extras)
        } else {
            if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr"))))) {
                panic!("{}", concat("x64 entry extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_x64_entry_param_split(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), loc_map, vmap, live_m, target, reg_pairs, (if loc.is_none() { extras } else { cons(vec![eidx, rk, loc], extras) }))
            }
        }
    }
}

/// Load overflow parameters (>6 GPR / >8 XMM) from gs:[512..] and clear gs:[200] extra-argc.
pub fn xa_be_x64_load_extra_params(extras: Val, fr: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_extra_params_loop(extras, fr, __th_1);
        xa_be_x64_emit(vec![150, 200, 0], __th_2)
    }
}

/// Emit per-slot loads from the thread-context extra-args buffer into allocated GPR/XMM/stack locations.
pub fn xa_be_x64_load_extra_params_loop(extras: Val, fr: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let it = head(extras);
        let eidx = nth(0, it);
        let rk = nth(1, it);
        let _chk = if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)) {
            None
        } else {
            panic!("{}", concat("x64 callee extra-args overflow at slot ", eidx.to_string()))
        };
        let xloc = xa_be_x64_resolve_loc_typed(nth(2, it), al_eq(rk, sym("simd")), fr);
        let off = al_wrap((512 + al_wrap((8 * eidx))));
        let st1 = (if al_eq(rk, sym("simd")) { if al_eq(head(xloc), sym("xmm")) {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, 0], __th_1);
                xa_be_x64_emit(vec![97, tail(xloc), 11, off], __th_2)
            }
        } else {
            {
                let tx = xa_be_x64_pick_xmm_temp(None);
                let tmp0 = xa_be_x64_fr_tmp0(fr);
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 11, 0], __th_2);
                let __th_4 = xa_be_x64_emit(vec![97, tx, 11, off], __th_3);
                let __th_5 = xa_be_x64_store_xmm(xloc, tx, fr, __th_4);
                xa_be_x64_emit(vec![97, tx, 5, tmp0], __th_5)
            }
        } } else { (if al_eq(rk, sym("fp")) { if al_eq(head(xloc), sym("xmm")) {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, off], __th_1);
                xa_be_x64_emit(vec![79, tail(xloc), 11], __th_2)
            }
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, off], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        } } else { (if al_eq(head(xloc), sym("gpr")) { xa_be_x64_emit(vec![70, tail(xloc), off], st) } else { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![70, 11, off], __th_1);
            xa_be_x64_store_gpr(xloc, 11, __th_2)
        } }) }) });
        xa_be_x64_load_extra_params_loop(tail(extras), fr, st1)
    }
}

/// Build entry parallel-copy pairs capturing closure-self from r10 for live l.clo.self vregs.
pub fn xa_be_x64_clo_self_pairs(vids: Val, loc_map: Val, live_m: Val, acc: Val) -> Val {
    if vids.is_none() {
        reverse(acc)
    } else {
        let vid = head(vids);
        let live_p = live_m.contains_key(vid);
        let loc = (if al_truthy(live_p) { loc_map.get(vid) } else { None });
        xa_be_x64_clo_self_pairs(tail(vids), loc_map, live_m, (if loc.is_none() { acc } else { cons(cons(loc, "r10"), acc) }))
    }
}

/// Resolve and emit cycle-free entry parameter and r10 closure-self copies plus overflow arg loads.
pub fn xa_be_x64_emit_entry_params(air_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, target: Val, clo_self_vids: Val, st: Val) -> Val {
    let params = xa_air_fn_params(air_fn);
    let live_m = xa_be_x64_fr_live_m(fr);
    let sp = xa_be_x64_entry_param_split(params, 0, 0, 0, loc_map, vmap, live_m, target, None, None);
    let clo_pairs = xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None);
    let reg_pairs = xa_append_fast(nth(0, sp), clo_pairs);
    let extras = nth(1, sp);
    let movs = (if reg_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(reg_pairs, "r11") });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("Entry parcopy error: ", nth(1, movs)));
    } else {
        let st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st);
        xa_be_x64_load_extra_params(extras, fr, st1)
    }
}

/// Map immediate multipliers 3, 5, and 9 to LEA SIB scale shifts (1, 2, 3) for single-cycle multiply.
pub fn xa_be_x64_mul_lea_sc(imm: Val) -> Val {
    if (imm == 3) {
        1
    } else if (imm == 5) {
        2
    } else if (imm == 9) {
        3
    } else {
        0
    }
}

pub fn xa_be_x64_pow2_shift_loop(n: Val, sh: Val) -> Val {
    if (n == 1) {
        sh
    } else if ((n & 1) == 1) {
        -1
    } else {
        xa_be_x64_pow2_shift_loop((n >> 1), al_wrap((sh + 1)))
    }
}

pub fn xa_be_x64_pow2_shift(imm: Val) -> Val {
    if ((imm >= 2) && ((imm & al_wrap((imm - 1))) == 0)) {
        xa_be_x64_pow2_shift_loop(imm, 0)
    } else {
        -1
    }
}

pub fn xa_be_x64_w64_p(dty: Val) -> Val {
    ((dty == "i64") || ((dty == "val") || (dty == "ptr")))
}

/// Helper for 2-operand ALU on GPRs (handles any combination of reg/mem/imm)
pub fn xa_be_x64_emit_alu_gpr(rr_op: Val, ri_op: Val, dst_xloc: Val, op_a0: Val, op_b0: Val, dty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let comm_p = ((rr_op == 23) || ((rr_op == 37) || ((rr_op == 26) || ((rr_op == 25) || (rr_op == 27)))));
    let swap_ab = if al_truthy(comm_p) {
        (
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) &&
            (!(al_eq(xa_air_v_op_tag(op_b0), sym("imm-i"))))
        )
    } else {
        None
    };
    let op_a = (if al_truthy(swap_ab) { op_b0 } else { op_a0 });
    let op_b = (if al_truthy(swap_ab) { op_a0 } else { op_b0 });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = if al_truthy(a_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let ag = (if al_truthy(a_var_p) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(b_var_p) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let b_imm_ok = if (!ri_op.is_none()) {
        if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(b_imm_ok) {
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let imm = xa_air_v_op_arg1(op_b);
        let w64_p = xa_be_x64_w64_p(dty);
        let mul_sc = (if ((ri_op == 77) && (ag >= 0) && (!((ag & 7) == 4))) { xa_be_x64_mul_lea_sc(imm) } else { 0 });
        let mul_sh = (if (ri_op == 77) { xa_be_x64_pow2_shift(imm) } else { -1 });
        let st1 = (if (al_truthy(w64_p) &&
            (imm == 0) &&
            ((ri_op == 11) || (ri_op == 12) || (ri_op == 32) || (ri_op == 33))) { xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) } else { (if (al_truthy(w64_p) && (((ri_op == 31) && (imm == -1)) || ((ri_op == 77) && (imm == 1)))) { xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st) } else { (if ((imm == 0) && ((ri_op == 77) || (ri_op == 31))) { xa_be_x64_emit(vec![4, r_d, 0], st) } else { (if ((ri_op == 77) && (imm == 2) && (ag >= 0) && (!(r_d == ag)) && (!((ag & 7) == 4))) { xa_be_x64_emit(vec![148, r_d, ag, ag, 0, 0], st) } else { (if ((ri_op == 77) && (mul_sh > 0) && (mul_sh < 64)) { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![34, r_d, mul_sh], __th_2)
        } } else { (if (mul_sc > 0) { xa_be_x64_emit(vec![148, r_d, ag, ag, mul_sc, 0], st) } else { (if ((ri_op == 11) && (ag >= 0) && (!(r_d == ag))) { xa_be_x64_emit(vec![14, r_d, ag, imm], st) } else { (if ((ri_op == 12) && (ag >= 0) && (!(r_d == ag)) && al_truthy(xa_be_x64_i32_fits((0 - imm)))) { xa_be_x64_emit(vec![14, r_d, ag, (0 - imm)], st) } else { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit((if (ri_op == 77) { vec![77, r_d, r_d, imm] } else { vec![ri_op, r_d, imm] }), __th_2)
        } }) }) }) }) }) }) }) });
        let __th_1 = st1;
        let __th_2 = xa_be_x64_wrap_reg_width(r_d, dty, true, __th_1);
        xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
    } else if (dg >= 0) {
        let add_swap = ((bg & 7) == 4);
        let add_base = (if al_truthy(add_swap) { bg } else { ag });
        let add_idx = (if al_truthy(add_swap) { ag } else { bg });
        let can_lea3 = ((rr_op == 23) && ((ag >= 0) && ((bg >= 0) && ((!(dg == ag)) && (!((add_idx & 7) == 4))))));
        if al_truthy(can_lea3) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![148, dg, add_base, add_idx, 0, 0], __th_1);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
        } else if (al_truthy(comm_p) && (bg == dg) && (!(ag == dg))) {
            let st1 = if (ag >= 0) {
                st
            } else {
                xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, st)
            };
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![rr_op, dg, (if (ag >= 0) { ag } else { 11 })], __th_1);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
        } else if ((bg == dg) && (!(a_xloc == b_xloc))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![1, 11, bg], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![rr_op, dg, 11], __th_3);
            xa_be_x64_wrap_reg_width(dg, dty, true, __th_4)
        } else {
            let st1 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, st);
            if (bg >= 0) {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![rr_op, dg, bg], __th_1);
                xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![rr_op, dg, 11], __th_2);
                xa_be_x64_wrap_reg_width(dg, dty, true, __th_3)
            }
        }
    } else if (bg >= 0) {
        let add_swap = ((bg & 7) == 4);
        let add_base = (if al_truthy(add_swap) { bg } else { ag });
        let add_idx = (if al_truthy(add_swap) { ag } else { bg });
        let can_lea3 = ((rr_op == 23) && ((ag >= 0) && (!((add_idx & 7) == 4))));
        let st1 = if al_truthy(can_lea3) {
            xa_be_x64_emit(vec![148, 11, add_base, add_idx, 0, 0], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![rr_op, 11, bg], __th_2)
            }
        };
        let __th_1 = st1;
        let __th_2 = xa_be_x64_wrap_reg_width(11, dty, true, __th_1);
        xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    } else {
        let t0 = xa_be_x64_pick_gpr_temp((if (ag >= 0) { vec![ag] } else { None }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_emit(vec![rr_op, t0, 11], __th_4);
        let __th_6 = xa_be_x64_wrap_reg_width(t0, dty, true, __th_5);
        let __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6);
        xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_7)
    }
}

/// Emit ovf/carry arithmetic: sets res_dst and RFLAGS; optionally materializes flag_dst
pub fn xa_be_x64_emit_alu_ovf_core(rr_op: Val, cc: Val, d_res: Val, d_flag: Val, mat_flag_p: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(d_res);
    let fg = (if al_truthy(mat_flag_p) { xa_be_x64_op_gpr_id(d_flag) } else { 0 });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = if al_truthy(a_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let ag = (if al_truthy(a_var_p) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(b_var_p) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let need_t0 = (if (dg < 0) { true } else { (if al_truthy(mat_flag_p) { (fg < 0) } else { None }) });
    let forb = {
        let f1 = (if (dg >= 0) { vec![dg] } else { None });
        let f2 = (if (al_truthy(mat_flag_p) && (fg >= 0)) { cons(fg, f1) } else { f1 });
        let f3 = (if (ag >= 0) { cons(ag, f2) } else { f2 });
        if (bg >= 0) {
            cons(bg, f3)
        } else {
            f3
        }
    };
    let t0 = (if al_truthy(need_t0) { xa_be_x64_pick_gpr_temp(forb) } else { -1 });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let r_res = (if (dg >= 0) { dg } else { t0 });
    let r_flg = (if (al_truthy(mat_flag_p) && (fg >= 0)) { fg } else { t0 });
    let st0 = (if al_truthy(need_t0) { xa_be_x64_emit(vec![3, 5, tmp0, t0], st) } else { st });
    let st1 = if ((bg == r_res) && (!(a_xloc == b_xloc))) {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![1, 11, bg], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, __th_2);
            xa_be_x64_emit(vec![rr_op, r_res, 11], __th_3)
        }
    } else {
        {
            let s1 = xa_be_x64_load_op_gpr(op_a, r_res, loc_map, vmap, fr, None, data_map, st0);
            if (bg >= 0) {
                xa_be_x64_emit(vec![rr_op, r_res, bg], s1)
            } else {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![rr_op, r_res, 11], __th_2)
            }
        }
    };
    let st2 = (if (dg < 0) { xa_be_x64_store_gpr(d_res, r_res, st1) } else { st1 });
    let st4 = if (!al_truthy(mat_flag_p)) {
        st2
    } else {
        {
            let st3 = {
                let __th_1 = st2;
                let __th_2 = xa_be_x64_emit(vec![140, cc, r_flg], __th_1);
                xa_be_x64_emit(vec![141, r_flg], __th_2)
            };
            if (fg < 0) {
                xa_be_x64_store_gpr(d_flag, r_flg, st3)
            } else {
                st3
            }
        }
    };
    if al_truthy(need_t0) {
        xa_be_x64_emit(vec![2, t0, 5, tmp0], st4)
    } else {
        st4
    }
}

/// Emit overflow- or carry-checked arithmetic that materializes both result and b1 flag.
pub fn xa_be_x64_emit_alu_ovf(rr_op: Val, cc: Val, d_res: Val, d_flag: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_alu_ovf_core(rr_op, cc, d_res, d_flag, true, op_a, op_b, loc_map, vmap, fr, data_map, st)
}

/// Map zero-comparison condition codes (e/ne/l/ge) to flag predicates valid after `test r, r`.
pub fn xa_be_x64_test0_cc(cc: Val) -> Val {
    if ((cc == "e") || (cc == "ne")) {
        cc
    } else if (cc == "l") {
        "s"
    } else if (cc == "ge") {
        "ns"
    } else {
        None
    }
}

pub fn xa_be_x64_swap_cc(cc: Val) -> Val {
    if (cc == "e") {
        "e"
    } else if (cc == "ne") {
        "ne"
    } else if (cc == "l") {
        "g"
    } else if (cc == "g") {
        "l"
    } else if (cc == "le") {
        "ge"
    } else if (cc == "ge") {
        "le"
    } else if (cc == "b") {
        "a"
    } else if (cc == "a") {
        "b"
    } else if (cc == "be") {
        "ae"
    } else if (cc == "ae") {
        "be"
    } else {
        None
    }
}

/// Emit integer comparison into RFLAGS without clobbering any vreg; returns (cons eff-cc st1)
pub fn xa_be_x64_emit_cmp_flags_cc(cc0: Val, forbid: Val, op_a0: Val, op_b0: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let swap_cc = if ((!cc0.is_none()) &&
            al_eq(xa_air_v_op_tag(op_a0), sym("imm-i")) &&
            al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_a0))) &&
            al_eq(xa_air_v_op_tag(op_b0), sym("var"))) {
        xa_be_x64_swap_cc(cc0)
    } else {
        None
    };
    let cc = (if swap_cc.is_none() { cc0 } else { swap_cc });
    let op_a = (if swap_cc.is_none() { op_a0 } else { op_b0 });
    let op_b = (if swap_cc.is_none() { op_b0 } else { op_a0 });
    let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let a_xloc = if al_truthy(a_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let ag = (if al_truthy(a_var_p) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
    let bg = (if al_truthy(b_var_p) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let b_imm_ok = if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_b))
    } else {
        None
    };
    let t0cc = if (al_truthy(b_imm_ok) && (xa_air_v_op_arg1(op_b) == 0)) {
        xa_be_x64_test0_cc(cc)
    } else {
        None
    };
    if ((ag >= 0) && (!t0cc.is_none())) {
        cons(t0cc, xa_be_x64_emit(vec![28, ag, ag], st))
    } else if ((ag >= 0) && al_truthy(b_imm_ok)) {
        cons(cc, xa_be_x64_emit(vec![10, ag, xa_air_v_op_arg1(op_b)], st))
    } else if ((ag >= 0) && (bg >= 0)) {
        cons(cc, xa_be_x64_emit(vec![22, ag, bg], st))
    } else if (ag >= 0) {
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![22, ag, 11], __th_2)
            }
        )
    } else if (!t0cc.is_none()) {
        cons(
            t0cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![28, 11, 11], __th_2)
            }
        )
    } else if al_truthy(b_imm_ok) {
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![10, 11, xa_air_v_op_arg1(op_b)], __th_2)
            }
        )
    } else if (bg >= 0) {
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![22, 11, bg], __th_2)
            }
        )
    } else {
        let t0 = xa_be_x64_pick_gpr_temp(forbid);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        cons(
            cc,
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_a, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_3);
                let __th_5 = xa_be_x64_emit(vec![22, t0, 11], __th_4);
                xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5)
            }
        )
    }
}

/// Emit an integer comparison into RFLAGS discarding any `test r, r` condition-code remapping.
pub fn xa_be_x64_emit_cmp_flags(forbid: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    tail(xa_be_x64_emit_cmp_flags_cc(None, forbid, op_a, op_b, loc_map, vmap, fr, data_map, st))
}

/// Emit integer comparison -> 0/1 in d-xloc
pub fn xa_be_x64_emit_cmp_b1(cc: Val, d_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(d_xloc);
    let cres = xa_be_x64_emit_cmp_flags_cc(cc, (if (dg >= 0) { vec![dg] } else { None }), op_a, op_b, loc_map, vmap, fr, data_map, st);
    let eff_cc = head(cres);
    let st1 = tail(cres);
    if (dg >= 0) {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_emit(vec![140, eff_cc, dg], __th_1);
        xa_be_x64_emit(vec![141, dg], __th_2)
    } else {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_emit(vec![140, eff_cc, 11], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, 11], __th_2);
        xa_be_x64_store_gpr(d_xloc, 11, __th_3)
    }
}

/// Emit shifts (l.shl=34/57, l.shr=35/58, l.sar=36/67)
pub fn xa_be_x64_emit_shift(ri_op: Val, rcl_op: Val, skind: Val, dty: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let is_shr = (skind == "shr");
    let is_sar = (skind == "sar");
    if al_eq(xa_air_v_op_tag(op_b), sym("imm-i")) {
        let cnt = al_mod(xa_air_v_op_arg1(op_b), 64);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let w64_p = xa_be_x64_w64_p(dty);
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (al_truthy(w64_p) && (cnt == 0)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        } else if (al_truthy(w64_p) &&
            (ri_op == 34) &&
            (cnt == 1) &&
            (ag >= 0) &&
            (!(r_d == ag)) &&
            (!((ag & 7) == 4))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![148, r_d, ag, ag, 0, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_2)
        } else {
            let s0 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, st);
            let s1 = (if al_truthy(is_shr) { xa_be_x64_wrap_reg_width(r_d, dty, None, s0) } else { (if al_truthy(is_sar) { xa_be_x64_wrap_reg_width(r_d, dty, true, s0) } else { s0 }) });
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![ri_op, r_d, cnt], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, dty, true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
        }
    } else {
        let a_var_p = al_eq(xa_air_v_op_tag(op_a), sym("var"));
        let a_xloc = if al_truthy(a_var_p) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
        } else {
            None
        };
        let b_xloc = xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr);
        let ag = (if al_truthy(a_var_p) { xa_be_x64_op_gpr_id(a_xloc) } else { -1 });
        let bg = xa_be_x64_op_gpr_id(b_xloc);
        let need_save_rcx = (!((bg == 1) || (dg == 1)));
        if ((dg >= 0) && (!(dg == 1))) {
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let st0 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![3, 5, tmp0, 1], st) } else { st });
            let st1 = (if ((ag == 1) && (bg == dg)) { {
                let __th_1 = st0;
                let __th_2 = xa_be_x64_emit(vec![1, 11, dg], __th_1);
                let __th_3 = xa_be_x64_emit(vec![1, dg, 1], __th_2);
                xa_be_x64_emit(vec![1, 1, 11], __th_3)
            } } else { (if (ag == 1) { {
                let __th_1 = st0;
                let __th_2 = xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_load_gpr(b_xloc, 1, __th_2)
            } } else { {
                let __th_1 = st0;
                let __th_2 = xa_be_x64_load_gpr(b_xloc, 1, __th_1);
                xa_be_x64_load_op_gpr(op_a, dg, loc_map, vmap, fr, None, data_map, __th_2)
            } }) });
            let st1b = (if al_truthy(is_shr) { xa_be_x64_wrap_reg_width(dg, dty, None, st1) } else { (if al_truthy(is_sar) { xa_be_x64_wrap_reg_width(dg, dty, true, st1) } else { st1 }) });
            let st2 = {
                let __th_1 = st1b;
                let __th_2 = xa_be_x64_emit(vec![rcl_op, dg], __th_1);
                xa_be_x64_wrap_reg_width(dg, dty, true, __th_2)
            };
            if al_truthy(need_save_rcx) {
                xa_be_x64_emit(vec![2, 1, 5, tmp0], st2)
            } else {
                st2
            }
        } else {
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let st0 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![3, 5, tmp0, 1], st) } else { st });
            let st1 = if (ag == 1) {
                {
                    let __th_1 = st0;
                    let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_load_gpr(b_xloc, 1, __th_2)
                }
            } else {
                {
                    let __th_1 = st0;
                    let __th_2 = xa_be_x64_load_gpr(b_xloc, 1, __th_1);
                    xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_2)
                }
            };
            let st1b = (if al_truthy(is_shr) { xa_be_x64_wrap_reg_width(11, dty, None, st1) } else { (if al_truthy(is_sar) { xa_be_x64_wrap_reg_width(11, dty, true, st1) } else { st1 }) });
            let st2 = {
                let __th_1 = st1b;
                let __th_2 = xa_be_x64_emit(vec![rcl_op, 11], __th_1);
                xa_be_x64_wrap_reg_width(11, dty, true, __th_2)
            };
            let st3 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![2, 1, 5, tmp0], st2) } else { st2 });
            xa_be_x64_store_gpr(dst_xloc, 11, st3)
        }
    }
}

/// Emit signed/unsigned div/rem (opstr: l.sdiv/l.udiv/l.srem/l.urem)
/// Narrow and sign- or zero-extend a GPR to match sub-64-bit AIR integer widths (i8, i16, i32).
pub fn xa_be_x64_wrap_reg_width(reg: Val, wty: Val, signed_p: Val, st: Val) -> Val {
    if (wty == "i8") {
        if al_truthy(signed_p) {
            xa_be_x64_emit(vec![145, 8, reg, reg], st)
        } else {
            xa_be_x64_emit(vec![31, reg, 255], st)
        }
    } else if (wty == "i16") {
        if al_truthy(signed_p) {
            xa_be_x64_emit(vec![145, 16, reg, reg], st)
        } else {
            xa_be_x64_emit(vec![31, reg, 65535], st)
        }
    } else if (wty == "i32") {
        if al_truthy(signed_p) {
            xa_be_x64_emit(vec![145, 32, reg, reg], st)
        } else {
            xa_be_x64_emit(vec![56, reg, reg], st)
        }
    } else {
        st
    }
}

/// Lower signed/unsigned division and remainder with explicit zero-divisor trap (rt_div_zero)
/// and signed INT64_MIN / -1 overflow guard so x86-64 idiv never raises #DE.
pub fn xa_be_x64_emit_divrem(opstr: Val, d0_ty: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let signed_p = ((opstr == "l.sdiv") || (opstr == "l.srem"));
    let rem_p = ((opstr == "l.srem") || (opstr == "l.urem"));
    let wty = d0_ty.to_string();
    let lz_r = xa_be_x64_new_lbl(".Ldivz_", st);
    let ldivz = head(lz_r);
    let st1 = {
        let __th_1 = tail(lz_r);
        let __th_2 = xa_be_x64_load_op_gpr(op_b, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_a, 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(11, wty, signed_p, __th_3);
        let __th_5 = xa_be_x64_wrap_reg_width(0, wty, signed_p, __th_4);
        let __th_6 = xa_be_x64_emit(vec![28, 11, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![5, "e", ldivz], __th_6);
        let __th_8 = xa_be_x64_emit_cold(vec![0, ldivz], __th_7);
        xa_be_x64_emit_trap_call_cold("rt_div_zero", fr, __th_8)
    };
    if al_truthy(signed_p) {
        let l1 = xa_be_x64_new_lbl(".Ldivok_", st1);
        let lok = head(l1);
        let l2 = xa_be_x64_new_lbl(".Ldivdn_", tail(l1));
        let ldn = head(l2);
        let res_r = (if al_truthy(rem_p) { 2 } else { 0 });
        let st2 = {
            let __th_1 = tail(l2);
            let __th_2 = xa_be_x64_emit(vec![10, 11, -1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "ne", lok], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 2, -9223372036854775808], __th_3);
            let __th_5 = xa_be_x64_emit(vec![22, 0, 2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![5, "ne", lok], __th_5);
            let __th_7 = xa_be_x64_emit(vec![4, res_r, (if al_truthy(rem_p) { 0 } else { -9223372036854775808 })], __th_6);
            let __th_8 = xa_be_x64_emit(vec![7, ldn], __th_7);
            let __th_9 = xa_be_x64_emit(vec![0, lok], __th_8);
            let __th_10 = xa_be_x64_emit(vec![52], __th_9);
            let __th_11 = xa_be_x64_emit(vec![66, 11], __th_10);
            let __th_12 = xa_be_x64_emit(vec![0, ldn], __th_11);
            xa_be_x64_wrap_reg_width(res_r, wty, signed_p, __th_12)
        };
        xa_be_x64_store_gpr(dst_xloc, res_r, st2)
    } else {
        let res_r = (if al_truthy(rem_p) { 2 } else { 0 });
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![27, 2, 2], __th_1);
            let __th_3 = xa_be_x64_emit(vec![65, 11], __th_2);
            xa_be_x64_wrap_reg_width(res_r, wty, true, __th_3)
        };
        xa_be_x64_store_gpr(dst_xloc, res_r, st2)
    }
}

/// Compute byte address (base + off) into `addr-reg`
pub fn xa_be_x64_emit_addr_add(addr_reg: Val, op_base: Val, op_off: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
    } else {
        None
    };
    let bg = (if al_truthy(b_var_p) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
    } else {
        None
    };
    if ((bg >= 0) && al_truthy(off_imm_p)) {
        let imm = xa_air_v_op_arg1(op_off);
        if (imm == 0) {
            if (addr_reg == bg) {
                st
            } else {
                xa_be_x64_emit(vec![1, addr_reg, bg], st)
            }
        } else {
            xa_be_x64_emit(vec![14, addr_reg, bg, imm], st)
        }
    } else if al_truthy(off_imm_p) {
        let imm = xa_air_v_op_arg1(op_off);
        if (imm == 0) {
            xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![11, addr_reg, imm], __th_2)
        }
    } else {
        let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
        let o_xloc = if al_truthy(o_var_p) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr)
        } else {
            None
        };
        let og = (if al_truthy(o_var_p) { xa_be_x64_op_gpr_id(o_xloc) } else { -1 });
        if ((bg >= 0) && (og >= 0) && ((!((og & 7) == 4)) || (!((bg & 7) == 4)))) {
            let swap_bo = ((og & 7) == 4);
            let lb = (if al_truthy(swap_bo) { og } else { bg });
            let li = (if al_truthy(swap_bo) { bg } else { og });
            xa_be_x64_emit(vec![148, addr_reg, lb, li, 0, 0], st)
        } else if (al_truthy(o_var_p) && (og >= 0) && (!(og == addr_reg))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![23, addr_reg, og], __th_2)
        } else {
            let t0 = xa_be_x64_pick_gpr_temp((if (bg >= 0) { vec![addr_reg, bg] } else { vec![addr_reg] }));
            let tmp2 = xa_be_x64_fr_tmp2(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp2, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_off, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_load_op_gpr(op_base, addr_reg, loc_map, vmap, fr, None, data_map, __th_3);
            let __th_5 = xa_be_x64_emit(vec![23, addr_reg, t0], __th_4);
            xa_be_x64_emit(vec![2, t0, 5, tmp2], __th_5)
        }
    }
}

/// Load width `ty` from `[base_reg + disp]` into `dst-xloc` (using `r11` or `t0` if needed)
pub fn xa_be_x64_load_from_mem(dst_xloc: Val, ty: Val, base_reg: Val, disp: Val, fr: Val, st: Val) -> Val {
    if (ty == "f64") {
        let dx = xa_be_x64_op_xmm_id(dst_xloc);
        if (dx >= 0) {
            xa_be_x64_emit(vec![95, dx, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    } else if (ty == "f32") {
        let dx = xa_be_x64_op_xmm_id(dst_xloc);
        if (dx >= 0) {
            xa_be_x64_emit(vec![114, dx, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    } else if (ty == "b1") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, dg, base_reg, disp], __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, dg, dg], __th_2);
            let __th_4 = xa_be_x64_emit(vec![140, "ne", dg], __th_3);
            xa_be_x64_emit(vec![141, dg], __th_4)
        } else {
            let t0 = xa_be_x64_pick_gpr_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![38, t0, base_reg, disp], __th_2);
            let __th_4 = xa_be_x64_emit(vec![28, t0, t0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![140, "ne", t0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![141, t0], __th_5);
            let __th_7 = xa_be_x64_store_gpr(dst_xloc, t0, __th_6);
            xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_7)
        }
    } else if (ty == "i8") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, dg, base_reg, disp], __th_1);
            xa_be_x64_wrap_reg_width(dg, "i8", true, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, base_reg, disp], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(11, "i8", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
        }
    } else if (ty == "i16") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            xa_be_x64_emit(vec![143, dg, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![143, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    } else if (ty == "i32") {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, dg, base_reg, disp], __th_1);
            xa_be_x64_wrap_reg_width(dg, "i32", true, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, 11, base_reg, disp], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(11, "i32", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_3)
        }
    } else {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        if (dg >= 0) {
            xa_be_x64_emit(vec![2, dg, base_reg, disp], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, base_reg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
        }
    }
}

/// Clean 16-bit load via movsx r64, word ptr [base+disp] (Op 143)
pub fn xa_be_x64_load_i16_safe(dst_xloc: Val, base_reg: Val, disp: Val, fr: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (dg >= 0) {
        xa_be_x64_emit(vec![143, dg, base_reg, disp], st)
    } else if (!(base_reg == 11)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![143, 11, base_reg, disp], __th_1);
        xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
    } else {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![143, t0, base_reg, disp], __th_2);
        let __th_4 = xa_be_x64_store_gpr(dst_xloc, t0, __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    }
}

/// Single-copy atomic 16-bit load via 8B-aligned qword read (for l.load.acq / l.load.sc / l.load.vol)
pub fn xa_be_x64_load_i16_atomic(dst_xloc: Val, op_base: Val, op_off: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let need_save_rcx = (!(dg == 1));
    let t0 = (if ((dg >= 0) && (!(dg == 1))) { dg } else { xa_be_x64_pick_gpr_temp(vec![1]) });
    let need_save_t0 = (!(dg == t0));
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp3 = xa_be_x64_fr_tmp3(fr);
    let s0 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![3, 5, tmp1, 1], st) } else { st });
    let s1 = (if al_truthy(need_save_t0) { xa_be_x64_emit(vec![3, 5, tmp3, t0], s0) } else { s0 });
    let s2 = {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 1, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![31, 1, 7], __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, 1, 3], __th_4);
        let __th_6 = xa_be_x64_emit(vec![31, 11, -8], __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, t0, 11, 0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![58, t0], __th_7);
        let __th_9 = xa_be_x64_emit(vec![31, t0, 65535], __th_8);
        xa_be_x64_wrap_reg_width(t0, "i16", true, __th_9)
    };
    let s3 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![2, 1, 5, tmp1], s2) } else { s2 });
    let s4 = xa_be_x64_store_gpr(dst_xloc, t0, s3);
    if al_truthy(need_save_t0) {
        xa_be_x64_emit(vec![2, t0, 5, tmp3], s4)
    } else {
        s4
    }
}

/// Lower l.load / l.load.imm / l.load.vol / l.load.acq / l.load.sc, dispatching base+disp32
/// direct loads, computed addresses, and single-copy atomic 16-bit loads.
pub fn xa_be_x64_emit_load_ex(dst_xloc: Val, args: Val, dty: Val, atom_p: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { dty }).to_string();
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
    } else {
        None
    };
    let bg = (if al_truthy(b_var_p) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
    } else {
        None
    };
    let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
    let og = if al_truthy(o_var_p) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
    } else {
        -1
    };
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    if (al_truthy(atom_p) && (mty == "i16")) {
        xa_be_x64_load_i16_atomic(dst_xloc, op_base, op_off, loc_map, vmap, fr, data_map, st)
    } else if ((bg >= 0) && al_truthy(off_imm_p)) {
        let disp = xa_air_v_op_arg1(op_off);
        if (al_truthy(zext_p) && (mty == "i8")) {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, rd, bg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else if (al_truthy(zext_p) && (mty == "i32")) {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![135, rd, bg, disp], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else if (mty == "i16") {
            xa_be_x64_load_i16_safe(dst_xloc, bg, disp, fr, st)
        } else {
            xa_be_x64_load_from_mem(dst_xloc, mty, bg, disp, fr, st)
        }
    } else if (((mty == "i8") || (mty == "b1")) &&
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) || al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))) {
        let swap_bo = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))));
        let sb = (if al_truthy(swap_bo) { og } else { bg });
        let si = (if al_truthy(swap_bo) { bg } else { og });
        let rd = (if (dg >= 0) { dg } else { 11 });
        if (mty == "b1") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![40, rd, sb, si], __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, rd, rd], __th_2);
            let __th_4 = xa_be_x64_emit(vec![140, "ne", rd], __th_3);
            let __th_5 = xa_be_x64_emit(vec![141, rd], __th_4);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_5)
        } else if al_truthy(zext_p) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![40, rd, sb, si], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![40, rd, sb, si], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
        }
    } else {
        let use_t0 = ((dg < 0) && ((!(mty == "f64")) && (!(mty == "f32"))));
        let areg = (if al_truthy(use_t0) { xa_be_x64_pick_gpr_temp(None) } else { 11 });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let st0 = (if al_truthy(use_t0) { xa_be_x64_emit(vec![3, 5, tmp0, areg], st) } else { st });
        let st1 = xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, st0);
        let st2 = (if (al_truthy(zext_p) && (mty == "i8")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![38, rd, areg, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (al_truthy(zext_p) && (mty == "i32")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![135, rd, areg, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (mty == "i16") { xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) } else { xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1) }) }) });
        if al_truthy(use_t0) {
            xa_be_x64_emit(vec![2, areg, 5, tmp0], st2)
        } else {
            st2
        }
    }
}

pub fn xa_be_x64_emit_load(dst_xloc: Val, args: Val, dty: Val, atom_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_load_ex(dst_xloc, args, dty, atom_p, None, loc_map, vmap, fr, data_map, st)
}

/// Emit a sequentially-consistent memory barrier via locked `xchg [rbp+tmp2], r11`.
pub fn xa_be_x64_emit_sc_fence(fr: Val, st: Val) -> Val {
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
    xa_be_x64_emit(vec![73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
}

/// Emit a typed store (f64/f32/b1/i8/i16/i32/i64/val) to [base+disp], using xchg or a
/// trailing SC fence when sequential consistency is required.
pub fn xa_be_x64_store_to_mem(ty: Val, base_reg: Val, disp: Val, op_val: Val, sc_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = if al_truthy(v_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(v_var_p) { xa_be_x64_op_gpr_id(v_xloc) } else { -1 });
    let vx = (if al_truthy(v_var_p) { xa_be_x64_op_xmm_id(v_xloc) } else { -1 });
    let st1 = (if (ty == "f64") { if (vx >= 0) {
        xa_be_x64_emit(vec![96, base_reg, disp, vx], st)
    } else {
        {
            let t0 = xa_be_x64_pick_xmm_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t0), __th_1);
            let __th_3 = xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![96, base_reg, disp, t0], __th_3);
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t0, 5, tmp1), __th_4)
        }
    } } else { (if (ty == "f32") { {
        let need_cvt = ((!al_truthy(v_var_p)) && (!(al_eq(xa_air_v_op_tag(op_val), sym("imm-i")))));
        if ((vx >= 0) && (!al_truthy(need_cvt))) {
            xa_be_x64_emit(vec![115, base_reg, disp, vx], st)
        } else {
            let t0 = xa_be_x64_pick_xmm_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let s0 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t0), st);
            let s1 = xa_be_x64_load_op_xmm(op_val, t0, loc_map, vmap, fr, data_map, s0);
            let s2 = (if al_truthy(need_cvt) { xa_be_x64_emit(vec![117, t0, t0], s1) } else { s1 });
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![115, base_reg, disp, t0], __th_1);
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t0, 5, tmp1), __th_2)
        }
    } } else { (if (ty == "b1") { if (!(base_reg == 11)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
            let __th_4 = xa_be_x64_emit(vec![140, "ne", 11], __th_3);
            let __th_5 = xa_be_x64_emit(vec![141, 11], __th_4);
            xa_be_x64_emit(vec![39, base_reg, disp, 11], __th_5)
        }
    } else {
        {
            let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![28, t0, t0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![140, "ne", t0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![141, t0], __th_5);
            let __th_7 = xa_be_x64_emit(vec![39, base_reg, disp, t0], __th_6);
            xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_7)
        }
    } } else { (if (ty == "i8") { (if (vg >= 0) { xa_be_x64_emit(vec![39, base_reg, disp, vg], st) } else { (if (!(base_reg == 11)) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![39, base_reg, disp, 11], __th_2)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![39, base_reg, disp, t0], __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    } }) }) } else { (if (ty == "i16") { (if (vg >= 0) { xa_be_x64_emit(vec![144, base_reg, disp, vg], st) } else { (if (!(base_reg == 11)) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![144, base_reg, disp, 11], __th_2)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![144, base_reg, disp, t0], __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    } }) }) } else { (if (ty == "i32") { (if (vg >= 0) { xa_be_x64_emit(vec![136, base_reg, disp, vg], st) } else { (if (!(base_reg == 11)) { {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![136, base_reg, disp, 11], __th_2)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![136, base_reg, disp, t0], __th_3);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
    } }) }) } else { (if al_truthy(sc_p) { if (!(base_reg == 11)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![73, base_reg, disp, 11], __th_2)
        }
    } else {
        {
            let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![73, base_reg, disp, t0], __th_3);
            xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
        }
    } } else { if (vg >= 0) {
        xa_be_x64_emit(vec![3, base_reg, disp, vg], st)
    } else {
        {
            let imm32 = xa_be_x64_const_i32_if_ok(op_val, None, data_map);
            if (!imm32.is_none()) {
                xa_be_x64_emit(vec![142, base_reg, disp, imm32], st)
            } else if (!(base_reg == 11)) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![3, base_reg, disp, 11], __th_2)
            } else {
                let t0 = xa_be_x64_pick_gpr_temp(vec![base_reg]);
                let tmp1 = xa_be_x64_fr_tmp1(fr);
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![3, base_reg, disp, t0], __th_3);
                xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_4)
            }
        }
    } }) }) }) }) }) }) });
    if (al_truthy(sc_p) &&
        ((ty == "b1") ||
            (ty == "i8") ||
            (ty == "i16") ||
            (ty == "i32") ||
            (ty == "f32") ||
            (ty == "f64"))) {
        xa_be_x64_emit_sc_fence(fr, st1)
    } else {
        st1
    }
}

/// Lower l.store / l.store.rel / l.store.sc using direct [base+disp32] or an address temp.
pub fn xa_be_x64_emit_store(args: Val, sc_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let op_val = nth(2, rem);
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { (if al_eq(xa_air_v_op_tag(op_val), sym("var")) { (if vmap.get(xa_air_v_op_arg1(op_val)).is_none() { "i64" } else { "val" }) } else { "i64" }) }).to_string();
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr)
    } else {
        None
    };
    let bg = (if al_truthy(b_var_p) { xa_be_x64_op_gpr_id(b_xloc) } else { -1 });
    let off_imm_p = if al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off))
    } else {
        None
    };
    let o_var_p = al_eq(xa_air_v_op_tag(op_off), sym("var"));
    let og = if al_truthy(o_var_p) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_off), loc_map, vmap, fr))
    } else {
        -1
    };
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = if al_truthy(v_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(v_var_p) { xa_be_x64_op_gpr_id(v_xloc) } else { -1 });
    if ((bg >= 0) && al_truthy(off_imm_p)) {
        xa_be_x64_store_to_mem(mty, bg, xa_air_v_op_arg1(op_off), op_val, sc_p, loc_map, vmap, fr, data_map, st)
    } else if ((!al_truthy(sc_p)) &&
        (mty == "i8") &&
        (al_truthy(xa_be_x64_sib_regs_ok_p(bg, og)) || al_truthy(xa_be_x64_sib_regs_ok_p(og, bg)))) {
        let swap_bo = (!(al_truthy(xa_be_x64_sib_regs_ok_p(bg, og))));
        let sb = (if al_truthy(swap_bo) { og } else { bg });
        let si = (if al_truthy(swap_bo) { bg } else { og });
        if (vg >= 0) {
            xa_be_x64_emit(vec![41, sb, si, vg], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![41, sb, si, 11], __th_2)
        }
    } else if ((!al_truthy(sc_p)) &&
        (!(mty == "b1")) &&
        ((vg >= 0) ||
            (al_truthy(xa_be_x64_w64_p(mty)) &&
                (!(xa_be_x64_const_i32_if_ok(op_val, None, data_map)).is_none())))) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_store_to_mem(mty, 11, 0, op_val, None, loc_map, vmap, fr, data_map, __th_2)
    } else {
        let areg = xa_be_x64_pick_gpr_temp((if (vg >= 0) { vec![vg] } else { None }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
        let __th_3 = xa_be_x64_emit_addr_add(areg, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, sc_p, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_4)
    }
}

/// Compute indexed byte address `base + idx * scale + disp` into areg without clobbering live vregs.
pub fn xa_be_x64_emit_idx_addr_clean(areg: Val, op_base: Val, op_idx: Val, op_sc: Val, op_disp: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let b_var_p = al_eq(xa_air_v_op_tag(op_base), sym("var"));
    let bg = if al_truthy(b_var_p) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_var_p = ((!op_sc.is_none()) && al_eq(xa_air_v_op_tag(op_sc), sym("var")));
    let sg = if al_truthy(sc_var_p) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_sc), loc_map, vmap, fr))
    } else {
        -1
    };
    let disp_var_p = ((!op_disp.is_none()) && al_eq(xa_air_v_op_tag(op_disp), sym("var")));
    let dg = if al_truthy(disp_var_p) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_disp), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_imm_p = ((!op_sc.is_none()) && al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")));
    let sc_val = (if op_sc.is_none() { 8 } else { (if al_truthy(sc_imm_p) { xa_air_v_op_arg1(op_sc) } else { -1 }) });
    let disp_imm_ok = if op_disp.is_none() {
        true
    } else {
        if al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) {
            xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp))
        } else {
            None
        }
    };
    let disp_val = (if op_disp.is_none() { 0 } else { (if al_truthy(disp_imm_ok) { xa_air_v_op_arg1(op_disp) } else { 0 }) });
    let forb0 = (if (bg >= 0) { vec![areg, bg] } else { vec![areg] });
    let forb1 = (if (sg >= 0) { cons(sg, forb0) } else { forb0 });
    let forb = (if (dg >= 0) { cons(dg, forb1) } else { forb1 });
    let t0 = xa_be_x64_pick_gpr_temp(forb);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let st0 = xa_be_x64_emit(vec![3, 5, tmp1, t0], st);
    let st1 = xa_be_x64_load_op_gpr(op_idx, t0, loc_map, vmap, fr, None, data_map, st0);
    let st2 = (if (sc_val == 1) { st1 } else { (if (sc_val == 2) { xa_be_x64_emit(vec![34, t0, 1], st1) } else { (if (sc_val == 4) { xa_be_x64_emit(vec![34, t0, 2], st1) } else { (if (sc_val == 8) { xa_be_x64_emit(vec![34, t0, 3], st1) } else { (if ((sc_val >= 0) && al_truthy(xa_be_x64_i32_fits(sc_val))) { xa_be_x64_emit(vec![77, t0, t0, sc_val], st1) } else { {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_load_op_gpr(op_sc, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![37, t0, 11], __th_2)
    } }) }) }) }) });
    let st3 = if ((!op_disp.is_none()) && (!al_truthy(disp_imm_ok))) {
        {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_load_op_gpr(op_disp, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![23, t0, 11], __th_2)
        }
    } else {
        st2
    };
    let st4 = {
        let __th_1 = st3;
        let __th_2 = xa_be_x64_load_op_gpr(op_base, areg, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![23, areg, t0], __th_2)
    };
    let st5 = if (al_truthy(disp_imm_ok) && (!(disp_val == 0))) {
        xa_be_x64_emit(vec![11, areg, disp_val], st4)
    } else {
        st4
    };
    xa_be_x64_emit(vec![2, t0, 5, tmp1], st5)
}

/// Extract an optional disp32 displacement for x86-64 SIB addressing, or nil if dynamic/out-of-range.
pub fn xa_be_x64_sib_disp_val(op_disp: Val) -> Val {
    if op_disp.is_none() {
        0
    } else if (al_eq(xa_air_v_op_tag(op_disp), sym("imm-i")) &&
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_disp)))) {
        xa_air_v_op_arg1(op_disp)
    } else {
        None
    }
}

/// Extract an immediate index scale factor (default 8 when omitted), or -1 if dynamic.
pub fn xa_be_x64_imm_scale(op_sc: Val) -> Val {
    if op_sc.is_none() {
        8
    } else if al_eq(xa_air_v_op_tag(op_sc), sym("imm-i")) {
        xa_air_v_op_arg1(op_sc)
    } else {
        -1
    }
}

/// Verify base/index GPRs are valid for direct x86-64 SIB encoding (rejecting r11 scratch and rsp/r12 index).
pub fn xa_be_x64_sib_regs_ok_p(bg: Val, ig: Val) -> Val {
    ((bg >= 0) && ((!(bg == 11)) && ((ig >= 0) && ((!(ig == 11)) && (!((ig & 7) == 4))))))
}

/// Lower indexed l.loadx using direct x86-64 SIB loads (scales 1/4/8) when legal, else clean address calc.
pub fn xa_be_x64_emit_loadx_ex(dst_xloc: Val, args: Val, dty: Val, zext_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { dty }).to_string();
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_idx = nth(1, rem);
    let nrem = xa_list_len(rem);
    let op_sc = (if (nrem >= 3) { nth(2, rem) } else { None });
    let op_disp = (if (nrem >= 4) { nth(3, rem) } else { None });
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let bg = if al_eq(xa_air_v_op_tag(op_base), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let ig = if al_eq(xa_air_v_op_tag(op_idx), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_val = xa_be_x64_imm_scale(op_sc);
    let disp_val = xa_be_x64_sib_disp_val(op_disp);
    let sib_both = xa_be_x64_sib_regs_ok_p(bg, ig);
    let sib_load_idx = ((!al_truthy(sib_both)) && ((bg >= 0) && ((!(bg == 11)) && (ig < 0))));
    let sib_load_base = ((!al_truthy(sib_both)) && ((bg < 0) && ((ig >= 0) && ((!(ig == 11)) && (!((ig & 7) == 4))))));
    let sib_ok = if (!disp_val.is_none()) {
        if al_truthy(sib_both) {
            sib_both
        } else {
            (if al_truthy(sib_load_idx) { sib_load_idx } else { sib_load_base })
        }
    } else {
        None
    };
    let sib_b = (if al_truthy(sib_load_base) { 11 } else { bg });
    let sib_i = (if al_truthy(sib_load_idx) { 11 } else { ig });
    if (al_truthy(sib_ok) && (sc_val == 8) && ((mty == "i64") || (mty == "val") || (mty == "ptr"))) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let st0 = (if al_truthy(sib_load_idx) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(sib_load_base) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(if (disp_val == 0) {
            vec![44, rd, sib_b, sib_i]
        } else {
            vec![44, rd, sib_b, sib_i, disp_val]
        }, __th_1);
        xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    } else if (al_truthy(sib_ok) && (sc_val == 4) && (mty == "i32")) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let opc = (if al_truthy(zext_p) { 42 } else { 120 });
        let st0 = (if al_truthy(sib_load_idx) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(sib_load_base) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(if (disp_val == 0) {
            vec![opc, rd, sib_b, sib_i]
        } else {
            vec![opc, rd, sib_b, sib_i, disp_val]
        }, __th_1);
        xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
    } else if (al_truthy(sib_ok) && (sc_val == 1) && (mty == "i8")) {
        let rd = (if (dg >= 0) { dg } else { 11 });
        let st0 = (if al_truthy(sib_load_idx) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(sib_load_base) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        if al_truthy(zext_p) {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(if (disp_val == 0) {
                vec![40, rd, sib_b, sib_i]
            } else {
                vec![40, rd, sib_b, sib_i, disp_val]
            }, __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } else {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(if (disp_val == 0) {
                vec![40, rd, sib_b, sib_i]
            } else {
                vec![40, rd, sib_b, sib_i, disp_val]
            }, __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(rd, "i8", true, __th_2);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_3)
        }
    } else if (al_truthy(sib_ok) && (sc_val == 1) && (mty == "b1") && (dg >= 0)) {
        let st0 = (if al_truthy(sib_load_idx) { xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, st) } else { (if al_truthy(sib_load_base) { xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, st) } else { st }) });
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(if (disp_val == 0) {
            vec![40, dg, sib_b, sib_i]
        } else {
            vec![40, dg, sib_b, sib_i, disp_val]
        }, __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, dg, dg], __th_2);
        let __th_4 = xa_be_x64_emit(vec![140, "ne", dg], __th_3);
        xa_be_x64_emit(vec![141, dg], __th_4)
    } else {
        let use_t0 = ((dg < 0) && ((!(mty == "f64")) && (!(mty == "f32"))));
        let areg = (if al_truthy(use_t0) { xa_be_x64_pick_gpr_temp(None) } else { 11 });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let st0 = (if al_truthy(use_t0) { xa_be_x64_emit(vec![3, 5, tmp0, areg], st) } else { st });
        let st1 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, st0);
        let st2 = (if (al_truthy(zext_p) && (mty == "i8")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![38, rd, areg, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (al_truthy(zext_p) && (mty == "i32")) { {
            let rd = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![135, rd, areg, 0], __th_1);
            xa_be_x64_store_gpr(dst_xloc, rd, __th_2)
        } } else { (if (mty == "i16") { xa_be_x64_load_i16_safe(dst_xloc, areg, 0, fr, st1) } else { xa_be_x64_load_from_mem(dst_xloc, mty, areg, 0, fr, st1) }) }) });
        if al_truthy(use_t0) {
            xa_be_x64_emit(vec![2, areg, 5, tmp0], st2)
        } else {
            st2
        }
    }
}

pub fn xa_be_x64_emit_loadx(dst_xloc: Val, args: Val, dty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_x64_emit_loadx_ex(dst_xloc, args, dty, None, loc_map, vmap, fr, data_map, st)
}

/// Lower indexed l.storex using direct x86-64 SIB stores (scales 1/4/8) when legal, else clean address calc.
pub fn xa_be_x64_emit_storex(args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_idx = nth(1, rem);
    let nrem = xa_list_len(rem);
    let op_val = head(reverse(rem));
    let vty = xa_air_v_op_type(op_val, valtbl);
    let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)) } else { (if (!vty.is_none()) { vty } else { "i64" }) }).to_string();
    let op_sc = (if (nrem >= 4) { nth(2, rem) } else { None });
    let op_disp = (if (nrem >= 5) { nth(3, rem) } else { None });
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let v_xloc = if al_truthy(v_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(v_var_p) { xa_be_x64_op_gpr_id(v_xloc) } else { -1 });
    let bg = if al_eq(xa_air_v_op_tag(op_base), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_base), loc_map, vmap, fr))
    } else {
        -1
    };
    let ig = if al_eq(xa_air_v_op_tag(op_idx), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_idx), loc_map, vmap, fr))
    } else {
        -1
    };
    let sc_val = xa_be_x64_imm_scale(op_sc);
    let disp_val = xa_be_x64_sib_disp_val(op_disp);
    let sib_both = xa_be_x64_sib_regs_ok_p(bg, ig);
    let sib_load_idx = (
        (!al_truthy(sib_both)) &&
        ((bg >= 0) && ((!(bg == 11)) && ((ig < 0) && ((vg >= 0) && (!(vg == 11))))))
    );
    let sib_load_base = (
        (!al_truthy(sib_both)) &&
        (
            (bg < 0) &&
            ((ig >= 0) && ((!(ig == 11)) && ((!((ig & 7) == 4)) && ((vg >= 0) && (!(vg == 11))))))
        )
    );
    let sib_ok = if (!disp_val.is_none()) {
        if al_truthy(sib_both) {
            sib_both
        } else {
            (if al_truthy(sib_load_idx) { sib_load_idx } else { sib_load_base })
        }
    } else {
        None
    };
    let sib_op = (if (al_truthy(sib_ok) && (sc_val == 8) && ((mty == "i64") || (mty == "val") || (mty == "ptr"))) { 45 } else { (if (al_truthy(sib_ok) && (sc_val == 4) && (mty == "i32")) { 43 } else { (if (al_truthy(sib_ok) && (sc_val == 1) && (mty == "i8")) { 41 } else { 0 }) }) });
    if (sib_op > 0) {
        if al_truthy(sib_load_idx) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_idx, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit((if (disp_val == 0) { vec![sib_op, bg, 11, vg] } else { vec![sib_op, bg, 11, vg, disp_val] }), __th_2)
        } else if al_truthy(sib_load_base) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_base, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit((if (disp_val == 0) { vec![sib_op, 11, ig, vg] } else { vec![sib_op, 11, ig, vg, disp_val] }), __th_2)
        } else if (vg >= 0) {
            xa_be_x64_emit((if (disp_val == 0) { vec![sib_op, bg, ig, vg] } else { vec![sib_op, bg, ig, vg, disp_val] }), st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit((if (disp_val == 0) { vec![sib_op, bg, ig, 11] } else { vec![sib_op, bg, ig, 11, disp_val] }), __th_2)
        }
    } else {
        let areg = xa_be_x64_pick_gpr_temp((if (vg >= 0) { vec![vg] } else { None }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
        let __th_3 = xa_be_x64_emit_idx_addr_clean(areg, op_base, op_idx, op_sc, op_disp, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_store_to_mem(mty, areg, 0, op_val, None, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_4)
    }
}

/// Lower l.store.wb: store the value, fast-skip fixnums/nil and nursery-only writes with no
/// active arena, and call rt_rem_slot only for old-gen or arena-active heap pointer writes.
pub fn xa_be_x64_emit_store_wb(args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let op_base = nth(0, rem);
    let op_off = nth(1, rem);
    let op_val = nth(2, rem);
    let v_var_p = al_eq(xa_air_v_op_tag(op_val), sym("var"));
    let vg = if al_truthy(v_var_p) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_val), loc_map, vmap, fr))
    } else {
        -1
    };
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let lskip_r = xa_be_x64_new_lbl(".Lwbs_", st);
    let lskip = head(lskip_r);
    let lcall_r = xa_be_x64_new_lbl(".Lwbc_", tail(lskip_r));
    let lcall = head(lcall_r);
    let st0 = tail(lcall_r);
    let st1 = if (vg == 7) {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, 7], __th_1);
            let __th_3 = xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
            xa_be_x64_emit(vec![2, 6, 5, tmp0], __th_3)
        }
    } else {
        {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_addr_add(7, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_load_op_gpr(op_val, 6, loc_map, vmap, fr, None, data_map, __th_2)
        }
    };
    let __th_1 = st1;
    let __th_2 = xa_be_x64_emit(vec![3, 7, 0, 6], __th_1);
    let __th_3 = xa_be_x64_emit(vec![1, 0, 6], __th_2);
    let __th_4 = xa_be_x64_emit(vec![31, 0, 7], __th_3);
    let __th_5 = xa_be_x64_emit(vec![5, "e", lskip], __th_4);
    let __th_6 = xa_be_x64_emit(vec![10, 0, 7], __th_5);
    let __th_7 = xa_be_x64_emit(vec![5, "e", lskip], __th_6);
    let __th_8 = xa_be_x64_emit(vec![70, 10, 16], __th_7);
    let __th_9 = xa_be_x64_emit(vec![1, 11, 7], __th_8);
    let __th_10 = xa_be_x64_emit(vec![24, 11, 10], __th_9);
    let __th_11 = xa_be_x64_emit(vec![70, 10, 32], __th_10);
    let __th_12 = xa_be_x64_emit(vec![22, 11, 10], __th_11);
    let __th_13 = xa_be_x64_emit(vec![5, "ae", lcall], __th_12);
    let __th_14 = xa_be_x64_emit(vec![70, 10, 65496], __th_13);
    let __th_15 = xa_be_x64_emit(vec![28, 10, 10], __th_14);
    let __th_16 = xa_be_x64_emit(vec![5, "ne", lcall], __th_15);
    let __th_17 = xa_be_x64_emit(vec![0, lskip], __th_16);
    let __th_18 = xa_be_x64_emit_cold(vec![0, lcall], __th_17);
    let __th_19 = xa_be_x64_emit_cold(vec![9, "rt_rem_slot"], __th_18);
    xa_be_x64_emit_cold(vec![7, lskip], __th_19)
}

/// Indexes the RA cold-safepoint save plan by linear instruction position.
pub fn xa_be_x64_save_plan_map(plan: Val, m: Val) -> Val {
    if plan.is_none() {
        m
    } else {
        xa_be_x64_save_plan_map(tail(plan), map_put(m, head(head(plan)), tail(head(plan))))
    }
}

/// Save pairs `((reg save-loc rk) ...)` the RA planned for the cold safepoint at linear position `ipos`, or nil.
pub fn xa_be_x64_csp_saves(ctx: Val, ipos: Val) -> Val {
    if (ctx.len() > 11) {
        (al_at(ctx, 11)).get(ipos)
    } else {
        None
    }
}

/// Highest raw save slot index in the pairs of one save-plan position, at least `mx`.
pub fn xa_be_x64_pairs_max_raw(pairs: Val, mx: Val) -> Val {
    if pairs.is_none() {
        mx
    } else if al_truthy(xa_air_ra_raw_slot_p(nth(1, head(pairs)))) {
        xa_be_x64_pairs_max_raw(tail(pairs), xa_be_x64_max2(mx, nth(1, nth(1, head(pairs)))))
    } else {
        xa_be_x64_pairs_max_raw(tail(pairs), mx)
    }
}

/// Highest raw save slot index of a cold-safepoint save plan, at least `mx` (the frame must lay those slots out).
pub fn xa_be_x64_plan_max_raw(plan: Val, mx: Val) -> Val {
    if plan.is_none() {
        mx
    } else {
        xa_be_x64_plan_max_raw(tail(plan), xa_be_x64_pairs_max_raw(tail(head(plan)), mx))
    }
}

/// Emit, on the cold path before the slow call's argument setup, the stores of every register a cold safepoint must
/// preserve into its save slot (GPRs by mov, FP values by movsd).
pub fn xa_be_x64_emit_csp_saves_cold(saves: Val, fr: Val, st: Val) -> Val {
    if saves.is_none() {
        st
    } else {
        let sv = head(saves);
        let rx = xa_be_x64_resolve_loc(nth(0, sv), fr);
        let sx = xa_be_x64_resolve_loc(nth(1, sv), fr);
        xa_be_x64_emit_csp_saves_cold(tail(saves), fr, xa_be_x64_emit_cold(if al_eq(head(rx), sym("xmm")) {
            vec![96, 5, tail(sx), tail(rx)]
        } else {
            vec![3, 5, tail(sx), tail(rx)]
        }, st))
    }
}

/// Emit, on the cold path right after the slow call, the reloads of the saved registers; each GC save slot is then
/// reset to nil so no stale root outlives the call.
pub fn xa_be_x64_emit_csp_restores_cold(saves: Val, fr: Val, st: Val) -> Val {
    if saves.is_none() {
        st
    } else {
        let sv = head(saves);
        let rx = xa_be_x64_resolve_loc(nth(0, sv), fr);
        let sx = xa_be_x64_resolve_loc(nth(1, sv), fr);
        let st1 = xa_be_x64_emit_cold(if al_eq(head(rx), sym("xmm")) {
            vec![95, tail(rx), 5, tail(sx)]
        } else {
            vec![2, tail(rx), 5, tail(sx)]
        }, st);
        xa_be_x64_emit_csp_restores_cold(tail(saves), fr, if al_truthy(xa_air_ra_gc_slot_p(nth(1, sv))) {
            xa_be_x64_emit_cold(vec![142, 5, tail(sx), 7], st1)
        } else {
            st1
        })
    }
}

pub fn xa_be_x64_emit_alloc_hdr(r_dst: Val, hdr: Val, st: Val) -> Val {
    if al_truthy(xa_be_x64_i32_fits(hdr)) {
        xa_be_x64_emit(vec![142, r_dst, 0, hdr], st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![4, 11, hdr], __th_1);
        xa_be_x64_emit(vec![3, r_dst, 0, 11], __th_2)
    }
}

/// Emit fast bump-pointer allocation (r12/r13) for constant 8B-aligned sizes, supporting
/// batched nursery checks (alloc-batch-total / alloc-batch-member) and cold rt_alloc fallback.
pub fn xa_be_x64_emit_alloc_const_fast(dst_xloc: Val, n: Val, ntot: Val, hdr: Val, batch_member_p: Val, saves: Val, fr: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let r_dst = (if (dg >= 0) { dg } else { 0 });
    if al_truthy(batch_member_p) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![1, r_dst, 12], __th_1);
        let __th_3 = xa_be_x64_emit(vec![11, 12, n], __th_2);
        let __th_4 = xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3);
        xa_be_x64_store_gpr(dst_xloc, r_dst, __th_4)
    } else {
        let lslow_r = xa_be_x64_new_lbl(".Lalslow_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![14, 11, 12, ntot], __th_1);
            let __th_3 = xa_be_x64_emit(vec![22, 11, 13], __th_2);
            let __th_4 = xa_be_x64_emit(vec![5, "a", lslow], __th_3);
            let __th_5 = xa_be_x64_emit(vec![1, r_dst, 12], __th_4);
            xa_be_x64_emit((if (ntot == n) { vec![1, 12, 11] } else { vec![11, 12, n] }), __th_5)
        };
        let st2 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit_cold(vec![0, lslow], __th_1);
            let __th_3 = xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2);
            let __th_4 = xa_be_x64_emit_cold(vec![4, 7, ntot], __th_3);
            let __th_5 = xa_be_x64_emit_cold(vec![9, "rt_alloc"], __th_4);
            xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5)
        };
        let st3 = (if (ntot > n) { xa_be_x64_emit_cold(vec![14, 12, 0, n], st2) } else { st2 });
        let st4 = (if (r_dst == 0) { st3 } else { xa_be_x64_emit_cold(vec![1, r_dst, 0], st3) });
        let st5 = {
            let __th_1 = st4;
            let __th_2 = xa_be_x64_emit_cold(vec![7, ldone], __th_1);
            let __th_3 = xa_be_x64_emit(vec![0, ldone], __th_2);
            xa_be_x64_emit_alloc_hdr(r_dst, hdr, __th_3)
        };
        xa_be_x64_store_gpr(dst_xloc, r_dst, st5)
    }
}

/// Lower l.alloc and l.alloc.fill: fast const bump path or dynamic size validation/alignment,
/// cold rt_alloc slow path, fill loop, and conditional old-gen/arena write-barrier recording.
pub fn xa_be_x64_emit_alloc(dst_xloc: Val, args: Val, attrs: Val, fill_p: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, saves: Val, st: Val) -> Val {
    let op_sz = nth(0, args);
    let op_hdr = nth(1, args);
    let sz_imm_p = if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i")) {
        xa_be_x64_i32_fits(xa_air_v_op_arg1(op_sz))
    } else {
        None
    };
    let imm_raw_sz = (if al_truthy(sz_imm_p) { xa_air_v_op_arg1(op_sz) } else { 0 });
    let imm_oob = (if al_truthy(sz_imm_p) { ((imm_raw_sz < 0) || (imm_raw_sz > 536870912)) } else { None });
    let imm_eff_sz = if (al_truthy(sz_imm_p) && (!al_truthy(imm_oob))) {
        {
            let a = xa_be_x64_align_up(imm_raw_sz, 8);
            if (a < 8) {
                8
            } else {
                a
            }
        }
    } else {
        0
    };
    let const_fast_p = if (!al_truthy(fill_p)) {
        if al_truthy(sz_imm_p) {
            (
                (!al_truthy(imm_oob)) &&
                (
                    (imm_raw_sz > 0) &&
                    ((al_mod(imm_raw_sz, 8) == 0) && al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")))
                )
            )
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(const_fast_p) {
        let batch_member_p = xa_be_x64_attr_flag_p(attrs, "alloc-batch-member");
        let bt_h = xa_air_v_get_attr(attrs, "alloc-batch-total");
        let ntot = if ((!bt_h.is_none()) &&
                numberp(tail(bt_h)) &&
                (tail(bt_h) >= imm_eff_sz) &&
                (tail(bt_h) <= 32768)) {
            tail(bt_h)
        } else {
            imm_eff_sz
        };
        xa_be_x64_emit_alloc_const_fast(dst_xloc, imm_eff_sz, ntot, xa_air_v_op_arg1(op_hdr), batch_member_p, saves, fr, st)
    } else {
        let op_fill = (if al_truthy(fill_p) { nth(2, args) } else { None });
        let val_fill_p = if al_truthy(fill_p) {
            {
                let ft = xa_air_v_op_tag(op_fill);
                if al_eq(ft, sym("var")) {
                    let fty = xa_air_v_op_type(op_fill, valtbl);
                    (fty.is_none() || (fty.to_string() == "val"))
                } else {
                    (
                        al_eq(ft, sym("imm-nil")) ||
                        (
                            al_eq(ft, sym("imm-t")) ||
                            (
                                al_eq(ft, sym("imm-sym")) ||
                                (al_eq(ft, sym("imm-str")) || (al_eq(ft, sym("imm-data")) || al_eq(ft, sym("imm-quote"))))
                            )
                        )
                    )
                }
            }
        } else {
            None
        };
        let lslow_r = xa_be_x64_new_lbl(".Lalslow_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_x64_new_lbl(".Laldon_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let tmp2 = xa_be_x64_fr_tmp2(fr);
        let tmp3 = xa_be_x64_fr_tmp3(fr);
        let fill_stage_off = xa_be_x64_stage_slot_off(fr, 0);
        let fill_slot = (if al_truthy(val_fill_p) { fill_stage_off } else { tmp2 });
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_load_op_gpr(op_sz, 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![3, 5, tmp0, 11], __th_2);
            let __th_4 = xa_be_x64_load_op_gpr(op_hdr, 11, loc_map, vmap, fr, None, data_map, __th_3);
            xa_be_x64_emit(vec![3, 5, tmp1, 11], __th_4)
        };
        let st2a = if al_truthy(fill_p) {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_load_op_gpr(op_fill, 11, loc_map, vmap, fr, val_fill_p, data_map, __th_1);
                xa_be_x64_emit(vec![3, 5, fill_slot, 11], __th_2)
            }
        } else {
            st1
        };
        let st2 = {
            let __th_1 = st2a;
            let __th_2 = xa_be_x64_emit(vec![2, 0, 5, tmp0], __th_1);
            xa_be_x64_emit(vec![2, 1, 5, tmp1], __th_2)
        };
        let st3 = (if al_truthy(imm_oob) { xa_be_x64_emit(vec![7, lslow], st2) } else { (if al_truthy(sz_imm_p) { {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![4, 11, imm_eff_sz], __th_1);
            let __th_3 = xa_be_x64_emit(vec![3, 5, tmp0, 11], __th_2);
            xa_be_x64_emit(vec![14, 11, 12, imm_eff_sz], __th_3)
        } } else { {
            let lnz_r = xa_be_x64_new_lbl(".Laln0_", st2);
            let lnz = head(lnz_r);
            let __th_1 = tail(lnz_r);
            let __th_2 = xa_be_x64_emit(vec![10, 0, 536870912], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "a", lslow], __th_2);
            let __th_4 = xa_be_x64_emit(vec![10, 0, 0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![5, "g", lnz], __th_4);
            let __th_6 = xa_be_x64_emit(vec![4, 0, 8], __th_5);
            let __th_7 = xa_be_x64_emit(vec![0, lnz], __th_6);
            let __th_8 = xa_be_x64_emit(vec![11, 0, 7], __th_7);
            let __th_9 = xa_be_x64_emit(vec![31, 0, -8], __th_8);
            let __th_10 = xa_be_x64_emit(vec![3, 5, tmp0, 0], __th_9);
            let __th_11 = xa_be_x64_emit(vec![1, 11, 12], __th_10);
            xa_be_x64_emit(vec![23, 11, 0], __th_11)
        } }) });
        let st4 = if al_truthy(imm_oob) {
            st3
        } else {
            {
                let __th_1 = st3;
                let __th_2 = xa_be_x64_emit(vec![22, 11, 13], __th_1);
                let __th_3 = xa_be_x64_emit(vec![5, "a", lslow], __th_2);
                let __th_4 = xa_be_x64_emit(vec![1, 0, 12], __th_3);
                let __th_5 = xa_be_x64_emit(vec![1, 12, 11], __th_4);
                xa_be_x64_emit(vec![3, 0, 0, 1], __th_5)
            }
        };
        let st5 = {
            let __th_1 = st4;
            let __th_2 = xa_be_x64_emit_cold(vec![0, lslow], __th_1);
            let __th_3 = xa_be_x64_emit_csp_saves_cold(saves, fr, __th_2);
            let __th_4 = xa_be_x64_emit_cold(vec![2, 7, 5, tmp0], __th_3);
            let __th_5 = xa_be_x64_emit_cold(vec![9, "rt_alloc"], __th_4);
            let __th_6 = xa_be_x64_emit_csp_restores_cold(saves, fr, __th_5);
            let __th_7 = xa_be_x64_emit_cold(vec![2, 1, 5, tmp1], __th_6);
            let __th_8 = xa_be_x64_emit_cold(vec![3, 0, 0, 1], __th_7);
            xa_be_x64_emit_cold(vec![7, ldone], __th_8)
        };
        let st6 = xa_be_x64_emit(vec![0, ldone], st5);
        if (!al_truthy(fill_p)) {
            xa_be_x64_store_gpr(dst_xloc, 0, st6)
        } else {
            let lloop_r = xa_be_x64_new_lbl(".Lalfill_", st6);
            let lloop = head(lloop_r);
            let lfend_r = xa_be_x64_new_lbl(".Lalfdn_", tail(lloop_r));
            let lfend = head(lfend_r);
            let st7 = {
                let __th_1 = tail(lfend_r);
                let __th_2 = xa_be_x64_emit(vec![2, 1, 5, tmp0], __th_1);
                let __th_3 = xa_be_x64_emit(vec![2, 2, 5, fill_slot], __th_2);
                let __th_4 = xa_be_x64_emit(vec![14, 8, 0, 8], __th_3);
                let __th_5 = xa_be_x64_emit(vec![1, 9, 0], __th_4);
                let __th_6 = xa_be_x64_emit(vec![23, 9, 1], __th_5);
                let __th_7 = xa_be_x64_emit(vec![0, lloop], __th_6);
                let __th_8 = xa_be_x64_emit(vec![22, 8, 9], __th_7);
                let __th_9 = xa_be_x64_emit(vec![5, "ae", lfend], __th_8);
                let __th_10 = xa_be_x64_emit(vec![3, 8, 0, 2], __th_9);
                let __th_11 = xa_be_x64_emit(vec![11, 8, 8], __th_10);
                let __th_12 = xa_be_x64_emit(vec![7, lloop], __th_11);
                xa_be_x64_emit(vec![0, lfend], __th_12)
            };
            if ((!al_truthy(val_fill_p)) ||
                (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) &&
                    (!(al_truthy(xa_air_v_hdr_kind_has_val_p(al_mod(xa_air_v_op_arg1(op_hdr), 256))))))) {
                xa_be_x64_store_gpr(dst_xloc, 0, st7)
            } else {
                let lwb_r = xa_be_x64_new_lbl(".Lalwb_", st7);
                let lwb = head(lwb_r);
                let lwbn_r = xa_be_x64_new_lbl(".Lalwbn_", tail(lwb_r));
                let lwbn = head(lwbn_r);
                let lwbdn_r = xa_be_x64_new_lbl(".Lalwbdn_", tail(lwbn_r));
                let lwbdn = head(lwbdn_r);
                let lskip_r = xa_be_x64_new_lbl(".Lalwbsk_", tail(lwbdn_r));
                let lskip = head(lskip_r);
                let wb_start = if (al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")) && (al_mod(xa_air_v_op_arg1(op_hdr), 256) == 104)) {
                    16
                } else {
                    8
                };
                let st8 = {
                    let __th_1 = tail(lskip_r);
                    let __th_2 = xa_be_x64_emit(vec![1, 11, 2], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![31, 11, 7], __th_2);
                    let __th_4 = xa_be_x64_emit(vec![5, "e", lskip], __th_3);
                    let __th_5 = xa_be_x64_emit(vec![10, 11, 7], __th_4);
                    let __th_6 = xa_be_x64_emit(vec![5, "e", lskip], __th_5);
                    let __th_7 = xa_be_x64_emit(vec![70, 8, 16], __th_6);
                    let __th_8 = xa_be_x64_emit(vec![1, 11, 0], __th_7);
                    let __th_9 = xa_be_x64_emit(vec![24, 11, 8], __th_8);
                    let __th_10 = xa_be_x64_emit(vec![70, 8, 32], __th_9);
                    let __th_11 = xa_be_x64_emit(vec![22, 11, 8], __th_10);
                    let __th_12 = xa_be_x64_emit(vec![5, "ae", lwb], __th_11);
                    let __th_13 = xa_be_x64_emit(vec![70, 11, 65496], __th_12);
                    let __th_14 = xa_be_x64_emit(vec![28, 11, 11], __th_13);
                    let __th_15 = xa_be_x64_emit(vec![5, "ne", lwb], __th_14);
                    let __th_16 = xa_be_x64_emit(vec![7, lskip], __th_15);
                    let __th_17 = xa_be_x64_emit(vec![0, lwb], __th_16);
                    let __th_18 = xa_be_x64_emit(vec![3, 5, tmp1, 0], __th_17);
                    let __th_19 = xa_be_x64_emit(vec![14, 8, 0, wb_start], __th_18);
                    let __th_20 = xa_be_x64_emit(vec![3, 5, tmp2, 8], __th_19);
                    let __th_21 = xa_be_x64_emit(vec![3, 5, tmp3, 9], __th_20);
                    let __th_22 = xa_be_x64_emit(vec![0, lwbn], __th_21);
                    let __th_23 = xa_be_x64_emit(vec![2, 8, 5, tmp2], __th_22);
                    let __th_24 = xa_be_x64_emit(vec![2, 9, 5, tmp3], __th_23);
                    let __th_25 = xa_be_x64_emit(vec![22, 8, 9], __th_24);
                    let __th_26 = xa_be_x64_emit(vec![5, "ae", lwbdn], __th_25);
                    let __th_27 = xa_be_x64_emit(vec![1, 7, 8], __th_26);
                    let __th_28 = xa_be_x64_emit(vec![2, 6, 5, fill_stage_off], __th_27);
                    let __th_29 = xa_be_x64_emit(vec![9, "rt_rem_slot"], __th_28);
                    let __th_30 = xa_be_x64_emit(vec![2, 8, 5, tmp2], __th_29);
                    let __th_31 = xa_be_x64_emit(vec![11, 8, 8], __th_30);
                    let __th_32 = xa_be_x64_emit(vec![3, 5, tmp2, 8], __th_31);
                    let __th_33 = xa_be_x64_emit(vec![7, lwbn], __th_32);
                    let __th_34 = xa_be_x64_emit(vec![0, lwbdn], __th_33);
                    let __th_35 = xa_be_x64_emit(vec![2, 0, 5, tmp1], __th_34);
                    let __th_36 = xa_be_x64_emit(vec![0, lskip], __th_35);
                    let __th_37 = xa_be_x64_emit(vec![4, 11, 7], __th_36);
                    xa_be_x64_emit(vec![3, 5, fill_stage_off, 11], __th_37)
                };
                xa_be_x64_store_gpr(dst_xloc, 0, st8)
            }
        }
    }
}

/// Populate a newly allocated closure's captured environment slots via rt_rem_slot write barriers.
pub fn xa_be_x64_emit_fill_clo_env(envs: Val, idx: Val, fr: Val, st: Val) -> Val {
    if envs.is_none() {
        st
    } else {
        let clo_off = xa_be_x64_stage_slot_off(fr, 0);
        let env_off = xa_be_x64_stage_slot_off(fr, al_wrap((idx + 1)));
        let slot_off = al_wrap((36 + al_wrap((8 * idx))));
        xa_be_x64_emit_fill_clo_env(tail(envs), al_wrap((idx + 1)), fr, {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 7, 5, clo_off], __th_1);
            let __th_3 = xa_be_x64_emit(vec![14, 7, 7, slot_off], __th_2);
            let __th_4 = xa_be_x64_emit(vec![2, 6, 5, env_off], __th_3);
            xa_be_x64_emit(vec![9, "rt_rem_slot"], __th_4)
        })
    }
}

/// Store argument operands sequentially into GC-rooted staging slots before a safepoint call.
pub fn xa_be_x64_stage_args_loop(args: Val, idx: Val, base_slot: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let off = xa_be_x64_gc_slot_off(al_wrap((base_slot + idx)));
        xa_be_x64_stage_args_loop(tail(args), al_wrap((idx + 1)), base_slot, loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))
    }
}

/// Stage arguments `a0..a{k-1}` in reverse GC-slot order so [argv_ptr + 8*j] is ascending!
pub fn xa_be_x64_stage_argv_loop(args: Val, j: Val, argc: Val, fr: Val, loc_map: Val, vmap: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else {
        let off = xa_be_x64_gc_slot_off(al_wrap((xa_be_x64_fr_stage_start(fr) + al_wrap((al_wrap((argc - 1)) - j)))));
        xa_be_x64_stage_argv_loop(tail(args), al_wrap((j + 1)), argc, fr, loc_map, vmap, data_map, xa_be_x64_move_op_to_xloc(cons(sym("mem"), off), head(args), loc_map, vmap, fr, None, data_map, st))
    }
}

/// Overwrite used GC staging slots with tagged nil (7) after a call so dead pointers are not retained.
pub fn xa_be_x64_scrub_stage_slots(cnt: Val, fr: Val, st: Val) -> Val {
    if (cnt <= 0) {
        st
    } else if (cnt == 1) {
        xa_be_x64_emit(vec![142, 5, xa_be_x64_stage_slot_off(fr, 0), 7], st)
    } else {
        let st1 = xa_be_x64_emit(vec![4, 11, 7], st);
        xa_be_x64_scrub_stage_slots_loop(0, cnt, fr, st1)
    }
}

/// Tail-recursive loop storing tagged nil (r11=7) into each staged GC slot.
pub fn xa_be_x64_scrub_stage_slots_loop(idx: Val, cnt: Val, fr: Val, st: Val) -> Val {
    if (idx >= cnt) {
        st
    } else {
        let off = xa_be_x64_stage_slot_off(fr, idx);
        xa_be_x64_scrub_stage_slots_loop(al_wrap((idx + 1)), cnt, fr, xa_be_x64_emit(vec![3, 5, off, 11], st))
    }
}

/// Lower h.clo.new: load static closure pointer (tag 4) when 0 captures, else stage captures,
/// allocate via rt_alloc_clo, fill env slots with write barriers, and scrub staging slots.
pub fn xa_be_x64_emit_clo_new(dst_xloc: Val, args: Val, fn_lbl_map: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let fname = xa_air_v_callee_name(args);
    let envs = tail(args);
    let nenv = xa_list_len(envs);
    if (nenv == 0) {
        let clbl = xa_be_x64_clo_lbl(fname, fn_lbl_map);
        if clbl.is_none() {
            panic!("{}", concat("Unknown builtin closure: ", fname));
        } else {
            let r_d = (if (xa_be_x64_op_gpr_id(dst_xloc) >= 0) { xa_be_x64_op_gpr_id(dst_xloc) } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![15, r_d, clbl], __th_1);
            let __th_3 = xa_be_x64_emit(vec![11, r_d, 4], __th_2);
            xa_be_x64_store_gpr(dst_xloc, r_d, __th_3)
        }
    } else {
        let flbl = xa_be_x64_fn_lbl(fname, fn_lbl_map);
        let fh = (if fn_lbl_map.is_none() { None } else { fn_lbl_map.get(fname) });
        let arity = (if fh.is_none() { 0 } else { nth(2, fh) });
        let clo_off = xa_be_x64_stage_slot_off(fr, 0);
        let st1 = xa_be_x64_stage_args_loop(envs, 1, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, st);
        let __th_1 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![15, 7, flbl], __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, 6, arity], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 2, nenv], __th_3);
            let __th_5 = xa_be_x64_emit(vec![4, 1, 7], __th_4);
            let __th_6 = xa_be_x64_emit(vec![9, "rt_alloc_clo"], __th_5);
            xa_be_x64_emit(vec![3, 5, clo_off, 0], __th_6)
        };
        let __th_2 = xa_be_x64_emit_fill_clo_env(envs, 0, fr, __th_1);
        let __th_3 = xa_be_x64_load_gpr(cons(sym("mem"), clo_off), 0, __th_2);
        let __th_4 = xa_be_x64_scrub_stage_slots(al_wrap((1 + nenv)), fr, __th_3);
        xa_be_x64_store_gpr(dst_xloc, 0, __th_4)
    }
}

/// Direct fixed-arg call setup (a0..a5 -> rdi..r9, xmm0..xmm7, overflow -> gs:[512..])
pub fn xa_be_x64_split_call_args(args: Val, gidx: Val, fidx: Val, eidx: Val, vmap: Val, valtbl: Val, loc_map: Val, reg_pairs: Val, imm_regs: Val, extras: Val) -> Val {
    if args.is_none() {
        if (eidx > 1024) {
            panic!("{}", concat("x64 call extra-args overflow: max 1024 qwords, got ", eidx.to_string()));
        } else {
            vec![reverse(reg_pairs), reverse(imm_regs), reverse(extras), eidx]
        }
    } else {
        let op = head(args);
        let tag = xa_air_v_op_tag(op);
        let oty = xa_air_v_op_type(op, valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let simd_p = al_eq(rk, sym("simd"));
        let targs = vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"];
        let tfp = vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
        if al_truthy(fp_or_simd) {
            if (fidx < 8) {
                let dst_reg = nth(fidx, tfp);
                if al_eq(tag, sym("var")) {
                    let loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
                    let loc = if (al_truthy(simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc0))) {
                        vec![sym("simd-slot"), nth(1, loc0)]
                    } else {
                        loc0
                    };
                    xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
                } else {
                    xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
                }
            } else if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)))) {
                panic!("{}", concat("x64 call extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_x64_split_call_args(tail(args), gidx, al_wrap((fidx + 1)), al_wrap((eidx + (if al_truthy(simd_p) { 2 } else { 1 }))), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons(vec![eidx, rk, op], extras))
            }
        } else if (gidx < 6) {
            let dst_reg = nth(gidx, targs);
            if al_eq(tag, sym("var")) {
                let loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
                xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, cons(cons(dst_reg, loc), reg_pairs), imm_regs, extras)
            } else {
                xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, eidx, vmap, valtbl, loc_map, reg_pairs, cons(cons(dst_reg, op), imm_regs), extras)
            }
        } else {
            if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, sym("gpr"))))) {
                panic!("{}", concat("x64 call extra-args overflow at slot ", eidx.to_string()));
            } else {
                xa_be_x64_split_call_args(tail(args), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)), vmap, valtbl, loc_map, reg_pairs, imm_regs, cons(vec![eidx, sym("gpr"), op], extras))
            }
        }
    }
}

/// Spill >6 GPR / >8 XMM call arguments into gs:[512..] and publish the qword count in gs:[200].
pub fn xa_be_x64_store_extra_call_args(extras: Val, n_qwords: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_store_extra_call_args_loop(extras, 0, 0, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(vec![150, 200, n_qwords], __th_2)
    }
}

/// Store each overflow call argument into its gs:[512 + 8*idx] slot without clobbering saved t0.
pub fn xa_be_x64_store_extra_call_args_loop(extras: Val, t0: Val, tmp0: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if extras.is_none() {
        st
    } else {
        let it = head(extras);
        let eidx = nth(0, it);
        let rk = nth(1, it);
        let _chk = if al_truthy(xa_be_x64_extra_arg_slot_ok_p(eidx, rk)) {
            None
        } else {
            panic!("{}", concat("x64 call extra-args overflow at slot ", eidx.to_string()))
        };
        let op = nth(2, it);
        let off = al_wrap((512 + al_wrap((8 * eidx))));
        let st1 = (if al_eq(rk, sym("simd")) { {
            let tx = xa_be_x64_pick_xmm_temp(None);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![98, 5, tmp1, tx], __th_1);
            let __th_3 = xa_be_x64_load_op_xmm(op, tx, loc_map, vmap, fr, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![70, 11, 0], __th_3);
            let __th_5 = xa_be_x64_emit(vec![98, 11, off, tx], __th_4);
            xa_be_x64_emit(vec![97, tx, 5, tmp1], __th_5)
        } } else { (if al_eq(rk, sym("fp")) { {
            let v_var_p = al_eq(xa_air_v_op_tag(op), sym("var"));
            let vxloc = if al_truthy(v_var_p) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr)
            } else {
                None
            };
            let vx = (if al_truthy(v_var_p) { xa_be_x64_op_xmm_id(vxloc) } else { -1 });
            if (vx >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![80, 11, vx], __th_1);
                xa_be_x64_emit(vec![71, off, 11], __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![71, off, 11], __th_2)
            }
        } } else { {
            let v_var_p = al_eq(xa_air_v_op_tag(op), sym("var"));
            let vg = if al_truthy(v_var_p) {
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
            } else {
                -1
            };
            if (vg >= 0) {
                xa_be_x64_emit(vec![71, off, vg], st)
            } else {
                let imm32 = xa_be_x64_const_i32_if_ok(op, None, data_map);
                if (!imm32.is_none()) {
                    xa_be_x64_emit(vec![150, off, imm32], st)
                } else {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_emit(vec![71, off, 11], __th_2)
                }
            }
        } }) });
        xa_be_x64_store_extra_call_args_loop(tail(extras), t0, tmp0, loc_map, vmap, fr, data_map, st1)
    }
}

/// Materialize immediate GPR and XMM call arguments after register-to-register parcopies complete.
pub fn xa_be_x64_load_imm_call_args(imm_regs: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if imm_regs.is_none() {
        st
    } else {
        let it = head(imm_regs);
        let rname = head(it);
        let op = tail(it);
        let gid = xa_be_x64_gpr_id(rname);
        if (gid >= 0) {
            xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, None, data_map, st))
        } else {
            let xid = xa_be_x64_xmm_id(rname);
            xa_be_x64_load_imm_call_args(tail(imm_regs), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm(op, xid, loc_map, vmap, fr, data_map, st))
        }
    }
}

/// Set up all arguments for a fixed-arity direct call: overflow args to gs:[512..],
/// cycle-free register parcopy into rdi..r9 / xmm0..xmm7, then immediate loads.
pub fn xa_be_x64_emit_fixed_args_setup(args: Val, extra_pairs: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sp = xa_be_x64_split_call_args(args, 0, 0, 0, vmap, valtbl, loc_map, None, None, None);
    let reg_pairs = xa_append_fast(nth(0, sp), extra_pairs);
    let imm_regs = nth(1, sp);
    let extras = nth(2, sp);
    let n_qwords = nth(3, sp);
    let st1 = xa_be_x64_store_extra_call_args(extras, n_qwords, loc_map, vmap, fr, data_map, st);
    let movs = (if reg_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(reg_pairs, "r11") });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("Call parcopy error: ", nth(1, movs)));
    } else {
        let __th_1 = st1;
        let __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1);
        xa_be_x64_load_imm_call_args(imm_regs, loc_map, vmap, fr, data_map, __th_2)
    }
}

/// Receive 1 or multiple return values into dsts
/// Map multi-value return index 0..3 to its x86-64 return GPR (rax, rdx, rcx, r8).
pub fn xa_be_x64_mv_reg_for_idx(i: Val) -> Val {
    match i {
        0 => {
            "rax"
        }
        1 => {
            "rdx"
        }
        2 => {
            "rcx"
        }
        3 => {
            "r8"
        }
        _ => {
            None
        }
    }
}

/// Fill live excess multi-value destination slots with tagged nil when a callee returned a single value.
pub fn xa_be_x64_emit_recv_fill_nil_xlocs(xlocs: Val, lives: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else {
        xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(lives), if al_truthy(head(lives)) {
            xa_be_x64_store_const_xloc(head(xlocs), vec![sym("imm-nil")], None, None, st)
        } else {
            st
        })
    }
}

/// Build parallel-copy pairs moving secondary return values (rdx, rcx, r8) into live destinations.
pub fn xa_be_x64_mv_build_parcopy_123(raw_locs: Val, lives: Val, idx: Val, acc: Val) -> Val {
    if (raw_locs.is_none() || lives.is_none() || (idx >= 4)) {
        reverse(acc)
    } else if al_truthy(head(lives)) {
        xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), cons(cons(head(raw_locs), xa_be_x64_mv_reg_for_idx(idx)), acc))
    } else {
        xa_be_x64_mv_build_parcopy_123(tail(raw_locs), tail(lives), al_wrap((idx + 1)), acc)
    }
}

/// Bounds-check multi-value return index >=4 against the 4-qword thread-context mv-roots area (TC 232..263).
pub fn xa_be_x64_mv_off_ok_p(idx: Val) -> Val {
    (al_wrap((232 + al_wrap((8 * al_wrap((idx - 4)))))) < 264)
}

/// Verify FP/SIMD return count fits within the 8 XMM return registers (xmm0..xmm7).
pub fn xa_be_x64_fp_ret_count_ok_p(n: Val) -> Val {
    (n <= 8)
}

/// Receive multi-value return slots 4..7 from gs:[232..256], clamping missing values to nil via mv-count.
pub fn xa_be_x64_emit_recv_mv_extra_4plus(xlocs: Val, lives: Val, idx: Val, fr: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else if (!al_truthy(xa_be_x64_mv_off_ok_p(idx))) {
        panic!("{}", concat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else if (!al_truthy(head(lives))) {
        xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st)
    } else {
        let xloc = head(xlocs);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))));
        let lnil_r = xa_be_x64_new_lbl(".Lmv4n_", st);
        let lnil = head(lnil_r);
        let ldone_r = xa_be_x64_new_lbl(".Lmv4d_", tail(lnil_r));
        let ldone = head(ldone_r);
        let st1 = {
            let __th_1 = tail(ldone_r);
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![10, 11, idx], __th_2);
            xa_be_x64_emit(vec![5, "le", lnil], __th_3)
        };
        let st2 = if al_eq(head(xloc), sym("gpr")) {
            xa_be_x64_emit(vec![70, tail(xloc), gs_off], st1)
        } else {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![70, 11, gs_off], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        };
        let st3 = {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![7, ldone], __th_1);
            let __th_3 = xa_be_x64_emit(vec![0, lnil], __th_2);
            let __th_4 = xa_be_x64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, __th_3);
            xa_be_x64_emit(vec![0, ldone], __th_4)
        };
        xa_be_x64_emit_recv_mv_extra_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), fr, st3)
    }
}

/// Advance past the first n elements of a list (used to slice return destinations 4+).
pub fn xa_be_x64_drop_first_n(xs: Val, n: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        xs
    } else {
        xa_be_x64_drop_first_n(tail(xs), al_wrap((n - 1)))
    }
}

/// Cycle-free multi-value GPR receiver (shared by call return & catch handler entry!):
/// Expects raw RA locations (`ra-locs`), resolved x64 locations (`xlocs`), and `live-flags` (len >= 2).
pub fn xa_be_x64_emit_mv_gpr_recv_core(ra_locs: Val, xlocs: Val, live_flags: Val, fr: Val, skip_clear_marker_p: Val, st: Val) -> Val {
    let n = xa_list_len(xlocs);
    let lsng_r = xa_be_x64_new_lbl(".Lmvsng_", st);
    let lsng = head(lsng_r);
    let ldone_r = xa_be_x64_new_lbl(".Lmvdon_", tail(lsng_r));
    let ldone = head(ldone_r);
    let xloc0 = head(xlocs);
    let live0 = head(live_flags);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let pairs123 = xa_be_x64_mv_build_parcopy_123(tail(ra_locs), tail(live_flags), 1, None);
    let movs123 = (if pairs123.is_none() { None } else { xa_air_ra_resolve_parcopy(pairs123, "r11") });
    let st0 = tail(ldone_r);
    let st1 = {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_emit(vec![70, 11, 224], __th_1);
        let __th_3 = xa_be_x64_emit(vec![22, 11, 4], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "ne", lsng], __th_3);
        let __th_5 = xa_be_x64_emit(vec![3, 5, tmp0, 0], __th_4);
        let __th_6 = xa_be_x64_emit(vec![70, 11, 216], __th_5);
        let __th_7 = xa_be_x64_emit(vec![3, 5, tmp1, 11], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 0, 7], __th_7);
        let __th_9 = xa_be_x64_emit(vec![10, 11, 1], __th_8);
        xa_be_x64_emit(vec![76, "le", 2, 0], __th_9)
    };
    let st2 = if (n >= 3) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![10, 11, 2], __th_1);
            xa_be_x64_emit(vec![76, "le", 1, 0], __th_2)
        }
    } else {
        st1
    };
    let st3 = if (n >= 4) {
        {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![10, 11, 3], __th_1);
            xa_be_x64_emit(vec![76, "le", 8, 0], __th_2)
        }
    } else {
        st2
    };
    let st4 = if (pairp(movs123) && al_eq(head(movs123), sym("err"))) {
        panic!("{}", concat("MV recv parcopy error: ", nth(1, movs123)))
    } else {
        xa_be_x64_emit_parcopy_movs(movs123, fr, st3)
    };
    let rest4 = xa_be_x64_drop_first_n(xlocs, 4);
    let rest4_l = xa_be_x64_drop_first_n(live_flags, 4);
    let st4b = xa_be_x64_emit_recv_mv_extra_4plus(rest4, rest4_l, 4, fr, st4);
    let st4c = if al_truthy(live0) {
        {
            let __th_1 = st4b;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp0], __th_1);
            xa_be_x64_store_gpr(xloc0, 11, __th_2)
        }
    } else {
        st4b
    };
    let st4d = {
        let __th_1 = st4c;
        let __th_2 = xa_be_x64_emit(vec![7, ldone], __th_1);
        xa_be_x64_emit(vec![0, lsng], __th_2)
    };
    let st4e = (if al_truthy(live0) { xa_be_x64_store_gpr(xloc0, 0, st4d) } else { st4d });
    let st5 = {
        let __th_1 = st4e;
        let __th_2 = xa_be_x64_emit_recv_fill_nil_xlocs(tail(xlocs), tail(live_flags), __th_1);
        xa_be_x64_emit(vec![0, ldone], __th_2)
    };
    if al_truthy(skip_clear_marker_p) {
        st5
    } else {
        let __th_1 = st5;
        let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
        xa_be_x64_emit(vec![71, 224, 11], __th_2)
    }
}

/// Check whether a named AIR vreg has a live RA interval (used to skip storing dead results).
pub fn xa_be_x64_vname_live_p(vname: Val, vmap: Val, live_m: Val) -> Val {
    let vid = vmap.get(vname);
    ((!vid.is_none()) && live_m.contains_key(vid))
}

/// Partition call return destinations into GPR return lanes and xmm0..xmm7 FP/SIMD parcopy pairs.
pub fn xa_be_x64_split_recv_dsts(dsts: Val, loc_map: Val, vmap: Val, fr: Val, fidx: Val, gpr_ra: Val, gpr_xl: Val, gpr_live: Val, fp_pairs: Val) -> Val {
    if dsts.is_none() {
        vec![reverse(gpr_ra), reverse(gpr_xl), reverse(gpr_live), reverse(fp_pairs)]
    } else {
        let d = head(dsts);
        let dname = xa_air_v_dst_name(d);
        let dty = xa_air_v_dst_type(d);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep(dty));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let vid = vmap.get(dname);
        let live_p = xa_be_x64_fr_live_m(fr).contains_key(vid);
        let loc0 = loc_map.get(vid);
        let loc = if (al_eq(rk, sym("simd")) && al_truthy(xa_air_ra_raw_slot_p(loc0))) {
            vec![sym("simd-slot"), nth(1, loc0)]
        } else {
            loc0
        };
        let tfp = vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
        if al_truthy(fp_or_simd) {
            if (!(al_truthy(xa_be_x64_fp_ret_count_ok_p(al_wrap((fidx + 1)))))) {
                panic!("{}", concat("x64 recv FP overflow: max 8 FP/SIMD return regs, got idx ", fidx.to_string()));
            } else {
                let np = (if al_truthy(live_p) { cons(cons(loc, nth(fidx, tfp)), fp_pairs) } else { fp_pairs });
                xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, al_wrap((fidx + 1)), gpr_ra, gpr_xl, gpr_live, np)
            }
        } else {
            xa_be_x64_split_recv_dsts(tail(dsts), loc_map, vmap, fr, fidx, cons(loc, gpr_ra), cons(xa_be_x64_resolve_loc(loc, fr), gpr_xl), cons(live_p, gpr_live), fp_pairs)
        }
    }
}

/// Lower single- or multi-value call return reception across both XMM and GPR/TC return lanes.
pub fn xa_be_x64_emit_recv_results(dsts: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None);
        let gpr_ra = nth(0, sp);
        let gpr_xl = nth(1, sp);
        let gpr_live = nth(2, sp);
        let fp_pairs = nth(3, sp);
        let fp_movs = (if fp_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(fp_pairs, "r11") });
        let st1 = if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) {
            panic!("{}", concat("Recv FP parcopy error: ", nth(1, fp_movs)))
        } else {
            xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
        };
        let ng = xa_list_len(gpr_xl);
        if (ng == 0) {
            st1
        } else if (ng == 1) {
            if al_truthy(head(gpr_live)) {
                xa_be_x64_store_gpr(head(gpr_xl), 0, st1)
            } else {
                st1
            }
        } else {
            xa_be_x64_emit_mv_gpr_recv_core(gpr_ra, gpr_xl, gpr_live, fr, None, st1)
        }
    }
}

/// True when no destination in `dsts` has a use (operand of any instruction, terminator or edge copy).
pub fn xa_be_x64_dsts_unused_p(dsts: Val, use_cnt_m: Val) -> Val {
    if dsts.is_none() {
        true
    } else if (!use_cnt_m.get(xa_air_v_dst_name(head(dsts))).is_none()) {
        None
    } else {
        xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m)
    }
}

/// Destinations a call must receive: a multi-result call whose results after the first are never used receives only
/// its first result (no MV-marker pre-clear, check or nil fill); `xa-be-x64-mv-post-clear` then clears the marker.
pub fn xa_be_x64_mv_live_dsts(dsts: Val, use_cnt_m: Val) -> Val {
    if (pairp(dsts) && pairp(tail(dsts)) && al_truthy(xa_be_x64_dsts_unused_p(tail(dsts), use_cnt_m))) {
        vec![head(dsts)]
    } else {
        dsts
    }
}

/// After a call whose unused extra results were dropped, clear gs:[224] so no MV marker the callee published
/// outlives the call site (the same final marker state as the full MV receive sequence).
pub fn xa_be_x64_mv_post_clear(dsts: Val, rdsts: Val, st: Val) -> Val {
    if (xa_list_len(dsts) > xa_list_len(rdsts)) {
        xa_be_x64_emit(vec![150, 224, 0], st)
    } else {
        st
    }
}

/// Receive an `mv-exact` call's results (xa-air-l-exact-mv-loop): rax/rdx/rcx/r8 by one parallel copy, 4..7 from
/// gs:[232..256], no marker/count check or nil fill; then clear the marker as after any MV receive.
pub fn xa_be_x64_emit_recv_exact(dsts: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let sp = xa_be_x64_split_recv_dsts(dsts, loc_map, vmap, fr, 0, None, None, None, None);
    let gpr_ra = nth(0, sp);
    let gpr_xl = nth(1, sp);
    let gpr_live = nth(2, sp);
    let fp_pairs = nth(3, sp);
    let fp_movs = (if fp_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(fp_pairs, "r11") });
    let st1 = if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) {
        panic!("{}", concat("Recv FP parcopy error: ", nth(1, fp_movs)))
    } else {
        xa_be_x64_emit_parcopy_movs(fp_movs, fr, st)
    };
    let pairs = xa_be_x64_mv_build_parcopy_123(gpr_ra, gpr_live, 0, None);
    let movs = (if pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(pairs, "r11") });
    let __th_1 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("MV exact recv parcopy error: ", nth(1, movs)))
    } else {
        xa_be_x64_emit_parcopy_movs(movs, fr, st1)
    };
    let __th_2 = xa_be_x64_emit_recv_exact_4plus(xa_be_x64_drop_first_n(gpr_xl, 4), xa_be_x64_drop_first_n(gpr_live, 4), 4, __th_1);
    xa_be_x64_emit(vec![150, 224, 0], __th_2)
}

/// Load exact-MV results 4..7 from the thread-context mv-roots area gs:[232..256] into their live destinations.
pub fn xa_be_x64_emit_recv_exact_4plus(xlocs: Val, lives: Val, idx: Val, st: Val) -> Val {
    if (xlocs.is_none() || lives.is_none()) {
        st
    } else if (!al_truthy(xa_be_x64_mv_off_ok_p(idx))) {
        panic!("{}", concat("x64 MV recv overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else if (!al_truthy(head(lives))) {
        xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st)
    } else {
        let xloc = head(xlocs);
        let gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))));
        let st1 = if al_eq(head(xloc), sym("gpr")) {
            xa_be_x64_emit(vec![70, tail(xloc), gs_off], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, gs_off], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        };
        xa_be_x64_emit_recv_exact_4plus(tail(xlocs), tail(lives), al_wrap((idx + 1)), st1)
    }
}

/// Return true when all closure-call arguments are GPR/val (eligible for the inline direct-call fast path).
pub fn xa_be_x64_args_all_gpr_p(args: Val, valtbl: Val) -> Val {
    if args.is_none() {
        true
    } else {
        let oty = xa_air_v_op_type(head(args), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            None
        } else {
            xa_be_x64_args_all_gpr_p(tail(args), valtbl)
        }
    }
}

/// Lower call.clo / h.mv.call: inline tag-4 + arity check with direct indirect call for <=6 GPR args,
/// falling back to GC-staged argv + rt_call_clo for variadic, mismatched, or multi-value calls.
pub fn xa_be_x64_emit_call_clo(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let op_clo = head(args);
    let cargs = tail(args);
    let argc = xa_list_len(cargs);
    if ((argc <= 6) && (xa_list_len(dsts) <= 1) && al_truthy(xa_be_x64_args_all_gpr_p(cargs, valtbl))) {
        let lslow_r = xa_be_x64_new_lbl(".Lccslw_", st);
        let lslow = head(lslow_r);
        let ldone_r = xa_be_x64_new_lbl(".Lccdn_", tail(lslow_r));
        let ldone = head(ldone_r);
        let st0 = tail(ldone_r);
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, 11, 7], __th_2);
            let __th_4 = xa_be_x64_emit(vec![10, 11, 4], __th_3);
            let __th_5 = xa_be_x64_emit(vec![5, "ne", lslow], __th_4);
            let __th_6 = xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5);
            let __th_7 = xa_be_x64_emit(vec![2, 11, 11, 12], __th_6);
            let __th_8 = xa_be_x64_emit(vec![10, 11, argc], __th_7);
            xa_be_x64_emit(vec![5, "ne", lslow], __th_8)
        };
        let clo_pair = if al_eq(xa_air_v_op_tag(op_clo), sym("var")) {
            vec![cons("r10", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))]
        } else {
            None
        };
        let st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1);
        let st3 = if al_eq(xa_air_v_op_tag(op_clo), sym("var")) {
            st2
        } else {
            xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2)
        };
        let st4 = {
            let __th_1 = st3;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 10, 4], __th_1);
            let __th_3 = xa_be_x64_emit(vec![59, 11], __th_2);
            xa_be_x64_emit(vec![0, ldone], __th_3)
        };
        let st5a = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, vec![cons(vec![0, lslow], nth(1, st4)), nth(0, st4), nth(2, st4)]);
        let st5b = {
            let __th_1 = st5a;
            let __th_2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, 6, argc], __th_2);
            let __th_4 = xa_be_x64_emit((if (argc == 0) { vec![4, 2, 0] } else { vec![14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)] }), __th_3);
            let __th_5 = xa_be_x64_emit(vec![9, "rt_call_clo"], __th_4);
            let __th_6 = xa_be_x64_scrub_stage_slots(argc, fr, __th_5);
            xa_be_x64_emit(vec![7, ldone], __th_6)
        };
        let st5 = vec![nth(1, st5b), nth(0, st5b), nth(2, st5b)];
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st5)
    } else {
        let st0 = (if (xa_list_len(dsts) > 1) { xa_be_x64_emit(vec![150, 224, 0], st) } else { st });
        let st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0);
        let st2 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, st1);
        let __th_1 = {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![4, 6, argc], __th_1);
            let __th_3 = xa_be_x64_emit((if (argc == 0) { vec![4, 2, 0] } else { vec![14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)] }), __th_2);
            xa_be_x64_emit(vec![9, "rt_call_clo"], __th_3)
        };
        let __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1);
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    }
}

/// Lower call.rt using either GC-staged (argc, argv) for variadic runtime entries or fixed SysV setup.
pub fn xa_be_x64_emit_call_rt(dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, valtbl: Val, data_map: Val, st: Val) -> Val {
    let rt_name = xa_air_v_callee_name(args);
    let cargs = tail(args);
    let var_p = xa_be_x64_rt_variadic_p(rt_name);
    let st0 = (if (xa_list_len(dsts) > 1) { xa_be_x64_emit(vec![150, 224, 0], st) } else { st });
    if al_truthy(var_p) {
        let argc = xa_list_len(cargs);
        let st1 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, st0);
        let __th_1 = {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![4, 7, argc], __th_1);
            let __th_3 = xa_be_x64_emit((if (argc == 0) { vec![4, 6, 0] } else { vec![14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)] }), __th_2);
            xa_be_x64_emit(vec![9, rt_name], __th_3)
        };
        let __th_2 = xa_be_x64_scrub_stage_slots(argc, fr, __th_1);
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, __th_2)
    } else {
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit(vec![9, rt_name], __th_2)
        };
        xa_be_x64_emit_recv_results(dsts, loc_map, vmap, fr, st1)
    }
}

/// Write tagged nil into RA-scheduled dead GC slots before arena exit so stale arena pointers are not evacuated.
pub fn xa_be_x64_emit_scrub_list(locs: Val, fr: Val, st: Val) -> Val {
    if locs.is_none() {
        st
    } else {
        let xloc = xa_be_x64_resolve_loc(head(locs), fr);
        xa_be_x64_emit_scrub_list(tail(locs), fr, xa_be_x64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, st))
    }
}

/// Look up the list of GC locations to scrub at a given arena-exit instruction position.
pub fn xa_be_x64_find_scrub_locs(ae_pos: Val, plan: Val) -> Val {
    if plan.is_none() {
        None
    } else if (nth(0, head(plan)) == ae_pos) {
        nth(1, head(plan))
    } else {
        xa_be_x64_find_scrub_locs(ae_pos, tail(plan))
    }
}

/// Copy evacuated multi-value results out of GC staging slots into h.arena.exit destinations.
pub fn xa_be_x64_move_stage_to_dsts(dsts: Val, idx: Val, argc: Val, fr: Val, loc_map: Val, vmap: Val, st: Val) -> Val {
    if dsts.is_none() {
        st
    } else {
        let d = head(dsts);
        let xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d), loc_map, vmap, fr);
        let st1 = if (idx < argc) {
            xa_be_x64_mov_xloc(xloc, cons(sym("mem"), xa_be_x64_stage_slot_off(fr, idx)), fr, st)
        } else {
            xa_be_x64_store_const_xloc(xloc, vec![sym("imm-nil")], None, None, st)
        };
        xa_be_x64_move_stage_to_dsts(tail(dsts), al_wrap((idx + 1)), argc, fr, loc_map, vmap, st1)
    }
}

/// Lower h.arena.exit: scrub dead arena refs and call rt_arena_exit (single) or stage + rt_arena_exit_mv (multi).
pub fn xa_be_x64_emit_arena_exit(dsts: Val, args: Val, ipos: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let nd = xa_list_len(dsts);
    let slocs = xa_be_x64_find_scrub_locs(ipos, xa_air_ra_res_scrub_plan(ra_res));
    if (nd <= 1) {
        let st1 = if pairp(args) {
            xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, None, data_map, st)
        } else {
            xa_be_x64_emit(vec![4, 7, 7], st)
        };
        let st2 = xa_be_x64_emit_scrub_list(slocs, fr, st1);
        let st3 = {
            let __th_1 = st2;
            let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![71, 224, 11], __th_2);
            xa_be_x64_emit(vec![9, "rt_arena_exit"], __th_3)
        };
        if (nd == 1) {
            xa_be_x64_store_gpr(xa_be_x64_vreg_loc(xa_air_v_dst_name(head(dsts)), loc_map, vmap, fr), 0, st3)
        } else {
            st3
        }
    } else {
        let argc = xa_list_len(args);
        let __th_1 = st;
        let __th_2 = xa_be_x64_stage_args_loop(args, 0, xa_be_x64_fr_stage_start(fr), loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit_scrub_list(slocs, fr, __th_2);
        let __th_4 = xa_be_x64_emit(vec![9, "rt_arena_exit_mv"], __th_3);
        let __th_5 = xa_be_x64_move_stage_to_dsts(dsts, 0, argc, fr, loc_map, vmap, __th_4);
        xa_be_x64_scrub_stage_slots(argc, fr, __th_5)
    }
}

/// Lower h.catch.enter: push a 32-byte catch frame (prev, rbp, rsp, handler-rip) onto the
/// thread-context catch stack (gs:[208]) with overflow trap to rt_err_catch_depth.
pub fn xa_be_x64_emit_catch_enter(args: Val, blk_lbl_map: Val, bmap: Val, st: Val) -> Val {
    let bref = head(args);
    let hbid = bmap.get(xa_air_v_op_arg1(bref));
    let hlbl = blk_lbl_map.get(hbid);
    let lz_r = xa_be_x64_new_lbl(".Lctz_", st);
    let lzer = head(lz_r);
    let lp_r = xa_be_x64_new_lbl(".Lctp_", tail(lz_r));
    let lpush = head(lp_r);
    let le_r = xa_be_x64_new_lbl(".Lcte_", tail(lp_r));
    let lerr = head(le_r);
    let __th_1 = tail(le_r);
    let __th_2 = xa_be_x64_emit(vec![70, 1, 208], __th_1);
    let __th_3 = xa_be_x64_emit(vec![10, 1, 0], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "e", lzer], __th_3);
    let __th_5 = xa_be_x64_emit(vec![14, 2, 1, 32], __th_4);
    let __th_6 = xa_be_x64_emit(vec![70, 0, 0], __th_5);
    let __th_7 = xa_be_x64_emit(vec![11, 0, 63392], __th_6);
    let __th_8 = xa_be_x64_emit(vec![22, 2, 0], __th_7);
    let __th_9 = xa_be_x64_emit(vec![5, "ae", lerr], __th_8);
    let __th_10 = xa_be_x64_emit_cold(vec![0, lerr], __th_9);
    let __th_11 = xa_be_x64_emit_cold(vec![9, "rt_err_catch_depth"], __th_10);
    let __th_12 = xa_be_x64_emit_cold(vec![75], __th_11);
    let __th_13 = xa_be_x64_emit(vec![7, lpush], __th_12);
    let __th_14 = xa_be_x64_emit(vec![0, lzer], __th_13);
    let __th_15 = xa_be_x64_emit(vec![70, 2, 0], __th_14);
    let __th_16 = xa_be_x64_emit(vec![11, 2, 8704], __th_15);
    let __th_17 = xa_be_x64_emit(vec![0, lpush], __th_16);
    let __th_18 = xa_be_x64_emit(vec![3, 2, 0, 1], __th_17);
    let __th_19 = xa_be_x64_emit(vec![3, 2, 8, 5], __th_18);
    let __th_20 = xa_be_x64_emit(vec![3, 2, 16, 4], __th_19);
    let __th_21 = xa_be_x64_emit(vec![15, 0, hlbl], __th_20);
    let __th_22 = xa_be_x64_emit(vec![3, 2, 24, 0], __th_21);
    xa_be_x64_emit(vec![71, 208, 2], __th_22)
}

/// Lower l.clz via `bsr` + `xor 63` with an explicit zero branch returning 64 (baseline x86-64, no LZCNT required).
pub fn xa_be_x64_emit_clz_clean(dst_xloc: Val, op_a: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let r_d = (if (dg >= 0) { dg } else { 11 });
    let lzero_r = xa_be_x64_new_lbl(".Lclz0_", st);
    let lzero = head(lzero_r);
    let ldn_r = xa_be_x64_new_lbl(".Lclzd_", tail(lzero_r));
    let ldn = head(ldn_r);
    let __th_1 = tail(ldn_r);
    let __th_2 = xa_be_x64_load_op_gpr(op_a, 11, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "e", lzero], __th_3);
    let __th_5 = xa_be_x64_emit(vec![139, r_d, 11], __th_4);
    let __th_6 = xa_be_x64_emit(vec![33, r_d, 63], __th_5);
    let __th_7 = xa_be_x64_emit(vec![7, ldn], __th_6);
    let __th_8 = xa_be_x64_emit(vec![0, lzero], __th_7);
    let __th_9 = xa_be_x64_emit(vec![4, r_d, 64], __th_8);
    let __th_10 = xa_be_x64_emit(vec![0, ldn], __th_9);
    xa_be_x64_store_gpr(dst_xloc, r_d, __th_10)
}

/// Load an operand into an XMM register, narrowing f64 immediates to f32 via cvtsd2ss when ety is "f32".
pub fn xa_be_x64_load_op_xmm_typed(op: Val, ety: Val, xreg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let st1 = xa_be_x64_load_op_xmm(op, xreg, loc_map, vmap, fr, data_map, st);
    if ((ety == "f32") && (!(al_eq(xa_air_v_op_tag(op), sym("var"))))) {
        xa_be_x64_emit(vec![117, xreg, xreg], st1)
    } else {
        st1
    }
}

/// Float/SIMD binary op helper on XMM (dst = a op b; `f32-cvt-p` promotes f32->f64->op->f32; `simd16-p` uses 128b save/restore)
pub fn xa_be_x64_emit_xmm_binop_ex(xx_op: Val, dst_xloc: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val, ety: Val, f32_cvt_p: Val, simd16_p: Val) -> Val {
    let dx = xa_be_x64_op_xmm_id(dst_xloc);
    let b_var_p = al_eq(xa_air_v_op_tag(op_b), sym("var"));
    let b_xloc = if al_truthy(b_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
    } else {
        None
    };
    let a_xloc = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
    } else {
        None
    };
    let bx = (if al_truthy(b_var_p) { xa_be_x64_op_xmm_id(b_xloc) } else { -1 });
    let ax = (if a_xloc.is_none() { -1 } else { xa_be_x64_op_xmm_id(a_xloc) });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let ld_op = (if (al_truthy(simd16_p) || al_truthy(xa_be_x64_fr_has_simd(fr))) { 97 } else { 95 });
    let st_op = (if (al_truthy(simd16_p) || al_truthy(xa_be_x64_fr_has_simd(fr))) { 98 } else { 96 });
    let imm_b_f32 = ((ety == "f32") && (!al_truthy(b_var_p)));
    let r_d = if (dx >= 0) {
        dx
    } else {
        xa_be_x64_pick_xmm_temp((if (bx >= 0) { vec![bx] } else { None }))
    };
    let st0 = (if (dx < 0) { xa_be_x64_emit(vec![st_op, 5, tmp0, r_d], st) } else { st });
    if (al_truthy(f32_cvt_p) ||
        al_truthy(imm_b_f32) ||
        ((bx >= 0) && (bx == r_d) && (!(a_xloc == b_xloc)))) {
        let t1 = xa_be_x64_pick_xmm_temp(vec![r_d, (if (ax >= 0) { ax } else { -1 }), (if (bx >= 0) { bx } else { -1 })]);
        let s1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_x64_emit(vec![st_op, 5, tmp1, t1], __th_1);
            let __th_3 = xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2);
            xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, __th_3)
        };
        let s2 = if al_truthy(f32_cvt_p) {
            {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![116, r_d, r_d], __th_1);
                let __th_3 = xa_be_x64_emit(vec![116, t1, t1], __th_2);
                let __th_4 = xa_be_x64_emit(vec![xx_op, r_d, t1], __th_3);
                xa_be_x64_emit(vec![117, r_d, r_d], __th_4)
            }
        } else {
            xa_be_x64_emit(vec![xx_op, r_d, t1], s1)
        };
        let s3 = {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![ld_op, t1, 5, tmp1], __th_1);
            xa_be_x64_store_xmm(dst_xloc, r_d, fr, __th_2)
        };
        if (dx < 0) {
            xa_be_x64_emit(vec![ld_op, r_d, 5, tmp0], s3)
        } else {
            s3
        }
    } else {
        let st1 = xa_be_x64_load_op_xmm_typed(op_a, ety, r_d, loc_map, vmap, fr, data_map, st0);
        let st2 = if (bx >= 0) {
            xa_be_x64_emit(vec![xx_op, r_d, bx], st1)
        } else {
            {
                let t1 = xa_be_x64_pick_xmm_temp(vec![r_d]);
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![st_op, 5, tmp1, t1], __th_1);
                let __th_3 = xa_be_x64_load_op_xmm_typed(op_b, ety, t1, loc_map, vmap, fr, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![xx_op, r_d, t1], __th_3);
                xa_be_x64_emit(vec![ld_op, t1, 5, tmp1], __th_4)
            }
        };
        let st3 = xa_be_x64_store_xmm(dst_xloc, r_d, fr, st2);
        if (dx < 0) {
            xa_be_x64_emit(vec![ld_op, r_d, 5, tmp0], st3)
        } else {
            st3
        }
    }
}

/// Emit `ucomisd` (promoting f32 operands via cvtss2sd and swapping operands for lt/le/ugt/uge)
/// without clobbering live XMM vregs, returning the normalized predicate.
pub fn xa_be_x64_emit_fcmp_flags(args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_pred = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")));
    let pred0 = (if al_truthy(has_pred) { string_downcase(xa_air_v_op_arg1(head(args))) } else { "eq" });
    let pred = (if (pred0 == "==") { "eq" } else { (if (pred0 == "!=") { "une" } else { (if (pred0 == "<") { "olt" } else { (if (pred0 == "<=") { "ole" } else { (if (pred0 == ">") { "ogt" } else { (if (pred0 == ">=") { "oge" } else { pred0 }) }) }) }) }) });
    let rem = (if al_truthy(has_pred) { tail(args) } else { args });
    let op_a = nth(0, rem);
    let op_b = nth(1, rem);
    let f32_p = al_or(
        xa_air_v_type_is_p(xa_air_v_op_type(op_a, valtbl), "f32"),
        || xa_air_v_type_is_p(xa_air_v_op_type(op_b, valtbl), "f32")
    );
    let swap_p = (
        (pred == "olt") ||
        (
            (pred == "lt") ||
            ((pred == "ole") || ((pred == "le") || ((pred == "ugt") || (pred == "uge"))))
        )
    );
    let lhs = (if al_truthy(swap_p) { op_b } else { op_a });
    let rhs = (if al_truthy(swap_p) { op_a } else { op_b });
    let lx = if al_eq(xa_air_v_op_tag(lhs), sym("var")) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(lhs), loc_map, vmap, fr))
    } else {
        -1
    };
    let rx = if al_eq(xa_air_v_op_tag(rhs), sym("var")) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(rhs), loc_map, vmap, fr))
    } else {
        -1
    };
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let need_tl = (if al_truthy(f32_p) { f32_p } else { (lx < 0) });
    let need_tr = (if al_truthy(f32_p) { f32_p } else { (rx < 0) });
    let tl = if (!al_truthy(need_tl)) {
        lx
    } else {
        xa_be_x64_pick_xmm_temp((if (rx >= 0) { vec![rx] } else { None }))
    };
    let tr = if (!al_truthy(need_tr)) {
        rx
    } else {
        xa_be_x64_pick_xmm_temp(vec![tl, (if (lx >= 0) { lx } else { -1 })])
    };
    let s0 = if al_truthy(need_tl) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tl), __th_1);
            xa_be_x64_load_op_xmm_typed(lhs, (if al_truthy(f32_p) { "f32" } else { "f64" }), tl, loc_map, vmap, fr, data_map, __th_2)
        }
    } else {
        st
    };
    let s0b = (if al_truthy(f32_p) { xa_be_x64_emit(vec![116, tl, tl], s0) } else { s0 });
    let s1 = if al_truthy(need_tr) {
        {
            let __th_1 = s0b;
            let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, tr), __th_1);
            xa_be_x64_load_op_xmm_typed(rhs, (if al_truthy(f32_p) { "f32" } else { "f64" }), tr, loc_map, vmap, fr, data_map, __th_2)
        }
    } else {
        s0b
    };
    let s1b = (if al_truthy(f32_p) { xa_be_x64_emit(vec![116, tr, tr], s1) } else { s1 });
    let s2 = xa_be_x64_emit(vec![91, tl, tr], s1b);
    let s3 = if al_truthy(need_tr) {
        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tr, 5, tmp1), s2)
    } else {
        s2
    };
    let s4 = if al_truthy(need_tl) {
        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tl, 5, tmp0), s3)
    } else {
        s3
    };
    cons(pred, s4)
}

/// Materialize an IEEE-754 floating-point comparison (ordered/unordered NaN semantics) to 0/1 in a GPR.
pub fn xa_be_x64_emit_fcmp(dst_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let res = xa_be_x64_emit_fcmp_flags(args, valtbl, loc_map, vmap, fr, data_map, st);
    let pred = head(res);
    let s4 = tail(res);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let dg = xa_be_x64_op_gpr_id(dst_xloc);
    let t0 = (if (dg < 0) { xa_be_x64_pick_gpr_temp(None) } else { -1 });
    let rd2 = (if (dg >= 0) { dg } else { t0 });
    let s5 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp0, rd2], s4) } else { s4 });
    let s6 = (if ((pred == "oeq") || (pred == "eq")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "e", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 0], __th_3);
        xa_be_x64_emit(vec![76, "b", rd2, 11], __th_4)
    } } else { (if (pred == "ueq") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "e", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if (pred == "one") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "ne", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if ((pred == "une") || (pred == "ne")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "ne", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 1], __th_3);
        xa_be_x64_emit(vec![76, "b", rd2, 11], __th_4)
    } } else { (if ((pred == "ult") || (pred == "ugt")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "b", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if ((pred == "ule") || (pred == "uge")) { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "be", rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } } else { (if (pred == "ord") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "ae", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 1], __th_3);
        xa_be_x64_emit(vec![76, "ne", rd2, 11], __th_4)
    } } else { (if (pred == "uno") { {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, "b", rd2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![141, rd2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![4, 11, 0], __th_3);
        xa_be_x64_emit(vec![76, "ne", rd2, 11], __th_4)
    } } else { {
        let cc = if ((pred == "ole") || (pred == "le") || (pred == "oge") || (pred == "ge")) {
            "ae"
        } else {
            "a"
        };
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![140, cc, rd2], __th_1);
        xa_be_x64_emit(vec![141, rd2], __th_2)
    } }) }) }) }) }) }) }) });
    if (dg >= 0) {
        s6
    } else {
        let __th_1 = s6;
        let __th_2 = xa_be_x64_store_gpr(dst_xloc, rd2, __th_1);
        xa_be_x64_emit(vec![2, rd2, 5, tmp0], __th_2)
    }
}

/// Emit a runtime CPUID feature-bit probe (preserving rbx, checking max leaf and optional
/// OSXSAVE/XGETBV YMM state) returning 0/1.
pub fn xa_be_x64_emit_cpuid_bit(leaf: Val, subleaf: Val, reg_id: Val, mask: Val, need_xgetbv: Val, d0_xloc: Val, fr: Val, st: Val) -> Val {
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let lfail_r = xa_be_x64_new_lbl(".Lcpf_", st);
    let lfail = head(lfail_r);
    let ldone_r = xa_be_x64_new_lbl(".Lcpd_", tail(lfail_r));
    let ldone = head(ldone_r);
    let is_ext = (leaf >= 2147483648);
    let st1 = {
        let __th_1 = tail(ldone_r);
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, 3], __th_1);
        let __th_3 = xa_be_x64_emit(vec![4, 0, (if al_truthy(is_ext) { 2147483648 } else { 0 })], __th_2);
        let __th_4 = xa_be_x64_emit(vec![103], __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, 11, leaf], __th_4);
        let __th_6 = xa_be_x64_emit(vec![22, 0, 11], __th_5);
        xa_be_x64_emit(vec![5, "b", lfail], __th_6)
    };
    let st2 = if al_truthy(need_xgetbv) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![4, 0, 1], __th_1);
            let __th_3 = xa_be_x64_emit(vec![103], __th_2);
            let __th_4 = xa_be_x64_emit(vec![31, 1, 402653184], __th_3);
            let __th_5 = xa_be_x64_emit(vec![10, 1, 402653184], __th_4);
            let __th_6 = xa_be_x64_emit(vec![5, "ne", lfail], __th_5);
            let __th_7 = xa_be_x64_emit(vec![27, 1, 1], __th_6);
            let __th_8 = xa_be_x64_emit(vec![104], __th_7);
            let __th_9 = xa_be_x64_emit(vec![31, 0, 6], __th_8);
            let __th_10 = xa_be_x64_emit(vec![10, 0, 6], __th_9);
            xa_be_x64_emit(vec![5, "ne", lfail], __th_10)
        }
    } else {
        st1
    };
    let st3 = {
        let __th_1 = st2;
        let __th_2 = xa_be_x64_emit(vec![4, 0, leaf], __th_1);
        let __th_3 = xa_be_x64_emit(vec![4, 1, subleaf], __th_2);
        let __th_4 = xa_be_x64_emit(vec![103], __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, 11, mask], __th_4);
        let __th_6 = xa_be_x64_emit(vec![28, reg_id, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![5, "e", lfail], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 11, 1], __th_7);
        let __th_9 = xa_be_x64_emit(vec![7, ldone], __th_8);
        let __th_10 = xa_be_x64_emit(vec![0, lfail], __th_9);
        let __th_11 = xa_be_x64_emit(vec![4, 11, 0], __th_10);
        let __th_12 = xa_be_x64_emit(vec![0, ldone], __th_11);
        xa_be_x64_emit(vec![2, 3, 5, tmp0], __th_12)
    };
    xa_be_x64_store_gpr(d0_xloc, 11, st3)
}

/// Lower l.cpu.has for named x86-64 ISA features (sse2, sse4.2, popcnt, fma, avx2, bmi1/tzcnt, bmi2, lzcnt).
pub fn xa_be_x64_emit_cpu_has(d0_xloc: Val, args: Val, fr: Val, st: Val) -> Val {
    let a0 = (if pairp(args) { head(args) } else { None });
    let raw = if ((!a0.is_none()) && stringp(xa_air_v_op_arg1(a0))) {
        string_downcase(xa_air_v_op_arg1(a0))
    } else {
        ""
    };
    let dg = xa_be_x64_op_gpr_id(d0_xloc);
    if (raw == "sse2") {
        xa_be_x64_emit_cpuid_bit(1, 0, 2, 67108864, None, d0_xloc, fr, st)
    } else if (raw == "sse4.2") {
        xa_be_x64_emit_cpuid_bit(1, 0, 1, 1048576, None, d0_xloc, fr, st)
    } else if (raw == "popcnt") {
        xa_be_x64_emit_cpuid_bit(1, 0, 1, 8388608, None, d0_xloc, fr, st)
    } else if (raw == "fma") {
        xa_be_x64_emit_cpuid_bit(1, 0, 1, 4096, true, d0_xloc, fr, st)
    } else if (raw == "avx2") {
        xa_be_x64_emit_cpuid_bit(7, 0, 3, 32, true, d0_xloc, fr, st)
    } else if ((raw == "bmi1") || (raw == "tzcnt")) {
        xa_be_x64_emit_cpuid_bit(7, 0, 3, 8, None, d0_xloc, fr, st)
    } else if (raw == "bmi2") {
        xa_be_x64_emit_cpuid_bit(7, 0, 3, 256, None, d0_xloc, fr, st)
    } else if (raw == "lzcnt") {
        xa_be_x64_emit_cpuid_bit(2147483649, 0, 1, 32, None, d0_xloc, fr, st)
    } else {
        xa_be_x64_store_const_xloc(d0_xloc, vec![sym("imm-i"), 0], None, None, st)
    }
}

/// Lower l.tc.load from a named thread-context `gs:` slot (direct displacement or indexed off `gs:[0]`).
pub fn xa_be_x64_emit_tc_load(dst_xloc: Val, args: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let sname = xa_air_v_tc_slot_name(head(rem));
    let sinfo = xa_air_tc_slot_info(sname);
    let off = nth(0, sinfo);
    let has_idx = (xa_list_len(rem) >= 2);
    let op_idx = (if al_truthy(has_idx) { nth(1, rem) } else { None });
    let idx_imm = if al_truthy(has_idx) {
        if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) {
            xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx))))
        } else {
            None
        }
    } else {
        None
    };
    let eff_off = (if al_truthy(idx_imm) { (off + (8 * xa_air_v_op_arg1(op_idx))) } else { off });
    if ((!al_truthy(has_idx)) || al_truthy(idx_imm)) {
        if al_truthy(xa_air_v_float_type_p(d0_ty)) {
            let dx = xa_be_x64_op_xmm_id(dst_xloc);
            if (dx >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, eff_off], __th_1);
                xa_be_x64_emit(vec![79, dx, 11], __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, eff_off], __th_1);
                xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
            }
        } else {
            let dg = xa_be_x64_op_gpr_id(dst_xloc);
            if (dg >= 0) {
                xa_be_x64_emit(vec![70, dg, eff_off], st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![70, 11, eff_off], __th_1);
                xa_be_x64_store_gpr(dst_xloc, 11, __th_2)
            }
        }
    } else {
        let dg = xa_be_x64_op_gpr_id(dst_xloc);
        let areg = xa_be_x64_pick_gpr_temp((if (dg >= 0) { vec![dg] } else { None }));
        let t0 = xa_be_x64_pick_gpr_temp((if (dg >= 0) { vec![dg, areg] } else { vec![areg] }));
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let tmp1 = xa_be_x64_fr_tmp1(fr);
        let mty = (if al_truthy(xa_air_v_float_type_p(d0_ty)) { "f64" } else { "i64" });
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
        let __th_3 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, areg, 3], __th_4);
        let __th_6 = xa_be_x64_emit(vec![70, t0, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![23, areg, t0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_7);
        let __th_9 = xa_be_x64_load_from_mem(dst_xloc, mty, areg, off, fr, __th_8);
        xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_9)
    }
}

pub fn xa_be_x64_emit_tc_store_direct(off: Val, op_v: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let v_var_p = al_eq(xa_air_v_op_tag(op_v), sym("var"));
    let vxloc = if al_truthy(v_var_p) {
        xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr)
    } else {
        None
    };
    let vg = (if al_truthy(v_var_p) { xa_be_x64_op_gpr_id(vxloc) } else { -1 });
    let vx = (if al_truthy(v_var_p) { xa_be_x64_op_xmm_id(vxloc) } else { -1 });
    if (vg >= 0) {
        xa_be_x64_emit(vec![71, off, vg], st)
    } else if (vx >= 0) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![80, 11, vx], __th_1);
        xa_be_x64_emit(vec![71, off, 11], __th_2)
    } else {
        let imm32 = xa_be_x64_const_i32_if_ok(op_v, None, data_map);
        if (!imm32.is_none()) {
            xa_be_x64_emit(vec![150, off, imm32], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_v, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![71, off, 11], __th_2)
        }
    }
}

/// Lower l.tc.store into a named thread-context `gs:` slot (2-arg direct or 3-arg indexed).
pub fn xa_be_x64_emit_tc_store(args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    let sname = xa_air_v_tc_slot_name(head(rem));
    let sinfo = xa_air_tc_slot_info(sname);
    let off = nth(0, sinfo);
    let nrem = xa_list_len(rem);
    if (nrem == 2) {
        xa_be_x64_emit_tc_store_direct(off, nth(1, rem), loc_map, vmap, fr, data_map, st)
    } else {
        let op_idx = nth(1, rem);
        let op_v = nth(2, rem);
        let idx_imm = if al_eq(xa_air_v_op_tag(op_idx), sym("imm-i")) {
            xa_be_x64_i32_fits((off + (8 * xa_air_v_op_arg1(op_idx))))
        } else {
            None
        };
        let vg = if al_eq(xa_air_v_op_tag(op_v), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_v), loc_map, vmap, fr))
        } else {
            -1
        };
        let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)).to_string() } else { "i64" });
        if al_truthy(idx_imm) {
            xa_be_x64_emit_tc_store_direct((off + (8 * xa_air_v_op_arg1(op_idx))), op_v, loc_map, vmap, fr, data_map, st)
        } else {
            let areg = xa_be_x64_pick_gpr_temp((if (vg >= 0) { vec![vg] } else { None }));
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, areg], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_idx, areg, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![34, areg, 3], __th_3);
            let __th_5 = xa_be_x64_emit(vec![70, 11, 0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![23, areg, 11], __th_5);
            let __th_7 = xa_be_x64_store_to_mem(mty, areg, off, op_v, None, loc_map, vmap, fr, data_map, __th_6);
            xa_be_x64_emit(vec![2, areg, 5, tmp0], __th_7)
        }
    }
}

/// Return the lane bitmask (0xff, 0xffff, or 0xffffffff) for sub-64-bit atomic emulation.
pub fn xa_be_x64_sub64_mask(mty: Val) -> Val {
    if ((mty == "b1") || (mty == "i8")) {
        255
    } else if (mty == "i16") {
        65535
    } else {
        4294967295
    }
}

/// Atomic CAS retry loop for <64b widths (i8, i16, i32, f32) mapped onto aligned 64-bit qword
pub fn xa_be_x64_emit_sub64_atomic(kind: Val, mty: Val, dsts: Val, args: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_base = nth(0, args);
    let op_off = nth(1, args);
    let is_cas = (kind == "cas");
    let is_xadd = (kind == "xadd");
    let is_store = (kind == "store");
    let op_old = (if al_truthy(is_cas) { nth(2, args) } else { None });
    let op_val = (if al_truthy(is_cas) { nth(3, args) } else { nth(2, args) });
    let mask = xa_be_x64_sub64_mask(mty);
    let d0_xloc = if pairp(dsts) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(0, dsts)), loc_map, vmap, fr)
    } else {
        None
    };
    let d1_xloc = if (al_truthy(is_cas) && (xa_list_len(dsts) >= 2)) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr)
    } else {
        None
    };
    let d0g = (if d0_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(d0_xloc) });
    let d1g = (if d1_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(d1_xloc) });
    let save_rax = ((!(d0g == 0)) && (!(d1g == 0)));
    let t0 = xa_be_x64_pick_gpr_temp(vec![0, 1]);
    let t1 = xa_be_x64_pick_gpr_temp(vec![0, 1, t0]);
    let t2 = xa_be_x64_pick_gpr_temp(vec![0, 1, t0, t1]);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp2 = xa_be_x64_fr_tmp2(fr);
    let tmp3 = xa_be_x64_fr_tmp3(fr);
    let lloop_r = xa_be_x64_new_lbl(".Ls64lp_", st);
    let lloop = head(lloop_r);
    let lfail_r = xa_be_x64_new_lbl(".Ls64fl_", tail(lloop_r));
    let lfail = head(lfail_r);
    let ldone_r = xa_be_x64_new_lbl(".Ls64dn_", tail(lfail_r));
    let ldone = head(ldone_r);
    let s0 = {
        let __th_1 = tail(ldone_r);
        let __th_2 = xa_be_x64_emit(vec![18, 1], __th_1);
        let __th_3 = xa_be_x64_emit(vec![18, t0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![18, t1], __th_3);
        xa_be_x64_emit(vec![18, t2], __th_4)
    };
    let s0b = (if al_truthy(save_rax) { xa_be_x64_emit(vec![18, 0], s0) } else { s0 });
    let s1 = {
        let __th_1 = s0b;
        let __th_2 = xa_be_x64_load_op_gpr(op_val, 11, loc_map, vmap, fr, None, data_map, __th_1);
        xa_be_x64_emit(vec![3, 5, tmp1, 11], __th_2)
    };
    let s1b = if al_truthy(is_cas) {
        {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_load_op_gpr(op_old, 11, loc_map, vmap, fr, None, data_map, __th_1);
            xa_be_x64_emit(vec![3, 5, tmp3, 11], __th_2)
        }
    } else {
        s1
    };
    let s2 = {
        let __th_1 = s1b;
        let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![1, 1, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![31, 1, 7], __th_3);
        let __th_5 = xa_be_x64_emit(vec![34, 1, 3], __th_4);
        let __th_6 = xa_be_x64_emit(vec![1, t0, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![31, t0, -8], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 11, mask], __th_7);
        let __th_9 = xa_be_x64_emit(vec![57, 11], __th_8);
        let __th_10 = xa_be_x64_emit(vec![62, 11], __th_9);
        let __th_11 = xa_be_x64_emit(vec![3, 5, tmp0, 11], __th_10);
        xa_be_x64_emit(vec![2, t1, 5, tmp1], __th_11)
    };
    let s2b = (if (mty == "b1") { {
        let __th_1 = s2;
        let __th_2 = xa_be_x64_emit(vec![28, t1, t1], __th_1);
        let __th_3 = xa_be_x64_emit(vec![140, "ne", t1], __th_2);
        xa_be_x64_emit(vec![141, t1], __th_3)
    } } else { (if (mty == "i8") { xa_be_x64_emit(vec![31, t1, 255], s2) } else { (if (mty == "i16") { xa_be_x64_emit(vec![31, t1, 65535], s2) } else { xa_be_x64_emit(vec![56, t1, t1], s2) }) }) });
    let s3 = if al_truthy(is_cas) {
        {
            let st_o = xa_be_x64_emit(vec![2, t2, 5, tmp3], s2b);
            if (mty == "b1") {
                let __th_1 = st_o;
                let __th_2 = xa_be_x64_emit(vec![28, t2, t2], __th_1);
                let __th_3 = xa_be_x64_emit(vec![140, "ne", t2], __th_2);
                xa_be_x64_emit(vec![141, t2], __th_3)
            } else if (mty == "i8") {
                xa_be_x64_emit(vec![31, t2, 255], st_o)
            } else if (mty == "i16") {
                xa_be_x64_emit(vec![31, t2, 65535], st_o)
            } else {
                xa_be_x64_emit(vec![56, t2, t2], st_o)
            }
        }
    } else {
        s2b
    };
    let s4 = {
        let __th_1 = s3;
        let __th_2 = xa_be_x64_emit(vec![2, 0, t0, 0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![0, lloop], __th_2);
        let __th_4 = xa_be_x64_emit(vec![3, 5, tmp1, 0], __th_3);
        xa_be_x64_emit(vec![58, 0], __th_4)
    };
    let s4b = (if (mty == "b1") { {
        let __th_1 = s4;
        let __th_2 = xa_be_x64_emit(vec![31, 0, 255], __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 0, 0], __th_2);
        let __th_4 = xa_be_x64_emit(vec![140, "ne", 0], __th_3);
        xa_be_x64_emit(vec![141, 0], __th_4)
    } } else { (if (mty == "i8") { xa_be_x64_emit(vec![31, 0, 255], s4) } else { (if (mty == "i16") { xa_be_x64_emit(vec![31, 0, 65535], s4) } else { xa_be_x64_emit(vec![56, 0, 0], s4) }) }) });
    let s4c = xa_be_x64_emit(vec![3, 5, tmp2, 0], s4b);
    let s5 = (if al_truthy(is_cas) { {
        let __th_1 = s4c;
        let __th_2 = xa_be_x64_emit(vec![22, 0, t2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "ne", lfail], __th_2);
        xa_be_x64_emit(vec![1, 0, t1], __th_3)
    } } else { (if al_truthy(is_xadd) { {
        let __th_1 = s4c;
        xa_be_x64_emit(vec![23, 0, t1], __th_1)
    } } else { {
        let __th_1 = s4c;
        xa_be_x64_emit(vec![1, 0, t1], __th_1)
    } }) });
    let s5b = (if (mty == "b1") { xa_be_x64_emit(vec![31, 0, 1], s5) } else { (if (mty == "i8") { xa_be_x64_emit(vec![31, 0, 255], s5) } else { (if (mty == "i16") { xa_be_x64_emit(vec![31, 0, 65535], s5) } else { xa_be_x64_emit(vec![56, 0, 0], s5) }) }) });
    let s6 = {
        let __th_1 = s5b;
        let __th_2 = xa_be_x64_emit(vec![57, 0], __th_1);
        let __th_3 = xa_be_x64_emit(vec![2, 11, 5, tmp1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![18, 0], __th_3);
        let __th_5 = xa_be_x64_emit(vec![2, 0, 5, tmp0], __th_4);
        let __th_6 = xa_be_x64_emit(vec![26, 11, 0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![19, 0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![25, 11, 0], __th_7);
        let __th_9 = xa_be_x64_emit(vec![2, 0, 5, tmp1], __th_8);
        let __th_10 = xa_be_x64_emit(vec![74, t0, 0, 11], __th_9);
        let __th_11 = xa_be_x64_emit(vec![5, "ne", lloop], __th_10);
        let __th_12 = xa_be_x64_emit(vec![4, 11, 1], __th_11);
        let __th_13 = xa_be_x64_emit(vec![3, 5, tmp3, 11], __th_12);
        let __th_14 = xa_be_x64_emit(vec![7, ldone], __th_13);
        let __th_15 = xa_be_x64_emit(vec![0, lfail], __th_14);
        let __th_16 = xa_be_x64_emit(vec![4, 11, 0], __th_15);
        let __th_17 = xa_be_x64_emit(vec![3, 5, tmp3, 11], __th_16);
        xa_be_x64_emit(vec![0, ldone], __th_17)
    };
    let s9 = (if al_truthy(save_rax) { xa_be_x64_emit(vec![19, 0], s6) } else { s6 });
    let s10 = {
        let __th_1 = s9;
        let __th_2 = xa_be_x64_emit(vec![19, t2], __th_1);
        let __th_3 = xa_be_x64_emit(vec![19, t1], __th_2);
        let __th_4 = xa_be_x64_emit(vec![19, t0], __th_3);
        xa_be_x64_emit(vec![19, 1], __th_4)
    };
    let s11 = if d0_xloc.is_none() {
        s10
    } else {
        {
            let __th_1 = s10;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp2], __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(11, mty, true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
        }
    };
    if (!d1_xloc.is_none()) {
        let __th_1 = s11;
        let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp3], __th_1);
        xa_be_x64_store_gpr(d1_xloc, 11, __th_2)
    } else {
        s11
    }
}

/// SIMD type helper: (list ety lanes eb tot-bytes)
pub fn xa_be_x64_vec_info(vty: Val) -> Val {
    if (pairp(vty) && al_eq(head(vty), sym("vec"))) {
        let ety = (nth(1, vty)).to_string();
        let lanes = nth(2, vty);
        let eb = xa_air_scalar_type_bytes(ety);
        vec![ety, lanes, eb, al_wrap((lanes * eb))]
    } else {
        vec!["f64", 2, 8, 16]
    }
}

/// Lower 128-bit (or sub-128-bit 4B/8B) vector memory loads into an XMM register or SIMD spill slot.
pub fn xa_be_x64_emit_v_load(d0_xloc: Val, d0_ty: Val, rem: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let tb = nth(3, vi);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
    let areg = xa_be_x64_pick_gpr_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let s0 = (if (dx < 0) { xa_be_x64_emit(vec![98, 5, tmp0, tx], st) } else { st });
    let s1 = {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, areg], __th_1);
        let __th_3 = xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_emit((if (tb <= 4) { vec![114, tx, areg, 0] } else { (if (tb <= 8) { vec![95, tx, areg, 0] } else { vec![97, tx, areg, 0] }) }), __th_3);
        let __th_5 = xa_be_x64_emit(vec![2, areg, 5, tmp1], __th_4);
        xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_5)
    };
    if (dx < 0) {
        xa_be_x64_emit(vec![97, tx, 5, tmp0], s1)
    } else {
        s1
    }
}

/// Lower 128-bit (or sub-128-bit 4B/8B) vector memory stores from an XMM operand.
pub fn xa_be_x64_emit_v_store(vty: Val, rem: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(vty);
    let tb = nth(3, vi);
    let tx = xa_be_x64_pick_xmm_temp(None);
    let areg = xa_be_x64_pick_gpr_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let __th_1 = st;
    let __th_2 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_1);
    let __th_3 = xa_be_x64_emit(vec![3, 5, tmp1, areg], __th_2);
    let __th_4 = xa_be_x64_emit_addr_add(areg, nth(0, rem), nth(1, rem), loc_map, vmap, fr, data_map, __th_3);
    let __th_5 = xa_be_x64_load_op_xmm(nth(2, rem), tx, loc_map, vmap, fr, data_map, __th_4);
    let __th_6 = xa_be_x64_emit((if (tb <= 4) { vec![115, areg, 0, tx] } else { (if (tb <= 8) { vec![96, areg, 0, tx] } else { vec![98, areg, 0, tx] }) }), __th_5);
    let __th_7 = xa_be_x64_emit(vec![2, areg, 5, tmp1], __th_6);
    xa_be_x64_emit(vec![97, tx, 5, tmp0], __th_7)
}

/// Lower v.broadcast by replicating a scalar across all 128-bit XMM lanes (movddup, shifts+punpcklqdq, or byte-splat multiply).
pub fn xa_be_x64_emit_v_broadcast(d0_xloc: Val, d0_ty: Val, src_op: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let ety = nth(0, vi);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let s0 = (if (dx < 0) { xa_be_x64_emit(vec![98, 5, tmp0, tx], st) } else { st });
    let s1 = (if (ety == "f64") { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(vec![101, tx, tx], __th_2)
    } } else { (if (ety == "f32") { {
        let t0 = xa_be_x64_pick_gpr_temp(None);
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![80, 11, tx], __th_3);
        let __th_5 = xa_be_x64_emit(vec![56, 11, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![1, t0, 11], __th_5);
        let __th_7 = xa_be_x64_emit(vec![34, t0, 32], __th_6);
        let __th_8 = xa_be_x64_emit(vec![25, 11, t0], __th_7);
        let __th_9 = xa_be_x64_emit(vec![79, tx, 11], __th_8);
        let __th_10 = xa_be_x64_emit(vec![85, tx, tx], __th_9);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_10)
    } } else { (if (ety == "i64") { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![79, tx, 11], __th_2);
        xa_be_x64_emit(vec![85, tx, tx], __th_3)
    } } else { (if (ety == "i32") { {
        let t0 = xa_be_x64_pick_gpr_temp(None);
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![56, 11, 11], __th_3);
        let __th_5 = xa_be_x64_emit(vec![1, t0, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![34, t0, 32], __th_5);
        let __th_7 = xa_be_x64_emit(vec![25, 11, t0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![79, tx, 11], __th_7);
        let __th_9 = xa_be_x64_emit(vec![85, tx, tx], __th_8);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_9)
    } } else { {
        let t0 = xa_be_x64_pick_gpr_temp(None);
        let mask = (if (ety == "i16") { 65535 } else { 255 });
        let mul_k = (if (ety == "i16") { 281479271743489 } else { 72340172838076673 });
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp1, t0], __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(src_op, 11, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![31, 11, mask], __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, t0, mul_k], __th_4);
        let __th_6 = xa_be_x64_emit(vec![37, 11, t0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![79, tx, 11], __th_6);
        let __th_8 = xa_be_x64_emit(vec![85, tx, tx], __th_7);
        xa_be_x64_emit(vec![2, t0, 5, tmp1], __th_8)
    } }) }) }) });
    let s2 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s1);
    if (dx < 0) {
        xa_be_x64_emit(vec![97, tx, 5, tmp0], s2)
    } else {
        s2
    }
}

/// Emit scalar emulation for one SIMD lane (f32 or integer i8/i16/i32/i64) operating in tmp0/tmp1/tmp2.
pub fn xa_be_x64_simd_lane_step(opstr: Val, ety: Val, off: Val, tmp0: Val, tmp1: Val, tmp2: Val, tx: Val, t2: Val, st: Val) -> Val {
    let d_a = al_wrap((tmp0 + off));
    let d_b = al_wrap((tmp1 + off));
    let d_c = al_wrap((tmp2 + off));
    if (ety == "f64") {
        st
    } else if (ety == "f32") {
        if (opstr == "v.add") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![114, tx, 5, d_a], __th_1);
            let __th_3 = xa_be_x64_emit(vec![114, t2, 5, d_b], __th_2);
            let __th_4 = xa_be_x64_emit(vec![118, tx, t2], __th_3);
            xa_be_x64_emit(vec![115, 5, d_a, tx], __th_4)
        } else if (opstr == "v.mul") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![114, tx, 5, d_a], __th_1);
            let __th_3 = xa_be_x64_emit(vec![114, t2, 5, d_b], __th_2);
            let __th_4 = xa_be_x64_emit(vec![119, tx, t2], __th_3);
            xa_be_x64_emit(vec![115, 5, d_a, tx], __th_4)
        } else if (opstr == "v.fma") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![114, tx, 5, d_a], __th_1);
            let __th_3 = xa_be_x64_emit(vec![114, t2, 5, d_b], __th_2);
            let __th_4 = xa_be_x64_emit(vec![116, tx, tx], __th_3);
            let __th_5 = xa_be_x64_emit(vec![116, t2, t2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![88, tx, t2], __th_5);
            let __th_7 = xa_be_x64_emit(vec![114, t2, 5, d_c], __th_6);
            let __th_8 = xa_be_x64_emit(vec![116, t2, t2], __th_7);
            let __th_9 = xa_be_x64_emit(vec![86, tx, t2], __th_8);
            let __th_10 = xa_be_x64_emit(vec![117, tx, tx], __th_9);
            xa_be_x64_emit(vec![115, 5, d_a, tx], __th_10)
        } else {
            let lf_r = xa_be_x64_new_lbl(".Lvf32cf_", st);
            let lf = head(lf_r);
            let ldn_r = xa_be_x64_new_lbl(".Lvf32cd_", tail(lf_r));
            let ldn = head(ldn_r);
            let __th_1 = tail(ldn_r);
            let __th_2 = xa_be_x64_emit(vec![114, tx, 5, d_a], __th_1);
            let __th_3 = xa_be_x64_emit(vec![114, t2, 5, d_b], __th_2);
            let __th_4 = xa_be_x64_emit(vec![116, tx, tx], __th_3);
            let __th_5 = xa_be_x64_emit(vec![116, t2, t2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![91, tx, t2], __th_5);
            let __th_7 = xa_be_x64_emit(vec![5, "b", lf], __th_6);
            let __th_8 = xa_be_x64_emit(vec![5, "ne", lf], __th_7);
            let __th_9 = xa_be_x64_emit(vec![4, 11, -1], __th_8);
            let __th_10 = xa_be_x64_emit(vec![7, ldn], __th_9);
            let __th_11 = xa_be_x64_emit(vec![0, lf], __th_10);
            let __th_12 = xa_be_x64_emit(vec![4, 11, 0], __th_11);
            let __th_13 = xa_be_x64_emit(vec![0, ldn], __th_12);
            xa_be_x64_emit(vec![136, 5, d_a, 11], __th_13)
        }
    } else {
        let ld_ins = (if (ety == "i8") { 38 } else { (if (ety == "i32") { 135 } else { 2 }) });
        let s1 = if (ety == "i16") {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![38, 0, 5, d_a], __th_1);
                let __th_3 = xa_be_x64_emit(vec![38, 11, 5, al_wrap((d_a + 1))], __th_2);
                let __th_4 = xa_be_x64_emit(vec![34, 11, 8], __th_3);
                xa_be_x64_emit(vec![25, 0, 11], __th_4)
            }
        } else {
            xa_be_x64_emit(vec![ld_ins, 0, 5, d_a], st)
        };
        let s2 = if (ety == "i16") {
            {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![38, 11, 5, d_b], __th_1);
                let __th_3 = xa_be_x64_emit(vec![18, 0], __th_2);
                let __th_4 = xa_be_x64_emit(vec![38, 0, 5, al_wrap((d_b + 1))], __th_3);
                let __th_5 = xa_be_x64_emit(vec![34, 0, 8], __th_4);
                let __th_6 = xa_be_x64_emit(vec![25, 11, 0], __th_5);
                xa_be_x64_emit(vec![19, 0], __th_6)
            }
        } else {
            xa_be_x64_emit(vec![ld_ins, 11, 5, d_b], s1)
        };
        let s3 = (if (opstr == "v.add") { xa_be_x64_emit(vec![23, 0, 11], s2) } else { (if (opstr == "v.mul") { xa_be_x64_emit(vec![37, 0, 11], s2) } else { (if (opstr == "v.fma") { {
            let s3a = xa_be_x64_emit(vec![37, 0, 11], s2);
            if (ety == "i16") {
                let __th_1 = s3a;
                let __th_2 = xa_be_x64_emit(vec![38, 11, 5, d_c], __th_1);
                let __th_3 = xa_be_x64_emit(vec![23, 0, 11], __th_2);
                let __th_4 = xa_be_x64_emit(vec![38, 11, 5, al_wrap((d_c + 1))], __th_3);
                let __th_5 = xa_be_x64_emit(vec![34, 11, 8], __th_4);
                xa_be_x64_emit(vec![23, 0, 11], __th_5)
            } else {
                let __th_1 = s3a;
                let __th_2 = xa_be_x64_emit(vec![ld_ins, 11, 5, d_c], __th_1);
                xa_be_x64_emit(vec![23, 0, 11], __th_2)
            }
        } } else { {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![22, 0, 11], __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, 0, 0], __th_2);
            let __th_4 = xa_be_x64_emit(vec![4, 11, -1], __th_3);
            xa_be_x64_emit(vec![76, "e", 0, 11], __th_4)
        } }) }) });
        if (ety == "i8") {
            xa_be_x64_emit(vec![39, 5, d_a, 0], s3)
        } else if (ety == "i16") {
            let __th_1 = s3;
            let __th_2 = xa_be_x64_emit(vec![39, 5, d_a, 0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![35, 0, 8], __th_2);
            xa_be_x64_emit(vec![39, 5, al_wrap((d_a + 1)), 0], __th_3)
        } else if (ety == "i32") {
            xa_be_x64_emit(vec![136, 5, d_a, 0], s3)
        } else {
            xa_be_x64_emit(vec![3, 5, d_a, 0], s3)
        }
    }
}

/// Unroll scalar lane-by-lane emulation for SIMD ops without a baseline SSE2 instruction (e.g. v.cmpeq f64, i32/f32 ops).
pub fn xa_be_x64_simd_lane_loop(opstr: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, tmp1: Val, tmp2: Val, tx: Val, t2: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let off = al_wrap((idx * eb));
        let st1 = if ((ety == "f64") && (opstr == "v.cmpeq")) {
            {
                let lf_r = xa_be_x64_new_lbl(".Lvf64cf_", st);
                let lf = head(lf_r);
                let ldn_r = xa_be_x64_new_lbl(".Lvf64cd_", tail(lf_r));
                let ldn = head(ldn_r);
                let __th_1 = tail(ldn_r);
                let __th_2 = xa_be_x64_emit(vec![95, tx, 5, al_wrap((tmp0 + off))], __th_1);
                let __th_3 = xa_be_x64_emit(vec![95, t2, 5, al_wrap((tmp1 + off))], __th_2);
                let __th_4 = xa_be_x64_emit(vec![91, tx, t2], __th_3);
                let __th_5 = xa_be_x64_emit(vec![5, "b", lf], __th_4);
                let __th_6 = xa_be_x64_emit(vec![5, "ne", lf], __th_5);
                let __th_7 = xa_be_x64_emit(vec![4, 11, -1], __th_6);
                let __th_8 = xa_be_x64_emit(vec![7, ldn], __th_7);
                let __th_9 = xa_be_x64_emit(vec![0, lf], __th_8);
                let __th_10 = xa_be_x64_emit(vec![4, 11, 0], __th_9);
                let __th_11 = xa_be_x64_emit(vec![0, ldn], __th_10);
                xa_be_x64_emit(vec![3, 5, al_wrap((tmp0 + off)), 11], __th_11)
            }
        } else {
            xa_be_x64_simd_lane_step(opstr, ety, off, tmp0, tmp1, tmp2, tx, t2, st)
        };
        xa_be_x64_simd_lane_loop(opstr, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tmp1, tmp2, tx, t2, st1)
    }
}

/// Spill vector inputs into tmp0..tmp2, run scalar lane-by-lane emulation, and reload the 128-bit result.
pub fn xa_be_x64_emit_v_lane_op(opstr: Val, d0_xloc: Val, vty: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp2 = xa_be_x64_fr_tmp2(fr);
    let bx = if ((!op_b.is_none()) && al_eq(xa_air_v_op_tag(op_b), sym("var"))) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr))
    } else {
        -1
    };
    let cx = if ((!op_c.is_none()) && al_eq(xa_air_v_op_tag(op_c), sym("var"))) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr))
    } else {
        -1
    };
    let tx = xa_be_x64_pick_xmm_temp(vec![bx, cx]);
    let t2 = xa_be_x64_pick_xmm_temp(vec![tx, bx, cx]);
    let is_fl = ((ety == "f64") || (ety == "f32"));
    let s0 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![12, 4, 32], __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
        xa_be_x64_emit(vec![98, 4, 16, t2], __th_3)
    };
    let s1 = (if al_truthy(is_fl) { s0 } else { xa_be_x64_emit(vec![18, 0], s0) });
    let s2 = {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_load_op_xmm(op_a, tx, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_2);
        let __th_4 = xa_be_x64_load_op_xmm(op_b, tx, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![98, 5, tmp1, tx], __th_4)
    };
    let s3 = if op_c.is_none() {
        s2
    } else {
        {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_load_op_xmm(op_c, tx, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit(vec![98, 5, tmp2, tx], __th_2)
        }
    };
    let s4 = xa_be_x64_simd_lane_loop(opstr, ety, 0, lanes, eb, tmp0, tmp1, tmp2, tx, t2, s3);
    let s5 = (if al_truthy(is_fl) { s4 } else { xa_be_x64_emit(vec![19, 0], s4) });
    let s6 = {
        let __th_1 = s5;
        let __th_2 = xa_be_x64_emit(vec![97, t2, 4, 16], __th_1);
        let __th_3 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_2);
        xa_be_x64_emit(vec![12, 4, -32], __th_3)
    };
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    if (dx >= 0) {
        xa_be_x64_emit(vec![97, dx, 5, tmp0], s6)
    } else {
        xa_be_x64_mov_xloc(d0_xloc, cons(sym("mem-simd"), tmp0), fr, s6)
    }
}

/// Lower v.add, v.mul, and v.cmpeq using native SSE2 (addpd, mulpd, pcmpeqb) when available, else lane emulation.
pub fn xa_be_x64_emit_v_binop(opstr: Val, d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_a = nth(0, args);
    let op_b = nth(1, args);
    let vty = xa_air_v_op_type(op_a, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    if ((opstr == "v.add") && (ety == "f64") && (lanes == 2)) {
        xa_be_x64_emit_xmm_binop_ex(99, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "f64", None, true)
    } else if ((opstr == "v.mul") && (ety == "f64") && (lanes == 2)) {
        xa_be_x64_emit_xmm_binop_ex(100, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "f64", None, true)
    } else if ((opstr == "v.cmpeq") && (ety == "i8") && (lanes == 16)) {
        xa_be_x64_emit_xmm_binop_ex(82, d0_xloc, op_a, op_b, loc_map, vmap, fr, data_map, st, "i64", None, true)
    } else {
        xa_be_x64_emit_v_lane_op(opstr, d0_xloc, vty, op_a, op_b, None, loc_map, vmap, fr, data_map, st)
    }
}

/// Find an allocated XMM operand, or report that it needs materialization.
pub fn xa_be_x64_op_xmm_reg(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Emit the SSE2 fallback with private temporaries for its destructive multiply/add.
pub fn xa_be_x64_emit_soft_fma(simd16_p: Val, ety: Val, d0_xloc: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let f32_p = (ety == "f32");
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let r_d = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
    let bx = xa_be_x64_op_xmm_reg(op_b, loc_map, vmap, fr);
    let cx = xa_be_x64_op_xmm_reg(op_c, loc_map, vmap, fr);
    let t1 = xa_be_x64_pick_xmm_temp(vec![r_d, cx, bx]);
    let t2 = xa_be_x64_pick_xmm_temp(vec![r_d, t1, cx]);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp2 = xa_be_x64_fr_tmp2(fr);
    let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, r_d), st) } else { st });
    let s1 = {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, t1), __th_1);
        let __th_3 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp2, t2), __th_2);
        let __th_4 = xa_be_x64_load_op_xmm_typed(op_a, ety, t1, loc_map, vmap, fr, data_map, __th_3);
        let __th_5 = xa_be_x64_load_op_xmm_typed(op_b, ety, t2, loc_map, vmap, fr, data_map, __th_4);
        xa_be_x64_load_op_xmm_typed(op_c, ety, r_d, loc_map, vmap, fr, data_map, __th_5)
    };
    let s2 = (if al_truthy(f32_p) { {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_emit(vec![116, t1, t1], __th_1);
        let __th_3 = xa_be_x64_emit(vec![116, t2, t2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![116, r_d, r_d], __th_3);
        let __th_5 = xa_be_x64_emit(vec![88, t1, t2], __th_4);
        let __th_6 = xa_be_x64_emit(vec![86, r_d, t1], __th_5);
        xa_be_x64_emit(vec![117, r_d, r_d], __th_6)
    } } else { (if (!al_truthy(simd16_p)) { {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_emit(vec![88, t1, t2], __th_1);
        xa_be_x64_emit(vec![86, r_d, t1], __th_2)
    } } else { {
        let __th_1 = s1;
        let __th_2 = xa_be_x64_emit(vec![100, t1, t2], __th_1);
        xa_be_x64_emit(vec![99, r_d, t1], __th_2)
    } }) });
    let s3 = {
        let __th_1 = s2;
        let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t2, 5, tmp2), __th_1);
        let __th_3 = xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, t1, 5, tmp1), __th_2);
        xa_be_x64_store_xmm(d0_xloc, r_d, fr, __th_3)
    };
    if (dx < 0) {
        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, r_d, 5, tmp0), s3)
    } else {
        s3
    }
}

/// Reuse allocated multiplicands and select scalar XMM or packed YMM FMA for the result.
/// Borrow a register for a spilled input or when loading the addend would overwrite a multiplicand.
pub fn xa_be_x64_emit_hw_fma(packed_p: Val, ety: Val, dst: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dx = xa_be_x64_op_xmm_id(dst);
    let ax = xa_be_x64_op_xmm_reg(op_a, loc_map, vmap, fr);
    let bx = xa_be_x64_op_xmm_reg(op_b, loc_map, vmap, fr);
    let cx = xa_be_x64_op_xmm_reg(op_c, loc_map, vmap, fr);
    let rd = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(vec![ax, bx, cx]) });
    let forbid = vec![rd, ax, bx, cx];
    let save_a = ((ax < 0) || ((ax == rd) && (!(cx == rd))));
    let ra = (if al_truthy(save_a) { xa_be_x64_pick_xmm_temp(forbid) } else { ax });
    let same_ab = (if al_truthy(save_a) { (op_a == op_b) } else { None });
    let save_b = ((!al_truthy(same_ab)) && ((bx < 0) || ((bx == rd) && (!(cx == rd)))));
    let rb = (if al_truthy(same_ab) { ra } else { (if al_truthy(save_b) { xa_be_x64_pick_xmm_temp(cons(ra, forbid)) } else { bx }) });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tmp2 = xa_be_x64_fr_tmp2(fr);
    let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, rd), st) } else { st });
    let s1 = if al_truthy(save_a) {
        {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp1, ra), __th_1);
            xa_be_x64_load_op_xmm_typed(op_a, ety, ra, loc_map, vmap, fr, data_map, __th_2)
        }
    } else {
        s0
    };
    let s2 = if al_truthy(save_b) {
        {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp2, rb), __th_1);
            xa_be_x64_load_op_xmm_typed(op_b, ety, rb, loc_map, vmap, fr, data_map, __th_2)
        }
    } else {
        s1
    };
    let opc = (if al_truthy(packed_p) { (if (ety == "f32") { 125 } else { 110 }) } else { (if (ety == "f32") { 162 } else { 161 }) });
    let s3 = {
        let __th_1 = s2;
        let __th_2 = xa_be_x64_load_op_xmm_typed(op_c, ety, rd, loc_map, vmap, fr, data_map, __th_1);
        xa_be_x64_emit(vec![opc, rd, ra, rb], __th_2)
    };
    let s3a = (if al_truthy(packed_p) { xa_be_x64_emit(vec![105], s3) } else { s3 });
    let s4 = if al_truthy(save_b) {
        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, rb, 5, tmp2), s3a)
    } else {
        s3a
    };
    let s5 = if al_truthy(save_a) {
        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, ra, 5, tmp1), s4)
    } else {
        s4
    };
    let s6 = xa_be_x64_store_xmm(dst, rd, fr, s5);
    if (dx < 0) {
        xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, rd, 5, tmp0), s6)
    } else {
        s6
    }
}

/// Guard FMA3 with the existing CPU/OS feature flag and keep the SSE2 fallback out of the hot path.
pub fn xa_be_x64_emit_hw_fma_core(simd16_p: Val, ety: Val, dst: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let ls = xa_be_x64_new_lbl(".Lfmasf_", st);
    let ld = xa_be_x64_new_lbl(".Lfmadn_", tail(ls));
    let s0 = {
        let __th_1 = tail(ld);
        let __th_2 = xa_be_x64_emit(vec![16, 11, "rt_has_avx2_fma"], __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "e", head(ls)], __th_3);
        let __th_5 = xa_be_x64_emit_hw_fma(simd16_p, ety, dst, op_a, op_b, op_c, loc_map, vmap, fr, data_map, __th_4);
        xa_be_x64_emit(vec![0, head(ld)], __th_5)
    };
    let s1 = vec![vec![vec![0, head(ls)]], None, nth(2, s0)];
    let s2 = if (al_truthy(simd16_p) && (ety == "f32")) {
        xa_be_x64_emit_v_lane_op("v.fma", dst, vec![sym("vec"), sym("f32"), 4], op_a, op_b, op_c, loc_map, vmap, fr, data_map, s1)
    } else {
        xa_be_x64_emit_soft_fma(simd16_p, ety, dst, op_a, op_b, op_c, loc_map, vmap, fr, data_map, s1)
    };
    vec![nth(0, s0), xa_append_fast(cons(vec![7, head(ld)], nth(0, s2)), nth(1, s0)), nth(2, s2)]
}

/// Lower v.fma using runtime-checked FMA3 for (vec f64 2) and (vec f32 4), or lane emulation for other vector types.
pub fn xa_be_x64_emit_v_fma(d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let op_a = nth(0, args);
    let op_b = nth(1, args);
    let op_c = nth(2, args);
    let vty = xa_air_v_op_type(op_a, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    if (((ety == "f64") && (lanes == 2)) || ((ety == "f32") && (lanes == 4))) {
        xa_be_x64_emit_hw_fma_core(true, ety, d0_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
    } else {
        xa_be_x64_emit_v_lane_op("v.fma", d0_xloc, vty, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
    }
}

/// Extract the high-byte sign bit of each multi-byte lane from a pmovmskb result into consecutive low bits.
pub fn xa_be_x64_pack_movemask_loop(idx: Val, lanes: Val, eb: Val, rd: Val, tmp0: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let st1 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 5, tmp0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![35, 11, al_wrap((al_wrap((idx * eb)) + al_wrap((eb - 1))))], __th_2);
            xa_be_x64_emit(vec![31, 11, 1], __th_3)
        };
        xa_be_x64_pack_movemask_loop(al_wrap((idx + 1)), lanes, eb, rd, tmp0, if (idx == 0) {
            xa_be_x64_emit(vec![25, rd, 11], st1)
        } else {
            {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![34, 11, idx], __th_1);
                xa_be_x64_emit(vec![25, rd, 11], __th_2)
            }
        })
    }
}

/// Lower v.movemask via SSE2 `pmovmskb`, masking for sub-16-byte vectors or packing wider-lane sign bits.
pub fn xa_be_x64_emit_v_movemask(d0_xloc: Val, src_op: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let dg = xa_be_x64_op_gpr_id(d0_xloc);
    let t0 = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
    let tx = xa_be_x64_pick_xmm_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp1, t0], st) } else { st });
    let s1 = {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_1);
        let __th_3 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![84, t0, tx], __th_3);
        xa_be_x64_emit(vec![97, tx, 5, tmp0], __th_4)
    };
    let s2 = if (eb == 1) {
        {
            let lmask = al_wrap((al_wrap((1 << (lanes & 63))) - 1));
            if (lanes < 16) {
                xa_be_x64_emit(vec![31, t0, lmask], s1)
            } else {
                s1
            }
        }
    } else {
        {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![4, t0, 0], __th_2);
            xa_be_x64_pack_movemask_loop(0, lanes, eb, t0, tmp0, __th_3)
        }
    };
    let s3 = xa_be_x64_store_gpr(d0_xloc, t0, s2);
    if (dg < 0) {
        xa_be_x64_emit(vec![2, t0, 5, tmp1], s3)
    } else {
        s3
    }
}

/// Emit one horizontal floating-point reduction step (add, mul, or NaN-propagating min/max) on XMM accumulators.
pub fn xa_be_x64_simd_red_float_step(rop: Val, ety: Val, d_x: Val, tx: Val, t2: Val, st: Val) -> Val {
    let s0 = if (ety == "f32") {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![114, t2, 5, d_x], __th_1);
            xa_be_x64_emit(vec![116, t2, t2], __th_2)
        }
    } else {
        xa_be_x64_emit(vec![95, t2, 5, d_x], st)
    };
    if (rop == "mul") {
        xa_be_x64_emit(vec![88, tx, t2], s0)
    } else if ((rop == "min") || (rop == "max")) {
        let lsk_r = xa_be_x64_new_lbl(".Lvrfs_", s0);
        let lsk = head(lsk_r);
        let lcp_r = xa_be_x64_new_lbl(".Lvrfc_", tail(lsk_r));
        let lcp = head(lcp_r);
        let cc = (if (rop == "min") { "ae" } else { "be" });
        let __th_1 = tail(lcp_r);
        let __th_2 = xa_be_x64_emit(vec![91, tx, tx], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "b", lsk], __th_2);
        let __th_4 = xa_be_x64_emit(vec![91, t2, t2], __th_3);
        let __th_5 = xa_be_x64_emit(vec![5, "b", lcp], __th_4);
        let __th_6 = xa_be_x64_emit(vec![91, t2, tx], __th_5);
        let __th_7 = xa_be_x64_emit(vec![5, cc, lsk], __th_6);
        let __th_8 = xa_be_x64_emit(vec![0, lcp], __th_7);
        let __th_9 = xa_be_x64_emit(vec![94, tx, t2], __th_8);
        xa_be_x64_emit(vec![0, lsk], __th_9)
    } else {
        xa_be_x64_emit(vec![86, tx, t2], s0)
    }
}

/// Unroll horizontal floating-point vector reduction across lanes 1..N-1.
pub fn xa_be_x64_simd_red_float_loop(rop: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, tx: Val, t2: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        xa_be_x64_simd_red_float_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, tx, t2, xa_be_x64_simd_red_float_step(rop, ety, al_wrap((tmp0 + al_wrap((idx * eb)))), tx, t2, st))
    }
}

/// Unroll horizontal integer vector reduction (add/mul/and/or/xor/signed min/max) across lanes 1..N-1.
pub fn xa_be_x64_simd_red_int_loop(rop: Val, ety: Val, idx: Val, lanes: Val, eb: Val, tmp0: Val, r_acc: Val, st: Val) -> Val {
    if (idx >= lanes) {
        st
    } else {
        let d_x = al_wrap((tmp0 + al_wrap((idx * eb))));
        let s1 = (if (ety == "i8") { xa_be_x64_emit(vec![38, 11, 5, d_x], st) } else { (if (ety == "i16") { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, 5, d_x], __th_1);
            let __th_3 = xa_be_x64_emit(vec![18, r_acc], __th_2);
            let __th_4 = xa_be_x64_emit(vec![38, r_acc, 5, al_wrap((d_x + 1))], __th_3);
            let __th_5 = xa_be_x64_emit(vec![34, r_acc, 8], __th_4);
            let __th_6 = xa_be_x64_emit(vec![25, 11, r_acc], __th_5);
            xa_be_x64_emit(vec![19, r_acc], __th_6)
        } } else { (if (ety == "i32") { xa_be_x64_emit(vec![135, 11, 5, d_x], st) } else { xa_be_x64_emit(vec![2, 11, 5, d_x], st) }) }) });
        let sh = (if (ety == "i8") { 56 } else { (if (ety == "i16") { 48 } else { (if (ety == "i32") { 32 } else { 0 }) }) });
        let s2 = if (((rop == "min") || (rop == "max")) && (sh > 0)) {
            {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![34, 11, sh], __th_1);
                xa_be_x64_emit(vec![36, 11, sh], __th_2)
            }
        } else {
            s1
        };
        let s3 = (if (rop == "mul") { xa_be_x64_emit(vec![37, r_acc, 11], s2) } else { (if (rop == "and") { xa_be_x64_emit(vec![26, r_acc, 11], s2) } else { (if (rop == "or") { xa_be_x64_emit(vec![25, r_acc, 11], s2) } else { (if (rop == "xor") { xa_be_x64_emit(vec![27, r_acc, 11], s2) } else { (if (rop == "min") { {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![22, 11, r_acc], __th_1);
            xa_be_x64_emit(vec![76, "l", r_acc, 11], __th_2)
        } } else { (if (rop == "max") { {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![22, 11, r_acc], __th_1);
            xa_be_x64_emit(vec![76, "g", r_acc, 11], __th_2)
        } } else { xa_be_x64_emit(vec![23, r_acc, 11], s2) }) }) }) }) }) });
        xa_be_x64_simd_red_int_loop(rop, ety, al_wrap((idx + 1)), lanes, eb, tmp0, r_acc, s3)
    }
}

/// Lower v.reduce by spilling the vector to tmp0 and folding all lanes into a scalar GPR or XMM result.
pub fn xa_be_x64_emit_v_reduce(d0_xloc: Val, args: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let a0 = head(args);
    let has_rop = (pairp(args) && al_eq(xa_air_v_op_tag(a0), sym("imm-sym")));
    let rop = (if al_truthy(has_rop) { string_downcase(xa_air_v_op_arg1(a0)) } else { "add" });
    let rem = (if al_truthy(has_rop) { tail(args) } else { args });
    let has_ty = (pairp(rem) && al_eq(xa_air_v_op_tag(head(rem)), sym("imm-type")));
    let src_op = (if al_truthy(has_ty) { nth(1, rem) } else { head(rem) });
    let vty = xa_air_v_op_type(src_op, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let lanes = nth(1, vi);
    let eb = nth(2, vi);
    let is_fl = ((ety == "f64") || (ety == "f32"));
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let tx = if (xa_be_x64_op_xmm_id(d0_xloc) >= 0) {
        xa_be_x64_op_xmm_id(d0_xloc)
    } else {
        xa_be_x64_pick_xmm_temp(None)
    };
    if al_truthy(is_fl) {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let t2 = xa_be_x64_pick_xmm_temp(vec![tx]);
        let s0 = (if (dx < 0) { xa_be_x64_emit(vec![98, 5, tmp1, tx], st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
            let __th_3 = xa_be_x64_emit(vec![98, 4, 0, t2], __th_2);
            let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
            xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4)
        };
        let s2 = if (ety == "f32") {
            {
                let __th_1 = s1;
                xa_be_x64_emit(vec![116, tx, tx], __th_1)
            }
        } else {
            s1
        };
        let s3 = xa_be_x64_simd_red_float_loop(rop, ety, 1, lanes, eb, tmp0, tx, t2, s2);
        let s4 = (if (ety == "f32") { xa_be_x64_emit(vec![117, tx, tx], s3) } else { s3 });
        let s5 = {
            let __th_1 = s4;
            let __th_2 = xa_be_x64_emit(vec![97, t2, 4, 0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![12, 4, -16], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit(vec![97, tx, 5, tmp1], s5)
        } else {
            s5
        }
    } else {
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let rd = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
        let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp1, rd], st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
            let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
            let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
            let __th_5 = xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4);
            let __th_6 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_5);
            xa_be_x64_emit(vec![12, 4, -16], __th_6)
        };
        let s2 = (if (ety == "i8") { xa_be_x64_emit(vec![38, rd, 5, tmp0], s1) } else { (if (ety == "i16") { {
            let __th_1 = s1;
            let __th_2 = xa_be_x64_emit(vec![38, rd, 5, tmp0], __th_1);
            let __th_3 = xa_be_x64_emit(vec![38, 11, 5, al_wrap((tmp0 + 1))], __th_2);
            let __th_4 = xa_be_x64_emit(vec![34, 11, 8], __th_3);
            xa_be_x64_emit(vec![25, rd, 11], __th_4)
        } } else { (if (ety == "i32") { xa_be_x64_emit(vec![135, rd, 5, tmp0], s1) } else { xa_be_x64_emit(vec![2, rd, 5, tmp0], s1) }) }) });
        let sh = (if (ety == "i8") { 56 } else { (if (ety == "i16") { 48 } else { (if (ety == "i32") { 32 } else { 0 }) }) });
        let s2b = if (((rop == "min") || (rop == "max")) && (sh > 0)) {
            {
                let __th_1 = s2;
                let __th_2 = xa_be_x64_emit(vec![34, rd, sh], __th_1);
                xa_be_x64_emit(vec![36, rd, sh], __th_2)
            }
        } else {
            s2
        };
        let s3 = xa_be_x64_simd_red_int_loop(rop, ety, 1, lanes, eb, tmp0, rd, s2b);
        let s4 = xa_be_x64_wrap_reg_width(rd, ety, true, s3);
        let s5 = xa_be_x64_store_gpr(d0_xloc, rd, s4);
        if (dg < 0) {
            xa_be_x64_emit(vec![2, rd, 5, tmp1], s5)
        } else {
            s5
        }
    }
}

/// Test whether an AIR opcode name is one of the 10 integer comparison ops (l.eq..l.uge).
pub fn xa_be_x64_cmp_op_p(opstr: Val) -> Val {
    let n = opstr.len();
    if ((n < 4) || (n > 5) || (!(al_at(opstr, 0) == 108))) {
        None
    } else {
        match al_at(opstr, 2) {
            101 => {
                (opstr == "l.eq")
            }
            110 => {
                (opstr == "l.ne")
            }
            108 => {
                ((opstr == "l.lt") || (opstr == "l.le"))
            }
            103 => {
                ((opstr == "l.gt") || (opstr == "l.ge"))
            }
            117 => {
                ((opstr == "l.ult") || ((opstr == "l.ule") || ((opstr == "l.ugt") || (opstr == "l.uge"))))
            }
            _ => {
                None
            }
        }
    }
}

/// Map an AIR integer comparison opcode to its x86-64 condition code string (e, ne, l, le, g, ge, b, be, a, ae).
pub fn xa_be_x64_cmp_op_cc(opstr: Val) -> Val {
    if (opstr == "l.eq") {
        "e"
    } else if (opstr == "l.ne") {
        "ne"
    } else if (opstr == "l.lt") {
        "l"
    } else if (opstr == "l.le") {
        "le"
    } else if (opstr == "l.gt") {
        "g"
    } else if (opstr == "l.ge") {
        "ge"
    } else if (opstr == "l.ult") {
        "b"
    } else if (opstr == "l.ule") {
        "be"
    } else if (opstr == "l.ugt") {
        "a"
    } else {
        "ae"
    }
}

/// Return an operand's allocated GPR id if it is a GPR-resident vreg, or -1.
pub fn xa_be_x64_sel_op_gpr(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Check whether a select arm can feed branchless cmovcc (either a constant or a GPR-resident vreg).
pub fn xa_be_x64_sel_arm_ok_p(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    (
        (!(al_eq(xa_air_v_op_tag(op), sym("var")))) ||
        (xa_be_x64_sel_op_gpr(op, loc_map, vmap, fr) >= 0)
    )
}

/// Check whether materializing a constant operand leaves RFLAGS untouched (avoiding `add` on string tags).
pub fn xa_be_x64_const_flags_safe_p(op: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    (
        al_eq(tag, sym("imm-nil")) ||
        (
            al_eq(tag, sym("imm-t")) ||
            (
                al_eq(tag, sym("imm-i")) ||
                (
                    al_eq(tag, sym("imm-sym")) ||
                    (al_eq(tag, sym("imm-str")) && (xa_air_v_op_arg1(op).len() == 0))
                )
            )
        )
    )
}

/// Load a select arm (already in a GPR or constant) into a target GPR for branchless cmov setup.
pub fn xa_be_x64_emit_sel_load_gpr(op: Val, reg: Val, gpr_id: Val, data_map: Val, st: Val) -> Val {
    if (gpr_id >= 0) {
        if (reg == gpr_id) {
            st
        } else {
            xa_be_x64_emit(vec![1, reg, gpr_id], st)
        }
    } else {
        xa_be_x64_load_const_reg(op, reg, None, data_map, st)
    }
}

/// Emit the minimal branchless `cmovcc` sequence given RFLAGS set from the select condition and aliasing info.
pub fn xa_be_x64_emit_sel_cmov(dg: Val, op_t: Val, tg: Val, op_f: Val, fg: Val, data_map: Val, st: Val) -> Val {
    if ((dg == tg) && (dg == fg)) {
        st
    } else if (dg == tg) {
        let st1 = (if (fg >= 0) { st } else { xa_be_x64_load_const_reg(op_f, 11, None, data_map, st) });
        xa_be_x64_emit(vec![76, "e", dg, (if (fg >= 0) { fg } else { 11 })], st1)
    } else if (dg == fg) {
        let st1 = (if (tg >= 0) { st } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st) });
        xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], st1)
    } else {
        let st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st);
        let st2 = (if (tg >= 0) { st1 } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1) });
        xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], st2)
    }
}

/// Fallback lowering for l.select using a conditional branch when operands are spilled, XMM, or flag-clobbering.
pub fn xa_be_x64_emit_sel_branch(d0_xloc: Val, op_c: Val, op_t: Val, op_f: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let lf_r = xa_be_x64_new_lbl(".Lself_", st);
    let lf = head(lf_r);
    let ldn_r = xa_be_x64_new_lbl(".Lseldn_", tail(lf_r));
    let ldn = head(ldn_r);
    let __th_1 = tail(ldn_r);
    let __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1);
    let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "e", lf], __th_3);
    let __th_5 = xa_be_x64_move_op_to_xloc(d0_xloc, op_t, loc_map, vmap, fr, None, data_map, __th_4);
    let __th_6 = xa_be_x64_emit(vec![7, ldn], __th_5);
    let __th_7 = xa_be_x64_emit(vec![0, lf], __th_6);
    let __th_8 = xa_be_x64_move_op_to_xloc(d0_xloc, op_f, loc_map, vmap, fr, None, data_map, __th_7);
    xa_be_x64_emit(vec![0, ldn], __th_8)
}

/// Lower l.select: use branchless `test` + `cmovcc` when safe (handling dst==cond/true/false aliases), else branch.
pub fn xa_be_x64_emit_select(d0_xloc: Val, op_c: Val, op_t: Val, op_f: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let dg = xa_be_x64_op_gpr_id(d0_xloc);
    if (!((dg >= 0) &&
        al_truthy(xa_be_x64_sel_arm_ok_p(op_t, loc_map, vmap, fr)) &&
        al_truthy(xa_be_x64_sel_arm_ok_p(op_f, loc_map, vmap, fr)))) {
        xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)
    } else {
        let tg = xa_be_x64_sel_op_gpr(op_t, loc_map, vmap, fr);
        let fg = xa_be_x64_sel_op_gpr(op_f, loc_map, vmap, fr);
        let cg = xa_be_x64_sel_op_gpr(op_c, loc_map, vmap, fr);
        let safe_t = (if (tg >= 0) { true } else { xa_be_x64_const_flags_safe_p(op_t) });
        let safe_f = (if (fg >= 0) { true } else { xa_be_x64_const_flags_safe_p(op_f) });
        if (al_truthy(safe_t) && al_truthy(safe_f)) {
            let st1 = if (cg >= 0) {
                xa_be_x64_emit(vec![28, cg, cg], st)
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_emit(vec![28, 11, 11], __th_2)
                }
            };
            xa_be_x64_emit_sel_cmov(dg, op_t, tg, op_f, fg, data_map, st1)
        } else if ((cg >= 0) && (!(cg == dg))) {
            if ((dg == tg) && (dg == fg)) {
                st
            } else if (dg == tg) {
                let st1 = (if (fg >= 0) { st } else { xa_be_x64_load_const_reg(op_f, 11, None, data_map, st) });
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![28, cg, cg], __th_1);
                xa_be_x64_emit(vec![76, "e", dg, (if (fg >= 0) { fg } else { 11 })], __th_2)
            } else if (dg == fg) {
                let st1 = (if (tg >= 0) { st } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st) });
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![28, cg, cg], __th_1);
                xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], __th_2)
            } else {
                let st1 = xa_be_x64_emit_sel_load_gpr(op_f, dg, fg, data_map, st);
                let st2 = (if (tg >= 0) { st1 } else { xa_be_x64_load_const_reg(op_t, 11, None, data_map, st1) });
                let __th_1 = st2;
                let __th_2 = xa_be_x64_emit(vec![28, cg, cg], __th_1);
                xa_be_x64_emit(vec![76, "ne", dg, (if (tg >= 0) { tg } else { 11 })], __th_2)
            }
        } else {
            xa_be_x64_emit_sel_branch(d0_xloc, op_c, op_t, op_f, loc_map, vmap, fr, data_map, st)
        }
    }
}

/// Emit unrolled 8-byte load/store pairs (rsi -> rdi via r11) for small constant-length l.memcpy.
pub fn xa_be_x64_emit_memcpy_imm_qwords(off: Val, rem: Val, st: Val) -> Val {
    if (rem < 8) {
        cons(off, st)
    } else {
        xa_be_x64_emit_memcpy_imm_qwords(al_wrap((off + 8)), al_wrap((rem - 8)), {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![2, 11, 6, off], __th_1);
            xa_be_x64_emit(vec![3, 7, off, 11], __th_2)
        })
    }
}

/// Emit unrolled 1-byte load/store pairs for trailing bytes (<4) of a constant-length l.memcpy.
pub fn xa_be_x64_emit_memcpy_imm_bytes(off: Val, rem: Val, st: Val) -> Val {
    if (rem <= 0) {
        st
    } else {
        xa_be_x64_emit_memcpy_imm_bytes(al_wrap((off + 1)), al_wrap((rem - 1)), {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![38, 11, 6, off], __th_1);
            xa_be_x64_emit(vec![39, 7, off, 11], __th_2)
        })
    }
}

/// Emit a fully unrolled 8B/4B/1B copy sequence for constant l.memcpy lengths <= 64 bytes.
pub fn xa_be_x64_emit_memcpy_imm(off: Val, rem: Val, st: Val) -> Val {
    let qr = xa_be_x64_emit_memcpy_imm_qwords(off, rem, st);
    let off1 = head(qr);
    let st1 = tail(qr);
    let rem1 = (rem & 7);
    let has4 = (rem1 >= 4);
    let st2 = if al_truthy(has4) {
        {
            let __th_1 = st1;
            let __th_2 = xa_be_x64_emit(vec![135, 11, 6, off1], __th_1);
            xa_be_x64_emit(vec![136, 7, off1, 11], __th_2)
        }
    } else {
        st1
    };
    let off2 = (if al_truthy(has4) { al_wrap((off1 + 4)) } else { off1 });
    let rem2 = (if al_truthy(has4) { al_wrap((rem1 - 4)) } else { rem1 });
    xa_be_x64_emit_memcpy_imm_bytes(off2, rem2, st2)
}

/// XMM register id of a vector var operand, or -1 (a spilled vreg or a constant).
pub fn xa_be_x64_v_op_xid(op: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    if (pairp(op) && al_eq(xa_air_v_op_tag(op), sym("var"))) {
        xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr))
    } else {
        -1
    }
}

/// Byte width of an AIR vector type, or 0 for a non-vector type.
pub fn xa_be_x64_v_bytes(vty: Val) -> Val {
    if (pairp(vty) && al_eq(head(vty), sym("vec"))) {
        nth(3, xa_be_x64_vec_info(vty))
    } else {
        0
    }
}

/// Resolve a register-resident SIMD address `base + off` (base in a GPR) to `(list base-reg disp st)`: an i32
/// immediate offset folds into the displacement, a GPR offset is summed into scratch r11 with one lea. Returns nil
/// when the base or offset is not register-resident, leaving the memory-staged lowering to handle it.
pub fn xa_be_x64_v_addr(op_base: Val, op_off: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let bg = xa_be_x64_sel_op_gpr(op_base, loc_map, vmap, fr);
    if (bg < 0) {
        None
    } else if (al_eq(xa_air_v_op_tag(op_off), sym("imm-i")) &&
        al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(op_off)))) {
        vec![bg, xa_air_v_op_arg1(op_off), st]
    } else {
        let og = xa_be_x64_sel_op_gpr(op_off, loc_map, vmap, fr);
        if ((og < 0) || (og == 4)) {
            None
        } else {
            vec![11, 0, xa_be_x64_emit(vec![148, 11, bg, og, 0, 0], st)]
        }
    }
}

/// Opcode of a register-resident vector binop: 3-operand VEX for 32-byte vectors (AVX/AVX2) and 2-address SSE2/SSE
/// for 16-byte vectors; nil for a lane type without a native form (the lane-emulation lowering handles it).
pub fn xa_be_x64_v_binop_opc(opstr: Val, ety: Val, tb: Val) -> Val {
    if (tb == 32) {
        if (opstr == "v.add") {
            if (ety == "f64") {
                108
            } else if (ety == "f32") {
                123
            } else if (ety == "i32") {
                129
            } else if (ety == "i64") {
                172
            } else {
                None
            }
        } else if (opstr == "v.mul") {
            if (ety == "f64") {
                109
            } else if (ety == "f32") {
                124
            } else if (ety == "i32") {
                130
            } else {
                None
            }
        } else if (opstr == "v.cmpeq") {
            if (ety == "i8") {
                131
            } else {
                None
            }
        } else if (opstr == "v.or") {
            174
        } else {
            None
        }
    } else if (tb == 16) {
        if (opstr == "v.add") {
            if (ety == "f64") {
                99
            } else if (ety == "f32") {
                169
            } else if (ety == "i32") {
                154
            } else {
                None
            }
        } else if (opstr == "v.mul") {
            if (ety == "f64") {
                100
            } else if (ety == "f32") {
                170
            } else {
                None
            }
        } else if (opstr == "v.cmpeq") {
            if (ety == "i8") {
                82
            } else {
                None
            }
        } else if (opstr == "v.or") {
            83
        } else {
            None
        }
    } else {
        None
    }
}

/// Register-resident vector binop: 32-byte forms are 3-operand VEX; 16-byte forms are 2-address SSE, computing
/// `a op b` in place when dst = a, after a register copy when dst is distinct, and commuted for integer lanes or the
/// bitwise `v.or` when dst = b (float arithmetic keeps the `a op b` operand order, so NaN-payload selection matches
/// the scalar path).
pub fn xa_be_x64_v_fast_binop(opstr: Val, args: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let op_a = nth(0, args);
    let op_b = nth(1, args);
    let vty = xa_air_v_op_type(op_a, valtbl);
    let vi = xa_be_x64_vec_info(vty);
    let ety = nth(0, vi);
    let tb = xa_be_x64_v_bytes(vty);
    let opc = xa_be_x64_v_binop_opc(opstr, ety, tb);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let ax = xa_be_x64_v_op_xid(op_a, loc_map, vmap, fr);
    let bx = xa_be_x64_v_op_xid(op_b, loc_map, vmap, fr);
    if (opc.is_none() || (dx < 0) || (ax < 0) || (bx < 0)) {
        None
    } else if (tb == 32) {
        xa_be_x64_emit(vec![opc, dx, ax, bx], st)
    } else if (dx == ax) {
        xa_be_x64_emit(vec![opc, dx, bx], st)
    } else if (!(dx == bx)) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![152, dx, ax], __th_1);
        xa_be_x64_emit(vec![opc, dx, bx], __th_2)
    } else if (al_truthy(xa_be_x64_v_float_p(ety)) && (!(opstr == "v.or"))) {
        None
    } else {
        xa_be_x64_emit(vec![opc, dx, ax], st)
    }
}

/// Whether a vector lane element type is floating point.
pub fn xa_be_x64_v_float_p(ety: Val) -> Val {
    ((ety == "f64") || (ety == "f32"))
}

/// Register-resident 32-byte `v.fma` (dst = a*b + c) as `vfmadd231` accumulating into the addend's register: the RA
/// ties dst to c, otherwise c is first copied into a distinct dst. The 231 form keeps the operand order of the
/// legacy kernels (and of their NaN-payload selection). When the RA gives dst a dying multiplicand's register
/// instead (c stays live), `vfmadd213` computes the same single-rounding a*b + c in place.
pub fn xa_be_x64_v_fast_fma(args: Val, d0_xloc: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let ety = nth(0, vi);
    let tb = nth(3, vi);
    let opc = if (tb == 32) {
        (if (ety == "f64") { 110 } else { (if (ety == "f32") { 125 } else { None }) })
    } else {
        None
    };
    let opc213 = (if (ety == "f64") { 175 } else { 176 });
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let ax = xa_be_x64_v_op_xid(nth(0, args), loc_map, vmap, fr);
    let bx = xa_be_x64_v_op_xid(nth(1, args), loc_map, vmap, fr);
    let cx = xa_be_x64_v_op_xid(nth(2, args), loc_map, vmap, fr);
    if (opc.is_none() || (dx < 0) || (ax < 0) || (bx < 0) || (cx < 0)) {
        None
    } else if (dx == cx) {
        xa_be_x64_emit(vec![opc, dx, ax, bx], st)
    } else if (dx == ax) {
        xa_be_x64_emit(vec![opc213, dx, bx, cx], st)
    } else if (dx == bx) {
        xa_be_x64_emit(vec![opc213, dx, ax, cx], st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![164, dx, cx], __th_1);
        xa_be_x64_emit(vec![opc, dx, ax, bx], __th_2)
    }
}

/// Register-resident `v.broadcast`: a zero splat is the xor idiom; 32-byte f64/f32/i8 splats are AVX2
/// vbroadcastsd/vbroadcastss/vpbroadcastb from a register; a 16-byte i8 splat multiplies the low byte by 0x01010101
/// in r11 and pshufd-replicates the dword; a 16-byte f64 splat is unpcklpd. Other forms return nil.
pub fn xa_be_x64_v_fast_broadcast(src_op: Val, d0_xloc: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let ety = nth(0, vi);
    let tb = nth(3, vi);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tag = xa_air_v_op_tag(src_op);
    let zero_p = (
        (al_eq(tag, sym("imm-i")) && (xa_air_v_op_arg1(src_op) == 0)) ||
        (al_eq(tag, sym("imm-f")) && (xa_air_v_op_arg1(src_op) == "0.0"))
    );
    if (dx < 0) {
        None
    } else if al_truthy(zero_p) {
        if (tb == 32) {
            xa_be_x64_emit(vec![113, dx, dx, dx], st)
        } else if (tb == 16) {
            xa_be_x64_emit(vec![168, dx, dx], st)
        } else {
            None
        }
    } else if ((tb == 32) && ((ety == "f64") || (ety == "f32"))) {
        let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
        if (sx < 0) {
            None
        } else {
            xa_be_x64_emit(vec![(if (ety == "f64") { 165 } else { 166 }), dx, sx], st)
        }
    } else if ((tb == 32) && (ety == "i8")) {
        let sg = xa_be_x64_sel_op_gpr(src_op, loc_map, vmap, fr);
        if (sg < 0) {
            None
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![79, dx, sg], __th_1);
            xa_be_x64_emit(vec![133, dx, dx], __th_2)
        }
    } else if ((tb == 16) && (ety == "i8")) {
        let sg = xa_be_x64_sel_op_gpr(src_op, loc_map, vmap, fr);
        if (sg < 0) {
            None
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![1, 11, sg], __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, 11, 255], __th_2);
            let __th_4 = xa_be_x64_emit(vec![77, 11, 11, 16843009], __th_3);
            let __th_5 = xa_be_x64_emit(vec![79, dx, 11], __th_4);
            xa_be_x64_emit(vec![155, dx, dx, 0], __th_5)
        }
    } else if ((tb == 16) && (ety == "f64")) {
        let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
        if (sx < 0) {
            None
        } else if (sx == dx) {
            xa_be_x64_emit(vec![101, dx, dx], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![152, dx, sx], __th_1);
            xa_be_x64_emit(vec![101, dx, dx], __th_2)
        }
    } else if ((tb == 16) && (ety == "f32")) {
        let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
        if (sx < 0) {
            None
        } else {
            xa_be_x64_emit(vec![155, dx, sx, 0], st)
        }
    } else {
        None
    }
}

/// Register-resident SIMD lowering (the hot path of the runtime vector kernels): vector operands in XMM/YMM
/// registers and addresses as a base GPR plus an i32 immediate or a GPR offset, so each v.* op is one or two
/// instructions with no stack staging. Returns nil when an operand is spilled or a form has no native encoding;
/// the caller then uses the memory-staged 128-bit lowering, and fails closed for 256-bit vectors.
pub fn xa_be_x64_emit_v_fast(opstr: Val, args: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
    let rem = (if al_truthy(has_ty) { tail(args) } else { args });
    if (opstr == "v.load") {
        let vi = xa_be_x64_vec_info(d0_ty);
        let fl = xa_be_x64_v_float_p(nth(0, vi));
        let tb = nth(3, vi);
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let opc = (if (tb == 32) { (if al_truthy(fl) { 106 } else { 127 }) } else { (if (tb == 16) { (if al_truthy(fl) { 97 } else { 81 }) } else { None }) });
        let ad = if (opc.is_none() || (dx < 0)) {
            None
        } else {
            xa_be_x64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, st)
        };
        if ad.is_none() {
            None
        } else {
            xa_be_x64_emit(vec![opc, dx, nth(0, ad), nth(1, ad)], nth(2, ad))
        }
    } else if (opstr == "v.store") {
        let vty = if al_truthy(has_ty) {
            xa_air_v_op_arg1(head(args))
        } else {
            xa_air_v_op_type(nth(2, rem), valtbl)
        };
        let vi = xa_be_x64_vec_info(vty);
        let fl = xa_be_x64_v_float_p(nth(0, vi));
        let tb = xa_be_x64_v_bytes(vty);
        let sx = xa_be_x64_v_op_xid(nth(2, rem), loc_map, vmap, fr);
        let opc = (if (tb == 32) { (if al_truthy(fl) { 107 } else { 128 }) } else { (if (tb == 16) { (if al_truthy(fl) { 98 } else { 151 }) } else { None }) });
        let ad = if (opc.is_none() || (sx < 0)) {
            None
        } else {
            xa_be_x64_v_addr(nth(0, rem), nth(1, rem), loc_map, vmap, fr, st)
        };
        if ad.is_none() {
            None
        } else {
            xa_be_x64_emit(vec![opc, nth(0, ad), nth(1, ad), sx], nth(2, ad))
        }
    } else if ((opstr == "v.add") || (opstr == "v.mul") || (opstr == "v.cmpeq") || (opstr == "v.or")) {
        xa_be_x64_v_fast_binop(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    } else if (opstr == "v.fma") {
        xa_be_x64_v_fast_fma(args, d0_xloc, d0_ty, loc_map, vmap, fr, st)
    } else if (opstr == "v.broadcast") {
        xa_be_x64_v_fast_broadcast(head(rem), d0_xloc, d0_ty, loc_map, vmap, fr, st)
    } else if (opstr == "v.movemask") {
        let src_op = head(rem);
        let sty = xa_air_v_op_type(src_op, valtbl);
        let ety = nth(0, xa_be_x64_vec_info(sty));
        let tb = xa_be_x64_v_bytes(sty);
        let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
        let opc = (if (!(ety == "i8")) { None } else { (if (tb == 32) { 132 } else { (if (tb == 16) { 84 } else { None }) }) });
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        if (opc.is_none() || (sx < 0)) {
            None
        } else if (dg >= 0) {
            xa_be_x64_emit(vec![opc, dg, sx], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![opc, 11, sx], __th_1);
            xa_be_x64_store_gpr(d0_xloc, 11, __th_2)
        }
    } else if (opstr == "v.widen") {
        let tb = xa_be_x64_v_bytes(d0_ty);
        let ety = nth(0, xa_be_x64_vec_info(d0_ty));
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let sx = xa_be_x64_v_op_xid(head(rem), loc_map, vmap, fr);
        if ((tb == 32) && (dx >= 0) && (sx >= 0)) {
            xa_be_x64_emit(vec![(if (ety == "f64") { 167 } else { 173 }), dx, sx], st)
        } else {
            None
        }
    } else if (opstr == "v.zeroupper") {
        xa_be_x64_emit(vec![105], st)
    } else if (opstr == "v.extract") {
        xa_be_x64_v_fast_extract(head(rem), xa_air_v_op_arg1(nth(1, rem)), d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st)
    } else {
        None
    }
}

/// Register-resident `v.extract`: the high 16-byte half of a 32-byte vector is vextractf128 (the low half is the
/// register itself, copied with a VEX move); f64 lane k is half k/2 then unpckhpd for odd k; f32 lane k is half k/4
/// then pshufd. Copies of 16-byte sources stay legacy-SSE (valid on SSE2-only hosts). Other forms return nil.
pub fn xa_be_x64_v_fast_extract(src_op: Val, k: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, st: Val) -> Val {
    let sty = xa_air_v_op_type(src_op, valtbl);
    let sb = xa_be_x64_v_bytes(sty);
    let ety = nth(0, xa_be_x64_vec_info(sty));
    let sx = xa_be_x64_v_op_xid(src_op, loc_map, vmap, fr);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let copy_op = (if (sb == 32) { 164 } else { 152 });
    if ((sx < 0) || (dx < 0) || (!numberp(k))) {
        None
    } else if (pairp(d0_ty) && al_eq(head(d0_ty), sym("vec"))) {
        if (!((xa_be_x64_v_bytes(d0_ty) == 16) && (sb == 32))) {
            None
        } else if (k == 0) {
            if (dx == sx) {
                st
            } else {
                xa_be_x64_emit(vec![164, dx, sx], st)
            }
        } else if (k == 1) {
            xa_be_x64_emit(vec![112, dx, sx, 1], st)
        } else {
            None
        }
    } else if (ety == "f64") {
        let hi_p = ((sb == 32) && (k >= 2));
        let s1 = (if al_truthy(hi_p) { xa_be_x64_emit(vec![112, dx, sx, 1], st) } else { (if (dx == sx) { st } else { xa_be_x64_emit(vec![copy_op, dx, sx], st) }) });
        if ((k & 1) == 1) {
            xa_be_x64_emit(vec![102, dx, dx], s1)
        } else {
            s1
        }
    } else if (ety == "f32") {
        let hi_p = ((sb == 32) && (k >= 4));
        let s1 = (if al_truthy(hi_p) { xa_be_x64_emit(vec![112, dx, sx, 1], st) } else { st });
        let src = (if al_truthy(hi_p) { dx } else { sx });
        let kk = (k & 3);
        if (!(kk == 0)) {
            xa_be_x64_emit(vec![155, dx, src, kk], s1)
        } else if (dx == src) {
            s1
        } else {
            xa_be_x64_emit(vec![copy_op, dx, src], s1)
        }
    } else {
        None
    }
}

/// Whether a SIMD instruction touches a 32-byte vector (its result, stored value or movemask source), whose only
/// lowering is the register-resident fast path: the 16-byte memory-staged paths would silently truncate it.
pub fn xa_be_x64_v_wide_inst_p(opstr: Val, args: Val, d0_ty: Val, valtbl: Val) -> Val {
    al_or(xa_be_x64_wide_ty_p(d0_ty), || xa_be_x64_wide_ops_p(args, valtbl))
}

/// Memory-staged `v.extract` from a source of at most 16 bytes in any location (spilled vector, integer lane, 16-byte
/// sub-vector): the source is staged into tmp0 through a saved XMM temp; a float lane or a 4/8/16-byte sub-vector is
/// loaded from tmp0 into the destination through that temp, an integer lane loads 8 bytes into r11 and is
/// sign-extended from its width (the AArch64 lowering's convention). 256-bit sources never get here (fail closed).
pub fn xa_be_x64_emit_v_extract_mem(src_op: Val, k: Val, d0_xloc: Val, d0_ty: Val, valtbl: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let sty = xa_air_v_op_type(src_op, valtbl);
    let svi = xa_be_x64_vec_info(sty);
    let ety = nth(0, svi);
    let eb = nth(2, svi);
    let vec_p = (pairp(d0_ty) && al_eq(head(d0_ty), sym("vec")));
    let db = (if al_truthy(vec_p) { xa_be_x64_v_bytes(d0_ty) } else { eb });
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let off = al_wrap((tmp0 + al_wrap((k * db))));
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = xa_be_x64_pick_xmm_temp((if (dx >= 0) { vec![dx] } else { None }));
    let s0 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
        let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4)
    };
    let s1 = if (al_truthy(vec_p) || al_truthy(xa_be_x64_v_float_p(ety))) {
        {
            let ld = (if (db == 16) { 97 } else { (if (db == 8) { 95 } else { (if (db == 4) { 114 } else { panic!("{}", concat("x64 SIMD: v.extract of a ", concat(db.to_string(), "-byte part is unsupported"))) }) }) });
            let __th_1 = s0;
            let __th_2 = xa_be_x64_emit(vec![ld, tx, 5, off], __th_1);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
        }
    } else {
        {
            let sh = al_wrap((64 - al_wrap((8 * eb))));
            let s2 = xa_be_x64_emit(vec![2, 11, 5, off], s0);
            let s3 = if (sh > 0) {
                {
                    let __th_1 = s2;
                    let __th_2 = xa_be_x64_emit(vec![34, 11, sh], __th_1);
                    xa_be_x64_emit(vec![36, 11, sh], __th_2)
                }
            } else {
                s2
            };
            xa_be_x64_store_gpr(d0_xloc, 11, s3)
        }
    };
    let __th_1 = s1;
    let __th_2 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_1);
    xa_be_x64_emit(vec![12, 4, -16], __th_2)
}

/// Memory-staged `v.widen` into a destination of at most 16 bytes (f32 lanes to f64, i32 lanes to i64, sign-extended)
/// for operands in any location: the source is staged into tmp0 through a saved XMM temp, each low lane is
/// converted into tmp1 (cvtss2sd, or an r11 shl/sar sign extension), and tmp1 is stored to the destination.
pub fn xa_be_x64_emit_v_widen_mem(src_op: Val, d0_xloc: Val, d0_ty: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let vi = xa_be_x64_vec_info(d0_ty);
    let lanes = nth(1, vi);
    let fl_p = (nth(0, vi) == "f64");
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let tmp1 = xa_be_x64_fr_tmp1(fr);
    let dx = xa_be_x64_op_xmm_id(d0_xloc);
    let tx = xa_be_x64_pick_xmm_temp((if (dx >= 0) { vec![dx] } else { None }));
    let __th_1 = {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![12, 4, 16], __th_1);
        let __th_3 = xa_be_x64_emit(vec![98, 4, 0, tx], __th_2);
        let __th_4 = xa_be_x64_load_op_xmm(src_op, tx, loc_map, vmap, fr, data_map, __th_3);
        xa_be_x64_emit(vec![98, 5, tmp0, tx], __th_4)
    };
    let __th_2 = xa_be_x64_emit_v_widen_lanes(0, lanes, fl_p, tmp0, tmp1, tx, __th_1);
    let __th_3 = xa_be_x64_emit(vec![97, tx, 5, tmp1], __th_2);
    let __th_4 = xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3);
    let __th_5 = xa_be_x64_emit(vec![97, tx, 4, 0], __th_4);
    xa_be_x64_emit(vec![12, 4, -16], __th_5)
}

/// Converts staged lanes k..lanes-1 of `xa-be-x64-emit-v-widen-mem` (4-byte sources in tmp0, 8-byte results in tmp1).
pub fn xa_be_x64_emit_v_widen_lanes(k: Val, lanes: Val, fl_p: Val, tmp0: Val, tmp1: Val, tx: Val, st: Val) -> Val {
    if (k >= lanes) {
        st
    } else {
        xa_be_x64_emit_v_widen_lanes(al_wrap((k + 1)), lanes, fl_p, tmp0, tmp1, tx, if al_truthy(fl_p) {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![114, tx, 5, al_wrap((tmp0 + al_wrap((4 * k))))], __th_1);
                let __th_3 = xa_be_x64_emit(vec![116, tx, tx], __th_2);
                xa_be_x64_emit(vec![96, 5, al_wrap((tmp1 + al_wrap((8 * k)))), tx], __th_3)
            }
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![2, 11, 5, al_wrap((tmp0 + al_wrap((4 * k))))], __th_1);
                let __th_3 = xa_be_x64_emit(vec![34, 11, 32], __th_2);
                let __th_4 = xa_be_x64_emit(vec![36, 11, 32], __th_3);
                xa_be_x64_emit(vec![3, 5, al_wrap((tmp1 + al_wrap((8 * k)))), 11], __th_4)
            }
        })
    }
}

/// Whether an AIR type is a vector wider than 16 bytes (a 256-bit AVX value).
pub fn xa_be_x64_wide_ty_p(ty: Val) -> Val {
    (xa_be_x64_v_bytes(ty) > 16)
}

/// Whether any operand is a 256-bit vector: an `imm-type` payload, or a variable whose declared type is one.
pub fn xa_be_x64_wide_ops_p(ops: Val, valtbl: Val) -> Val {
    if (!pairp(ops)) {
        None
    } else if al_truthy({
        let op = head(ops);
        if pairp(op) {
            al_or(
                if al_eq(xa_air_v_op_tag(op), sym("imm-type")) {
                    xa_be_x64_wide_ty_p(xa_air_v_op_arg1(op))
                } else {
                    None
                },
                || if al_eq(xa_air_v_op_tag(op), sym("var")) {
                    xa_be_x64_wide_ty_p(xa_air_v_op_type(op, valtbl))
                } else {
                    None
                }
            )
        } else {
            None
        }
    }) {
        true
    } else {
        xa_be_x64_wide_ops_p(tail(ops), valtbl)
    }
}

/// Whether any parameter entry has a 256-bit vector type.
pub fn xa_be_x64_wide_params_p(ps: Val) -> Val {
    if (!pairp(ps)) {
        None
    } else if al_truthy(xa_be_x64_wide_ty_p(xa_air_v_param_type(head(ps)))) {
        true
    } else {
        xa_be_x64_wide_params_p(tail(ps))
    }
}

/// Whether any type of a list is a 256-bit vector.
pub fn xa_be_x64_wide_tys_p(ts: Val) -> Val {
    if (!pairp(ts)) {
        None
    } else if al_truthy(xa_be_x64_wide_ty_p(head(ts))) {
        true
    } else {
        xa_be_x64_wide_tys_p(tail(ts))
    }
}

/// Whether any (name type) destination has a 256-bit vector type.
pub fn xa_be_x64_wide_dsts_p(ds: Val) -> Val {
    if (!pairp(ds)) {
        None
    } else if al_truthy(xa_be_x64_wide_ty_p(xa_air_v_dst_type(head(ds)))) {
        true
    } else {
        xa_be_x64_wide_dsts_p(tail(ds))
    }
}

/// Whether an AIR-L instruction op transfers values through the call ABI (arguments in registers or gs:[512..]).
pub fn xa_be_x64_call_op_p(opstr: Val) -> Val {
    (
        (opstr == "call") ||
        (
            (opstr == "call.u") ||
            ((opstr == "call.rt") || ((opstr == "call.clo") || (opstr == "h.mv.call")))
        )
    )
}

/// Names the first place where air-fn would pass a 256-bit vector across a function boundary (a parameter, a return
/// type, a call argument or result, a tail-call or return operand), or returns nil. The SysV parameter, return and
/// overflow-slot lowering moves at most 128 bits per SIMD value, so such code fails closed (256-bit values are
/// leaf-local: register-resident inside one function, crossing only block edges).
pub fn xa_be_x64_wide_abi_site(air_fn: Val) -> Val {
    let valtbl = xa_air_fn_valtbl(air_fn);
    let blks = xa_air_fn_blocks(air_fn);
    if al_truthy(xa_be_x64_wide_params_p(xa_air_fn_params(air_fn))) {
        "a parameter"
    } else if al_truthy(xa_be_x64_wide_tys_p(xa_air_fn_rets(air_fn))) {
        "a return value"
    } else {
        xa_be_x64_wide_abi_blks(blks, 0, xa_air_v_nblks(blks), valtbl)
    }
}

/// Scans blocks b..nb-1 for a call, tail-call or return that would carry a 256-bit vector; returns its description.
pub fn xa_be_x64_wide_abi_blks(blks: Val, b: Val, nb: Val, valtbl: Val) -> Val {
    if (b >= nb) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let insts = xa_air_blk_insts(blk);
        let hit = xa_be_x64_wide_abi_insts(insts, 0, xa_air_v_ninsts(insts), valtbl);
        let tm = xa_air_blk_term(blk);
        let top = (if pairp(tm) { xa_air_term_op(tm).to_string() } else { "" });
        if (!hit.is_none()) {
            hit
        } else if (((top == "ret") || al_truthy(xa_air_v_tailcall_op_p(top))) &&
            al_truthy(xa_be_x64_wide_ops_p(xa_air_term_args(tm), valtbl))) {
            concat("a ", concat(top, " operand"))
        } else {
            xa_be_x64_wide_abi_blks(blks, al_wrap((b + 1)), nb, valtbl)
        }
    }
}

/// Scans instructions i..n-1 for a call whose argument or result is a 256-bit vector; returns its description.
pub fn xa_be_x64_wide_abi_insts(insts: Val, i: Val, n: Val, valtbl: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let opstr = xa_air_inst_op(ins).to_string();
        if (al_truthy(xa_be_x64_call_op_p(opstr)) &&
            (al_truthy(xa_be_x64_wide_dsts_p(xa_air_inst_dsts(ins))) ||
                al_truthy(xa_be_x64_wide_ops_p(xa_air_inst_args(ins), valtbl)))) {
            concat("a ", concat(opstr, " argument or result"))
        } else {
            xa_be_x64_wide_abi_insts(insts, al_wrap((i + 1)), n, valtbl)
        }
    }
}

/// Fast first-char dispatch in main per-instruction lowering dispatcher
pub fn xa_be_x64_lower_inst(ins: Val, ipos: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let opstr = (if stringp(op0) { op0 } else { op0.to_string() });
    let c0 = (if (opstr.len() > 0) { al_at(opstr, 0) } else { 0 });
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let fn_lbl_map = al_at(ctx, 0);
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let ra_res = al_at(ctx, 5);
    let blk_lbl_map = al_at(ctx, 6);
    let bmap = al_at(ctx, 7);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let has_d0 = pairp(dsts);
    let d0 = (if al_truthy(has_d0) { head(dsts) } else { None });
    let d0_ty = (if al_truthy(has_d0) { xa_air_v_dst_type(d0) } else { "val" });
    let d0_xloc = if al_truthy(has_d0) {
        xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), loc_map, vmap, fr)
    } else {
        None
    };
    if (c0 == 99) {
        let rdsts = xa_be_x64_mv_live_dsts(dsts, al_at(ctx, 8));
        if ((opstr == "call") || (opstr == "call.u")) {
            let cname = xa_air_v_callee_name(args);
            let flbl = xa_be_x64_fn_lbl(cname, fn_lbl_map);
            let exact_p = (
                (xa_list_len(rdsts) > 1) &&
                (!(xa_air_v_get_attr(xa_air_inst_attrs(ins), "mv-exact")).is_none())
            );
            let st0 = if ((xa_list_len(rdsts) > 1) && (!al_truthy(exact_p))) {
                xa_be_x64_emit(vec![150, 224, 0], st)
            } else {
                st
            };
            let st1 = {
                let __th_1 = st0;
                let __th_2 = xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1);
                xa_be_x64_emit(vec![9, flbl], __th_2)
            };
            if al_truthy(exact_p) {
                xa_be_x64_emit_recv_exact(rdsts, loc_map, vmap, fr, st1)
            } else {
                xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_recv_results(rdsts, loc_map, vmap, fr, st1))
            }
        } else if (opstr == "call.rt") {
            xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_call_rt(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st))
        } else if (opstr == "call.clo") {
            xa_be_x64_mv_post_clear(dsts, rdsts, xa_be_x64_emit_call_clo(rdsts, args, loc_map, vmap, fr, valtbl, data_map, st))
        } else {
            panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
        }
    } else if (c0 == 104) {
        if (opstr == "h.const") {
            xa_be_x64_store_const_xloc(d0_xloc, head(args), true, data_map, st)
        } else if (opstr == "h.refine") {
            xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        } else if (opstr == "h.clo.new") {
            xa_be_x64_emit_clo_new(d0_xloc, args, fn_lbl_map, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "h.mv.call") {
            xa_be_x64_emit_call_clo(dsts, args, loc_map, vmap, fr, valtbl, data_map, st)
        } else if (opstr == "h.arena.enter") {
            xa_be_x64_emit(vec![9, "rt_arena_enter"], st)
        } else if (opstr == "h.arena.exit") {
            xa_be_x64_emit_arena_exit(dsts, args, ipos, ra_res, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "h.catch.enter") {
            xa_be_x64_emit_catch_enter(args, blk_lbl_map, bmap, st)
        } else if (opstr == "h.catch.exit") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![70, 11, 208], __th_1);
            let __th_3 = xa_be_x64_emit(vec![2, 11, 11, 0], __th_2);
            xa_be_x64_emit(vec![71, 208, 11], __th_3)
        } else {
            panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
        }
    } else if (c0 == 118) {
        let fast = xa_be_x64_emit_v_fast(opstr, args, d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, st);
        if (!fast.is_none()) {
            fast
        } else if al_truthy(xa_be_x64_v_wide_inst_p(opstr, args, d0_ty, valtbl)) {
            panic!("{}", concat("x64 SIMD: 256-bit ", concat(opstr, concat(" has no lowering for these operands (it needs register-resident vectors and a supported op and lane type): dst ", concat(format_sexp(d0_xloc), concat(" args ", format_sexp(args)))))));
        } else if (opstr == "v.load") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let rem = (if al_truthy(has_ty) { tail(args) } else { args });
            xa_be_x64_emit_v_load(d0_xloc, d0_ty, rem, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.store") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let rem = (if al_truthy(has_ty) { tail(args) } else { args });
            let vty = if al_truthy(has_ty) {
                xa_air_v_op_arg1(head(args))
            } else {
                xa_air_v_op_type(nth(2, rem), valtbl)
            };
            xa_be_x64_emit_v_store(vty, rem, loc_map, vmap, fr, data_map, st)
        } else if ((opstr == "v.add") || (opstr == "v.mul") || (opstr == "v.cmpeq")) {
            xa_be_x64_emit_v_binop(opstr, d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.fma") {
            xa_be_x64_emit_v_fma(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.movemask") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
            xa_be_x64_emit_v_movemask(d0_xloc, src_op, valtbl, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.broadcast") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
            xa_be_x64_emit_v_broadcast(d0_xloc, d0_ty, src_op, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.reduce") {
            xa_be_x64_emit_v_reduce(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.or") {
            xa_be_x64_emit_xmm_binop_ex(83, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, "i64", None, true)
        } else if (opstr == "v.widen") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
            xa_be_x64_emit_v_widen_mem(src_op, d0_xloc, d0_ty, loc_map, vmap, fr, data_map, st)
        } else if (opstr == "v.extract") {
            let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
            let rem = (if al_truthy(has_ty) { tail(args) } else { args });
            xa_be_x64_emit_v_extract_mem(nth(0, rem), xa_air_v_op_arg1(nth(1, rem)), d0_xloc, d0_ty, valtbl, loc_map, vmap, fr, data_map, st)
        } else {
            panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
        }
    } else if ((opstr == "l.load") || (opstr == "l.load.imm")) {
        xa_be_x64_emit_load(d0_xloc, args, d0_ty, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.store") {
        xa_be_x64_emit_store(args, None, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.add") {
        xa_be_x64_emit_alu_gpr(23, 11, d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sub") {
        xa_be_x64_emit_alu_gpr(24, 12, d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.and") {
        xa_be_x64_emit_alu_gpr(26, 31, d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if al_truthy(xa_be_x64_cmp_op_p(opstr)) {
        xa_be_x64_emit_cmp_b1(xa_be_x64_cmp_op_cc(opstr), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.alloc") {
        xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, xa_be_x64_csp_saves(ctx, ipos), st)
    } else if (opstr == "l.tag") {
        let op_a = nth(0, args);
        let tg = xa_air_v_op_arg1(nth(1, args));
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let ag = if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr))
        } else {
            -1
        };
        if (tg == 0) {
            xa_be_x64_move_op_to_xloc(d0_xloc, op_a, loc_map, vmap, fr, None, data_map, st)
        } else if ((ag >= 0) && (!(r_d == ag)) && al_truthy(xa_be_x64_i32_fits(tg))) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![14, r_d, ag, tg], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op_a, r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![11, r_d, tg], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if ((opstr == "l.val.bits") ||
        (opstr == "l.ptr.to.i64") ||
        (opstr == "l.i64.to.ptr") ||
        (opstr == "l.val.from.i64")) {
        xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.ptr.add") {
        xa_be_x64_emit_alu_gpr(23, 11, d0_xloc, nth(0, args), nth(1, args), "i64", loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.clo.self") {
        st
    } else if (opstr == "l.tc.load") {
        xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tc.store") {
        xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.hp.get") {
        xa_be_x64_store_gpr(d0_xloc, 12, st)
    } else if (opstr == "l.hp.set") {
        xa_be_x64_load_op_gpr(head(args), 12, loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.hl.get") {
        xa_be_x64_store_gpr(d0_xloc, 13, st)
    } else if (opstr == "l.hl.set") {
        xa_be_x64_load_op_gpr(head(args), 13, loc_map, vmap, fr, None, data_map, st)
    } else if (opstr == "l.fp.get") {
        xa_be_x64_store_gpr(d0_xloc, 5, st)
    } else if (opstr == "l.alloca") {
        let dname = xa_air_v_dst_name(d0).to_string();
        let aoff = xa_be_x64_fr_alloca_map(fr).get(dname);
        if aoff.is_none() {
            panic!("{}", concat("Missing alloca frame slot for: ", dname));
        } else {
            let eff_off = (xa_be_x64_fr_alloca_base(fr) + aoff);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            let r_d = (if (dg >= 0) { dg } else { 11 });
            let st1 = if al_truthy(xa_be_x64_i32_fits(eff_off)) {
                xa_be_x64_emit(vec![14, r_d, 5, eff_off], st)
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_emit(vec![4, r_d, eff_off], __th_1);
                    xa_be_x64_emit(vec![23, r_d, 5], __th_2)
                }
            };
            xa_be_x64_store_gpr(d0_xloc, r_d, st1)
        }
    } else if (opstr == "l.icache.flush") {
        st
    } else if (opstr == "l.sym.addr") {
        let lbl = (xa_air_v_op_arg1(nth(0, args))).to_string();
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![15, r_d, lbl], __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.fix.word") {
        if (al_truthy(xa_be_x64_attr_flag_p(xa_air_inst_attrs(ins), "tag0")) ||
            al_truthy(xa_be_x64_op_shl3_p(head(args), air_fn))) {
            xa_be_x64_move_op_to_xloc(d0_xloc, head(args), loc_map, vmap, fr, None, data_map, st)
        } else {
            let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![31, r_d, -8], __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        }
    } else if (opstr == "l.bitcast") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let dty = d0_ty.to_string();
        if ((dty == "f32") && al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))) {
            let dx = xa_be_x64_op_xmm_id(d0_xloc);
            let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) } else { st });
            let s1 = {
                let __th_1 = s0;
                let __th_2 = xa_be_x64_load_op_xmm_typed(src_op, "f32", tx, loc_map, vmap, fr, data_map, __th_1);
                xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_2)
            };
            if (dx < 0) {
                xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
            } else {
                s1
            }
        } else if (dty == "i32") {
            let s1 = xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            if (dg >= 0) {
                xa_be_x64_wrap_reg_width(dg, "i32", true, s1)
            } else {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_gpr(d0_xloc, 11, __th_1);
                let __th_3 = xa_be_x64_wrap_reg_width(11, "i32", true, __th_2);
                xa_be_x64_store_gpr(d0_xloc, 11, __th_3)
            }
        } else {
            xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if (opstr == "l.zext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let st1 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, st);
        let __th_1 = (if (!(sty == "b1")) { xa_be_x64_wrap_reg_width(r_d, sty, None, st1) } else { (if al_truthy(xa_air_opt_l_cmp_result_p(src_op, valtbl)) { st1 } else { xa_be_x64_emit(vec![31, r_d, 1], st1) }) });
        let __th_2 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.sext") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let sty = (xa_air_v_op_type(src_op, valtbl)).to_string();
        let w = (if (sty == "i8") { 8 } else { (if (sty == "i16") { 16 } else { (if (sty == "i32") { 32 } else { 0 }) }) });
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dg >= 0) { dg } else { 11 });
        let sg = if al_eq(xa_air_v_op_tag(src_op), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(src_op), loc_map, vmap, fr))
        } else {
            -1
        };
        if (w > 0) {
            if (sg >= 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![145, w, r_d, sg], __th_1);
                xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![145, w, r_d, r_d], __th_2);
                xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
            }
        } else {
            xa_be_x64_move_op_to_xloc(d0_xloc, src_op, loc_map, vmap, fr, None, data_map, st)
        }
    } else if (opstr == "l.trunc") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let src_op = (if al_truthy(has_ty) { nth(1, args) } else { head(args) });
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(src_op, r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_2);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    } else if (opstr == "l.mul") {
        xa_be_x64_emit_alu_gpr(37, 77, d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.or") {
        xa_be_x64_emit_alu_gpr(25, 32, d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.xor") {
        xa_be_x64_emit_alu_gpr(27, 33, d0_xloc, nth(0, args), nth(1, args), d0_ty.to_string(), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.not") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![62, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    } else if (opstr == "l.neg") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![61, r_d], __th_2);
        let __th_4 = xa_be_x64_wrap_reg_width(r_d, d0_ty.to_string(), true, __th_3);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
    } else if ((opstr == "l.add.ovf") ||
        (opstr == "l.sub.ovf") ||
        (opstr == "l.mul.ovf") ||
        (opstr == "l.add.c") ||
        (opstr == "l.sub.c")) {
        let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
        let rr_op = (if ((opstr == "l.add.ovf") || (opstr == "l.add.c")) { 23 } else { (if ((opstr == "l.sub.ovf") || (opstr == "l.sub.c")) { 24 } else { 37 }) });
        let cc = (if ((opstr == "l.add.c") || (opstr == "l.sub.c")) { "b" } else { "o" });
        xa_be_x64_emit_alu_ovf(rr_op, cc, d0_xloc, d1_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.shl") {
        xa_be_x64_emit_shift(34, 57, "shl", d0_ty.to_string(), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.shr") {
        xa_be_x64_emit_shift(35, 58, "shr", d0_ty.to_string(), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.sar") {
        xa_be_x64_emit_shift(36, 67, "sar", d0_ty.to_string(), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.sdiv") || (opstr == "l.udiv") || (opstr == "l.srem") || (opstr == "l.urem")) {
        xa_be_x64_emit_divrem(opstr, d0_ty, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.mulh") || (opstr == "l.umulh")) {
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(nth(1, args), 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_load_op_gpr(nth(0, args), 0, loc_map, vmap, fr, None, data_map, __th_2);
        let __th_4 = xa_be_x64_emit(vec![(if (opstr == "l.mulh") { 64 } else { 63 }), 11], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 2, __th_4)
    } else if (opstr == "l.select") {
        xa_be_x64_emit_select(d0_xloc, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.alloc") {
        xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), None, valtbl, loc_map, vmap, fr, data_map, xa_be_x64_csp_saves(ctx, ipos), st)
    } else if (opstr == "l.alloc.fill") {
        xa_be_x64_emit_alloc(d0_xloc, args, xa_air_inst_attrs(ins), true, valtbl, loc_map, vmap, fr, data_map, None, st)
    } else if (opstr == "l.addr") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let __th_1 = st;
        let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![31, r_d, -8], __th_2);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
    } else if ((opstr == "l.load.imm") ||
        (opstr == "l.load.vol") ||
        (opstr == "l.load.acq") ||
        (opstr == "l.load.sc")) {
        xa_be_x64_emit_load(d0_xloc, args, d0_ty, ((opstr == "l.load.acq") || (opstr == "l.load.sc")), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.loadx") {
        xa_be_x64_emit_loadx(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if ((opstr == "l.store.rel") || (opstr == "l.store.sc")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)).to_string() } else { "i64" });
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        if ((mty == "i16") && ((opstr == "l.store.rel") || (opstr == "l.store.sc"))) {
            xa_be_x64_emit_sub64_atomic("store", "i16", None, rem, loc_map, vmap, fr, data_map, st)
        } else {
            xa_be_x64_emit_store(args, (opstr == "l.store.sc"), loc_map, vmap, fr, data_map, st)
        }
    } else if (opstr == "l.storex") {
        xa_be_x64_emit_storex(args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.store.wb") {
        xa_be_x64_emit_store_wb(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tc.load") {
        xa_be_x64_emit_tc_load(d0_xloc, args, d0_ty, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.tc.store") {
        xa_be_x64_emit_tc_store(args, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.memcpy") {
        let len_op = nth(2, args);
        let imm_len_p = al_eq(xa_air_v_op_tag(len_op), sym("imm-i"));
        let imm_n = (if al_truthy(imm_len_p) { xa_air_v_op_arg1(len_op) } else { 0 });
        if (al_truthy(imm_len_p) && (imm_n <= 0)) {
            st
        } else if (al_truthy(imm_len_p) && (imm_n <= 64)) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_fixed_args_setup(vec![nth(0, args), nth(1, args)], None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_x64_emit_memcpy_imm(0, imm_n, __th_2)
        } else {
            let lq_r = xa_be_x64_new_lbl(".Lmcpq_", st);
            let lq = head(lq_r);
            let lb_r = xa_be_x64_new_lbl(".Lmcpb_", tail(lq_r));
            let lb = head(lb_r);
            let lbt_r = xa_be_x64_new_lbl(".Lmcpt_", tail(lb_r));
            let lbt = head(lbt_r);
            let lrep_r = xa_be_x64_new_lbl(".Lmcpr_", tail(lbt_r));
            let lrep = head(lrep_r);
            let ldn_r = xa_be_x64_new_lbl(".Lmcdn_", tail(lrep_r));
            let ldn = head(ldn_r);
            let __th_1 = tail(ldn_r);
            let __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![28, 2, 2], __th_2);
            let __th_4 = xa_be_x64_emit(vec![5, "le", ldn], __th_3);
            let __th_5 = xa_be_x64_emit(vec![1, 1, 2], __th_4);
            let __th_6 = xa_be_x64_emit(vec![10, 1, 64], __th_5);
            let __th_7 = xa_be_x64_emit(vec![5, "ae", lrep], __th_6);
            let __th_8 = xa_be_x64_emit(vec![35, 1, 3], __th_7);
            let __th_9 = xa_be_x64_emit(vec![5, "e", lbt], __th_8);
            let __th_10 = xa_be_x64_emit(vec![0, lq], __th_9);
            let __th_11 = xa_be_x64_emit(vec![2, 11, 6, 0], __th_10);
            let __th_12 = xa_be_x64_emit(vec![3, 7, 0, 11], __th_11);
            let __th_13 = xa_be_x64_emit(vec![11, 6, 8], __th_12);
            let __th_14 = xa_be_x64_emit(vec![11, 7, 8], __th_13);
            let __th_15 = xa_be_x64_emit(vec![12, 1, 1], __th_14);
            let __th_16 = xa_be_x64_emit(vec![5, "ne", lq], __th_15);
            let __th_17 = xa_be_x64_emit(vec![0, lbt], __th_16);
            let __th_18 = xa_be_x64_emit(vec![31, 2, 7], __th_17);
            let __th_19 = xa_be_x64_emit(vec![5, "e", ldn], __th_18);
            let __th_20 = xa_be_x64_emit(vec![0, lb], __th_19);
            let __th_21 = xa_be_x64_emit(vec![38, 11, 6, 0], __th_20);
            let __th_22 = xa_be_x64_emit(vec![39, 7, 0, 11], __th_21);
            let __th_23 = xa_be_x64_emit(vec![11, 6, 1], __th_22);
            let __th_24 = xa_be_x64_emit(vec![11, 7, 1], __th_23);
            let __th_25 = xa_be_x64_emit(vec![12, 2, 1], __th_24);
            let __th_26 = xa_be_x64_emit(vec![5, "ne", lb], __th_25);
            let __th_27 = xa_be_x64_emit(vec![7, ldn], __th_26);
            let __th_28 = xa_be_x64_emit(vec![0, lrep], __th_27);
            let __th_29 = xa_be_x64_emit(vec![35, 1, 3], __th_28);
            let __th_30 = xa_be_x64_emit(vec![55], __th_29);
            let __th_31 = xa_be_x64_emit(vec![31, 2, 7], __th_30);
            let __th_32 = xa_be_x64_emit(vec![5, "e", ldn], __th_31);
            let __th_33 = xa_be_x64_emit(vec![1, 1, 2], __th_32);
            let __th_34 = xa_be_x64_emit(vec![54], __th_33);
            xa_be_x64_emit(vec![0, ldn], __th_34)
        }
    } else if (opstr == "l.memset") {
        let lqw_r = xa_be_x64_new_lbl(".Lmsqw_", st);
        let lqw = head(lqw_r);
        let ltl_r = xa_be_x64_new_lbl(".Lmstl_", tail(lqw_r));
        let ltl = head(ltl_r);
        let lb_r = xa_be_x64_new_lbl(".Lmset_", tail(ltl_r));
        let lb = head(lb_r);
        let ldn_r = xa_be_x64_new_lbl(".Lmsdn_", tail(lb_r));
        let ldn = head(ldn_r);
        let __th_1 = tail(ldn_r);
        let __th_2 = xa_be_x64_emit_fixed_args_setup(args, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 2, 2], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "le", ldn], __th_3);
        let __th_5 = xa_be_x64_emit(vec![10, 2, 8], __th_4);
        let __th_6 = xa_be_x64_emit(vec![5, "l", ltl], __th_5);
        let __th_7 = xa_be_x64_emit(vec![31, 6, 255], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, 0, 72340172838076673], __th_7);
        let __th_9 = xa_be_x64_emit(vec![37, 0, 6], __th_8);
        let __th_10 = xa_be_x64_emit(vec![0, lqw], __th_9);
        let __th_11 = xa_be_x64_emit(vec![3, 7, 0, 0], __th_10);
        let __th_12 = xa_be_x64_emit(vec![11, 7, 8], __th_11);
        let __th_13 = xa_be_x64_emit(vec![12, 2, 8], __th_12);
        let __th_14 = xa_be_x64_emit(vec![10, 2, 8], __th_13);
        let __th_15 = xa_be_x64_emit(vec![5, "ge", lqw], __th_14);
        let __th_16 = xa_be_x64_emit(vec![0, ltl], __th_15);
        let __th_17 = xa_be_x64_emit(vec![28, 2, 2], __th_16);
        let __th_18 = xa_be_x64_emit(vec![5, "e", ldn], __th_17);
        let __th_19 = xa_be_x64_emit(vec![0, lb], __th_18);
        let __th_20 = xa_be_x64_emit(vec![39, 7, 0, 6], __th_19);
        let __th_21 = xa_be_x64_emit(vec![11, 7, 1], __th_20);
        let __th_22 = xa_be_x64_emit(vec![12, 2, 1], __th_21);
        let __th_23 = xa_be_x64_emit(vec![5, "ne", lb], __th_22);
        xa_be_x64_emit(vec![0, ldn], __th_23)
    } else if (opstr == "l.fadd") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex((if al_truthy(f32_p) { 118 } else { 86 }), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(f32_p) { "f32" } else { "f64" }), None, None)
    } else if (opstr == "l.fsub") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(87, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(f32_p) { "f32" } else { "f64" }), f32_p, None)
    } else if (opstr == "l.fmul") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex((if al_truthy(f32_p) { 119 } else { 88 }), d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(f32_p) { "f32" } else { "f64" }), None, None)
    } else if (opstr == "l.fdiv") {
        let f32_p = (d0_ty.to_string() == "f32");
        xa_be_x64_emit_xmm_binop_ex(89, d0_xloc, nth(0, args), nth(1, args), loc_map, vmap, fr, data_map, st, (if al_truthy(f32_p) { "f32" } else { "f64" }), f32_p, None)
    } else if (opstr == "l.fsqrt") {
        let f32_p = (d0_ty.to_string() == "f32");
        let ety = (if al_truthy(f32_p) { "f32" } else { "f64" });
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) } else { st });
        let s1 = xa_be_x64_load_op_xmm_typed(head(args), ety, tx, loc_map, vmap, fr, data_map, s0);
        let s2 = (if al_truthy(f32_p) { xa_be_x64_emit(vec![116, tx, tx], s1) } else { s1 });
        let s3 = xa_be_x64_emit(vec![90, tx, tx], s2);
        let s4 = (if al_truthy(f32_p) { xa_be_x64_emit(vec![117, tx, tx], s3) } else { s3 });
        let s5 = xa_be_x64_store_xmm(d0_xloc, tx, fr, s4);
        if (dx < 0) {
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s5)
        } else {
            s5
        }
    } else if (opstr == "l.fma") {
        xa_be_x64_emit_fma(d0_xloc, d0_ty, nth(0, args), nth(1, args), nth(2, args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.fcmp") {
        xa_be_x64_emit_fcmp(d0_xloc, args, valtbl, loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.cvt.i64.f64") {
        let dx = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if (dx >= 0) { dx } else { 11 });
        let tx = xa_be_x64_pick_xmm_temp(None);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), __th_1);
            let __th_3 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![93, r_d, tx], __th_3);
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), __th_4)
        };
        xa_be_x64_store_gpr(d0_xloc, r_d, s0)
    } else if (opstr == "l.cvt.f64.i64") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![92, tx, 11], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        } else {
            s1
        }
    } else if (opstr == "l.cvt.f32.f64") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![117, tx, tx], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        } else {
            s1
        }
    } else if (opstr == "l.cvt.f64.f32") {
        let dx = xa_be_x64_op_xmm_id(d0_xloc);
        let tx = (if (dx >= 0) { dx } else { xa_be_x64_pick_xmm_temp(None) });
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let s0 = (if (dx < 0) { xa_be_x64_emit(xa_be_x64_xmm_save_ins(fr, 5, tmp0, tx), st) } else { st });
        let s1 = {
            let __th_1 = s0;
            let __th_2 = xa_be_x64_load_op_xmm(head(args), tx, loc_map, vmap, fr, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![116, tx, tx], __th_2);
            xa_be_x64_store_xmm(d0_xloc, tx, fr, __th_3)
        };
        if (dx < 0) {
            xa_be_x64_emit(xa_be_x64_xmm_rest_ins(fr, tx, 5, tmp0), s1)
        } else {
            s1
        }
    } else if (opstr == "l.popcnt") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let dty = d0_ty.to_string();
        let s0 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, st);
        let s1 = (if (dty == "i8") { xa_be_x64_emit(vec![31, 11, 255], s0) } else { (if (dty == "i16") { xa_be_x64_emit(vec![31, 11, 65535], s0) } else { (if (dty == "i32") { xa_be_x64_emit(vec![56, 11, 11], s0) } else { s0 }) }) });
        let __th_1 = s1;
        let __th_2 = xa_be_x64_emit(vec![69, r_d, 11], __th_1);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
    } else if (opstr == "l.ctz") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let lzero_r = xa_be_x64_new_lbl(".Lctz0_", st);
        let lzero = head(lzero_r);
        let ldn_r = xa_be_x64_new_lbl(".Lctzd_", tail(lzero_r));
        let ldn = head(ldn_r);
        let __th_1 = tail(ldn_r);
        let __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![28, 11, 11], __th_2);
        let __th_4 = xa_be_x64_emit(vec![5, "e", lzero], __th_3);
        let __th_5 = xa_be_x64_emit(vec![78, r_d, 11], __th_4);
        let __th_6 = xa_be_x64_emit(vec![7, ldn], __th_5);
        let __th_7 = xa_be_x64_emit(vec![0, lzero], __th_6);
        let __th_8 = xa_be_x64_emit(vec![4, r_d, 64], __th_7);
        let __th_9 = xa_be_x64_emit(vec![0, ldn], __th_8);
        xa_be_x64_store_gpr(d0_xloc, r_d, __th_9)
    } else if (opstr == "l.clz") {
        xa_be_x64_emit_clz_clean(d0_xloc, head(args), loc_map, vmap, fr, data_map, st)
    } else if (opstr == "l.bswap") {
        let r_d = (if (xa_be_x64_op_gpr_id(d0_xloc) >= 0) { xa_be_x64_op_gpr_id(d0_xloc) } else { 11 });
        let t0 = xa_be_x64_pick_gpr_temp(vec![r_d]);
        let tmp0 = xa_be_x64_fr_tmp0(fr);
        let dty = d0_ty.to_string();
        if (dty == "i8") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_wrap_reg_width(r_d, "i8", true, __th_2);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_3)
        } else if (dty == "i16") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![138, r_d], __th_2);
            let __th_4 = xa_be_x64_emit(vec![35, r_d, 16], __th_3);
            let __th_5 = xa_be_x64_wrap_reg_width(r_d, "i16", true, __th_4);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_5)
        } else if (dty == "i32") {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![138, r_d], __th_2);
            let __th_4 = xa_be_x64_wrap_reg_width(r_d, "i32", true, __th_3);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_4)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(head(args), r_d, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_emit(vec![1, t0, r_d], __th_3);
            let __th_5 = xa_be_x64_emit(vec![138, t0], __th_4);
            let __th_6 = xa_be_x64_emit(vec![34, t0, 32], __th_5);
            let __th_7 = xa_be_x64_emit(vec![35, r_d, 32], __th_6);
            let __th_8 = xa_be_x64_emit(vec![138, r_d], __th_7);
            let __th_9 = xa_be_x64_emit(vec![25, r_d, t0], __th_8);
            let __th_10 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_9);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_10)
        }
    } else if (opstr == "l.rotr32") {
        let dg = xa_be_x64_op_gpr_id(d0_xloc);
        let r_d = (if ((dg >= 0) && (!(dg == 1))) { dg } else { 11 });
        let dty = d0_ty.to_string();
        let wrap_ty = (if (dty == "i32") { "i32" } else { "i64" });
        if al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) {
            let ri = (if (dg >= 0) { dg } else { 11 });
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), ri, loc_map, vmap, fr, None, data_map, __th_1);
            let __th_3 = xa_be_x64_emit(vec![137, ri, al_mod(xa_air_v_op_arg1(nth(1, args)), 32)], __th_2);
            let __th_4 = xa_be_x64_wrap_reg_width(ri, wrap_ty, true, __th_3);
            xa_be_x64_store_gpr(d0_xloc, ri, __th_4)
        } else {
            let a_xloc = if al_eq(xa_air_v_op_tag(nth(0, args)), sym("var")) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(0, args)), loc_map, vmap, fr)
            } else {
                None
            };
            let b_xloc = if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) {
                xa_be_x64_vreg_loc(xa_air_v_op_arg1(nth(1, args)), loc_map, vmap, fr)
            } else {
                None
            };
            let ag = (if a_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(a_xloc) });
            let bg = (if b_xloc.is_none() { -1 } else { xa_be_x64_op_gpr_id(b_xloc) });
            let f0 = (if (bg >= 0) { vec![r_d, 1, bg] } else { vec![r_d, 1] });
            let forb = (if (ag >= 0) { cons(ag, f0) } else { f0 });
            let t0 = xa_be_x64_pick_gpr_temp(forb);
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let tmp1 = xa_be_x64_fr_tmp1(fr);
            let need_save_rcx = (!(dg == 1));
            let s0 = xa_be_x64_emit(vec![3, 5, tmp0, t0], st);
            let s1 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![3, 5, tmp1, 1], s0) } else { s0 });
            let s2 = {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_load_op_gpr(nth(0, args), t0, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![56, t0, t0], __th_2);
                let __th_4 = xa_be_x64_load_op_gpr(nth(1, args), 1, loc_map, vmap, fr, None, data_map, __th_3);
                let __th_5 = xa_be_x64_emit(vec![31, 1, 31], __th_4);
                let __th_6 = xa_be_x64_emit(vec![1, r_d, t0], __th_5);
                let __th_7 = xa_be_x64_emit(vec![58, r_d], __th_6);
                let __th_8 = xa_be_x64_emit(vec![61, 1], __th_7);
                let __th_9 = xa_be_x64_emit(vec![11, 1, 32], __th_8);
                let __th_10 = xa_be_x64_emit(vec![31, 1, 31], __th_9);
                let __th_11 = xa_be_x64_emit(vec![57, t0], __th_10);
                let __th_12 = xa_be_x64_emit(vec![56, t0, t0], __th_11);
                let __th_13 = xa_be_x64_emit(vec![25, r_d, t0], __th_12);
                xa_be_x64_wrap_reg_width(r_d, wrap_ty, true, __th_13)
            };
            let s3 = (if al_truthy(need_save_rcx) { xa_be_x64_emit(vec![2, 1, 5, tmp1], s2) } else { s2 });
            let __th_1 = s3;
            let __th_2 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_1);
            xa_be_x64_store_gpr(d0_xloc, r_d, __th_2)
        }
    } else if (opstr == "l.cycles") {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit(vec![68], __th_1);
        let __th_3 = xa_be_x64_emit(vec![34, 2, 32], __th_2);
        let __th_4 = xa_be_x64_emit(vec![25, 0, 2], __th_3);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_4)
    } else if (opstr == "l.cpu.has") {
        xa_be_x64_emit_cpu_has(d0_xloc, args, fr, st)
    } else if (opstr == "l.sys") {
        let sys_regs = vec!["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"];
        let a0 = head(args);
        let sys_args = if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")) {
            {
                let sname = string_downcase(xa_air_v_op_arg1(a0));
                let snum = xa_be_x64_sys_num(sname);
                if snum.is_none() {
                    panic!("{}", concat("Unknown Linux x86-64 syscall name in l.sys: ", sname));
                } else {
                    cons(vec![sym("imm-i"), snum], tail(args))
                }
            }
        } else {
            args
        };
        let sp = xa_be_x64_mv_reg_pairs_typed(sys_args, sys_regs, None, loc_map, vmap, None, None);
        let movs = (if head(sp).is_none() { None } else { xa_air_ra_resolve_parcopy(head(sp), "r11") });
        let __th_1 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            panic!("{}", concat("Syscall parcopy error: ", nth(1, movs)))
        } else {
            xa_be_x64_emit_parcopy_movs(movs, fr, st)
        };
        let __th_2 = xa_be_x64_load_imm_typed_args(tail(sp), loc_map, vmap, fr, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![53], __th_2);
        xa_be_x64_store_gpr(d0_xloc, 0, __th_3)
    } else if (opstr == "l.fence") {
        let ord = {
            let h = xa_air_v_get_attr(xa_air_inst_attrs(ins), "ord");
            if h.is_none() {
                "sc"
            } else {
                tail(h).to_string()
            }
        };
        if ((ord == "sc") || (ord == "acqrel")) {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![4, 11, 0], __th_1);
            xa_be_x64_emit(vec![73, 5, xa_be_x64_fr_tmp2(fr), 11], __th_2)
        } else {
            st
        }
    } else if (opstr == "l.spin-hint") {
        xa_be_x64_emit(vec![75], st)
    } else if ((opstr == "l.xchg") || (opstr == "l.xadd")) {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)).to_string() } else { d0_ty.to_string() });
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        if ((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")) {
            xa_be_x64_emit_sub64_atomic((if (opstr == "l.xchg") { "xchg" } else { "xadd" }), mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        } else {
            let op_base = nth(0, rem);
            let op_off = nth(1, rem);
            let op_val = nth(2, rem);
            let dg = xa_be_x64_op_gpr_id(d0_xloc);
            let t0 = (if (dg >= 0) { dg } else { xa_be_x64_pick_gpr_temp(None) });
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let lck_op = (if (opstr == "l.xchg") { 73 } else { 72 });
            let s0 = (if (dg < 0) { xa_be_x64_emit(vec![3, 5, tmp0, t0], st) } else { st });
            let s1 = {
                let __th_1 = s0;
                let __th_2 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(op_val, t0, loc_map, vmap, fr, None, data_map, __th_2);
                let __th_4 = xa_be_x64_emit(vec![lck_op, 11, 0, t0], __th_3);
                xa_be_x64_store_gpr(d0_xloc, t0, __th_4)
            };
            if (dg < 0) {
                xa_be_x64_emit(vec![2, t0, 5, tmp0], s1)
            } else {
                s1
            }
        }
    } else if (opstr == "l.cas") {
        let has_ty = (pairp(args) && al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")));
        let mty = (if al_truthy(has_ty) { xa_air_v_op_arg1(head(args)).to_string() } else { d0_ty.to_string() });
        let rem = (if al_truthy(has_ty) { tail(args) } else { args });
        if ((mty == "b1") || (mty == "i8") || (mty == "i16") || (mty == "i32") || (mty == "f32")) {
            xa_be_x64_emit_sub64_atomic("cas", mty, dsts, rem, loc_map, vmap, fr, data_map, st)
        } else {
            let op_base = nth(0, rem);
            let op_off = nth(1, rem);
            let op_old = nth(2, rem);
            let op_new = nth(3, rem);
            let og = if al_eq(xa_air_v_op_tag(op_old), sym("var")) {
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_old), loc_map, vmap, fr))
            } else {
                -1
            };
            let t0 = xa_be_x64_pick_gpr_temp((if (og >= 0) { vec![0, og] } else { vec![0] }));
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let s1 = {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
                let __th_3 = xa_be_x64_emit_addr_add(11, op_base, op_off, loc_map, vmap, fr, data_map, __th_2);
                let __th_4 = xa_be_x64_load_op_gpr(op_new, t0, loc_map, vmap, fr, None, data_map, __th_3);
                let __th_5 = xa_be_x64_load_op_gpr(op_old, 0, loc_map, vmap, fr, None, data_map, __th_4);
                let __th_6 = xa_be_x64_emit(vec![74, 11, 0, t0], __th_5);
                let __th_7 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_6);
                xa_be_x64_store_gpr(d0_xloc, 0, __th_7)
            };
            if (xa_list_len(dsts) >= 2) {
                let d1_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(nth(1, dsts)), loc_map, vmap, fr);
                let d1g = xa_be_x64_op_gpr_id(d1_xloc);
                if (d1g >= 0) {
                    let __th_1 = s1;
                    let __th_2 = xa_be_x64_emit(vec![140, "e", d1g], __th_1);
                    xa_be_x64_emit(vec![141, d1g], __th_2)
                } else {
                    let __th_1 = s1;
                    let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![140, "e", t0], __th_2);
                    let __th_4 = xa_be_x64_emit(vec![141, t0], __th_3);
                    let __th_5 = xa_be_x64_store_gpr(d1_xloc, t0, __th_4);
                    xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5)
                }
            } else {
                s1
            }
        }
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_x64: ", opstr));
    }
}

/// Map a symbolic Linux x86-64 syscall name (read, mmap, statx, close_range, etc.) to its ABI syscall number.
pub fn xa_be_x64_sys_num(sname: Val) -> Val {
    if (sname == "read") {
        0
    } else if (sname == "write") {
        1
    } else if (sname == "open") {
        2
    } else if (sname == "close") {
        3
    } else if (sname == "stat") {
        4
    } else if (sname == "fstat") {
        5
    } else if (sname == "lstat") {
        6
    } else if (sname == "poll") {
        7
    } else if (sname == "lseek") {
        8
    } else if (sname == "mmap") {
        9
    } else if (sname == "mprotect") {
        10
    } else if (sname == "munmap") {
        11
    } else if (sname == "brk") {
        12
    } else if (sname == "rt_sigaction") {
        13
    } else if (sname == "ioctl") {
        16
    } else if (sname == "pread64") {
        17
    } else if (sname == "pwrite64") {
        18
    } else if (sname == "pipe") {
        22
    } else if (sname == "sched_yield") {
        24
    } else if (sname == "dup") {
        32
    } else if (sname == "dup2") {
        33
    } else if (sname == "nanosleep") {
        35
    } else if (sname == "getpid") {
        39
    } else if (sname == "socket") {
        41
    } else if (sname == "connect") {
        42
    } else if (sname == "accept") {
        43
    } else if (sname == "sendto") {
        44
    } else if (sname == "recvfrom") {
        45
    } else if (sname == "shutdown") {
        48
    } else if (sname == "bind") {
        49
    } else if (sname == "listen") {
        50
    } else if (sname == "setsockopt") {
        54
    } else if (sname == "getsockopt") {
        55
    } else if (sname == "clone") {
        56
    } else if (sname == "fork") {
        57
    } else if (sname == "execve") {
        59
    } else if (sname == "exit") {
        60
    } else if (sname == "wait4") {
        61
    } else if (sname == "kill") {
        62
    } else if (sname == "fcntl") {
        72
    } else if (sname == "flock") {
        73
    } else if (sname == "fsync") {
        74
    } else if (sname == "fdatasync") {
        75
    } else if (sname == "ftruncate") {
        77
    } else if (sname == "getcwd") {
        79
    } else if (sname == "chdir") {
        80
    } else if (sname == "rename") {
        82
    } else if (sname == "mkdir") {
        83
    } else if (sname == "rmdir") {
        84
    } else if (sname == "unlink") {
        87
    } else if (sname == "readlink") {
        89
    } else if (sname == "chmod") {
        90
    } else if (sname == "fchmod") {
        91
    } else if (sname == "umask") {
        95
    } else if (sname == "getrlimit") {
        97
    } else if (sname == "getuid") {
        102
    } else if (sname == "getgid") {
        104
    } else if (sname == "geteuid") {
        107
    } else if (sname == "getegid") {
        108
    } else if (sname == "getppid") {
        110
    } else if (sname == "prctl") {
        157
    } else if (sname == "arch_prctl") {
        158
    } else if (sname == "gettid") {
        186
    } else if (sname == "futex") {
        202
    } else if (sname == "getdents64") {
        217
    } else if (sname == "clock_gettime") {
        228
    } else if (sname == "exit_group") {
        231
    } else if (sname == "openat") {
        257
    } else if (sname == "mkdirat") {
        258
    } else if (sname == "newfstatat") {
        262
    } else if (sname == "unlinkat") {
        263
    } else if (sname == "renameat") {
        264
    } else if (sname == "readlinkat") {
        267
    } else if (sname == "fchmodat") {
        268
    } else if (sname == "ppoll") {
        271
    } else if (sname == "accept4") {
        288
    } else if (sname == "dup3") {
        292
    } else if (sname == "pipe2") {
        293
    } else if (sname == "prlimit64") {
        302
    } else if (sname == "renameat2") {
        316
    } else if (sname == "seccomp") {
        317
    } else if (sname == "getrandom") {
        318
    } else if (sname == "statx") {
        332
    } else if (sname == "close_range") {
        436
    } else {
        None
    }
}

/// Exact hardware FMA (via rt_has_avx2_fma) + clean scalar fallback
pub fn xa_be_x64_emit_fma(dst_xloc: Val, d0_ty: Val, op_a: Val, op_b: Val, op_c: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let ety = (if (d0_ty.to_string() == "f32") { "f32" } else { "f64" });
    xa_be_x64_emit_hw_fma_core(None, ety, dst_xloc, op_a, op_b, op_c, loc_map, vmap, fr, data_map, st)
}

/// Collect (dst-param-loc . src-arg-loc) parallel-copy pairs for variable arguments on a block edge; 32-byte vector
/// params move as "ymmN" register pairs (all 256 bits), never through 16-byte slots.
pub fn xa_be_x64_bref_var_pairs(bparams: Val, arg_ops: Val, vmap: Val, loc_map: Val, vrep_m: Val, acc: Val) -> Val {
    if (bparams.is_none() || arg_ops.is_none()) {
        reverse(acc)
    } else {
        let p = head(bparams);
        let aop = head(arg_ops);
        if (!(al_eq(xa_air_v_op_tag(aop), sym("var")))) {
            xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
        } else {
            let dvid = vmap.get(xa_air_v_param_name(p));
            let svid = vmap.get(xa_air_v_op_arg1(aop));
            if (dvid.is_none() || svid.is_none()) {
                xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
            } else {
                let dloc = loc_map.get(dvid);
                let sloc = loc_map.get(svid);
                if (dloc.is_none() || sloc.is_none()) {
                    xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, acc)
                } else if (xa_be_x64_v_bytes(xa_air_v_param_type(p)) > 16) {
                    xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(cons(xa_be_x64_ymm_loc(dloc), xa_be_x64_ymm_loc(sloc)), acc))
                } else {
                    xa_be_x64_bref_var_pairs(tail(bparams), tail(arg_ops), vmap, loc_map, vrep_m, cons(
                        cons(xa_air_ra_parcopy_tag_loc(dvid, dloc, vrep_m), xa_air_ra_parcopy_tag_loc(svid, sloc, vrep_m)),
                        acc
                    ))
                }
            }
        }
    }
}

/// Whether any edge-copy pair moves a 256-bit "ymmN" register location.
pub fn xa_be_x64_pairs_have_ymm_p(pairs: Val) -> Val {
    if pairs.is_none() {
        None
    } else if ((xa_be_x64_ymm_id(head(head(pairs))) >= 0) || (xa_be_x64_ymm_id(tail(head(pairs))) >= 0)) {
        true
    } else {
        xa_be_x64_pairs_have_ymm_p(tail(pairs))
    }
}

/// Rename every "xmmN" register location of an edge holding a 256-bit copy to "ymmN", so the parallel-copy
/// scheduler sees one name per physical register (its dependency order compares names) and register moves copy
/// all 256 bits; a narrower value moving to or from a slot keeps its XMM width (see `xa-be-x64-mov-xloc`).
pub fn xa_be_x64_pairs_widen(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let p = head(pairs);
        let d = head(p);
        let s = tail(p);
        let d1 = (if (xa_be_x64_xmm_id(d) >= 0) { concat("ymm", xa_be_x64_xmm_id(d).to_string()) } else { d });
        let s1 = (if (xa_be_x64_xmm_id(s) >= 0) { concat("ymm", xa_be_x64_xmm_id(s).to_string()) } else { s });
        xa_be_x64_pairs_widen(tail(pairs), cons(cons(d1, s1), acc))
    }
}

/// Resolve SSA block-argument variable transfers on an outgoing edge into a cycle-free move list.
pub fn xa_be_x64_bref_edge_movs(bref: Val, air_fn: Val, ctx: Val) -> Val {
    let bname = xa_air_v_op_arg1(bref);
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        None
    } else {
        let dst_bid = (al_at(ctx, 7)).get(bname);
        let dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid);
        let loc_map = al_at(ctx, 2);
        let vmap = al_at(ctx, 3);
        let vrep_m = xa_be_x64_fr_vrep_m(al_at(ctx, 4));
        let pairs0 = xa_be_x64_bref_var_pairs(xa_air_blk_params(dblk), bargs, vmap, loc_map, vrep_m, None);
        let pairs = if al_truthy(xa_be_x64_pairs_have_ymm_p(pairs0)) {
            xa_be_x64_pairs_widen(pairs0, None)
        } else {
            pairs0
        };
        if pairs.is_none() {
            None
        } else {
            let movs = xa_air_ra_resolve_parcopy(pairs, "r11");
            if (pairp(movs) && al_eq(head(movs), sym("err"))) {
                panic!("{}", concat("Edge parcopy error: ", nth(1, movs)));
            } else {
                movs
            }
        }
    }
}

/// Materialize constant block arguments into their target block-parameter locations on an outgoing edge.
pub fn xa_be_x64_const_edge_args(bparams: Val, arg_ops: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if (bparams.is_none() || arg_ops.is_none()) {
        st
    } else {
        let p = head(bparams);
        let aop = head(arg_ops);
        if al_eq(xa_air_v_op_tag(aop), sym("var")) {
            xa_be_x64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, st)
        } else {
            let ploc = xa_be_x64_vreg_loc(xa_air_v_param_name(p), loc_map, vmap, fr);
            let box_p = xa_air_v_type_is_p(xa_air_v_param_type(p), "val");
            xa_be_x64_const_edge_args(tail(bparams), tail(arg_ops), loc_map, vmap, fr, data_map, xa_be_x64_move_op_to_xloc(ploc, aop, loc_map, vmap, fr, box_p, data_map, st))
        }
    }
}

/// Return true if a block reference passes any non-variable (constant) edge argument.
pub fn xa_be_x64_edge_has_const_p(arg_ops: Val) -> Val {
    if arg_ops.is_none() {
        None
    } else if (!(al_eq(xa_air_v_op_tag(head(arg_ops)), sym("var")))) {
        true
    } else {
        xa_be_x64_edge_has_const_p(tail(arg_ops))
    }
}

/// Check whether branching to a block reference requires emitting any variable or constant edge copies.
pub fn xa_be_x64_bref_has_copies_p(bref: Val, air_fn: Val, ctx: Val) -> Val {
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        None
    } else {
        al_or(xa_be_x64_edge_has_const_p(bargs), || pairp(xa_be_x64_bref_edge_movs(bref, air_fn, ctx)))
    }
}

/// Emit pre-resolved variable parcopy moves followed by constant argument materializations for an edge.
pub fn xa_be_x64_emit_edge_copies_movs(movs: Val, bref: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let bname = xa_air_v_op_arg1(bref);
    let bargs = xa_air_v_op_arg2(bref);
    let bmap = al_at(ctx, 7);
    let dst_bid = bmap.get(bname);
    let fr = al_at(ctx, 4);
    let st1 = xa_be_x64_emit_parcopy_movs(movs, fr, st);
    let dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid);
    xa_be_x64_const_edge_args(xa_air_blk_params(dblk), bargs, al_at(ctx, 2), al_at(ctx, 3), fr, al_at(ctx, 1), st1)
}

/// Resolve and emit all variable and constant SSA block-argument transfers for one CFG edge.
pub fn xa_be_x64_emit_edge_copies(src_bid: Val, bref: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    xa_be_x64_emit_edge_copies_movs(xa_be_x64_bref_edge_movs(bref, air_fn, ctx), bref, air_fn, ctx, st)
}

/// Emit edge copies for a block reference and jump to its label unless it falls through to next-bid.
pub fn xa_be_x64_emit_jump_to_bref(src_bid: Val, bref0: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let bjoin_m = al_at(ctx, 9);
    let bref = (if bjoin_m.is_none() { bref0 } else { xa_be_x64_resolve_bref(bref0, bjoin_m, 6) });
    let bname = xa_air_v_op_arg1(bref);
    let dst_bid = (al_at(ctx, 7)).get(bname);
    let dst_lbl = (al_at(ctx, 6)).get(dst_bid);
    let st1 = xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, st);
    if ((!next_bid.is_none()) && (dst_bid == next_bid)) {
        st1
    } else {
        xa_be_x64_emit(vec![7, dst_lbl], st1)
    }
}

/// Materialize immediate arguments (with per-item boxing and f32/f64 typing) into target GPR/XMM regs.
pub fn xa_be_x64_load_imm_typed_args(items: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else {
        let it = head(items);
        let rname = nth(0, it);
        let op = nth(1, it);
        let box_p = nth(2, it);
        let ety = nth(3, it);
        let gid = xa_be_x64_gpr_id(rname);
        if (gid >= 0) {
            xa_be_x64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_x64_load_const_reg(op, gid, box_p, data_map, st))
        } else {
            let xid = xa_be_x64_xmm_id(rname);
            xa_be_x64_load_imm_typed_args(tail(items), loc_map, vmap, fr, data_map, xa_be_x64_load_op_xmm_typed(op, ety, xid, loc_map, vmap, fr, data_map, st))
        }
    }
}

/// Split `ret` operands into GPR return items and FP/SIMD return items while preserving vector types.
pub fn xa_be_x64_partition_ret_args(args: Val, rets: Val, valtbl: Val, gacc: Val, facc: Val) -> Val {
    if args.is_none() {
        cons(reverse(gacc), reverse(facc))
    } else {
        let op = head(args);
        let rty0 = (if pairp(rets) { head(rets) } else { xa_air_v_op_type(op, valtbl) });
        let rty = (if rty0.is_none() { None } else { (if pairp(rty0) { rty0 } else { rty0.to_string() }) });
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if rty.is_none() { "val" } else { rty })));
        let fp_or_simd = (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd")));
        let item = cons(op, rty);
        let nrets = (if pairp(rets) { tail(rets) } else { None });
        if al_truthy(fp_or_simd) {
            xa_be_x64_partition_ret_args(tail(args), nrets, valtbl, gacc, cons(item, facc))
        } else {
            xa_be_x64_partition_ret_args(tail(args), nrets, valtbl, cons(item, gacc), facc)
        }
    }
}

/// Separate typed operands into register parcopy pairs (for vregs) and immediate load descriptors.
pub fn xa_be_x64_typed_reg_pairs(items: Val, regs: Val, rk_simd_p: Val, vmap: Val, loc_map: Val, reg_acc: Val, imm_acc: Val) -> Val {
    if (items.is_none() || regs.is_none()) {
        cons(reverse(reg_acc), reverse(imm_acc))
    } else {
        let it = head(items);
        let op = head(it);
        let rty = tail(it);
        let rname = head(regs);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if rty.is_none() { "val" } else { rty })));
        let simd_p = (if al_truthy(rk_simd_p) { al_eq(rk, sym("simd")) } else { None });
        let box_p = (rty.to_string() == "val");
        if al_eq(xa_air_v_op_tag(op), sym("var")) {
            let loc0 = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
            let loc = if (al_truthy(simd_p) && al_truthy(xa_air_ra_raw_slot_p(loc0))) {
                vec![sym("simd-slot"), nth(1, loc0)]
            } else {
                loc0
            };
            xa_be_x64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, cons(cons(rname, loc), reg_acc), imm_acc)
        } else {
            xa_be_x64_typed_reg_pairs(tail(items), tail(regs), rk_simd_p, vmap, loc_map, reg_acc, cons(vec![rname, op, box_p, rty], imm_acc))
        }
    }
}

/// Store multi-value GPR return values at indices 4..7 into thread-context mv-roots (gs:[232..256]).
pub fn xa_be_x64_store_mv_extra_typed(items: Val, idx: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if items.is_none() {
        st
    } else if (idx < 4) {
        xa_be_x64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, st)
    } else if (!al_truthy(xa_be_x64_mv_off_ok_p(idx))) {
        panic!("{}", concat("x64 MV return overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else {
        let it = head(items);
        let op = head(it);
        let box_p = (tail(it).to_string() == "val");
        let gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))));
        xa_be_x64_store_mv_extra_typed(tail(items), al_wrap((idx + 1)), loc_map, vmap, fr, data_map, {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(op, 11, loc_map, vmap, fr, box_p, data_map, __th_1);
            xa_be_x64_emit(vec![71, gs_off, 11], __th_2)
        })
    }
}

/// Lower `ret`: populate xmm0..xmm7 and GPR return lanes (setting gs:[216]/gs:[224] for MV returns
/// or clearing gs:[224] for single returns), run profiler exit + epilogue, and emit `ret`.
pub fn xa_be_x64_emit_ret(args: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let part = xa_be_x64_partition_ret_args(args, xa_air_fn_rets(air_fn), valtbl, None, None);
    let gpr_items = head(part);
    let fp_items = tail(part);
    let _fp_chk = if al_truthy(xa_be_x64_fp_ret_count_ok_p(xa_list_len(fp_items))) {
        None
    } else {
        panic!("{}", concat("x64 ret FP overflow: max 8 FP/SIMD return regs, got ", xa_list_len(fp_items).to_string()))
    };
    let tfp = vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"];
    let fp_sp = if fp_items.is_none() {
        cons(None, None)
    } else {
        xa_be_x64_typed_reg_pairs(fp_items, tfp, true, vmap, loc_map, None, None)
    };
    let fp_movs = (if head(fp_sp).is_none() { None } else { xa_air_ra_resolve_parcopy(head(fp_sp), "r11") });
    let st_fp = if (pairp(fp_movs) && al_eq(head(fp_movs), sym("err"))) {
        panic!("{}", concat("Ret FP parcopy error: ", nth(1, fp_movs)))
    } else {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_parcopy_movs(fp_movs, fr, __th_1);
            xa_be_x64_load_imm_typed_args(tail(fp_sp), loc_map, vmap, fr, data_map, __th_2)
        }
    };
    let ng = xa_list_len(gpr_items);
    if (ng == 0) {
        let __th_1 = st_fp;
        let __th_2 = xa_be_x64_emit(vec![4, 0, 7], __th_1);
        let __th_3 = xa_be_x64_emit(vec![150, 224, 0], __th_2);
        let __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3);
        let __th_5 = xa_be_x64_emit_epilogue(fr, __th_4);
        xa_be_x64_emit(vec![21], __th_5)
    } else if (ng == 1) {
        let it0 = head(gpr_items);
        let a0 = head(it0);
        let box0 = (tail(it0).to_string() == "val");
        let __th_1 = st_fp;
        let __th_2 = xa_be_x64_load_op_gpr(a0, 0, loc_map, vmap, fr, box0, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![150, 224, 0], __th_2);
        let __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3);
        let __th_5 = xa_be_x64_emit_epilogue(fr, __th_4);
        xa_be_x64_emit(vec![21], __th_5)
    } else {
        let st1 = xa_be_x64_store_mv_extra_typed(gpr_items, 0, loc_map, vmap, fr, data_map, st_fp);
        let mv_pairs = xa_be_x64_typed_reg_pairs(gpr_items, vec!["rax", "rdx", "rcx", "r8"], None, vmap, loc_map, None, None);
        let reg_pairs = head(mv_pairs);
        let imm_items = tail(mv_pairs);
        let movs = (if reg_pairs.is_none() { None } else { xa_air_ra_resolve_parcopy(reg_pairs, "r11") });
        let st2 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
            panic!("{}", concat("Ret MV parcopy error: ", nth(1, movs)))
        } else {
            xa_be_x64_emit_parcopy_movs(movs, fr, st1)
        };
        let st3 = xa_be_x64_load_imm_typed_args(imm_items, loc_map, vmap, fr, data_map, st2);
        let frameless_p = xa_be_x64_fr_frameless_p(fr);
        let st4 = {
            let __th_1 = st3;
            let __th_2 = xa_be_x64_emit(vec![4, 11, ng], __th_1);
            let __th_3 = xa_be_x64_emit(vec![71, 216, 11], __th_2);
            let __th_4 = xa_be_x64_emit((if al_truthy(frameless_p) { vec![14, 11, 4, 8] } else { vec![14, 11, 5, 16] }), __th_3);
            xa_be_x64_emit(vec![71, 224, 11], __th_4)
        };
        let __th_1 = st4;
        let __th_2 = xa_be_x64_emit_prof_exit(fr, __th_1);
        let __th_3 = xa_be_x64_emit_epilogue(fr, __th_2);
        xa_be_x64_emit(vec![21], __th_3)
    }
}

/// Store extra multi-value catch-ret operands (index >= 4) into thread-context mv-roots (gs:[232..256]).
pub fn xa_be_x64_store_mv_extra(args: Val, idx: Val, box_p: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    if args.is_none() {
        st
    } else if (idx < 4) {
        xa_be_x64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, st)
    } else if (!al_truthy(xa_be_x64_mv_off_ok_p(idx))) {
        panic!("{}", concat("x64 MV catch-ret overflow: mv-roots max 4 qwords (TC 232..263), got idx ", idx.to_string()));
    } else {
        let gs_off = al_wrap((232 + al_wrap((8 * al_wrap((idx - 4))))));
        xa_be_x64_store_mv_extra(tail(args), al_wrap((idx + 1)), box_p, loc_map, vmap, fr, data_map, {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_op_gpr(head(args), 11, loc_map, vmap, fr, box_p, data_map, __th_1);
            xa_be_x64_emit(vec![71, gs_off, 11], __th_2)
        })
    }
}

/// Partition operands for MV catch-ret or l.sys into fixed-register parcopy pairs and immediate items.
pub fn xa_be_x64_mv_reg_pairs_typed(args: Val, regs: Val, box_p: Val, loc_map: Val, vmap: Val, reg_acc: Val, imm_acc: Val) -> Val {
    if (args.is_none() || regs.is_none()) {
        cons(reverse(reg_acc), reverse(imm_acc))
    } else {
        let op = head(args);
        let rname = head(regs);
        if al_eq(xa_air_v_op_tag(op), sym("var")) {
            let loc = loc_map.get(vmap.get(xa_air_v_op_arg1(op)));
            xa_be_x64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, cons(cons(rname, loc), reg_acc), imm_acc)
        } else {
            xa_be_x64_mv_reg_pairs_typed(tail(args), tail(regs), box_p, loc_map, vmap, reg_acc, cons(vec![rname, op, box_p, "val"], imm_acc))
        }
    }
}

/// Forward an active multi-value return across a frame-retaining tailcall by re-stamping
/// gs:[224] with the caller's expected rsp before running epilogue and `ret`.
pub fn xa_be_x64_emit_mv_fwd_epilogue(fr: Val, st: Val) -> Val {
    let lskip_r = xa_be_x64_new_lbl(".Lmvfw_", st);
    let lskip = head(lskip_r);
    let __th_1 = tail(lskip_r);
    let __th_2 = xa_be_x64_emit(vec![70, 9, 224], __th_1);
    let __th_3 = xa_be_x64_emit(vec![22, 9, 4], __th_2);
    let __th_4 = xa_be_x64_emit(vec![5, "ne", lskip], __th_3);
    let __th_5 = xa_be_x64_emit(vec![14, 9, 5, 16], __th_4);
    let __th_6 = xa_be_x64_emit(vec![71, 224, 9], __th_5);
    let __th_7 = xa_be_x64_emit(vec![0, lskip], __th_6);
    let __th_8 = xa_be_x64_emit_prof_exit(fr, __th_7);
    let __th_9 = xa_be_x64_emit_epilogue(fr, __th_8);
    xa_be_x64_emit(vec![21], __th_9)
}

/// Map an AIR tailcall `(attr ret-guard <kind>)` attribute to its x86-64 `rt_tail_guard` descriptor code (0..21), or nil.
pub fn xa_be_x64_retguard_code(attrs: Val) -> Val {
    let a = xa_air_v_get_attr(attrs, "ret-guard");
    if a.is_none() {
        None
    } else {
        let k = tail(a);
        if (k == "any") {
            0
        } else if (k == "fix") {
            1
        } else if (k == "f64") {
            2
        } else if ((k == "string") || (k == "str")) {
            3
        } else if ((k == "symbol") || (k == "sym")) {
            4
        } else if (k == "pair") {
            5
        } else if (k == "list") {
            6
        } else if (k == "vec") {
            7
        } else if (k == "map") {
            8
        } else if ((k == "closure") || (k == "clo") || (k == "fn")) {
            9
        } else if (k == "slice") {
            10
        } else if (k == "pid") {
            11
        } else if (k == "i64-vec") {
            12
        } else if (k == "f64-vec") {
            13
        } else if (k == "f32-vec") {
            14
        } else if (k == "i32-vec") {
            15
        } else if (k == "u8-vec") {
            16
        } else if (k == "number") {
            17
        } else if (k == "bigint") {
            18
        } else if (k == "future") {
            19
        } else if (k == "raw-f64-struct") {
            20
        } else if (k == "raw-i64-struct") {
            21
        } else {
            None
        }
    }
}

/// Lower tailcall.clo: inline tag-4/arity check + true tail jump (or rt_tail_guard) for matching closures,
/// falling back to GC-staged rt_call_clo + MV-forwarding or ret-guard epilogue for variadic or mismatched calls.
pub fn xa_be_x64_emit_tailcall_clo(args: Val, attrs: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op_clo = head(args);
    let cargs = tail(args);
    let argc = xa_list_len(cargs);
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let tg = xa_be_x64_retguard_code(attrs);
    let lslow_r = xa_be_x64_new_lbl(".Ltcslw_", st);
    let lslow = head(lslow_r);
    let st0 = tail(lslow_r);
    let st1 = {
        let __th_1 = st0;
        let __th_2 = xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_1);
        let __th_3 = xa_be_x64_emit(vec![31, 11, 7], __th_2);
        let __th_4 = xa_be_x64_emit(vec![10, 11, 4], __th_3);
        let __th_5 = xa_be_x64_emit(vec![5, "ne", lslow], __th_4);
        let __th_6 = xa_be_x64_load_op_gpr(op_clo, 11, loc_map, vmap, fr, None, data_map, __th_5);
        let __th_7 = xa_be_x64_emit(vec![2, 11, 11, 12], __th_6);
        let __th_8 = xa_be_x64_emit(vec![10, 11, argc], __th_7);
        xa_be_x64_emit(vec![5, "ne", lslow], __th_8)
    };
    let clo_pair = if al_eq(xa_air_v_op_tag(op_clo), sym("var")) {
        vec![cons("r10", loc_map.get(vmap.get(xa_air_v_op_arg1(op_clo))))]
    } else {
        None
    };
    let st2 = xa_be_x64_emit_fixed_args_setup(cargs, clo_pair, valtbl, loc_map, vmap, fr, data_map, st1);
    let st3 = if al_eq(xa_air_v_op_tag(op_clo), sym("var")) {
        st2
    } else {
        xa_be_x64_load_op_gpr(op_clo, 10, loc_map, vmap, fr, None, data_map, st2)
    };
    let st4a = {
        let __th_1 = st3;
        let __th_2 = xa_be_x64_emit_prof_exit(fr, __th_1);
        let __th_3 = xa_be_x64_emit_epilogue(fr, __th_2);
        xa_be_x64_emit(vec![2, 11, 10, 4], __th_3)
    };
    let st4 = if tg.is_none() {
        xa_be_x64_emit(vec![60, 11], st4a)
    } else {
        {
            let __th_1 = st4a;
            let __th_2 = xa_be_x64_emit(vec![4, 0, tg], __th_1);
            xa_be_x64_emit(vec![7, "rt_tail_guard"], __th_2)
        }
    };
    let st5 = {
        let __th_1 = st4;
        let __th_2 = xa_be_x64_emit(vec![0, lslow], __th_1);
        let __th_3 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_2);
        let __th_4 = xa_be_x64_load_op_gpr(op_clo, 7, loc_map, vmap, fr, None, data_map, __th_3);
        let __th_5 = xa_be_x64_emit(vec![4, 6, argc], __th_4);
        let __th_6 = xa_be_x64_emit((if (argc == 0) { vec![4, 2, 0] } else { vec![14, 2, 5, xa_be_x64_stage_argv_off(fr, argc)] }), __th_5);
        let __th_7 = xa_be_x64_emit(vec![4, 11, 0], __th_6);
        let __th_8 = xa_be_x64_emit(vec![71, 224, 11], __th_7);
        let __th_9 = xa_be_x64_emit(vec![9, "rt_call_clo"], __th_8);
        xa_be_x64_scrub_stage_slots(argc, fr, __th_9)
    };
    if tg.is_none() {
        xa_be_x64_emit_mv_fwd_epilogue(fr, st5)
    } else {
        let __th_1 = st5;
        let __th_2 = xa_be_x64_emit(vec![4, 11, tg], __th_1);
        let __th_3 = xa_be_x64_emit(vec![9, "rt_tail_guard_chk"], __th_2);
        let __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3);
        let __th_5 = xa_be_x64_emit_epilogue(fr, __th_4);
        xa_be_x64_emit(vec![21], __th_5)
    }
}

/// Lower a sparse `switch` terminator as a linear chain of compare-and-branch arm checks.
pub fn xa_be_x64_emit_switch_arms(src_bid: Val, op_scrut: Val, scrut_val_p: Val, arms: Val, def_bref: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if arms.is_none() {
        xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st)
    } else {
        let arm = head(arms);
        let key = xa_air_v_op_arg1(arm);
        let bref = xa_air_v_op_arg2(arm);
        let bname = xa_air_v_op_arg1(bref);
        let dst_bid = (al_at(ctx, 7)).get(bname);
        let dst_lbl = (al_at(ctx, 6)).get(dst_bid);
        let fr = al_at(ctx, 4);
        let loc_map = al_at(ctx, 2);
        let vmap = al_at(ctx, 3);
        let data_map = al_at(ctx, 1);
        let key_op = (if stringp(key) { vec![sym("imm-sym"), key] } else { (if al_truthy(scrut_val_p) { vec![sym("imm-i"), key] } else { vec![sym("imm-i"), key] }) });
        let sg = if al_eq(xa_air_v_op_tag(op_scrut), sym("var")) {
            xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr))
        } else {
            -1
        };
        let movs = xa_be_x64_bref_edge_movs(bref, air_fn, ctx);
        let has_ec = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(bref)), || pairp(movs));
        let st_cmp = (if ((sg >= 0) &&
            numberp(key) &&
            al_truthy({
                let kval = if al_truthy(scrut_val_p) {
                    (if al_truthy(xa_be_x64_fixnum_fits(key)) { (key * 8) } else { None })
                } else {
                    key
                };
                (if (!kval.is_none()) { xa_be_x64_i32_fits(kval) } else { None })
            })) { {
            let kval = (if al_truthy(scrut_val_p) { (key * 8) } else { key });
            xa_be_x64_emit(vec![10, sg, kval], st)
        } } else { (if (sg >= 0) { {
            let __th_1 = st;
            let __th_2 = xa_be_x64_load_const_reg(key_op, 11, scrut_val_p, data_map, __th_1);
            xa_be_x64_emit(vec![22, sg, 11], __th_2)
        } } else { {
            let t0 = xa_be_x64_pick_gpr_temp(None);
            let tmp0 = xa_be_x64_fr_tmp0(fr);
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
            let __th_3 = xa_be_x64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2);
            let __th_4 = xa_be_x64_load_const_reg(key_op, 11, scrut_val_p, data_map, __th_3);
            let __th_5 = xa_be_x64_emit(vec![22, t0, 11], __th_4);
            xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5)
        } }) });
        if (!al_truthy(has_ec)) {
            xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, xa_be_x64_emit(vec![5, "e", dst_lbl], st_cmp))
        } else {
            let lnxt_r = xa_be_x64_new_lbl(".Lswn_", st_cmp);
            let lnxt = head(lnxt_r);
            let st2 = {
                let __th_1 = tail(lnxt_r);
                let __th_2 = xa_be_x64_emit(vec![5, "ne", lnxt], __th_1);
                let __th_3 = xa_be_x64_emit_edge_copies_movs(movs, bref, air_fn, ctx, __th_2);
                let __th_4 = xa_be_x64_emit(vec![7, dst_lbl], __th_3);
                xa_be_x64_emit(vec![0, lnxt], __th_4)
            };
            xa_be_x64_emit_switch_arms(src_bid, op_scrut, scrut_val_p, tail(arms), def_bref, next_bid, air_fn, ctx, st2)
        }
    }
}

/// Assign unique jump-table trampoline labels for each distinct switch key (keeping first arm on duplicates).
pub fn xa_be_x64_jtbl_prep_arms(src_bid: Val, arms: Val, kmap: Val, tramps: Val, ctx: Val, st: Val) -> Val {
    if arms.is_none() {
        vec![kmap, reverse(tramps), st]
    } else {
        let arm = head(arms);
        let key = xa_air_v_op_arg1(arm);
        let bref = xa_air_v_op_arg2(arm);
        if kmap.contains_key(key) {
            xa_be_x64_jtbl_prep_arms(src_bid, tail(arms), kmap, tramps, ctx, st)
        } else {
            let bname = xa_air_v_op_arg1(bref);
            let dst_bid = (al_at(ctx, 7)).get(bname);
            let dst_lbl = (al_at(ctx, 6)).get(dst_bid);
            let lp = xa_be_x64_new_data_lbl("xjta_", st);
            let tlbl = head(lp);
            xa_be_x64_jtbl_prep_arms(src_bid, tail(arms), map_put(kmap, key, tlbl), cons(vec![tlbl, bref, dst_lbl], tramps), ctx, tail(lp))
        }
    }
}

/// Emit contiguous 8-byte label relocation entries in .data for a dense switch jump table.
pub fn xa_be_x64_emit_jtbl_data(cur: Val, lim: Val, kmap: Val, def_target: Val, cm: Val) -> Val {
    if (cur >= lim) {
        cm
    } else {
        let hit = kmap.get(cur);
        xa_be_x64_emit_jtbl_data((cur + 1), lim, kmap, def_target, xa_cmod_emit_data(vec![47, (if hit.is_none() { def_target } else { hit })], cm))
    }
}

/// Emit per-arm jump-table landing pads that execute SSA edge copies before jumping to the target block.
pub fn xa_be_x64_emit_jtbl_tramps(src_bid: Val, tramps: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if tramps.is_none() {
        st
    } else {
        let tr = head(tramps);
        let tlbl = nth(0, tr);
        let bref = nth(1, tr);
        let dst_lbl = nth(2, tr);
        let st1 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![0, tlbl], __th_1);
            let __th_3 = xa_be_x64_emit_edge_copies(src_bid, bref, air_fn, ctx, __th_2);
            xa_be_x64_emit(vec![7, dst_lbl], __th_3)
        };
        xa_be_x64_emit_jtbl_tramps(src_bid, tail(tramps), air_fn, ctx, st1)
    }
}

/// Lower a dense integer `switch` into an O(1) bounds-checked jump table (handling fixnum tag check/untag
/// for val scrutinees, indirect `jmp r11`, and safe temp restoration on both arm and default paths).
pub fn xa_be_x64_emit_switch_jtbl(src_bid: Val, info: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let op_scrut = nth(0, info);
    let scrut_val_p = nth(1, info);
    let mn = nth(2, info);
    let span = nth(3, info);
    let arms = nth(4, info);
    let def_bref = nth(5, info);
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let bmap = al_at(ctx, 7);
    let blk_lbl_map = al_at(ctx, 6);
    let dl_r = xa_be_x64_new_lbl(".Lswdr_", st);
    let def_entry = head(dl_r);
    let dt_r = xa_be_x64_new_data_lbl("xjtd_", tail(dl_r));
    let def_target = head(dt_r);
    let pr = xa_be_x64_jtbl_prep_arms(src_bid, arms, HashMap::new(), None, ctx, tail(dt_r));
    let kmap = nth(0, pr);
    let tramps = nth(1, pr);
    let st1 = nth(2, pr);
    let jlp = xa_be_x64_new_data_lbl("xjtbl_", st1);
    let jtbl_lbl = head(jlp);
    let st2 = tail(jlp);
    let cm1 = {
        let __th_1 = nth(2, st2);
        let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
        let __th_3 = xa_cmod_emit_data(vec![0, jtbl_lbl], __th_2);
        xa_be_x64_emit_jtbl_data(mn, (mn + span), kmap, def_target, __th_3)
    };
    let st3 = vec![nth(0, st2), nth(1, st2), cm1];
    let sg = if al_eq(xa_air_v_op_tag(op_scrut), sym("var")) {
        xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_scrut), loc_map, vmap, fr))
    } else {
        -1
    };
    if ((mn == 0) && (!al_truthy(scrut_val_p)) && (sg >= 0) && (!(sg == 11)) && (!((sg & 7) == 4))) {
        let st4 = if al_truthy(xa_be_x64_switch_masked_p(air_fn, src_bid, xa_air_v_op_arg1(op_scrut), span)) {
            st3
        } else {
            {
                let __th_1 = st3;
                let __th_2 = xa_be_x64_emit(vec![10, sg, span], __th_1);
                xa_be_x64_emit(vec![5, "ae", def_target], __th_2)
            }
        };
        let __th_1 = st4;
        let __th_2 = xa_be_x64_emit(vec![15, 11, jtbl_lbl], __th_1);
        let __th_3 = xa_be_x64_emit(vec![44, 11, 11, sg], __th_2);
        let __th_4 = xa_be_x64_emit(vec![60, 11], __th_3);
        let __th_5 = xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_4);
        let __th_6 = xa_be_x64_emit(vec![0, def_target], __th_5);
        xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, __th_6)
    } else {
        xa_be_x64_emit_switch_jtbl_tmp(src_bid, op_scrut, scrut_val_p, mn, span, def_bref, def_entry, def_target, jtbl_lbl, tramps, next_bid, air_fn, ctx, st3)
    }
}

/// General jump-table dispatch: loads the scrutinee into a saved temp, untags/rebases it, bounds-checks against the
/// span and restores the temp on both the table and default paths.
pub fn xa_be_x64_emit_switch_jtbl_tmp(src_bid: Val, op_scrut: Val, scrut_val_p: Val, mn: Val, span: Val, def_bref: Val, def_entry: Val, def_target: Val, jtbl_lbl: Val, tramps: Val, next_bid: Val, air_fn: Val, ctx: Val, st3: Val) -> Val {
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let data_map = al_at(ctx, 1);
    let t0 = xa_be_x64_pick_gpr_temp(None);
    let tmp0 = xa_be_x64_fr_tmp0(fr);
    let st4 = {
        let __th_1 = st3;
        let __th_2 = xa_be_x64_emit(vec![3, 5, tmp0, t0], __th_1);
        xa_be_x64_load_op_gpr(op_scrut, t0, loc_map, vmap, fr, None, data_map, __th_2)
    };
    let st5 = if al_truthy(scrut_val_p) {
        {
            let __th_1 = st4;
            let __th_2 = xa_be_x64_emit(vec![13, t0, 7], __th_1);
            let __th_3 = xa_be_x64_emit(vec![5, "ne", def_entry], __th_2);
            xa_be_x64_emit(vec![36, t0, 3], __th_3)
        }
    } else {
        st4
    };
    let st6 = (if (mn == 0) { st5 } else { (if al_truthy(xa_be_x64_i32_fits(mn)) { xa_be_x64_emit(vec![12, t0, mn], st5) } else { {
        let __th_1 = st5;
        let __th_2 = xa_be_x64_emit(vec![4, 11, mn], __th_1);
        xa_be_x64_emit(vec![24, t0, 11], __th_2)
    } }) });
    let st7 = {
        let __th_1 = st6;
        let __th_2 = xa_be_x64_emit(vec![10, t0, span], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "ae", def_entry], __th_2);
        let __th_4 = xa_be_x64_emit(vec![15, 11, jtbl_lbl], __th_3);
        let __th_5 = xa_be_x64_emit(vec![44, 11, 11, t0], __th_4);
        let __th_6 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_5);
        let __th_7 = xa_be_x64_emit(vec![60, 11], __th_6);
        let __th_8 = xa_be_x64_emit_jtbl_tramps(src_bid, tramps, air_fn, ctx, __th_7);
        let __th_9 = xa_be_x64_emit(vec![0, def_entry], __th_8);
        let __th_10 = xa_be_x64_emit(vec![2, t0, 5, tmp0], __th_9);
        xa_be_x64_emit(vec![0, def_target], __th_10)
    };
    xa_be_x64_emit_jump_to_bref(src_bid, def_bref, next_bid, air_fn, ctx, st7)
}

/// True when switch scrutinee `nm` is defined in block `bid` by `l.and` with a constant mask in [0, span), so the
/// table index is always in range and its bounds check is redundant.
pub fn xa_be_x64_switch_masked_p(air_fn: Val, bid: Val, nm: Val, span: Val) -> Val {
    let insts = xa_air_blk_insts(xa_air_v_blk_at(xa_air_fn_blocks(air_fn), bid));
    xa_be_x64_switch_masked_loop(insts, al_wrap((xa_air_v_ninsts(insts) - 1)), nm, span)
}

/// Scans a block backwards for the definition of `nm` (see xa-be-x64-switch-masked-p). Narrow results are kept
/// sign-extended in their 64-bit register, so the mask must also clear the type's sign bit (i8 needs a mask below
/// 128; i16/i32/i64 are covered by span <= 256); other result types never qualify.
pub fn xa_be_x64_switch_masked_loop(insts: Val, i: Val, nm: Val, span: Val) -> Val {
    if (i < 0) {
        None
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        if (pairp(dsts) && (xa_air_v_dst_name(head(dsts)) == nm)) {
            let args = xa_air_inst_args(ins);
            let a1 = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
            let m = if (pairp(a1) && al_eq(xa_air_v_op_tag(a1), sym("imm-i"))) {
                xa_air_v_op_arg1(a1)
            } else {
                None
            };
            let dty = xa_air_v_dst_type(head(dsts)).to_string();
            let lim = (if ((dty == "i64") || (dty == "i32") || (dty == "i16")) { span } else { (if (dty == "i8") { (if (span < 128) { span } else { 128 }) } else { 0 }) });
            ((xa_air_inst_op(ins).to_string() == "l.and") && (numberp(m) && ((m >= 0) && (m < lim))))
        } else {
            xa_be_x64_switch_masked_loop(insts, al_wrap((i - 1)), nm, span)
        }
    }
}

/// Return the logical inverse of an x86-64 condition code (e.g. "e" <-> "ne", "l" <-> "ge").
pub fn xa_be_x64_invert_cc(cc: Val) -> Val {
    if (cc == "e") {
        "ne"
    } else if (cc == "ne") {
        "e"
    } else if (cc == "l") {
        "ge"
    } else if (cc == "ge") {
        "l"
    } else if (cc == "le") {
        "g"
    } else if (cc == "g") {
        "le"
    } else if (cc == "b") {
        "ae"
    } else if (cc == "ae") {
        "b"
    } else if (cc == "be") {
        "a"
    } else if (cc == "a") {
        "be"
    } else if (cc == "o") {
        "no"
    } else if (cc == "no") {
        "o"
    } else if (cc == "s") {
        "ns"
    } else if (cc == "ns") {
        "s"
    } else {
        panic!("{}", concat("x64: cannot invert condition code ", cc.to_string()));
    }
}

/// Emit a conditional branch from live RFLAGS with fallthrough optimization and minimal edge-copy blocks.
pub fn xa_be_x64_emit_cc_br(cc: Val, bid: Val, tbref0: Val, fbref0: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let blk_lbl_map = al_at(ctx, 6);
    let bmap = al_at(ctx, 7);
    let bjoin_m = al_at(ctx, 9);
    let tbref = (if bjoin_m.is_none() { tbref0 } else { xa_be_x64_resolve_bref(tbref0, bjoin_m, 6) });
    let fbref = (if bjoin_m.is_none() { fbref0 } else { xa_be_x64_resolve_bref(fbref0, bjoin_m, 6) });
    let tbid = bmap.get(xa_air_v_op_arg1(tbref));
    let fbid = bmap.get(xa_air_v_op_arg1(fbref));
    let tlbl = blk_lbl_map.get(tbid);
    let flbl = blk_lbl_map.get(fbid);
    let tmovs = xa_be_x64_bref_edge_movs(tbref, air_fn, ctx);
    let fmovs = xa_be_x64_bref_edge_movs(fbref, air_fn, ctx);
    let tec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(tbref)), || pairp(tmovs));
    let fec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(fbref)), || pairp(fmovs));
    let inv_cc = xa_be_x64_invert_cc(cc);
    if ((!al_truthy(tec_p)) && (!al_truthy(fec_p))) {
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            xa_be_x64_emit(vec![5, cc, tlbl], st)
        } else if ((!next_bid.is_none()) && (tbid == next_bid)) {
            xa_be_x64_emit(vec![5, inv_cc, flbl], st)
        } else {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![5, cc, tlbl], __th_1);
            xa_be_x64_emit(vec![7, flbl], __th_2)
        }
    } else if (al_truthy(tec_p) && (!al_truthy(fec_p))) {
        let st1 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![5, inv_cc, flbl], __th_1);
            xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)
        };
        if ((!next_bid.is_none()) && (tbid == next_bid)) {
            st1
        } else {
            xa_be_x64_emit(vec![7, tlbl], st1)
        }
    } else if ((!al_truthy(tec_p)) && al_truthy(fec_p)) {
        let st1 = {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![5, cc, tlbl], __th_1);
            xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2)
        };
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            st1
        } else {
            xa_be_x64_emit(vec![7, flbl], st1)
        }
    } else {
        let lf_r = xa_be_x64_new_lbl(".Lbrf_", st);
        let lf = head(lf_r);
        let st1 = {
            let __th_1 = tail(lf_r);
            let __th_2 = xa_be_x64_emit(vec![5, inv_cc, lf], __th_1);
            let __th_3 = xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2);
            let __th_4 = xa_be_x64_emit(vec![7, tlbl], __th_3);
            let __th_5 = xa_be_x64_emit(vec![0, lf], __th_4);
            xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_5)
        };
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            st1
        } else {
            xa_be_x64_emit(vec![7, flbl], st1)
        }
    }
}

/// Emit the 2-branch RFLAGS sequence required for compound IEEE-754 predicates (oeq, une, ord, uno) after ucomisd.
pub fn xa_be_x64_emit_fcmp2_br(pred: Val, bid: Val, tbref0: Val, fbref0: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let blk_lbl_map = al_at(ctx, 6);
    let bmap = al_at(ctx, 7);
    let bjoin_m = al_at(ctx, 9);
    let tbref = (if bjoin_m.is_none() { tbref0 } else { xa_be_x64_resolve_bref(tbref0, bjoin_m, 6) });
    let fbref = (if bjoin_m.is_none() { fbref0 } else { xa_be_x64_resolve_bref(fbref0, bjoin_m, 6) });
    let tbid = bmap.get(xa_air_v_op_arg1(tbref));
    let fbid = bmap.get(xa_air_v_op_arg1(fbref));
    let tlbl = blk_lbl_map.get(tbid);
    let flbl = blk_lbl_map.get(fbid);
    let tmovs = xa_be_x64_bref_edge_movs(tbref, air_fn, ctx);
    let fmovs = xa_be_x64_bref_edge_movs(fbref, air_fn, ctx);
    let tec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(tbref)), || pairp(tmovs));
    let fec_p = al_or(xa_be_x64_edge_has_const_p(xa_air_v_op_arg2(fbref)), || pairp(fmovs));
    let tr_r = (if al_truthy(tec_p) { xa_be_x64_new_lbl(".Lft_", st) } else { cons(tlbl, st) });
    let t_edge = head(tr_r);
    let fr_r = (if al_truthy(fec_p) { xa_be_x64_new_lbl(".Lff_", tail(tr_r)) } else { cons(flbl, tail(tr_r)) });
    let f_edge = head(fr_r);
    let s0 = tail(fr_r);
    let s1 = (if ((pred == "oeq") || (pred == "eq")) { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![5, "b", f_edge], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "e", t_edge], __th_2);
        xa_be_x64_emit(vec![7, f_edge], __th_3)
    } } else { (if ((pred == "une") || (pred == "ne")) { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![5, "ne", t_edge], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "b", t_edge], __th_2);
        xa_be_x64_emit(vec![7, f_edge], __th_3)
    } } else { (if (pred == "ord") { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![5, "ne", t_edge], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "ae", t_edge], __th_2);
        xa_be_x64_emit(vec![7, f_edge], __th_3)
    } } else { {
        let __th_1 = s0;
        let __th_2 = xa_be_x64_emit(vec![5, "ne", f_edge], __th_1);
        let __th_3 = xa_be_x64_emit(vec![5, "b", t_edge], __th_2);
        xa_be_x64_emit(vec![7, f_edge], __th_3)
    } }) }) });
    let s2 = if al_truthy(tec_p) {
        {
            let st1 = {
                let __th_1 = s1;
                let __th_2 = xa_be_x64_emit(vec![0, t_edge], __th_1);
                xa_be_x64_emit_edge_copies_movs(tmovs, tbref, air_fn, ctx, __th_2)
            };
            if ((!next_bid.is_none()) && (tbid == next_bid) && (!al_truthy(fec_p))) {
                st1
            } else {
                xa_be_x64_emit(vec![7, tlbl], st1)
            }
        }
    } else {
        s1
    };
    if al_truthy(fec_p) {
        let st2 = {
            let __th_1 = s2;
            let __th_2 = xa_be_x64_emit(vec![0, f_edge], __th_1);
            xa_be_x64_emit_edge_copies_movs(fmovs, fbref, air_fn, ctx, __th_2)
        };
        if ((!next_bid.is_none()) && (fbid == next_bid)) {
            st2
        } else {
            xa_be_x64_emit(vec![7, flbl], st2)
        }
    } else {
        s2
    }
}

/// Worklist-based traversal counting vreg occurrences across operands, block refs, and switch arms.
pub fn xa_be_x64_count_ops_wl(wl: Val, m: Val) -> Val {
    if wl.is_none() {
        m
    } else {
        let op = head(wl);
        let rest = tail(wl);
        let tag = xa_air_v_op_tag(op);
        if al_eq(tag, sym("var")) {
            let vn = xa_air_v_op_arg1(op);
            let c = m.get(vn);
            xa_be_x64_count_ops_wl(rest, map_put(m, vn, (if c.is_none() { 1 } else { al_wrap((c + 1)) })))
        } else if al_eq(tag, sym("blk-ref")) {
            xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(op), rest), m)
        } else if al_eq(tag, sym("sw-arm")) {
            let bref = xa_air_v_op_arg2(op);
            xa_be_x64_count_ops_wl(xa_rev_prepend(xa_air_v_op_arg2(bref), rest), m)
        } else {
            xa_be_x64_count_ops_wl(rest, m)
        }
    }
}

/// Accumulate vreg use counts across all instructions in a block.
pub fn xa_be_x64_count_insts_uses(insts: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        xa_be_x64_count_insts_uses(insts, al_wrap((i + 1)), n, xa_be_x64_count_ops_wl(xa_air_inst_args(ins), m))
    }
}

/// Compute per-vreg use counts across a whole function to identify single-use compare/ovf flags for branch fusion.
pub fn xa_be_x64_count_fn_uses_blks(blks: Val, i: Val, n: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_be_x64_count_insts_uses(insts, 0, xa_air_v_ninsts(insts), m);
        let tm = xa_air_blk_term(blk);
        let m2 = (if tm.is_none() { m1 } else { xa_be_x64_count_ops_wl(xa_air_term_args(tm), m1) });
        xa_be_x64_count_fn_uses_blks(blks, al_wrap((i + 1)), n, m2)
    }
}

pub fn xa_be_x64_bref_var_count_loop(cname: Val, ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        acc
    } else {
        let op = head(ops);
        xa_be_x64_bref_var_count_loop(cname, tail(ops), if (al_eq(xa_air_v_op_tag(op), sym("var")) && (xa_air_v_op_arg1(op) == cname)) {
            al_wrap((acc + 1))
        } else {
            acc
        })
    }
}

pub fn xa_be_x64_bref_subst_safe_loop(cname: Val, bparams: Val, ops: Val) -> Val {
    if (bparams.is_none() || ops.is_none()) {
        true
    } else if (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) &&
        (xa_air_v_op_arg1(head(ops)) == cname) &&
        al_truthy(xa_air_v_type_is_p(xa_air_v_param_type(head(bparams)), "val"))) {
        None
    } else {
        xa_be_x64_bref_subst_safe_loop(cname, tail(bparams), tail(ops))
    }
}

pub fn xa_be_x64_bref_subst_safe_p(cname: Val, bref: Val, air_fn: Val, bmap: Val) -> Val {
    let bname = xa_air_v_op_arg1(bref);
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        true
    } else {
        let dst_bid = bmap.get(bname);
        let dblk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), dst_bid);
        xa_be_x64_bref_subst_safe_loop(cname, xa_air_blk_params(dblk), bargs)
    }
}

pub fn xa_be_x64_bref_subst_args(cname: Val, imm_val: Val, ops: Val, acc: Val) -> Val {
    if ops.is_none() {
        reverse(acc)
    } else {
        let op = head(ops);
        xa_be_x64_bref_subst_args(cname, imm_val, tail(ops), cons(
            if (al_eq(xa_air_v_op_tag(op), sym("var")) && (xa_air_v_op_arg1(op) == cname)) {
                vec![sym("imm-i"), imm_val]
            } else {
                op
            },
            acc
        ))
    }
}

pub fn xa_be_x64_bref_subst(cname: Val, imm_val: Val, bref: Val) -> Val {
    let bargs = xa_air_v_op_arg2(bref);
    if bargs.is_none() {
        bref
    } else {
        vec![sym("blk-ref"), xa_air_v_op_arg1(bref), xa_be_x64_bref_subst_args(cname, imm_val, bargs, None)]
    }
}

/// Check if (l.and ...) + (l.eq/l.ne t 0) can fuse into a single x86 test + jcc
pub fn xa_be_x64_and_test_info(prev_ins: Val, last_ins: Val, use_cnt_m: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    let lop0 = xa_air_inst_op(last_ins);
    let lop = (if stringp(lop0) { lop0 } else { lop0.to_string() });
    if (!((lop == "l.eq") || (lop == "l.ne"))) {
        None
    } else {
        let largs = xa_air_inst_args(last_ins);
        let la0 = nth(0, largs);
        let la1 = nth(1, largs);
        let tname = (if (al_eq(xa_air_v_op_tag(la0), sym("var")) &&
            al_eq(xa_air_v_op_tag(la1), sym("imm-i")) &&
            (xa_air_v_op_arg1(la1) == 0)) { xa_air_v_op_arg1(la0) } else { (if (al_eq(xa_air_v_op_tag(la1), sym("var")) &&
            al_eq(xa_air_v_op_tag(la0), sym("imm-i")) &&
            (xa_air_v_op_arg1(la0) == 0)) { xa_air_v_op_arg1(la1) } else { None }) });
        let pop0 = xa_air_inst_op(prev_ins);
        let pop = (if stringp(pop0) { pop0 } else { pop0.to_string() });
        if (tname.is_none() || (!(use_cnt_m.get(tname) == 1)) || (!(pop == "l.and"))) {
            None
        } else {
            let pdsts = xa_air_inst_dsts(prev_ins);
            if (!(pairp(pdsts) &&
                tail(pdsts).is_none() &&
                (xa_air_v_dst_name(head(pdsts)) == tname) &&
                al_truthy(xa_be_x64_w64_p(xa_air_v_dst_type(head(pdsts)).to_string())))) {
                None
            } else {
                let pargs = xa_air_inst_args(prev_ins);
                let p0 = nth(0, pargs);
                let p1 = nth(1, pargs);
                let cc = (if (lop == "l.eq") { "e" } else { "ne" });
                if (al_eq(xa_air_v_op_tag(p1), sym("imm-i")) &&
                    al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(p1)))) {
                    vec![sym("imm"), cc, p0, xa_air_v_op_arg1(p1)]
                } else if (al_eq(xa_air_v_op_tag(p0), sym("imm-i")) &&
                    al_truthy(xa_be_x64_i32_fits(xa_air_v_op_arg1(p0)))) {
                    vec![sym("imm"), cc, p1, xa_air_v_op_arg1(p0)]
                } else if (al_eq(xa_air_v_op_tag(p0), sym("var")) && al_eq(xa_air_v_op_tag(p1), sym("var"))) {
                    let g0 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(p0), loc_map, vmap, fr));
                    let g1 = xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(p1), loc_map, vmap, fr));
                    if ((g0 >= 0) && (g1 >= 0)) {
                        vec![sym("rr"), cc, g0, g1]
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }
}

/// Returns 0 (not fusible), 1 (1-insn cmp/fcmp/ovf+br), or 2 (2-insn l.and + l.eq/ne 0 + br)
/// When from-bjoin-p is true, tbref/fbref came from a bool-join block J (not exclusively this block),
/// so edge-arg substitution is disallowed and uc == 1 is required strictly.
pub fn xa_be_x64_fusible_br_kind(insts: Val, ni: Val, term: Val, use_cnt_m: Val, air_fn: Val, ctx: Val, from_bjoin_p: Val) -> Val {
    if ((ni <= 0) ||
        term.is_none() ||
        al_truthy({
            let top = xa_air_term_op(term);
            (!((if stringp(top) { top } else { top.to_string() }) == "br"))
        })) {
        0
    } else {
        let targs = xa_air_term_args(term);
        if (targs.is_none() || (!(al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))) {
            0
        } else {
            let cname = xa_air_v_op_arg1(head(targs));
            let uc = use_cnt_m.get(cname);
            let tbref = nth(1, targs);
            let fbref = nth(2, targs);
            let nt_uses = if al_truthy(from_bjoin_p) {
                0
            } else {
                xa_be_x64_bref_var_count_loop(cname, xa_air_v_op_arg2(tbref), 0)
            };
            let nf_uses = if al_truthy(from_bjoin_p) {
                0
            } else {
                xa_be_x64_bref_var_count_loop(cname, xa_air_v_op_arg2(fbref), 0)
            };
            let n_edge = al_wrap((nt_uses + nf_uses));
            if (uc.is_none() || (!(uc == al_wrap((1 + n_edge))))) {
                0
            } else if ((n_edge > 0) &&
                ((!(al_truthy(xa_be_x64_bref_subst_safe_p(cname, tbref, air_fn, al_at(ctx, 7))))) ||
                    (!(al_truthy(xa_be_x64_bref_subst_safe_p(cname, fbref, air_fn, al_at(ctx, 7))))))) {
                0
            } else {
                let last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
                let lop0 = xa_air_inst_op(last_ins);
                let lop = (if stringp(lop0) { lop0 } else { lop0.to_string() });
                let ldsts = xa_air_inst_dsts(last_ins);
                if (al_truthy(xa_be_x64_cmp_op_p(lop)) || (lop == "l.fcmp")) {
                    if (pairp(ldsts) && tail(ldsts).is_none() && (xa_air_v_dst_name(head(ldsts)) == cname)) {
                        if ((ni >= 2) &&
                            (!(xa_be_x64_and_test_info(xa_air_v_inst_at(insts, al_wrap((ni - 2))), last_ins, use_cnt_m, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4))).is_none())) {
                            2
                        } else {
                            1
                        }
                    } else {
                        0
                    }
                } else if ((lop == "l.add.ovf") ||
                    (lop == "l.sub.ovf") ||
                    (lop == "l.mul.ovf") ||
                    (lop == "l.add.c") ||
                    (lop == "l.sub.c")) {
                    if (pairp(ldsts) && pairp(tail(ldsts)) && (xa_air_v_dst_name(nth(1, ldsts)) == cname)) {
                        1
                    } else {
                        0
                    }
                } else {
                    0
                }
            }
        }
    }
}

/// Check if a block's `br` consumes a single-use flag produced by the immediately preceding cmp/fcmp/ovf op.
pub fn xa_be_x64_fusible_br_p(insts: Val, ni: Val, term: Val, use_cnt_m: Val) -> Val {
    if ((ni <= 0) ||
        term.is_none() ||
        al_truthy({
            let top = xa_air_term_op(term);
            (!((if stringp(top) { top } else { top.to_string() }) == "br"))
        })) {
        None
    } else {
        let targs = xa_air_term_args(term);
        if (targs.is_none() || (!(al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))) {
            None
        } else {
            let cname = xa_air_v_op_arg1(head(targs));
            let uc = use_cnt_m.get(cname);
            if (uc.is_none() || (!(uc == 1))) {
                None
            } else {
                let last_ins = xa_air_v_inst_at(insts, al_wrap((ni - 1)));
                let lop0 = xa_air_inst_op(last_ins);
                let lop = (if stringp(lop0) { lop0 } else { lop0.to_string() });
                let ldsts = xa_air_inst_dsts(last_ins);
                if (al_truthy(xa_be_x64_cmp_op_p(lop)) || (lop == "l.fcmp")) {
                    (pairp(ldsts) && (tail(ldsts).is_none() && (xa_air_v_dst_name(head(ldsts)) == cname)))
                } else if ((lop == "l.add.ovf") ||
                    (lop == "l.sub.ovf") ||
                    (lop == "l.mul.ovf") ||
                    (lop == "l.add.c") ||
                    (lop == "l.sub.c")) {
                    (pairp(ldsts) && (pairp(tail(ldsts)) && (xa_air_v_dst_name(nth(1, ldsts)) == cname)))
                } else {
                    None
                }
            }
        }
    }
}

pub fn xa_be_x64_lower_fused_and_br(bid: Val, prev_ins: Val, last_ins: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let targs = xa_air_term_args(term);
    let cname = xa_air_v_op_arg1(head(targs));
    let tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs));
    let fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs));
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let tinfo = xa_be_x64_and_test_info(prev_ins, last_ins, al_at(ctx, 8), loc_map, vmap, fr);
    let kind = nth(0, tinfo);
    let cc = nth(1, tinfo);
    let st1 = if al_eq(kind, sym("imm")) {
        {
            let op_x = nth(2, tinfo);
            let mask = nth(3, tinfo);
            let xg = if al_eq(xa_air_v_op_tag(op_x), sym("var")) {
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_x), loc_map, vmap, fr))
            } else {
                -1
            };
            if (xg >= 0) {
                xa_be_x64_emit(vec![13, xg, mask], st)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(op_x, 11, loc_map, vmap, fr, None, data_map, __th_1);
                xa_be_x64_emit(vec![13, 11, mask], __th_2)
            }
        }
    } else {
        xa_be_x64_emit(vec![28, nth(2, tinfo), nth(3, tinfo)], st)
    };
    xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
}

/// Lower a fused compare/fcmp/ovf + `br` pair directly from RFLAGS without materializing a b1 boolean.
pub fn xa_be_x64_lower_fused_br(bid: Val, last_ins: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    let lop0 = xa_air_inst_op(last_ins);
    let lop = (if stringp(lop0) { lop0 } else { lop0.to_string() });
    let largs = xa_air_inst_args(last_ins);
    let ldsts = xa_air_inst_dsts(last_ins);
    let targs = xa_air_term_args(term);
    let cname = xa_air_v_op_arg1(head(targs));
    let tbref = xa_be_x64_bref_subst(cname, 1, nth(1, targs));
    let fbref = xa_be_x64_bref_subst(cname, 0, nth(2, targs));
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    let valtbl = xa_air_fn_valtbl(air_fn);
    if al_truthy(xa_be_x64_cmp_op_p(lop)) {
        let cc0 = xa_be_x64_cmp_op_cc(lop);
        let cres = xa_be_x64_emit_cmp_flags_cc(cc0, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st);
        xa_be_x64_emit_cc_br(head(cres), bid, tbref, fbref, next_bid, air_fn, ctx, tail(cres))
    } else if (lop == "l.fcmp") {
        let fres = xa_be_x64_emit_fcmp_flags(largs, valtbl, loc_map, vmap, fr, data_map, st);
        let pred = head(fres);
        let st1 = tail(fres);
        if ((pred == "oeq") ||
            (pred == "eq") ||
            (pred == "une") ||
            (pred == "ne") ||
            (pred == "ord") ||
            (pred == "uno")) {
            xa_be_x64_emit_fcmp2_br(pred, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else if (pred == "ueq") {
            xa_be_x64_emit_cc_br("e", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else if (pred == "one") {
            xa_be_x64_emit_cc_br("ne", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else if ((pred == "ult") || (pred == "ugt")) {
            xa_be_x64_emit_cc_br("b", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else if ((pred == "ule") || (pred == "uge")) {
            xa_be_x64_emit_cc_br("be", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else if ((pred == "ole") || (pred == "le") || (pred == "oge") || (pred == "ge")) {
            xa_be_x64_emit_cc_br("ae", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        } else {
            xa_be_x64_emit_cc_br("a", bid, tbref, fbref, next_bid, air_fn, ctx, st1)
        }
    } else {
        let d0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(head(ldsts)), loc_map, vmap, fr);
        let rr_op = (if ((lop == "l.add.ovf") || (lop == "l.add.c")) { 23 } else { (if ((lop == "l.sub.ovf") || (lop == "l.sub.c")) { 24 } else { 37 }) });
        let cc = (if ((lop == "l.add.c") || (lop == "l.sub.c")) { "b" } else { "o" });
        let st1 = xa_be_x64_emit_alu_ovf_core(rr_op, cc, d0_xloc, None, None, nth(0, largs), nth(1, largs), loc_map, vmap, fr, data_map, st);
        xa_be_x64_emit_cc_br(cc, bid, tbref, fbref, next_bid, air_fn, ctx, st1)
    }
}

/// Emit an x86-64 inline trap call, establishing an rbp frame first when frameless so backtraces include the leaf.
pub fn xa_be_x64_emit_trap_call(lbl: Val, fr: Val, st: Val) -> Val {
    let st1 = if al_truthy(xa_be_x64_fr_frameless_p(fr)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit(vec![18, 5], __th_1);
            xa_be_x64_emit(vec![1, 5, 4], __th_2)
        }
    } else {
        st
    };
    let __th_1 = st1;
    let __th_2 = xa_be_x64_emit(vec![9, lbl], __th_1);
    xa_be_x64_emit(vec![75], __th_2)
}

/// Emit a cold-path x86-64 trap call with a minimal rbp frame when frameless so backtraces preserve the trapping leaf.
pub fn xa_be_x64_emit_trap_call_cold(lbl: Val, fr: Val, st: Val) -> Val {
    let st1 = if al_truthy(xa_be_x64_fr_frameless_p(fr)) {
        {
            let __th_1 = st;
            let __th_2 = xa_be_x64_emit_cold(vec![18, 5], __th_1);
            xa_be_x64_emit_cold(vec![1, 5, 4], __th_2)
        }
    } else {
        st
    };
    let __th_1 = st1;
    let __th_2 = xa_be_x64_emit_cold(vec![9, lbl], __th_1);
    xa_be_x64_emit_cold(vec![75], __th_2)
}

/// Map an AIR trap kind (type, bounds, div0, arity, overflow, cap, stack, fuel, oom, etc.) to its runtime trap symbol.
pub fn xa_be_x64_trap_label(kind: Val) -> Val {
    if (kind == "type") {
        "rt_err_type"
    } else if (kind == "pair") {
        "rt_err_pair"
    } else if (kind == "int") {
        "rt_err_not_num"
    } else if (kind == "i64") {
        "rt_err_i64_val"
    } else if (kind == "bounds") {
        "rt_prim_oob"
    } else if (kind == "div0") {
        "rt_div_zero"
    } else if (kind == "arity") {
        "rt_err_arity"
    } else if (kind == "overflow") {
        "rt_err_i64raw_ovf"
    } else if (kind == "cap") {
        "rt_sb_cap_err"
    } else if (kind == "stack") {
        "rt_sb_stack_err"
    } else if (kind == "fuel") {
        "rt_sandbox_fuel_err"
    } else if (kind == "oom") {
        "rt_gc_oom"
    } else {
        "rt_err_type"
    }
}

/// Lower all AIR block terminators (jump, br, switch, ret, tailcall/*, h.catch-ret with arena unwind, trap, unreachable).
pub fn xa_be_x64_lower_term(bid: Val, term: Val, next_bid: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if term.is_none() {
        st
    } else {
        let op0 = xa_air_term_op(term);
        let opstr = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_term_args(term);
        let fn_lbl_map = al_at(ctx, 0);
        let data_map = al_at(ctx, 1);
        let loc_map = al_at(ctx, 2);
        let vmap = al_at(ctx, 3);
        let fr = al_at(ctx, 4);
        let ra_res = al_at(ctx, 5);
        let blk_lbl_map = al_at(ctx, 6);
        let bmap = al_at(ctx, 7);
        let valtbl = xa_air_fn_valtbl(air_fn);
        let pcs = xa_air_ra_res_parcopies(ra_res);
        if (opstr == "jump") {
            xa_be_x64_emit_jump_to_bref(bid, head(args), next_bid, air_fn, ctx, st)
        } else if (opstr == "br") {
            let op_c = nth(0, args);
            let tbref = nth(1, args);
            let fbref = nth(2, args);
            let cg = if al_eq(xa_air_v_op_tag(op_c), sym("var")) {
                xa_be_x64_op_gpr_id(xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_c), loc_map, vmap, fr))
            } else {
                -1
            };
            let st_tst = if (cg >= 0) {
                xa_be_x64_emit(vec![28, cg, cg], st)
            } else {
                {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_load_op_gpr(op_c, 11, loc_map, vmap, fr, None, data_map, __th_1);
                    xa_be_x64_emit(vec![28, 11, 11], __th_2)
                }
            };
            xa_be_x64_emit_cc_br("ne", bid, tbref, fbref, next_bid, air_fn, ctx, st_tst)
        } else if (opstr == "switch") {
            let jinfo = xa_be_x64_switch_jtbl_info(args, valtbl);
            if (!jinfo.is_none()) {
                xa_be_x64_emit_switch_jtbl(bid, jinfo, next_bid, air_fn, ctx, st)
            } else {
                let op_scrut = head(args);
                let sty = xa_air_v_op_type(op_scrut, valtbl);
                let scrut_val_p = xa_air_v_type_is_p(sty, "val");
                let rev_rest = reverse(tail(args));
                let def_bref = head(rev_rest);
                let arms = reverse(tail(rev_rest));
                xa_be_x64_emit_switch_arms(bid, op_scrut, scrut_val_p, arms, def_bref, next_bid, air_fn, ctx, st)
            }
        } else if (opstr == "ret") {
            xa_be_x64_emit_ret(args, air_fn, ctx, st)
        } else if ((opstr == "tailcall") || (opstr == "tailcall.u")) {
            let cname = xa_air_v_callee_name(args);
            let flbl = xa_be_x64_fn_lbl(cname, fn_lbl_map);
            let tg = xa_be_x64_retguard_code(xa_air_term_attrs(term));
            let st1 = {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit_fixed_args_setup(tail(args), None, valtbl, loc_map, vmap, fr, data_map, __th_1);
                let __th_3 = xa_be_x64_emit_prof_exit(fr, __th_2);
                xa_be_x64_emit_epilogue(fr, __th_3)
            };
            if tg.is_none() {
                xa_be_x64_emit(vec![7, flbl], st1)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_x64_emit(vec![15, 11, flbl], __th_1);
                let __th_3 = xa_be_x64_emit(vec![4, 0, tg], __th_2);
                xa_be_x64_emit(vec![7, "rt_tail_guard"], __th_3)
            }
        } else if (opstr == "tailcall.clo") {
            xa_be_x64_emit_tailcall_clo(args, xa_air_term_attrs(term), air_fn, ctx, st)
        } else if (opstr == "tailcall.rt") {
            let rt_name = xa_air_v_callee_name(args);
            let cargs = tail(args);
            let var_p = xa_be_x64_rt_variadic_p(rt_name);
            let tg = xa_be_x64_retguard_code(xa_air_term_attrs(term));
            if al_truthy(var_p) {
                let argc = xa_list_len(cargs);
                let st1 = {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_stage_argv_loop(cargs, 0, argc, fr, loc_map, vmap, data_map, __th_1);
                    let __th_3 = xa_be_x64_emit(vec![4, 7, argc], __th_2);
                    let __th_4 = xa_be_x64_emit((if (argc == 0) { vec![4, 6, 0] } else { vec![14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)] }), __th_3);
                    let __th_5 = xa_be_x64_emit(vec![150, 224, 0], __th_4);
                    let __th_6 = xa_be_x64_emit(vec![9, rt_name], __th_5);
                    xa_be_x64_scrub_stage_slots(argc, fr, __th_6)
                };
                if tg.is_none() {
                    xa_be_x64_emit_mv_fwd_epilogue(fr, st1)
                } else {
                    let __th_1 = st1;
                    let __th_2 = xa_be_x64_emit(vec![4, 11, tg], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![9, "rt_tail_guard_chk"], __th_2);
                    let __th_4 = xa_be_x64_emit_prof_exit(fr, __th_3);
                    let __th_5 = xa_be_x64_emit_epilogue(fr, __th_4);
                    xa_be_x64_emit(vec![21], __th_5)
                }
            } else {
                let st1 = {
                    let __th_1 = st;
                    let __th_2 = xa_be_x64_emit_fixed_args_setup(cargs, None, valtbl, loc_map, vmap, fr, data_map, __th_1);
                    let __th_3 = xa_be_x64_emit_prof_exit(fr, __th_2);
                    xa_be_x64_emit_epilogue(fr, __th_3)
                };
                if tg.is_none() {
                    xa_be_x64_emit(vec![7, rt_name], st1)
                } else {
                    let __th_1 = st1;
                    let __th_2 = xa_be_x64_emit(vec![15, 11, rt_name], __th_1);
                    let __th_3 = xa_be_x64_emit(vec![4, 0, tg], __th_2);
                    xa_be_x64_emit(vec![7, "rt_tail_guard"], __th_3)
                }
            }
        } else if (opstr == "h.catch-ret") {
            let m = xa_list_len(args);
            if (m == 0) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![150, 224, 0], __th_1);
                let __th_3 = xa_be_x64_emit(vec![4, 7, 7], __th_2);
                xa_be_x64_emit(vec![7, "rt_unwind_return"], __th_3)
            } else if (m == 1) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![150, 224, 0], __th_1);
                let __th_3 = xa_be_x64_load_op_gpr(head(args), 7, loc_map, vmap, fr, true, data_map, __th_2);
                xa_be_x64_emit(vec![7, "rt_unwind_return"], __th_3)
            } else {
                let lnoa_r = xa_be_x64_new_lbl(".Lcrna_", st);
                let lnoa = head(lnoa_r);
                let st1 = xa_be_x64_store_mv_extra(args, 0, true, loc_map, vmap, fr, data_map, tail(lnoa_r));
                let mv_pairs = xa_be_x64_mv_reg_pairs_typed(args, vec!["rdi", "rdx", "rcx", "r8"], true, loc_map, vmap, None, None);
                let movs = (if head(mv_pairs).is_none() { None } else { xa_air_ra_resolve_parcopy(head(mv_pairs), "r11") });
                let __th_1 = if (pairp(movs) && al_eq(head(movs), sym("err"))) {
                    panic!("{}", concat("catch-ret parcopy err: ", nth(1, movs)))
                } else {
                    xa_be_x64_emit_parcopy_movs(movs, fr, st1)
                };
                let __th_2 = xa_be_x64_load_imm_typed_args(tail(mv_pairs), loc_map, vmap, fr, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![70, 9, 208], __th_2);
                let __th_4 = xa_be_x64_emit(vec![10, 9, 0], __th_3);
                let __th_5 = xa_be_x64_emit(vec![5, "e", "rt_unwind_return"], __th_4);
                let __th_6 = xa_be_x64_emit(vec![70, 0, 65496], __th_5);
                let __th_7 = xa_be_x64_emit(vec![10, 0, 0], __th_6);
                let __th_8 = xa_be_x64_emit(vec![5, "e", lnoa], __th_7);
                let __th_9 = xa_be_x64_emit(vec![18, 7], __th_8);
                let __th_10 = xa_be_x64_emit(vec![18, 2], __th_9);
                let __th_11 = xa_be_x64_emit(vec![18, 1], __th_10);
                let __th_12 = xa_be_x64_emit(vec![18, 8], __th_11);
                let __th_13 = xa_be_x64_emit(vec![18, 9], __th_12);
                let __th_14 = xa_be_x64_emit(vec![1, 10, 4], __th_13);
                let __th_15 = xa_be_x64_emit(vec![31, 4, -16], __th_14);
                let __th_16 = xa_be_x64_emit(vec![18, 10], __th_15);
                let __th_17 = xa_be_x64_emit(vec![12, 4, 8], __th_16);
                let __th_18 = xa_be_x64_emit(vec![2, 7, 9, 8], __th_17);
                let __th_19 = xa_be_x64_emit(vec![1, 6, 9], __th_18);
                let __th_20 = xa_be_x64_emit(vec![9, "rt_arena_unwind_to"], __th_19);
                let __th_21 = xa_be_x64_emit(vec![11, 4, 8], __th_20);
                let __th_22 = xa_be_x64_emit(vec![19, 10], __th_21);
                let __th_23 = xa_be_x64_emit(vec![1, 4, 10], __th_22);
                let __th_24 = xa_be_x64_emit(vec![19, 9], __th_23);
                let __th_25 = xa_be_x64_emit(vec![19, 8], __th_24);
                let __th_26 = xa_be_x64_emit(vec![19, 1], __th_25);
                let __th_27 = xa_be_x64_emit(vec![19, 2], __th_26);
                let __th_28 = xa_be_x64_emit(vec![19, 7], __th_27);
                let __th_29 = xa_be_x64_emit(vec![0, lnoa], __th_28);
                let __th_30 = xa_be_x64_emit(vec![4, 11, m], __th_29);
                let __th_31 = xa_be_x64_emit(vec![71, 216, 11], __th_30);
                let __th_32 = xa_be_x64_emit(vec![2, 10, 9, 16], __th_31);
                let __th_33 = xa_be_x64_emit(vec![71, 224, 10], __th_32);
                let __th_34 = xa_be_x64_emit(vec![2, 10, 9, 0], __th_33);
                let __th_35 = xa_be_x64_emit(vec![71, 208, 10], __th_34);
                let __th_36 = xa_be_x64_emit(vec![2, 5, 9, 8], __th_35);
                let __th_37 = xa_be_x64_emit(vec![2, 4, 9, 16], __th_36);
                let __th_38 = xa_be_x64_emit(vec![2, 11, 9, 24], __th_37);
                let __th_39 = xa_be_x64_emit(vec![1, 0, 7], __th_38);
                xa_be_x64_emit(vec![60, 11], __th_39)
            }
        } else if (opstr == "trap") {
            let kind = xa_air_v_op_arg1(head(args)).to_string();
            if (kind == "user") {
                let targs = tail(args);
                let argc = xa_list_len(targs);
                let __th_1 = st;
                let __th_2 = xa_be_x64_stage_argv_loop(targs, 0, argc, fr, loc_map, vmap, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![4, 7, argc], __th_2);
                let __th_4 = xa_be_x64_emit((if (argc == 0) { vec![4, 6, 0] } else { vec![14, 6, 5, xa_be_x64_stage_argv_off(fr, argc)] }), __th_3);
                let __th_5 = xa_be_x64_emit(vec![9, "rt_b_error"], __th_4);
                let __th_6 = xa_be_x64_scrub_stage_slots(argc, fr, __th_5);
                xa_be_x64_emit_mv_fwd_epilogue(fr, __th_6)
            } else if ((kind == "i64") && pairp(tail(args))) {
                let __th_1 = st;
                let __th_2 = xa_be_x64_load_op_gpr(nth(1, args), 7, loc_map, vmap, fr, None, data_map, __th_1);
                let __th_3 = xa_be_x64_emit(vec![1, 6, 7], __th_2);
                xa_be_x64_emit_trap_call(xa_be_x64_trap_label(kind), fr, __th_3)
            } else {
                xa_be_x64_emit_trap_call(xa_be_x64_trap_label(kind), fr, st)
            }
        } else if (opstr == "unreachable") {
            xa_be_x64_emit_trap_call("rt_err_type", fr, st)
        } else {
            panic!("{}", concat("Unknown AIR terminator: ", opstr));
        }
    }
}

/// Gather RA locations, resolved x64 operands, and liveness flags for a catch handler block's parameters.
pub fn xa_be_x64_collect_handler_params(params: Val, loc_map: Val, vmap: Val, fr: Val, ra_acc: Val, xl_acc: Val, live_acc: Val) -> Val {
    if params.is_none() {
        vec![reverse(ra_acc), reverse(xl_acc), reverse(live_acc)]
    } else {
        let pname = xa_air_v_param_name(head(params));
        let vid = vmap.get(pname);
        let live_p = xa_be_x64_fr_live_m(fr).contains_key(vid);
        let raloc = loc_map.get(vid);
        let xloc = xa_be_x64_resolve_loc(raloc, fr);
        xa_be_x64_collect_handler_params(tail(params), loc_map, vmap, fr, cons(raloc, ra_acc), cons(xloc, xl_acc), cons(live_p, live_acc))
    }
}

/// Emit catch-handler landing-pad prologue: restore callee-saved roots from the counted frame
/// and receive single- or multi-value caught payloads while clearing the MV marker.
pub fn xa_be_x64_emit_handler_entry(blk: Val, ctx: Val, st: Val) -> Val {
    let fr = al_at(ctx, 4);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let params = xa_air_blk_params(blk);
    let np = xa_list_len(params);
    let st1 = xa_be_x64_restore_roots_counted(xa_be_x64_fr_saved_roots(fr), 0, st);
    if (np == 0) {
        xa_be_x64_emit(vec![150, 224, 0], st1)
    } else if (np == 1) {
        let p0 = head(params);
        let pname = xa_air_v_param_name(p0);
        let live0 = xa_be_x64_vname_live_p(pname, vmap, xa_be_x64_fr_live_m(fr));
        let st2 = if al_truthy(live0) {
            xa_be_x64_store_gpr(xa_be_x64_vreg_loc(pname, loc_map, vmap, fr), 0, st1)
        } else {
            st1
        };
        xa_be_x64_emit(vec![150, 224, 0], st2)
    } else {
        let hp = xa_be_x64_collect_handler_params(params, loc_map, vmap, fr, None, None, None);
        xa_be_x64_emit_mv_gpr_recv_core(nth(0, hp), nth(1, hp), nth(2, hp), fr, None, st1)
    }
}

/// Check if ins0 (l.load*/l.loadx of i8/i32) + ins1 (l.zext to i64/i32) can fuse directly
pub fn xa_be_x64_fusible_load_zext_p(ins0: Val, ins1: Val, use_cnt_m: Val) -> Val {
    let op1_raw = xa_air_inst_op(ins1);
    let op1 = (if stringp(op1_raw) { op1_raw } else { op1_raw.to_string() });
    if (!(op1 == "l.zext")) {
        None
    } else {
        let op0_raw = xa_air_inst_op(ins0);
        let op0 = (if stringp(op0_raw) { op0_raw } else { op0_raw.to_string() });
        if (!((op0 == "l.load") ||
            (op0 == "l.load.imm") ||
            (op0 == "l.load.vol") ||
            (op0 == "l.load.acq") ||
            (op0 == "l.load.sc") ||
            (op0 == "l.loadx"))) {
            None
        } else {
            let d0s = xa_air_inst_dsts(ins0);
            let d1s = xa_air_inst_dsts(ins1);
            if (!(pairp(d0s) && tail(d0s).is_none() && pairp(d1s) && tail(d1s).is_none())) {
                None
            } else {
                let ld0 = head(d0s);
                let vname = xa_air_v_dst_name(ld0);
                let dty0 = xa_air_v_dst_type(ld0).to_string();
                let args0 = xa_air_inst_args(ins0);
                let has_ty0 = (pairp(args0) && al_eq(xa_air_v_op_tag(head(args0)), sym("imm-type")));
                let mty0 = (if al_truthy(has_ty0) { xa_air_v_op_arg1(head(args0)).to_string() } else { dty0 });
                let args1 = xa_air_inst_args(ins1);
                let has_ty1 = (pairp(args1) && al_eq(xa_air_v_op_tag(head(args1)), sym("imm-type")));
                let src1 = (if al_truthy(has_ty1) { nth(1, args1) } else { head(args1) });
                let dty1 = xa_air_v_dst_type(head(d1s)).to_string();
                (
                    (use_cnt_m.get(vname) == 1) &&
                    (
                        al_eq(xa_air_v_op_tag(src1), sym("var")) &&
                        (
                            (xa_air_v_op_arg1(src1) == vname) &&
                            (
                                ((mty0 == "i8") && ((dty0 == "i8") && ((dty1 == "i64") || (dty1 == "i32")))) ||
                                ((mty0 == "i32") && ((dty0 == "i32") && (dty1 == "i64")))
                            )
                        )
                    )
                )
            }
        }
    }
}

/// Sequentially lower a block's non-fused instructions, threading RA instruction positions for arena scrubbing.
pub fn xa_be_x64_lower_blk_insts(insts: Val, i: Val, n: Val, bstart: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if (i >= n) {
        st
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let vfused = if (al_wrap((i + 1)) < n) {
            xa_be_x64_try_vload_widen(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), ctx, st)
        } else {
            None
        };
        if (!vfused.is_none()) {
            xa_be_x64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, vfused)
        } else if ((al_wrap((i + 1)) < n) &&
            al_truthy(xa_be_x64_fusible_load_zext_p(ins, xa_air_v_inst_at(insts, al_wrap((i + 1))), al_at(ctx, 8)))) {
            let ins1 = xa_air_v_inst_at(insts, al_wrap((i + 1)));
            let op0_raw = xa_air_inst_op(ins);
            let op0 = (if stringp(op0_raw) { op0_raw } else { op0_raw.to_string() });
            let zd0 = head(xa_air_inst_dsts(ins1));
            let zd0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(zd0), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4));
            let dty0 = xa_air_v_dst_type(head(xa_air_inst_dsts(ins)));
            let st1 = if (op0 == "l.loadx") {
                xa_be_x64_emit_loadx_ex(zd0_xloc, xa_air_inst_args(ins), dty0, true, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st)
            } else {
                xa_be_x64_emit_load_ex(zd0_xloc, xa_air_inst_args(ins), dty0, ((op0 == "l.load.acq") || (op0 == "l.load.sc")), true, al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st)
            };
            xa_be_x64_lower_blk_insts(insts, al_wrap((i + 2)), n, bstart, air_fn, ctx, st1)
        } else {
            let ipos = al_wrap((bstart + al_wrap((2 * al_wrap((i + 1))))));
            let op0_raw = xa_air_inst_op(ins);
            let opstr = (if stringp(op0_raw) { op0_raw } else { op0_raw.to_string() });
            let st1 = if (opstr == "l.fma") {
                {
                    let args = xa_air_inst_args(ins);
                    let d0 = head(xa_air_inst_dsts(ins));
                    let d0_xloc = xa_be_x64_vreg_loc(xa_air_v_dst_name(d0), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4));
                    xa_be_x64_emit_fma(d0_xloc, xa_air_v_dst_type(d0), nth(0, args), nth(1, args), nth(2, args), al_at(ctx, 2), al_at(ctx, 3), al_at(ctx, 4), al_at(ctx, 1), st)
                }
            } else {
                xa_be_x64_lower_inst(ins, ipos, air_fn, ctx, st)
            };
            xa_be_x64_lower_blk_insts(insts, al_wrap((i + 1)), n, bstart, air_fn, ctx, st1)
        }
    }
}

/// Fuse `t = v.load (vec f32 4)|(vec i32 4) base off` with a following `v.widen` to 32 bytes of t (t's only use)
/// into one widening load (vcvtps2pd / vpmovsxdq ymm, m128, as the legacy kernels do). Returns the new codegen state,
/// or nil when the pair does not match or an operand is not register-resident (both are then lowered separately).
pub fn xa_be_x64_try_vload_widen(ins0: Val, ins1: Val, ctx: Val, st: Val) -> Val {
    if (!((xa_air_inst_op(ins0).to_string() == "v.load") &&
        (xa_air_inst_op(ins1).to_string() == "v.widen"))) {
        None
    } else {
        let d0s = xa_air_inst_dsts(ins0);
        let d1s = xa_air_inst_dsts(ins1);
        let a0 = xa_air_inst_args(ins0);
        let a1 = xa_air_inst_args(ins1);
        let rem0 = (if (pairp(a0) && al_eq(xa_air_v_op_tag(head(a0)), sym("imm-type"))) { tail(a0) } else { a0 });
        let src1 = if (pairp(a1) && al_eq(xa_air_v_op_tag(head(a1)), sym("imm-type"))) {
            nth(1, a1)
        } else {
            head(a1)
        };
        if (!(pairp(d0s) &&
            tail(d0s).is_none() &&
            pairp(d1s) &&
            tail(d1s).is_none() &&
            pairp(src1) &&
            al_eq(xa_air_v_op_tag(src1), sym("var")) &&
            (xa_air_v_op_arg1(src1) == xa_air_v_dst_name(head(d0s))) &&
            ((al_at(ctx, 8)).get(xa_air_v_dst_name(head(d0s))) == 1) &&
            (xa_be_x64_v_bytes(xa_air_v_dst_type(head(d0s))) == 16) &&
            (xa_be_x64_v_bytes(xa_air_v_dst_type(head(d1s))) == 32))) {
            None
        } else {
            let loc_map = al_at(ctx, 2);
            let vmap = al_at(ctx, 3);
            let fr = al_at(ctx, 4);
            let opc = (if (nth(0, xa_be_x64_vec_info(xa_air_v_dst_type(head(d1s)))) == "f64") { 134 } else { 171 });
            let dx = xa_be_x64_op_xmm_id(xa_be_x64_vreg_loc(xa_air_v_dst_name(head(d1s)), loc_map, vmap, fr));
            let ad = if (dx < 0) {
                None
            } else {
                xa_be_x64_v_addr(nth(0, rem0), nth(1, rem0), loc_map, vmap, fr, st)
            };
            if ad.is_none() {
                None
            } else {
                xa_be_x64_emit(vec![opc, dx, nth(0, ad), nth(1, ad)], nth(2, ad))
            }
        }
    }
}

/// Detect pure boolean-join trampoline blocks J(p) -> (br p T F) [with optional 1-insn b1-normalize/eq0/ne0]
/// Soundness: p (and optional q) have total function use-cnt == 1, so neither T nor F nor any block reads p/q.
pub fn xa_be_x64_bool_join_info(blk: Val, bid: Val, use_cnt_m: Val) -> Val {
    if (bid == 0) {
        None
    } else {
        let battrs = xa_air_blk_attrs(blk);
        if (pairp(battrs) &&
            (al_truthy(xa_air_v_has_attr_p(battrs, "handler")) ||
                al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")))) {
            None
        } else {
            let params = xa_air_blk_params(blk);
            let tm = xa_air_blk_term(blk);
            if (params.is_none() ||
                pairp(tail(params)) ||
                tm.is_none() ||
                (!(xa_air_term_op(tm).to_string() == "br"))) {
                None
            } else {
                let p0 = head(params);
                let pname = xa_air_v_param_name(p0);
                let pty = xa_air_v_param_type(p0);
                let bname = xa_air_blk_name(blk);
                let targs = xa_air_term_args(tm);
                let tc = head(targs);
                let tbref = nth(1, targs);
                let fbref = nth(2, targs);
                let insts = xa_air_blk_insts(blk);
                let ni = xa_air_v_ninsts(insts);
                if (al_truthy(xa_air_v_type_is_p(pty, "val")) ||
                    (!(al_eq(xa_air_v_op_tag(tc), sym("var")))) ||
                    (!(use_cnt_m.get(pname) == 1)) ||
                    (xa_air_v_op_arg1(tbref) == bname) ||
                    (xa_air_v_op_arg1(fbref) == bname)) {
                    None
                } else {
                    let cname = xa_air_v_op_arg1(tc);
                    if ((ni == 0) && (cname == pname)) {
                        vec![tbref, fbref]
                    } else if (ni == 1) {
                        let ins0 = xa_air_v_inst_at(insts, 0);
                        let op0_raw = xa_air_inst_op(ins0);
                        let op0 = (if stringp(op0_raw) { op0_raw } else { op0_raw.to_string() });
                        let d0s = xa_air_inst_dsts(ins0);
                        let a0s = xa_air_inst_args(ins0);
                        if (!(pairp(d0s) &&
                            tail(d0s).is_none() &&
                            (xa_air_v_dst_name(head(d0s)) == cname) &&
                            (use_cnt_m.get(cname) == 1))) {
                            None
                        } else if (((op0 == "l.ne") || (op0 == "l.eq")) &&
                            al_truthy({
                                let x0 = nth(0, a0s);
                                let x1 = nth(1, a0s);
                                (
                                    (
                                        al_eq(xa_air_v_op_tag(x0), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(x0) == pname) &&
                                            (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) && (xa_air_v_op_arg1(x1) == 0))
                                        )
                                    ) ||
                                    (
                                        al_eq(xa_air_v_op_tag(x1), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(x1) == pname) &&
                                            (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) && (xa_air_v_op_arg1(x0) == 0))
                                        )
                                    )
                                )
                            })) {
                            if (op0 == "l.eq") {
                                vec![fbref, tbref]
                            } else {
                                vec![tbref, fbref]
                            }
                        } else if (al_truthy(xa_air_v_type_is_p(pty, "b1")) &&
                            (op0 == "l.and") &&
                            al_truthy({
                                let x0 = nth(0, a0s);
                                let x1 = nth(1, a0s);
                                (
                                    (
                                        al_eq(xa_air_v_op_tag(x0), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(x0) == pname) &&
                                            (al_eq(xa_air_v_op_tag(x1), sym("imm-i")) && (xa_air_v_op_arg1(x1) == 1))
                                        )
                                    ) ||
                                    (
                                        al_eq(xa_air_v_op_tag(x1), sym("var")) &&
                                        (
                                            (xa_air_v_op_arg1(x1) == pname) &&
                                            (al_eq(xa_air_v_op_tag(x0), sym("imm-i")) && (xa_air_v_op_arg1(x0) == 1))
                                        )
                                    )
                                )
                            })) {
                            vec![tbref, fbref]
                        } else if (al_truthy(xa_air_v_type_is_p(pty, "b1")) && (op0 == "l.zext")) {
                            let has_ty = (pairp(a0s) && al_eq(xa_air_v_op_tag(head(a0s)), sym("imm-type")));
                            let s0 = (if al_truthy(has_ty) { nth(1, a0s) } else { head(a0s) });
                            if (al_eq(xa_air_v_op_tag(s0), sym("var")) && (xa_air_v_op_arg1(s0) == pname)) {
                                vec![tbref, fbref]
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }
        }
    }
}

pub fn xa_be_x64_build_bool_joins(blks: Val, i: Val, n: Val, use_cnt_m: Val, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let info = xa_be_x64_bool_join_info(blk, i, use_cnt_m);
        xa_be_x64_build_bool_joins(blks, al_wrap((i + 1)), n, use_cnt_m, (if info.is_none() { m } else { map_put(m, xa_air_blk_name(blk), info) }))
    }
}

pub fn xa_be_x64_resolve_bref(bref: Val, bjoin_m: Val, hops: Val) -> Val {
    if ((hops <= 0) || bjoin_m.is_none()) {
        bref
    } else {
        let bname = xa_air_v_op_arg1(bref);
        let bargs = xa_air_v_op_arg2(bref);
        let ent = (if (pairp(bargs) && tail(bargs).is_none()) { bjoin_m.get(bname) } else { None });
        if ((!ent.is_none()) && al_eq(xa_air_v_op_tag(head(bargs)), sym("imm-i"))) {
            let nxt = (if (xa_air_v_op_arg1(head(bargs)) == 0) { nth(1, ent) } else { nth(0, ent) });
            xa_be_x64_resolve_bref(nxt, bjoin_m, al_wrap((hops - 1)))
        } else {
            bref
        }
    }
}

pub fn xa_be_x64_norm_term_bjoin(term: Val, bjoin_m: Val) -> Val {
    if (term.is_none() ||
        bjoin_m.is_none() ||
        al_truthy({
            let top = xa_air_term_op(term);
            (!((if stringp(top) { top } else { top.to_string() }) == "jump"))
        })) {
        term
    } else {
        let bref = head(xa_air_term_args(term));
        let bname = xa_air_v_op_arg1(bref);
        let bargs = xa_air_v_op_arg2(bref);
        let ent = (if (pairp(bargs) && tail(bargs).is_none()) { bjoin_m.get(bname) } else { None });
        if ent.is_none() {
            term
        } else {
            let a0 = head(bargs);
            if al_eq(xa_air_v_op_tag(a0), sym("var")) {
                xa_air_mk_term(
                    sym("br"),
                    vec![
                        a0,
                        xa_be_x64_resolve_bref(nth(0, ent), bjoin_m, 5),
                        xa_be_x64_resolve_bref(nth(1, ent), bjoin_m, 5)
                    ],
                    None,
                    None
                )
            } else if al_eq(xa_air_v_op_tag(a0), sym("imm-i")) {
                xa_air_mk_term(sym("jump"), vec![xa_be_x64_resolve_bref(bref, bjoin_m, 6)], None, None)
            } else {
                term
            }
        }
    }
}

/// Emit all blocks in hot-before-cold order with 16B loop-header alignment, sandbox loop-header fuel ticks, handler
/// entries, and cmp+br fusion.
pub fn xa_be_x64_lower_blks_loop(ord: Val, air_fn: Val, ctx: Val, st: Val) -> Val {
    if ord.is_none() {
        st
    } else {
        let bid = head(ord);
        let next_bid = (if pairp(tail(ord)) { head(tail(ord)) } else { None });
        let blk = xa_air_v_blk_at(xa_air_fn_blocks(air_fn), bid);
        let blbl = (al_at(ctx, 6)).get(bid);
        let ivinfo = xa_air_ra_res_ivinfo(al_at(ctx, 5));
        let bsh = xa_air_ra_ivinfo_blk_spans(ivinfo).get(bid);
        let bstart = (if bsh.is_none() { 0 } else { head(bsh) });
        let battrs = xa_air_blk_attrs(blk);
        let align_m = al_at(ctx, 10);
        let align_record = (if align_m.is_none() { None } else { align_m.get(bid) });
        let lh_align_p = if al_eq(align_record, sym("body")) {
            true
        } else {
            if align_record.is_none() {
                if (!(bid == 0)) {
                    (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "loop-header") } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        };
        let st_al = (if al_truthy(lh_align_p) { xa_be_x64_emit(vec![51], st) } else { st });
        let st0 = xa_be_x64_emit(vec![0, blbl], st_al);
        let lh_tick_p = if al_truthy(xa_cmod_sandbox_p(nth(2, st0))) {
            if pairp(battrs) {
                if al_truthy(xa_air_v_has_attr_p(battrs, "loop-header")) {
                    (!(al_truthy(xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "noguard"))))
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        let st0b = if al_truthy(lh_tick_p) {
            xa_be_x64_emit_sb_fuel_loop(xa_be_x64_fr_frameless_p(al_at(ctx, 4)), st0)
        } else {
            st0
        };
        let handler_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "handler") } else { None });
        let st1 = (if al_truthy(handler_p) { xa_be_x64_emit_handler_entry(blk, ctx, st0b) } else { st0b });
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let orig_term = xa_air_blk_term(blk);
        let term = xa_be_x64_norm_term_bjoin(orig_term, al_at(ctx, 9));
        let from_bjoin_p = (!(al_eq(term, orig_term)));
        let fkind = xa_be_x64_fusible_br_kind(insts, ni, term, al_at(ctx, 8), air_fn, ctx, from_bjoin_p);
        let emit_n = (if (fkind == 2) { al_wrap((ni - 2)) } else { (if (fkind == 1) { al_wrap((ni - 1)) } else { ni }) });
        let st2 = xa_be_x64_lower_blk_insts(insts, 0, emit_n, bstart, air_fn, ctx, st1);
        let st3 = (if (fkind == 2) { xa_be_x64_lower_fused_and_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 2))), xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) } else { (if (fkind == 1) { xa_be_x64_lower_fused_br(bid, xa_air_v_inst_at(insts, al_wrap((ni - 1))), term, next_bid, air_fn, ctx, st2) } else { xa_be_x64_lower_term(bid, term, next_bid, air_fn, ctx, st2) }) });
        xa_be_x64_lower_blks_loop(tail(ord), air_fn, ctx, st3)
    }
}

/// Partition the RA block order so non-entry `cold` blocks are deferred after hot blocks to improve I-cache locality.
pub fn xa_be_x64_partition_cold_order_ex(ord: Val, blks: Val, bjoin_m: Val, hot_acc: Val, cold_acc: Val) -> Val {
    if ord.is_none() {
        xa_append_fast(reverse(hot_acc), reverse(cold_acc))
    } else {
        let bid = head(ord);
        let blk = xa_air_v_blk_at(blks, bid);
        let cold_p = if (!(bid == 0)) {
            al_or(
                if pairp(xa_air_blk_attrs(blk)) {
                    xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "cold")
                } else {
                    None
                },
                || ((!bjoin_m.is_none()) && bjoin_m.contains_key(xa_air_blk_name(blk)))
            )
        } else {
            None
        };
        if al_truthy(cold_p) {
            xa_be_x64_partition_cold_order_ex(tail(ord), blks, bjoin_m, hot_acc, cons(bid, cold_acc))
        } else {
            xa_be_x64_partition_cold_order_ex(tail(ord), blks, bjoin_m, cons(bid, hot_acc), cold_acc)
        }
    }
}

pub fn xa_be_x64_partition_cold_order(ord: Val, blks: Val, hot_acc: Val, cold_acc: Val) -> Val {
    xa_be_x64_partition_cold_order_ex(ord, blks, None, hot_acc, cold_acc)
}

/// Pre-allocate a unique `.Lb_*` code label for every block id in the function.
pub fn xa_be_x64_alloc_blk_lbls(i: Val, n: Val, lbl_map: Val, cmod: Val) -> Val {
    if (i >= n) {
        cons(lbl_map, cmod)
    } else {
        let lp = xa_cmod_label(".Lb_", cmod);
        xa_be_x64_alloc_blk_lbls(al_wrap((i + 1)), n, map_put(lbl_map, i, head(lp)), tail(lp))
    }
}

/// Validate that an IR register operand is an integer hardware register index in 0..15.
pub fn xa_be_x64_chk_reg_p(r: Val) -> Val {
    (numberp(r) && ((r >= 0) && (r <= 15)))
}

/// Validate that a condition code string is a legal x86-64 jcc/setcc/cmovcc mnemonic.
pub fn xa_be_x64_chk_cc_p(cc: Val) -> Val {
    (
        stringp(cc) &&
        (
            (cc == "o") ||
            (
                (cc == "no") ||
                (
                    (cc == "b") ||
                    (
                        (cc == "ae") ||
                        (
                            (cc == "e") ||
                            (
                                (cc == "ne") ||
                                (
                                    (cc == "be") ||
                                    (
                                        (cc == "a") ||
                                        (
                                            (cc == "s") ||
                                            ((cc == "ns") || ((cc == "l") || ((cc == "ge") || ((cc == "le") || (cc == "g")))))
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
}

/// Validate one emitted x86-64 IR instruction's opcode range, register indices, imm32 bounds,
/// shift counts, and SIB index legality (rejecting rsp as SIB index).
pub fn xa_be_x64_chk_one_inst(ins: Val, idx: Val, errs: Val) -> Val {
    if (!pairp(ins)) {
        cons(concat("non-pair IR instruction at #", idx.to_string()), errs)
    } else {
        let op = head(ins);
        if (!numberp(op)) {
            cons(concat("non-integer opcode at #", idx.to_string()), errs)
        } else if ((op < 0) || (op > 176) || (op == 146) || (op == 147) || (op == 149)) {
            cons(concat("opcode out of range 0..176 at #", idx.to_string()), errs)
        } else if (op == 0) {
            if (nth(1, ins)).is_none() {
                cons(concat("missing label name at #", idx.to_string()), errs)
            } else {
                errs
            }
        } else if ((op == 7) || (op == 8) || (op == 9)) {
            if (nth(1, ins)).is_none() {
                cons(concat("missing jump/call target at #", idx.to_string()), errs)
            } else {
                errs
            }
        } else if ((op == 5) || (op == 6)) {
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) && (!(nth(2, ins)).is_none())) {
                errs
            } else {
                cons(concat("invalid jcc operand at #", idx.to_string()), errs)
            }
        } else if (op == 4) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) && numberp(nth(2, ins))) {
                errs
            } else {
                cons(concat("invalid mov-ri operand at #", idx.to_string()), errs)
            }
        } else if ((op == 10) || (op == 11) || (op == 12) || (op == 13) || (op == 31) || (op == 32) || (op == 33)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                numberp(nth(2, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid reg-imm32 operand at #", idx.to_string()), errs)
            }
        } else if ((op == 34) || (op == 35) || (op == 36) || (op == 137)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                numberp(nth(2, ins)) &&
                (nth(2, ins) >= 0) &&
                (nth(2, ins) <= 63)) {
                errs
            } else {
                cons(concat("invalid shift/rot imm operand at #", idx.to_string()), errs)
            }
        } else if ((op == 15) || (op == 16)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) && (!(nth(2, ins)).is_none())) {
                errs
            } else {
                cons(concat("invalid rip load operand at #", idx.to_string()), errs)
            }
        } else if (op == 17) {
            if ((!(nth(1, ins)).is_none()) && al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid rip store operand at #", idx.to_string()), errs)
            }
        } else if ((op == 18) ||
            (op == 19) ||
            (op == 57) ||
            (op == 58) ||
            (op == 59) ||
            (op == 60) ||
            (op == 61) ||
            (op == 62) ||
            (op == 63) ||
            (op == 64) ||
            (op == 65) ||
            (op == 66) ||
            (op == 67) ||
            (op == 138)) {
            if al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) {
                errs
            } else {
                cons(concat("invalid unary/shift reg operand at #", idx.to_string()), errs)
            }
        } else if (op == 20) {
            if (numberp(nth(1, ins)) && al_truthy(xa_be_x64_i32_fits(nth(1, ins)))) {
                errs
            } else {
                cons(concat("invalid push-i operand at #", idx.to_string()), errs)
            }
        } else if (op == 70) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                numberp(nth(2, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid mov-rgs operand at #", idx.to_string()), errs)
            }
        } else if (op == 71) {
            if (numberp(nth(1, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid mov-gsr operand at #", idx.to_string()), errs)
            }
        } else if (op == 77) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                numberp(nth(3, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid imul-rri operand at #", idx.to_string()), errs)
            }
        } else if ((op == 1) ||
            (op == 22) ||
            (op == 23) ||
            (op == 24) ||
            (op == 25) ||
            (op == 26) ||
            (op == 27) ||
            (op == 28) ||
            (op == 29) ||
            (op == 30) ||
            (op == 37) ||
            (op == 56) ||
            (op == 69) ||
            (op == 78) ||
            (op == 79) ||
            (op == 80) ||
            (op == 82) ||
            (op == 83) ||
            (op == 84) ||
            (op == 85) ||
            (op == 86) ||
            (op == 87) ||
            (op == 88) ||
            (op == 89) ||
            (op == 90) ||
            (op == 91) ||
            (op == 92) ||
            (op == 93) ||
            (op == 94) ||
            (op == 99) ||
            (op == 100) ||
            (op == 101) ||
            (op == 102) ||
            (op == 116) ||
            (op == 117) ||
            (op == 118) ||
            (op == 119) ||
            (op == 132) ||
            (op == 133) ||
            (op == 139) ||
            (op == 163) ||
            (op == 152) ||
            (op == 153) ||
            (op == 154) ||
            (op == 156) ||
            (op == 158) ||
            (op == 159) ||
            (op == 160) ||
            (op == 164) ||
            (op == 165) ||
            (op == 166) ||
            (op == 167) ||
            (op == 168) ||
            (op == 169) ||
            (op == 170) ||
            (op == 173)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) && al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid reg operand at #", idx.to_string()), errs)
            }
        } else if ((op == 155) || (op == 157)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                numberp(nth(3, ins)) &&
                (nth(3, ins) >= 0) &&
                (nth(3, ins) <= 255)) {
                errs
            } else {
                cons(concat("invalid xxi imm8 operand at #", idx.to_string()), errs)
            }
        } else if ((op == 2) ||
            (op == 14) ||
            (op == 38) ||
            (op == 81) ||
            (op == 95) ||
            (op == 97) ||
            (op == 114) ||
            (op == 135) ||
            (op == 143) ||
            (op == 106) ||
            (op == 111) ||
            (op == 121) ||
            (op == 126) ||
            (op == 127) ||
            (op == 134) ||
            (op == 171)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                numberp(nth(3, ins))) {
                errs
            } else {
                cons(concat("invalid mem load operand at #", idx.to_string()), errs)
            }
        } else if ((op == 3) ||
            (op == 39) ||
            (op == 72) ||
            (op == 73) ||
            (op == 74) ||
            (op == 96) ||
            (op == 98) ||
            (op == 115) ||
            (op == 136) ||
            (op == 144) ||
            (op == 107) ||
            (op == 122) ||
            (op == 128) ||
            (op == 151)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                numberp(nth(2, ins)) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid mem store operand at #", idx.to_string()), errs)
            }
        } else if (op == 140) {
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) && al_truthy(xa_be_x64_chk_reg_p(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid setcc operand at #", idx.to_string()), errs)
            }
        } else if (op == 141) {
            if al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) {
                errs
            } else {
                cons(concat("invalid movzx-rb operand at #", idx.to_string()), errs)
            }
        } else if (op == 142) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                numberp(nth(2, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(2, ins))) &&
                numberp(nth(3, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid mov-mi64 operand at #", idx.to_string()), errs)
            }
        } else if (op == 145) {
            let wty = nth(1, ins);
            if (numberp(wty) &&
                ((wty == 8) || (wty == 16) || (wty == 32)) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid movsx-rr operand at #", idx.to_string()), errs)
            }
        } else if (op == 148) {
            let sc = nth(4, ins);
            let dp = nth(5, ins);
            if (!(al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins))))) {
                cons(concat("invalid lea-sib reg at #", idx.to_string()), errs)
            } else if (nth(3, ins) == 4) {
                cons(concat("illegal rsp lea-sib index at #", idx.to_string()), errs)
            } else if (!(numberp(sc) && (sc >= 0) && (sc <= 3) && numberp(dp) && al_truthy(xa_be_x64_i32_fits(dp)))) {
                cons(concat("invalid lea-sib scale/disp at #", idx.to_string()), errs)
            } else {
                errs
            }
        } else if (op == 150) {
            if (numberp(nth(1, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(1, ins))) &&
                numberp(nth(2, ins)) &&
                al_truthy(xa_be_x64_i32_fits(nth(2, ins)))) {
                errs
            } else {
                cons(concat("invalid mov-gsi64 operand at #", idx.to_string()), errs)
            }
        } else if ((op == 40) ||
            (op == 41) ||
            (op == 42) ||
            (op == 43) ||
            (op == 44) ||
            (op == 45) ||
            (op == 120)) {
            let idx_r = (if ((op == 41) || (op == 43) || (op == 45)) { nth(2, ins) } else { nth(3, ins) });
            let t4 = tail(tail(tail(tail(ins))));
            if (!(al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins))))) {
                cons(concat("invalid SIB reg at #", idx.to_string()), errs)
            } else if (idx_r == 4) {
                cons(concat("illegal rsp SIB index at #", idx.to_string()), errs)
            } else if (pairp(t4) && (!(numberp(head(t4)) && al_truthy(xa_be_x64_i32_fits(head(t4)))))) {
                cons(concat("invalid SIB disp at #", idx.to_string()), errs)
            } else {
                errs
            }
        } else if ((op == 108) ||
            (op == 109) ||
            (op == 110) ||
            (op == 113) ||
            (op == 123) ||
            (op == 124) ||
            (op == 125) ||
            (op == 129) ||
            (op == 130) ||
            (op == 131) ||
            (op == 161) ||
            (op == 162) ||
            (op == 172) ||
            (op == 174) ||
            (op == 175) ||
            (op == 176)) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid 3-reg AVX operand at #", idx.to_string()), errs)
            }
        } else if (op == 112) {
            if (al_truthy(xa_be_x64_chk_reg_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                numberp(nth(3, ins))) {
                errs
            } else {
                cons(concat("invalid vextractf128 operand at #", idx.to_string()), errs)
            }
        } else if (op == 76) {
            if (al_truthy(xa_be_x64_chk_cc_p(nth(1, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(2, ins))) &&
                al_truthy(xa_be_x64_chk_reg_p(nth(3, ins)))) {
                errs
            } else {
                cons(concat("invalid cmovcc at #", idx.to_string()), errs)
            }
        } else {
            errs
        }
    }
}

/// Detect whether an IR instruction dereferences a negative `[rbp - k]` offset (illegal in frameless leaves).
/// Detect an instruction addressing `[rbp - k]` (k > 0); used for frameless retry and post-emission frame checks, so
/// its store list must stay in sync with `xa-be-x64-ins-rbp-below-p` (incl. SHA-NI `movdqu-mx`, opcode 151).
pub fn xa_be_x64_chk_neg_rbp_p(ins: Val) -> Val {
    if (!pairp(ins)) {
        None
    } else {
        let op = head(ins);
        if ((op == 2) ||
            (op == 14) ||
            (op == 38) ||
            (op == 81) ||
            (op == 95) ||
            (op == 97) ||
            (op == 114) ||
            (op == 135) ||
            (op == 143) ||
            (op == 106) ||
            (op == 111) ||
            (op == 121) ||
            (op == 126) ||
            (op == 127) ||
            (op == 134) ||
            (op == 171)) {
            ((nth(2, ins) == 5) && (numberp(nth(3, ins)) && (nth(3, ins) < 0)))
        } else if ((op == 3) ||
            (op == 39) ||
            (op == 72) ||
            (op == 73) ||
            (op == 74) ||
            (op == 96) ||
            (op == 98) ||
            (op == 115) ||
            (op == 136) ||
            (op == 142) ||
            (op == 144) ||
            (op == 107) ||
            (op == 122) ||
            (op == 128) ||
            (op == 151)) {
            ((nth(1, ins) == 5) && (numberp(nth(2, ins)) && (nth(2, ins) < 0)))
        } else if (op == 148) {
            ((nth(2, ins) == 5) && (numberp(nth(5, ins)) && (nth(5, ins) < 0)))
        } else if ((op == 40) || (op == 42) || (op == 44) || (op == 120)) {
            let t4 = tail(tail(tail(tail(ins))));
            ((nth(2, ins) == 5) && (pairp(t4) && (numberp(head(t4)) && (head(t4) < 0))))
        } else if ((op == 41) || (op == 43) || (op == 45)) {
            let t4 = tail(tail(tail(tail(ins))));
            ((nth(1, ins) == 5) && (pairp(t4) && (numberp(head(t4)) && (head(t4) < 0))))
        } else {
            None
        }
    }
}

/// Scan an emitted IR list for any negative `[rbp - k]` access to trigger 2-pass frameless fallback.
pub fn xa_be_x64_ir_uses_neg_rbp_p(ir: Val) -> Val {
    if ir.is_none() {
        None
    } else if al_truthy(xa_be_x64_chk_neg_rbp_p(head(ir))) {
        true
    } else {
        xa_be_x64_ir_uses_neg_rbp_p(tail(ir))
    }
}

/// Single-pass IR scanner verifying per-instruction syntax, stack guard presence, frame prologue,
/// push-i GC header, negative rbp usage, and local label definitions/references.
pub fn xa_be_x64_chk_scan_loop(xs: Val, idx: Val, has_guard: Val, has_push_rbp: Val, has_mov_rbp: Val, push_i_val: Val, uses_neg_rbp: Val, defined_lbls: Val, ref_lbls: Val, errs: Val) -> Val {
    if xs.is_none() {
        vec![has_guard, has_push_rbp, has_mov_rbp, push_i_val, defined_lbls, ref_lbls, errs, uses_neg_rbp]
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { -1 });
        let e1 = xa_be_x64_chk_one_inst(ins, idx, errs);
        let hg1 = if al_truthy(has_guard) {
            has_guard
        } else {
            (
                pairp(tail(xs)) &&
                (
                    pairp(tail(tail(xs))) &&
                    (
                        (ins == vec![70, 11, 504]) &&
                        (
                            (head(tail(xs)) == vec![22, 4, 11]) &&
                            (head(tail(tail(xs))) == vec![5, "be", "rt_sb_stack_err"])
                        )
                    )
                )
            )
        };
        let hpr = (if al_truthy(has_push_rbp) { has_push_rbp } else { (ins == vec![18, 5]) });
        let hmr = (if al_truthy(has_mov_rbp) { has_mov_rbp } else { (ins == vec![1, 5, 4]) });
        let unr = (if al_truthy(uses_neg_rbp) { uses_neg_rbp } else { xa_be_x64_chk_neg_rbp_p(ins) });
        let piv = if (push_i_val.is_none() && (op == 20) && pairp(tail(ins))) {
            nth(1, ins)
        } else {
            push_i_val
        };
        let dl1 = (if (op == 0) { map_put(defined_lbls, nth(1, ins), true) } else { defined_lbls });
        let rl1 = (if ((op == 7) || (op == 8)) { cons(nth(1, ins), ref_lbls) } else { (if ((op == 5) || (op == 6)) { cons(nth(2, ins), ref_lbls) } else { ref_lbls }) });
        xa_be_x64_chk_scan_loop(tail(xs), al_wrap((idx + 1)), hg1, hpr, hmr, piv, unr, dl1, rl1, e1)
    }
}

/// Verify that every numeric local branch target referenced in the IR has a matching label definition.
pub fn xa_be_x64_chk_local_refs(refs: Val, defined_lbls: Val, errs: Val) -> Val {
    if refs.is_none() {
        errs
    } else {
        let lbl = head(refs);
        if (numberp(lbl) && (!defined_lbls.contains_key(lbl))) {
            xa_be_x64_chk_local_refs(tail(refs), defined_lbls, cons(concat("undefined local numeric label: ", lbl.to_string()), errs))
        } else {
            xa_be_x64_chk_local_refs(tail(refs), defined_lbls, errs)
        }
    }
}

/// Run post-emission structural verification on a compiled x86-64 IR function (entry label,
/// stack guard, frameless safety, counted frame header >= n-gc-slots, and resolved local labels).
pub fn xa_be_x64_check_ir_opts(x86_ir_list: Val, counted_p: Val, n_gc_slots: Val, noguard_p: Val) -> Val {
    if (x86_ir_list.is_none() || (!pairp(head(x86_ir_list))) || (!(head(head(x86_ir_list)) == 0))) {
        cons(None, vec!["x86-ir-list must start with (0 fn-lbl)"])
    } else {
        let sr = xa_be_x64_chk_scan_loop(x86_ir_list, 0, None, None, None, None, None, HashMap::new(), None, None);
        let has_guard = nth(0, sr);
        let has_push = nth(1, sr);
        let has_mov = nth(2, sr);
        let push_i_val = nth(3, sr);
        let def_lbls = nth(4, sr);
        let ref_lbls = nth(5, sr);
        let e0 = nth(6, sr);
        let uses_neg_rbp = nth(7, sr);
        let e1 = if (al_truthy(noguard_p) || al_truthy(has_guard)) {
            e0
        } else {
            cons("missing entry stack guard (gs:[504])", e0)
        };
        let e1b = if (al_truthy(uses_neg_rbp) && (!(al_truthy(has_push) && al_truthy(has_mov)))) {
            cons("frameless function accesses negative [rbp-k] frame offset", e1)
        } else {
            e1
        };
        let e2 = if al_truthy(counted_p) {
            (if (!(al_truthy(has_push) && al_truthy(has_mov))) { cons("counted frame missing push rbp; mov rbp, rsp", e1b) } else { (if (push_i_val.is_none() || (push_i_val < n_gc_slots)) { cons("counted frame push-i header smaller than n-gc-slots", e1b) } else { e1b }) })
        } else {
            e1b
        };
        let e3 = xa_be_x64_chk_local_refs(ref_lbls, def_lbls, e2);
        let final_errs = reverse(e3);
        cons(final_errs.is_none(), final_errs)
    }
}

/// Value of the first push-i of a function's IR (its counted-frame header), or nil. At -O2 a header below n-gc-slots
/// is the xa-gcd-run prologue (running or floor count); the checker then only requires it to cover the saved roots.
pub fn xa_be_x64_ir_first_pushi(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == 20) {
        nth(1, head(xs))
    } else {
        xa_be_x64_ir_first_pushi(tail(xs))
    }
}

/// Run post-emission x86-64 IR verification with stack guard enforcement enabled.
pub fn xa_be_x64_check_ir(x86_ir_list: Val, counted_p: Val, n_gc_slots: Val) -> Val {
    xa_be_x64_check_ir_opts(x86_ir_list, counted_p, n_gc_slots, None)
}

/// Emit prologue, entry parameter setup, and lowered hot+cold blocks into one x86-64 IR instruction list.
pub fn xa_be_x64_peep_al_get(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (head(head(al)) == k) {
        tail(head(al))
    } else {
        xa_be_x64_peep_al_get(k, tail(al))
    }
}

pub fn xa_be_x64_peep_al_del_copy(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if ((head(p) == r) || (tail(p) == r)) {
            xa_be_x64_peep_al_del_copy(r, tail(al), acc)
        } else {
            xa_be_x64_peep_al_del_copy(r, tail(al), cons(p, acc))
        }
    }
}

pub fn xa_be_x64_peep_al_del_and(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if ((head(p) == r) || (head(tail(p)) == r)) {
            xa_be_x64_peep_al_del_and(r, tail(al), acc)
        } else {
            xa_be_x64_peep_al_del_and(r, tail(al), cons(p, acc))
        }
    }
}

pub fn xa_be_x64_peep_al_del_slot_reg(r: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (tail(p) == r) {
            xa_be_x64_peep_al_del_slot_reg(r, tail(al), acc)
        } else {
            xa_be_x64_peep_al_del_slot_reg(r, tail(al), cons(p, acc))
        }
    }
}

pub fn xa_be_x64_peep_al_del_slot_off(off: Val, al: Val, acc: Val) -> Val {
    if al.is_none() {
        acc
    } else {
        let p = head(al);
        if (head(p) == off) {
            xa_be_x64_peep_al_del_slot_off(off, tail(al), acc)
        } else {
            xa_be_x64_peep_al_del_slot_off(off, tail(al), cons(p, acc))
        }
    }
}

/// Drops leading local labels that no jump references (fallthrough-only block entries) from an IR suffix
/// (`ref-m` is the `(referenced-labels . flag-users)` pair of `xa-be-x64-peep-label-info`).
pub fn xa_be_x64_peep_skip_unref_lbls(xs: Val, ref_m: Val) -> Val {
    if (pairp(xs) &&
        (head(head(xs)) == 0) &&
        al_truthy(xa_be_x64_peep_local_lbl_p(nth(1, head(xs)))) &&
        (!(head(ref_m).contains_key(nth(1, head(xs)))))) {
        xa_be_x64_peep_skip_unref_lbls(tail(xs), ref_m)
    } else {
        xs
    }
}

pub fn xa_be_x64_peep_local_lbl_p(lbl: Val) -> Val {
    (
        numberp(lbl) ||
        (stringp(lbl) && ((lbl.len() >= 2) && ((al_at(lbl, 0) == 46) && (al_at(lbl, 1) == 76))))
    )
}

/// Collect referenced labels and independently prove which label entries discard incoming flags.
pub fn xa_be_x64_peep_label_info(xs: Val, ref_m: Val, flag_m: Val) -> Val {
    if xs.is_none() {
        cons(ref_m, flag_m)
    } else {
        let ins = head(xs);
        let op = head(ins);
        match op {
            0 => {
                xa_be_x64_peep_label_info(tail(xs), ref_m, if al_truthy(xa_be_x64_peep_flags_dead_next_p(tail(xs), None, 8)) {
                    map_put(flag_m, nth(1, ins), true)
                } else {
                    flag_m
                })
            }
            5 | 6 | 15 | 16 => {
                let l = nth(2, ins);
                xa_be_x64_peep_label_info(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }), flag_m)
            }
            7 | 8 | 17 | 47 => {
                let l = nth(1, ins);
                xa_be_x64_peep_label_info(tail(xs), (if ref_m.contains_key(l) { ref_m } else { map_put(ref_m, l, true) }), flag_m)
            }
            _ => {
                xa_be_x64_peep_label_info(tail(xs), ref_m, flag_m)
            }
        }
    }
}

/// Recognize complete arithmetic flag overwrites and AIR ABI calls/returns, which pass no flags.
pub fn xa_be_x64_peep_flag_sink_p(op: Val) -> Val {
    (
        (op == 9) ||
        (
            (op == 10) ||
            (
                (op == 11) ||
                (
                    (op == 12) ||
                    (
                        (op == 13) ||
                        (
                            (op == 21) ||
                            (
                                (op == 22) ||
                                (
                                    (op == 23) ||
                                    (
                                        (op == 24) ||
                                        (
                                            (op == 25) ||
                                            (
                                                (op == 26) ||
                                                (
                                                    (op == 27) ||
                                                    (
                                                        (op == 28) ||
                                                        ((op == 31) || ((op == 32) || ((op == 33) || ((op == 69) || ((op == 91) || (op == 163))))))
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
}

/// Allow straight-line copies and address calculations between a zero and its flag overwrite.
pub fn xa_be_x64_peep_flag_transp_p(op: Val) -> Val {
    match op {
        0 | 1 | 2 | 3 | 4 | 14 | 15 | 16 | 17 | 18 | 19 | 20 | 38 | 39 | 40 | 41 | 42 | 43 | 44 | 45 | 51 | 56 | 70 | 71 | 79 | 80 | 81 | 92 | 93 | 94 | 95 | 96 | 97 | 98 | 114 | 115 | 120 | 135 | 136 | 141 | 142 | 143 | 144 | 145 | 148 | 150 | 151 | 152 => {
            true
        }
        _ => {
            None
        }
    }
}

/// Look through a bounded run of transparent instructions or to a separately proven jump target.
pub fn xa_be_x64_peep_flags_dead_next_p(rest: Val, flag_m: Val, fuel: Val) -> Val {
    if (rest.is_none() || (fuel <= 0)) {
        None
    } else {
        let ins = head(rest);
        let op = head(ins);
        if al_truthy(xa_be_x64_peep_flag_sink_p(op)) {
            (!al_truthy(xa_peep_nop_p(ins)))
        } else if ((op == 7) || (op == 8)) {
            ((!flag_m.is_none()) && flag_m.contains_key(nth(1, ins)))
        } else if al_truthy(xa_be_x64_peep_flag_transp_p(op)) {
            xa_be_x64_peep_flags_dead_next_p(tail(rest), flag_m, al_wrap((fuel - 1)))
        } else {
            None
        }
    }
}

/// Check whether target-lbl appears among consecutive leading labels or align16 NOPs of xs.
pub fn xa_be_x64_peep_leading_lbl_p(xs: Val, target_lbl: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (op == 0) {
            if (nth(1, ins) == target_lbl) {
                true
            } else {
                xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
            }
        } else if (op == 51) {
            xa_be_x64_peep_leading_lbl_p(tail(xs), target_lbl)
        } else {
            None
        }
    }
}

/// Strictly check whether ins1 unconditionally overwrites GPR d without reading d.
pub fn xa_be_x64_peep_overwrites_gpr_p(ins1: Val, d: Val) -> Val {
    let op1 = head(ins1);
    if (op1 == 1) {
        ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
    } else if (op1 == 4) {
        (nth(1, ins1) == d)
    } else if (op1 == 2) {
        ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
    } else if (op1 == 14) {
        ((nth(1, ins1) == d) && (!(nth(2, ins1) == d)))
    } else if ((op1 == 27) || (op1 == 163)) {
        ((nth(1, ins1) == d) && (nth(2, ins1) == d))
    } else {
        None
    }
}

/// Clean up fallthrough jmp/jcc or jcc-over-jmp at the tail of acc immediately before label lbl.
pub fn xa_be_x64_peep_trim_acc_lbl(acc: Val, lbl: Val) -> Val {
    if acc.is_none() {
        acc
    } else {
        let p0 = head(acc);
        let op0 = head(p0);
        if ((op0 == 7) && (nth(1, p0) == lbl)) {
            xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if ((op0 == 5) && (nth(2, p0) == lbl)) {
            xa_be_x64_peep_trim_acc_lbl(tail(acc), lbl)
        } else if ((op0 == 7) &&
            pairp(tail(acc)) &&
            (head(head(tail(acc))) == 5) &&
            (nth(2, head(tail(acc))) == lbl)) {
            cons(vec![5, xa_be_x64_invert_cc(nth(1, head(tail(acc)))), nth(1, p0)], tail(tail(acc)))
        } else {
            acc
        }
    }
}

pub fn xa_be_x64_peep_single_gpr_def_p(op: Val) -> Val {
    (
        (op == 1) ||
        (
            (op == 2) ||
            (
                (op == 4) ||
                (
                    (op == 11) ||
                    (
                        (op == 12) ||
                        (
                            (op == 14) ||
                            (
                                (op == 15) ||
                                (
                                    (op == 16) ||
                                    (
                                        (op == 23) ||
                                        (
                                            (op == 24) ||
                                            (
                                                (op == 25) ||
                                                (
                                                    (op == 26) ||
                                                    (
                                                        (op == 27) ||
                                                        (
                                                            (op == 29) ||
                                                            (
                                                                (op == 30) ||
                                                                (
                                                                    (op == 31) ||
                                                                    (
                                                                        (op == 32) ||
                                                                        (
                                                                            (op == 33) ||
                                                                            (
                                                                                (op == 34) ||
                                                                                (
                                                                                    (op == 35) ||
                                                                                    (
                                                                                        (op == 36) ||
                                                                                        (
                                                                                            (op == 37) ||
                                                                                            (
                                                                                                (op == 38) ||
                                                                                                (
                                                                                                    (op == 40) ||
                                                                                                    (
                                                                                                        (op == 42) ||
                                                                                                        (
                                                                                                            (op == 44) ||
                                                                                                            (
                                                                                                                (op == 56) ||
                                                                                                                (
                                                                                                                    (op == 57) ||
                                                                                                                    (
                                                                                                                        (op == 58) ||
                                                                                                                        (
                                                                                                                            (op == 61) ||
                                                                                                                            (
                                                                                                                                (op == 62) ||
                                                                                                                                (
                                                                                                                                    (op == 67) ||
                                                                                                                                    (
                                                                                                                                        (op == 69) ||
                                                                                                                                        (
                                                                                                                                            (op == 70) ||
                                                                                                                                            (
                                                                                                                                                (op == 77) ||
                                                                                                                                                (
                                                                                                                                                    (op == 78) ||
                                                                                                                                                    (
                                                                                                                                                        (op == 80) ||
                                                                                                                                                        (
                                                                                                                                                            (op == 84) ||
                                                                                                                                                            (
                                                                                                                                                                (op == 93) ||
                                                                                                                                                                (
                                                                                                                                                                    (op == 120) ||
                                                                                                                                                                    (
                                                                                                                                                                        (op == 132) ||
                                                                                                                                                                        (
                                                                                                                                                                            (op == 135) ||
                                                                                                                                                                            ((op == 137) || ((op == 138) || ((op == 139) || ((op == 141) || ((op == 143) || (op == 148))))))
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
}

pub fn xa_be_x64_peep_logic_op_p(op: Val) -> Val {
    ((op == 25) || ((op == 26) || ((op == 27) || ((op == 31) || ((op == 32) || (op == 33))))))
}

pub fn xa_be_x64_peep_addsub_op_p(op: Val) -> Val {
    ((op == 11) || ((op == 12) || ((op == 23) || (op == 24))))
}

pub fn xa_be_x64_peep_fold_lea_load(ins: Val, ins1: Val) -> Val {
    let r = nth(1, ins);
    let base = nth(2, ins);
    let disp = nth(3, ins);
    let op1 = head(ins1);
    if (((op1 == 40) || (op1 == 42) || (op1 == 44) || (op1 == 120)) &&
        (nth(1, ins1) == r) &&
        (nth(2, ins1) == r) &&
        (!(nth(3, ins1) == r)) &&
        al_truthy(xa_be_x64_sib_regs_ok_p(base, nth(3, ins1)))) {
        let t4 = tail(tail(tail(tail(ins1))));
        let disp2 = (if pairp(t4) { head(t4) } else { 0 });
        let sum_2 = (disp + disp2);
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) && (!((base == 5) && (sum_2 < 0)))) {
            if (sum_2 == 0) {
                vec![op1, r, base, nth(3, ins1)]
            } else {
                vec![op1, r, base, nth(3, ins1), sum_2]
            }
        } else {
            None
        }
    } else if (((op1 == 2) || (op1 == 38) || (op1 == 135) || (op1 == 143)) &&
        (nth(1, ins1) == r) &&
        (nth(2, ins1) == r)) {
        let sum_2 = (disp + nth(3, ins1));
        if (al_truthy(xa_be_x64_i32_fits(sum_2)) && (!((base == 5) && (sum_2 < 0)))) {
            vec![op1, r, base, sum_2]
        } else {
            None
        }
    } else {
        None
    }
}

/// Retarget an address calculation copied back to its base when the next instruction kills the temporary.
pub fn xa_be_x64_peep_fold_lea_copy(ins: Val, rest: Val) -> Val {
    let mv = head(rest);
    let tmp = nth(1, ins);
    let base = nth(2, ins);
    if ((head(mv) == 1) &&
        (nth(1, mv) == base) &&
        (nth(2, mv) == tmp) &&
        (!(base == tmp)) &&
        (!((base == 4) || (base == 5) || (tmp == 4) || (tmp == 5))) &&
        pairp(tail(rest))) {
        let kill = head(tail(rest));
        let k_op = head(kill);
        if (((k_op == 1) || (k_op == 4) || (k_op == 14)) &&
            (nth(1, kill) == tmp) &&
            ((k_op == 4) || (!(nth(2, kill) == tmp)))) {
            vec![14, base, base, nth(3, ins)]
        } else {
            None
        }
    } else {
        None
    }
}

pub fn xa_be_x64_peep_run(xs: Val, ref_m: Val, safe_slot_min: Val, has_jtbl_p: Val, copy_m: Val, and_m: Val, slot_m: Val, last_flags: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let r1 = tail(xs);
        let op = head(ins);
        match op {
            0 => {
                let lbl = nth(1, ins);
                let acc1 = xa_be_x64_peep_trim_acc_lbl(acc, nth(1, ins));
                if ((!al_truthy(has_jtbl_p)) &&
                    al_truthy(xa_be_x64_peep_local_lbl_p(lbl)) &&
                    (!head(ref_m).contains_key(lbl))) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc1))
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc1))
                }
            }
            51 => {
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, cons(ins, acc))
            }
            1 => {
                let d = nth(1, ins);
                let s = nth(2, ins);
                let fcl = if (pairp(r1) && (!(d == 4)) && (!(d == 5)) && (!(d == s))) {
                    xa_be_x64_peep_fold_lea_load(vec![14, d, s, 0], head(r1))
                } else {
                    None
                };
                if (d == s) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                } else if (!fcl.is_none()) {
                    xa_be_x64_peep_run(cons(fcl, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                } else if ((!(d == 4)) &&
                    (!(d == 5)) &&
                    pairp(r1) &&
                    al_truthy(xa_be_x64_peep_overwrites_gpr_p(head(r1), d))) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                } else if (pairp(r1) && (head(head(r1)) == 31) && (nth(1, head(r1)) == d)) {
                    let ins1 = head(r1);
                    let imm = nth(2, ins1);
                    let r2 = tail(r1);
                    let cur_and = (if and_m.is_none() { None } else { xa_be_x64_peep_al_get(d, and_m) });
                    let next_cmp_p = if (!cur_and.is_none()) {
                        if (head(cur_and) == s) {
                            if (tail(cur_and) == imm) {
                                if pairp(r2) {
                                    {
                                        let op2 = head(head(r2));
                                        (
                                            ((op2 == 10) && (nth(1, head(r2)) == d)) ||
                                            ((op2 == 22) && ((nth(1, head(r2)) == d) || (nth(2, head(r2)) == d)))
                                        )
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    if al_truthy(next_cmp_p) {
                        xa_be_x64_peep_run(r2, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    } else {
                        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                        let am1 = cons(
                            cons(d, cons(s, imm)),
                            (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) })
                        );
                        let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                        xa_be_x64_peep_run(r2, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), d), cons(ins1, cons(ins, acc)))
                    }
                } else if ((!copy_m.is_none()) &&
                    al_truthy({
                        let c1 = xa_be_x64_peep_al_get(d, copy_m);
                        let c2 = xa_be_x64_peep_al_get(s, copy_m);
                        (((!c1.is_none()) && (c1 == s)) || ((!c2.is_none()) && (c2 == d)))
                    })) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                } else if ((!(d == 4)) &&
                    (!(s == 4)) &&
                    (!(d == 5)) &&
                    (!(s == 5)) &&
                    pairp(r1) &&
                    ((head(head(r1)) == 11) || (head(head(r1)) == 12)) &&
                    (nth(1, head(r1)) == d) &&
                    al_truthy({
                        let disp = (if (head(head(r1)) == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
                        if al_truthy(xa_be_x64_i32_fits(disp)) {
                            xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                        } else {
                            None
                        }
                    })) {
                    let disp = (if (head(head(r1)) == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
                    if (disp == 0) {
                        xa_be_x64_peep_run(cons(ins, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    } else {
                        xa_be_x64_peep_run(cons(vec![14, d, s, disp], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    }
                } else {
                    let cm1 = cons(
                        cons(d, s),
                        (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) })
                    );
                    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                    let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                }
            }
            2 => {
                let r = nth(1, ins);
                let base = nth(2, ins);
                let off = nth(3, ins);
                if ((base == 5) && (off < 0) && (off >= safe_slot_min)) {
                    let cached = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_get(off, slot_m) });
                    if ((!cached.is_none()) && (cached == r)) {
                        xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    } else if (!cached.is_none()) {
                        xa_be_x64_peep_run(cons(vec![1, r, cached], r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                    } else {
                        let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
                        let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
                        let sm0 = if slot_m.is_none() {
                            None
                        } else {
                            xa_be_x64_peep_al_del_slot_reg(r, xa_be_x64_peep_al_del_slot_off(off, slot_m, None), None)
                        };
                        let sm1 = (if (r == 5) { sm0 } else { cons(cons(off, r), sm0) });
                        xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                    }
                } else {
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
                    let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(r, slot_m, None) });
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                }
            }
            3 => {
                let base = nth(1, ins);
                let off = nth(2, ins);
                let r = nth(3, ins);
                if (!(base == 5)) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                } else if ((off < 0) && (off >= safe_slot_min)) {
                    let cached = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_get(off, slot_m) });
                    if ((!cached.is_none()) && (cached == r)) {
                        xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, last_flags, acc)
                    } else {
                        let sm0 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_off(off, slot_m, None) });
                        let sm1 = (if (r == 5) { sm0 } else { cons(cons(off, r), sm0) });
                        xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, sm1, last_flags, cons(ins, acc))
                    }
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, None, cons(ins, acc))
                }
            }
            4 => {
                let r = nth(1, ins);
                let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(r, slot_m, None) });
                if ((nth(2, ins) == 0) && al_truthy(xa_be_x64_peep_flags_dead_next_p(r1, tail(ref_m), 8))) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, cons(sym("logic"), r), cons(vec![163, r, r], acc))
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                }
            }
            5 => {
                let r1s = (if al_truthy(has_jtbl_p) { r1 } else { xa_be_x64_peep_skip_unref_lbls(r1, ref_m) });
                if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(2, ins))) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                } else if (pairp(r1s) &&
                    (head(head(r1s)) == 7) &&
                    al_truthy(xa_be_x64_peep_leading_lbl_p(tail(r1s), nth(2, ins)))) {
                    let tgt2 = nth(1, head(r1s));
                    let inv = vec![5, xa_be_x64_invert_cc(nth(1, ins)), tgt2];
                    xa_be_x64_peep_run(tail(r1s), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, (if al_truthy(xa_be_x64_peep_leading_lbl_p(tail(r1s), tgt2)) { acc } else { cons(inv, acc) }))
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                }
            }
            7 => {
                if al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(1, ins))) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                } else if (pairp(acc) &&
                    (head(head(acc)) == 5) &&
                    al_truthy(xa_be_x64_peep_leading_lbl_p(r1, nth(2, head(acc))))) {
                    let inv = vec![5, xa_be_x64_invert_cc(nth(1, head(acc))), nth(1, ins)];
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(inv, tail(acc)))
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))
                }
            }
            6 | 10 | 13 | 22 => {
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            }
            28 => {
                if ((!last_flags.is_none()) &&
                    (nth(1, ins) == nth(2, ins)) &&
                    (tail(last_flags) == nth(1, ins)) &&
                    al_eq(head(last_flags), sym("logic"))) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                }
            }
            14 => {
                let folded = if pairp(r1) {
                    al_or(xa_be_x64_peep_fold_lea_copy(ins, r1), || xa_be_x64_peep_fold_lea_load(ins, head(r1)))
                } else {
                    None
                };
                if (!folded.is_none()) {
                    let r = nth(1, folded);
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(r, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(r, and_m, None) });
                    let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(r, slot_m, None) });
                    xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(folded, acc))
                } else if (pairp(r1) &&
                    al_truthy({
                        let d = nth(1, ins);
                        let base = nth(2, ins);
                        let ins1 = head(r1);
                        if (!(d == 4)) {
                            if (!(d == 5)) {
                                if (!(base == 4)) {
                                    if (!(base == 5)) {
                                        if ((head(ins1) == 11) || (head(ins1) == 12)) {
                                            if (nth(1, ins1) == d) {
                                                {
                                                    let sum_2 = (nth(3, ins) + (if (head(ins1) == 11) { nth(2, ins1) } else { al_wrap((0 - nth(2, ins1))) }));
                                                    if al_truthy(xa_be_x64_i32_fits(sum_2)) {
                                                        xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                                                    } else {
                                                        None
                                                    }
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    })) {
                    let d = nth(1, ins);
                    let base = nth(2, ins);
                    let ins1 = head(r1);
                    let sum_2 = (nth(3, ins) + (if (head(ins1) == 11) { nth(2, ins1) } else { al_wrap((0 - nth(2, ins1))) }));
                    if ((sum_2 == 0) && (d == base)) {
                        xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    } else if (sum_2 == 0) {
                        xa_be_x64_peep_run(cons(vec![1, d, base], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    } else {
                        xa_be_x64_peep_run(cons(vec![14, d, base, sum_2], tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    }
                } else {
                    let d = nth(1, ins);
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                    let sm1 = (if ((nth(2, ins) == 5) && (nth(3, ins) < 0)) { None } else { (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) }) });
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                }
            }
            145 => {
                if ((nth(1, ins) == 8) &&
                    (nth(2, ins) == nth(3, ins)) &&
                    pairp(r1) &&
                    (head(head(r1)) == 31) &&
                    (nth(1, head(r1)) == nth(2, ins)) &&
                    (nth(2, head(r1)) == 255)) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                } else {
                    let d = nth(2, ins);
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                    let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                }
            }
            76 | 140 => {
                let d = nth(2, ins);
                let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            }
            41 | 43 | 45 | 71 | 150 | 79 | 94 | 95 | 97 | 114 => {
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
            }
            39 | 136 | 142 | 144 | 96 | 98 | 115 => {
                if (!(nth(1, ins) == 5)) {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, cons(ins, acc))
                } else {
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, None, None, cons(ins, acc))
                }
            }
            25 | 26 | 27 | 31 | 32 | 33 => {
                let d = nth(1, ins);
                let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, (if al_truthy(xa_peep_nop_p(ins)) { None } else { cons(sym("logic"), d) }), cons((if ((op == 27) && (d == nth(2, ins))) { vec![163, d, d] } else { ins }), acc))
            }
            11 | 12 => {
                let d = nth(1, ins);
                if ((!(d == 4)) &&
                    (!(d == 5)) &&
                    pairp(r1) &&
                    ((head(head(r1)) == 11) || (head(head(r1)) == 12)) &&
                    (nth(1, head(r1)) == d) &&
                    al_truthy({
                        let op1 = head(head(r1));
                        let d1 = (if (op == 11) { nth(2, ins) } else { al_wrap((0 - nth(2, ins))) });
                        let d2 = (if (op1 == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
                        let delta = al_wrap((d1 + d2));
                        if (delta >= -2147483647) {
                            if (delta <= 2147483647) {
                                xa_be_x64_peep_flags_dead_next_p(tail(r1), tail(ref_m), 8)
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    })) {
                    let op1 = head(head(r1));
                    let d1 = (if (op == 11) { nth(2, ins) } else { al_wrap((0 - nth(2, ins))) });
                    let d2 = (if (op1 == 11) { nth(2, head(r1)) } else { al_wrap((0 - nth(2, head(r1)))) });
                    let delta = al_wrap((d1 + d2));
                    if (delta == 0) {
                        xa_be_x64_peep_run(tail(r1), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    } else {
                        let folded = (if (delta > 0) { vec![11, d, delta] } else { vec![12, d, al_wrap((0 - delta))] });
                        xa_be_x64_peep_run(cons(folded, tail(r1)), ref_m, safe_slot_min, has_jtbl_p, copy_m, and_m, slot_m, None, acc)
                    }
                } else {
                    let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                    let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                    let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                    xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
                }
            }
            15 | 16 | 23 | 24 | 29 | 30 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 70 | 77 | 78 | 80 | 84 | 93 | 120 | 132 | 135 | 137 | 138 | 139 | 141 | 143 | 148 => {
                let d = nth(1, ins);
                let cm1 = (if copy_m.is_none() { None } else { xa_be_x64_peep_al_del_copy(d, copy_m, None) });
                let am1 = (if and_m.is_none() { None } else { xa_be_x64_peep_al_del_and(d, and_m, None) });
                let sm1 = (if slot_m.is_none() { None } else { xa_be_x64_peep_al_del_slot_reg(d, slot_m, None) });
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, cm1, am1, sm1, None, cons(ins, acc))
            }
            _ => {
                xa_be_x64_peep_run(r1, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, cons(ins, acc))
            }
        }
    }
}

pub fn xa_be_x64_fn_has_jtbl_or_fp_p(blks: Val, i: Val, n: Val, has_sw: Val, has_fp: Val) -> Val {
    if (i >= n) {
        cons(has_sw, has_fp)
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let tm = xa_air_blk_term(blk);
        let sw1 = if al_truthy(has_sw) {
            has_sw
        } else {
            ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch"))
        };
        let fp1 = if al_truthy(has_fp) {
            has_fp
        } else {
            xa_be_x64_blk_has_fp_get_p(xa_air_blk_insts(blk), 0, xa_air_v_ninsts(xa_air_blk_insts(blk)))
        };
        xa_be_x64_fn_has_jtbl_or_fp_p(blks, al_wrap((i + 1)), n, sw1, fp1)
    }
}

pub fn xa_be_x64_blk_has_fp_get_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy({
        let op = xa_air_inst_op(xa_air_v_inst_at(insts, i));
        (al_eq(op, sym("l.fp.get")) || (op == "l.fp.get"))
    }) {
        true
    } else {
        xa_be_x64_blk_has_fp_get_p(insts, al_wrap((i + 1)), n)
    }
}

/// Run the x86 peephole with label and frame-slot facts gathered for this function.
pub fn xa_be_x64_peephole(ir_list: Val, fr: Val, has_jtbl_p: Val, has_fp_get_p: Val) -> Val {
    if ir_list.is_none() {
        ir_list
    } else {
        let ref_m = xa_be_x64_peep_label_info(ir_list, HashMap::new(), HashMap::new());
        let safe_slot_min = (if al_truthy(has_fp_get_p) { 0 } else { (if (xa_be_x64_fr_alloca_base(fr) < 0) { xa_be_x64_fr_tmp3(fr) } else { -1000000000 }) });
        xa_be_x64_peep_run(ir_list, ref_m, safe_slot_min, has_jtbl_p, None, None, None, None, None)
    }
}

/// Check whether any instruction in `ir` addresses [rbp + disp] with disp < limit
pub fn xa_be_x64_ins_rbp_below_p(ins: Val, limit: Val) -> Val {
    if (!pairp(ins)) {
        None
    } else {
        let op = head(ins);
        if ((op == 2) ||
            (op == 14) ||
            (op == 38) ||
            (op == 81) ||
            (op == 95) ||
            (op == 97) ||
            (op == 114) ||
            (op == 135) ||
            (op == 143) ||
            (op == 106) ||
            (op == 111) ||
            (op == 121) ||
            (op == 126) ||
            (op == 127) ||
            (op == 134) ||
            (op == 171)) {
            ((nth(2, ins) == 5) && (numberp(nth(3, ins)) && (nth(3, ins) < limit)))
        } else if ((op == 3) ||
            (op == 39) ||
            (op == 72) ||
            (op == 73) ||
            (op == 74) ||
            (op == 96) ||
            (op == 98) ||
            (op == 115) ||
            (op == 136) ||
            (op == 142) ||
            (op == 144) ||
            (op == 107) ||
            (op == 122) ||
            (op == 128) ||
            (op == 151)) {
            ((nth(1, ins) == 5) && (numberp(nth(2, ins)) && (nth(2, ins) < limit)))
        } else if (op == 148) {
            ((nth(2, ins) == 5) && (numberp(nth(5, ins)) && (nth(5, ins) < limit)))
        } else if ((op == 40) || (op == 42) || (op == 44) || (op == 120)) {
            let t4 = tail(tail(tail(tail(ins))));
            ((nth(2, ins) == 5) && (pairp(t4) && (numberp(head(t4)) && (head(t4) < limit))))
        } else if ((op == 41) || (op == 43) || (op == 45)) {
            let t4 = tail(tail(tail(tail(ins))));
            ((nth(1, ins) == 5) && (pairp(t4) && (numberp(head(t4)) && (head(t4) < limit))))
        } else {
            None
        }
    }
}

pub fn xa_be_x64_ir_uses_rbp_below_p(ir: Val, limit: Val) -> Val {
    if ir.is_none() {
        None
    } else if al_truthy(xa_be_x64_ins_rbp_below_p(head(ir), limit)) {
        true
    } else {
        xa_be_x64_ir_uses_rbp_below_p(tail(ir), limit)
    }
}

pub fn xa_be_x64_patch_prologue_sub(xs: Val, old_sub: Val, new_sub: Val, seen_pro: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = head(ins);
        if (al_truthy(seen_pro) && (op == 12) && (nth(1, ins) == 4) && (nth(2, ins) == old_sub)) {
            if (new_sub > 0) {
                xa_rev_prepend(acc, cons(vec![12, 4, new_sub], tail(xs)))
            } else {
                xa_rev_prepend(acc, tail(xs))
            }
        } else if (al_truthy(seen_pro) && (op == 0)) {
            xa_rev_prepend(acc, xs)
        } else {
            xa_be_x64_patch_prologue_sub(tail(xs), old_sub, new_sub, if al_truthy(seen_pro) {
                seen_pro
            } else {
                ((op == 1) && ((nth(1, ins) == 5) && (nth(2, ins) == 4)))
            }, cons(ins, acc))
        }
    }
}

pub fn xa_be_x64_trim_frame(ir_list: Val, fr: Val) -> Val {
    let pos_prof = xa_be_x64_fr_pos_after_prof(fr);
    let top_used = xa_be_x64_fr_top_used(fr);
    if (al_truthy(xa_be_x64_fr_frameless_p(fr)) ||
        (xa_be_x64_fr_alloca_base(fr) < 0) ||
        pos_prof.is_none() ||
        top_used.is_none()) {
        ir_list
    } else {
        let old_raw_sub = xa_be_x64_fr_raw_sub(fr);
        let new_tot = xa_be_x64_align_up(pos_prof, 16);
        let new_raw_sub = al_wrap((new_tot - top_used));
        if ((new_raw_sub >= 0) &&
            (new_raw_sub < old_raw_sub) &&
            (!(al_truthy(xa_be_x64_ir_uses_rbp_below_p(ir_list, al_wrap((0 - pos_prof))))))) {
            xa_be_x64_patch_prologue_sub(ir_list, old_raw_sub, new_raw_sub, None, None)
        } else {
            ir_list
        }
    }
}

pub fn xa_be_x64_emit_fn_body_ex(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, fn_lbl_map: Val, data_map: Val, fn_lbl: Val, entry_aliases: Val, noguard_p: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, bjoin_m: Val, emit_ord: Val, target: Val, clo_self_vids: Val, cmod1: Val) -> Val {
    let blks = xa_air_fn_blocks(air_l_fn);
    let layout = xa_air_opt_loop_layout(emit_ord, blks, bmap, None, None);
    let ctx = vec![
        fn_lbl_map,
        data_map,
        loc_map,
        vmap,
        fr,
        ra_res,
        blk_lbl_map,
        bmap,
        use_cnt_m,
        bjoin_m,
        tail(layout),
        xa_be_x64_save_plan_map(xa_air_ra_res_save_plan(ra_res), HashMap::new())
    ];
    let st0 = vec![None, None, cmod1];
    let st1 = xa_be_x64_emit_prologue_opts(fn_lbl, entry_aliases, noguard_p, fr, st0);
    let st2 = xa_be_x64_emit_entry_params(air_l_fn, ra_res, loc_map, vmap, fr, target, clo_self_vids, st1);
    let st3 = xa_be_x64_lower_blks_loop(head(layout), air_l_fn, ctx, st2);
    let ir_raw = xa_append_fast(reverse(nth(0, st3)), reverse(nth(1, st3)));
    let sf = xa_be_x64_fn_has_jtbl_or_fp_p(blks, 0, xa_air_v_nblks(blks), None, None);
    let ir_peep = xa_be_x64_peephole(ir_raw, fr, head(sf), tail(sf));
    let ir_list = xa_be_x64_gcd(xa_be_x64_trim_frame(ir_peep, fr), fr, cmod1, nth(2, st3), xa_be_x64_gcd_last(nth(1, st3)));
    cons(ir_list, nth(2, st3))
}

/// Split a counted frame's IR at the end of its prologue: entry labels, optional stack guard, push rbp,
/// mov rbp, rsp, push-i N-TOT, the saved-root pushes ROOTS, exactly N-TOT - |ROOTS| nil pushes, then an optional
/// sub rsp. Returns (reversed-prefix-with-push-i-of-|ROOTS| raw-sub rest), or nil for any other shape.
pub fn xa_be_x64_gcd_split(xs: Val, n_tot: Val, roots: Val, k: Val, phase: Val, acc: Val) -> Val {
    if xs.is_none() {
        None
    } else {
        let ins = head(xs);
        match phase {
            0 => {
                if (head(ins) == 0) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![70, 11, 504]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![22, 4, 11]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![5, "be", "rt_sb_stack_err"]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 0, cons(ins, acc))
                } else if (ins == vec![18, 5]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 1, cons(ins, acc))
                } else {
                    None
                }
            }
            1 => {
                if (ins == vec![1, 5, 4]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 2, cons(ins, acc))
                } else {
                    None
                }
            }
            2 => {
                if (ins == vec![20, n_tot]) {
                    xa_be_x64_gcd_split(tail(xs), n_tot, roots, k, 3, cons(vec![20, k], acc))
                } else {
                    None
                }
            }
            3 => {
                if (!roots.is_none()) {
                    if (ins == vec![18, xa_be_x64_gpr_id(head(roots))]) {
                        xa_be_x64_gcd_split(tail(xs), n_tot, tail(roots), k, 3, cons(ins, acc))
                    } else {
                        None
                    }
                } else {
                    xa_be_x64_gcd_skip_nils(xs, al_wrap((n_tot - k)), acc)
                }
            }
            _ => {
                None
            }
        }
    }
}

/// Drop exactly n nil pushes (push-i 7) and an optional following sub rsp (see xa-be-x64-gcd-split).
pub fn xa_be_x64_gcd_skip_nils(xs: Val, n: Val, acc: Val) -> Val {
    if (n > 0) {
        if ((!xs.is_none()) && (head(xs) == vec![20, 7])) {
            xa_be_x64_gcd_skip_nils(tail(xs), al_wrap((n - 1)), acc)
        } else {
            None
        }
    } else if ((!xs.is_none()) &&
        (head(head(xs)) == 12) &&
        (nth(1, head(xs)) == 4) &&
        numberp(nth(2, head(xs)))) {
        vec![acc, nth(2, head(xs)), tail(xs)]
    } else {
        vec![acc, 0, xs]
    }
}

/// Running GC slot counts for a counted -O2 frame (see xa-gcd-run): the prologue pushes the saved-root count instead
/// of n-tot and reserves the remaining GC slots without nil-filling them; count stores and nil fills precede the
/// safepoints that need them. Returns IR unchanged when the prologue has another shape or the pass declines.
pub fn xa_be_x64_gcd(ir: Val, fr: Val, cmod_in: Val, cmod_out: Val, cold_first: Val) -> Val {
    if ((!al_truthy(xa_be_x64_fr_counted_p(fr))) ||
        al_truthy(xa_be_x64_fr_frameless_p(fr)) ||
        (!al_truthy(xa_cmod_o2_p(cmod_out)))) {
        ir
    } else {
        let n_tot = xa_be_x64_fr_n_tot(fr);
        let roots = xa_be_x64_fr_saved_roots(fr);
        let k = xa_list_len(roots);
        let sp = (if (k < n_tot) { xa_be_x64_gcd_split(ir, n_tot, roots, k, 0, None) } else { None });
        let dyn_ = if sp.is_none() {
            None
        } else {
            xa_gcd_run(
                vec![nth(2, sp)],
                n_tot,
                k,
                xa_cmod_xcmdata(cmod_out),
                xa_cmod_xcmdata(cmod_in),
                HashMap::new(),
                xa_be_x64_gcd_cold_idx(nth(2, sp), cold_first, 0)
            )
        };
        if dyn_.is_none() {
            ir
        } else {
            let sub = al_wrap((al_wrap((8 * al_wrap((n_tot - k)))) + nth(1, sp)));
            let pre = xa_be_x64_gcd_set_count(nth(0, sp), k, nth(2, dyn_), None);
            let acc = (if (sub > 0) { cons(vec![12, 4, sub], pre) } else { pre });
            reverse(xa_gcd_rewrite(nth(2, sp), None, 0, nth(1, dyn_), xa_gcd_emit_fills(head(dyn_), 0, acc)))
        }
    }
}

/// Last element of a list (the first instruction of a reversed cold-code accumulator), or nil.
pub fn xa_be_x64_gcd_last(xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if tail(xs).is_none() {
        head(xs)
    } else {
        xa_be_x64_gcd_last(tail(xs))
    }
}

/// Index in XS of the label instruction COLD-FIRST that starts the out-of-line cold code (xa-gcd-run treats safepoints
/// from there on as slow paths), or a huge index when it is absent or not a label.
pub fn xa_be_x64_gcd_cold_idx(xs: Val, cold_first: Val, i: Val) -> Val {
    if (xs.is_none() || (!pairp(cold_first)) || (!(al_eq(head(cold_first), 0)))) {
        1073741824
    } else if (al_eq(head(head(xs)), 0) && (head(xs) == cold_first)) {
        i
    } else {
        xa_be_x64_gcd_cold_idx(tail(xs), cold_first, al_wrap((i + 1)))
    }
}

/// Replace the prologue header push-i of the split prefix (a reversed list holding exactly one (20 k)) by the count
/// xa-gcd-run chose (k in running mode, the largest needed count in static mode).
pub fn xa_be_x64_gcd_set_count(xs: Val, k: Val, c: Val, acc: Val) -> Val {
    if (k == c) {
        xs
    } else if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == vec![20, k]) {
        xa_rev_prepend(acc, cons(vec![20, c], tail(xs)))
    } else {
        xa_be_x64_gcd_set_count(tail(xs), k, c, cons(head(xs), acc))
    }
}

pub fn xa_be_x64_emit_fn_body(air_l_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, fn_lbl_map: Val, data_map: Val, fn_lbl: Val, entry_aliases: Val, noguard_p: Val, blk_lbl_map: Val, bmap: Val, use_cnt_m: Val, emit_ord: Val, target: Val, clo_self_vids: Val, cmod1: Val) -> Val {
    xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, None, emit_ord, target, clo_self_vids, cmod1)
}

/// Compile one AIR-L function to x86-64 IR, returning an error value (fail closed) when a 256-bit vector would cross
/// a function boundary, which the SysV lowering cannot carry; otherwise `xa-be-x64-compile-fn-ra` does the work.
pub fn xa_be_x64_compile_fn_with_tgt(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val) -> Val {
    let wide_site = xa_be_x64_wide_abi_site(air_l_fn);
    if wide_site.is_none() {
        xa_be_x64_compile_fn_ra(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target)
    } else {
        xa_air_err(concat("x64 SIMD: 256-bit vector crosses a function boundary as ", concat(wide_site, concat(" in ", xa_air_fn_name(air_l_fn).to_string()))))
    }
}

/// Lower one ABI-checked AIR-L function: MIR build, full or fast RA, optional post-RA check, optimistic frameless
/// emission with automatic framed retry on negative-rbp access, and IR check.
pub fn xa_be_x64_compile_fn_ra(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val) -> Val {
    let mir_res = xa_be_x64_build_mir(air_l_fn, target);
    let mfn = nth(0, mir_res);
    let vmap = nth(1, mir_res);
    let vrep_m = nth(2, mir_res);
    let bmap = nth(3, mir_res);
    let clo_self_vids = nth(4, mir_res);
    let ra_res = if al_truthy(fast_ra_p) {
        xa_air_ra_allocate_fast_opts(mfn, target, check_p)
    } else {
        xa_air_ra_allocate_opts(mfn, target, check_p)
    };
    let ra_chk = if al_truthy(check_p) {
        xa_air_ra_check_result(mfn, target, ra_res)
    } else {
        vec![true, None]
    };
    if (nth(0, ra_chk)).is_none() {
        xa_air_err(concat("Post-RA check failed in ", concat(xa_air_fn_name(air_l_fn), concat(": ", xa_be_x64_join_errs(nth(1, ra_chk))))))
    } else {
        let fname = xa_air_fn_name(air_l_fn);
        let fn_lbl = xa_be_x64_fn_lbl(fname, fn_lbl_map);
        let fattrs = xa_air_fn_attrs(air_l_fn);
        let noguard_p = xa_air_v_has_attr_p(fattrs, "noguard");
        let entry_aliases = xa_be_x64_fn_entry_aliases(fattrs, None);
        let blks = xa_air_fn_blocks(air_l_fn);
        let nblks = xa_air_v_nblks(blks);
        let bl_res = xa_be_x64_alloc_blk_lbls(0, nblks, HashMap::new(), cmod);
        let blk_lbl_map = head(bl_res);
        let cmod1 = tail(bl_res);
        let loc_map = xa_air_ra_res_loc_map(ra_res);
        let use_cnt_m = xa_be_x64_count_fn_uses_blks(blks, 0, nblks, HashMap::new());
        let bjoin_m = xa_be_x64_build_bool_joins(blks, 0, nblks, use_cnt_m, HashMap::new());
        let emit_ord = xa_be_x64_partition_cold_order_ex(xa_air_ra_res_order(ra_res), blks, bjoin_m, None, None);
        let fr0 = xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("try-frameless"));
        let res0 = xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr0, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1);
        let need_retry = if al_truthy(xa_be_x64_fr_frameless_p(fr0)) {
            xa_be_x64_ir_uses_neg_rbp_p(head(res0))
        } else {
            None
        };
        let fr = if al_truthy(need_retry) {
            xa_be_x64_build_frame_opts(air_l_fn, mfn, ra_res, vrep_m, sym("force-frame"))
        } else {
            fr0
        };
        let res1 = if al_truthy(need_retry) {
            xa_be_x64_emit_fn_body_ex(air_l_fn, ra_res, loc_map, vmap, fr, fn_lbl_map, data_map, fn_lbl, entry_aliases, noguard_p, blk_lbl_map, bmap, use_cnt_m, bjoin_m, emit_ord, target, clo_self_vids, cmod1)
        } else {
            res0
        };
        let ir_list = head(res1);
        let new_cmod = tail(res1);
        let n_vregs = xa_air_ra_mfn_vregs(mfn).len();
        let n_gc_slots = xa_be_x64_fr_n_tot(fr);
        let tot_bytes = xa_be_x64_fr_tot_bytes(fr);
        let pushi0 = xa_be_x64_ir_first_pushi(ir_list);
        let n_gc_min = if (numberp(pushi0) && (pushi0 < n_gc_slots) && al_truthy(xa_cmod_o2_p(cmod1))) {
            xa_list_len(xa_be_x64_fr_saved_roots(fr))
        } else {
            n_gc_slots
        };
        let chk = if al_truthy(check_p) {
            xa_be_x64_check_ir_opts(ir_list, xa_be_x64_fr_counted_p(fr), n_gc_min, noguard_p)
        } else {
            cons(true, None)
        };
        if head(chk).is_none() {
            xa_air_err(concat("Post-emission IR check failed in ", concat(fname, concat(": ", xa_be_x64_join_errs(tail(chk))))))
        } else {
            xa_air_ok(vec![ir_list, new_cmod, vec![n_vregs, n_gc_slots, tot_bytes, xa_air_ra_res_mode(ra_res)]])
        }
    }
}

pub fn xa_be_x64_compile_fn_opts(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val) -> Val {
    xa_be_x64_compile_fn_with_tgt(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64())
}

/// Compile one AIR-L function to x86-64 IR with post-RA and post-emission checks enabled.
pub fn xa_be_x64_compile_fn(air_l_fn: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val) -> Val {
    xa_be_x64_compile_fn_opts(air_l_fn, fn_lbl_map, data_map, cmod, fast_ra_p, true)
}

/// Build a lookup map from AIR module `(data name kind payload)` entries for constant lowering.
pub fn xa_be_x64_build_data_map_loop(entries: Val, dm: Val) -> Val {
    if entries.is_none() {
        dm
    } else {
        let d = head(entries);
        xa_be_x64_build_data_map_loop(tail(entries), map_put(dm, (nth(0, d)).to_string(), vec![(nth(1, d)).to_string(), nth(2, d)]))
    }
}

/// Compile every function in an AIR-L module sequentially using a hoisted target descriptor.
pub fn xa_be_x64_compile_mod_loop_tgt(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, target: Val, acc: Val) -> Val {
    if funcs.is_none() {
        xa_air_ok(vec![reverse(acc), cmod])
    } else {
        let res = xa_be_x64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target);
        if al_truthy(xa_air_err_p(res)) {
            res
        } else {
            let payload = tail(res);
            let fn_ir = nth(0, payload);
            let cmod1 = nth(1, payload);
            xa_be_x64_compile_mod_loop_tgt(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, target, cons(fn_ir, acc))
        }
    }
}

/// Compile every function in an AIR-L module sequentially while threading updated cmod intern tables.
pub fn xa_be_x64_compile_mod_loop_opts(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, acc: Val) -> Val {
    xa_be_x64_compile_mod_loop_tgt(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, check_p, xa_air_ra_target_x64(), acc)
}

/// Compile a module's function list with post-RA and post-emission checks enabled.
pub fn xa_be_x64_compile_mod_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, acc: Val) -> Val {
    xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, true, acc)
}

/// Verify and compile an entire AIR-L module to x86-64 IR lists with explicit privilege and check flags.
pub fn xa_be_x64_compile_mod_full_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val, verify_p: Val, check_p: Val) -> Val {
    let vres = if al_truthy(verify_p) {
        xa_air_verify_mod_opts(air_l_mod, allow_priv_p)
    } else {
        vec![true, None]
    };
    if (nth(0, vres)).is_none() {
        xa_air_err(concat("AIR module verification failed: ", xa_be_x64_join_errs(nth(1, vres))))
    } else {
        let dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(air_l_mod), HashMap::new());
        xa_be_x64_compile_mod_loop_opts(xa_air_mod_funcs(air_l_mod), fn_lbl_map, dm, cmod, fast_ra_p, check_p, None)
    }
}

/// Verify and compile an AIR-L module with checks enabled and configurable privileged-op permission.
pub fn xa_be_x64_compile_mod_opts(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val, allow_priv_p: Val) -> Val {
    xa_be_x64_compile_mod_full_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, allow_priv_p, true, true)
}

/// Public entry point to verify and compile a standard (non-privileged) AIR-L module to x86-64 IR.
pub fn xa_be_x64_compile_mod(air_l_mod: Val, fn_lbl_map: Val, cmod: Val, fast_ra_p: Val) -> Val {
    xa_be_x64_compile_mod_opts(air_l_mod, fn_lbl_map, cmod, fast_ra_p, None)
}

/// Build the external-symbol map (host runtime name -> absolute address) from the `rt_jit_symtab` alist.
pub fn xa_be_x64_jit_ext_tbl(symalist: Val, tbl: Val) -> Val {
    if symalist.is_none() {
        tbl
    } else {
        let ent = head(symalist);
        xa_be_x64_jit_ext_tbl(tail(symalist), map_put(tbl, head(ent), tail(ent)))
    }
}

/// Seed the assembler's global label table with host symbols not shadowed by a unit-local label, so a forward
/// reference to a local definition can never be pre-bound to a same-named runtime address.
pub fn xa_be_x64_jit_seed_tbl(symalist: Val, local_lbls: Val, tbl: Val) -> Val {
    if symalist.is_none() {
        tbl
    } else {
        let ent = head(symalist);
        xa_be_x64_jit_seed_tbl(tail(symalist), local_lbls, (if local_lbls.contains_key(head(ent)) { tbl } else { xa_lbl_put(head(ent), tail(ent), tbl) }))
    }
}

/// Look up an external host symbol address, failing closed on names missing from `rt_jit_symtab`.
pub fn xa_be_x64_jit_lookup_ext(sym_2: Val, ext_tbl: Val) -> Val {
    let hit = ext_tbl.get(sym_2);
    if hit.is_none() {
        panic!("{}", concat("Unknown x86-64 JIT symbol: ", sym_2.to_string()));
    } else {
        hit
    }
}

/// True iff a rel32/RIP-relative reference from anywhere inside the 32 MiB (+64 KiB) JIT buffer at `jitvbase`
/// reaches `addr` without signed 32-bit displacement overflow.
pub fn xa_be_x64_jit_rel32_safe_p(addr: Val, jitvbase: Val) -> Val {
    (((addr - (jitvbase + 33619968)) >= -2147483648) && ((addr - jitvbase) <= 2147483647))
}

/// Record every string label defined in a normalized IR/data list (numeric labels stay function-local).
pub fn xa_be_x64_jit_collect_lbls(insts: Val, tbl: Val) -> Val {
    if insts.is_none() {
        tbl
    } else {
        let ins = head(insts);
        if (pairp(ins) && (head(ins) == 0) && stringp(nth(1, ins))) {
            xa_be_x64_jit_collect_lbls(tail(insts), map_put(tbl, nth(1, ins), true))
        } else {
            xa_be_x64_jit_collect_lbls(tail(insts), tbl)
        }
    }
}

/// Record the string labels of every normalized function IR in `irs`.
pub fn xa_be_x64_jit_collect_irs_lbls(irs: Val, tbl: Val) -> Val {
    if irs.is_none() {
        tbl
    } else {
        xa_be_x64_jit_collect_irs_lbls(tail(irs), xa_be_x64_jit_collect_lbls(head(irs), tbl))
    }
}

/// Normalize every function IR in `irs` to numeric opcodes, preserving order.
pub fn xa_be_x64_jit_norm_irs(irs: Val, acc: Val) -> Val {
    if irs.is_none() {
        reverse(acc)
    } else {
        xa_be_x64_jit_norm_irs(tail(irs), cons(xa_norm_insts(head(irs)), acc))
    }
}

/// External target of a label operand: a string label not defined by the unit itself, else nil.
pub fn xa_be_x64_jit_ext_target(lbl: Val, local_lbls: Val) -> Val {
    if (stringp(lbl) && (!local_lbls.contains_key(lbl))) {
        lbl
    } else {
        None
    }
}

/// Clear the hot and cold code accumulators of an xa-cmod. Plain functions stand in for `xa-cmod-upd` here: that
/// macro is defined in a later module, which the single-pass Stage-0 VM cannot expand inside this file.
pub fn xa_be_x64_cmod_reset_code(mod_: Val) -> Val {
    cons(None, cons(None, tail(tail(mod_))))
}

/// Clear only the hot code accumulator of an xa-cmod, keeping its cold code, id counter, and metadata.
pub fn xa_be_x64_cmod_reset_hot(mod_: Val) -> Val {
    cons(None, tail(mod_))
}

/// Set the pure flag (metadata slot 20) and `xcmo2` (slot 21) of an xa-cmod, as for sandboxed JIT modules.
pub fn xa_be_x64_cmod_set_pure_o2(mod_: Val, o2val: Val) -> Val {
    xa_cmod_with_v(mod_, map_put(map_put(tail(tail(tail(mod_))), 20, true), 21, o2val))
}

/// First veneer id at or after `id` whose `.Ljit_ven_<id>` label collides with no unit-local or external label.
pub fn xa_be_x64_jit_free_ven_id(id: Val, local_lbls: Val, ext_tbl: Val) -> Val {
    let vlbl = concat(".Ljit_ven_", id.to_string());
    if (local_lbls.contains_key(vlbl) || ext_tbl.contains_key(vlbl)) {
        xa_be_x64_jit_free_ven_id(al_wrap((id + 1)), local_lbls, ext_tbl)
    } else {
        id
    }
}

/// Return (label next-id ven-map ven-rev) for the deduplicated register-free far veneer
/// `jmp qword ptr [rip + 2]; ud2; .quad addr` (`FF 25 02 00 00 00 0F 0B` = 796855659068007935 LE + 8-byte addr).
/// Preserves every GPR (including r11 live into rt_tail_guard / rt_tail_guard_chk), flags, and stack.
pub fn xa_be_x64_jit_add_veneer(sym_2: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val) -> Val {
    let hit = ven_map.get(sym_2);
    if (!hit.is_none()) {
        vec![hit, next_id, ven_map, ven_rev]
    } else {
        let addr = xa_be_x64_jit_lookup_ext(sym_2, nth(1, jc));
        let vid = xa_be_x64_jit_free_ven_id(next_id, nth(0, jc), nth(1, jc));
        let vlbl = concat(".Ljit_ven_", vid.to_string());
        let ven_rev2 = cons(vec![46, addr], cons(vec![46, 796855659068007935], cons(vec![0, vlbl], ven_rev)));
        vec![vlbl, al_wrap((vid + 1)), map_put(ven_map, sym_2, vlbl), ven_rev2]
    }
}

/// Rewrite one branch (`op`/`cc` prefix + external `ext`) as a rel32 form when near, else through a far veneer;
/// short rel8 forms are widened since external targets are never within rel8 range.
pub fn xa_be_x64_jit_rw_branch(wop: Val, cc: Val, ext: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    let addr = xa_be_x64_jit_lookup_ext(ext, nth(1, jc));
    if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, nth(2, jc))) {
        vec![
            cons((if cc.is_none() { vec![wop, ext] } else { vec![wop, cc, ext] }), acc),
            next_id,
            ven_map,
            ven_rev
        ]
    } else {
        let vr = xa_be_x64_jit_add_veneer(ext, jc, next_id, ven_map, ven_rev);
        let vlbl = nth(0, vr);
        vec![
            cons((if cc.is_none() { vec![wop, vlbl] } else { vec![wop, cc, vlbl] }), acc),
            nth(1, vr),
            nth(2, vr),
            nth(3, vr)
        ]
    }
}

/// Rewrite one normalized instruction against the JIT link context `jc` = (local-lbls ext-tbl jitvbase), returning
/// (acc next-id ven-map ven-rev): far `lea-rip`/`mov-rrip` become `movabs` (+ load), far `mov-ripr` stores go
/// through r11, and external `quad-label` words become absolute quads.
pub fn xa_be_x64_jit_rw_ins(ins: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    let op = head(ins);
    let local_lbls = nth(0, jc);
    let ext_tbl = nth(1, jc);
    let jitvbase = nth(2, jc);
    if ((op == 7) || (op == 8) || (op == 9)) {
        let ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            xa_be_x64_jit_rw_branch((if (op == 9) { 9 } else { 7 }), None, ext, jc, next_id, ven_map, ven_rev, acc)
        }
    } else if ((op == 5) || (op == 6)) {
        let ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            xa_be_x64_jit_rw_branch(5, nth(1, ins), ext, jc, next_id, ven_map, ven_rev, acc)
        }
    } else if ((op == 15) || (op == 16)) {
        let ext = xa_be_x64_jit_ext_target(nth(2, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            let addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
            let reg = nth(1, ins);
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)) {
                vec![cons(ins, acc), next_id, ven_map, ven_rev]
            } else if (op == 15) {
                vec![cons(vec![4, reg, addr], acc), next_id, ven_map, ven_rev]
            } else {
                vec![cons(vec![2, reg, reg, 0], cons(vec![4, reg, addr], acc)), next_id, ven_map, ven_rev]
            }
        }
    } else if (op == 17) {
        let ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            let addr = xa_be_x64_jit_lookup_ext(ext, ext_tbl);
            let reg = nth(2, ins);
            if al_truthy(xa_be_x64_jit_rel32_safe_p(addr, jitvbase)) {
                vec![cons(ins, acc), next_id, ven_map, ven_rev]
            } else if (reg == 11) {
                panic!("{}", "x86-64 JIT far mov-ripr from r11 unsupported");
            } else {
                vec![cons(vec![3, 11, 0, reg], cons(vec![4, 11, addr], acc)), next_id, ven_map, ven_rev]
            }
        }
    } else if (op == 47) {
        let ext = xa_be_x64_jit_ext_target(nth(1, ins), local_lbls);
        if ext.is_none() {
            vec![cons(ins, acc), next_id, ven_map, ven_rev]
        } else {
            vec![cons(vec![46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)], acc), next_id, ven_map, ven_rev]
        }
    } else {
        vec![cons(ins, acc), next_id, ven_map, ven_rev]
    }
}

/// Rewrite normalized function IR, threading veneer state only for opcodes with possible external references.
pub fn xa_be_x64_jit_rw_loop(insts: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, acc: Val) -> Val {
    if insts.is_none() {
        vec![reverse(acc), next_id, ven_map, ven_rev]
    } else {
        let ins = head(insts);
        match head(ins) {
            5 | 6 | 7 | 8 | 9 | 15 | 16 | 17 | 47 => {
                let r = xa_be_x64_jit_rw_ins(ins, jc, next_id, ven_map, ven_rev, acc);
                xa_be_x64_jit_rw_loop(tail(insts), jc, nth(1, r), nth(2, r), nth(3, r), nth(0, r))
            }
            _ => {
                xa_be_x64_jit_rw_loop(tail(insts), jc, next_id, ven_map, ven_rev, cons(ins, acc))
            }
        }
    }
}

/// Resolve external `quad-label` words in JIT data to absolute host addresses (all data references are absolute).
pub fn xa_be_x64_jit_rewrite_data(dforms: Val, local_lbls: Val, ext_tbl: Val, acc: Val) -> Val {
    if dforms.is_none() {
        reverse(acc)
    } else {
        let ins = head(dforms);
        let ext = (if (head(ins) == 47) { xa_be_x64_jit_ext_target(nth(1, ins), local_lbls) } else { None });
        xa_be_x64_jit_rewrite_data(tail(dforms), local_lbls, ext_tbl, cons((if ext.is_none() { ins } else { vec![46, xa_be_x64_jit_lookup_ext(ext, ext_tbl)] }), acc))
    }
}

/// Rewrite and stream each function IR into `sst` (per-function numeric label scopes), threading veneer state;
/// returns (sst next-id ven-map ven-rev).
pub fn xa_be_x64_jit_stream_irs(irs: Val, jc: Val, next_id: Val, ven_map: Val, ven_rev: Val, sst: Val) -> Val {
    if irs.is_none() {
        vec![sst, next_id, ven_map, ven_rev]
    } else {
        let rw = xa_be_x64_jit_rw_loop(head(irs), jc, next_id, ven_map, ven_rev, None);
        xa_be_x64_jit_stream_irs(tail(irs), jc, nth(1, rw), nth(2, rw), nth(3, rw), xa_stream_add_fn_ir(nth(0, rw), nth(2, jc), sst))
    }
}

/// Link user, init, and top-level IR plus data into a W^X JIT package at `jitvbase`: user functions precede
/// `xa_init_program` (the backtrace symbolization bound), top-level code and far veneers follow it.
pub fn xa_be_x64_emit_jit(u_irs: Val, init_ir: Val, top_irs: Val, udata: Val, symalist: Val, jitvbase: Val) -> Val {
    let u_n = xa_be_x64_jit_norm_irs(u_irs, None);
    let init_n = xa_norm_insts(init_ir);
    let top_n = xa_be_x64_jit_norm_irs(top_irs, None);
    let udata_n = xa_norm_insts(udata);
    let local_lbls = {
        let __th_1 = HashMap::new();
        let __th_2 = xa_be_x64_jit_collect_irs_lbls(u_n, __th_1);
        let __th_3 = xa_be_x64_jit_collect_lbls(init_n, __th_2);
        let __th_4 = xa_be_x64_jit_collect_irs_lbls(top_n, __th_3);
        xa_be_x64_jit_collect_lbls(udata_n, __th_4)
    };
    let ext_tbl = xa_be_x64_jit_ext_tbl(symalist, HashMap::new());
    let jc = vec![local_lbls, ext_tbl, jitvbase];
    let sst0 = xa_stream_new(0, xa_be_x64_jit_seed_tbl(symalist, local_lbls, None));
    let r1 = xa_be_x64_jit_stream_irs(u_n, jc, 0, HashMap::new(), None, sst0);
    let r2 = xa_be_x64_jit_stream_irs(vec![init_n], jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1));
    let r3 = xa_be_x64_jit_stream_irs(top_n, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2));
    let ven_rev = nth(3, r3);
    let sst4 = if ven_rev.is_none() {
        nth(0, r3)
    } else {
        xa_stream_add_ir(reverse(ven_rev), jitvbase, nth(0, r3))
    };
    xa_stream_finish_jit(sst4, xa_be_x64_jit_rewrite_data(udata_n, local_lbls, ext_tbl, None), jitvbase)
}

/// Synthesize the JIT unit's `xa_init_program`: frame-sized gs:[504] stack check, sandbox fuel tick, counted frame,
/// symbol/bigint/quote init, then a call to the post-init top-level function (no standalone const freeze or
/// sandbox-worker skip: those belong to the host binary); returns (cmod . peepholed-ir).
pub fn xa_be_x64_jit_init_program_ir(cmod: Val, top_fn: Val, fn_lbl_map: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    let qmod0 = xa_be_x64_cmod_reset_code(cmod);
    let rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0);
    let qmod1 = tail(rq);
    let quocode = reverse(xa_cmod_xcmcode(qmod1));
    let smod2 = xa_be_x64_cmod_reset_hot(qmod1);
    let objpfx = xa_cmod_xcmobjpfx(smod2);
    let nslots0 = al_wrap((3 + xa_fnctx_xfcmaxslot(head(rq))));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let sb_p = xa_cmod_sandbox_p(smod2);
    let _sb_fchk = if (al_truthy(sb_p) && (nslots > 4096)) {
        panic!("{}", "Sandbox frame size limit exceeded")
    } else {
        true
    };
    let b0 = xa_asm(
        None,
        label("xa_init_program"),
        mov_rgs(11, 504),
        add_ri(11, al_wrap((8 * al_wrap(((if (nslots > 4096) { 4096 } else { nslots }) + 4))))),
        cmp_rr(4, 11),
        jcc("be", "rt_sb_stack_err")
    );
    let b1 = if al_truthy(sb_p) {
        xa_asm(b0, mov_rgs(11, 328), sub_ri(11, 1), mov_gsr(328, 11), jcc("l", "rt_sandbox_fuel_err"))
    } else {
        b0
    };
    let b2 = xa_rt_pro_with(nslots, 0, b1);
    let b3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, b2);
    let b4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, b3);
    let b5 = xa_rev_prepend(quocode, b4);
    let b6 = if xa_cmod_xcmtops(smod2).is_none() {
        b5
    } else {
        xa_asm(b5, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map)))
    };
    let b7 = xa_rt_epi_onto(b6);
    cons(smod2, xa_peephole_for_mod(reverse(b7), smod2))
}

/// Compile AIR-L functions to peepholed x86-64 IR lists (`o2-peep-p`: the AOT O2 peephole used for non-sandbox
/// user code, else the module peephole), threading cmod intern tables; returns (irs . cmod).
pub fn xa_be_x64_jit_compile_irs(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, check_p: Val, o2_peep_p: Val, target: Val, acc: Val) -> Val {
    if funcs.is_none() {
        cons(reverse(acc), cmod)
    } else {
        let res = xa_be_x64_compile_fn_with_tgt(head(funcs), fn_lbl_map, data_map, cmod, fast_ra_p, check_p, target);
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let cmod1 = xa_be_x64_cmod_reset_hot(nth(1, payload));
            let ir = nth(0, payload);
            let opt = (if al_truthy(o2_peep_p) { xa_peephole_o2(ir) } else { xa_peephole_for_mod(ir, cmod1) });
            xa_be_x64_jit_compile_irs(tail(funcs), fn_lbl_map, data_map, cmod1, fast_ra_p, check_p, o2_peep_p, target, cons(opt, acc))
        }
    }
}

/// Lower a prepared cmod through AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for
/// sandboxes) to x86-64 and link a W^X JIT package; the top-level function and its lifted lambdas are split past
/// `xa_init_program` exactly like the AOT layout so top-level quotes and backtraces behave identically.
pub fn xa_be_x64_compile_jit_from_cmod(cmod0: Val, symalist: Val, jitvbase: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["jit", true, None]);
    let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(xa_air_mod_data(hmod), HashMap::new());
    let sb = (!xa_cmod_sandbox_p(cmod0b).is_none());
    let lmod = if al_truthy(sb) {
        xa_air_opt_verify_hmod(true, hmod)
    } else {
        xa_air_opt_compile_hmod(None, hmod)
    };
    let target = xa_air_ra_target_x64();
    let f_sp = xa_air_split_top_fn(xa_air_mod_funcs(lmod), top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let upr = xa_be_x64_jit_compile_irs(head(f_sp), fn_lbl_map, data_map, cmod0b, sb, sb, (!al_truthy(sb)), target, None);
    let tpr = xa_be_x64_jit_compile_irs(tail(f_sp), fn_lbl_map, data_map, tail(upr), sb, sb, None, target, None);
    let ipr = xa_be_x64_jit_init_program_ir(tail(tpr), top_fn, fn_lbl_map);
    xa_be_x64_emit_jit(head(upr), tail(ipr), head(tpr), xa_build_user_data(head(ipr)), symalist, jitvbase)
}

/// Compile raw Alien forms (user macros, std prelude, scan, shake, fixparam and type inference) into an x86-64
/// AIR W^X JIT package linked against the host runtime symbols in `symalist`.
// !caps: (!jit !io !try)
pub fn xa_be_x64_compile_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    let uforms = xa_expand_user_macros(forms);
    let mforms = xa_prep_forms_with(uforms, xa_forms_use_std_p(vec![uforms]));
    let no_tc = xa_cli_no_typecheck_p();
    let mod0a = xa_cmod_new();
    let mod0 = if al_truthy(no_tc) {
        xa_cmod_set_o2(mod0a, vec![None, None, None, xa_cflags_with_no_tc(None, true)])
    } else {
        mod0a
    };
    let mod1 = xa_scan_top_loop_pre(mforms, mod0);
    let mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None);
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)
}

/// Hardened sandbox front end (AST shape/cost budget, purity, no defmacro, no std redefinition, static caps) that
/// compiles untrusted forms into a fuel-ticked x86-64 AIR W^X JIT package.
// !caps: !io
pub fn xa_be_x64_compile_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    let forms = xa_norm_vec_lits(forms0);
    let _dchk = xa_sbx_check_depth(forms);
    let _chk = xa_check_no_internal_ops(forms);
    let _pchk = xa_check_pure_syntax(forms);
    let _sbok = xa_sb_validate_ast(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = (if al_truthy(xa_mod_has_forms_p(forms)) { xa_expand_modules(forms) } else { forms });
    let _nomac = if al_truthy(xa_umac_has_defmacro_p(mforms)) {
        panic!("{}", "defmacro is not supported inside xa-jit-sandbox; pre-expand macros first")
    } else {
        true
    };
    let expanded = xa_expand_macros_lim(mforms, 20000);
    let _dchk2 = xa_sbx_check_depth(expanded);
    let _nstd = xa_sb_check_no_std_redef(expanded);
    let pforms = xa_append_fast(xa_prep_std_forms(expanded), expanded);
    let cspec = xa_sandbox_caps_spec(caps);
    let cf = xa_cflags_with_no_tc(vec![None, cspec, true], xa_cli_no_typecheck_direct_p());
    let mod0a = xa_cmod_new();
    let mod0 = xa_be_x64_cmod_set_pure_o2(mod0a, vec![None, None, None, cf]);
    let mod1 = xa_scan_top_loop(pforms, mod0);
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), true));
    let mod1s = xa_shake_mod(mod1u, None);
    let mod1c = xa_check_caps_mod(xa_check_fn_caps_mod(mod1s, true));
    let mod1f = xa_infer_fixparams(mod1c);
    let mod1ty = xa_infer_types_mod(mod1f);
    xa_be_x64_compile_jit_from_cmod(mod1ty, symalist, jitvbase)
}

/// Re-run the post-emission IR checker across every compiled function in a selftest module.
pub fn xa_be_x64_check_all_fns_ir(fn_irs: Val, fns: Val) -> Val {
    if fn_irs.is_none() {
        true
    } else {
        let f = head(fns);
        let counted = (if (!xa_air_fn_attrs(f).is_none()) { None } else { None });
        let noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(f), "noguard");
        let ir = head(fn_irs);
        let has_push_i = xa_be_x64_ir_has_pushi_p(ir);
        let c = xa_be_x64_check_ir_opts(ir, has_push_i, 0, noguard_p);
        if al_truthy(head(c)) {
            xa_be_x64_check_all_fns_ir(tail(fn_irs), tail(fns))
        } else {
            None
        }
    }
}

/// Selftest helper: check whether an IR list emits a counted-frame `push imm` (opcode 20).
pub fn xa_be_x64_ir_has_pushi_p(ir: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) && (head(head(ir)) == 20)) {
        true
    } else {
        xa_be_x64_ir_has_pushi_p(tail(ir))
    }
}

/// Selftest helper: check whether an IR list contains any instruction with the given opcode number.
pub fn xa_be_x64_ir_has_op_p(ir: Val, op: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) && (head(head(ir)) == op)) {
        true
    } else {
        xa_be_x64_ir_has_op_p(tail(ir), op)
    }
}

/// Selftest helper: check whether an IR list contains an instruction matching an exact tuple.
pub fn xa_be_x64_ir_has_exact_op_p(ir: Val, pat: Val) -> Val {
    if ir.is_none() {
        None
    } else if (head(ir) == pat) {
        true
    } else {
        xa_be_x64_ir_has_exact_op_p(tail(ir), pat)
    }
}

/// Selftest helper: return the 0-based index of the first IR instruction matching `pat`, or -1 if absent.
pub fn xa_be_x64_ir_index_exact(ir: Val, pat: Val, idx: Val) -> Val {
    if ir.is_none() {
        -1
    } else if (head(ir) == pat) {
        idx
    } else {
        xa_be_x64_ir_index_exact(tail(ir), pat, al_wrap((idx + 1)))
    }
}

/// Selftest helper: verify that an IR list copies closure-self out of entry register r10 (id 10).
pub fn xa_be_x64_ir_has_r10_copy_p(ir: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) &&
        al_truthy({
            let ins = head(ir);
            (((head(ins) == 1) && (nth(2, ins) == 10)) || ((head(ins) == 3) && (nth(3, ins) == 10)))
        })) {
        true
    } else {
        xa_be_x64_ir_has_r10_copy_p(tail(ir))
    }
}

/// Selftest helper: check whether an IR list references a given RIP-relative symbol label.
pub fn xa_be_x64_ir_has_lbl_ref_p(ir: Val, lbl: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) &&
        al_truthy({
            let ins = head(ir);
            (
                (((head(ins) == 16) || (head(ins) == 15)) && (nth(2, ins) == lbl)) ||
                ((head(ins) == 17) && (nth(1, ins) == lbl))
            )
        })) {
        true
    } else {
        xa_be_x64_ir_has_lbl_ref_p(tail(ir), lbl)
    }
}

/// Selftest helper: check whether an IR list defines a given assembly label (opcode 0).
pub fn xa_be_x64_ir_has_lbl_def_p(ir: Val, lbl: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) && (head(head(ir)) == 0) && (nth(1, head(ir)) == lbl)) {
        true
    } else {
        xa_be_x64_ir_has_lbl_def_p(tail(ir), lbl)
    }
}

/// Selftest helper: check whether an IR list moves from or into a specific GPR id (e.g. hp=r12, hl=r13).
pub fn xa_be_x64_ir_has_mov_reg_p(ir: Val, reg: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) &&
        al_truthy({
            let ins = head(ir);
            let op = head(ins);
            (
                ((op == 1) && ((nth(1, ins) == reg) || (nth(2, ins) == reg))) ||
                (((op == 2) && (nth(1, ins) == reg)) || ((op == 3) && (nth(3, ins) == reg)))
            )
        })) {
        true
    } else {
        xa_be_x64_ir_has_mov_reg_p(tail(ir), reg)
    }
}

/// Selftest helper: check whether an IR list reads a specific GPR id as a move/store source.
pub fn xa_be_x64_ir_has_src_reg_p(ir: Val, reg: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) &&
        al_truthy({
            let ins = head(ir);
            let op = head(ins);
            (((op == 1) && (nth(2, ins) == reg)) || ((op == 3) && (nth(3, ins) == reg)))
        })) {
        true
    } else {
        xa_be_x64_ir_has_src_reg_p(tail(ir), reg)
    }
}

/// Selftest helper: count occurrences of a specific numeric opcode in an IR list.
pub fn xa_be_x64_ir_count_op(ir: Val, op: Val, acc: Val) -> Val {
    if ir.is_none() {
        acc
    } else if (pairp(head(ir)) && (head(head(ir)) == op)) {
        xa_be_x64_ir_count_op(tail(ir), op, al_wrap((acc + 1)))
    } else {
        xa_be_x64_ir_count_op(tail(ir), op, acc)
    }
}

/// Verify tailcall frame-retention and safepoint invariants across fixture functions for x64 or a64.
pub fn xa_be_x64_tail_frame_test_loop(fns: Val, target: Val, a64_p: Val, fast_p: Val) -> Val {
    if fns.is_none() {
        true
    } else {
        let f = head(fns);
        let name = xa_air_fn_name(f);
        let retains = ((name == "closure_zero") || ((name == "variadic_zero") || (name == "variadic_one")));
        let counted = (if al_truthy(retains) { retains } else { (name == "normal_call") });
        let pr = (if al_truthy(a64_p) { xa_be_a64_build_mir(f, target) } else { xa_be_x64_build_mir(f, target) });
        let mfn = nth(0, pr);
        let minsts = xa_air_ra_mblk_minsts(xa_air_ra_mfn_blks(mfn)[0]);
        let flags = xa_air_ra_minst_flags(al_vec_ref(minsts, al_wrap((minsts.len() - 1))));
        let ra = if al_truthy(fast_p) {
            xa_air_ra_allocate_fast(mfn, target)
        } else {
            xa_air_ra_allocate(mfn, target)
        };
        let fr = if al_truthy(a64_p) {
            xa_be_a64_build_frame(f, mfn, ra, nth(2, pr))
        } else {
            xa_be_x64_build_frame(f, mfn, ra, nth(2, pr))
        };
        let fr_counted = (if al_truthy(a64_p) { xa_be_a64_fr_counted_p(fr) } else { xa_be_x64_fr_counted_p(fr) });
        let stage = (if al_truthy(a64_p) { xa_be_a64_fr_max_stage(fr) } else { xa_be_x64_fr_max_stage(fr) });
        let raw_roots = if al_truthy(a64_p) {
            xa_be_a64_fr_saved_raw_offs(fr)
        } else {
            xa_be_x64_fr_saved_raw_offs(fr)
        };
        if (((!xa_air_ra_mfn_has_safepoint(mfn).is_none()) == counted) &&
            ((!xa_air_ra_res_counted_p(ra).is_none()) == counted) &&
            ((!fr_counted.is_none()) == counted) &&
            al_truthy((if al_truthy(retains) { ((flags & 3) == 3) } else { ((flags & 1) == 0) })) &&
            (stage == (if (name == "variadic_one") { 1 } else { 0 })) &&
            ((!al_truthy(counted)) || raw_roots.is_none()) &&
            al_truthy(head(xa_air_ra_check_result(mfn, target, ra)))) {
            xa_be_x64_tail_frame_test_loop(tail(fns), target, a64_p, fast_p)
        } else {
            panic!("{}", concat("tail frame layout mismatch in ", xa_air_ra_tgt_name(target), " ", name));
        }
    }
}

/// Selftest helper: dense switch arm text `(k (blk))` for keys lo..hi-1.
pub fn xa_be_x64_jtbl_arms_text(k: Val, hi: Val, blk: Val, acc: Val) -> Val {
    if (k >= hi) {
        string_join(reverse(acc), " ")
    } else {
        xa_be_x64_jtbl_arms_text(al_wrap((k + 1)), hi, blk, cons(concat("(", concat(k.to_string(), concat(" (", concat(blk, "))")))), acc))
    }
}

/// Selftest helper: true when an IR list compares some register against immediate `imm` (op 10).
pub fn xa_be_x64_ir_has_cmp_imm_p(ir: Val, imm: Val) -> Val {
    if ir.is_none() {
        None
    } else if (pairp(head(ir)) && (head(head(ir)) == 10) && (nth(2, head(ir)) == imm)) {
        true
    } else {
        xa_be_x64_ir_has_cmp_imm_p(tail(ir), imm)
    }
}

/// Edge-copy adjacency regression: a block param holding its source's register from their shared boundary must not be
/// evicted by another interval starting there (it would touch that source in the same register). Compiles the
/// triggering program through the checked AIR dump pipeline (post-RA checker on), which raises on an overlap.
// !caps: (!jit !io !try)
pub fn xa_be_x64_adj_evict_selftest() -> Val {
    let src = "(def opaque (x n) (if (<= n 0) x (opaque x (- n 1))))\n              (def trigger (c a b)\n                (mv-let (p1 p2)\n                  (if c\n                    (let* ((x1 (opaque a 0)) (y1 (opaque b 0))) (values x1 y1))\n                    (let* ((x2 (opaque a 0)) (y2 (opaque b 0))) (values x2 y2)))\n                  (opaque p2 1) (opaque p2 2) (opaque p2 3) (opaque p2 4) (opaque p2 5)\n                  (opaque a 1) (opaque a 2) (opaque a 3) (opaque a 4) (opaque a 5)\n                  (opaque b 1) (opaque b 2) (opaque b 3) (opaque b 4) (opaque b 5)\n                  (opaque a 6) (opaque b 6)\n                  (if (null p1) 1 2)))\n              (print (list (trigger t 10 20) (trigger nil 30 40)))";
    stringp(xa_dump_air_mir_sexp_core(xa_std_parse_lisp(src), None, None))
}

/// Jump-table bounds regression: a masked switch index elides its bounds check only when the mask also clears the
/// result type's sign bit (an i8 `l.and` with mask 128 is sign-extended negative and must keep `cmp idx, span`); an
/// i64 index masked below the span drops it. Raises on failure.
pub fn xa_be_x64_jtbl_mask_selftest() -> Val {
    let src = string_join(
        vec![
            "(air-module jtbl_mask (func sw_i8 ((a i8)) -> (i64) (block entry ((a i8))",
            "(= (x i8) (l.and a (i 128))) (switch x",
            xa_be_x64_jtbl_arms_text(0, 64, "b0", None),
            "(128 (b1)) (default (bd)))) (block b0 () (ret (i 10))) (block b1 () (ret (i 128)))",
            "(block bd () (ret (i 42)))) (func sw_i64 ((a i64)) -> (i64) (block entry ((a i64))",
            "(= (x i64) (l.and a (i 7))) (switch x",
            xa_be_x64_jtbl_arms_text(0, 8, "b0", None),
            "(default (bd)))) (block b0 () (ret (i 1))) (block bd () (ret (i 2)))))"
        ],
        " "
    );
    let pr = xa_air_parse_str(src);
    let res = if al_truthy(head(pr)) {
        xa_be_x64_compile_mod(tail(pr), HashMap::new(), xa_cmod_new(), None)
    } else {
        xa_air_err("jtbl fixture parse")
    };
    let irs = (if al_truthy(xa_air_err_p(res)) { None } else { nth(0, tail(res)) });
    if (pairp(irs) &&
        pairp(tail(irs)) &&
        al_truthy(xa_be_x64_ir_has_op_p(head(irs), 60)) &&
        al_truthy(xa_be_x64_ir_has_cmp_imm_p(head(irs), 129)) &&
        al_truthy(xa_be_x64_ir_has_op_p(nth(1, irs), 60)) &&
        (!(al_truthy(xa_be_x64_ir_has_cmp_imm_p(nth(1, irs), 8))))) {
        true
    } else {
        panic!("{}", "x64 selftest: jump-table mask bounds check regression");
    }
}

/// Run tailcall frame-layout regression checks under both full and fast RA on x64 or a64.
pub fn xa_be_x64_tail_frame_selftest(a64_p: Val) -> Val {
    let src = "(air-module tail_frame\n             (func closure_zero ((c val)) -> (val)\n               (block entry ((c val)) (tailcall.clo c)))\n             (func variadic_zero () -> (val)\n               (block entry () (tailcall.rt (sym rt_b_vec))))\n             (func variadic_one ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_vec) v)))\n             (func normal_call () -> (val)\n               (block entry ()\n                 (= (v val) (call.rt (sym rt_b_vec)))\n                 (ret v)))\n             (func fixed_jump ((v val)) -> (val)\n               (block entry ((v val)) (tailcall.rt (sym rt_b_car) v)))\n             (func user_jump () -> (val)\n               (block entry () (tailcall variadic_zero))))";
    let parsed = xa_air_parse_str(src);
    let fns = if al_truthy(head(parsed)) {
        xa_air_mod_funcs(tail(parsed))
    } else {
        panic!("{}", concat("tail frame fixture: ", tail(parsed)))
    };
    let target = (if al_truthy(a64_p) { xa_air_ra_target_a64() } else { xa_air_ra_target_x64() });
    if al_truthy(xa_be_x64_tail_frame_test_loop(fns, target, a64_p, None)) {
        xa_be_x64_tail_frame_test_loop(fns, target, a64_p, true)
    } else {
        None
    }
}

/// Selftest helper: collect the `jl` targets of every contiguous sandbox fuel tick (gs:[328] load, `sub 1`, store, `jl`).
pub fn xa_be_x64_ir_fuel_tick_tgts(ir: Val, acc: Val) -> Val {
    if ir.is_none() {
        reverse(acc)
    } else if ((head(ir) == vec![70, 11, 328]) &&
        (nth(1, ir) == vec![12, 11, 1]) &&
        (nth(2, ir) == vec![71, 328, 11]) &&
        pairp(nth(3, ir)) &&
        (head(nth(3, ir)) == 5) &&
        (nth(1, nth(3, ir)) == "l")) {
        xa_be_x64_ir_fuel_tick_tgts(tail(ir), cons(nth(2, nth(3, ir)), acc))
    } else {
        xa_be_x64_ir_fuel_tick_tgts(tail(ir), acc)
    }
}

/// Selftest helper: true iff `ir` defines label `lbl` immediately followed by `call rt_sandbox_fuel_err; pause`.
pub fn xa_be_x64_ir_has_fuel_stub_p(ir: Val, lbl: Val) -> Val {
    if ir.is_none() {
        None
    } else if ((head(ir) == vec![0, lbl]) &&
        (nth(1, ir) == vec![9, "rt_sandbox_fuel_err"]) &&
        (nth(2, ir) == vec![75])) {
        true
    } else {
        xa_be_x64_ir_has_fuel_stub_p(tail(ir), lbl)
    }
}

/// Selftest helper: every loop-header tick target is a direct `rt_sandbox_fuel_err` (`cold-p` nil) or a local label
/// whose cold stub CALLs it (`cold-p` t).
pub fn xa_be_x64_fuel_loop_tgts_ok_p(ir: Val, tgts: Val, cold_p: Val) -> Val {
    if tgts.is_none() {
        true
    } else if al_truthy(if al_truthy(cold_p) {
        (if numberp(head(tgts)) { xa_be_x64_ir_has_fuel_stub_p(ir, head(tgts)) } else { None })
    } else {
        (head(tgts) == "rt_sandbox_fuel_err")
    }) {
        xa_be_x64_fuel_loop_tgts_ok_p(ir, tail(tgts), cold_p)
    } else {
        None
    }
}

/// Selftest helper: true iff `ir` carries exactly one direct prologue fuel tick followed by `n-loop` loop-header ticks
/// of the expected kind (direct `jl` when frameless, cold CALL stub when framed).
pub fn xa_be_x64_fuel_ticks_ok_p(ir: Val, n_loop: Val, cold_p: Val) -> Val {
    let tgts = xa_be_x64_ir_fuel_tick_tgts(ir, None);
    if (xa_list_len(tgts) == al_wrap((1 + n_loop))) {
        if (head(tgts) == "rt_sandbox_fuel_err") {
            xa_be_x64_fuel_loop_tgts_ok_p(ir, tail(tgts), cold_p)
        } else {
            None
        }
    } else {
        None
    }
}

/// Selftest helper: true iff `ir` references the sandbox fuel trap anywhere (it must not in non-sandbox code).
pub fn xa_be_x64_ir_refs_fuel_p(ir: Val) -> Val {
    al_or(
        xa_be_x64_ir_has_exact_op_p(ir, vec![5, "l", "rt_sandbox_fuel_err"]),
        || al_or(
            xa_be_x64_ir_has_exact_op_p(ir, vec![9, "rt_sandbox_fuel_err"]),
            || (!(xa_be_x64_ir_fuel_tick_tgts(ir, None)).is_none())
        )
    )
}

/// Selftest for the M6 x86-64 AIR JIT: sandbox prologue/loop-header fuel ticks (direct `jl` in frameless bodies,
/// cold CALL stub in framed ones) that survive both peepholes and stay out of non-sandbox code, plus near/far
/// external-reference rewriting, data relocation, and shadow-safe seeding. Returns t or a diagnostic list.
pub fn xa_be_x64_jit_selftest(cmod0: Val) -> Val {
    let pr = xa_air_parse_str("(air-module jit_sb_x64\n                  (func jsb_framed ((n i64) (f f64)) -> (i64)\n                    (attrs (effects read write alloc move hp trap div) (caps))\n                    (block entry ((n i64) (f f64))\n                      (jump (lh n)))\n                    (block lh ((k i64)) (attrs loop-header)\n                      (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex k1) (lh k1)))\n                    (block ex ((res i64))\n                      (ret res)))\n                  (func jsb_leaf ((x i64)) -> (i64)\n                    (attrs (effects div) (caps))\n                    (block entry ((x i64))\n                      (jump (lh2 x)))\n                    (block lh2 ((k i64)) (attrs loop-header)\n                      (= (k1 i64) (l.sub k (i 1)))\n                      (= (done b1) (l.eq k1 (i 0)))\n                      (br done (ex2 k1) (lh2 k1)))\n                    (block ex2 ((res i64))\n                      (ret res))))");
    let amod = (if al_truthy(head(pr)) { tail(pr) } else { None });
    let sb_cmod = xa_be_x64_cmod_set_pure_o2(cmod0, vec![None, None, None, vec![None, None, true]]);
    let fa_res = if amod.is_none() {
        xa_air_err("jit parse")
    } else {
        xa_be_x64_compile_mod(amod, HashMap::new(), sb_cmod, true)
    };
    let fu_res = if amod.is_none() {
        xa_air_err("jit parse")
    } else {
        xa_be_x64_compile_mod(amod, HashMap::new(), sb_cmod, None)
    };
    let pl_res = if amod.is_none() {
        xa_air_err("jit parse")
    } else {
        xa_be_x64_compile_mod(amod, HashMap::new(), cmod0, None)
    };
    let fa_irs = (if al_truthy(xa_air_err_p(fa_res)) { None } else { nth(0, tail(fa_res)) });
    let fu_irs = (if al_truthy(xa_air_err_p(fu_res)) { None } else { nth(0, tail(fu_res)) });
    let pl_irs = (if al_truthy(xa_air_err_p(pl_res)) { None } else { nth(0, tail(pl_res)) });
    let fr_ir = nth(0, fa_irs);
    let lf_ir = nth(1, fu_irs);
    let fuel_ok = if (!al_truthy(xa_air_err_p(fa_res))) {
        if (!al_truthy(xa_air_err_p(fu_res))) {
            if (!al_truthy(xa_air_err_p(pl_res))) {
                if al_truthy(xa_be_x64_ir_has_exact_op_p(fr_ir, vec![18, 5])) {
                    if al_truthy(xa_be_x64_fuel_ticks_ok_p(fr_ir, 1, true)) {
                        if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_for_mod(fr_ir, sb_cmod), 1, true)) {
                            if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_o2(fr_ir), 1, true)) {
                                if (!(al_truthy(xa_be_x64_ir_has_exact_op_p(lf_ir, vec![18, 5])))) {
                                    if al_truthy(xa_be_x64_fuel_ticks_ok_p(lf_ir, 1, None)) {
                                        if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_for_mod(lf_ir, sb_cmod), 1, None)) {
                                            if al_truthy(xa_be_x64_fuel_ticks_ok_p(xa_peephole_o2(lf_ir), 1, None)) {
                                                (
                                                    (!(al_truthy(xa_be_x64_ir_has_exact_op_p(lf_ir, vec![9, "rt_sandbox_fuel_err"])))) &&
                                                    (
                                                        (!(al_truthy(xa_be_x64_ir_refs_fuel_p(nth(0, pl_irs))))) &&
                                                        (!(al_truthy(xa_be_x64_ir_refs_fuel_p(nth(1, pl_irs)))))
                                                    )
                                                )
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let ext = xa_be_x64_jit_ext_tbl(vec![cons("rt_alloc", 4200000), cons("rt_val_t", 4204096), cons("rt_clo_x", 4208192)], HashMap::new());
    let lcl = map_put(HashMap::new(), "xfn_f", true);
    let src = vec![
        vec![0, "xfn_f"],
        vec![9, "rt_alloc"],
        vec![6, "e", "rt_alloc"],
        vec![8, "rt_alloc"],
        vec![16, 0, "rt_val_t"],
        vec![15, 1, "rt_clo_x"],
        vec![17, "rt_val_t", 2],
        vec![9, "xfn_f"],
        vec![21]
    ];
    let far = xa_be_x64_jit_rw_loop(src, vec![lcl, ext, 139637976727552], 0, HashMap::new(), None, None);
    let near = xa_be_x64_jit_rw_loop(src, vec![lcl, ext, 134217728], 0, HashMap::new(), None, None);
    let rw_ok = if (nth(0, far) == vec![
            vec![0, "xfn_f"],
            vec![9, ".Ljit_ven_0"],
            vec![5, "e", ".Ljit_ven_0"],
            vec![7, ".Ljit_ven_0"],
            vec![4, 0, 4204096],
            vec![2, 0, 0, 0],
            vec![4, 1, 4208192],
            vec![4, 11, 4204096],
            vec![3, 11, 0, 2],
            vec![9, "xfn_f"],
            vec![21]
        ]) {
        if (nth(1, far) == 1) {
            if (reverse(nth(3, far)) == vec![vec![0, ".Ljit_ven_0"], vec![46, 796855659068007935], vec![46, 4200000]]) {
                if (nth(0, near) == vec![
                        vec![0, "xfn_f"],
                        vec![9, "rt_alloc"],
                        vec![5, "e", "rt_alloc"],
                        vec![7, "rt_alloc"],
                        vec![16, 0, "rt_val_t"],
                        vec![15, 1, "rt_clo_x"],
                        vec![17, "rt_val_t", 2],
                        vec![9, "xfn_f"],
                        vec![21]
                    ]) {
                    if (nth(3, near)).is_none() {
                        if (xa_be_x64_jit_rewrite_data(vec![vec![47, "rt_clo_x"], vec![47, "xfn_f"], vec![46, 5]], lcl, ext, None) == vec![vec![46, 4208192], vec![47, "xfn_f"], vec![46, 5]]) {
                            if al_truthy({
                                    let seed = xa_be_x64_jit_seed_tbl(vec![cons("xfn_f", 1), cons("rt_alloc", 4200000)], lcl, None);
                                    ((seed.get("rt_alloc") == 4200000) && (!seed.contains_key("xfn_f")))
                                }) {
                                if al_truthy({
                                        let cv = xa_be_x64_jit_rw_loop(vec![vec![9, "rt_alloc"], vec![9, ".Ljit_ven_0"]], vec![map_put(lcl, ".Ljit_ven_0", true), ext, 139637976727552], 0, HashMap::new(), None, None);
                                        (
                                            (nth(0, cv) == vec![vec![9, ".Ljit_ven_1"], vec![9, ".Ljit_ven_0"]]) &&
                                            (
                                                (nth(1, cv) == 2) &&
                                                (reverse(nth(3, cv)) == vec![vec![0, ".Ljit_ven_1"], vec![46, 796855659068007935], vec![46, 4200000]])
                                            )
                                        )
                                    }) {
                                    if al_truthy(xa_be_x64_jit_rel32_safe_p((134217728 + 2147483647), 134217728)) {
                                        if (!(al_truthy(xa_be_x64_jit_rel32_safe_p((134217728 + 2147483648), 134217728)))) {
                                            if al_truthy(xa_be_x64_jit_rel32_safe_p(((134217728 + 33619968) - 2147483648), 134217728)) {
                                                (!(al_truthy(xa_be_x64_jit_rel32_safe_p(((134217728 + 33619968) - 2147483649), 134217728))))
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    if (al_truthy(fuel_ok) && al_truthy(rw_ok)) {
        true
    } else {
        vec![
            sym("fuel"),
            fuel_ok,
            sym("errs"),
            vec![
                (if al_truthy(xa_air_err_p(fa_res)) { tail(fa_res) } else { true }),
                (if al_truthy(xa_air_err_p(fu_res)) { tail(fu_res) } else { true }),
                (if al_truthy(xa_air_err_p(pl_res)) { tail(pl_res) } else { true })
            ],
            sym("framed"),
            xa_be_x64_ir_fuel_tick_tgts(fr_ir, None),
            sym("leaf"),
            vec![xa_be_x64_ir_has_exact_op_p(lf_ir, vec![18, 5]), xa_be_x64_ir_fuel_tick_tgts(lf_ir, None)],
            sym("rw"),
            rw_ok,
            sym("far"),
            nth(0, far)
        ]
    }
}

/// Regression checks for the AIR SIMD backend fixes: memory-staged v.or/v.widen/v.extract, vfmadd213 aliasing,
/// the post-emission opcode range, and fail-closed 256-bit function boundaries and operands. Returns t or failures.
pub fn xa_be_x64_simd_selftest() -> Val {
    let pos_src = "(air-module simd_pos (attrs privileged)\n              (func t_vz ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (z (vec f32 4)) (v.broadcast (type (vec f32 4)) (f 0.0)))\n                  (v.store (type (vec f32 4)) p (i 0) z)\n                  (ret)))\n              (func t_or ((p ptr)) -> ()\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (v0 (vec i8 16)) (v.load (type (vec i8 16)) p (i 0)))\n                  (= (v1 (vec i8 16)) (v.load (type (vec i8 16)) p (i 16)))\n                  (= (v2 (vec i8 16)) (v.load (type (vec i8 16)) p (i 32)))\n                  (= (v3 (vec i8 16)) (v.load (type (vec i8 16)) p (i 48)))\n                  (= (v4 (vec i8 16)) (v.load (type (vec i8 16)) p (i 64)))\n                  (= (v5 (vec i8 16)) (v.load (type (vec i8 16)) p (i 80)))\n                  (= (v6 (vec i8 16)) (v.load (type (vec i8 16)) p (i 96)))\n                  (= (v7 (vec i8 16)) (v.load (type (vec i8 16)) p (i 112)))\n                  (= (v8 (vec i8 16)) (v.load (type (vec i8 16)) p (i 128)))\n                  (= (v9 (vec i8 16)) (v.load (type (vec i8 16)) p (i 144)))\n                  (= (v10 (vec i8 16)) (v.load (type (vec i8 16)) p (i 160)))\n                  (= (v11 (vec i8 16)) (v.load (type (vec i8 16)) p (i 176)))\n                  (= (v12 (vec i8 16)) (v.load (type (vec i8 16)) p (i 192)))\n                  (= (v13 (vec i8 16)) (v.load (type (vec i8 16)) p (i 208)))\n                  (= (v14 (vec i8 16)) (v.load (type (vec i8 16)) p (i 224)))\n                  (= (v15 (vec i8 16)) (v.load (type (vec i8 16)) p (i 240)))\n                  (= (v16 (vec i8 16)) (v.load (type (vec i8 16)) p (i 256)))\n                  (= (v17 (vec i8 16)) (v.load (type (vec i8 16)) p (i 272)))\n                  (= (o1 (vec i8 16)) (v.or v17 v16))\n                  (= (o2 (vec i8 16)) (v.or o1 v15))\n                  (= (o3 (vec i8 16)) (v.or o2 v14))\n                  (= (o4 (vec i8 16)) (v.or o3 v13))\n                  (= (o5 (vec i8 16)) (v.or o4 v12))\n                  (= (o6 (vec i8 16)) (v.or o5 v11))\n                  (= (o7 (vec i8 16)) (v.or o6 v10))\n                  (= (o8 (vec i8 16)) (v.or o7 v9))\n                  (= (o9 (vec i8 16)) (v.or o8 v8))\n                  (= (o10 (vec i8 16)) (v.or o9 v7))\n                  (= (o11 (vec i8 16)) (v.or o10 v6))\n                  (= (o12 (vec i8 16)) (v.or o11 v5))\n                  (= (o13 (vec i8 16)) (v.or o12 v4))\n                  (= (o14 (vec i8 16)) (v.or o13 v3))\n                  (= (o15 (vec i8 16)) (v.or o14 v2))\n                  (= (o16 (vec i8 16)) (v.or o15 v1))\n                  (= (o17 (vec i8 16)) (v.or o16 v0))\n                  (v.store (type (vec i8 16)) p (i 0) o17)\n                  (ret)))\n              (func t_we ((p ptr)) -> (i64)\n                (attrs (effects read write) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f32 4)) (v.load (type (vec f32 4)) p (i 0)))\n                  (= (w (vec f64 2)) (v.widen (type (vec f64 2)) a))\n                  (v.store (type (vec f64 2)) p (i 16) w)\n                  (= (b (vec i32 4)) (v.load (type (vec i32 4)) p (i 32)))\n                  (= (wi (vec i64 2)) (v.widen (type (vec i64 2)) b))\n                  (v.store (type (vec i64 2)) p (i 48) wi)\n                  (= (h (vec f64 2)) (v.extract (type (vec f64 2)) w (i 0)))\n                  (v.store (type (vec f64 2)) p (i 64) h)\n                  (= (e i32) (v.extract (type i32) b (i 2)))\n                  (= (r i64) (l.sext (type i64) e))\n                  (ret r)))\n              (func t_fma ((p ptr)) -> ()\n                (attrs (effects read write sync) noguard)\n                (block b0 ((p ptr))\n                  (= (a (vec f64 4)) (v.load (type (vec f64 4)) p (i 0)))\n                  (= (b (vec f64 4)) (v.load (type (vec f64 4)) p (i 32)))\n                  (= (c (vec f64 4)) (v.load (type (vec f64 4)) p (i 64)))\n                  (= (d (vec f64 4)) (v.fma a b c))\n                  (= (e (vec f64 4)) (v.add d c))\n                  (v.store (type (vec f64 4)) p (i 96) e)\n                  (v.zeroupper)\n                  (ret))))";
    let neg_src = "(air-module simd_neg (attrs privileged)\n              (func t_p256 ((v (vec f64 4))) -> ()\n                (attrs noguard)\n                (block b0 ((v (vec f64 4)))\n                  (ret))))";
    let pos_pr = xa_air_parse_str(pos_src);
    let neg_pr = xa_air_parse_str(neg_src);
    let pos_res = if al_truthy(head(pos_pr)) {
        xa_be_x64_compile_mod_full_opts(tail(pos_pr), HashMap::new(), xa_cmod_new(), None, true, true, true)
    } else {
        xa_air_err(concat("parse: ", tail(pos_pr).to_string()))
    };
    let neg_res = if al_truthy(head(neg_pr)) {
        xa_be_x64_compile_mod_full_opts(tail(neg_pr), HashMap::new(), xa_cmod_new(), None, true, true, true)
    } else {
        xa_air_err(concat("parse: ", tail(neg_pr).to_string()))
    };
    let neg_msg = (if al_truthy(xa_air_err_p(neg_res)) { tail(neg_res).to_string() } else { "" });
    let v4 = vec![sym("vec"), "f64", 4];
    let v2 = vec![sym("vec"), "f64", 2];
    let vt = map_put(map_put(HashMap::new(), "n", vec!["n", v2]), "w", vec!["w", v4]);
    let red_wide = xa_be_x64_v_wide_inst_p("v.reduce", vec![vec![sym("imm-sym"), "add"], vec![sym("var"), "w"]], "f64", vt);
    let red_narrow = xa_be_x64_v_wide_inst_p("v.reduce", vec![vec![sym("imm-sym"), "add"], vec![sym("var"), "n"]], "f64", vt);
    let lg_ir = reverse(nth(0, xa_be_x64_load_gpr(cons(sym("mem-ymm"), -64), 0, vec![None, None, xa_cmod_new()])));
    let sg_ir = reverse(nth(0, xa_be_x64_store_gpr(cons(sym("mem-simd"), -48), 2, vec![None, None, xa_cmod_new()])));
    let fails = {
        let __th_1 = None;
        let __th_2 = cons(
            (if al_truthy(xa_air_err_p(pos_res)) { vec![sym("pos"), tail(pos_res)] } else { None }),
            __th_1
        );
        let __th_3 = cons(
            if (al_truthy(xa_air_err_p(neg_res)) &&
                    al_truthy(string_find(neg_msg, "crosses a function boundary", 0))) {
                None
            } else {
                vec![sym("neg-abi"), neg_msg]
            },
            __th_2
        );
        let __th_4 = cons(
            if (al_truthy(red_wide) && (!al_truthy(red_narrow))) {
                None
            } else {
                vec![sym("wide-reduce"), red_wide, red_narrow]
            },
            __th_3
        );
        let __th_5 = cons(
            if (al_truthy(xa_be_a64_v_wide_ty_p(v4)) && (!al_truthy(xa_be_a64_v_wide_ty_p(v2)))) {
                None
            } else {
                vec![sym("a64-wide")]
            },
            __th_4
        );
        cons(
            if ((lg_ir == vec![vec![2, 0, 5, -64]]) && (sg_ir == vec![vec![3, 5, -48, 2]])) {
                None
            } else {
                vec![sym("gpr-slot-moves"), lg_ir, sg_ir]
            },
            __th_5
        )
    };
    let bad = xa_be_x64_simd_st_nonnil(fails, None);
    if bad.is_none() {
        true
    } else {
        bad
    }
}

/// Collects the non-nil entries of a failure list.
pub fn xa_be_x64_simd_st_nonnil(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if head(xs).is_none() {
        xa_be_x64_simd_st_nonnil(tail(xs), acc)
    } else {
        xa_be_x64_simd_st_nonnil(tail(xs), cons(head(xs), acc))
    }
}

/// Comprehensive built-in self-test covering runtime ABIs, full/fast RA codegen, SIMD/FP/atomics,
/// arenas/catches, privileged ops, SIB addressing, branch fusion, jump tables, and frameless retry.
pub fn xa_be_x64_selftest() -> Val {
    let _tail_frame_check = xa_be_x64_tail_frame_selftest(None);
    let _jtbl_mask_check = xa_be_x64_jtbl_mask_selftest();
    let abi_vec = xa_be_x64_rt_abi("rt_b_vec");
    let abi_cons = xa_be_x64_rt_abi("rt_b_cons");
    let abi_fxadd = xa_be_x64_rt_abi("rt_b_fx_add");
    let abi_vsum = xa_be_x64_rt_abi("rt_b_i64_vec_sum");
    let abi_auw = xa_be_x64_rt_abi("rt_arena_unwind_to");
    let abi_self = xa_be_x64_rt_abi("rt_b_self");
    let abi_unk = xa_be_x64_rt_abi("rt_b_custom_unknown");
    let abi_schk = xa_be_x64_rt_abi("rt_slice_chk");
    let abi_srstr = xa_be_x64_rt_abi("rt_str_range_to_str");
    let abi_srsym = xa_be_x64_rt_abi("rt_str_range_to_sym");
    let abi_mgsr = xa_be_x64_rt_abi("rt_map_get_str_range");
    let abi_sreq = xa_be_x64_rt_abi("rt_str_range_eq");
    let abi_nump = xa_be_x64_rt_abi("rt_b_numberp");
    let abi_v2i = xa_be_x64_rt_abi("rt_val_to_i64");
    let abi_i2v = xa_be_x64_rt_abi("rt_i64_to_val");
    let abi_fbox = xa_be_x64_rt_abi("rt_f64_box_slow");
    let abi_rst = xa_be_x64_rt_abi("rt_b_recv_stash_take");
    let abi_rsp = xa_be_x64_rt_abi("rt_b_recv_stash_put");
    let abi_rdl = xa_be_x64_rt_abi("rt_b_recv_deadline");
    let abi_rmb = xa_be_x64_rt_abi("rt_b_recv_mbox_raw");
    let abi_par = xa_be_x64_rt_abi("rt_b_par_run");
    let abi_fut = xa_be_x64_rt_abi("rt_b_future");
    let abi_frc = xa_be_x64_rt_abi("rt_b_force");
    let abi_spw = xa_be_x64_rt_abi("rt_b_spawn");
    let abi_snd = xa_be_x64_rt_abi("rt_b_send");
    let abi_rcv = xa_be_x64_rt_abi("rt_b_recv");
    let abi_rtm = xa_be_x64_rt_abi("rt_b_recv_timeout");
    let abi_mon = xa_be_x64_rt_abi("rt_b_monitor");
    let abi_pmp = xa_be_x64_rt_abi("rt_b_pmap");
    let abi_pmv = xa_be_x64_rt_abi("rt_b_pmap_vec");
    let abi_pfd = xa_be_x64_rt_abi("rt_b_pfold");
    let abi_hmc = xa_be_x64_rt_abi("rt_b_hmac_sha256");
    let hijack_fm = map_put(map_put(HashMap::new(), "__xa_b_bogus", vec!["xfn_evil2", "xclo_evil2", 1]), "__xa_b_car", vec!["xfn_evil", "xclo_evil", 1]);
    let abi_ok = (
        (nth(2, abi_vec) == true) &&
        (
            al_eq(nth(5, abi_vec), sym("variadic")) &&
            (
                (nth(3, abi_vec) == true) &&
                (
                    (nth(2, abi_cons)).is_none() &&
                    (
                        al_eq(nth(5, abi_cons), sym("fixed")) &&
                        (
                            (nth(1, abi_cons) == 2) &&
                            (
                                (nth(2, abi_fxadd)).is_none() &&
                                (
                                    (nth(3, abi_fxadd)).is_none() &&
                                    (
                                        (nth(3, abi_vsum) == true) &&
                                        (
                                            (nth(3, abi_self) == true) &&
                                            (
                                                (nth(3, abi_auw)).is_none() &&
                                                (
                                                    (nth(2, abi_unk)).is_none() &&
                                                    (
                                                        (nth(3, abi_unk) == true) &&
                                                        (
                                                            (xa_list_len(nth(4, abi_unk)) == 25) &&
                                                            (
                                                                (nth(1, abi_schk) == 3) &&
                                                                (
                                                                    (nth(2, abi_schk)).is_none() &&
                                                                    (
                                                                        (nth(3, abi_schk)).is_none() &&
                                                                        (
                                                                            (nth(1, abi_srstr) == 3) &&
                                                                            (
                                                                                (nth(2, abi_srstr)).is_none() &&
                                                                                (
                                                                                    (nth(3, abi_srstr) == true) &&
                                                                                    (
                                                                                        (nth(1, abi_srsym) == 3) &&
                                                                                        (
                                                                                            (nth(2, abi_srsym)).is_none() &&
                                                                                            (
                                                                                                (nth(3, abi_srsym) == true) &&
                                                                                                (
                                                                                                    (nth(1, abi_mgsr) == 4) &&
                                                                                                    (
                                                                                                        (nth(2, abi_mgsr)).is_none() &&
                                                                                                        (
                                                                                                            (nth(3, abi_mgsr)).is_none() &&
                                                                                                            (
                                                                                                                (nth(1, abi_sreq) == 4) &&
                                                                                                                (
                                                                                                                    (nth(2, abi_sreq)).is_none() &&
                                                                                                                    (
                                                                                                                        (nth(3, abi_sreq)).is_none() &&
                                                                                                                        (
                                                                                                                            (nth(1, abi_nump) == 1) &&
                                                                                                                            (
                                                                                                                                (nth(2, abi_nump)).is_none() &&
                                                                                                                                (
                                                                                                                                    (nth(3, abi_nump)).is_none() &&
                                                                                                                                    (
                                                                                                                                        (nth(1, abi_v2i) == 1) &&
                                                                                                                                        (
                                                                                                                                            (nth(2, abi_v2i)).is_none() &&
                                                                                                                                            (
                                                                                                                                                (nth(3, abi_v2i)).is_none() &&
                                                                                                                                                (
                                                                                                                                                    (nth(1, abi_i2v) == 1) &&
                                                                                                                                                    (
                                                                                                                                                        (nth(2, abi_i2v)).is_none() &&
                                                                                                                                                        (
                                                                                                                                                            (nth(3, abi_i2v) == true) &&
                                                                                                                                                            (
                                                                                                                                                                (nth(1, abi_fbox) == 1) &&
                                                                                                                                                                (
                                                                                                                                                                    (nth(2, abi_fbox)).is_none() &&
                                                                                                                                                                    (
                                                                                                                                                                        (nth(3, abi_fbox) == true) &&
                                                                                                                                                                        (
                                                                                                                                                                            (nth(1, abi_rst) == 0) &&
                                                                                                                                                                            (
                                                                                                                                                                                (nth(2, abi_rst)).is_none() &&
                                                                                                                                                                                (
                                                                                                                                                                                    (nth(3, abi_rst)).is_none() &&
                                                                                                                                                                                    (
                                                                                                                                                                                        (nth(1, abi_rsp) == 1) &&
                                                                                                                                                                                        (
                                                                                                                                                                                            (nth(2, abi_rsp)).is_none() &&
                                                                                                                                                                                            (
                                                                                                                                                                                                (nth(3, abi_rsp)).is_none() &&
                                                                                                                                                                                                (
                                                                                                                                                                                                    (nth(1, abi_rdl) == 1) &&
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (nth(2, abi_rdl)).is_none() &&
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (nth(3, abi_rdl)).is_none() &&
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (nth(1, abi_rmb) == 1) &&
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (nth(2, abi_rmb)).is_none() &&
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        (nth(3, abi_rmb) == true) &&
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            (nth(1, abi_par) == 1) &&
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                (nth(2, abi_par)).is_none() &&
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    (nth(3, abi_par) == true) &&
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        (nth(1, abi_fut) == 1) &&
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            (nth(2, abi_fut)).is_none() &&
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                (nth(3, abi_fut) == true) &&
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    (nth(1, abi_frc) == 1) &&
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        (nth(2, abi_frc)).is_none() &&
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            (nth(3, abi_frc) == true) &&
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                (nth(1, abi_spw) == 2) &&
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    (nth(2, abi_spw)).is_none() &&
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        (nth(3, abi_spw) == true) &&
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            (nth(1, abi_snd) == 2) &&
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                (nth(2, abi_snd)).is_none() &&
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    (nth(3, abi_snd) == true) &&
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        (nth(1, abi_rcv) == 0) &&
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            (nth(2, abi_rcv)).is_none() &&
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                (nth(3, abi_rcv) == true) &&
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    (nth(1, abi_rtm) == 1) &&
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        (nth(2, abi_rtm)).is_none() &&
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            (nth(3, abi_rtm) == true) &&
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                (nth(1, abi_mon) == 1) &&
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    (nth(2, abi_mon)).is_none() &&
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        (nth(3, abi_mon) == true) &&
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            (nth(1, abi_pmp) == 2) &&
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                (nth(2, abi_pmp)).is_none() &&
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    (nth(3, abi_pmp) == true) &&
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        (nth(1, abi_pmv) == 2) &&
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            (nth(2, abi_pmv)).is_none() &&
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                (nth(3, abi_pmv) == true) &&
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    (nth(1, abi_pfd) == 4) &&
                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                        (nth(2, abi_pfd)).is_none() &&
                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                            (nth(3, abi_pfd) == true) &&
                                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                                (nth(1, abi_hmc) == 2) &&
                                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                                    (nth(2, abi_hmc)).is_none() &&
                                                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                                                        (nth(3, abi_hmc) == true) &&
                                                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                                                            (xa_be_x64_clo_lbl("__xa_b_car", hijack_fm) == "rt_clo_car") &&
                                                                                                                                                                                                                                                                                                                                                                            (xa_be_x64_clo_lbl("__xa_b_bogus", hijack_fm)).is_none()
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
    );
    let air_src = "(air-module be_x64_test\n              (data d_str string \"hello\")\n              (data d_big bigint 123456789012345678901234567890)\n              (data d_f64 f64 3.5)\n              (data d_pair pair (1 . 2))\n              (func helper ((a val) (b val) (c val) (d val) (e val) (f val) (g val)) -> (val val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((a val) (b val) (c val) (d val) (e val) (f val) (g val))\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) a)\n                  (l.store (type val) p (i 16) g)\n                  (= (pv val) (l.tag p (i 1)))\n                  (l.store.wb (type val) pv (i 7) b)\n                  (ret pv g)))\n              (func arith_ops ((x i64) (y i64) (fx f64) (fy f64)) -> (i64)\n                (attrs (effects div trap) (caps))\n                (block entry ((x i64) (y i64) (fx f64) (fy f64))\n                  (= ((s i64) (ovf b1)) (l.add.ovf x y))\n                  (= (q i64) (l.sdiv s y))\n                  (= (r i64) (l.srem x y))\n                  (= (sh i64) (l.shl q r))\n                  (= (rt i32) (l.trunc q))\n                  (= (r32 i32) (l.trunc r))\n                  (= (rr i32) (l.rotr32 rt r32))\n                  (= (pc i64) (l.popcnt sh))\n                  (= (lz i64) (l.clz pc))\n                  (= (tz i64) (l.ctz lz))\n                  (= (has_sse2 b1) (l.cpu.has (sym sse2)))\n                  (= (fz f64) (l.fadd fx fy))\n                  (= (fm f64) (l.fma fx fy fz))\n                  (= (fs f64) (l.fsqrt fm))\n                  (= (fc b1) (l.fcmp (sym ult) fx fs))\n                  (= (f32a f32) (l.cvt.f32.f64 fx))\n                  (= (f32b f32) (l.cvt.f32.f64 fy))\n                  (= (f32m f32) (l.fma f32a f32b f32a))\n                  (= (f32s f32) (l.fsqrt f32m))\n                  (= (f32c b1) (l.fcmp (sym oeq) f32a f32s))\n                  (= (fc64 i64) (l.zext fc))\n                  (= (f32c64 i64) (l.zext f32c))\n                  (= (cboth i64) (l.or fc64 f32c64))\n                  (= (tzc i64) (l.add tz cboth))\n                  (= (rri i64) (l.zext rr))\n                  (= (tzi i64) (l.add tzc rri))\n                  (= (fi i64) (l.cvt.i64.f64 fm))\n                  (= (sel i64) (l.select ovf fi tzi))\n                  (switch sel ((i 0) (b0 sel)) ((i 1) (b1 sel)) (default (bdef sel))))\n                (block b0 ((v0 i64))\n                  (= (b0v i64) (l.add v0 (i 10)))\n                  (ret b0v))\n                (block b1 ((v1 i64))\n                  (= (b1v i64) (l.sub v1 (i 1)))\n                  (ret b1v))\n                (block bdef ((vd i64))\n                  (ret vd)))\n              (func fp10_mix ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val)) -> (val f64)\n                (attrs (effects) (caps))\n                (block entry ((a0 f64) (a1 f64) (a2 f64) (a3 f64) (a4 f64) (a5 f64) (a6 f64) (a7 f64) (a8 f64) (a9 f64) (unused val))\n                  (= (s89 f64) (l.fadd a8 a9))\n                  (= (s f64) (l.fadd a0 s89))\n                  (= (cinf val) (h.const (f inf)))\n                  (ret cinf s)))\n              (func simd_mem ((p ptr) (n i64)) -> (i64)\n                (attrs (effects read write alloc move hp sync) (caps))\n                (block entry ((p ptr) (n i64))\n                  (l.storex (type i64) p n (i 8) (i 0) (i 42))\n                  (= (lv i64) (l.loadx (type i64) p n (i 8) (i 0)))\n                  (= (c1 i32) (l.trunc (i 1)))\n                  (= (c2 i32) (l.trunc (i 2)))\n                  (= ((old32 i32) (ok b1)) (l.cas (type i32) p (i 0) c1 c2) (ord sc))\n                  (= (cnil val) (h.const nil))\n                  (= (dynp ptr) (l.alloc.fill (i 24) (i 6152) cnil))\n                  (= (dynt val) (l.tag dynp (i 1)))\n                  (= (va (vec f64 2)) (v.broadcast (type (vec f64 2)) (f 1.5)))\n                  (= (vb (vec f64 2)) (v.load (type (vec f64 2)) dynp (i 0)))\n                  (= (vc (vec f64 2)) (v.fma va vb va))\n                  (v.store (type (vec f64 2)) dynp (i 0) vc)\n                  (= (rsum f64) (v.reduce vc))\n                  (= (c7 i32) (l.trunc (i 7)))\n                  (= (vi (vec i32 4)) (v.broadcast (type (vec i32 4)) c7))\n                  (= (vj (vec i32 4)) (v.add vi vi))\n                  (= (vceq (vec i32 4)) (v.cmpeq vj vi))\n                  (= (msk i64) (v.movemask vceq))\n                  (= (ri i64) (l.cvt.i64.f64 rsum))\n                  (= (s1 i64) (l.add msk ri))\n                  (= (s2 i64) (l.add lv s1))\n                  (ret s2)))\n              (func arena_catch_mv ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps dyn))\n                (block entry ((x val) (n i64))\n                  (= cnil (h.const nil))\n                  (= ct (h.const t))\n                  (= csym (h.const (sym foo)))\n                  (= cstr (h.const \"hi\"))\n                  (= cs (h.const (data d_str)))\n                  (= cb (h.const (data d_big)))\n                  (= cf (h.const (data d_f64)))\n                  (= cp (h.const (data d_pair)))\n                  (= clo0 (h.clo.new (sym helper)))\n                  (= ((r0 val) (r1 val)) (call helper cnil ct csym cstr cs cb cf))\n                  (h.arena.enter)\n                  (= (p ptr) (l.alloc (i 24) (i 6152)))\n                  (l.store (type val) p (i 8) r0)\n                  (l.store (type val) p (i 16) r1)\n                  (= (av val) (l.tag p (i 1)))\n                  (= ((e0 val) (e1 val)) (h.arena.exit av cp))\n                  (= (vv val) (call.rt (sym rt_b_vec) e0 e1))\n                  (h.catch.enter (blk hblk))\n                  (= (cv val) (call.clo clo0 e0 vv cnil ct csym cstr cs))\n                  (h.catch.exit)\n                  (ret cv))\n                (block hblk ((hv0 val) (unused1 val) (unused2 val)) (attrs handler)\n                  (ret hv0)))\n              (func tc_catch ((c val) (a0 val) (a1 val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync noreturn) (caps dyn))\n                (block entry ((c val) (a0 val) (a1 val))\n                  (= (x0 i64) (l.tc.load (type i64) (sym extra-argc)))\n                  (l.tc.store (sym mv-roots) (i 1) a0)\n                  (l.tc.store (type i64) (sym mv-count) x0)\n                  (h.catch.enter (blk hblk))\n                  (h.catch-ret a0 a1))\n                (block hblk ((hv0 val) (hv1 val)) (attrs handler)\n                  (tailcall.clo c hv0 hv1 c c c c c)))\n              (func tail_fp_target ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (= (s f64) (l.fadd a b))\n                  (ret s)))\n              (func tail_fp_swap ((a f64) (b f64)) -> (f64)\n                (attrs (effects) (caps))\n                (block entry ((a f64) (b f64))\n                  (tailcall tail_fp_target b a)))\n              (func tail_leaf ((x i64) (y i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64) (y i64))\n                  (= (c b1) (l.lt x y))\n                  (br c tblk fblk))\n                (block tblk ()\n                  (ret x))\n                (block fblk ()\n                  (ret y)))\n              (func self_gc ((x val)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((x val))\n                  (= (me val) (call.rt (sym rt_b_self)))\n                  (l.store.wb (type val) x (i 7) me)\n                  (ret x)))\n              (func m3_features ((x val) (y i64) (fx f64) (fy f64)) -> (val)\n                (attrs (effects read write alloc move hp) (caps) (prof-fid 42))\n                (block entry ((x val) (y i64) (fx f64) (fy f64))\n                  (= (p1 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-total 48))\n                  (l.store (type val) p1 (i 8) x)\n                  (l.store (type val) p1 (i 16) x)\n                  (= (t1 val) (l.tag p1 (i 1)))\n                  (= (p2 ptr) (l.alloc (i 24) (i 6152)) (attr alloc-batch-member t))\n                  (l.store (type val) p2 (i 8) t1)\n                  (l.store (type val) p2 (i 16) t1)\n                  (= (t2 val) (l.tag p2 (i 1)))\n                  (= (clo1 val) (h.clo.new (sym tail_leaf) t1 t2))\n                  (= (w1 i64) (l.shl y (i 3)))\n                  (= (v1 val) (l.fix.word w1) (attr tag0 t))\n                  (= ((s i64) (ovf b1)) (l.add.ovf y (i 1)))\n                  (br ovf (bovf s) (bfcmp s)))\n                (block bovf ((sv i64))\n                  (= (fv val) (l.fix.word sv))\n                  (ret fv))\n                (block bfcmp ((sv2 i64))\n                  (= (fc2 b1) (l.fcmp (sym oeq) fx fy))\n                  (br fc2 (bsw x) (bdef x)))\n                (block bsw ((k val))\n                  (switch k\n                    ((i 10) (barm0 k))\n                    ((i 11) (barm1 k))\n                    ((i 12) (barm0 k))\n                    ((i 13) (barm1 k))\n                    ((i 14) (barm0 k))\n                    (default (bdef k))))\n                (block barm0 ((a0 val))\n                  (ret a0))\n                (block barm1 ((a1 val))\n                  (ret a1))\n                (block bdef ((ad val))\n                  (ret ad))))";
    let pr = xa_air_parse_str(air_src);
    let parsed_ok = head(pr);
    let mod_ir = (if al_truthy(parsed_ok) { tail(pr) } else { None });
    let fn_lbl_map = {
        let m = HashMap::new();
        let m_2 = map_put(m, "helper", vec!["xfn_helper", "xclo_helper", 7]);
        let m_3 = map_put(m_2, "arith_ops", vec!["xfn_arith_ops", "xclo_arith_ops", 4]);
        let m_4 = map_put(m_3, "fp10_mix", vec!["xfn_fp10_mix", "xclo_fp10_mix", 11]);
        let m_5 = map_put(m_4, "simd_mem", vec!["xfn_simd_mem", "xclo_simd_mem", 2]);
        let m_6 = map_put(m_5, "arena_catch_mv", vec!["xfn_arena_catch_mv", "xclo_arena_catch_mv", 2]);
        let m_7 = map_put(m_6, "tc_catch", vec!["xfn_tc_catch", "xclo_tc_catch", 3]);
        let m_8 = map_put(m_7, "tail_fp_target", vec!["xfn_tail_fp_target", "xclo_tail_fp_target", 2]);
        let m_9 = map_put(m_8, "tail_fp_swap", vec!["xfn_tail_fp_swap", "xclo_tail_fp_swap", 2]);
        let m_10 = map_put(m_9, "tail_leaf", vec!["xfn_tail_leaf", "xclo_tail_leaf", 2]);
        let m_11 = map_put(m_10, "self_gc", vec!["xfn_self_gc", "xclo_self_gc", 1]);
        let m_12 = map_put(m_11, "m3_features", vec!["xfn_m3_features", "xclo_m3_features", 4]);
        m_12
    };
    let cmod0 = xa_cmod_new();
    let res_full = if al_truthy(parsed_ok) {
        xa_be_x64_compile_mod(mod_ir, fn_lbl_map, cmod0, None)
    } else {
        xa_air_err("parse failed")
    };
    let res_fast = if al_truthy(parsed_ok) {
        xa_be_x64_compile_mod(mod_ir, fn_lbl_map, cmod0, true)
    } else {
        xa_air_err("parse failed")
    };
    let full_ok = if (!al_truthy(xa_air_err_p(res_full))) {
        xa_be_x64_check_all_fns_ir(nth(0, tail(res_full)), xa_air_mod_funcs(mod_ir))
    } else {
        None
    };
    let fast_ok = if (!al_truthy(xa_air_err_p(res_fast))) {
        xa_be_x64_check_all_fns_ir(nth(0, tail(res_fast)), xa_air_mod_funcs(mod_ir))
    } else {
        None
    };
    let m3_ir = (if al_truthy(full_ok) { head(reverse(nth(0, tail(res_full)))) } else { None });
    let arith_ir = (if al_truthy(full_ok) { nth(1, nth(0, tail(res_full))) } else { None });
    let simd_ir = (if al_truthy(full_ok) { nth(3, nth(0, tail(res_full))) } else { None });
    let leaf_ir = (if al_truthy(full_ok) { nth(8, nth(0, tail(res_full))) } else { None });
    let self_gc_ir = (if al_truthy(full_ok) { nth(9, nth(0, tail(res_full))) } else { None });
    let m3_checks = if al_truthy(full_ok) {
        if al_truthy(xa_be_x64_ir_has_op_p(arith_ir, 161)) {
            if al_truthy(xa_be_x64_ir_has_op_p(arith_ir, 162)) {
                if (!(al_truthy(xa_be_x64_ir_has_op_p(arith_ir, 105)))) {
                    if al_truthy(xa_be_x64_ir_has_op_p(simd_ir, 110)) {
                        if al_truthy(xa_be_x64_ir_has_op_p(simd_ir, 105)) {
                            if (!(al_truthy(xa_be_x64_ir_has_op_p(leaf_ir, 76)))) {
                                if (!(al_truthy(xa_be_x64_ir_has_op_p(leaf_ir, 28)))) {
                                    if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 44)) {
                                        if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 60)) {
                                            if al_truthy(xa_be_x64_ir_has_op_p(m3_ir, 68)) {
                                                if al_truthy(xa_be_x64_ir_has_lbl_ref_p(m3_ir, "xpc_42_c")) {
                                                    xa_be_x64_ir_has_lbl_ref_p(m3_ir, "xpc_42_t")
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let peep_ok = if al_truthy(full_ok) {
        {
            let p0 = xa_peephole_for_mod(head(nth(0, tail(res_full))), nth(1, tail(res_full)));
            (pairp(p0) && (head(p0) == vec![0, "xfn_helper"]))
        }
    } else {
        None
    };
    let vb_src = "(air-module vb_mod\n              (func vb_test ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (w i64) (l.val.bits x))\n                  (= (y val) (l.fix.word w) (attr tag0 t))\n                  (ret y))))";
    let vb_pr = xa_air_parse_str(vb_src);
    let vb_res = if al_truthy(head(vb_pr)) {
        xa_be_x64_compile_fn(head(xa_air_mod_funcs(tail(vb_pr))), fn_lbl_map, HashMap::new(), cmod0, None)
    } else {
        xa_air_err("vb parse failed")
    };
    let vb_ok = if (!al_truthy(xa_air_err_p(vb_res))) {
        if al_truthy(head(xa_be_x64_check_ir(nth(0, tail(vb_res)), None, 0))) {
            (!(al_truthy(xa_be_x64_ir_has_op_p(nth(0, tail(vb_res)), 31))))
        } else {
            None
        }
    } else {
        None
    };
    let cs_src = "(air-module cs_mod\n              (func cs_fn ((x val)) -> (val)\n                (attrs (effects read write alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (me val) (h.const nil))\n                  (= (p val) (call.rt (sym rt_b_cons) me x))\n                  (= (r val) (call.rt (sym rt_b_cons) p me))\n                  (ret r))))";
    let cs_pr = xa_air_parse_str(cs_src);
    let cs_fn0 = (if al_truthy(head(cs_pr)) { head(xa_air_mod_funcs(tail(cs_pr))) } else { None });
    let cs_blk0 = (if cs_fn0.is_none() { None } else { xa_air_v_blk_at(xa_air_fn_blocks(cs_fn0), 0) });
    let cs_insts = if cs_blk0.is_none() {
        None
    } else {
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(vec![vec!["me", "val"]], "l.clo.self", None, None, None, None),
                xa_air_v_inst_at(xa_air_blk_insts(cs_blk0), 1),
                xa_air_v_inst_at(xa_air_blk_insts(cs_blk0), 2)
            ]
        )
    };
    let cs_fn1 = if cs_fn0.is_none() {
        None
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(cs_fn0),
            xa_air_fn_params(cs_fn0),
            xa_air_fn_rets(cs_fn0),
            xa_air_fn_effects(cs_fn0),
            xa_air_fn_caps(cs_fn0),
            xa_air_list_to_vec(
                vec![
                    xa_air_mk_blk(
                        0,
                        "entry",
                        xa_air_blk_params(cs_blk0),
                        cs_insts,
                        xa_air_blk_term(cs_blk0),
                        xa_air_blk_attrs(cs_blk0)
                    )
                ]
            ),
            xa_air_fn_valtbl(cs_fn0),
            xa_air_fn_valord(cs_fn0),
            xa_air_fn_blkidx(cs_fn0),
            xa_air_fn_attrs(cs_fn0)
        )
    };
    let cs_res_full = if cs_fn1.is_none() {
        xa_air_err("cs parse")
    } else {
        xa_be_x64_compile_fn(cs_fn1, fn_lbl_map, HashMap::new(), cmod0, None)
    };
    let cs_res_fast = if cs_fn1.is_none() {
        xa_air_err("cs parse")
    } else {
        xa_be_x64_compile_fn(cs_fn1, fn_lbl_map, HashMap::new(), cmod0, true)
    };
    let cs_ok = if (!al_truthy(xa_air_err_p(cs_res_full))) {
        if (!al_truthy(xa_air_err_p(cs_res_fast))) {
            if al_truthy(xa_be_x64_ir_has_pushi_p(nth(0, tail(cs_res_full)))) {
                if al_truthy(xa_be_x64_ir_has_pushi_p(nth(0, tail(cs_res_fast)))) {
                    if al_truthy(xa_be_x64_ir_has_r10_copy_p(nth(0, tail(cs_res_full)))) {
                        xa_be_x64_ir_has_r10_copy_p(nth(0, tail(cs_res_fast)))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let par_cmod = make_xa_cmod(
        xa_cmod_xcmcode(cmod0),
        xa_cmod_xcmcold(cmod0),
        xa_cmod_xcmid(cmod0),
        xa_cmod_xcmfuns(cmod0),
        xa_cmod_xcmfunord(cmod0),
        xa_cmod_xcmglobs(cmod0),
        xa_cmod_xcmglobord(cmod0),
        xa_cmod_xcmtops(cmod0),
        xa_cmod_xcmlams(cmod0),
        xa_cmod_xcmsyms(cmod0),
        xa_cmod_xcmsymord(cmod0),
        xa_cmod_xcmstrs(cmod0),
        xa_cmod_xcmstrord(cmod0),
        xa_cmod_xcmbigs(cmod0),
        xa_cmod_xcmbigord(cmod0),
        xa_cmod_xcmquos(cmod0),
        xa_cmod_xcmdata(cmod0),
        xa_cmod_xcminline(cmod0),
        xa_cmod_xcmlocals(cmod0),
        xa_cmod_xcmexports(cmod0),
        xa_cmod_xcmfixparams(cmod0),
        xa_cmod_xcmprof(cmod0),
        "_p2_",
        xa_cmod_xcmpure(cmod0),
        xa_cmod_xcmo2(cmod0)
    );
    let par_lbl_ok = (head(xa_be_x64_new_data_lbl("xjtbl_", vec![None, None, par_cmod])) == "_p2_xjtbl_1");
    let neg_chk = xa_be_x64_check_ir(vec![vec![0, "xfn_bad"], vec![21]], true, 2);
    let neg_ok = head(neg_chk).is_none();
    let h2_src = "(air-module h2_mod\n              (func h2_fn ((x val)) -> (val)\n                (attrs (effects) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.const 576460752303423488))\n                  (= (w i64) (l.val.bits c))\n                  (= (s i64) (l.shl (i 1) w))\n                  (= (r i64) (l.rotr32 (i 305419896) w))\n                  (= (sm i64) (l.add s r))\n                  (= (sh i64) (l.shl sm (i 3)))\n                  (= (out val) (l.fix.word sh) (attr tag0 t))\n                  (ret out))))";
    let h2_pr = xa_air_parse_str(h2_src);
    let h2_opt = if al_truthy(head(h2_pr)) {
        xa_air_opt_l_fn(head(xa_air_mod_funcs(tail(h2_pr))))
    } else {
        None
    };
    let h2_res = if h2_opt.is_none() {
        xa_air_err("h2 parse failed")
    } else {
        xa_be_x64_compile_fn(h2_opt, fn_lbl_map, HashMap::new(), cmod0, None)
    };
    let h2_ok = if (!al_truthy(xa_air_err_p(h2_res))) {
        head(xa_be_x64_check_ir(nth(0, tail(h2_res)), None, 0))
    } else {
        None
    };
    let self_counted_ok = (if al_truthy(full_ok) { xa_be_x64_ir_has_pushi_p(self_gc_ir) } else { None });
    let priv_src = "(air-module priv_mod\n              (attrs privileged)\n              (func rt_priv_test ((x i64)) -> (val)\n                (attrs (effects read hp) noguard (entry \"rt_alias_test\"))\n                (block entry ((x i64))\n                  (= (hp i64) (l.hp.get))\n                  (= (hl i64) (l.hl.get))\n                  (= (fp i64) (l.fp.get))\n                  (= (p0 ptr) (l.i64.to.ptr hp))\n                  (= (p1 ptr) (l.ptr.add p0 (i 16)))\n                  (= (p2 ptr) (l.ptr.add p1 x))\n                  (= (a0 i64) (l.ptr.to.i64 p2))\n                  (= (sa i64) (l.sym.addr (sym rt_val_t)))\n                  (= (sum0 i64) (l.add a0 hl))\n                  (= (sum1 i64) (l.add sum0 fp))\n                  (= (sum2 i64) (l.add sum1 sa))\n                  (l.hp.set hp)\n                  (l.hl.set hl)\n                  (= (out val) (l.val.from.i64 sum2))\n                  (ret out))))";
    let priv_pr = xa_air_parse_str(priv_src);
    let priv_mod = (if al_truthy(head(priv_pr)) { tail(priv_pr) } else { None });
    let priv_nopriv_err = if priv_mod.is_none() {
        None
    } else {
        xa_air_err_p(xa_be_x64_compile_mod(priv_mod, fn_lbl_map, cmod0, None))
    };
    let priv_res_full = if priv_mod.is_none() {
        xa_air_err("priv parse")
    } else {
        xa_be_x64_compile_mod_opts(priv_mod, fn_lbl_map, cmod0, None, true)
    };
    let priv_res_fast = if priv_mod.is_none() {
        xa_air_err("priv parse")
    } else {
        xa_be_x64_compile_mod_opts(priv_mod, fn_lbl_map, cmod0, true, true)
    };
    let priv_ir_full = (if al_truthy(xa_air_err_p(priv_res_full)) { None } else { head(nth(0, tail(priv_res_full))) });
    let priv_ir_fast = (if al_truthy(xa_air_err_p(priv_res_fast)) { None } else { head(nth(0, tail(priv_res_fast))) });
    let priv_ok = if (!priv_mod.is_none()) {
        if al_truthy(priv_nopriv_err) {
            if (!al_truthy(xa_air_err_p(priv_res_full))) {
                if (!al_truthy(xa_air_err_p(priv_res_fast))) {
                    if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_full, "xfn_rt_priv_test")) {
                        if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_full, "rt_alias_test")) {
                            if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_fast, "xfn_rt_priv_test")) {
                                if al_truthy(xa_be_x64_ir_has_lbl_def_p(priv_ir_fast, "rt_alias_test")) {
                                    if (!(al_truthy(xa_be_x64_ir_has_op_p(priv_ir_full, 70)))) {
                                        if (!(al_truthy(xa_be_x64_ir_has_op_p(priv_ir_fast, 70)))) {
                                            if al_truthy(xa_be_x64_ir_has_lbl_ref_p(priv_ir_full, "rt_val_t")) {
                                                if al_truthy(xa_be_x64_ir_has_lbl_ref_p(priv_ir_fast, "rt_val_t")) {
                                                    if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_full, 11), || xa_be_x64_ir_has_op_p(priv_ir_full, 14))) {
                                                        if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_fast, 11), || xa_be_x64_ir_has_op_p(priv_ir_fast, 14))) {
                                                            if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_full, 23), || xa_be_x64_ir_has_op_p(priv_ir_full, 148))) {
                                                                if al_truthy(al_or(xa_be_x64_ir_has_op_p(priv_ir_fast, 23), || xa_be_x64_ir_has_op_p(priv_ir_fast, 148))) {
                                                                    if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_full, 12)) {
                                                                        if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_fast, 12)) {
                                                                            if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_full, 13)) {
                                                                                if al_truthy(xa_be_x64_ir_has_mov_reg_p(priv_ir_fast, 13)) {
                                                                                    if al_truthy(xa_be_x64_ir_has_src_reg_p(priv_ir_full, 5)) {
                                                                                        if al_truthy(xa_be_x64_ir_has_src_reg_p(priv_ir_fast, 5)) {
                                                                                            if al_truthy(head(xa_be_x64_check_ir_opts(priv_ir_full, None, 0, true))) {
                                                                                                head(xa_be_x64_check_ir_opts(priv_ir_fast, None, 0, true))
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let m4b_sys_ok = (
        (xa_be_x64_sys_num("fchmod") == 91) &&
        (
            (xa_be_x64_sys_num("prctl") == 157) &&
            (
                (xa_be_x64_sys_num("accept4") == 288) &&
                (
                    (xa_be_x64_sys_num("prlimit64") == 302) &&
                    (
                        (xa_be_x64_sys_num("seccomp") == 317) &&
                        ((xa_be_x64_sys_num("statx") == 332) && (xa_be_x64_sys_num("close_range") == 436))
                    )
                )
            )
        )
    );
    let m4b_src = "(air-module m4b_x64_mod (attrs privileged)\n              (func m4b_alloca_only ((n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((n i64))\n                  (= (buf0 ptr) (l.alloca (i 24)))\n                  (= (buf1 ptr) (l.alloca (i 16)))\n                  (l.store (type i64) buf0 (i 0) n)\n                  (l.store (type i64) buf1 (i 0) (i 7))\n                  (= (v0 i64) (l.load (type i64) buf0 (i 0)))\n                  (= (v1 i64) (l.load (type i64) buf1 (i 0)))\n                  (= (a0 i64) (l.ptr.to.i64 buf0))\n                  (= (a1 i64) (l.ptr.to.i64 buf1))\n                  (= (s0 i64) (l.add v0 v1))\n                  (= (s1 i64) (l.xor a0 a1))\n                  (= (out i64) (l.add s0 s1))\n                  (ret out)))\n              (func m4b_flush_only ((p i64) (n i64)) -> (i64)\n                (attrs (effects sync) (caps))\n                (block entry ((p i64) (n i64))\n                  (l.icache.flush p n)\n                  (ret n)))\n              (func m4b_sys ((p i64)) -> (i64)\n                (attrs (effects read write trap div sync) (caps io))\n                (block entry ((p i64))\n                  (= (buf ptr) (l.alloca (i 256)))\n                  (= (bi i64) (l.ptr.to.i64 buf))\n                  (= (s0 i64) (l.sys (sym prctl) (i 0) (i 0) (i 0) (i 0) (i 0)))\n                  (= (s1 i64) (l.sys (sym statx) (i -100) p (i 0) (i 0) bi))\n                  (= (s2 i64) (l.sys (sym seccomp) (i 0) (i 0) (i 0)))\n                  (= (r0 i64) (l.add s0 s1))\n                  (= (out i64) (l.add r0 s2))\n                  (ret out))))";
    let m4b_pr = xa_air_parse_str(m4b_src);
    let m4b_mod = (if al_truthy(head(m4b_pr)) { tail(m4b_pr) } else { None });
    let m4b_res = if m4b_mod.is_none() {
        xa_air_err("m4b parse")
    } else {
        xa_be_x64_compile_mod_opts(m4b_mod, fn_lbl_map, cmod0, None, true)
    };
    let m4b_irs = (if al_truthy(xa_air_err_p(m4b_res)) { None } else { nth(0, tail(m4b_res)) });
    let m4b_al_ir = (if m4b_irs.is_none() { None } else { nth(0, m4b_irs) });
    let m4b_fl_ir = (if m4b_irs.is_none() { None } else { nth(1, m4b_irs) });
    let m4b_sy_ir = (if m4b_irs.is_none() { None } else { nth(2, m4b_irs) });
    let m4b_ok = if al_truthy(m4b_sys_ok) {
        if (!m4b_mod.is_none()) {
            if (!al_truthy(xa_air_err_p(m4b_res))) {
                if al_truthy(xa_be_x64_ir_has_op_p(m4b_al_ir, 18)) {
                    if al_truthy(xa_be_x64_ir_has_op_p(m4b_al_ir, 14)) {
                        if al_truthy(head(xa_be_x64_check_ir_opts(m4b_al_ir, None, 0, true))) {
                            if (!(al_truthy(xa_be_x64_ir_has_op_p(m4b_fl_ir, 18)))) {
                                if al_truthy(head(xa_be_x64_check_ir_opts(m4b_fl_ir, None, 0, true))) {
                                    if al_truthy(xa_be_x64_ir_has_op_p(m4b_sy_ir, 53)) {
                                        head(xa_be_x64_check_ir_opts(m4b_sy_ir, None, 0, true))
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let sh_fr = vec![
        sym("x64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        HashMap::new(),
        -16,
        -24,
        -32,
        -40,
        48,
        48,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        0,
        0,
        HashMap::new(),
        0,
        0,
        HashMap::new()
    ];
    let sh_vm = map_put(map_put(HashMap::new(), "b", 1), "a", 0);
    let sh_lm = map_put(map_put(HashMap::new(), 1, "rax"), 0, "rcx");
    let sh_ir = reverse(
        nth(
            0,
            xa_be_x64_emit_shift(57, 57, "shl", "i64", cons(sym("gpr"), 0), vec![sym("var"), "a"], vec![sym("var"), "b"], sh_lm, sh_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sh_ok = if al_truthy(xa_be_x64_ir_has_exact_op_p(sh_ir, vec![1, 11, 0])) {
        if al_truthy(xa_be_x64_ir_has_exact_op_p(sh_ir, vec![1, 0, 1])) {
            xa_be_x64_ir_has_exact_op_p(sh_ir, vec![1, 1, 11])
        } else {
            None
        }
    } else {
        None
    };
    let lim_ok = if al_truthy(xa_be_x64_mv_off_ok_p(7)) {
        if (!al_truthy(xa_be_x64_mv_off_ok_p(8))) {
            if al_truthy(xa_be_x64_fp_ret_count_ok_p(8)) {
                if (!al_truthy(xa_be_x64_fp_ret_count_ok_p(9))) {
                    if al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, sym("gpr"))) {
                        if (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(1024, sym("gpr"))))) {
                            if al_truthy(xa_be_x64_extra_arg_slot_ok_p(1022, sym("simd"))) {
                                (!(al_truthy(xa_be_x64_extra_arg_slot_ok_p(1023, sym("simd")))))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let sx_vm = map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), "r12", 6), "sp", 5), "r13", 4), "bp", 3), "v", 2), "i", 1), "b", 0);
    let sx_lm = map_put(map_put(map_put(map_put(map_put(map_put(map_put(HashMap::new(), 6, "r12"), 5, "rsp"), 4, "r13"), 3, "rbp"), 2, "rdx"), 1, "rcx"), 0, "rax");
    let sx_l64 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_l32 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i32"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 4],
                vec![sym("imm-i"), 0]
            ], "i32", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_l8 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i8"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 1],
                vec![sym("imm-i"), 0]
            ], "i8", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_s64 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex(vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 0],
                vec![sym("var"), "v"]
            ], HashMap::new(), sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_s32 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex(vec![
                vec![sym("imm-type"), "i32"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 4],
                vec![sym("imm-i"), 0],
                vec![sym("var"), "v"]
            ], HashMap::new(), sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_s8 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex(vec![
                vec![sym("imm-type"), "i8"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 1],
                vec![sym("imm-i"), 0],
                vec![sym("var"), "v"]
            ], HashMap::new(), sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_rbp = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "bp"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_r13 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "r13"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_rsp = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "sp"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_r12 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "r12"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 0]
            ], "i64", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_d16 = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 16]
            ], "i64", sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_sd16 = reverse(
        nth(
            0,
            xa_be_x64_emit_storex(vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 16],
                vec![sym("var"), "v"]
            ], HashMap::new(), sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_ok = if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l64, vec![44, 2, 0, 1])) {
        if (xa_list_len(sx_l64) == 1) {
            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l32, vec![120, 2, 0, 1])) {
                if (xa_be_x64_ir_count_op(sx_l32, 34, 0) == 0) {
                    if (xa_be_x64_ir_count_op(sx_l32, 36, 0) == 0) {
                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_l8, vec![40, 2, 0, 1])) {
                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s64, vec![45, 0, 1, 2])) {
                                if (xa_list_len(sx_s64) == 1) {
                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s32, vec![43, 0, 1, 2])) {
                                        if (xa_list_len(sx_s32) == 1) {
                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_s8, vec![41, 0, 1, 2])) {
                                                if (xa_list_len(sx_s8) == 1) {
                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_rbp, vec![44, 2, 5, 1])) {
                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_r13, vec![44, 2, 13, 1])) {
                                                            if (!(al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 44)))) {
                                                                if al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 34)) {
                                                                    if (!(al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 44)))) {
                                                                        if al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 34)) {
                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_d16, vec![44, 2, 0, 1, 16])) {
                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sd16, vec![45, 0, 1, 2, 16])) {
                                                                                    if al_truthy(head(xa_be_x64_check_ir_opts(cons(vec![0, "xfn_sx"], xa_append_fast(sx_rbp, vec![vec![21]])), None, 0, true))) {
                                                                                        head(xa_be_x64_check_ir_opts(cons(vec![0, "xfn_sx"], xa_append_fast(sx_r13, vec![vec![21]])), None, 0, true))
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r3_nogc_ok = (
        (nth(3, xa_be_x64_rt_abi("rt_b_lt"))).is_none() &&
        (
            (nth(3, xa_be_x64_rt_abi("rt_b_gt"))).is_none() &&
            (
                (nth(3, xa_be_x64_rt_abi("rt_b_le"))).is_none() &&
                (
                    (nth(3, xa_be_x64_rt_abi("rt_b_ge"))).is_none() &&
                    (
                        (nth(3, xa_be_x64_rt_abi("rt_b_num_eq"))).is_none() &&
                        (
                            (nth(3, xa_be_x64_rt_abi("rt_b_nth"))).is_none() &&
                            (
                                (nth(3, xa_be_x64_rt_abi("rt_f64_both"))).is_none() &&
                                (
                                    (nth(3, xa_be_x64_rt_abi("rt_big_cmp_abs"))).is_none() &&
                                    (
                                        (nth(3, xa_be_x64_rt_abi("rt_el_core"))).is_none() &&
                                        (
                                            (nth(3, xa_be_x64_rt_abi("rt_ryu_ent_mv"))).is_none() &&
                                            (
                                                (nth(3, xa_be_x64_rt_abi("rt_b_int")) == true) &&
                                                (
                                                    (nth(3, xa_be_x64_rt_abi("rt_b_f64_to_int")) == true) &&
                                                    (
                                                        (nth(3, xa_be_x64_rt_abi("rt_b_string_to_number")) == true) &&
                                                        (
                                                            (nth(3, xa_be_x64_rt_abi("rt_b_string_ref")) == true) &&
                                                            (nth(3, xa_be_x64_rt_abi("rt_b_elt")) == true)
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
    );
    let r3_src = "(air-module r3_mod\n              (func r3_clz_leaf ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (z i64) (l.clz x))\n                  (ret z)))\n              (func r3_sel_leaf ((c b1) (a i64) (b i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((c b1) (a i64) (b i64))\n                  (= (s i64) (l.select c a b))\n                  (ret s)))\n              (func r3_load_leaf ((p ptr)) -> (i64)\n                (attrs (effects read) (caps))\n                (block entry ((p ptr))\n                  (= (v i64) (l.load (type i64) p (i 8)))\n                  (= (w i64) (l.shl v (i 2)))\n                  (ret w)))\n              (func r3_bswap_fallback ((x i64)) -> (i64)\n                (attrs (effects) (caps))\n                (block entry ((x i64))\n                  (= (y i64) (l.bswap x))\n                  (ret y)))\n              (func r3_mem_ops ((d ptr) (s ptr) (n i64)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr) (n i64))\n                  (l.memset d (i 65) n)\n                  (l.memcpy d s n)\n                  (ret n))))";
    let r3_pr = xa_air_parse_str(r3_src);
    let r3_mod = (if al_truthy(head(r3_pr)) { tail(r3_pr) } else { None });
    let r3_fn_map = {
        let m = HashMap::new();
        let m_2 = map_put(m, "r3_clz_leaf", vec!["xfn_r3_clz", "xclo_r3_clz", 1]);
        let m_3 = map_put(m_2, "r3_sel_leaf", vec!["xfn_r3_sel", "xclo_r3_sel", 3]);
        let m_4 = map_put(m_3, "r3_load_leaf", vec!["xfn_r3_load", "xclo_r3_load", 1]);
        let m_5 = map_put(m_4, "r3_bswap_fallback", vec!["xfn_r3_bswap", "xclo_r3_bswap", 1]);
        let m_6 = map_put(m_5, "r3_mem_ops", vec!["xfn_r3_mem", "xclo_r3_mem", 3]);
        m_6
    };
    let r3_res = if r3_mod.is_none() {
        xa_air_err("r3 parse")
    } else {
        xa_be_x64_compile_mod(r3_mod, r3_fn_map, cmod0, None)
    };
    let r3_irs = (if al_truthy(xa_air_err_p(r3_res)) { None } else { nth(0, tail(r3_res)) });
    let r3_clz_ir = (if r3_irs.is_none() { None } else { nth(0, r3_irs) });
    let r3_sel_ir = (if r3_irs.is_none() { None } else { nth(1, r3_irs) });
    let r3_load_ir = (if r3_irs.is_none() { None } else { nth(2, r3_irs) });
    let r3_bsw_ir = (if r3_irs.is_none() { None } else { nth(3, r3_irs) });
    let r3_mem_ir = (if r3_irs.is_none() { None } else { nth(4, r3_irs) });
    let sel_vm = map_put(map_put(map_put(HashMap::new(), "f", 2), "t", 1), "c", 0);
    let sel_lm_c = map_put(map_put(map_put(HashMap::new(), 2, "rdx"), 1, "rcx"), 0, "rax");
    let sel_c_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 0), vec![sym("var"), "c"], vec![sym("var"), "t"], vec![sym("imm-i"), 9], sel_lm_c, sel_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sel_t_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 1), vec![sym("var"), "c"], vec![sym("var"), "t"], vec![sym("imm-i"), 9], sel_lm_c, sel_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sel_f_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 2), vec![sym("var"), "c"], vec![sym("imm-i"), 4], vec![sym("var"), "f"], sel_lm_c, sel_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sel_str_c = reverse(
        nth(
            0,
            xa_be_x64_emit_select(cons(sym("gpr"), 0), vec![sym("var"), "c"], vec![sym("imm-str"), "hi"], vec![sym("imm-nil")], sel_lm_c, sel_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let clz_alias = reverse(
        nth(
            0,
            xa_be_x64_emit_clz_clean(cons(sym("gpr"), 0), vec![sym("var"), "c"], sel_lm_c, sel_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let r3_ok = if al_truthy(r3_nogc_ok) {
        if (!r3_mod.is_none()) {
            if (!al_truthy(xa_air_err_p(r3_res))) {
                if al_truthy(xa_be_x64_check_all_fns_ir(r3_irs, xa_air_mod_funcs(r3_mod))) {
                    if al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 139)) {
                        if al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 33)) {
                            if (!(al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 18)))) {
                                if al_truthy(xa_be_x64_ir_has_exact_op_p(clz_alias, vec![1, 11, 0])) {
                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(clz_alias, vec![139, 0, 11])) {
                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, vec![4, 0, 72340172838076673])) {
                                            if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 37)) {
                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, vec![3, 7, 0, 0])) {
                                                    if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 39)) {
                                                        if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 55)) {
                                                            if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 54)) {
                                                                if al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 76)) {
                                                                    if (xa_be_x64_ir_count_op(r3_sel_ir, 5, 0) == 1) {
                                                                        if (!(al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 7)))) {
                                                                            if (!(al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 18)))) {
                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_c_alias, vec![28, 0, 0])) {
                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_c_alias, vec![76, "ne", 0, 1])) {
                                                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_t_alias, vec![76, "e", 1, 11])) {
                                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sel_f_alias, vec![76, "ne", 2, 11])) {
                                                                                                if al_truthy(xa_be_x64_ir_has_op_p(sel_str_c, 5)) {
                                                                                                    if (!(al_truthy(xa_be_x64_ir_has_op_p(r3_load_ir, 18)))) {
                                                                                                        xa_be_x64_ir_has_op_p(r3_bsw_ir, 18)
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let r4e_src = "(air-module r4e_mod\n              (func r4e_mcp_imm ((d ptr) (s ptr)) -> (i64)\n                (attrs (effects read write) (caps))\n                (block entry ((d ptr) (s ptr))\n                  (l.memcpy d s (i 15))\n                  (ret (i 15))))\n              (func r4e_call_clo_fast ((c val) (a val)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) (caps dyn))\n                (block entry ((c val) (a val))\n                  (= (r val) (call.clo c c a))\n                  (ret r))))";
    let r4e_pr = xa_air_parse_str(r4e_src);
    let r4e_mod = (if al_truthy(head(r4e_pr)) { tail(r4e_pr) } else { None });
    let r4e_res = if r4e_mod.is_none() {
        xa_air_err("r4e parse")
    } else {
        xa_be_x64_compile_mod(r4e_mod, HashMap::new(), cmod0, None)
    };
    let r4e_irs = (if al_truthy(xa_air_err_p(r4e_res)) { None } else { nth(0, tail(r4e_res)) });
    let r4e_mcp_ir = (if r4e_irs.is_none() { None } else { nth(0, r4e_irs) });
    let r4e_clo_ir = (if r4e_irs.is_none() { None } else { nth(1, r4e_irs) });
    let r4e_ok = if (!r4e_mod.is_none()) {
        if (!al_truthy(xa_air_err_p(r4e_res))) {
            if al_truthy(xa_be_x64_check_all_fns_ir(r4e_irs, xa_air_mod_funcs(r4e_mod))) {
                if (!(al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 55)))) {
                    if (!(al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 54)))) {
                        if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 2)) {
                            if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 3)) {
                                if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 135)) {
                                    if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 136)) {
                                        if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 38)) {
                                            if al_truthy(xa_be_x64_ir_has_op_p(r4e_mcp_ir, 39)) {
                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(r3_mem_ir, vec![10, 1, 64])) {
                                                    if al_truthy(xa_be_x64_ir_has_op_p(r3_mem_ir, 38)) {
                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(r4e_clo_ir, vec![59, 11])) {
                                                            xa_be_x64_ir_has_exact_op_p(r4e_clo_ir, vec![9, "rt_call_clo"])
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let abi_f64str = xa_be_x64_rt_abi("rt_f64_to_str_raw");
    let r5_src = "(air-module r5_mod\n              (func r5_ops ((p ptr) (x i64) (y i64)) -> (i64)\n                (attrs (effects read write div) (caps))\n                (block entry ((p ptr) (x i64) (y i64))\n                  (l.store (type i64) p (i 8) (i 0))\n                  (= (w16 i16) (l.load (type i16) p (i 16)))\n                  (l.store (type i16) p (i 16) w16)\n                  (= (w32 i32) (l.trunc x))\n                  (= (w32e i64) (l.sext w32))\n                  (= (m5 i64) (l.mul x (i 5)))\n                  (= (a3 i64) (l.add y w32e))\n                  (= (negp b1) (l.lt x (i 0)))\n                  (= (neg64 i64) (l.zext negp))\n                  (= (s0 i64) (l.add m5 a3))\n                  (= (s1 i64) (l.add s0 neg64))\n                  (jump (loop_hdr s1)))\n                (block loop_hdr ((k i64)) (attrs loop-header)\n                  (= (k1 i64) (l.sub k (i 1)))\n                  (= (done b1) (l.eq k1 (i 0)))\n                  (br done (exit_b k1) (loop_hdr k1)))\n                (block exit_b ((res i64))\n                  (ret res)))\n              (func r5_f64_str ((f f64)) -> (val)\n                (attrs (effects read write alloc move hp trap div) (caps))\n                (block entry ((f f64))\n                  (= (s val) (call.rt (sym rt_f64_to_str_raw) f))\n                  (ret s)))\n              (func r5_cret ((a0 val) (a1 val)) -> (val)\n                (attrs (effects read write move hp trap noreturn) (caps))\n                (block entry ((a0 val) (a1 val))\n                  (h.catch-ret a0 a1))))";
    let r5_pr = xa_air_parse_str(r5_src);
    let r5_mod = (if al_truthy(head(r5_pr)) { tail(r5_pr) } else { None });
    let r5_res = if r5_mod.is_none() {
        xa_air_err("r5 parse")
    } else {
        xa_be_x64_compile_mod(r5_mod, HashMap::new(), cmod0, None)
    };
    let r5_irs = (if al_truthy(xa_air_err_p(r5_res)) { None } else { nth(0, tail(r5_res)) });
    let r5_ops_ir = (if r5_irs.is_none() { None } else { nth(0, r5_irs) });
    let r5_f64_ir = (if r5_irs.is_none() { None } else { nth(1, r5_irs) });
    let r5_cr_ir = (if r5_irs.is_none() { None } else { nth(2, r5_irs) });
    let tc_auw_idx = xa_be_x64_ir_index_exact(r5_cr_ir, vec![9, "rt_arena_unwind_to"], 0);
    let tc_mvc_idx = xa_be_x64_ir_index_exact(r5_cr_ir, vec![71, 216, 11], 0);
    let tc_mvm_idx = xa_be_x64_ir_index_exact(r5_cr_ir, vec![71, 224, 10], 0);
    let wb_only_pr = xa_air_parse_str("(air-module wb_only_x64\n                (func wb ((p val) (v val)) -> (val)\n                  (attrs (effects write) (caps))\n                  (block entry ((p val) (v val))\n                    (l.store.wb (type val) p (i 7) v)\n                    (ret p))))");
    let wb_only_refs = if al_truthy(head(wb_only_pr)) {
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(tail(wb_only_pr)), None)
    } else {
        None
    };
    let r5_cmp0 = reverse(
        nth(
            0,
            xa_be_x64_emit_cmp_b1("l", cons(sym("gpr"), 0), vec![sym("var"), "b"], vec![sym("imm-i"), 0], sx_lm, sx_vm, sh_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let r5_ok = if (nth(1, abi_f64str) == 1) {
        if (nth(2, abi_f64str)).is_none() {
            if (nth(3, abi_f64str) == true) {
                if (!r5_mod.is_none()) {
                    if (!al_truthy(xa_air_err_p(r5_res))) {
                        if al_truthy(xa_be_x64_check_all_fns_ir(r5_irs, xa_air_mod_funcs(r5_mod))) {
                            if (tc_auw_idx >= 0) {
                                if (tc_auw_idx < tc_mvc_idx) {
                                    if (tc_auw_idx < tc_mvm_idx) {
                                        if al_truthy(xa_air_rt_in_list_p("rt_rem_slot", wb_only_refs)) {
                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, vec![28, 0, 0])) {
                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, vec![140, "s", 0])) {
                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_cmp0, vec![141, 0])) {
                                                        if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 140)) {
                                                            if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 141)) {
                                                                if (!(al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 31)))) {
                                                                    if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 142)) {
                                                                        if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 143)) {
                                                                            if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 144)) {
                                                                                if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 145)) {
                                                                                    if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 148)) {
                                                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_ops_ir, vec![150, 224, 0])) {
                                                                                            if al_truthy(xa_be_x64_ir_has_op_p(r5_ops_ir, 51)) {
                                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(r5_f64_ir, vec![9, "rt_f64_to_str_raw"])) {
                                                                                                    if (!(al_truthy(xa_be_x64_ir_has_op_p(r5_f64_ir, 80)))) {
                                                                                                        xa_be_x64_ir_has_exact_op_p(r5_f64_ir, vec![150, 224, 0])
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let bj_pr = xa_air_parse_str("(air-module bj_mod (attrs privileged)\n                     (func bj_bug ((a i64) (b i64)) -> (i64)\n                       (attrs (effects div) (caps))\n                       (block entry ((a i64) (b i64))\n                         (= (c b1) (l.lt a b))\n                         (jump (j c)))\n                       (block j ((p b1))\n                         (br p (exit c) (retry)))\n                       (block retry ()\n                         (= (t1 b1) (l.eq a a))\n                         (jump (j t1)))\n                       (block exit ((res b1))\n                         (= (z i64) (l.zext res))\n                         (ret z))))");
    let bj_mod = if al_truthy(head(bj_pr)) {
        tail(bj_pr)
    } else {
        panic!("{}", concat("bj parse: ", tail(bj_pr)))
    };
    let bj_fmap = map_put(HashMap::new(), "bj_bug", vec!["xfn_bj_bug", "xclo_bj_bug", 2]);
    let bj_res = xa_be_x64_compile_mod_opts(bj_mod, bj_fmap, cmod0, None, true);
    let bj_ir = (if al_truthy(xa_air_err_p(bj_res)) { None } else { nth(0, nth(0, tail(bj_res))) });
    let bi_and_ok = (xa_be_x64_and_test_info(xa_air_mk_inst(
        vec![vec!["t", "i64"]],
        "l.and",
        vec![vec![sym("var"), "x"], vec![sym("imm-i"), 7]],
        None,
        None,
        None
    ), xa_air_mk_inst(
        vec![vec!["c", "b1"]],
        "l.eq",
        vec![vec![sym("var"), "t"], vec![sym("imm-i"), -9223372036854775808]],
        None,
        None,
        None
    ), map_put(HashMap::new(), "t", 1), HashMap::new(), HashMap::new(), None)).is_none();
    let bi_bj_ok = (xa_be_x64_bool_join_info(vec![
        sym("air-blk"),
        1,
        "j",
        vec![vec!["p", "i64", None]],
        xa_air_list_to_vec(
            vec![
                xa_air_mk_inst(
                    vec![vec!["q", "b1"]],
                    "l.eq",
                    vec![vec![sym("var"), "p"], vec![sym("imm-i"), -9223372036854775808]],
                    None,
                    None,
                    None
                )
            ]
        ),
        xa_air_mk_term(
            sym("br"),
            vec![vec![sym("var"), "q"], vec![sym("blk-ref"), "t", None], vec![sym("blk-ref"), "f", None]],
            None,
            None
        ),
        None
    ], 1, map_put(map_put(HashMap::new(), "q", 1), "p", 1))).is_none();
    let fl_peep = xa_be_x64_peep_run(vec![
        vec![23, 0, 1],
        vec![28, 0, 0],
        vec![5, "e", 10],
        vec![10, 3, 0],
        vec![0, 10],
        vec![76, "o", 2, 1]
    ], cons(map_put(HashMap::new(), 10, true), HashMap::new()), -1000000000, true, None, None, None, None, None);
    let live_flags = vec![
        vec![22, 2, 3],
        vec![4, 8, 0],
        vec![7, 10],
        vec![0, 9],
        vec![21],
        vec![0, 10],
        vec![76, "b", 8, 9]
    ];
    let zero_live = xa_be_x64_peep_run(live_flags, xa_be_x64_peep_label_info(live_flags, HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None);
    let jump_dead = vec![vec![4, 8, 0], vec![7, 10], vec![0, 9], vec![21], vec![0, 10], vec![22, 2, 3], vec![21]];
    let zero_jump = xa_be_x64_peep_run(jump_dead, xa_be_x64_peep_label_info(jump_dead, HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None);
    let zero_dead = xa_be_x64_peep_run(vec![vec![4, 8, 0], vec![1, 3, 2], vec![28, 8, 8], vec![21]], cons(HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None);
    let removed_sink = vec![
        vec![10, 7, 0],
        vec![4, 11, 0],
        vec![1, 8, 9],
        vec![1, 10, 12],
        vec![32, 6, 0],
        vec![5, "e", 9],
        vec![4, 0, 7],
        vec![0, 9],
        vec![21]
    ];
    let zero_through_o2 = xa_peephole_o2(xa_be_x64_peep_run(removed_sink, xa_be_x64_peep_label_info(removed_sink, HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None));
    let test_after_nop = vec![vec![32, 6, 0], vec![28, 6, 6], vec![5, "e", 9], vec![4, 0, 1], vec![0, 9], vec![21]];
    let test_through_o2 = xa_peephole_o2(xa_be_x64_peep_run(test_after_nop, cons(HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None));
    let test_o2_tail = vec![vec![5, "e", 9], vec![4, 0, 1], vec![0, 9], vec![21]];
    let lea_copy = xa_be_x64_peep_run(vec![vec![14, 11, 2, 8], vec![1, 2, 11], vec![14, 11, 2, 8], vec![21]], cons(HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None);
    let lea_live = vec![vec![14, 11, 2, 8], vec![1, 2, 11], vec![14, 11, 11, 8], vec![21]];
    let p_inv = xa_be_x64_peep_run(vec![
        vec![5, "e", 10],
        vec![7, 20],
        vec![51],
        vec![0, 9],
        vec![0, 10],
        vec![7, 11],
        vec![0, 11],
        vec![0, 20]
    ], cons(map_put(map_put(map_put(HashMap::new(), 20, true), 11, true), 10, true), HashMap::new()), -1000000000, true, None, None, None, None, None);
    let p_dmv = xa_be_x64_peep_run(vec![
        vec![1, 3, 11],
        vec![1, 3, 10],
        vec![4, 1, 0],
        vec![51],
        vec![0, 10],
        vec![14, 2, 3, 8],
        vec![22, 2, 1]
    ], cons(map_put(HashMap::new(), 10, true), HashMap::new()), -1000000000, true, None, None, None, None, None);
    let p_add = xa_be_x64_peep_run(vec![vec![11, 0, 16], vec![11, 0, 7], vec![1, 1, 3], vec![12, 1, 5], vec![2, 1, 1, 16], vec![21]], cons(HashMap::new(), HashMap::new()), -1000000000, true, None, None, None, None, None);
    let sx_sp_vm = map_put(map_put(map_put(HashMap::new(), "v", 2), "i", 1), "b", 0);
    let sx_sp_lm = map_put(map_put(map_put(HashMap::new(), 2, "rdx"), 1, vec![sym("raw-slot"), 0]), 0, "rax");
    let sx_sp_fr = vec![
        sym("x64-frame"),
        None,
        None,
        0,
        0,
        0,
        0,
        None,
        None,
        map_put(HashMap::new(), 0, -16),
        -32,
        -48,
        -64,
        -80,
        96,
        96,
        HashMap::new(),
        None,
        HashMap::new(),
        None,
        0,
        0,
        HashMap::new(),
        0,
        0,
        HashMap::new()
    ];
    let sx_sp_st = reverse(
        nth(
            0,
            xa_be_x64_emit_storex(vec![
                vec![sym("imm-type"), "i32"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 4],
                vec![sym("imm-i"), 16],
                vec![sym("var"), "v"]
            ], HashMap::new(), sx_sp_lm, sx_sp_vm, sx_sp_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let sx_sp_ld = reverse(
        nth(
            0,
            xa_be_x64_emit_loadx(cons(sym("gpr"), 2), vec![
                vec![sym("imm-type"), "i64"],
                vec![sym("var"), "b"],
                vec![sym("var"), "i"],
                vec![sym("imm-i"), 8],
                vec![sym("imm-i"), 16]
            ], "i64", sx_sp_lm, sx_sp_vm, sx_sp_fr, HashMap::new(), vec![None, None, cmod0])
        )
    );
    let adv_ok = if (!al_truthy(xa_air_err_p(bj_res))) {
        if al_truthy(xa_be_x64_ir_has_op_p(bj_ir, 140)) {
            if al_truthy(bi_and_ok) {
                if al_truthy(bi_bj_ok) {
                    if (zero_live == live_flags) {
                        if (zero_jump == cons(vec![163, 8, 8], tail(jump_dead))) {
                            if (zero_dead == vec![vec![163, 8, 8], vec![1, 3, 2], vec![28, 8, 8], vec![21]]) {
                                if al_truthy(xa_be_x64_ir_has_exact_op_p(zero_through_o2, vec![32, 6, 0])) {
                                    if al_truthy(al_or(
                                            xa_be_x64_ir_has_exact_op_p(zero_through_o2, vec![4, 11, 0]),
                                            || xa_be_x64_ir_has_exact_op_p(zero_through_o2, vec![163, 11, 11])
                                        )) {
                                        if ((test_through_o2 == cons(vec![32, 6, 0], test_o2_tail)) ||
                                                (test_through_o2 == cons(vec![28, 6, 6], test_o2_tail)) ||
                                                (test_through_o2 == cons(vec![32, 6, 0], cons(vec![28, 6, 6], test_o2_tail)))) {
                                            if (lea_copy == vec![vec![14, 2, 2, 8], vec![14, 11, 2, 8], vec![21]]) {
                                                if (lea_live == xa_be_x64_peep_run(lea_live, cons(HashMap::new(), HashMap::new()), -1000000000, None, None, None, None, None, None)) {
                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(fl_peep, vec![28, 0, 0])) {
                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(p_inv, vec![5, "ne", 20])) {
                                                            if (!(al_truthy(xa_be_x64_ir_has_op_p(p_inv, 7)))) {
                                                                if (!(al_truthy(xa_be_x64_ir_has_exact_op_p(p_dmv, vec![1, 3, 11])))) {
                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(p_dmv, vec![163, 1, 1])) {
                                                                        if al_truthy(xa_be_x64_ir_has_exact_op_p(p_add, vec![11, 0, 23])) {
                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(p_add, vec![2, 1, 3, 11])) {
                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_st, vec![2, 11, 5, -16])) {
                                                                                    if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_st, vec![43, 0, 11, 2, 16])) {
                                                                                        if (xa_list_len(sx_sp_st) == 2) {
                                                                                            if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_ld, vec![2, 11, 5, -16])) {
                                                                                                if al_truthy(xa_be_x64_ir_has_exact_op_p(sx_sp_ld, vec![44, 2, 0, 11, 16])) {
                                                                                                    (xa_list_len(sx_sp_ld) == 2)
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let raw_ok = (if al_truthy(xa_be_x64_raw_str_align_ok_p(24)) { xa_be_x64_bclo_align_ok_p() } else { None });
    let jit_res = xa_be_x64_jit_selftest(cmod0);
    let jit_ok = al_eq(jit_res, true);
    let simd_st = xa_be_x64_simd_selftest();
    let simd_ok = al_eq(simd_st, true);
    let all_ok = if al_truthy(abi_ok) {
        if al_truthy(parsed_ok) {
            if al_truthy(full_ok) {
                if al_truthy(fast_ok) {
                    if al_truthy(m3_checks) {
                        if al_truthy(peep_ok) {
                            if al_truthy(vb_ok) {
                                if al_truthy(cs_ok) {
                                    if al_truthy(par_lbl_ok) {
                                        if al_truthy(neg_ok) {
                                            if al_truthy(h2_ok) {
                                                if al_truthy(self_counted_ok) {
                                                    if al_truthy(priv_ok) {
                                                        if al_truthy(m4b_ok) {
                                                            if al_truthy(sh_ok) {
                                                                if al_truthy(lim_ok) {
                                                                    if al_truthy(sx_ok) {
                                                                        if al_truthy(r3_ok) {
                                                                            if al_truthy(r4e_ok) {
                                                                                if al_truthy(r5_ok) {
                                                                                    if al_truthy(adv_ok) {
                                                                                        (if al_truthy(raw_ok) { (if al_truthy(jit_ok) { simd_ok } else { None }) } else { None })
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    if al_truthy(all_ok) {
        xa_air_ok(
            vec![
                sym("abi"),
                abi_ok,
                sym("full"),
                full_ok,
                sym("fast"),
                fast_ok,
                sym("m3"),
                m3_checks,
                sym("peephole"),
                peep_ok,
                sym("val-bits"),
                vb_ok,
                sym("clo-self"),
                cs_ok,
                sym("par-lbl"),
                par_lbl_ok,
                sym("neg-caught"),
                neg_ok,
                sym("h2-big-shift"),
                h2_ok,
                sym("priv"),
                priv_ok,
                sym("m4b"),
                m4b_ok,
                sym("shift-clobber"),
                sh_ok,
                sym("limits"),
                lim_ok,
                sym("sib-loadx-storex"),
                sx_ok,
                sym("r3"),
                r3_ok,
                sym("r4e"),
                r4e_ok,
                sym("r5"),
                r5_ok,
                sym("raw-data"),
                raw_ok,
                sym("jit"),
                jit_ok,
                sym("simd"),
                simd_ok,
                sym("n-funcs"),
                (if al_truthy(full_ok) { xa_list_len(nth(0, tail(res_full))) } else { 0 })
            ]
        )
    } else {
        xa_air_err(
            vec![
                sym("abi"),
                abi_ok,
                sym("parsed"),
                (if al_truthy(parsed_ok) { true } else { tail(pr) }),
                sym("full"),
                (if al_truthy(xa_air_err_p(res_full)) { tail(res_full) } else { full_ok }),
                sym("fast"),
                (if al_truthy(xa_air_err_p(res_fast)) { tail(res_fast) } else { fast_ok }),
                sym("m3"),
                m3_checks,
                sym("peephole"),
                peep_ok,
                sym("val-bits"),
                (if al_truthy(xa_air_err_p(vb_res)) { tail(vb_res) } else { vb_ok }),
                sym("clo-self"),
                (if al_truthy(xa_air_err_p(cs_res_full)) { tail(cs_res_full) } else { cs_ok }),
                sym("par-lbl"),
                par_lbl_ok,
                sym("neg-caught"),
                neg_ok,
                sym("h2-big-shift"),
                (if al_truthy(xa_air_err_p(h2_res)) { tail(h2_res) } else { h2_ok }),
                sym("priv"),
                (if al_truthy(xa_air_err_p(priv_res_full)) { tail(priv_res_full) } else { priv_ok }),
                sym("m4b"),
                (if al_truthy(xa_air_err_p(m4b_res)) { tail(m4b_res) } else { (if al_truthy(m4b_ok) { true } else { vec![
                    sym("sys"),
                    m4b_sys_ok,
                    sym("al18"),
                    xa_be_x64_ir_has_op_p(m4b_al_ir, 18),
                    sym("al14"),
                    xa_be_x64_ir_has_op_p(m4b_al_ir, 14),
                    sym("alchk"),
                    xa_be_x64_check_ir_opts(m4b_al_ir, None, 0, true),
                    sym("fl18"),
                    xa_be_x64_ir_has_op_p(m4b_fl_ir, 18),
                    sym("flchk"),
                    xa_be_x64_check_ir_opts(m4b_fl_ir, None, 0, true),
                    sym("sy53"),
                    xa_be_x64_ir_has_op_p(m4b_sy_ir, 53),
                    sym("sychk"),
                    xa_be_x64_check_ir_opts(m4b_sy_ir, None, 0, true)
                ] }) }),
                sym("shift-clobber"),
                sh_ok,
                sym("limits"),
                lim_ok,
                sym("sib-loadx-storex"),
                vec![
                    sym("l64"),
                    xa_be_x64_ir_has_exact_op_p(sx_l64, vec![44, 2, 0, 1]),
                    sym("l64len"),
                    xa_list_len(sx_l64),
                    sym("l32"),
                    xa_be_x64_ir_has_exact_op_p(sx_l32, vec![120, 2, 0, 1]),
                    sym("l32sh"),
                    xa_be_x64_ir_count_op(sx_l32, 34, 0),
                    sym("l32sa"),
                    xa_be_x64_ir_count_op(sx_l32, 36, 0),
                    sym("l8"),
                    xa_be_x64_ir_has_exact_op_p(sx_l8, vec![40, 2, 0, 1]),
                    sym("s64"),
                    xa_be_x64_ir_has_exact_op_p(sx_s64, vec![45, 0, 1, 2]),
                    sym("s32"),
                    xa_be_x64_ir_has_exact_op_p(sx_s32, vec![43, 0, 1, 2]),
                    sym("s8"),
                    xa_be_x64_ir_has_exact_op_p(sx_s8, vec![41, 0, 1, 2]),
                    sym("rbp"),
                    xa_be_x64_ir_has_exact_op_p(sx_rbp, vec![44, 2, 5, 1]),
                    sym("r13"),
                    xa_be_x64_ir_has_exact_op_p(sx_r13, vec![44, 2, 13, 1]),
                    sym("rsp"),
                    vec![(!(al_truthy(xa_be_x64_ir_has_op_p(sx_rsp, 44)))), xa_be_x64_ir_has_op_p(sx_rsp, 34)],
                    sym("r12"),
                    vec![(!(al_truthy(xa_be_x64_ir_has_op_p(sx_r12, 44)))), xa_be_x64_ir_has_op_p(sx_r12, 34)],
                    sym("d16"),
                    xa_be_x64_ir_has_exact_op_p(sx_d16, vec![44, 2, 0, 1, 16]),
                    sym("sd16"),
                    xa_be_x64_ir_has_exact_op_p(sx_sd16, vec![45, 0, 1, 2, 16]),
                    sym("chk1"),
                    xa_be_x64_check_ir_opts(cons(vec![0, "xfn_sx"], xa_append_fast(sx_rbp, vec![vec![21]])), None, 0, true),
                    sym("chk2"),
                    xa_be_x64_check_ir_opts(cons(vec![0, "xfn_sx"], xa_append_fast(sx_r13, vec![vec![21]])), None, 0, true)
                ],
                sym("r3"),
                (if al_truthy(xa_air_err_p(r3_res)) { tail(r3_res) } else { (if al_truthy(r3_ok) { true } else { vec![
                    sym("nogc"),
                    r3_nogc_ok,
                    sym("chk"),
                    xa_be_x64_check_all_fns_ir(r3_irs, xa_air_mod_funcs(r3_mod)),
                    sym("clz"),
                    vec![xa_be_x64_ir_has_op_p(r3_clz_ir, 139), (!(al_truthy(xa_be_x64_ir_has_op_p(r3_clz_ir, 18))))],
                    sym("mem"),
                    vec![
                        xa_be_x64_ir_has_exact_op_p(r3_mem_ir, vec![4, 0, 72340172838076673]),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 37),
                        xa_be_x64_ir_has_exact_op_p(r3_mem_ir, vec![3, 7, 0, 0]),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 39),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 55),
                        xa_be_x64_ir_has_op_p(r3_mem_ir, 54)
                    ],
                    sym("sel"),
                    vec![
                        xa_be_x64_ir_has_op_p(r3_sel_ir, 76),
                        xa_be_x64_ir_count_op(r3_sel_ir, 5, 0),
                        (!(al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 7)))),
                        (!(al_truthy(xa_be_x64_ir_has_op_p(r3_sel_ir, 18)))),
                        xa_be_x64_ir_has_exact_op_p(sel_c_alias, vec![28, 0, 0]),
                        xa_be_x64_ir_has_exact_op_p(sel_c_alias, vec![76, "ne", 0, 1]),
                        xa_be_x64_ir_has_exact_op_p(sel_t_alias, vec![76, "e", 1, 11]),
                        xa_be_x64_ir_has_exact_op_p(sel_f_alias, vec![76, "ne", 2, 11]),
                        xa_be_x64_ir_has_op_p(sel_str_c, 5)
                    ],
                    sym("frameless"),
                    vec![(!(al_truthy(xa_be_x64_ir_has_op_p(r3_load_ir, 18)))), xa_be_x64_ir_has_op_p(r3_bsw_ir, 18)]
                ] }) }),
                sym("r4e"),
                (if al_truthy(xa_air_err_p(r4e_res)) { tail(r4e_res) } else { r4e_ok }),
                sym("r5"),
                (if al_truthy(xa_air_err_p(r5_res)) { tail(r5_res) } else { r5_ok }),
                sym("raw-data"),
                raw_ok,
                sym("jit"),
                jit_res,
                sym("simd"),
                simd_st
            ]
        )
    }
}

