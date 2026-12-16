// [Alien pure view (rust) | 125 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Identifies runtime builtins using the variadic ABI (arity = -1) in the function-label table.
pub fn xa_air_rt_variadic_rt_p(nm: Val) -> Val {
    (
        (nm == "rt_b_vec") ||
        (
            (nm == "rt_b_list") ||
            (
                (nm == "rt_b_append") ||
                (
                    (nm == "rt_b_string_append") ||
                    (
                        (nm == "rt_b_print") ||
                        (
                            (nm == "rt_b_print_err") ||
                            (
                                (nm == "rt_b_error") ||
                                (
                                    (nm == "rt_b_add") ||
                                    (
                                        (nm == "rt_b_sub") ||
                                        (
                                            (nm == "rt_b_mul") ||
                                            (
                                                (nm == "rt_b_funcall") ||
                                                (
                                                    (nm == "rt_b_apply") ||
                                                    (
                                                        (nm == "rt_b_fx_sub_v") ||
                                                        (
                                                            (nm == "rt_b_map_new") ||
                                                            (
                                                                (nm == "rt_b_xa_jit_sandbox") ||
                                                                ((nm == "rt_b_xa_jit_sandbox_stats") || (nm == "rt_b_xa_jit_sandbox_isolated"))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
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

/// Registers any extra (entry alias ...) labels from a routine's attributes into the label map.
pub fn xa_air_rt_reg_entry_aliases(aliases: Val, arity: Val, acc: Val) -> Val {
    if aliases.is_none() {
        acc
    } else {
        let it = head(aliases);
        if (pairp(it) && (head(it).to_string() == "entry")) {
            xa_air_rt_reg_entry_aliases(tail(aliases), arity, xa_air_rt_reg_entry_names(tail(it), arity, acc))
        } else {
            xa_air_rt_reg_entry_aliases(tail(aliases), arity, acc)
        }
    }
}

/// Inserts each entry-alias symbol into the (label nil arity) dispatch map.
pub fn xa_air_rt_reg_entry_names(names: Val, arity: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let s = head(names).to_string();
        xa_air_rt_reg_entry_names(tail(names), arity, xa_sb_put(s, vec![s, None, arity], acc))
    }
}

/// Builds the runtime function-label map (name -> (label nil arity)) from lowered AIR-L functions.
pub fn xa_air_rt_build_fn_lbl_loop(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let nm = xa_air_fn_name(fn_);
        let arity = if al_truthy(&(xa_air_rt_variadic_rt_p(nm))) {
            -1
        } else {
            xa_list_len(xa_air_fn_params(fn_))
        };
        let __th_1 = acc;
        let __th_2 = xa_sb_put(nm, vec![nm, None, arity], __th_1);
        let __th_3 = xa_air_rt_reg_entry_aliases(xa_air_fn_attrs(fn_), arity, __th_2);
        xa_air_rt_build_fn_lbl_loop(tail(fns), __th_3)
    }
}

/// Flattens the static (data ...) forms of core, W1 (num/data/sys), W2 (sb/par), and PAL in merge order: the data
/// prefix of `xa-air-rt-full-merged-forms`, built without touching any routine form.
pub fn xa_air_rt_full_data_forms() -> Val {
    xa_air_rt_full_data_forms_pal(xa_air_rt_pal_data())
}

/// `xa-air-rt-full-data-forms` over an already computed PAL data list (callers that also index the PAL labels).
pub fn xa_air_rt_full_data_forms_pal(pal: Val) -> Val {
    xa_air_rt_flatten_data(
        vec![
            xa_air_rt_core_data(),
            xa_air_rt_w1n_data(),
            xa_air_rt_w1d_data(),
            xa_air_rt_w1s_data(),
            xa_air_rt_w1f_data(),
            xa_air_rt_w1u_data(),
            xa_air_rt_w2s_data(),
            xa_air_rt_w2p_data(),
            pal
        ],
        None
    )
}

/// Internal helper assembling merged runtime forms with caller-supplied core/w1n/w1d/w1s/w1f/w2s/w2p/pal routine lists (eager or lazy).
// local
fn xa_air_rt_full_merged_forms_with(core_rs: Val, w1n_rs: Val, w1d_rs: Val, w1s_rs: Val, w1f_rs: Val, w2s_rs: Val, w2p_rs: Val, pal_rs: Val) -> Val {
    let dlist = xa_air_rt_full_data_forms();
    let routine_lists = vec![core_rs, w1n_rs, w1d_rs, w1s_rs, w1f_rs, xa_air_rt_w1u_routines(), w2s_rs, w2p_rs, pal_rs];
    let routines = xa_air_rt_merge_routine_groups(routine_lists, None);
    xa_append_fast(dlist, routines)
}

/// Assembles and merges all static data and layered routines across core, W1 (num/data/sys), W2 (sb/par), and PAL.
pub fn xa_air_rt_full_merged_forms() -> Val {
    xa_air_rt_full_merged_forms_with(xa_air_rt_core_routines(), xa_air_rt_w1n_routines(), xa_air_rt_w1d_routines(), xa_air_rt_w1s_routines(), xa_air_rt_w1f_routines(), xa_air_rt_w2s_routines(), xa_air_rt_w2p_routines(), xa_air_rt_pal_routines())
}

/// Lazy variant keeping core, w1_num, w1_data, w1_sys, w1_fd, w2_sb, w2_par, and pal compact routine bodies unexpanded until reachable.
pub fn xa_air_rt_full_merged_forms_lazy() -> Val {
    xa_air_rt_full_merged_forms_with(xa_air_rt_core_routines_lazy(), xa_air_rt_w1n_routines_lazy(), xa_air_rt_w1d_routines_lazy(), xa_air_rt_w1s_routines_lazy(), xa_air_rt_w1f_routines_lazy(), xa_air_rt_w2s_routines_lazy(), xa_air_rt_w2p_routines_lazy(), xa_air_rt_pal_routines_lazy())
}

/// Adds the arch-specific hand-assembled trampolines (GC, closure call, try/unwind, clone, JIT, longjmp) to a label map.
// local
fn xa_air_rt_add_tramp_flat(s: Val, i: i64, n: i64, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let sp = string_find(s, " ", i);
        let co = string_find(s, ":", i);
        let nm = (&s[i..co] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ar = string_to_number((&s[al_wrap((co + 1))..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        xa_air_rt_add_tramp_flat(s, al_wrap((sp + 1)), n, xa_sb_put(nm, vec![nm, None, ar], m))
    }
}

pub fn xa_air_rt_add_tramp_lbls(m: Val) -> Val {
    let s = "rt_gc_entry:0 rt_call_clo:3 rt_call_clo_vec:2 rt_b_xa_try:1 rt_unwind_return:1 rt_clone_thread:4 rt_jit_invoke_tramp:7 rt_sb_longjmp:1 rt_lib_run_init_on_tc:1 rt_lib_run_trim_gc_on_tc:1 xa_init_program:0 rt_sha256_blocks_shani:3 rt_crc32c_hw:3 rt_x64_detect_avx2_fma:0 rt_x64_detect_avx512vl_dq:0 rt_x64_detect_sse41:0 rt_x64_detect_sha_ni:0 rt_aead_hw_probe:1 rt_aead_aes128_ecb_hw:1 rt_aead_aes256_ecb_hw:1 rt_aead_aes_ecb_hw:1 rt_aead_aes128_cbcmac_hw:1 rt_aead_aes128_ctr_hw:1 rt_aead_chacha20_block_hw:1 rt_aead_chacha20_xor_hw:1 rt_aead_aes128_gcm_hw:1 rt_aead_aes256_gcm_hw:1 rt_aead_aes128_gcm_fast_hw:1 rt_aead_aes256_gcm_fast_hw:1 rt_aead_chacha20_avx2:1 rt_aead_chacha20_avx512:1 rt_aead_aes256_gcm_siv_hw:1 rt_argon2_fill_block_avx512:4 rt_argon2_fill_block_avx2:4 rt_sha512_hw_probe:1 rt_sha512_blocks_hw:4 rt_sha512_blocks_avx512:4 rt_pqc_hw_probe:1 rt_keccak4x_hw:2 rt_keccak1x_hw:2 rt_keccak1x_avx512:2 rt_keccak1x_absorb_avx512:5 rt_pqmul_avx2:6 rt_ntt_avx2:4 rt_ecc_hw_probe:1 rt_fe25519_mul_hw:3 rt_fe25519_sq_hw:3 rt_p256_mont_mul_hw:3 rt_p256_mont_sq_hw:3 rt_fe25519_add_hw:3 rt_fe25519_sub_hw:3 rt_p256_add_hw:3 rt_p256_sub_hw:3 rt_p256_dbl_hw:2 rt_p256_madd_hw:4 rt_fe25519_ed_dbl_hw:3 rt_fe25519_ed_add_hw:4 rt_ecc_lookup_hw:5 rt_p384_mont_mul_hw:3 rt_p384_mont_sq_hw:3 rt_p384_add_hw:3 rt_p384_sub_hw:3 rt_p384_lookup_hw:4 rt_modexp_hw_probe:1 rt_mont_mul_hw:6 rt_mont_sqr_hw:6 rt_mont_gather_hw:4 rt_mont_rmodn_hw:4 rt_ffi_bmi2_probe:1 rt_ffi_leb128_dec_bmi2:5 rt_ffi_leb128_enc_bmi2:5 ";
    xa_air_rt_add_tramp_flat(s, 0, s.len(), m)
}

/// True when `target` (string or target descriptor) uses x86-64 SysV ABI (where hand-assembled AEAD/ECC/ModExp HW leaves are linked).
pub fn xa_air_rt_target_x64_sysv_p(target: Val) -> Val {
    let ch = xa_air_rt_target_chain(target);
    (
        (!((xa_air_rt_in_list_p("x86-64", ch)).is_none())) &&
        (xa_air_rt_in_list_p("windows", ch)).is_none()
    )
}

/// True when `target` is a non-Apple, non-Windows, non-freestanding AArch64 target whose backend substitutes the
/// hand-written AESE/PMULL AEAD leaves (`xa_comp_aead_a64.aln`) for the `a64-aead-hw` stubs.
pub fn xa_air_rt_target_a64_hw_aead_p(target: Val) -> Val {
    let ch = xa_air_rt_target_chain(target);
    (
        (!((xa_air_rt_in_list_p("aarch64", ch)).is_none())) &&
        (
            (xa_air_rt_in_list_p("windows", ch)).is_none() &&
            (
                (xa_air_rt_in_list_p("freestanding", ch)).is_none() &&
                (!al_truthy(&(xa_air_rt_target_apple_p(target))))
            )
        )
    )
}

/// True when `target` is an Apple arm64 target (macOS, iOS, or iOS Simulator) with mandatory ARMv8.0-Crypto AEAD.
pub fn xa_air_rt_target_apple_a64_p(target: Val) -> Val {
    let ch = xa_air_rt_target_chain(target);
    if (!((xa_air_rt_in_list_p("aarch64", ch)).is_none())) {
        xa_air_rt_target_apple_p(target)
    } else {
        None
    }
}

/// Internal helper assembling merged runtime forms for a specific target (eager or lazy w1n/w1d bodies).
// local
fn xa_air_rt_full_merged_forms_for_opt(target: Val, lazy_p: Val) -> Val {
    if al_truthy(&(xa_air_rt_target_windows_p(target))) {
        let data_list = vec![
            xa_air_rt_core_data(),
            xa_air_rt_w1n_data(),
            xa_air_rt_w1d_data(),
            xa_air_rt_w1s_data(),
            xa_air_rt_w1f_data(),
            xa_air_rt_w1u_data(),
            xa_air_rt_w2s_data(),
            xa_air_rt_w2p_data(),
            xa_air_rt_pal_data(),
            xa_air_rt_pal_win_data()
        ];
        let routine_lists = vec![
            (if al_truthy(&(lazy_p)) { xa_air_rt_core_routines_lazy() } else { xa_air_rt_core_routines() }),
            (if al_truthy(&(lazy_p)) { xa_air_rt_w1n_routines_lazy() } else { xa_air_rt_w1n_routines() }),
            (if al_truthy(&(lazy_p)) { xa_air_rt_w1d_routines_lazy() } else { xa_air_rt_w1d_routines() }),
            xa_air_rt_w1d_aead_nonx64_stubs(),
            xa_air_rt_w1d_modexp_nonx64_stubs(),
            (if al_truthy(&(lazy_p)) { xa_air_rt_w1s_routines_lazy() } else { xa_air_rt_w1s_routines() }),
            (if al_truthy(&(lazy_p)) { xa_air_rt_w1f_routines_lazy() } else { xa_air_rt_w1f_routines() }),
            xa_air_rt_w1u_routines(),
            (if al_truthy(&(lazy_p)) { xa_air_rt_w2s_routines_lazy() } else { xa_air_rt_w2s_routines() }),
            (if al_truthy(&(lazy_p)) { xa_air_rt_w2p_routines_lazy() } else { xa_air_rt_w2p_routines() }),
            (if al_truthy(&(lazy_p)) { xa_air_rt_pal_routines_lazy() } else { xa_air_rt_pal_routines() }),
            xa_air_rt_pal_ffi_bmi2_nonx64_stubs(),
            if al_truthy(&(lazy_p)) {
                xa_air_rt_pal_win_routines_lazy()
            } else {
                xa_air_rt_pal_win_routines()
            }
        ];
        let dlist = xa_air_rt_flatten_data(data_list, None);
        let routines = xa_air_rt_merge_routine_groups(routine_lists, None);
        xa_append_fast(dlist, routines)
    } else {
        let f0 = if al_truthy(&(lazy_p)) {
            xa_air_rt_full_merged_forms_lazy()
        } else {
            xa_air_rt_full_merged_forms()
        };
        let f1 = (if al_truthy(&(xa_air_rt_target_x64_sysv_p(target))) { f0 } else { (if al_truthy(&(xa_air_rt_target_a64_hw_aead_p(target))) { xa_append_fast(
            xa_append_fast(f0, xa_air_rt_w1d_aead_a64_stubs()),
            xa_air_rt_w1d_modexp_nonx64_stubs()
        ) } else { (if al_truthy(&(xa_air_rt_target_apple_a64_p(target))) { xa_append_fast(
            xa_append_fast(f0, xa_air_rt_w1d_aead_apple_stubs()),
            xa_air_rt_w1d_modexp_nonx64_stubs()
        ) } else { xa_append_fast(
            xa_append_fast(f0, xa_air_rt_w1d_aead_nonx64_stubs()),
            xa_air_rt_w1d_modexp_nonx64_stubs()
        ) }) }) });
        if al_truthy(&(xa_air_rt_target_x64_sysv_p(target))) {
            f1
        } else {
            xa_append_fast(f1, xa_air_rt_pal_ffi_bmi2_nonx64_stubs())
        }
    }
}

/// Assembles merged runtime forms for a specific target, layering Win32 PAL overrides and non-x64 HW stubs.
pub fn xa_air_rt_full_merged_forms_for(target: Val) -> Val {
    xa_air_rt_full_merged_forms_for_opt(target, None)
}

/// Lazy target-specific merged runtime forms keeping compact w1_num/w1_data_bytes bodies unexpanded until reachable.
pub fn xa_air_rt_full_merged_forms_for_lazy(target: Val) -> Val {
    xa_air_rt_full_merged_forms_for_opt(target, true)
}

/// Lowers the complete merged portable runtime (xa_rt_full) with effect inference for the requested target.
pub fn xa_air_rt_full_mod(target: Val) -> Val {
    xa_air_rt_lower_mod("xa_rt_full", xa_air_rt_full_merged_forms_for(target), target)
}

/// Lowers the full runtime without effect fixup and pairs it with its complete function-label map.
pub fn xa_air_rt_full_mod_and_lbl_map(target: Val) -> Val {
    let rt_mod = xa_air_rt_lower_mod_opts("xa_rt_full", xa_air_rt_full_merged_forms_for(target), target, None);
    let lbl_map = xa_air_rt_add_tramp_lbls(xa_air_rt_build_fn_lbl_loop(xa_air_mod_funcs(rt_mod), HashMap::new()));
    cons(rt_mod, lbl_map)
}

/// Builds the function-label map directly from raw routine headers without paying full lowering cost.
pub fn xa_air_rt_hdr_lbl_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let hdr = xa_air_rt_parse_routine_hdr(f);
            let nm = nth(0, hdr);
            let params = nth(1, hdr);
            let attrs = nth(3, hdr);
            let arity = (if al_truthy(&(xa_air_rt_variadic_rt_p(nm))) { -1 } else { xa_list_len(params) });
            let __th_1 = acc;
            let __th_2 = xa_sb_put(nm, vec![nm, None, arity], __th_1);
            let __th_3 = xa_air_rt_reg_entry_aliases(attrs, arity, __th_2);
            xa_air_rt_hdr_lbl_loop(tail(forms), __th_3)
        } else {
            xa_air_rt_hdr_lbl_loop(tail(forms), acc)
        }
    }
}

/// Returns the complete runtime + trampoline function-label map parsed directly from merged routine headers.
pub fn xa_air_rt_full_fn_lbl_map() -> Val {
    xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(xa_air_rt_full_merged_forms_lazy(), HashMap::new()))
}

/// Populates the builtin-closure table mapping rt_clo_* labels to (target-fn-label arity) descriptors.
pub fn xa_air_rt_bclo_add_specs(specs: Val, m: Val) -> Val {
    if specs.is_none() {
        m
    } else {
        let sp = head(specs);
        let sfx = nth(0, sp);
        let arity = nth(1, sp);
        let flbl = (if tail(tail(sp)).is_none() { concat("rt_b_", sfx) } else { nth(2, sp) });
        let clbl = concat("rt_clo_", sfx);
        xa_air_rt_bclo_add_specs(tail(specs), xa_sb_put(clbl, vec![flbl, arity], m))
    }
}

/// First half of the builtin-closure descriptor map (core, collections, strings, packed vectors, concurrency).
// local
fn xa_air_rt_bclo_add_flat(s: Val, i: i64, n: i64, m: Val) -> Val {
    if (i >= n) {
        m
    } else {
        let sp = string_find(s, " ", i);
        let c1 = string_find(s, ":", i);
        let sfx = (&s[i..c1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let c2 = string_find(s, ":", al_wrap((c1 + 1)));
        let has2 = ((c2 >= 0) && (c2 < sp));
        let as_ = (&s[al_wrap((c1 + 1))..(if al_truthy(&(has2)) { c2 } else { sp })] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ar = (if (as_ == "v") { -1 } else { string_to_number(as_) });
        let flbl = if (!al_truthy(&(has2))) {
            concat("rt_b_", sfx)
        } else {
            {
                let f2 = (&s[al_wrap((c2 + 1))..sp] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if (f2 == "R") {
                    concat("rt_", sfx)
                } else {
                    f2
                }
            }
        };
        xa_air_rt_bclo_add_flat(s, al_wrap((sp + 1)), n, xa_sb_put(concat("rt_clo_", sfx), vec![flbl, ar], m))
    }
}

// local
fn xa_air_rt_bclo_table_a() -> Val {
    let s = "cons:2 car:1 cdr:1 cadr:1 cddr:1 caar:1 cdar:1 list:v null:1 not:1 pairp:1 symbolp:1 stringp:1 numberp:1 functionp:1 eq:2 equal:2 append:v reverse:1 length:1 nth:2 elt:2 assoc:2 member:2 add:v sub:v mul:v div:2:rt_div2 mod:2:rt_mod2 lt:2 gt:2 le:2 ge:2 num_eq:2 string_length:1 string_ref:2 substring:3 string_append:v string_downcase:1 char_code:1 string_to_symbol:1 symbol_to_string:1 string_to_number:1 number_to_string:1 funcall:v apply:v read_file:1 write_file:2 write_stdout:1 read_line:0 cli_args:0 format_sexp:1 format_program:1 parse_lisp:1 print:v print_err:v xa_try:1 error:v vec:v vec_ref:2 vec_set:3 vec_len:1 vecp:1 make_map:0 map:v:rt_b_map_new map_get:2 map_put:3 map_has:2 map_del:2 map_len:1 map_keys:1 mapp:1 bytes_byte:1 bytes_u32:1 bytes_u64:1 bytes_concat:1 bytes_patch_u32:3 bytes_write_file:3 spawn:2 self:0 pidp:1 send:2 recv:0 recv_timeout:1 recv_mbox_raw:1 recv_deadline:1 recv_stash_put:1 recv_stash_take:0 monitor:1 node_listen:2 node_connect:3 make_pid:2 char_code_at:2 string_eq_at:3 string_find:3 string_join:2 xa_jit_call:3 xa_jit_sandbox:v fx_add:2 fx_sub:v:rt_b_fx_sub_v fx_mul:2 fx_div:2 fx_mod:2 fx_lt:2 fx_gt:2 fx_le:2 fx_ge:2 fx_eq:2 fxand:2 fxor:2 fxxor:2 fxshl:2 fxshr:2 sys_argv:0 sys_stat:1 sys_random_bytes:1 sys_lstat:1 sys_readlink:1 sys_getcwd:0 append_file:2 sys_mkdir:1 sys_rename:2 sys_unlink:1 sys_time_ns:0 sys_wall_seconds:0 sys_readdir:1 sys_exec:2 proc_spawn:1 proc_write:2 proc_read_line:1 proc_wait:1 bytes_u32_at:2 bytes_u64_at:2 mmap_file:1 f64_vec_axpy:3 xa_jit_sandbox_stats:v unix_listen:1 unix_accept:1 unix_connect:1 unix_read_line_bounded:3 unix_read_line:1 unix_write_bounded:3 unix_write:2 unix_close:1 write_elf_raw:2 shm_ring_attach:1 shm_ring_call:3 shm_ring_close:1 bytes_skip_ws:2 bytes_scan_atom:2 bytes_find_byte:3 bytes_find_non_ascii:2 bytes_find_html_special:2 bytes_find_byte_in:4 bytes_find_json_special:3 bytes_skip_json_ws:3 strbuf_new:1 strbufp:1 strbuf_len:1 strbuf_to_str:1 strbuf_clear:1 strbuf_push_byte:2 strbuf_push_str:2 strbuf_push_i64:2 strbuf_push_slice:4 strbuf_push_backref:3 bytes_i64_at:2 slice:3 slicep:1 slice_len:1 slice_ref:2 slice_to_string:1 slice_to_symbol:1 slice_eq:2 map_from_pairs:1 map_merge:2 map_fold:3 f64_vec_from_list:1 f64_vec_len:1 f64_vec_ref:2 f64_vec_dot:2 f64:1 f64_to_int:1 f64_to_str:1 f64p:1 f64_add:2 f64_sub:2 f64_mul:2 f64_div:2 f64_sqrt:1 f64_floor:1 f64_ceil:1 f64_trunc:1 f64_lt:2 f64_gt:2 f64_eq:2 pmap:2 len:1 at:2 put:3 str:1 sym:1 int:1 i64_vecp:1 i64_vec_len:1 i64_vec_make:2 i64_vec_from_list:1 i64_vec_ref:2 i64_vec_set:3 i64_vec_sum:1 f64_vec_add:2 f64_vec_mul:2 f64_vec_scale:2 f64_vec_sum:1 f64_vec_set:3 f32_vec_make:2 f32_vec_from_list:1 f32_vecp:1 f64_vecp:1 f32_vec_len:1 f32_vec_ref:2 f32_vec_set:3 f32_vec_dot:2 f32_vec_add:2 f32_vec_scale:2 f32_vec_sum:1 i32_vec_make:2 i32_vec_from_list:1 i32_vecp:1 i32_vec_len:1 i32_vec_ref:2 i32_vec_set:3 i32_vec_add:2 i32_vec_dot:2 i32_vec_sum:1 i32_vec_argon2_fill_block:7 i32_vec_vp8l_xform:6 i32_vec_jpeg_idct8x8:5 i64_vec_jpeg_fdct8x8:7 u8_vec_make:2 u8_vec_from_list:1 u8_vecp:1 u8_vec_len:1 u8_vec_ref:2 u8_vec_set:3 u8_vec_find:3 u8_vec_copy_str:3 u8_vec_copy_str_2d:5 u8_vec_blit_2d:8 u8_vec_u16_at:2 u8_vec_u32_at:2 u8_vec_u56_at:2 u8_vec_set_u16:3 u8_vec_set_u32:3 u8_vec_set_u56:3 u8_vec_copy:5 u8_vec_fill:4 u8_vec_eq_range:5 u8_vec_byte_op:8 u8_vec_lut256:6 u8_vec_swizzle4:6 u8_vec_deinterleave:7 u8_vec_interleave:7 u8_vec_macc_u8:8 u8_vec_resample_h:8 u8_vec_resample_v16:8 u8_vec_png_unfilter_row:9 u8_vec_vp8_lpf:6 u8_vec_sum:1 pmap_vec:2 pfold:4 par_run:1 future:1 force:1 futurep:1 sha256:1 hmac_sha256:2 xa_jit_sandbox_isolated:v ";
    xa_air_rt_bclo_add_flat(s, 0, s.len(), HashMap::new())
}

/// Second half of the builtin-closure descriptor map (FFI, fd/uring, SIMD kernels, crypto, word and vecx builtins).
// local
fn xa_air_rt_bclo_table_b(m1: Val) -> Val {
    let s = "ffi_null_ptr:0:R ffi_ptr_null_p:1:R ffi_ptr_add:2:R ffi_read_bytes:2:R ffi_read_bytes_into:3:R ffi_write_bytes:3:R ffi_crc32:3:R ffi_crc32c:2:R ffi_xxh64:3:R ffi_find_byte:4:R ffi_read_str:2:R ffi_read_cstr:2:R ffi_read_i64:2:R ffi_read_i64_fx:2:R ffi_write_i64:3:R ffi_read_i32:2:R ffi_read_u32:2:R ffi_write_i32:3:R ffi_read_u16:2:R ffi_write_u16:3:R ffi_read_u64:2:R ffi_read_f64:2:R ffi_read_f32:2:R ffi_write_f64:3:R ffi_write_f32:3:R ffi_read_u32_be:2:R ffi_write_u32_be:3:R ffi_read_u64_be:2:R ffi_write_u64_be:3:R ffi_read_u8:2:R ffi_write_u8:3:R ffi_memcpy:3:R ffi_memset:3:R ffi_find_json_special:3:R ffi_skip_json_ws:3:R ffi_span_eq:3:R ffi_copy_at:5:R ffi_scan_copy_json_str:6:R ffi_parse_i64_to:5:R ffi_parse_f64_to:5:R ffi_memeq:5:R ffi_read_leb128_to:5:R ffi_read_zigzag_to:5:R ffi_read_zigzag_array:5:R ffi_write_leb128:4:R ffi_write_zigzag:4:R ffi_write_zigzag_from:5:R ffi_write_zigzag_array:5:R ffi_write_i64_dec:4:R ffi_read_f64_vec:2:R ffi_read_f64_vec_into:3:R ffi_write_f64_vec:3:R ffi_read_i64_vec:2:R ffi_write_i64_vec:3:R ffi_read_i32_vec:2:R ffi_read_i32_vec_into:3:R ffi_write_i32_vec:3:R ffi_f64_dot_ptr:3:R ffi_f64_dot_norm_ptr:3:R ffi_alloc_buf:1:R ffi_free_buf:2:R ffi_state_get:0:R ffi_state_set:1:R ffi_handle_new:1:R ffi_handle_get:1:R ffi_handle_set:2:R ffi_handle_take:1:R ffi_handle_put:2:R ffi_handle_poison:1:R ffi_handle_free:1:R ffi_handle_valid_p:1:R ffi_ext_bytes_wrap:1:R ext_bytes_p:1:R ext_bytes_from_str:1:R ext_bytes_len:1:R mut_bytes_p:1:R mut_bytes_len:1:R mut_bytes_u8_at:2:R mut_bytes_u16_at:2:R mut_bytes_u32_at:2:R mut_bytes_i64_at:2:R mut_bytes_set_u8:3:R mut_bytes_set_u16:3:R mut_bytes_set_u32:3:R mut_bytes_set_i64:3:R mut_bytes_fill:4:R mut_bytes_copy_from:5:R mut_bytes_swizzle4:6:R mut_bytes_color_conv:9:R mut_bytes_png_unfilter:9:R mut_bytes_yuv420_to_rgba:9:R ext_bytes_u8_at:2:R ext_bytes_u16_at:2:R ext_bytes_u32_at:2:R ext_bytes_i64_at:2:R ext_bytes_u64_at:2:R ext_bytes_slice:3:R ext_bytes_to_str:3:R ext_bytes_crc32c:4:R ext_bytes_eq:2:R ext_bytes_eq_str_at:3:R ext_bytes_cmp_str_range:4:R ext_bytes_f32_dot_at:4:R ext_bytes_f32_l2_at:4:R ext_bytes_f32_certify_slab:5 ffi_secret_alloc:1:R ffi_zeroize:2:R ffi_aes128_gcm_seal:12:rt_ffi_zc_aes128_gcm_seal ffi_aes128_gcm_open:12:rt_ffi_zc_aes128_gcm_open ffi_aes128_gcm_open_noclobb:12:rt_ffi_zc_aes128_gcm_open_noclobb ffi_aes256_gcm_seal:12:rt_ffi_zc_aes256_gcm_seal ffi_aes256_gcm_open:12:rt_ffi_zc_aes256_gcm_open ffi_aes256_gcm_open_noclobb:12:rt_ffi_zc_aes256_gcm_open_noclobb ffi_chacha20_poly1305_seal:12:rt_ffi_zc_chacha20_poly1305_seal ffi_chacha20_poly1305_open:12:rt_ffi_zc_chacha20_poly1305_open ffi_chacha20_poly1305_open_noclobb:12:rt_ffi_zc_chacha20_poly1305_open_noclobb ffi_sha256:4:rt_ffi_zc_sha256 ffi_hmac_sha256:6:rt_ffi_zc_hmac_sha256 ffi_hmac_sha256_trunc:6:rt_ffi_zc_hmac_sha256_trunc ffi_aes128_ecb_block:6:rt_ffi_zc_aes128_ecb_block ffi_aes256_ecb_block:6:rt_ffi_zc_aes256_ecb_block ffi_chacha20_block:7:rt_ffi_zc_chacha20_block ffi_chacha20_hp_mask:6:rt_ffi_zc_chacha20_hp_mask ffi_chacha20_xor:9:rt_ffi_zc_chacha20_xor ffi_aes128_ecb_ctx_init:3:rt_ffi_zc_aes128_ecb_ctx_init ffi_aes128_ecb_ctx_encrypt_block:5:rt_ffi_zc_aes128_ecb_ctx_encrypt_block ffi_aes128_ecb_ctx_hp_mask:5:rt_ffi_zc_aes128_ecb_ctx_hp_mask ffi_aes128_ecb_ctx_wipe:1:rt_ffi_zc_aes128_ecb_ctx_wipe ffi_aes256_ecb_ctx_init:3:rt_ffi_zc_aes256_ecb_ctx_init ffi_aes256_ecb_ctx_encrypt_block:5:rt_ffi_zc_aes256_ecb_ctx_encrypt_block ffi_aes256_ecb_ctx_hp_mask:5:rt_ffi_zc_aes256_ecb_ctx_hp_mask ffi_aes256_ecb_ctx_wipe:1:rt_ffi_zc_aes256_ecb_ctx_wipe ffi_aes128_gcm_ctx_init:3:rt_ffi_zc_aes128_gcm_ctx_init ffi_aes128_gcm_ctx_seal:11:rt_ffi_zc_aes128_gcm_ctx_seal ffi_aes128_gcm_ctx_open:11:rt_ffi_zc_aes128_gcm_ctx_open ffi_aes128_gcm_ctx_open_noclobb:11:rt_ffi_zc_aes128_gcm_ctx_open_noclobb ffi_aes128_gcm_ctx_wipe:1:rt_ffi_zc_aes128_gcm_ctx_wipe ffi_aes256_gcm_ctx_init:3:rt_ffi_zc_aes256_gcm_ctx_init ffi_aes256_gcm_ctx_seal:11:rt_ffi_zc_aes256_gcm_ctx_seal ffi_aes256_gcm_ctx_open:11:rt_ffi_zc_aes256_gcm_ctx_open ffi_aes256_gcm_ctx_open_noclobb:11:rt_ffi_zc_aes256_gcm_ctx_open_noclobb ffi_aes256_gcm_ctx_wipe:1:rt_ffi_zc_aes256_gcm_ctx_wipe ffi_hkdf_sha256_extract:6:rt_ffi_zc_hkdf_sha256_extract ffi_hkdf_sha256_expand:6:rt_ffi_zc_hkdf_sha256_expand ffi_hkdf_sha256_expand_label:8:rt_ffi_zc_hkdf_sha256_expand_label sys_fd_read_ptr:3 sys_fd_read_exact_ptr:3 sys_fd_write_ptr:3 sys_fd_read_bytes:2 sys_fd_write_bytes:4 fd_open:3 fd_close:1 fd_size:1 fd_pread:3 fd_pwrite:3 fd_write_append:2 fd_pread_u8:3 fd_pwrite_u8:5 fd_fdatasync:1 fd_ftruncate:2 fd_fallocate:3 fd_fallocate_keep_size:3 fd_pwrite_u8_slice:5:rt_b_fd_pwrite_u8 crc32c_u8_vec:4 crc32c_str:4 crc32_ieee_u8_vec:4 crc32_ieee_str:4 adler32_update:4 adler32_combine:3 fd_fsync_dir:1 fd_flock:2 fd_mmap_ro:3 fd_munmap:1 fd_mmap_len:1 fd_mmap_read_u8:3 fd_mmap_read_i64:2 fd_mmap_read_i64_vec:3 fd_mmap_read_f64_vec:3 fd_mmap_read_i32_vec:3 fd_mmap_read_f32_vec:3 bytes_crc32c:3 bytes_to_i64_vec:3 bytes_to_f64_vec:3 bytes_to_i32_vec:3 bytes_to_f32_vec:3 bytes_from_tvec:3 i32_vec_filter_range:5 f64_vec_filter_sel:5 i32_vec_hist:4 f64_vec_scatter_add:5 i64_vec_radix_part8:4 i32_vec_pack_cond:7 i64_vec_count_distinct_sel:2 i64_vec_hash_sum:4 f64_vec_mul_add1:3 f64_vec_scatter_add2:6 i32_vec_filter_sel:4 f64_vec_dot_sel:3 i32_vec_mask_range:5 f64_vec_mask_filter:6 f64_vec_mask_dot:4 f32_vec_dot_batch:8 f32_vec_dot_rows:7 f32_vec_dot_at:5 ext_bytes_f32_dot_batch:9 ext_bytes_f32_beam_search:4 f64_beam_reset:4 f64_beam_merge:7 f64_beam_pop:2 f64_beam_sort:3 f32_vec_rng_select:10 f32_beam_step:10 f32_beam_search:10 u8_vec_hamming_rows:6 u8_vec_adc_rows:6 uring_probe:0 uring_batch_pwrite_sync:4 uring_batch_pread_u8:3 uring_open:1 uring_close:1 uring_ring_pwrite_sync:5 uring_ring_pread_u8:4 bytes_u16_at:2 bytes_u56_at:2 bytes_u16be_at:2 bytes_u32be_at:2 fxmulhi:2 strbuf_push_u16:2 strbuf_push_u32:2 strbuf_push_u56:2 strbuf_push_u64:2 bytes_f64_at:2 bytes_f32_at:2 bytes_f64be_at:2 f64_vec_make:2 vec_make:2 bytes_ascii_upcase:1 bytes_ascii_downcase:1 bytes_xxh32:4 bytes_xxh64:4 bytes_xxh64_low:4 bytes_aes128_ecb_block:2 bytes_aes256_ecb_block:2 bytes_aes128_ecb_decrypt_block:2 bytes_aes256_ecb_decrypt_block:2 bytes_aes128_cbc_mac:3 bytes_aes128_ctr32be:3 bytes_chacha20_block:3 bytes_chacha20_xor:4 bytes_aes128_gcm_seal:4 bytes_aes128_gcm_open:4 bytes_aes256_gcm_seal:4 bytes_aes256_gcm_open:4 bytes_aes128_gcm_seal_iv:4 bytes_aes128_gcm_open_iv:4 bytes_aes256_gcm_seal_iv:4 bytes_aes256_gcm_open_iv:4 bytes_chacha20_poly1305_seal:4 bytes_chacha20_poly1305_open:4 secret_slot_from_ffi:2 secret_slot_aead_seal_into:7 secret_slot_aead_open_into:7 secret_slot_aes256_ecb:2 secret_slot_aes128_ecb_into:4 secret_slot_aes256_ecb_into:4 secret_slot_aes128_ecb_u64:3 secret_slot_aes128_hp_mask5:3 secret_slot_quic_1rtt_seal_into:8 secret_slot_quic_1rtt_open_into:7 bytes_sha256_midstate:1 bytes_sha256_from_midstate:5 bytes_sha256_slice:4 bytes_hkdf_sha256_expand:3 bytes_hkdf_sha256_expand_label:4 bytes_sha512:1 bytes_sha384:1 bytes_sha1:1 bytes_hmac_sha1:2 bytes_hmac_sha256_init:1 bytes_hmac_sha256_mac:2 bytes_blake2b:3 bytes_blake2b_param:5 bytes_modexp_ct:3 bytes_keccak_f1600:1 bytes_keccak_absorb:3 bytes_keccak_sponge:4 i64_vec_ntt:4 bytes_keccak_f1600_4x:1 bytes_keccak_xof4x:4 i64_vec_pqmul:4 i64_vec_ecc:4 strbuf_push_f64:2 strbuf_push_f32:2 f64_to_bits:1 bits_to_f64:1 i64_popcnt:1 i64_ctz:1 i64_clz:1 f64_fma:3 f32_fma:3 f16_bits_to_f32:1 f32_to_f16_bits:1 vecx_append:2 vecx_push:2 vecx_sub:3 vecx_take:2 vecx_drop:2 vecx_tail:1 i32_vec_simd_batch:5 i32_vec_cms3_add:5 i32_vec_cms3_sum:4 ";
    xa_air_rt_bclo_add_specs(xa_word_u64_bclo_specs(), xa_air_rt_bclo_add_flat(s, 0, s.len(), m1))
}

/// Returns the complete map of first-class builtin closure descriptors (rt_clo_*) emitted on demand.
pub fn xa_air_rt_bclo_table() -> Val {
    xa_air_rt_bclo_table_b(xa_air_rt_bclo_table_a())
}

/// Proven result kind of the f32 gather-dot, f64 beam, beam-step and diversity-selection runtime builtins (copying
/// and in-place forms), else nil.
pub fn xa_air_rt_simd_fact(rtn: Val) -> Val {
    if ((rtn == "rt_b_f32_vec_dot_at") ||
        (rtn == "rt_ext_bytes_f32_dot_at") ||
        (rtn == "rt_ext_bytes_f32_l2_at")) {
        vec!["kind", "f64"]
    } else if ((rtn == "rt_b_f32_vec_rng_select") || (rtn == "rt_fbip_f32_vec_rng_select")) {
        vec!["kind", "i32-vec"]
    } else if ((rtn == "rt_b_f32_vec_dot_batch") ||
        (rtn == "rt_fbip_f32_vec_dot_batch") ||
        (rtn == "rt_b_ext_bytes_f32_dot_batch") ||
        (rtn == "rt_fbip_ext_bytes_f32_dot_batch") ||
        (rtn == "rt_b_ext_bytes_f32_beam_search") ||
        (rtn == "rt_fbip_ext_bytes_f32_beam_search") ||
        (rtn == "rt_b_f32_vec_dot_rows") ||
        (rtn == "rt_fbip_f32_vec_dot_rows") ||
        al_truthy(&(string_eq_at(rtn, 0, "rt_b_f64_beam_"))) ||
        al_truthy(&(string_eq_at(rtn, 0, "rt_fbip_f64_beam_"))) ||
        (rtn == "rt_b_f32_beam_step") ||
        (rtn == "rt_fbip_f32_beam_step") ||
        (rtn == "rt_b_f32_beam_search") ||
        (rtn == "rt_fbip_f32_beam_search") ||
        (rtn == "rt_b_u8_vec_hamming_rows") ||
        (rtn == "rt_fbip_u8_vec_hamming_rows") ||
        (rtn == "rt_b_u8_vec_adc_rows") ||
        (rtn == "rt_fbip_u8_vec_adc_rows")) {
        vec!["kind", "f64-vec"]
    } else {
        None
    }
}

/// Checks whether a string label is a fresh rt_clo_* entry in tbl (rejecting non-'r' prefixes before hashing).
pub fn xa_air_rt_new_bclo_p(lbl: Val, tbl: Val, seen: Val) -> Val {
    if (lbl.len() >= 7) {
        if (al_at(lbl, 0) == 114) {
            if al_truthy(&(string_eq_at(lbl, 0, "rt_clo_"))) {
                if al_truthy(&(xa_sb_has_p(lbl, tbl))) {
                    (!(al_truthy(&(xa_sb_has_p(lbl, seen)))))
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
}

/// Resolves a __xa_b_* or builtin name from h.clo.new to its canonical rt_clo_* label.
pub fn xa_air_rt_resolve_clo_lbl(cname: Val) -> Val {
    let subnm = if ((cname.len() >= 7) &&
            ((&cname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
        (&cname[7..cname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        cname
    };
    let bi = xa_builtin_info(subnm);
    if (!bi.is_none()) {
        nth(2, bi)
    } else {
        cname
    }
}

/// Pushes vector elements onto an iterative scan stack for S-expression builtin-closure discovery.
pub fn xa_air_rt_push_vec_elems(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i >= n) {
        stk
    } else {
        xa_air_rt_push_vec_elems(v, al_wrap((i + 1)), n, cons(al_at(v, i), stk))
    }
}

/// Fast-rejects the common AIR operand tag symbols so symbol-to-string is never called on them during scanning.
pub fn xa_air_rt_air_tag_sym_p(x: Val) -> Val {
    (
        al_eq(x, sym("var")) ||
        (
            al_eq(x, sym("imm-i")) ||
            (
                al_eq(x, sym("imm-sym")) ||
                (
                    al_eq(x, sym("imm-f")) ||
                    (al_eq(x, sym("imm-b")) || (al_eq(x, sym("type")) || al_eq(x, sym("blk"))))
                )
            )
        )
    )
}

/// Walks a list spine and deferred work stack without allocating cons cells for list traversal or 2-element AIR
/// operands, preserving exact left-to-right pair order and right-to-left vector element order with compact code.
pub fn xa_air_rt_scan_list_bclos(xs: Val, stk: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        if stk.is_none() {
            cons(seen, acc)
        } else {
            xa_air_rt_scan_list_bclos(head(stk), tail(stk), tbl, seen, acc)
        }
    } else if pairp(xs) {
        let hd = head(xs);
        let tl = tail(xs);
        if pairp(hd) {
            let h1 = head(hd);
            let h2 = tail(hd);
            if (pairp(h2) && tail(h2).is_none() && symbolp(h1) && al_truthy(&(xa_air_rt_air_tag_sym_p(h1)))) {
                let v = head(h2);
                if stringp(v) {
                    if al_truthy(&(xa_air_rt_new_bclo_p(v, tbl, seen))) {
                        xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(v, true, seen), cons(v, acc))
                    } else {
                        xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                    }
                } else if (numberp(v) || v.is_none() || f64p(v)) {
                    xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                } else {
                    xa_air_rt_scan_list_bclos(h2, (if tl.is_none() { stk } else { cons(tl, stk) }), tbl, seen, acc)
                }
            } else {
                xa_air_rt_scan_list_bclos(hd, (if tl.is_none() { stk } else { cons(tl, stk) }), tbl, seen, acc)
            }
        } else if stringp(hd) {
            if al_truthy(&(xa_air_rt_new_bclo_p(hd, tbl, seen))) {
                xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(hd, true, seen), cons(hd, acc))
            } else {
                xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
            }
        } else if symbolp(hd) {
            if al_truthy(&(xa_air_rt_air_tag_sym_p(hd))) {
                xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
            } else {
                let s = symbol_to_string(hd);
                if al_truthy(&(xa_air_rt_new_bclo_p(s, tbl, seen))) {
                    xa_air_rt_scan_list_bclos(tl, stk, tbl, xa_sb_put(s, true, seen), cons(s, acc))
                } else {
                    xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
                }
            }
        } else if vecp(hd) {
            xa_air_rt_scan_list_bclos(xa_air_rt_push_vec_elems(hd, 0, hd.len(), None), (if tl.is_none() { stk } else { cons(tl, stk) }), tbl, seen, acc)
        } else {
            xa_air_rt_scan_list_bclos(tl, stk, tbl, seen, acc)
        }
    } else if (stringp(xs) || symbolp(xs) || vecp(xs)) {
        xa_air_rt_scan_list_bclos(vec![xs], stk, tbl, seen, acc)
    } else {
        xa_air_rt_scan_list_bclos(None, stk, tbl, seen, acc)
    }
}

/// Iteratively walks AIR/compiler data structures to find all referenced rt_clo_* builtin closure labels.
pub fn xa_air_rt_scan_sexp_bclos(stk: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    xa_air_rt_scan_list_bclos(stk, None, tbl, seen, acc)
}

/// Scans one block's instructions (including h.clo.new callees) for referenced builtin closure labels.
pub fn xa_air_rt_collect_insts_bclos(insts: Val, i: Val, n: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if (i >= n) {
        cons(seen, acc)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        if ((op.len() == 9) && (op == "h.clo.new")) {
            let lbl = xa_air_rt_resolve_clo_lbl(xa_air_v_callee_name(args));
            let res1 = if (stringp(lbl) && al_truthy(&(xa_air_rt_new_bclo_p(lbl, tbl, seen)))) {
                xa_air_rt_scan_list_bclos(args, None, tbl, xa_sb_put(lbl, true, seen), cons(lbl, acc))
            } else {
                xa_air_rt_scan_list_bclos(args, None, tbl, seen, acc)
            };
            xa_air_rt_collect_insts_bclos(insts, al_wrap((i + 1)), n, tbl, head(res1), tail(res1))
        } else {
            let res1 = xa_air_rt_scan_list_bclos(args, None, tbl, seen, acc);
            xa_air_rt_collect_insts_bclos(insts, al_wrap((i + 1)), n, tbl, head(res1), tail(res1))
        }
    }
}

/// Scans all basic blocks and terminators of a function for referenced builtin closure labels.
pub fn xa_air_rt_collect_blks_bclos(blks: Val, b: Val, nb: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if (b >= nb) {
        cons(seen, acc)
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let insts = xa_air_blk_insts(blk);
        let r0 = xa_air_rt_collect_insts_bclos(insts, 0, xa_air_v_ninsts(insts), tbl, seen, acc);
        let tm = xa_air_blk_term(blk);
        let r1 = if tm.is_none() {
            r0
        } else {
            xa_air_rt_scan_sexp_bclos(xa_air_term_args(tm), tbl, head(r0), tail(r0))
        };
        xa_air_rt_collect_blks_bclos(blks, al_wrap((b + 1)), nb, tbl, head(r1), tail(r1))
    }
}

/// Scans all functions in a lowered module for referenced builtin closure labels.
pub fn xa_air_rt_collect_fns_bclos(fns: Val, tbl: Val, seen: Val, acc: Val) -> Val {
    if fns.is_none() {
        cons(seen, acc)
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        let r = xa_air_rt_collect_blks_bclos(blks, 0, xa_air_v_nblks(blks), tbl, seen, acc);
        xa_air_rt_collect_fns_bclos(tail(fns), tbl, head(r), tail(r))
    }
}

/// Collects the deduplicated list of rt_clo_* builtin closures needed across lowered AIR and compiler data/quotes.
pub fn xa_air_rt_collect_bclo_refs(lmod: Val, cmod: Val) -> Val {
    let tbl = xa_air_rt_bclo_table();
    let r0 = if lmod.is_none() {
        cons(HashMap::new(), None)
    } else {
        xa_air_rt_collect_fns_bclos(xa_air_mod_funcs(lmod), tbl, HashMap::new(), None)
    };
    let r1 = if lmod.is_none() {
        r0
    } else {
        xa_air_rt_scan_sexp_bclos(xa_air_mod_data(lmod), tbl, head(r0), tail(r0))
    };
    let r2 = if cmod.is_none() {
        r1
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(cmod), tbl, head(r1), tail(r1))
    };
    let r3 = if cmod.is_none() {
        r2
    } else {
        xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(cmod), tbl, head(r2), tail(r2))
    };
    reverse(tail(r3))
}

/// Maps an AIR trap kind string (type, bounds, div0, fuel, stack, etc.) to its runtime trap routine label.
pub fn xa_air_rt_trap_label(kind: Val) -> Val {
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
    } else if (kind == "match_arity") {
        "rt_err_match_arity"
    } else if (kind == "match_fail") {
        "rt_err_match_fail"
    } else {
        "rt_err_type"
    }
}

/// Adds both the underlying builtin function and rt_clo_* label referenced by an h.clo.new callee.
pub fn xa_air_rt_shake_add_clo_ref(cname: Val, acc: Val) -> Val {
    let subnm = if ((cname.len() >= 7) &&
            ((&cname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
        (&cname[7..cname.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    } else {
        cname
    };
    let bi = xa_builtin_info(subnm);
    if bi.is_none() {
        cons(cname, acc)
    } else {
        cons(nth(1, bi), cons(nth(2, bi), acc))
    }
}

/// Select the exact software fallback by opcode, floating-point lane type and lane count.
/// Scalar operations use one lane; integer vectors and preconditioned 32-byte FMA need no helper.
pub fn xa_air_fpx_soft_helper(op: Val, lane: Val, lanes: Val) -> Val {
    if (op == "l.f16.widen") {
        "rt_f16_to_f32"
    } else if (op == "l.f16.narrow") {
        "rt_f32_to_f16"
    } else if (op == "l.ffloor") {
        "rt_soft_f64_floor"
    } else if (op == "l.fceil") {
        "rt_soft_f64_ceil"
    } else if (op == "l.ftrunc") {
        "rt_soft_f64_trunc"
    } else if (op == "v.f16.widen") {
        "rt_f16_widen_v"
    } else if (op == "v.f16.narrow") {
        "rt_f16_narrow_v"
    } else if (op == "l.fma") {
        if (lane == "f32") {
            "rt_fma_soft_f32"
        } else {
            "rt_fma_soft_f64"
        }
    } else if (op == "l.fmsub") {
        if (lane == "f32") {
            "rt_fmsub_soft_f32"
        } else {
            "rt_fmsub_soft_f64"
        }
    } else if (op == "v.fma") {
        if (lane == "f32") {
            if (lanes == 4) {
                "rt_fma_soft_v4f32"
            } else if (lanes == 8) {
                None
            } else {
                "rt_fma_soft_f32"
            }
        } else if (lane == "f64") {
            if (lanes == 2) {
                "rt_fma_soft_v2f64"
            } else if (lanes == 4) {
                None
            } else {
                "rt_fma_soft_f64"
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Extracts extra subtype roots from inline `l.alloc`/`l.alloc.fill` header subtags so closed-world shaking
/// never misses heap-allocated floats, raw structs, slices, maps, or typed vectors created without a runtime call.
// local
fn xa_air_rt_shake_alloc_refs(args: Val, acc: Val) -> Val {
    let h = (if (pairp(args) && pairp(tail(args))) { nth(1, args) } else { None });
    if (pairp(h) && al_eq(xa_air_v_op_tag(h), sym("imm-i")) && numberp(xa_air_v_op_arg1(h))) {
        let sub = (xa_air_v_op_arg1(h) & 248);
        match sub {
            216 => {
                cons("rt_f64_box", acc)
            }
            120 => {
                cons("rt_f64_box", cons("rt_w1d_raws_at", acc))
            }
            152 => {
                cons("rt_w1d_raws_at", acc)
            }
            56 => {
                cons("rt_b_f64_vec_len", acc)
            }
            88 => {
                cons("rt_b_f32_vec_len", acc)
            }
            136 => {
                cons("rt_b_i64_vec_len", acc)
            }
            184 => {
                cons("rt_b_i32_vec_len", acc)
            }
            248 => {
                cons("rt_b_u8_vec_len", acc)
            }
            200 => {
                cons("rt_b_slice_ref", acc)
            }
            168 => {
                cons("rt_w1d_hnode_eq", acc)
            }
            _ => {
                acc
            }
        }
    } else {
        cons(
            "rt_f64_box",
            cons(
                "rt_w1d_raws_at",
                cons(
                    "rt_b_f64_vec_len",
                    cons(
                        "rt_b_f32_vec_len",
                        cons(
                            "rt_b_i64_vec_len",
                            cons(
                                "rt_b_i32_vec_len",
                                cons("rt_b_u8_vec_len", cons("rt_b_slice_ref", cons("rt_w1d_hnode_eq", acc)))
                            )
                        )
                    )
                )
            )
        )
    }
}

/// Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction (`fpx-soft-p` = nil on AArch64).
// local
fn xa_air_rt_shake_fn_refs_inst_opts(ins: Val, fpx_soft_p: Val, acc: Val) -> Val {
    let op0 = xa_air_inst_op(ins);
    let op = (if stringp(op0) { op0 } else { op0.to_string() });
    let args = xa_air_inst_args(ins);
    if ((op == "call") || (op == "call.u") || (op == "call.rt")) {
        cons(xa_air_v_callee_name(args), acc)
    } else if (op == "l.sym.addr") {
        cons(
            {
                let a0 = xa_air_v_op_arg1(nth(0, args));
                if stringp(a0) {
                    a0
                } else {
                    a0.to_string()
                }
            },
            acc
        )
    } else if (op == "h.clo.new") {
        let acc1 = (if (xa_list_len(args) > 1) { cons("rt_alloc_clo", cons("rt_rem_slot", acc)) } else { acc });
        xa_air_rt_shake_add_clo_ref(xa_air_v_callee_name(args), acc1)
    } else if ((op == "h.const") || (op == "l.const")) {
        if pairp(args) {
            let tg = xa_air_v_op_tag(head(args));
            let v = xa_air_v_op_arg1(head(args));
            if al_eq(tg, sym("imm-sym")) {
                let s = (if stringp(v) { v } else { v.to_string() });
                if ((s == "t") || (s == "nil") || al_truthy(&(string_eq_at(s, 0, "rt_")))) {
                    cons(s, acc)
                } else {
                    cons("rt_intern_buf", cons(s, acc))
                }
            } else if al_eq(tg, sym("imm-f")) {
                cons("rt_f64_box", acc)
            } else if (al_eq(tg, sym("imm-i")) &&
                numberp(v) &&
                (!f64p(v)) &&
                (!al_truthy(&(xa_air_rt_fixnum_fits_p(v)))) &&
                ((op == "h.const") ||
                    al_truthy(&({
                        let ds = xa_air_inst_dsts(ins);
                        (pairp(ds) && (nth(1, head(ds)) == "val"))
                    })))) {
                cons("rt_cstr_to_num", acc)
            } else if al_eq(tg, sym("imm-data")) {
                let ds = (if stringp(v) { v } else { v.to_string() });
                if ((ds.len() >= 3) &&
                    ((&ds[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "bi_")) {
                    cons("rt_cstr_to_num", acc)
                } else if ((ds.len() >= 4) &&
                    ((&ds[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "sym_")) {
                    cons("rt_intern_buf", acc)
                } else if (((ds.len() >= 4) &&
                        ((&ds[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "f64_")) ||
                    ((ds.len() >= 5) &&
                        ((&ds[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xf64_"))) {
                    cons("rt_f64_box", acc)
                } else {
                    acc
                }
            } else {
                acc
            }
        } else {
            acc
        }
    } else if (op == "h.arena.enter") {
        cons("rt_arena_enter", acc)
    } else if (op == "h.arena.exit") {
        cons("rt_arena_exit", cons("rt_arena_exit_mv", acc))
    } else if (op == "h.catch.enter") {
        cons("rt_catch_barrier", cons("rt_err_catch_depth", acc))
    } else if ((op == "call.clo") || (op == "h.mv.call")) {
        cons("rt_call_clo", acc)
    } else if ((op == "l.alloc") || (op == "l.alloc.fill")) {
        xa_air_rt_shake_alloc_refs(args, cons("rt_alloc", cons("rt_alloc_slow", cons("rt_rem_slot", acc))))
    } else if (op == "l.store.wb") {
        cons("rt_rem_slot", acc)
    } else if ((op == "l.sdiv") || (op == "l.udiv") || (op == "l.srem") || (op == "l.urem")) {
        cons("rt_div_zero", acc)
    } else if ((op == "l.fma") ||
        (op == "l.fmsub") ||
        (op == "v.fma") ||
        (op == "l.f16.widen") ||
        (op == "l.f16.narrow") ||
        (op == "v.f16.widen") ||
        (op == "v.f16.narrow") ||
        (op == "l.ffloor") ||
        (op == "l.fceil") ||
        (op == "l.ftrunc")) {
        if (!al_truthy(&(fpx_soft_p))) {
            acc
        } else {
            let ty = nth(1, head(xa_air_inst_dsts(ins)));
            let lane = (if pairp(ty) { (nth(1, ty)).to_string() } else { ty });
            let lanes = (if pairp(ty) { nth(2, ty) } else { 1 });
            let rt = xa_air_fpx_soft_helper(op, lane, lanes);
            if (op == "v.f16.widen") {
                cons(rt, cons("rt_f16_to_f32", acc))
            } else if (op == "v.f16.narrow") {
                cons(rt, cons("rt_f32_to_f16", acc))
            } else if al_truthy(&(rt)) {
                cons(rt, acc)
            } else {
                acc
            }
        }
    } else {
        acc
    }
}

/// Extracts all direct and implicit runtime routine dependencies from one lowered AIR instruction for tree shaking.
pub fn xa_air_rt_shake_fn_refs_inst(ins: Val, acc: Val) -> Val {
    xa_air_rt_shake_fn_refs_inst_opts(ins, true, acc)
}

/// Extracts direct and implicit runtime routine dependencies from a block terminator (tailcalls, catch-ret, traps).
pub fn xa_air_rt_shake_fn_refs_term(tm: Val, acc: Val) -> Val {
    if tm.is_none() {
        acc
    } else {
        let op0 = xa_air_term_op(tm);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_term_args(tm);
        if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
            let a1 = cons(xa_air_v_callee_name(args), acc);
            if (xa_air_v_get_attr(xa_air_term_attrs(tm), "ret-guard")).is_none() {
                a1
            } else {
                cons("rt_tail_guard", cons("rt_err_i64_val", a1))
            }
        } else if (op == "tailcall.clo") {
            let a1 = cons("rt_call_clo", acc);
            if (xa_air_v_get_attr(xa_air_term_attrs(tm), "ret-guard")).is_none() {
                a1
            } else {
                cons("rt_tail_guard", cons("rt_err_i64_val", a1))
            }
        } else if (op == "h.catch-ret") {
            cons("rt_arena_unwind_to", cons("rt_unwind_return", acc))
        } else if (op == "trap") {
            if pairp(args) {
                let k0 = xa_air_v_op_arg1(head(args));
                let kind = (if stringp(k0) { k0 } else { k0.to_string() });
                cons(
                    if (kind == "user") {
                        (if (xa_list_len(args) == 2) { "rt_err_val" } else { "rt_b_error" })
                    } else {
                        xa_air_rt_trap_label(kind)
                    },
                    acc
                )
            } else {
                acc
            }
        } else if (op == "unreachable") {
            cons("rt_err_type", acc)
        } else {
            acc
        }
    }
}

/// Collects runtime routine references across all instructions in a basic block (`fpx-soft-p` = nil on AArch64).
// local
fn xa_air_rt_shake_scan_insts_opts(insts: Val, i: Val, n: Val, fpx_soft_p: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_rt_shake_scan_insts_opts(insts, al_wrap((i + 1)), n, fpx_soft_p, xa_air_rt_shake_fn_refs_inst_opts(xa_air_v_inst_at(insts, i), fpx_soft_p, acc))
    }
}

/// Collects runtime routine references across all instructions in a basic block.
pub fn xa_air_rt_shake_scan_insts(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    xa_air_rt_shake_scan_insts_opts(insts, i, n, true, acc)
}

/// Collects runtime routine references across all blocks and terminators of an AIR function with explicit `fpx-soft-p`.
// local
fn xa_air_rt_shake_scan_blks_opts(blks: Val, i: Val, n: Val, fpx_soft_p: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let __th_1 = acc;
        let __th_2 = xa_air_rt_shake_scan_insts_opts(insts, 0, xa_air_v_ninsts(insts), fpx_soft_p, __th_1);
        let __th_3 = xa_air_rt_shake_fn_refs_term(xa_air_blk_term(blk), __th_2);
        xa_air_rt_shake_scan_blks_opts(blks, al_wrap((i + 1)), n, fpx_soft_p, __th_3)
    }
}

/// Collects runtime routine references across all blocks and terminators of an AIR function.
pub fn xa_air_rt_shake_scan_blks(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    xa_air_rt_shake_scan_blks_opts(blks, i, n, true, acc)
}

/// Scans every function in a user AIR module to seed the runtime tree-shaker root set (`fpx-soft-p` = nil on AArch64).
// local
fn xa_air_rt_shake_scan_mod_fns_opts(fns: Val, fpx_soft_p: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let blks = xa_air_fn_blocks(head(fns));
        xa_air_rt_shake_scan_mod_fns_opts(tail(fns), fpx_soft_p, xa_air_rt_shake_scan_blks_opts(blks, 0, xa_air_v_nblks(blks), fpx_soft_p, acc))
    }
}

/// Scans every function in a user AIR module to seed the runtime tree-shaker root set.
pub fn xa_air_rt_shake_scan_mod_fns(fns: Val, acc: Val) -> Val {
    xa_air_rt_shake_scan_mod_fns_opts(fns, true, acc)
}

/// Scans every function in a user AIR module for AArch64 (omitting x86-64/Wasm32 soft-FMA/floor/f16 fallback roots).
pub fn xa_air_rt_shake_scan_mod_fns_nofpx(fns: Val, acc: Val) -> Val {
    xa_air_rt_shake_scan_mod_fns_opts(fns, None, acc)
}

/// True when integer `n` fits in a 61-bit tagged fixnum without needing a `xbig_*` / `rt_cstr_to_num` slot.
// local
fn xa_air_rt_fixnum_fits_p(n: Val) -> Val {
    (numberp(n) && ((!f64p(n)) && ((n >= -1152921504606846976) && (n <= 1152921504606846975))))
}

/// True when float literal string `s` lowers to static IEEE-754 bits (hex or special inf/nan) rather than `rt_b_f64`.
// local
fn xa_air_rt_f64_static_str_p(s: Val) -> Val {
    al_or(
        xa_air_hex_imm_p(s),
        || {
            let low = string_downcase(s);
            ((low == "inf") || ((low == "+inf") || ((low == "-inf") || (low == "nan"))))
        }
    )
}

/// Push elements of vector `v` onto quote-root worklist `stk` at init-frame slot `slot`.
// local
fn xa_air_rt_qval_push_vec(v: Val, i: Val, slot: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        xa_air_rt_qval_push_vec(v, al_wrap((i - 1)), slot, cons(cons(slot, al_vec_ref(v, i)), stk))
    }
}

/// Push every element of proper list `xs` onto quote-root worklist `stk` at `slot`.
pub fn xa_air_rt_qval_push_elems(xs: Val, slot: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else {
        xa_air_rt_qval_push_elems(tail(xs), slot, cons(cons(slot, head(xs)), stk))
    }
}

/// Push every car and non-nil tail of proper or improper list `xs` onto quote-root worklist `stk` at `slot`,
/// preserving dotted `__xa_vec_lit` / `__xa_map_lit` tails as single values (matching `xa-be-a64-q-list-split`).
// local
fn xa_air_rt_qval_push_list(xs: Val, slot: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if (pairp(xs) &&
        symbolp(head(xs)) &&
        al_truthy(&({
            let hd = head(xs).to_string();
            ((hd == "__xa_vec_lit") || (hd == "__xa_map_lit"))
        }))) {
        cons(cons(slot, xs), stk)
    } else if pairp(xs) {
        xa_air_rt_qval_push_list(tail(xs), slot, cons(cons(slot, head(xs)), stk))
    } else {
        cons(cons(slot, xs), stk)
    }
}

/// Push every key and value of compile-time map `m` onto quote-root worklist `stk` at `slot`.
// local
fn xa_air_rt_qval_push_map(ks: Val, m: Val, slot: Val, stk: Val) -> Val {
    if ks.is_none() {
        stk
    } else {
        let k = head(ks);
        xa_air_rt_qval_push_map(tail(ks), m, slot, cons(cons(slot, k), cons(cons(slot, m.get(k)), stk)))
    }
}

/// Walk quote-root worklist `stk` of `(slot . datum)` pairs, accumulating a 5-bit requirement bitmask:
/// 1=f64 (`rt_b_f64`), 2=bigint (`rt_cstr_to_num`), 4=map (`rt_b_map_from_pairs`),
/// 8=wide-vec (`rt_w2p_alloc_vec_nil`, `rt_rem_slot`), 16=cons (`rt_b_cons`).
// local
fn xa_air_rt_scan_qval_loop(stk: Val, flags: Val) -> Val {
    if stk.is_none() {
        flags
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let slot = head(it);
        let x = tail(it);
        if x.is_none() {
            xa_air_rt_scan_qval_loop(rem, flags)
        } else if f64p(x) {
            xa_air_rt_scan_qval_loop(rem, (flags | 1))
        } else if numberp(x) {
            xa_air_rt_scan_qval_loop(rem, (if al_truthy(&(xa_air_rt_fixnum_fits_p(x))) { flags } else { (flags | 2) }))
        } else if stringp(x) {
            xa_air_rt_scan_qval_loop(rem, flags)
        } else if symbolp(x) {
            xa_air_rt_scan_qval_loop(rem, (if (string_downcase(x.to_string()) == "t") { flags } else { (flags | 128) }))
        } else if mapp(x) {
            xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_map(map_keys(x), x, slot, rem), (flags | 4))
        } else if vecp(x) {
            let n = x.len();
            let staged = (if (n == 0) { true } else { xa_init_qvec_staged_p(slot, n) });
            let slot1 = (if (n == 0) { slot } else { (if al_truthy(&(staged)) { al_wrap((slot + n)) } else { al_wrap((slot + 1)) }) });
            let f1 = (flags | (if al_truthy(&(staged)) { 64 } else { 72 }));
            xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_vec(x, al_wrap((n - 1)), slot1, rem), f1)
        } else if pairp(x) {
            let hd = head(x);
            if (symbolp(hd) && (hd.to_string() == "__xa_map_lit")) {
                xa_air_rt_scan_qval_loop(cons(cons(slot, tail(x)), rem), (flags | 4))
            } else if (symbolp(hd) && (hd.to_string() == "__xa_vec_lit")) {
                let elems = tail(x);
                if (!al_truthy(&(xa_air_proper_list_p(elems)))) {
                    panic!("{}", "Malformed vector literal: improper argument list");
                } else {
                    let n = xa_list_len(elems);
                    let staged = (if (n == 0) { true } else { xa_init_qvec_staged_p(slot, n) });
                    let slot1 = (if (n == 0) { slot } else { (if al_truthy(&(staged)) { al_wrap((slot + n)) } else { al_wrap((slot + 1)) }) });
                    let f1 = (flags | (if al_truthy(&(staged)) { 64 } else { 72 }));
                    xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_elems(elems, slot1, rem), f1)
                }
            } else {
                let s1 = al_wrap((slot + 1));
                xa_air_rt_scan_qval_loop(xa_air_rt_qval_push_list(tail(x), s1, cons(cons(s1, head(x)), rem)), (flags | 16))
            }
        } else {
            xa_air_rt_scan_qval_loop(rem, flags)
        }
    }
}

/// Convert a quote-requirement bitmask `flags` into exact runtime initializer roots onto `acc`.
/// Bit 1 records any float in quotes/data (`rt_f64_box` on both x86-64 and AArch64, or `rt_b_f64` when `f64-p` is
/// explicitly requested); bit 32 records a static IEEE-754 float datum (`inf`/`nan`/hex); bit 64 records any vector literal.
pub fn xa_air_rt_qflags_to_roots(flags: Val, f64_p: Val, acc: Val) -> Val {
    let a00 = (if (!((flags & 32) == 0)) { cons("rt_f64_box", acc) } else { acc });
    let a0 = if (!((flags & 1) == 0)) {
        cons((if al_truthy(&(f64_p)) { "rt_b_f64" } else { "rt_f64_box" }), a00)
    } else {
        a00
    };
    let a1 = (if (!((flags & 2) == 0)) { cons("rt_cstr_to_num", a0) } else { a0 });
    let a2 = (if (!((flags & 4) == 0)) { cons("rt_b_map_from_pairs", a1) } else { a1 });
    let a3 = (if (!((flags & 8) == 0)) { cons("rt_w2p_alloc_vec_nil", cons("rt_rem_slot", a2)) } else { a2 });
    let a4 = (if (!((flags & 64) == 0)) { cons("rt_b_vec", a3) } else { a3 });
    let a5 = (if (!((flags & 128) == 0)) { cons("rt_intern_buf", a4) } else { a4 });
    if (!((flags & 16) == 0)) {
        cons("rt_b_cons", a5)
    } else {
        a5
    }
}

/// Accumulate quote-requirement bitmask across `(qid . datum)` entries `quos`.
// local
fn xa_air_rt_scan_quos_flags(quos: Val, flags: Val) -> Val {
    if quos.is_none() {
        flags
    } else {
        xa_air_rt_scan_quos_flags(tail(quos), xa_air_rt_scan_qval_loop(vec![cons(0, tail(head(quos)))], flags))
    }
}

/// Scan `(qid . datum)` quote entries `quos` and prepend only the runtime initializer helpers they actually need.
pub fn xa_air_rt_scan_quos_roots(quos: Val, f64_p: Val, acc: Val) -> Val {
    if quos.is_none() {
        acc
    } else {
        xa_air_rt_qflags_to_roots(xa_air_rt_scan_quos_flags(quos, 0), f64_p, acc)
    }
}

/// Accumulate quote-requirement bitmask across AIR module `(data name kind payload)` entries `ds`.
// local
fn xa_air_rt_scan_mod_data_flags(ds: Val, flags: Val) -> Val {
    if ds.is_none() {
        flags
    } else {
        let d = head(ds);
        let kd = nth(1, d);
        let pl = nth(2, d);
        if (kd == "bigint") {
            xa_air_rt_scan_mod_data_flags(tail(ds), (flags | 2))
        } else if (kd == "symbol") {
            xa_air_rt_scan_mod_data_flags(tail(ds), (if (string_downcase(pl.to_string()) == "t") { flags } else { (flags | 128) }))
        } else if (kd == "f64") {
            let s = (if f64p(pl) { f64_to_str(pl) } else { pl.to_string() });
            xa_air_rt_scan_mod_data_flags(tail(ds), (if al_truthy(&(xa_air_rt_f64_static_str_p(s))) { (flags | 32) } else { (flags | 1) }))
        } else if (kd == "map") {
            xa_air_rt_scan_mod_data_flags(tail(ds), xa_air_rt_scan_qval_loop(vec![cons(0, pl)], (flags | 4)))
        } else if (kd == "pair") {
            xa_air_rt_scan_mod_data_flags(tail(ds), xa_air_rt_scan_qval_loop(vec![cons(0, pl)], (flags | 16)))
        } else if (kd == "vec") {
            xa_air_rt_scan_mod_data_flags(tail(ds), xa_air_rt_scan_qval_loop(vec![cons(0, pl)], (flags | 64)))
        } else {
            xa_air_rt_scan_mod_data_flags(tail(ds), flags)
        }
    }
}

/// Scan AIR module data `ds` and prepend only the runtime initializer helpers required by bigint/f64/quote entries.
pub fn xa_air_rt_scan_mod_data_roots(ds: Val, f64_p: Val, acc: Val) -> Val {
    if ds.is_none() {
        acc
    } else {
        xa_air_rt_qflags_to_roots(xa_air_rt_scan_mod_data_flags(ds, 0), f64_p, acc)
    }
}

/// True when any operand in `ops` is a non-static `imm-f` literal that x86-64 codegen lowers via `rt_b_f64`.
// local
fn xa_air_rt_ops_has_immf_p(ops: Val) -> Val {
    if ops.is_none() {
        None
    } else if al_truthy(&({
        let op = head(ops);
        (
            al_eq(xa_air_v_op_tag(op), sym("imm-f")) &&
            (!al_truthy(&(xa_air_rt_f64_static_str_p(xa_air_v_op_arg1(op).to_string()))))
        )
    })) {
        true
    } else {
        xa_air_rt_ops_has_immf_p(tail(ops))
    }
}

/// True when any instruction in block `insts[i..n)` holds a non-static `imm-f` operand.
// local
fn xa_air_rt_insts_has_immf_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_rt_ops_has_immf_p(xa_air_inst_args(xa_air_v_inst_at(insts, i))))) {
        true
    } else {
        xa_air_rt_insts_has_immf_p(insts, al_wrap((i + 1)), n)
    }
}

/// True when any block in `blks[i..n)` holds a non-static `imm-f` operand.
// local
fn xa_air_rt_blks_has_immf_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&({
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let tm = xa_air_blk_term(blk);
        al_or(
            xa_air_rt_insts_has_immf_p(insts, 0, xa_air_v_ninsts(insts)),
            || (if (!tm.is_none()) { xa_air_rt_ops_has_immf_p(xa_air_term_args(tm)) } else { None })
        )
    })) {
        true
    } else {
        xa_air_rt_blks_has_immf_p(blks, al_wrap((i + 1)), n)
    }
}

/// True when any AIR function in `fns` references a non-static inline `imm-f` operand (needing `rt_b_f64` on x86-64).
pub fn xa_air_rt_scan_fns_immf_p(fns: Val) -> Val {
    if fns.is_none() {
        None
    } else if al_truthy(&({
        let blks = xa_air_fn_blocks(head(fns));
        xa_air_rt_blks_has_immf_p(blks, 0, xa_air_v_nblks(blks))
    })) {
        true
    } else {
        xa_air_rt_scan_fns_immf_p(tail(fns))
    }
}

/// Maps each (entry ...) alias label back to its canonical defining routine name.
pub fn xa_air_rt_shake_collect_entry_names(names: Val, canon: Val, alias_m: Val) -> Val {
    if names.is_none() {
        alias_m
    } else {
        xa_air_rt_shake_collect_entry_names(tail(names), canon, xa_sb_put(head(names).to_string(), canon, alias_m))
    }
}

/// Extracts (entry ...) aliases from a routine's attribute list into the canonical-name alias map.
pub fn xa_air_rt_shake_reg_attr_aliases(attrs: Val, canon: Val, alias_m: Val) -> Val {
    if attrs.is_none() {
        alias_m
    } else {
        let it = head(attrs);
        if (pairp(it) && (head(it).to_string() == "entry")) {
            xa_air_rt_shake_reg_attr_aliases(tail(attrs), canon, xa_air_rt_shake_collect_entry_names(tail(it), canon, alias_m))
        } else {
            xa_air_rt_shake_reg_attr_aliases(tail(attrs), canon, alias_m)
        }
    }
}

/// Enqueues only initializer expressions from let/let* bindings during raw AST dependency scanning.
pub fn xa_air_rt_raw_push_let_inits(bs: Val, stk: Val) -> Val {
    if bs.is_none() {
        stk
    } else {
        let b = head(bs);
        if (pairp(b) && (xa_list_len(b) >= 3)) {
            xa_air_rt_raw_push_let_inits(tail(bs), cons(nth(2, b), stk))
        } else {
            xa_air_rt_raw_push_let_inits(tail(bs), stk)
        }
    }
}

/// Include calls introduced after Alien-S lowering in the raw runtime and template reachability graphs.
// local
fn xa_air_rt_raw_fpx_refs(hd: Val, target: Val, acc: Val) -> Val {
    let refs = (if (hd == "fma") { vec!["rt_fma_soft_f64"] } else { (if (hd == "f32-fma") { vec!["rt_fma_soft_f32"] } else { (if (hd == "fmsub") { vec!["rt_fmsub_soft_f64"] } else { (if (hd == "f32-fmsub") { vec!["rt_fmsub_soft_f32"] } else { (if (hd == "f16-widen") { vec!["rt_f16_to_f32"] } else { (if (hd == "f16-narrow") { vec!["rt_f32_to_f16"] } else { (if (hd == "ffloor") { vec!["rt_soft_f64_floor"] } else { (if (hd == "fceil") { vec!["rt_soft_f64_ceil"] } else { (if (hd == "ftrunc") { vec!["rt_soft_f64_trunc"] } else { (if (hd == "vfma") { vec!["rt_fma_soft_v2f64", "rt_fma_soft_v4f32"] } else { None }) }) }) }) }) }) }) }) }) });
    let chain = (if al_truthy(&(refs)) { xa_air_rt_target_chain(target) } else { None });
    if (al_truthy(&(xa_air_rt_in_list_p("x86-64", chain))) ||
        al_truthy(&(xa_air_rt_in_list_p("wasm32", chain)))) {
        xa_rev_prepend(refs, acc)
    } else {
        acc
    }
}

/// Scans an unlowered Alien-S v2 routine body for callee, data, closure, div-zero, and trap dependencies.
pub fn xa_air_rt_raw_scan_body(stk: Val, target: Val, bclo_tbl: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let form = head(stk);
        let rem = tail(stk);
        if stringp(form) {
            if ((form.len() >= 7) &&
                ((&form[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_clo_")) {
                let h = xa_sb_get(form, bclo_tbl);
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, (if h.is_none() { cons(form, acc) } else { cons(head(tail(h)), cons(form, acc)) }))
            } else {
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
            }
        } else if f64p(form) {
            xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
        } else if (!pairp(form)) {
            xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc)
        } else if al_eq(head(form), sym("xa-lazy-rt")) {
            xa_air_rt_raw_scan_body(xa_obj_wasm_bs(xa_air_rt_w1n_expand_lazy_body(vec![form]), rem), target, bclo_tbl, acc)
        } else if (!al_truthy(&(xa_air_proper_list_p(form)))) {
            xa_air_rt_raw_scan_body(cons(head(form), cons(tail(form), rem)), target, bclo_tbl, acc)
        } else {
            let hd = xa_air_rt_kw_str(head(form));
            let acc_2 = xa_air_rt_raw_fpx_refs(hd, target, acc);
            if (hd == "impl") {
                let branch = xa_air_rt_pick_impl(tail(form), target);
                xa_air_rt_raw_scan_body((if branch.is_none() { rem } else { xa_obj_wasm_bs(branch, rem) }), target, bclo_tbl, acc_2)
            } else if ((hd == "let") || (hd == "let*")) {
                let stk1 = xa_obj_wasm_bs(tail(tail(form)), rem);
                let stk2 = xa_air_rt_raw_push_let_inits(nth(1, form), stk1);
                xa_air_rt_raw_scan_body(stk2, target, bclo_tbl, acc_2)
            } else if (hd == "let-mv") {
                let stk1 = xa_obj_wasm_bs(tail(tail(tail(form))), rem);
                let stk2 = cons(nth(2, form), stk1);
                xa_air_rt_raw_scan_body(stk2, target, bclo_tbl, acc_2)
            } else if ((hd == "call") || (hd == "call-void") || (hd == "call-rt") || (hd == "tailcall")) {
                let nm = xa_air_rt_lbl_str(nth(1, form));
                let stk1 = xa_obj_wasm_bs(tail(tail(form)), rem);
                xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, (if stringp(nm) { cons(nm, acc_2) } else { acc_2 }))
            } else if ((hd == "call-ext") ||
                (hd == "call-ext-raw") ||
                (hd == "call-ext-void") ||
                (hd == "call-ext-raw-void")) {
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(tail(tail(form))), rem), target, bclo_tbl, acc_2)
            } else if ((hd == "call-ext-ty") || (hd == "call-ext-raw-ty")) {
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(tail(tail(tail(form)))), rem), target, bclo_tbl, acc_2)
            } else if ((hd == "sys") || (hd == "sys-void")) {
                let stk1 = xa_obj_wasm_bs(tail(tail(form)), rem);
                if al_truthy(&(xa_air_rt_target_pal_sys_p(target))) {
                    xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, cons(xa_air_rt_sys_pal_name(xa_air_rt_lbl_str(nth(1, form))), acc_2))
                } else {
                    xa_air_rt_raw_scan_body(stk1, target, bclo_tbl, acc_2)
                }
            } else if ((hd == "sym-addr") || (hd == "data") || (hd == "sym")) {
                let nm = xa_air_rt_lbl_str(nth(1, form));
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, (if stringp(nm) { cons(nm, acc_2) } else { acc_2 }))
            } else if ((hd == "call-clo") || (hd == "tailcall-clo")) {
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(form), rem), target, bclo_tbl, cons("rt_call_clo", acc_2))
            } else if ((hd == "sdiv") || (hd == "udiv") || (hd == "srem") || (hd == "urem")) {
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(form), rem), target, bclo_tbl, cons("rt_div_zero", acc_2))
            } else if ((hd == "xa-s-byte-at") ||
                (hd == "xa-s-load-u64") ||
                (hd == "xa-s-byte-put") ||
                (hd == "xa-s-mmio-load") ||
                (hd == "xa-s-mmio-put") ||
                (hd == "xa-s-atomic-load") ||
                (hd == "xa-s-atomic-store") ||
                (hd == "xa-s-atomic-cas") ||
                (hd == "xa-s-atomic-xadd")) {
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(tail(form)), rem), target, bclo_tbl, cons("rt_prim_oob", acc_2))
            } else if ((hd == "xa-s-load-w") || (hd == "xa-s-put-w")) {
                let mode = xa_air_rt_kw_str(nth(3, form));
                let w = nth(1, form);
                let args_rem = tail(tail(tail(tail(form))));
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(args_rem, rem), target, bclo_tbl, if ((mode == "none") && ((hd == "xa-s-load-w") || (w == 8))) {
                    acc_2
                } else {
                    cons("rt_prim_oob", acc_2)
                })
            } else if ((hd == "xa-s-call-leaf") || (hd == "xa-s-call-leaf-sync")) {
                let nm = xa_air_rt_lbl_str(nth(1, form));
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(tail(form)), rem), target, bclo_tbl, (if stringp(nm) { cons(nm, acc_2) } else { acc_2 }))
            } else if (hd == "f") {
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, acc_2)
            } else if (hd == "trap") {
                let kind = xa_air_rt_kw_str(nth(1, form));
                xa_air_rt_raw_scan_body(rem, target, bclo_tbl, cons(
                    if (kind == "user") {
                        (if (xa_list_len(form) == 3) { "rt_err_val" } else { "rt_b_error" })
                    } else {
                        xa_air_rt_trap_label(kind)
                    },
                    acc_2
                ))
            } else {
                xa_air_rt_raw_scan_body(xa_obj_wasm_bs(tail(form), rem), target, bclo_tbl, acc_2)
            }
        }
    }
}

/// Indexes raw merged runtime routines into body, alias, signature, error-root, and label maps in one pass.
pub fn xa_air_rt_raw_build_maps_and_lbls(forms: Val, body_m: Val, alias_m: Val, sigs: Val, err_acc: Val, lbl_m: Val) -> Val {
    if forms.is_none() {
        vec![body_m, alias_m, sigs, err_acc, lbl_m]
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let hdr = xa_air_rt_parse_routine_hdr(f);
            let nm = nth(0, hdr);
            let params = nth(1, hdr);
            let rets = nth(2, hdr);
            let attrs = nth(3, hdr);
            let body = nth(4, hdr);
            let arity = (if al_truthy(&(xa_air_rt_variadic_rt_p(nm))) { -1 } else { xa_list_len(params) });
            let body_m1 = xa_sb_put(nm, body, body_m);
            let alias_m1 = xa_air_rt_shake_reg_attr_aliases(attrs, nm, xa_sb_put(nm, nm, alias_m));
            let sigs1 = xa_sb_put(nm, rets, sigs);
            let err1 = if ((nm.len() >= 7) &&
                    ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_err_") &&
                    (!(nm == "rt_err_val")) &&
                    (!(nm == "rt_err_match_arity")) &&
                    (!(nm == "rt_err_match_fail"))) {
                cons(nm, err_acc)
            } else {
                err_acc
            };
            let lbl_m1 = xa_air_rt_reg_entry_aliases(attrs, arity, xa_sb_put(nm, vec![nm, None, arity], lbl_m));
            xa_air_rt_raw_build_maps_and_lbls(tail(forms), body_m1, alias_m1, sigs1, err1, lbl_m1)
        } else {
            xa_air_rt_raw_build_maps_and_lbls(tail(forms), body_m, alias_m, sigs, err_acc, lbl_m)
        }
    }
}

/// Convenience wrapper returning the body, alias, signature, and error-root maps for raw pre-lowering shaking.
pub fn xa_air_rt_raw_build_maps(forms: Val, body_m: Val, alias_m: Val, sigs: Val, err_acc: Val) -> Val {
    let r = xa_air_rt_raw_build_maps_and_lbls(forms, body_m, alias_m, sigs, err_acc, HashMap::new());
    vec![nth(0, r), nth(1, r), nth(2, r), nth(3, r)]
}

/// Tail worklist helper threading the lazy-expansion table cache across reachable raw routines.
// local
fn xa_air_rt_raw_worklist_loop(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val, cache: Val) -> Val {
    if wl.is_none() {
        visited
    } else {
        let sym_2 = head(wl);
        let rest = tail(wl);
        let ch = (if stringp(sym_2) { xa_sb_get(sym_2, alias_m) } else { None });
        if ch.is_none() {
            xa_air_rt_raw_worklist_loop(rest, visited, alias_m, body_m, target, bclo_tbl, cache)
        } else {
            let cname = tail(ch);
            if (!((xa_sb_get(cname, visited)).is_none())) {
                xa_air_rt_raw_worklist_loop(rest, visited, alias_m, body_m, target, bclo_tbl, cache)
            } else {
                let visited1 = xa_sb_put(cname, true, visited);
                let bh = xa_sb_get(cname, body_m);
                if bh.is_none() {
                    xa_air_rt_raw_worklist_loop(rest, visited1, alias_m, body_m, target, bclo_tbl, cache)
                } else {
                    let bc = xa_air_rt_w1n_expand_lazy_body_cached(tail(bh), cache);
                    let refs = xa_air_rt_raw_scan_body(head(bc), target, bclo_tbl, None);
                    xa_air_rt_raw_worklist_loop(xa_rev_prepend(refs, rest), visited1, alias_m, body_m, target, bclo_tbl, tail(bc))
                }
            }
        }
    }
}

/// Computes transitive reachability directly on raw Alien-S v2 routine bodies before lowering.
pub fn xa_air_rt_raw_worklist(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val) -> Val {
    xa_air_rt_raw_worklist_loop(wl, visited, alias_m, body_m, target, bclo_tbl, None)
}

/// Keeps all static data forms and only the reachable raw routine forms selected by pre-lowering tree shaking.
/// Cached helper for `xa-air-rt-raw-filter-forms`: reuses pre-expanded forms from `exp-m` (when present)
/// and threads a single lazy-expansion table `cache` across all kept routines (O(N), zero per-routine table rebuilds).
pub fn xa_air_rt_raw_filter_forms_cached(forms: Val, visited: Val, exp_m: Val, cache: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) && (xa_air_rt_kw_str(head(f)) == "routine")) {
            let nm = xa_air_rt_routine_name(f);
            if (xa_sb_get(nm, visited)).is_none() {
                xa_air_rt_raw_filter_forms_cached(tail(forms), visited, exp_m, cache, acc)
            } else {
                let lt = xa_air_rt_w1n_form_lazy_tag(f);
                let pre = (if (lt.is_none() || exp_m.is_none()) { None } else { xa_sb_get_val(nm, exp_m) });
                if (!pre.is_none()) {
                    xa_air_rt_raw_filter_forms_cached(tail(forms), visited, exp_m, cache, cons(pre, acc))
                } else if lt.is_none() {
                    xa_air_rt_raw_filter_forms_cached(tail(forms), visited, exp_m, cache, cons(f, acc))
                } else {
                    let ec = xa_air_rt_w1n_expand_lazy_tag_cached(lt, cache);
                    xa_air_rt_raw_filter_forms_cached(tail(forms), visited, exp_m, tail(ec), cons(head(ec), acc))
                }
            }
        } else {
            xa_air_rt_raw_filter_forms_cached(tail(forms), visited, exp_m, cache, cons(f, acc))
        }
    }
}

/// Retains only visited `(routine ...)` forms (expanding lazy bodies with a shared cache) plus all non-routine forms.
pub fn xa_air_rt_raw_filter_forms(forms: Val, visited: Val, acc: Val) -> Val {
    xa_air_rt_raw_filter_forms_cached(forms, visited, None, None, acc)
}

/// Reports whether target lowers runtime impl arms through the static zero-libc chain (legacy static ELF builds).
pub fn xa_air_rt_static_target_p(target: Val) -> Val {
    (!((xa_air_rt_in_list_p("static", xa_air_rt_target_chain(target))).is_none()))
}

/// Maps every label declared by a PAL data form list to t.
pub fn xa_air_rt_pal_data_label_set(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        xa_air_rt_pal_data_label_set(tail(ds), xa_sb_put(nth(1, head(ds)), true, m))
    }
}

/// Returns true when a PAL data label is an FFI diagnostic string (`rt_d_ffi_*`) or FFI table (`rt_d_pow10_16`).
pub fn xa_air_rt_pal_ffi_str_p(nm: Val) -> Val {
    (
        (
            (nm.len() >= 9) &&
            ((&nm[0..9] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_d_ffi_")
        ) ||
        (nm == "rt_d_pow10_16")
    )
}

/// Maps PAL data labels that static x86-64 ELFs drop unconditionally (excluding `rt_d_ffi_*`, gated by `rt_ffi_trap_msg`).
pub fn xa_air_rt_pal_nonffi_label_set(ds: Val, m: Val) -> Val {
    if ds.is_none() {
        m
    } else {
        let nm = nth(1, head(ds));
        xa_air_rt_pal_nonffi_label_set(tail(ds), (if al_truthy(&(xa_air_rt_pal_ffi_str_p(nm))) { m } else { xa_sb_put(nm, true, m) }))
    }
}

/// Drops PAL-only data forms (--lib lifecycle, thread state, Darwin futex table, and unused FFI strings) on static
/// targets; retains `rt_d_ffi_*` error strings when `keep-ffi` is non-nil (static binary uses `ffi-*`/`sys-fd-*-ptr`).
pub fn xa_air_rt_drop_pal_data(forms: Val, pal_m: Val, keep_ffi: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        xa_air_rt_drop_pal_data(tail(forms), pal_m, keep_ffi, if (pairp(f) &&
                (xa_air_rt_kw_str(head(f)) == "data") &&
                pairp(tail(f)) &&
                stringp(nth(1, f)) &&
                al_truthy(&(xa_sb_has_p(nth(1, f), pal_m))) &&
                (!(al_truthy(&(keep_ffi)) && al_truthy(&(xa_air_rt_pal_ffi_str_p(nth(1, f))))))) {
            acc
        } else {
            cons(f, acc)
        })
    }
}

/// Returns the minimal GC, allocation, symbol and core trap routines every shaken raw runtime keeps.
/// Non-core helpers (`rt_b_error`, `rt_arena_*`, `rt_b_string_to_symbol`, `rt_alloc_clo`, `rt_div_zero`,
/// `rt_err_arity_clo`, and dead 1-gen GC helpers) stay reachable only when actually referenced.
pub fn xa_air_rt_shake_core_roots() -> Val {
    vec![
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_gc_run",
        "rt_gc_grow_for",
        "rt_intern_buf",
        "rt_str_alloc",
        "rt_sb_stack_err",
        "rt_prim_oob",
        "rt_fatal_str",
        "rt_restore_heap_regs",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth"
    ]
}

/// Minimal core roots for compact shaken builds: GC, allocation, and symbol interning stay live only when reached.
pub fn xa_air_rt_compact_core_roots() -> Val {
    vec![
        "rt_restore_heap_regs",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_type",
        "rt_sb_stack_err",
        "rt_prim_oob"
    ]
}

/// Compact core roots for non-JIT `--lib` objects: minimal core trap set.
pub fn xa_air_rt_compact_lib_core_roots() -> Val {
    xa_air_rt_compact_core_roots()
}

/// Transitive runtime dependencies of hand-assembled native trampolines for exact reachability worklists.
pub fn xa_air_rt_tramp_deps(key: Val, rest: Val) -> Val {
    if (key == "rt_gc_entry") {
        cons("rt_gc_run", rest)
    } else if (key == "rt_b_xa_try") {
        cons(
            "rt_intern_buf",
            cons(
                "rt_b_vec",
                cons(
                    "rt_arena_unwind_to",
                    cons("rt_err_catch_depth", cons("rt_fatal_str", cons("rt_call_clo", rest)))
                )
            )
        )
    } else if ((key == "rt_unwind_return") || (key == "rt_bad_ret")) {
        cons("rt_err_catch_depth", cons("rt_arena_unwind_to", cons("rt_fatal_str", rest)))
    } else if (key == "rt_catch_barrier") {
        cons("rt_err_catch_depth", cons("rt_arena_unwind_to", cons("rt_fatal_str", rest)))
    } else if ((key == "rt_tail_guard") || (key == "rt_tail_guard_chk")) {
        cons("rt_err_i64_val", cons("rt_err_type", rest))
    } else if (key == "rt_call_clo") {
        cons("rt_err_notfn", cons("rt_err_arity_clo", cons("rt_err_arity", rest)))
    } else if (key == "rt_call_clo_vec") {
        cons(
            "rt_err_notfn",
            cons(
                "rt_err_type",
                cons("rt_err_not_vec", cons("rt_err_arity_clo", cons("rt_prim_oob", cons("rt_sb_stack_err", rest))))
            )
        )
    } else if (key == "rt_jit_invoke_tramp") {
        cons("rt_err_arity", rest)
    } else {
        rest
    }
}

/// A stock static ELF without a JIT host cannot populate the JIT chain. Bind the same ABI names
/// to the small diagnostic and no-op alternatives without retaining their unreachable JIT bodies.
pub fn xa_air_rt_standalone_jit_alts() -> Val {
    vec![
        cons("rt_b_xa_jit_call", "rt_aot_jit_call"),
        cons("rt_w2s_jit_cli_exec", "rt_aot_jit_cli_exec"),
        cons("rt_w2s_unwind_try_jit", "rt_aot_jit_unwind")
    ]
}

/// Unconditional non-JIT sandbox-mode-2 aliases: in any non-JIT binary TC[320] can never enter sandbox mode 1 or 2,
/// so sandbox-only fuel charges, cap checks, JIT-eval memo cleanup and `*_sb` slow paths are provably unreachable.
// local
fn xa_air_rt_parse_pairs(s: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let sp = string_find(s, " ", i);
        let end = (if (sp < 0) { n } else { sp });
        let co = string_find(s, ":", i);
        xa_air_rt_parse_pairs(s, al_wrap((end + 1)), n, cons(
            cons(
                (&s[i..co] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&s[al_wrap((co + 1))..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            ),
            acc
        ))
    }
}

pub fn xa_air_rt_nonjit_sb_alts() -> Val {
    let s = "rt_w2s_jev_memo_end:rt_aot_jit_unwind rt_w1d_sb_charge:rt_aot_jit_unwind rt_w1n_sb_charge:rt_aot_jit_unwind rt_sb_charge:rt_aot_jit_unwind rt_w1d_sb_fuel_chk:rt_aot_jit_unwind rt_w1s_chk_cap:rt_aot_jit_unwind rt_w1d_key_cmp_charge:rt_aot_jit_unwind rt_w1s_sb_charge_evac:rt_aot_jit_unwind rt_w1s_sb_gc_entry:rt_w1s_gc_entry_nosb rt_w1d_hnode_eq_sb:rt_err_type rt_w1d_hnode_no_nan_sb:rt_err_type rt_w1d_string_join_sb:rt_err_type rt_w1d_substring_sb:rt_err_type rt_w1d_str_append2_sb:rt_err_type rt_w1d_nth_sb:rt_err_type rt_w1d_length_sb:rt_err_type rt_w1d_hash_bytes_sb:rt_err_type rt_w2p_sb_sym_cap:rt_err_type rt_w1s_fatal_sb_mem:rt_err_type rt_w1n_fatal_sb_mem:rt_err_type rt_sandbox_mem_err:rt_err_type rt_sandbox_fuel_err:rt_err_type ";
    xa_air_rt_parse_pairs(s, 0, s.len(), None)
}

/// Compact no-par alternatives for `--lib` objects that never spawn actors, nodes, futures or work-steal pool jobs.
pub fn xa_air_rt_compact_nopar_alts() -> Val {
    vec![
        cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"),
        cons("rt_lib_stop_threads", "rt_lib_stop_threads_nopar"),
        cons("rt_lib_actor_detach", "rt_lib_actor_detach_nopar"),
        cons("rt_w1s_acr_arena_unspill", "rt_lib_stop_threads_nopar")
    ]
}

/// Closed-world static-ELF aliases when user code has zero floats and no export can accept a float (`--args` may still
/// parse a float literal via `rt_f64_parse_str_diet`, so `rt_f64_parse_str` and `rt_f64_box` stay live).
pub fn xa_air_rt_no_flt_except_parse_alts() -> Val {
    let s = "rt_w1d_has_nan:rt_lib_stop_threads_nopar rt_w1d_eq_self_kind:rt_lib_stop_threads_nopar rt_b_f64_to_str:rt_lib_stop_threads_nopar rt_f64_to_str_raw:rt_lib_stop_threads_nopar rt_ryu_format:rt_lib_stop_threads_nopar rt_b_f64_add:rt_lib_stop_threads_nopar rt_b_f64_sub:rt_lib_stop_threads_nopar rt_b_f64_mul:rt_lib_stop_threads_nopar rt_b_f64_div:rt_lib_stop_threads_nopar rt_b_f64_to_int:rt_lib_stop_threads_nopar rt_b_f64_i64:rt_lib_stop_threads_nopar rt_f64_from_i64_u:rt_lib_stop_threads_nopar rt_w1d_cmp_f64:rt_lib_stop_threads_nopar rt_w1d_has_nan_eq:rt_lib_abi_version rt_w1d_eq_self_fast:rt_lib_abi_version rt_w1d_hnode_no_nan:rt_lib_abi_version ";
    xa_air_rt_parse_pairs(s, 0, s.len(), None)
}

/// Closed-world static-ELF aliases for programs with no reachable floats (`!flt-p`), bound to exclusive static-only
/// 3-6 B targets (`rt_lib_stop_threads_nopar` returning 0, `rt_lib_abi_version` returning 1) for AArch64 stub safety.
// local
fn xa_air_rt_no_flt_elf_alts() -> Val {
    cons(
        cons("rt_b_f64", "rt_lib_stop_threads_nopar"),
        cons(
            cons("rt_f64_parse_str", "rt_lib_stop_threads_nopar"),
            cons(cons("rt_f64_box", "rt_lib_stop_threads_nopar"), xa_air_rt_no_flt_except_parse_alts())
        )
    )
}

/// Closed-world static-ELF aliases for programs with no reachable `future`/`force` (`!fut-p`).
// local
fn xa_air_rt_no_fut_elf_alts() -> Val {
    vec![
        cons("rt_w1s_fut_weak_sweep", "rt_lib_actor_detach_nopar"),
        cons("rt_w1s_fut_weak_release_all", "rt_lib_actor_detach_nopar"),
        cons("rt_w2p_fut_drain_dead", "rt_lib_actor_detach_nopar"),
        cons("rt_w2p_fut_gc_pressure", "rt_lib_actor_detach_nopar"),
        cons("rt_w2p_fut_release_blk", "rt_lib_actor_detach_nopar"),
        cons("rt_w1s_fut_weak_unmap_tab", "rt_lib_actor_detach_nopar"),
        cons("rt_pool_exec_future", "rt_lib_actor_detach_nopar"),
        cons("rt_w1s_fut_weak_reg", "rt_lib_actor_detach_nopar")
    ]
}

/// Closed-world static-ELF aliases for programs with no reachable with-arena entry or parallel tasks.
pub fn xa_air_rt_no_arena_elf_alts() -> Val {
    vec![
        cons("rt_arena_unwind_to", "rt_pal_futex_table_destroy"),
        cons("rt_arena_unwind_to_depth", "rt_pal_futex_table_destroy"),
        cons("rt_w1s_sync_arenas", "rt_pal_futex_table_destroy"),
        cons("rt_w1s_arena_grow", "rt_pal_futex_table_init")
    ]
}

/// Closed-world static-ELF aliases for minimal programs with no arenas, vectors, or file writes.
// local
fn xa_air_rt_cli_min_elf_alts() -> Val {
    cons(
        cons("rt_b_vec", "rt_pal_futex_table_init"),
        cons(cons("rt_w1s_file_str_storage", "rt_pal_futex_table_init"), xa_air_rt_no_arena_elf_alts())
    )
}

/// Closed-world static-ELF subtype and pool-kind aliases, each family bound to its own exclusive 3-6 B target.
// local
fn xa_air_rt_sub_elf_alts() -> Val {
    let s = "rt_b_f64_vec_set:rt_lib_free_perm_slabs rt_b_f64_vec_ref:rt_lib_free_perm_slabs rt_b_f64_vec_len:rt_lib_free_perm_slabs rt_b_f32_vec_set:rt_lib_release_msgs rt_b_f32_vec_ref:rt_lib_release_msgs rt_b_f32_vec_len:rt_lib_release_msgs rt_b_i64_vec_set:rt_lib_free_orphans_raw rt_b_i64_vec_ref:rt_lib_free_orphans_raw rt_b_i64_vec_len:rt_lib_free_orphans_raw rt_b_i32_vec_set:rt_lib_wake_actors rt_b_i32_vec_ref:rt_lib_wake_actors rt_b_i32_vec_len:rt_lib_wake_actors rt_b_u8_vec_set:rt_lib_evict_handshakes rt_b_u8_vec_ref:rt_lib_evict_handshakes rt_b_u8_vec_len:rt_lib_evict_handshakes rt_b_slice_ref:rt_lib_reap_all rt_b_slice_to_string:rt_lib_reap_all rt_b_slice_to_symbol:rt_lib_reap_all rt_w1d_raws_at:rt_lib_stop_pool rt_w1d_eq_cross_struct:rt_lib_stop_pool rt_b_pvec_get:rt_lib_thr_key_set rt_b_pvec_set:rt_lib_thr_key_set rt_b_pvec_len:rt_lib_thr_key_set rt_w1d_map_put_unchecked:rt_lib_thr_key_clear rt_w1d_hnode_eq:rt_lib_thr_key_clear rt_w1d_hash_hnode:rt_lib_thr_key_clear rt_w2p_pfold_chunk_entry:rt_lib_attach_tc rt_w2p_pmap_chunk_entry:rt_lib_thread_detach ";
    xa_air_rt_parse_pairs(s, 0, s.len(), None)
}

/// Zero-stub standalone ELF aliases resolved directly to their alternative routine addresses on x86-64 (or via
/// branch stubs on AArch64) when parallelism, compile-daemon hooks, `apply`, sandbox paths, or unused subtypes are absent.
pub fn xa_air_rt_zero_stub_alts() -> Val {
    let s = "rt_sb_unlock_locks:rt_sb_unlock_locks_nopar rt_w1s_acr_arena_unspill:rt_lib_stop_threads_nopar rt_ffi_slab_shutdown:rt_lib_stop_threads_nopar rt_ffi_slab_free:rt_ffi_slab_free_none rt_cli_run_comp_daemon:rt_cli_no_comp_daemon rt_apply_list:rt_apply_list_zero rt_apply_list:rt_apply_list_plain rt_fatal_str:rt_fatal_str_plain rt_intern_buf:rt_intern_t_only rt_intern_buf:rt_st_intern_buf_ptr rt_intern_buf_ptr:rt_st_intern_buf_ptr rt_b_string_to_symbol:rt_st_string_to_symbol rt_w1s_gc_sweep_syms_2gen:rt_freeze_noop rt_w1s_gc_scan_major_loop_sbin:rt_w1s_gc_scan_major_loop_sbin_diet rt_w1n_fmt_u64_long:rt_w1n_fmt_u64_long_diet rt_f64_parse_str:rt_f64_parse_str_diet rt_ryu_format:rt_w1n_ryu_diet rt_w2p_poa_drop:rt_lib_stop_threads_nopar rt_w2p_sbin_drop:rt_w1s_los_drop rt_w2p_sbin_release_all_tc:rt_w1s_los_release_all_tc rt_ext_bytes_prescan_no_host:rt_pal_futex_table_destroy rt_ext_bytes_prescan_no_host_chk:rt_lib_stop_threads_nopar rt_w1d_eq_rec_pack:rt_lib_stop_threads_nopar rt_w1d_hash_d_pack:rt_lib_stop_threads_nopar rt_w1d_key_cmp_pack:rt_lib_stop_threads_nopar rt_w1d_fmt_cold:rt_w1d_fmt_obj_str rt_w1s_helper_spawn:rt_lib_stop_threads_nopar rt_w1s_compile_run_p:rt_lib_stop_threads_nopar rt_w1s_helper_reap:rt_pal_futex_table_destroy rt_w1s_helper_reap:rt_aot_jit_unwind rt_w1s_prefault_nursery:rt_freeze_noop rt_w1s_prefault_init:rt_aot_jit_unwind rt_w1s_nursery_grow_pf:rt_aot_jit_unwind rt_w1s_exit_detach:rt_freeze_noop rt_err_i64_msg:rt_err_type rt_freeze_const_globals:rt_freeze_soft_init rt_freeze_const_globals:rt_freeze_noop rt_print_profile:rt_print_profile_empty rt_cli_emit_result:rt_cli_emit_result_scalar rt_cli_emit_result:rt_cli_emit_result_nopair rt_b_parse_lisp:rt_cli_parse_zero_args rt_b_parse_lisp:rt_cli_parse_zero_args_cstr rt_cli_args_list:rt_cli_noop_id rt_b_reverse:rt_cli_noop_id rt_w1s_str_from_cstr:rt_cli_noop_id rt_cli_run_repl:rt_err_arity rt_cli_file_arg:rt_err_arity rt_cli_aln_file_arg:rt_err_arity rt_cli_aln_manifest:rt_err_arity rt_cstr_to_num:rt_err_arity rt_b_string_to_number:rt_err_arity rt_b_cons:rt_err_arity rt_b_car:rt_err_arity rt_b_cdr:rt_err_arity rt_err_arity_clo:rt_err_arity ";
    xa_append_fast(
        xa_air_rt_parse_pairs(s, 0, s.len(), None),
        xa_append_fast(
            xa_air_rt_nonjit_sb_alts(),
            xa_append_fast(
                xa_air_rt_no_flt_elf_alts(),
                xa_append_fast(
                    xa_air_rt_no_fut_elf_alts(),
                    xa_append_fast(xa_air_rt_sub_elf_alts(), xa_air_rt_cli_min_elf_alts())
                )
            )
        )
    )
}

/// True when any runtime symbol reference can invoke variadic `apply` (`rt_b_apply` / `rt_apply_tp`).
pub fn xa_air_rt_refs_use_apply_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&({
        let nm = head(refs);
        (
            stringp(nm) &&
            (
                (nm == "rt_b_apply") ||
                ((nm == "rt_apply_tp") || ((nm == "rt_clo_apply") || (nm == "rt_w1s_apply")))
            )
        )
    })) {
        true
    } else {
        xa_air_rt_refs_use_apply_p(tail(refs))
    }
}

/// True when substring `pat` occurs anywhere in string `s`.
// local
fn xa_air_rt_diet_has_sub_p(s: Val, pat: Val) -> Val {
    (string_find(s, pat, 0) >= 0)
}

/// Accumulate lower 8 capability bits (flt, fut, f64v, f32v, i64v, i32v, u8v, slice) for symbol `nm`.
// local
fn xa_air_rt_diet_ref_bits_lo(nm: Val, bits: Val) -> Val {
    let b0 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f64"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f32"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f16"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "ryu"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "parse_lisp"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "json"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "raws"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "adc_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "beam_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "rng_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "code_rows"))) ||
            (nm == "rt_b_i64_vec_hash_sum") ||
            (nm == "rt_b_i64_vec_radix_part8")) {
        (bits | 1)
    } else {
        bits
    };
    let b1 = if (al_truthy(&(string_eq_at(nm, 0, "rt_b_future"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_b_force"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_clo_future"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_clo_force"))) ||
            (nm == "rt_acr_future") ||
            (nm == "rt_acr_force") ||
            (nm == "rt_pool_exec_future")) {
        (b0 | 2)
    } else {
        b0
    };
    let b2 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f64_vec"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f64v"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "adc_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "beam_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "code_rows"))) ||
            (nm == "rt_b_i64_vec_hash_sum") ||
            (nm == "rt_b_i64_vec_radix_part8")) {
        (b1 | 4)
    } else {
        b1
    };
    let b3 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f32_vec"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f32v"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "beam_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "rng_")))) {
        (b2 | 8)
    } else {
        b2
    };
    let b4 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "i64_vec"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "i64v"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "ecc_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "pq_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "pqmul"))) ||
            (nm == "rt_b_i32_vec_hist")) {
        (b3 | 16)
    } else {
        b3
    };
    let b5 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "i32_vec"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "i32v"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "beam_"))) ||
            (nm == "rt_b_f64_vec_filter_sel")) {
        (b4 | 32)
    } else {
        b4
    };
    let b6 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "u8_vec"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "u8v"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "u8_copy"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "u8_fill"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "u8_set"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "beam_"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "code_rows"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "pread_u8"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "mmap_read_u8"))) ||
            (nm == "rt_b_f64_vec_mask_filter") ||
            (nm == "rt_b_i32_vec_mask_range") ||
            (nm == "rt_b_i64_vec_count_distinct_sel") ||
            (nm == "rt_b_i64_vec_hash_sum") ||
            (nm == "rt_b_sys_fd_read_bytes") ||
            (nm == "rt_ffi_read_bytes") ||
            al_truthy(&(string_eq_at(nm, 0, "rt_b_r5_"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_fbip_r5_")))) {
        (b5 | 64)
    } else {
        b5
    };
    if al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "slice"))) {
        (b6 | 128)
    } else {
        b6
    }
}

/// True when `rtn` is the multiplexed R5 builtin entrypoint eligible for per-codec specialization.
// local
fn xa_air_r5sp_target_p(rtn: Val) -> Val {
    ((rtn == "rt_b_u8_vec_png_unfilter_row") || (rtn == "rt_fbip_u8_vec_png_unfilter_row"))
}

/// Quick check whether any instruction or terminator in block `blk` calls the multiplexed R5 entrypoint.
// local
fn xa_air_r5sp_blk_has_p(insts: Val, i: Val, n: Val, tm: Val) -> Val {
    if (i >= n) {
        let top = xa_air_term_op(tm);
        let targs = xa_air_term_args(tm);
        if ((if stringp(top) { top } else { top.to_string() }) == "tailcall.rt") {
            (if pairp(targs) { xa_air_r5sp_target_p(xa_air_v_callee_name(targs)) } else { None })
        } else {
            None
        }
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_inst_op(ins);
        let args = xa_air_inst_args(ins);
        if (((if stringp(op) { op } else { op.to_string() }) == "call.rt") &&
            pairp(args) &&
            al_truthy(&(xa_air_r5sp_target_p(xa_air_v_callee_name(args))))) {
            true
        } else {
            xa_air_r5sp_blk_has_p(insts, al_wrap((i + 1)), n, tm)
        }
    }
}

/// Quick check whether any block in `blocks` calls the multiplexed R5 entrypoint.
// local
fn xa_air_r5sp_blks_has_p(blocks: Val, i: Val, nb: Val) -> Val {
    if (i >= nb) {
        None
    } else {
        let blk = al_vec_ref(blocks, i);
        if al_truthy(&(xa_air_r5sp_blk_has_p(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), xa_air_blk_term(blk)))) {
            true
        } else {
            xa_air_r5sp_blks_has_p(blocks, al_wrap((i + 1)), nb)
        }
    }
}

/// Quick module-level check whether any function in `fns` calls the multiplexed R5 entrypoint.
// local
fn xa_air_r5sp_mod_has_p(fns: Val) -> Val {
    if fns.is_none() {
        None
    } else if al_truthy(&(xa_air_r5sp_blks_has_p(xa_air_fn_blocks(head(fns)), 0, xa_air_fn_blocks(head(fns)).len()))) {
        true
    } else {
        xa_air_r5sp_mod_has_p(tail(fns))
    }
}

/// Resolve an AIR-L i64 operand to a constant integer from `imm-i` or `ci64-m`, else nil.
// local
fn xa_air_r5sp_i64(opnd: Val, ci64_m: Val) -> Val {
    if (!pairp(opnd)) {
        None
    } else if al_eq(head(opnd), sym("imm-i")) {
        cons(true, nth(1, opnd))
    } else if al_eq(head(opnd), sym("var")) {
        ci64_m.get(nth(1, opnd))
    } else {
        None
    }
}

/// Resolve an AIR-L val operand to a known constant fixnum `(t . K)` from `cfix-m`, else nil.
// local
fn xa_air_r5sp_cfix(opnd: Val, cfix_m: Val) -> Val {
    if (pairp(opnd) && al_eq(head(opnd), sym("var"))) {
        cfix_m.get(nth(1, opnd))
    } else {
        None
    }
}

/// True when an AIR-L val operand is proven to be a fixnum in `0..6`.
// local
fn xa_air_r5sp_in06_p(opnd: Val, in06_m: Val) -> Val {
    (pairp(opnd) && (al_eq(head(opnd), sym("var")) && (!((in06_m.get(nth(1, opnd))).is_none()))))
}

/// Propagate `ci64-m`, `cfix-m`, and `in06-m` across one block's instructions.
// local
fn xa_air_r5sp_scan_insts(insts: Val, i: Val, n: Val, ret06_m: Val, ci64: Val, cfix: Val, in06: Val, chg: Val) -> Val {
    if (i >= n) {
        vec![ci64, cfix, in06, chg]
    } else {
        let ins = al_vec_ref(insts, i);
        let dsts = xa_air_inst_dsts(ins);
        if (dsts.is_none() || (!tail(dsts).is_none())) {
            xa_air_r5sp_scan_insts(insts, al_wrap((i + 1)), n, ret06_m, ci64, cfix, in06, chg)
        } else {
            let dn = head(head(dsts));
            let op0 = xa_air_inst_op(ins);
            let op = (if stringp(op0) { op0 } else { op0.to_string() });
            let args = xa_air_inst_args(ins);
            let r = (if ((op == "h.const") && pairp(args)) { {
                let a0 = nth(0, args);
                if (pairp(a0) && al_eq(head(a0), sym("imm-i")) && al_truthy(&(xa_air_l_fixnum_fits(nth(1, a0))))) {
                    let k = nth(1, a0);
                    let c2 = cfix.get(dn).is_none();
                    let c3 = ((k >= 0) && ((k <= 6) && in06.get(dn).is_none()));
                    vec![
                        ci64,
                        (if al_truthy(&(c2)) { map_put(cfix, dn, cons(true, k)) } else { cfix }),
                        (if al_truthy(&(c3)) { map_put(in06, dn, true) } else { in06 }),
                        (if al_truthy(&(chg)) { chg } else { (if al_truthy(&(c2)) { c2 } else { c3 }) })
                    ]
                } else {
                    vec![ci64, cfix, in06, chg]
                }
            } } else { (if ((op == "l.const") || (op == "l.mov")) { {
                let a0 = (if pairp(args) { nth(0, args) } else { None });
                let iv = xa_air_r5sp_i64(a0, ci64);
                let fv = xa_air_r5sp_cfix(a0, cfix);
                let i06 = xa_air_r5sp_in06_p(a0, in06);
                let c1 = ((!iv.is_none()) && ci64.get(dn).is_none());
                let c2 = ((!fv.is_none()) && cfix.get(dn).is_none());
                let c3 = (if al_truthy(&(i06)) { in06.get(dn).is_none() } else { None });
                vec![
                    (if al_truthy(&(c1)) { map_put(ci64, dn, iv) } else { ci64 }),
                    (if al_truthy(&(c2)) { map_put(cfix, dn, fv) } else { cfix }),
                    (if al_truthy(&(c3)) { map_put(in06, dn, true) } else { in06 }),
                    if al_truthy(&(chg)) {
                        chg
                    } else {
                        (if al_truthy(&(c1)) { c1 } else { (if al_truthy(&(c2)) { c2 } else { c3 }) })
                    }
                ]
            } } else { (if ((op == "l.shl") && pairp(args) && pairp(tail(args))) { {
                let av = xa_air_r5sp_i64(nth(0, args), ci64);
                let bv = xa_air_r5sp_i64(nth(1, args), ci64);
                let ok = (
                    (!av.is_none()) &&
                    (
                        (!bv.is_none()) &&
                        (
                            (tail(bv) == 3) &&
                            ((tail(av) >= -1000000) && ((tail(av) <= 1000000) && ci64.get(dn).is_none()))
                        )
                    )
                );
                vec![
                    (if al_truthy(&(ok)) { map_put(ci64, dn, cons(true, (tail(av) * 8))) } else { ci64 }),
                    cfix,
                    in06,
                    (if al_truthy(&(chg)) { chg } else { ok })
                ]
            } } else { (if ((op == "l.fix.word") && pairp(args)) { {
                let wv = xa_air_r5sp_i64(nth(0, args), ci64);
                if ((!wv.is_none()) && al_truthy(&(xa_air_l_fixnum_fits(tail(wv)))) && ((tail(wv) & 7) == 0)) {
                    let k = (tail(wv) >> 3);
                    let c2 = cfix.get(dn).is_none();
                    let c3 = ((k >= 0) && ((k <= 6) && in06.get(dn).is_none()));
                    vec![
                        ci64,
                        (if al_truthy(&(c2)) { map_put(cfix, dn, cons(true, k)) } else { cfix }),
                        (if al_truthy(&(c3)) { map_put(in06, dn, true) } else { in06 }),
                        (if al_truthy(&(chg)) { chg } else { (if al_truthy(&(c2)) { c2 } else { c3 }) })
                    ]
                } else {
                    vec![ci64, cfix, in06, chg]
                }
            } } else { (if ((op == "select") && pairp(args) && pairp(tail(args)) && pairp(tail(tail(args)))) { {
                let a1 = nth(1, args);
                let a2 = nth(2, args);
                let f1 = xa_air_r5sp_cfix(a1, cfix);
                let f2 = xa_air_r5sp_cfix(a2, cfix);
                let c2 = ((!f1.is_none()) && ((!f2.is_none()) && ((tail(f1) == tail(f2)) && cfix.get(dn).is_none())));
                let c3 = if al_truthy(&(xa_air_r5sp_in06_p(a1, in06))) {
                    (if al_truthy(&(xa_air_r5sp_in06_p(a2, in06))) { in06.get(dn).is_none() } else { None })
                } else {
                    None
                };
                vec![
                    ci64,
                    (if al_truthy(&(c2)) { map_put(cfix, dn, f1) } else { cfix }),
                    (if al_truthy(&(c3)) { map_put(in06, dn, true) } else { in06 }),
                    (if al_truthy(&(chg)) { chg } else { (if al_truthy(&(c2)) { c2 } else { c3 }) })
                ]
            } } else { (if ((op == "call") && pairp(args)) { {
                let cn = xa_air_v_callee_name(args);
                let c3 = ((!ret06_m.get(cn).is_none()) && in06.get(dn).is_none());
                vec![
                    ci64,
                    cfix,
                    (if al_truthy(&(c3)) { map_put(in06, dn, true) } else { in06 }),
                    (if al_truthy(&(chg)) { chg } else { c3 })
                ]
            } } else { vec![ci64, cfix, in06, chg] }) }) }) }) }) });
            xa_air_r5sp_scan_insts(insts, al_wrap((i + 1)), n, ret06_m, nth(0, r), nth(1, r), nth(2, r), nth(3, r))
        }
    }
}

/// Propagate `ci64-m`, `cfix-m`, and `in06-m` across all blocks in `blocks`.
// local
fn xa_air_r5sp_scan_blks(blocks: Val, i: Val, nb: Val, ret06_m: Val, ci64: Val, cfix: Val, in06: Val, chg: Val) -> Val {
    if (i >= nb) {
        vec![ci64, cfix, in06, chg]
    } else {
        let blk = al_vec_ref(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let r = xa_air_r5sp_scan_insts(insts, 0, insts.len(), ret06_m, ci64, cfix, in06, chg);
        xa_air_r5sp_scan_blks(blocks, al_wrap((i + 1)), nb, ret06_m, nth(0, r), nth(1, r), nth(2, r), nth(3, r))
    }
}

/// Record one `blk-ref`'s edge arguments into `edges-m` keyed by target block name.
// local
fn xa_air_r5sp_add_bref(bref: Val, edges_m: Val) -> Val {
    if (pairp(bref) && al_eq(head(bref), sym("blk-ref"))) {
        let tgt = nth(1, bref);
        let eargs = nth(2, bref);
        map_put(edges_m, tgt, cons(eargs, edges_m.get(tgt)))
    } else {
        edges_m
    }
}

/// Collect all `blk-ref` and `sw-arm` edge argument lists from terminator operand list `args`.
// local
fn xa_air_r5sp_term_edges(args: Val, edges_m: Val) -> Val {
    if args.is_none() {
        edges_m
    } else {
        let op = head(args);
        if (pairp(op) && al_eq(head(op), sym("blk-ref"))) {
            xa_air_r5sp_term_edges(tail(args), xa_air_r5sp_add_bref(op, edges_m))
        } else if (pairp(op) && al_eq(head(op), sym("sw-arm"))) {
            xa_air_r5sp_term_edges(tail(args), xa_air_r5sp_add_bref(nth(2, op), edges_m))
        } else {
            xa_air_r5sp_term_edges(tail(args), edges_m)
        }
    }
}

/// Build incoming-edge map `block-name -> list of arg-lists` over all blocks in `blocks`.
// local
fn xa_air_r5sp_collect_edges(blocks: Val, i: Val, nb: Val, edges_m: Val) -> Val {
    if (i >= nb) {
        edges_m
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, i));
        xa_air_r5sp_collect_edges(blocks, al_wrap((i + 1)), nb, xa_air_r5sp_term_edges(xa_air_term_args(tm), edges_m))
    }
}

/// Return `(cons all-in06? common-cfix-or-nil)` across every incoming edge at param index `pidx`.
// local
fn xa_air_r5sp_edge_join(edges: Val, pidx: Val, cfix: Val, in06: Val, all06: Val, seen_cf: Val, cf_ok: Val, cf_val: Val) -> Val {
    if edges.is_none() {
        cons(all06, (if (al_truthy(&(seen_cf)) && al_truthy(&(cf_ok))) { cf_val } else { None }))
    } else {
        let ea = head(edges);
        let opnd = (if (pidx < xa_list_len(ea)) { nth(pidx, ea) } else { None });
        let ok06 = (if al_truthy(&(all06)) { xa_air_r5sp_in06_p(opnd, in06) } else { None });
        let fv = (if al_truthy(&(cf_ok)) { xa_air_r5sp_cfix(opnd, cfix) } else { None });
        if fv.is_none() {
            xa_air_r5sp_edge_join(tail(edges), pidx, cfix, in06, ok06, seen_cf, None, None)
        } else if (!al_truthy(&(seen_cf))) {
            xa_air_r5sp_edge_join(tail(edges), pidx, cfix, in06, ok06, true, true, fv)
        } else if (tail(fv) == tail(cf_val)) {
            xa_air_r5sp_edge_join(tail(edges), pidx, cfix, in06, ok06, true, true, cf_val)
        } else {
            xa_air_r5sp_edge_join(tail(edges), pidx, cfix, in06, ok06, true, None, None)
        }
    }
}

/// Propagate `cfix` and `in06` into one non-entry, non-handler block's parameters.
// local
fn xa_air_r5sp_prop_params(ps: Val, pidx: Val, edges: Val, cfix: Val, in06: Val, chg: Val) -> Val {
    if ps.is_none() {
        vec![cfix, in06, chg]
    } else {
        let pn = head(head(ps));
        let jr = xa_air_r5sp_edge_join(edges, pidx, cfix, in06, true, None, true, None);
        let c3 = (if al_truthy(&(head(jr))) { in06.get(pn).is_none() } else { None });
        let c2 = ((!tail(jr).is_none()) && cfix.get(pn).is_none());
        xa_air_r5sp_prop_params(tail(ps), al_wrap((pidx + 1)), edges, (if al_truthy(&(c2)) { map_put(cfix, pn, tail(jr)) } else { cfix }), (if al_truthy(&(c3)) { map_put(in06, pn, true) } else { in06 }), (if al_truthy(&(chg)) { chg } else { (if al_truthy(&(c2)) { c2 } else { c3 }) }))
    }
}

/// Propagate `cfix` and `in06` into all non-entry block params across `blocks`.
// local
fn xa_air_r5sp_prop_blks(blocks: Val, i: Val, nb: Val, edges_m: Val, cfix: Val, in06: Val, chg: Val) -> Val {
    if (i >= nb) {
        vec![cfix, in06, chg]
    } else {
        let blk = al_vec_ref(blocks, i);
        let ps = xa_air_blk_params(blk);
        let bn = xa_air_blk_name(blk);
        let edges = if (pairp(ps) && (!(al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))))) {
            edges_m.get(bn)
        } else {
            None
        };
        if edges.is_none() {
            xa_air_r5sp_prop_blks(blocks, al_wrap((i + 1)), nb, edges_m, cfix, in06, chg)
        } else {
            let r = xa_air_r5sp_prop_params(ps, 0, edges, cfix, in06, chg);
            xa_air_r5sp_prop_blks(blocks, al_wrap((i + 1)), nb, edges_m, nth(0, r), nth(1, r), nth(2, r))
        }
    }
}

/// Run bounded fixpoint (up to 4 rounds) computing `(cons cfix-m in06-m)` for function `fn`.
// local
fn xa_air_r5sp_fixpt(blocks: Val, nb: Val, edges_m: Val, ret06_m: Val, ci64: Val, cfix: Val, in06: Val, rem: Val) -> Val {
    let r1 = xa_air_r5sp_scan_blks(blocks, 0, nb, ret06_m, ci64, cfix, in06, None);
    let r2 = xa_air_r5sp_prop_blks(blocks, 1, nb, edges_m, nth(1, r1), nth(2, r1), nth(3, r1));
    if ((rem <= 1) || (!(al_truthy(&(nth(2, r2)))))) {
        cons(nth(0, r2), nth(1, r2))
    } else {
        xa_air_r5sp_fixpt(blocks, nb, edges_m, ret06_m, nth(0, r1), nth(0, r2), nth(1, r2), al_wrap((rem - 1)))
    }
}

/// Analyze one function returning `(cons cfix-m in06-m)`.
// local
fn xa_air_r5sp_analyze_fn(fn_: Val, ret06_m: Val) -> Val {
    let blocks = xa_air_fn_blocks(fn_);
    let nb = blocks.len();
    let edges_m = xa_air_r5sp_collect_edges(blocks, 0, nb, HashMap::new());
    xa_air_r5sp_fixpt(blocks, nb, edges_m, ret06_m, HashMap::new(), HashMap::new(), HashMap::new(), 4)
}

/// True when every return terminator in `blocks` returns a single value in `in06-m` and no `tailcall` exists.
// local
fn xa_air_r5sp_rets_in06_p(blocks: Val, i: Val, nb: Val, in06: Val, seen_ret: Val) -> Val {
    if (i >= nb) {
        seen_ret
    } else {
        let tm = xa_air_blk_term(al_vec_ref(blocks, i));
        let top0 = xa_air_term_op(tm);
        let top = (if stringp(top0) { top0 } else { top0.to_string() });
        let targs = xa_air_term_args(tm);
        if (top == "ret") {
            if (pairp(targs) && tail(targs).is_none() && al_truthy(&(xa_air_r5sp_in06_p(head(targs), in06)))) {
                xa_air_r5sp_rets_in06_p(blocks, al_wrap((i + 1)), nb, in06, true)
            } else {
                None
            }
        } else if ((top == "tailcall") || (top == "tailcall.rt") || (top == "tailcall.clo")) {
            None
        } else {
            xa_air_r5sp_rets_in06_p(blocks, al_wrap((i + 1)), nb, in06, seen_ret)
        }
    }
}

/// Collect module helper functions whose every return value is a proven fixnum in `0..6` (e.g. `png-r5-flt`).
// local
fn xa_air_r5sp_collect_ret06(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let ar = (if (nb <= 16) { xa_air_r5sp_analyze_fn(fn_, acc) } else { None });
        xa_air_r5sp_collect_ret06(tail(fns), if ((!ar.is_none()) && al_truthy(&(xa_air_r5sp_rets_in06_p(blocks, 0, nb, tail(ar), None)))) {
            map_put(acc, xa_air_fn_name(fn_), true)
        } else {
            acc
        })
    }
}

/// Pick specialized R5 codec runtime suffix for call args `(sym flt bpp ...)`, or nil to keep general dispatcher.
// local
fn xa_air_r5sp_pick_sfx(args: Val, cfix: Val, in06: Val) -> Val {
    if (!(pairp(args) && pairp(tail(args)) && pairp(tail(tail(args))))) {
        None
    } else {
        let flt_op = nth(1, args);
        let bpp_op = nth(2, args);
        let fv = xa_air_r5sp_cfix(flt_op, cfix);
        let bv = xa_air_r5sp_cfix(bpp_op, cfix);
        if al_truthy(&(xa_air_r5sp_in06_p(flt_op, in06))) {
            "png_core"
        } else if fv.is_none() {
            None
        } else {
            let k = tail(fv);
            let has_b = (!bv.is_none());
            let b = (if bv.is_none() { -1 } else { tail(bv) });
            if ((k == 7) && al_truthy(&(has_b)) && (b == 11)) {
                "pal8_rows"
            } else if ((k == 7) && al_truthy(&(has_b))) {
                "media_row"
            } else if (k == 7) {
                "media_ext"
            } else if ((k == 12) && al_truthy(&(has_b)) && (b == 4)) {
                "alpha_splice"
            } else if ((k == 8) || ((k == 12) && al_truthy(&(has_b)))) {
                "media_row"
            } else if (k == 12) {
                "media_ext"
            } else if ((k == 10) && al_truthy(&(has_b)) && (b == 11)) {
                "color_strip420"
            } else if ((k == 10) && al_truthy(&(has_b)) && (b == 15)) {
                "vp8_fancy_strip"
            } else if ((k == 11) && al_truthy(&(has_b)) && (b == 11)) {
                "color_strip_rgb420"
            } else if (((k == 9) || (k == 10) || (k == 11)) && al_truthy(&(has_b))) {
                "color_row"
            } else if ((k == 9) || (k == 10) || (k == 11)) {
                "color_ext"
            } else if (k == 13) {
                "inflate_ext"
            } else if (k == 14) {
                "jpeg_emit_ext"
            } else if (k == 15) {
                "jpeg_enc_row_ext"
            } else if (k == 16) {
                "jpeg_dec_ext"
            } else if (k == 17) {
                "vp8l_dec_ext"
            } else if (k == 18) {
                "vp8l_xform_u8_ext"
            } else if (k == 19) {
                "jpeg_prog_ext"
            } else if (k == 20) {
                "vp8_ext"
            } else {
                None
            }
        }
    }
}

/// Rewrite matching `call.rt` instructions in one block to per-codec R5 entrypoints.
// local
fn xa_air_r5sp_rw_insts(insts: Val, i: Val, n: Val, cfix: Val, in06: Val, acc: Val, chg: Val) -> Val {
    if (i >= n) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { insts }), chg)
    } else {
        let ins = al_vec_ref(insts, i);
        let op0 = xa_air_inst_op(ins);
        let op = (if stringp(op0) { op0 } else { op0.to_string() });
        let args = xa_air_inst_args(ins);
        let cn = (if ((op == "call.rt") && pairp(args)) { xa_air_v_callee_name(args) } else { "" });
        let sfx = if al_truthy(&(xa_air_r5sp_target_p(cn))) {
            xa_air_r5sp_pick_sfx(args, cfix, in06)
        } else {
            None
        };
        if sfx.is_none() {
            xa_air_r5sp_rw_insts(insts, al_wrap((i + 1)), n, cfix, in06, cons(ins, acc), chg)
        } else {
            let pfx = (if (cn == "rt_fbip_u8_vec_png_unfilter_row") { "rt_fbip_r5_" } else { "rt_b_r5_" });
            let nargs = cons(vec![sym("imm-sym"), concat(pfx, sfx)], tail(args));
            let nins = xa_air_mk_inst(
                xa_air_inst_dsts(ins),
                op0,
                nargs,
                xa_air_inst_facts(ins),
                xa_air_inst_src(ins),
                xa_air_inst_attrs(ins)
            );
            xa_air_r5sp_rw_insts(insts, al_wrap((i + 1)), n, cfix, in06, cons(nins, acc), true)
        }
    }
}

/// Rewrite matching `call.rt` and `tailcall.rt` sites across all blocks of one function.
// local
fn xa_air_r5sp_rw_blks(blocks: Val, i: Val, nb: Val, cfix: Val, in06: Val, acc: Val, chg: Val) -> Val {
    if (i >= nb) {
        cons((if al_truthy(&(chg)) { xa_air_list_to_vec(reverse(acc)) } else { blocks }), chg)
    } else {
        let blk = al_vec_ref(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let ir = xa_air_r5sp_rw_insts(insts, 0, insts.len(), cfix, in06, None, None);
        let tm = xa_air_blk_term(blk);
        let top0 = xa_air_term_op(tm);
        let top = (if stringp(top0) { top0 } else { top0.to_string() });
        let targs = xa_air_term_args(tm);
        let cn = (if ((top == "tailcall.rt") && pairp(targs)) { xa_air_v_callee_name(targs) } else { "" });
        let sfx = if al_truthy(&(xa_air_r5sp_target_p(cn))) {
            xa_air_r5sp_pick_sfx(targs, cfix, in06)
        } else {
            None
        };
        let ntm = if sfx.is_none() {
            tm
        } else {
            {
                let pfx = (if (cn == "rt_fbip_u8_vec_png_unfilter_row") { "rt_fbip_r5_" } else { "rt_b_r5_" });
                xa_air_mk_term(
                    top0,
                    cons(vec![sym("imm-sym"), concat(pfx, sfx)], tail(targs)),
                    xa_air_term_src(tm),
                    xa_air_term_attrs(tm)
                )
            }
        };
        let bchg = al_or(tail(ir), || (!sfx.is_none()));
        let nblk = if al_truthy(&(bchg)) {
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                head(ir),
                ntm,
                xa_air_blk_attrs(blk)
            )
        } else {
            blk
        };
        xa_air_r5sp_rw_blks(blocks, al_wrap((i + 1)), nb, cfix, in06, cons(nblk, acc), (if al_truthy(&(chg)) { chg } else { bchg }))
    }
}

/// Rewrite all functions in `fns` that reference the multiplexed R5 entrypoint.
// local
fn xa_air_r5sp_rw_fns(fns: Val, ret06_m: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        if (!(al_truthy(&(xa_air_r5sp_blks_has_p(blocks, 0, nb))))) {
            xa_air_r5sp_rw_fns(tail(fns), ret06_m, cons(fn_, acc))
        } else {
            let ar = xa_air_r5sp_analyze_fn(fn_, ret06_m);
            let rr = xa_air_r5sp_rw_blks(blocks, 0, nb, head(ar), tail(ar), None, None);
            let nfn = if al_truthy(&(tail(rr))) {
                xa_air_mk_fn(
                    xa_air_fn_name(fn_),
                    xa_air_fn_params(fn_),
                    xa_air_fn_rets(fn_),
                    xa_air_fn_effects(fn_),
                    xa_air_fn_caps(fn_),
                    head(rr),
                    xa_air_fn_valtbl(fn_),
                    xa_air_fn_valord(fn_),
                    xa_air_fn_blkidx(fn_),
                    xa_air_fn_attrs(fn_)
                )
            } else {
                fn_
            };
            xa_air_r5sp_rw_fns(tail(fns), ret06_m, cons(nfn, acc))
        }
    }
}

/// Specialize calls to `rt_{b,fbip}_u8_vec_png_unfilter_row` into per-codec `rt_{b,fbip}_r5_*` entrypoints
/// so single-codec `--lib -Os` builds tree-shake all unrelated cross-codec R5 runtime code automatically.
pub fn xa_air_rt_r5_split_fns(fns: Val) -> Val {
    if (!al_truthy(&(xa_air_r5sp_mod_has_p(fns)))) {
        fns
    } else {
        xa_air_r5sp_rw_fns(fns, xa_air_r5sp_collect_ret06(fns, HashMap::new()), None)
    }
}

