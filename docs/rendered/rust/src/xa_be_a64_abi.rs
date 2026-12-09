// [Alien pure view (rust) | 149 fns, 0 structs | 0 effectful]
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
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Return the 38 caller-saved AArch64 registers (x0..x15, d0..d7, d16..d29) clobbered across calls.
pub fn xa_be_a64_c_clobbers() -> XaBeA64StrList {
    vec![
        "x0",
        "x1",
        "x2",
        "x3",
        "x4",
        "x5",
        "x6",
        "x7",
        "x8",
        "x9",
        "x10",
        "x11",
        "x12",
        "x13",
        "x14",
        "x15",
        "d0",
        "d1",
        "d2",
        "d3",
        "d4",
        "d5",
        "d6",
        "d7",
        "d16",
        "d17",
        "d18",
        "d19",
        "d20",
        "d21",
        "d22",
        "d23",
        "d24",
        "d25",
        "d26",
        "d27",
        "d28",
        "d29"
    ]
}

/// Identify runtime functions using the variadic `(x0=argc, x1=argv_ptr)` ABI rather than fixed arg regs.
pub fn xa_be_a64_rt_variadic_p(rt_name: String) -> bool {
    match rt_name.len() {
        8 => {
            (
                (rt_name == "rt_b_vec") ||
                ((rt_name == "rt_b_add") || ((rt_name == "rt_b_sub") || (rt_name == "rt_b_mul")))
            )
        }
        9 => {
            (rt_name == "rt_b_list")
        }
        10 => {
            ((rt_name == "rt_b_print") || ((rt_name == "rt_b_apply") || (rt_name == "rt_b_error")))
        }
        11 => {
            (rt_name == "rt_b_append")
        }
        12 => {
            ((rt_name == "rt_b_funcall") || (rt_name == "rt_b_map_new"))
        }
        13 => {
            (rt_name == "rt_b_fx_sub_v")
        }
        14 => {
            (rt_name == "rt_b_print_err")
        }
        18 => {
            (rt_name == "rt_b_string_append")
        }
        19 => {
            (rt_name == "rt_b_xa_jit_sandbox")
        }
        25 => {
            (rt_name == "rt_b_xa_jit_sandbox_stats")
        }
        28 => {
            (rt_name == "rt_b_xa_jit_sandbox_isolated")
        }
        _ => {
            None
        }
    }
}

/// Whitelist runtime helpers proven not to allocate or trigger GC so call.rt sites need no safepoint.
pub fn xa_be_a64_rt_nogc_p(rt_name: String) -> bool {
    if (al_truthy(&(xa_word_rt_nogc_p(rt_name))) || al_truthy(&(xa_air_ffi_nogc_p(rt_name)))) {
        true
    } else {
        match rt_name.len() {
            6 => {
                (rt_name == "rt_cmp")
            }
            7 => {
                (
                    (rt_name == "rt_b_eq") ||
                    (
                        (rt_name == "rt_b_lt") ||
                        ((rt_name == "rt_b_gt") || ((rt_name == "rt_b_le") || (rt_name == "rt_b_ge")))
                    )
                )
            }
            8 => {
                (
                    (rt_name == "rt_b_not") ||
                    ((rt_name == "rt_cmp_i") || ((rt_name == "rt_b_len") || (rt_name == "rt_b_nth")))
                )
            }
            9 => {
                (
                    (rt_name == "rt_b_fxor") ||
                    (
                        (rt_name == "rt_b_null") ||
                        (
                            (rt_name == "rt_b_vecp") ||
                            ((rt_name == "rt_b_mapp") || ((rt_name == "rt_b_pidp") || (rt_name == "rt_b_f64p")))
                        )
                    )
                )
            }
            10 => {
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
                                            (rt_name == "rt_b_fxxor") ||
                                            (
                                                (rt_name == "rt_b_fxshl") ||
                                                (
                                                    (rt_name == "rt_b_fxshr") ||
                                                    ((rt_name == "rt_b_pairp") || ((rt_name == "rt_b_equal") || (rt_name == "rt_el_core")))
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
            11 => {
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
                                        (rt_name == "rt_b_slicep") ||
                                        (
                                            (rt_name == "rt_b_length") ||
                                            (
                                                (rt_name == "rt_b_f64_lt") ||
                                                (
                                                    (rt_name == "rt_b_f64_gt") ||
                                                    (
                                                        (rt_name == "rt_b_f64_eq") ||
                                                        ((rt_name == "rt_rem_slot") || ((rt_name == "rt_b_num_eq") || (rt_name == "rt_f64_both")))
                                                    )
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
            12 => {
                (
                    (rt_name == "rt_b_symbolp") ||
                    (
                        (rt_name == "rt_b_stringp") ||
                        (
                            (rt_name == "rt_b_numberp") ||
                            (
                                (rt_name == "rt_b_futurep") ||
                                (
                                    (rt_name == "rt_b_u8_vecp") ||
                                    (
                                        (rt_name == "rt_b_vec_len") ||
                                        (
                                            (rt_name == "rt_b_map_len") ||
                                            (
                                                (rt_name == "rt_slice_chk") ||
                                                (
                                                    (rt_name == "rt_b_map_has") ||
                                                    ((rt_name == "rt_b_map_get") || ((rt_name == "rt_f64_unbox") || (rt_name == "rt_crc32c_hw")))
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
            13 => {
                (
                    (rt_name == "rt_b_fx_sub_v") ||
                    (
                        (rt_name == "rt_b_f64_vecp") ||
                        (
                            (rt_name == "rt_b_i64_vecp") ||
                            (
                                (rt_name == "rt_b_f32_vecp") ||
                                (
                                    (rt_name == "rt_b_i32_vecp") ||
                                    (
                                        (rt_name == "rt_equal_bool") ||
                                        (
                                            (rt_name == "rt_b_slice_eq") ||
                                            ((rt_name == "rt_val_to_i64") || ((rt_name == "rt_ryu_ent_mv") || (rt_name == "rt_ryu_format")))
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            }
            14 => {
                (
                    (rt_name == "rt_b_functionp") ||
                    (
                        (rt_name == "rt_b_slice_len") ||
                        (
                            (rt_name == "rt_b_char_code") ||
                            (
                                (rt_name == "rt_b_slice_ref") ||
                                ((rt_name == "rt_arena_enter") || (rt_name == "rt_big_cmp_abs"))
                            )
                        )
                    )
                )
            }
            15 => {
                (
                    (rt_name == "rt_b_u8_vec_len") ||
                    (
                        (rt_name == "rt_b_u8_vec_ref") ||
                        (
                            (rt_name == "rt_b_u8_vec_sum") ||
                            (
                                (rt_name == "rt_str_range_eq") ||
                                ((rt_name == "rt_b_bytes_byte") || (rt_name == "rt_b_unix_close"))
                            )
                        )
                    )
                )
            }
            16 => {
                (
                    (rt_name == "rt_b_f64_vec_len") ||
                    (
                        (rt_name == "rt_b_i64_vec_len") ||
                        (
                            (rt_name == "rt_b_f32_vec_len") ||
                            (
                                (rt_name == "rt_b_i32_vec_len") ||
                                (
                                    (rt_name == "rt_b_string_find") ||
                                    (
                                        (rt_name == "rt_b_i32_vec_ref") ||
                                        (
                                            (rt_name == "rt_b_u8_vec_find") ||
                                            (
                                                (rt_name == "rt_b_map_get_raw") ||
                                                ((rt_name == "rt_b_map_has_raw") || (rt_name == "rt_arena_exit_mv"))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            }
            17 => {
                (
                    (rt_name == "rt_b_char_code_at") ||
                    (
                        (rt_name == "rt_b_string_eq_at") ||
                        (
                            (rt_name == "rt_b_bytes_u32_at") ||
                            ((rt_name == "rt_val_to_raw_i64") || (rt_name == "rt_w1d_in_nursery"))
                        )
                    )
                )
            }
            18 => {
                (
                    (rt_name == "rt_b_string_length") ||
                    (
                        (rt_name == "rt_b_bytes_skip_ws") ||
                        (
                            (rt_name == "rt_arena_unwind_to") ||
                            (
                                (rt_name == "rt_b_recv_deadline") ||
                                ((rt_name == "rt_b_f64_vec_sum_u") || (rt_name == "rt_b_f64_vec_dot_u"))
                            )
                        )
                    )
                )
            }
            19 => {
                (
                    (rt_name == "rt_b_recv_stash_put") ||
                    ((rt_name == "rt_b_shm_ring_close") || (rt_name == "rt_w1d_vec_writable"))
                )
            }
            20 => {
                (
                    (rt_name == "rt_map_get_str_range") ||
                    (
                        (rt_name == "rt_b_map_get_sym_raw") ||
                        (
                            (rt_name == "rt_b_map_has_sym_raw") ||
                            (
                                (rt_name == "rt_b_bytes_find_byte") ||
                                (
                                    (rt_name == "rt_b_recv_stash_take") ||
                                    ((rt_name == "rt_b_shm_ring_attach") || (rt_name == "rt_sha1_blocks_shani"))
                                )
                            )
                        )
                    )
                )
            }
            22 => {
                (rt_name == "rt_sha256_blocks_shani")
            }
            24 => {
                (rt_name == "rt_arena_unwind_to_depth")
            }
            25 => {
                (rt_name == "rt_b_bytes_find_non_ascii")
            }
            28 => {
                (rt_name == "rt_b_bytes_find_html_special")
            }
            _ => {
                None
            }
        }
    }
}

/// Length-bucketed O(1) lookup table for all fixed-arity AArch64 runtime helpers (0, 1, 2, 3, 4, or 7 args; -1 if unknown).
pub fn xa_be_a64_rt_fixed_arity_1(rt_name: Val) -> Val {
    if al_truthy(&(xa_word_rt_arity2_p(rt_name))) {
        2
    } else if al_truthy(&(xa_word_rt_arity1_p(rt_name))) {
        1
    } else if al_truthy(&(xa_word_rt_arity4_p(rt_name))) {
        4
    } else if al_truthy(&(xa_word_rt_arity3_p(rt_name))) {
        3
    } else if al_truthy(&(xa_word_rt_arity5_p(rt_name))) {
        5
    } else {
        match rt_name.len() {
            6 => {
                if (rt_name == "rt_neg") {
                    1
                } else if (rt_name == "rt_cmp") {
                    2
                } else {
                    -1
                }
            }
            7 => {
                if ((rt_name == "rt_add2") ||
                    (rt_name == "rt_b_at") ||
                    (rt_name == "rt_b_eq") ||
                    (rt_name == "rt_b_ge") ||
                    (rt_name == "rt_b_gt") ||
                    (rt_name == "rt_b_le") ||
                    (rt_name == "rt_b_lt") ||
                    (rt_name == "rt_div2") ||
                    (rt_name == "rt_mod2") ||
                    (rt_name == "rt_mul2") ||
                    (rt_name == "rt_sub2")) {
                    2
                } else {
                    -1
                }
            }
            8 => {
                if ((rt_name == "rt_alloc") ||
                    (rt_name == "rt_b_car") ||
                    (rt_name == "rt_b_cdr") ||
                    (rt_name == "rt_b_f64") ||
                    (rt_name == "rt_b_int") ||
                    (rt_name == "rt_b_len") ||
                    (rt_name == "rt_b_not") ||
                    (rt_name == "rt_b_str") ||
                    (rt_name == "rt_b_sym")) {
                    1
                } else if ((rt_name == "rt_b_elt") || (rt_name == "rt_b_nth") || (rt_name == "rt_cmp_i")) {
                    2
                } else if (rt_name == "rt_b_put") {
                    3
                } else {
                    -1
                }
            }
            9 => {
                if ((rt_name == "rt_b_recv") || (rt_name == "rt_b_self")) {
                    0
                } else if ((rt_name == "rt_b_caar") ||
                    (rt_name == "rt_b_cadr") ||
                    (rt_name == "rt_b_cdar") ||
                    (rt_name == "rt_b_cddr") ||
                    (rt_name == "rt_b_f64p") ||
                    (rt_name == "rt_b_mapp") ||
                    (rt_name == "rt_b_null") ||
                    (rt_name == "rt_b_pidp") ||
                    (rt_name == "rt_b_vecp")) {
                    1
                } else if ((rt_name == "rt_b_cons") ||
                    (rt_name == "rt_b_fxor") ||
                    (rt_name == "rt_b_pmap") ||
                    (rt_name == "rt_b_send")) {
                    2
                } else {
                    -1
                }
            }
            10 => {
                if ((rt_name == "rt_b_force") || (rt_name == "rt_b_pairp") || (rt_name == "rt_f64_box")) {
                    1
                } else if ((rt_name == "rt_b_assoc") ||
                    (rt_name == "rt_b_equal") ||
                    (rt_name == "rt_b_fx_eq") ||
                    (rt_name == "rt_b_fx_ge") ||
                    (rt_name == "rt_b_fx_gt") ||
                    (rt_name == "rt_b_fx_le") ||
                    (rt_name == "rt_b_fx_lt") ||
                    (rt_name == "rt_b_fxand") ||
                    (rt_name == "rt_b_fxshl") ||
                    (rt_name == "rt_b_fxshr") ||
                    (rt_name == "rt_b_fxxor") ||
                    (rt_name == "rt_b_spawn")) {
                    2
                } else if (rt_name == "rt_b_slice") {
                    3
                } else if (rt_name == "rt_b_pfold") {
                    4
                } else {
                    -1
                }
            }
            11 => {
                if ((rt_name == "rt_b_future") ||
                    (rt_name == "rt_b_length") ||
                    (rt_name == "rt_b_sha256") ||
                    (rt_name == "rt_b_slicep") ||
                    (rt_name == "rt_b_xa_try")) {
                    1
                } else if ((rt_name == "rt_b_f64_eq") ||
                    (rt_name == "rt_b_f64_gt") ||
                    (rt_name == "rt_b_f64_lt") ||
                    (rt_name == "rt_b_fx_add") ||
                    (rt_name == "rt_b_fx_div") ||
                    (rt_name == "rt_b_fx_mod") ||
                    (rt_name == "rt_b_fx_mul") ||
                    (rt_name == "rt_b_fx_sub") ||
                    (rt_name == "rt_b_member") ||
                    (rt_name == "rt_b_num_eq") ||
                    (rt_name == "rt_rem_slot")) {
                    2
                } else if (rt_name == "rt_call_clo") {
                    3
                } else {
                    -1
                }
            }
            12 => {
                if ((rt_name == "rt_b_futurep") ||
                    (rt_name == "rt_b_map_len") ||
                    (rt_name == "rt_b_monitor") ||
                    (rt_name == "rt_b_numberp") ||
                    (rt_name == "rt_b_par_run") ||
                    (rt_name == "rt_b_reverse") ||
                    (rt_name == "rt_b_stringp") ||
                    (rt_name == "rt_b_symbolp") ||
                    (rt_name == "rt_b_u8_vecp") ||
                    (rt_name == "rt_b_vec_len") ||
                    (rt_name == "rt_f64_unbox")) {
                    1
                } else if ((rt_name == "rt_b_f64_add") ||
                    (rt_name == "rt_b_f64_div") ||
                    (rt_name == "rt_b_f64_mul") ||
                    (rt_name == "rt_b_f64_sub") ||
                    (rt_name == "rt_b_map_del") ||
                    (rt_name == "rt_b_map_get") ||
                    (rt_name == "rt_b_map_has") ||
                    (rt_name == "rt_b_vec_ref") ||
                    (rt_name == "rt_vref_f64s") ||
                    (rt_name == "rt_vref_i64s") ||
                    (rt_name == "rt_add2_fold") ||
                    (rt_name == "rt_sub2_fold") ||
                    (rt_name == "rt_mul2_fold")) {
                    2
                } else if ((rt_name == "rt_b_map_put") ||
                    (rt_name == "rt_b_vec_set") ||
                    (rt_name == "rt_slice_chk") ||
                    (rt_name == "rt_crc32c_hw")) {
                    3
                } else if (rt_name == "rt_alloc_clo") {
                    4
                } else {
                    -1
                }
            }
            13 => {
                if ((rt_name == "rt_b_cli_args") || (rt_name == "rt_b_make_map") || (rt_name == "rt_b_sys_argv")) {
                    0
                } else if ((rt_name == "rt_arena_exit") ||
                    (rt_name == "rt_b_f32_vecp") ||
                    (rt_name == "rt_b_f64_sqrt") ||
                    (rt_name == "rt_b_f64_vecp") ||
                    (rt_name == "rt_b_i32_vecp") ||
                    (rt_name == "rt_b_i64_vecp") ||
                    (rt_name == "rt_b_map_keys") ||
                    (rt_name == "rt_b_sys_stat") ||
                    (rt_name == "rt_i64_to_val") ||
                    (rt_name == "rt_sb_longjmp") ||
                    (rt_name == "rt_u64_to_val") ||
                    (rt_name == "rt_val_to_i64")) {
                    1
                } else if ((rt_name == "rt_b_make_pid") ||
                    (rt_name == "rt_b_pmap_vec") ||
                    (rt_name == "rt_b_slice_eq") ||
                    (rt_name == "rt_b_sys_exec") ||
                    (rt_name == "rt_equal_bool")) {
                    2
                } else if ((rt_name == "rt_b_map_fold") || (rt_name == "rt_ryu_format")) {
                    3
                } else {
                    -1
                }
            }
            14 => {
                if ((rt_name == "rt_arena_enter") || (rt_name == "rt_b_read_line")) {
                    0
                } else if ((rt_name == "rt_b_bytes_u32") ||
                    (rt_name == "rt_b_bytes_u64") ||
                    (rt_name == "rt_b_char_code") ||
                    (rt_name == "rt_b_functionp") ||
                    (rt_name == "rt_b_mmap_file") ||
                    (rt_name == "rt_b_proc_wait") ||
                    (rt_name == "rt_b_read_file") ||
                    (rt_name == "rt_b_slice_len") ||
                    (rt_name == "rt_b_sys_lstat") ||
                    (rt_name == "rt_b_sys_mkdir")) {
                    1
                } else if ((rt_name == "rt_b_map_merge") ||
                    (rt_name == "rt_b_slice_ref") ||
                    (rt_name == "rt_cstr_to_num") ||
                    (rt_name == "rt_str_append2")) {
                    2
                } else if (rt_name == "rt_b_substring") {
                    3
                } else {
                    -1
                }
            }
            15 => {
                if (rt_name == "rt_b_sys_getcwd") {
                    0
                } else if ((rt_name == "rt_b_bytes_byte") ||
                    (rt_name == "rt_b_f64_to_int") ||
                    (rt_name == "rt_b_f64_to_str") ||
                    (rt_name == "rt_b_parse_lisp") ||
                    (rt_name == "rt_b_proc_spawn") ||
                    (rt_name == "rt_b_sys_unlink") ||
                    (rt_name == "rt_b_u8_vec_len") ||
                    (rt_name == "rt_b_u8_vec_sum") ||
                    (rt_name == "rt_b_unix_close") ||
                    (rt_name == "rt_f64_box_slow") ||
                    (rt_name == "rt_fbip_reverse")) {
                    1
                } else if ((rt_name == "rt_b_proc_write") ||
                    (rt_name == "rt_b_string_ref") ||
                    (rt_name == "rt_b_sys_rename") ||
                    (rt_name == "rt_b_u8_vec_ref") ||
                    (rt_name == "rt_b_unix_write") ||
                    (rt_name == "rt_b_write_file") ||
                    (rt_name == "rt_call_clo_vec")) {
                    2
                } else if ((rt_name == "rt_b_u8_vec_set") ||
                    (rt_name == "rt_fbip_map_put") ||
                    (rt_name == "rt_fbip_vec_set")) {
                    3
                } else if ((rt_name == "rt_clone_thread") || (rt_name == "rt_str_range_eq")) {
                    4
                } else {
                    -1
                }
            }
            16 => {
                if ((rt_name == "rt_arena_exit_mv") ||
                    (rt_name == "rt_b_sys_time_ns") ||
                    (rt_name == "rt_ffi_state_get")) {
                    0
                } else if ((rt_name == "rt_b_f32_vec_len") ||
                    (rt_name == "rt_b_f32_vec_sum") ||
                    (rt_name == "rt_b_f64_vec_len") ||
                    (rt_name == "rt_b_f64_vec_sum") ||
                    (rt_name == "rt_b_format_sexp") ||
                    (rt_name == "rt_b_i32_vec_len") ||
                    (rt_name == "rt_b_i32_vec_sum") ||
                    (rt_name == "rt_b_i64_vec_len") ||
                    (rt_name == "rt_b_i64_vec_sum") ||
                    (rt_name == "rt_b_sys_readdir") ||
                    (rt_name == "rt_b_unix_accept") ||
                    (rt_name == "rt_b_unix_listen") ||
                    (rt_name == "rt_ffi_state_set") ||
                    (rt_name == "rt_unwind_return")) {
                    1
                } else if ((rt_name == "rt_b_append_file") ||
                    (rt_name == "rt_b_f32_vec_add") ||
                    (rt_name == "rt_b_f32_vec_dot") ||
                    (rt_name == "rt_b_f32_vec_ref") ||
                    (rt_name == "rt_b_f64_vec_add") ||
                    (rt_name == "rt_b_f64_vec_dot") ||
                    (rt_name == "rt_b_f64_vec_mul") ||
                    (rt_name == "rt_b_f64_vec_ref") ||
                    (rt_name == "rt_b_hmac_sha256") ||
                    (rt_name == "rt_b_i32_vec_add") ||
                    (rt_name == "rt_b_i32_vec_dot") ||
                    (rt_name == "rt_b_i32_vec_ref") ||
                    (rt_name == "rt_b_i64_vec_ref") ||
                    (rt_name == "rt_b_map_get_raw") ||
                    (rt_name == "rt_b_map_has_raw") ||
                    (rt_name == "rt_b_node_listen") ||
                    (rt_name == "rt_b_string_join") ||
                    (rt_name == "rt_b_u8_vec_make")) {
                    2
                } else if ((rt_name == "rt_b_f32_vec_set") ||
                    (rt_name == "rt_b_f64_vec_set") ||
                    (rt_name == "rt_b_i32_vec_set") ||
                    (rt_name == "rt_b_i64_vec_set") ||
                    (rt_name == "rt_b_string_find") ||
                    (rt_name == "rt_b_u8_vec_find") ||
                    (rt_name == "rt_b_xa_jit_call")) {
                    3
                } else {
                    -1
                }
            }
            _ => {
                xa_be_a64_rt_fixed_arity_1_g2(rt_name)
            }
        }
    }
}

/// Dispatch group 2 of `xa-be-a64-rt-fixed-arity-1` covering the `17` through `27` arms, split out to
/// respect the function size cap; it also holds the original fallback.
// local
fn xa_be_a64_rt_fixed_arity_1_g2(rt_name: Val) -> Val {
    match rt_name.len() {
        17 => {
            if ((rt_name == "rt_b_bytes_concat") ||
                (rt_name == "rt_b_recv_timeout") ||
                (rt_name == "rt_b_sys_readlink") ||
                (rt_name == "rt_b_unix_connect") ||
                (rt_name == "rt_b_write_stdout") ||
                (rt_name == "rt_f64_to_str_raw") ||
                (rt_name == "rt_val_to_raw_i64")) {
                1
            } else if ((rt_name == "rt_b_bytes_i64_at") ||
                (rt_name == "rt_b_bytes_u32_at") ||
                (rt_name == "rt_b_bytes_u64_at") ||
                (rt_name == "rt_b_bytes_find_non_ascii") ||
                (rt_name == "rt_b_char_code_at") ||
                (rt_name == "rt_b_f32_vec_make") ||
                (rt_name == "rt_b_i32_vec_make") ||
                (rt_name == "rt_b_i64_vec_make")) {
                2
            } else if ((rt_name == "rt_b_f64_vec_axpy") ||
                (rt_name == "rt_b_node_connect") ||
                (rt_name == "rt_b_string_eq_at")) {
                3
            } else {
                -1
            }
        }
        18 => {
            if ((rt_name == "rt_b_recv_deadline") ||
                (rt_name == "rt_b_recv_mbox_raw") ||
                (rt_name == "rt_b_string_length") ||
                (rt_name == "rt_b_f64_vec_sum_u")) {
                1
            } else if ((rt_name == "rt_arena_unwind_to") ||
                (rt_name == "rt_b_bytes_skip_ws") ||
                (rt_name == "rt_b_f32_vec_scale") ||
                (rt_name == "rt_b_f64_vec_scale") ||
                (rt_name == "rt_b_write_elf_raw") ||
                (rt_name == "rt_b_f64_vec_dot_u")) {
                2
            } else if (rt_name == "rt_b_shm_ring_call") {
                3
            } else {
                -1
            }
        }
        19 => {
            if ((rt_name == "rt_b_format_program") ||
                (rt_name == "rt_b_map_from_pairs") ||
                (rt_name == "rt_b_proc_read_line") ||
                (rt_name == "rt_b_recv_stash_put") ||
                (rt_name == "rt_b_shm_ring_close") ||
                (rt_name == "rt_b_unix_read_line")) {
                1
            } else if ((rt_name == "rt_str_range_to_str") || (rt_name == "rt_str_range_to_sym")) {
                3
            } else if (rt_name == "rt_jit_invoke_tramp") {
                7
            } else if (rt_name == "rt_b_f64_vec_axpy_u") {
                2
            } else {
                -1
            }
        }
        20 => {
            if (rt_name == "rt_b_recv_stash_take") {
                0
            } else if ((rt_name == "rt_b_shm_ring_attach") ||
                (rt_name == "rt_b_slice_to_string") ||
                (rt_name == "rt_b_slice_to_symbol") ||
                (rt_name == "rt_b_string_downcase") ||
                (rt_name == "rt_b_f64_vec_scale_u")) {
                1
            } else if ((rt_name == "rt_b_bytes_scan_atom") ||
                (rt_name == "rt_b_map_get_sym_raw") ||
                (rt_name == "rt_b_map_has_sym_raw")) {
                2
            } else if ((rt_name == "rt_b_bytes_find_byte") ||
                (rt_name == "rt_b_bytes_patch_u32") ||
                (rt_name == "rt_ffi_f64_dot_ptr_u") ||
                (rt_name == "rt_sha1_blocks_shani")) {
                3
            } else if (rt_name == "rt_map_get_str_range") {
                4
            } else {
                -1
            }
        }
        21 => {
            if (rt_name == "rt_b_sys_wall_seconds") {
                0
            } else if ((rt_name == "rt_b_number_to_string") ||
                (rt_name == "rt_b_string_to_number") ||
                (rt_name == "rt_b_string_to_symbol") ||
                (rt_name == "rt_b_symbol_to_string") ||
                (rt_name == "rt_b_u8_vec_from_list")) {
                1
            } else if (rt_name == "rt_b_bytes_write_file") {
                3
            } else {
                -1
            }
        }
        22 => {
            if ((rt_name == "rt_b_f32_vec_from_list") ||
                (rt_name == "rt_b_f64_vec_from_list") ||
                (rt_name == "rt_b_i32_vec_from_list") ||
                (rt_name == "rt_b_i64_vec_from_list")) {
                1
            } else if (rt_name == "rt_fbip_f64_vec_axpy_u") {
                2
            } else if (rt_name == "rt_sha256_blocks_shani") {
                3
            } else {
                -1
            }
        }
        23 => {
            if (rt_name == "rt_b_unix_write_bounded") {
                3
            } else {
                -1
            }
        }
        24 => {
            if (rt_name == "rt_arena_unwind_to_depth") {
                2
            } else {
                -1
            }
        }
        27 => {
            if (rt_name == "rt_b_unix_read_line_bounded") {
                3
            } else {
                -1
            }
        }
        28 => {
            if (rt_name == "rt_b_bytes_find_html_special") {
                2
            } else {
                -1
            }
        }
        _ => {
            -1
        }
    }
}

/// Legacy alias forwarding to O(1) length-bucketed `xa-be-a64-rt-fixed-arity-1`.
pub fn xa_be_a64_rt_fixed_arity_2(rt_name: Val) -> Val {
    xa_be_a64_rt_fixed_arity_1(rt_name)
}

/// Build the AArch64 runtime ABI descriptor `(name arity variadic-p gc-p clobbers kind)`.
pub fn xa_be_a64_rt_abi(rt_name: Val) -> Val {
    let var_p = xa_be_a64_rt_variadic_p(rt_name);
    let arity = (if al_truthy(&(var_p)) { -1 } else { xa_be_a64_rt_fixed_arity_1(rt_name) });
    let gc_p = (!al_truthy(&(xa_be_a64_rt_nogc_p(rt_name))));
    let clobs = xa_be_a64_c_clobbers();
    let kind = (if al_truthy(&(var_p)) { sym("variadic") } else { sym("fixed") });
    vec![rt_name, arity, var_p, gc_p, clobs, kind]
}

/// Map an AArch64 GPR name (`"x0"`..`"x30"`, `"sp"`) to register number 0..31, or -1.
pub fn xa_be_a64_gpr_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if (n == 2) {
            let c0 = al_at(rname, 0);
            let c1 = al_at(rname, 1);
            if ((c0 == 120) && (c1 >= 48) && (c1 <= 57)) {
                al_wrap((c1 - 48))
            } else if ((c0 == 115) && (c1 == 112)) {
                31
            } else {
                -1
            }
        } else if ((n == 3) && (al_at(rname, 0) == 120)) {
            let c1 = al_at(rname, 1);
            let c2 = al_at(rname, 2);
            if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((10 + al_wrap((c2 - 48))))
            } else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((20 + al_wrap((c2 - 48))))
            } else if ((c1 == 51) && (c2 == 48)) {
                30
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Map an AArch64 FP/SIMD register name (`"d0"`..`"d31"`) to register number 0..31, or -1.
pub fn xa_be_a64_fpr_id(rname: Val) -> Val {
    if (!stringp(rname)) {
        -1
    } else {
        let n = rname.len();
        if ((n == 2) && (al_at(rname, 0) == 100)) {
            let c1 = al_at(rname, 1);
            if ((c1 >= 48) && (c1 <= 57)) {
                al_wrap((c1 - 48))
            } else {
                -1
            }
        } else if ((n == 3) && (al_at(rname, 0) == 100)) {
            let c1 = al_at(rname, 1);
            let c2 = al_at(rname, 2);
            if ((c1 == 49) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((10 + al_wrap((c2 - 48))))
            } else if ((c1 == 50) && (c2 >= 48) && (c2 <= 57)) {
                al_wrap((20 + al_wrap((c2 - 48))))
            } else if ((c1 == 51) && ((c2 == 48) || (c2 == 49))) {
                al_wrap((30 + al_wrap((c2 - 48))))
            } else {
                -1
            }
        } else {
            -1
        }
    }
}

/// Frame descriptor (27-element vector, indices 0..26):
/// (vec 'a64-frame counted-p frameless-p n-gc-ra max-stage-slots n-tot
///      stage-start saved-roots saved-raw-offs saved-rawsave-offs saved-fpsave-offs
///      raw-off-map tmp0-off tmp1-off tmp2-off tmp3-off total-below vrep-m has-simd live-m
///      prof-fid prof-off alloca-base alloca-map pos-after-prof xloc-map tier2-out-bytes)
/// Frame accessor: whether the prologue writes a GC-scanned slot count at `[x29 - 8]`.
pub fn xa_be_a64_fr_counted_p(fr: Val) -> Val {
    al_at(fr, 1)
}

/// Frame accessor: whether the leaf function omits `stp x29, x30` and stack frame allocation.
pub fn xa_be_a64_fr_frameless_p(fr: Val) -> Val {
    al_at(fr, 2)
}

/// Frame accessor: number of RA-allocated GC spill slots plus saved callee-root slots.
pub fn xa_be_a64_fr_n_gc_ra(fr: Val) -> Val {
    al_at(fr, 3)
}

/// Frame accessor: peak GC-rooted staging slots needed for variadic/closure calls, closures, or arena exits.
pub fn xa_be_a64_fr_max_stage(fr: Val) -> Val {
    al_at(fr, 4)
}

/// Frame accessor: total GC-scanned slots below `[x29 - 8]`, padded so `(1 + n-tot)` is even for 16B alignment.
pub fn xa_be_a64_fr_n_tot(fr: Val) -> Val {
    al_at(fr, 5)
}

/// Frame accessor: starting GC-slot index of the reusable call/closure staging area.
pub fn xa_be_a64_fr_stage_start(fr: Val) -> Val {
    al_at(fr, 6)
}

/// Frame accessor: callee-saved GC-root GPR names (`x19..x22`) preserved by this function.
pub fn xa_be_a64_fr_saved_roots(fr: Val) -> Val {
    al_at(fr, 7)
}

/// Frame accessor: `(reg . fp-off)` save offsets for callee-saved root GPRs in uncounted frames.
pub fn xa_be_a64_fr_saved_raw_offs(fr: Val) -> Val {
    al_at(fr, 8)
}

/// Frame accessor: `(reg . fp-off)` save offsets for raw callee-saved GPRs (`x23..x25`).
pub fn xa_be_a64_fr_saved_rawsave(fr: Val) -> Val {
    al_at(fr, 9)
}

/// Frame accessor: `(reg . fp-off)` save offsets for callee-saved FP registers (`d8..d15`).
pub fn xa_be_a64_fr_saved_fpsave(fr: Val) -> Val {
    al_at(fr, 10)
}

/// Frame accessor: map from RA raw/SIMD spill slot index to negative `x29` byte offset.
pub fn xa_be_a64_fr_raw_map(fr: Val) -> Val {
    al_at(fr, 11)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp0.
pub fn xa_be_a64_fr_tmp0(fr: Val) -> Val {
    al_at(fr, 12)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp1.
pub fn xa_be_a64_fr_tmp1(fr: Val) -> Val {
    al_at(fr, 13)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp2.
pub fn xa_be_a64_fr_tmp2(fr: Val) -> Val {
    al_at(fr, 14)
}

/// Frame accessor: negative `x29` offset of 16B-aligned backend scratch slot tmp3.
pub fn xa_be_a64_fr_tmp3(fr: Val) -> Val {
    al_at(fr, 15)
}

/// Frame accessor: total 16B-aligned bytes subtracted from `sp` below saved `(x29, x30)`.
pub fn xa_be_a64_fr_tot_below(fr: Val) -> Val {
    al_at(fr, 16)
}

/// Frame accessor: map from vreg id to normalized representation (`"val"`, `"f64"`, `"simd"`, etc.).
pub fn xa_be_a64_fr_vrep_m(fr: Val) -> Val {
    al_at(fr, 17)
}

/// Frame accessor: whether any vreg uses 128-bit SIMD, forcing 16-byte Q-register saves/moves.
pub fn xa_be_a64_fr_has_simd(fr: Val) -> Val {
    al_at(fr, 18)
}

/// Frame accessor: lookup set of live vreg ids used to elide stores to dead parameters/destinations.
pub fn xa_be_a64_fr_live_m(fr: Val) -> Val {
    al_at(fr, 19)
}

/// Frame accessor: profiler function id from `(prof-fid N)`, or nil when unprofiled.
pub fn xa_be_a64_fr_prof_fid(fr: Val) -> Val {
    al_at(fr, 20)
}

/// Frame accessor: negative `x29` offset of the 8-byte `CNTVCT_EL0` entry timestamp slot.
pub fn xa_be_a64_fr_prof_off(fr: Val) -> Val {
    al_at(fr, 21)
}

/// Frame accessor: lowest negative `x29` offset anchoring `l.alloca` raw stack buffers.
pub fn xa_be_a64_fr_alloca_base(fr: Val) -> Val {
    al_at(fr, 22)
}

/// Frame accessor: map from `l.alloca` destination vreg name to offset relative to `alloca-base`.
pub fn xa_be_a64_fr_alloca_map(fr: Val) -> Val {
    al_at(fr, 23)
}

/// Frame accessor: byte offset below `x29` immediately after spills and optional profiler slot.
pub fn xa_be_a64_fr_pos_after_prof(fr: Val) -> Val {
    al_at(fr, 24)
}

/// Frame accessor: pre-resolved `vname -> xloc` operand map built once per function.
pub fn xa_be_a64_fr_xloc_map(fr: Val) -> Val {
    al_at(fr, 25)
}

/// Frame accessor: bytes of the Tier-2 outgoing argument area reserved below the frame (0 for hand-built frames), so
/// frame trimming never shrinks it.
pub fn xa_be_a64_fr_tier2_out_bytes(fr: Val) -> Val {
    if (fr.len() > 26) {
        al_at(fr, 26)
    } else {
        0
    }
}

/// Test whether an AIR attribute list has a truthy flag (bare attribute or `(key val)`).
pub fn xa_be_a64_attr_flag_p(attrs: Val, key: Val) -> Val {
    let h = xa_air_v_get_attr(attrs, key);
    if h.is_none() {
        xa_air_v_has_attr_p(attrs, key)
    } else {
        (!tail(h).is_none())
    }
}

/// Validate that all switch arms have fixnum-sized integer keys and compute their `[min, max]` range.
pub fn xa_be_a64_switch_jtbl_scan(arms: Val, mn: Val, mx: Val, n: Val) -> Val {
    if arms.is_none() {
        vec![n, mn, mx]
    } else {
        let key = xa_air_v_op_arg1(head(arms));
        if ((!numberp(key)) || f64p(key) || (!al_truthy(&(xa_be_a64_fixnum_fits(key))))) {
            None
        } else {
            let nmn = (if (mn.is_none() || (key < mn)) { key } else { mn });
            let nmx = (if (mx.is_none() || (key > mx)) { key } else { mx });
            xa_be_a64_switch_jtbl_scan(tail(arms), nmn, nmx, al_wrap((n + 1)))
        }
    }
}

/// Check if a switch qualifies for dense jump-table dispatch (>=4 integer arms, span <= 256, dense)
/// and return its jump-table metadata.
pub fn xa_be_a64_switch_jtbl_info(args: Val, valtbl: Val) -> Val {
    if (!pairp(args)) {
        None
    } else {
        let op_scrut = head(args);
        let sty = xa_air_v_op_type(op_scrut, valtbl);
        let scrut_val_p = xa_air_v_type_is_p(sty, "val");
        let rev_rest = reverse(tail(args));
        let def_bref = head(rev_rest);
        let arms = reverse(tail(rev_rest));
        let sc = xa_be_a64_switch_jtbl_scan(arms, None, None, 0);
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

/// Find the maximum raw spill slot index across allocated vregs and mark which indices are 16B SIMD slots.
pub fn xa_be_a64_scan_raw_slots(vregs: Val, i: Val, n: Val, loc_map: Val, simd_m: Val, max_idx: Val) -> Val {
    if (i >= n) {
        cons(simd_m, max_idx)
    } else {
        let vr = al_vec_ref(vregs, i);
        let vid = xa_air_ra_vreg_id(vr);
        let rep = xa_air_ra_vreg_rep(vr);
        let loc = xa_be_a64_ra_loc(loc_map, vid);
        if ((!loc.is_none()) && al_truthy(&(xa_air_ra_raw_slot_p(loc)))) {
            let sidx = nth(1, loc);
            let nmax = (if (sidx > max_idx) { sidx } else { max_idx });
            let nsm = (if (rep == "simd") { map_put(simd_m, sidx, true) } else { simd_m });
            xa_be_a64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, nsm, nmax)
        } else {
            xa_be_a64_scan_raw_slots(vregs, al_wrap((i + 1)), n, loc_map, simd_m, max_idx)
        }
    }
}

/// Detect whether any MIR vreg has `"simd"` representation so FPR moves preserve all 128 bits.
pub fn xa_be_a64_vregs_has_simd_p(vregs: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if (xa_air_ra_vreg_rep(al_vec_ref(vregs, i)) == "simd") {
        true
    } else {
        xa_be_a64_vregs_has_simd_p(vregs, al_wrap((i + 1)), n)
    }
}

/// Partition raw spill slot indices 0..max into 16-byte SIMD slots and 8-byte scalar slots.
pub fn xa_be_a64_split_raw_slots(i: i64, max_idx: i64, simd_m: Val, s16_acc: XaBeA64I64List, s8_acc: XaBeA64I64List) -> (XaBeA64I64List, XaBeA64I64List) {
    if (i > max_idx) {
        cons(reverse(s16_acc), reverse(s8_acc))
    } else if simd_m.contains_key(i) {
        xa_be_a64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, cons(i, s16_acc), s8_acc)
    } else {
        xa_be_a64_split_raw_slots(al_wrap((i + 1)), max_idx, simd_m, s16_acc, cons(i, s8_acc))
    }
}

/// Assign 16-byte-aligned negative `x29` offsets to SIMD spill slots.
pub fn xa_be_a64_map_16b_slots(slots: XaBeA64I64List, base_pos: i64, m: XaBeA64SlotMap) -> XaBeA64SlotMap {
    if slots.is_none() {
        m
    } else {
        let npos = al_wrap((base_pos + 16));
        xa_be_a64_map_16b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))
    }
}

/// Assign 8-byte negative `x29` offsets to scalar raw spill slots.
pub fn xa_be_a64_map_8b_slots(slots: XaBeA64I64List, base_pos: i64, m: XaBeA64SlotMap) -> XaBeA64SlotMap {
    if slots.is_none() {
        m
    } else {
        let npos = al_wrap((base_pos + 8));
        xa_be_a64_map_8b_slots(tail(slots), npos, map_put(m, head(slots), al_wrap((0 - npos))))
    }
}

/// Extract callee-saved GC-root register names from RA's `saved-roots` descriptor list.
pub fn xa_be_a64_extract_root_regs(saved_roots: Val, acc: XaBeA64StrList) -> XaBeA64StrList {
    if saved_roots.is_none() {
        reverse(acc)
    } else {
        let it = head(saved_roots);
        let r = (if pairp(it) { tail(it) } else { it });
        xa_be_a64_extract_root_regs(tail(saved_roots), cons(r, acc))
    }
}

/// Assign 8-byte negative `x29` save offsets to a list of callee-saved register names.
pub fn xa_be_a64_map_saved_regs(regs: XaBeA64StrList, base_pos: i64, acc: XaBeA64RegOffList) -> XaBeA64RegOffList {
    if regs.is_none() {
        reverse(acc)
    } else {
        let npos = al_wrap((base_pos + 8));
        xa_be_a64_map_saved_regs(tail(regs), npos, cons(cons(head(regs), al_wrap((0 - npos))), acc))
    }
}

/// Count GPR versus FP/SIMD function parameters.
pub fn xa_be_a64_count_params_kinds(params: Val, gcnt: i64, fcnt: i64) -> XaBeA64I64Pair {
    if params.is_none() {
        cons(gcnt, fcnt)
    } else {
        let pty = xa_air_v_param_type(head(params));
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if pty.is_none() { "val" } else { pty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_a64_count_params_kinds(tail(params), gcnt, al_wrap((fcnt + 1)))
        } else {
            xa_be_a64_count_params_kinds(tail(params), al_wrap((gcnt + 1)), fcnt)
        }
    }
}

/// Count GPR versus FP/SIMD arguments to detect register-ABI overflow (>8 GPR or >8 FPR).
pub fn xa_be_a64_count_args_kinds(args: Val, gcnt: i64, fcnt: i64, valtbl: Val) -> XaBeA64I64Pair {
    if args.is_none() {
        cons(gcnt, fcnt)
    } else {
        let oty = xa_air_v_op_type(head(args), valtbl);
        let rk = xa_air_ra_rep_kind(xa_air_ra_norm_rep((if oty.is_none() { "val" } else { oty })));
        if (al_eq(rk, sym("fp")) || al_eq(rk, sym("simd"))) {
            xa_be_a64_count_args_kinds(tail(args), gcnt, al_wrap((fcnt + 1)), valtbl)
        } else {
            xa_be_a64_count_args_kinds(tail(args), al_wrap((gcnt + 1)), fcnt, valtbl)
        }
    }
}

/// Scan all blocks and terminators to determine if the function makes any call (disqualifying frameless leaves).
pub fn xa_be_a64_fn_has_any_call_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let term = xa_air_blk_term(blk);
        let tm_op = (if term.is_none() { "" } else { xa_air_term_op(term).to_string() });
        if (al_truthy(&(xa_be_a64_insts_have_call_p(insts, 0, ni))) ||
            (tm_op == "tailcall.clo") ||
            (tm_op == "tailcall.rt") ||
            (tm_op == "h.catch-ret") ||
            ((tm_op == "trap") &&
                pairp(xa_air_term_args(term)) &&
                (xa_air_v_op_arg1(head(xa_air_term_args(term))).to_string() == "user"))) {
            true
        } else {
            xa_be_a64_fn_has_any_call_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Check whether a block contains any `call.ext.raw` instruction.
pub fn xa_be_a64_blk_has_raw_ext_p(insts: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if ((xa_air_inst_op(xa_air_v_inst_at(insts, i))).to_string() == "call.ext.raw") {
        true
    } else {
        xa_be_a64_blk_has_raw_ext_p(insts, al_wrap((i + 1)), n)
    }
}

/// Check whether any block in `blks` contains `call.ext.raw`.
pub fn xa_be_a64_blks_have_raw_ext_p(blks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let insts = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
        if al_truthy(&(xa_be_a64_blk_has_raw_ext_p(insts, 0, xa_air_v_ninsts(insts)))) {
            true
        } else {
            xa_be_a64_blks_have_raw_ext_p(blks, al_wrap((i + 1)), n)
        }
    }
}

/// Return true when `air-fn` runs without an Alien TC (`no-tc` attr or `noguard` + `call.ext.raw`),
/// so `ret` must never touch `[x28 + 224]`.
pub fn xa_be_a64_fn_no_tc_p(air_fn: Val) -> Val {
    let fattrs = xa_air_fn_attrs(air_fn);
    al_or(
        xa_air_v_has_attr_p(fattrs, "no-tc"),
        || if al_truthy(&(xa_air_v_has_attr_p(fattrs, "noguard"))) {
            {
                let blks = xa_air_fn_blocks(air_fn);
                xa_be_a64_blks_have_raw_ext_p(blks, 0, xa_air_v_nblks(blks))
            }
        } else {
            None
        }
    )
}

/// Check whether a block contains any call, allocation, write barrier, arena, catch, or memset op.
pub fn xa_be_a64_insts_have_call_p(insts: Val, i: Val, n: Val) -> Val {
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
            (op == "call.ext") ||
            (op == "call.ext.raw") ||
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
            xa_be_a64_insts_have_call_p(insts, al_wrap((i + 1)), n)
        }
    }
}

/// Compute peak GC-rooted staging slots required by one instruction across a safepoint.
pub fn xa_be_a64_inst_stage_need(ins: Val) -> Val {
    let op = xa_air_inst_op(ins).to_string();
    let args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    if ((op == "call.clo") || (op == "h.mv.call")) {
        xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
    } else if (op == "call.rt") {
        let rt_name = xa_air_v_callee_name(args);
        if (stringp(rt_name) && al_truthy(&(xa_be_a64_rt_variadic_p(rt_name)))) {
            xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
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

/// Compute GC-rooted staging slots required by `tailcall.clo`, variadic `tailcall.rt`, or user `trap`.
pub fn xa_be_a64_term_stage_need(term: Val) -> Val {
    if term.is_none() {
        0
    } else {
        let op = xa_air_term_op(term).to_string();
        let args = xa_air_term_args(term);
        if (op == "tailcall.clo") {
            xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
        } else if (op == "tailcall.rt") {
            let rt_name = xa_air_v_callee_name(args);
            if (stringp(rt_name) && al_truthy(&(xa_be_a64_rt_variadic_p(rt_name)))) {
                xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
            } else {
                0
            }
        } else if (op == "trap") {
            if (pairp(args) && (xa_air_v_op_arg1(head(args)).to_string() == "user")) {
                xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
            } else {
                0
            }
        } else {
            0
        }
    }
}

/// Compute the maximum staging slot requirement across a block's instructions.
pub fn xa_be_a64_blk_max_stage(insts: Val, i: Val, n: Val, mx: Val) -> Val {
    if (i >= n) {
        mx
    } else {
        let need = xa_be_a64_inst_stage_need(xa_air_v_inst_at(insts, i));
        xa_be_a64_blk_max_stage(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need))
    }
}

/// Compute the peak GC-rooted staging slot count across all blocks and terminators of a function.
pub fn xa_be_a64_fn_max_stage(blks: Val, i: Val, n: Val, mx: Val) -> Val {
    if (i >= n) {
        mx
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let m1 = xa_be_a64_blk_max_stage(insts, 0, xa_air_v_ninsts(insts), mx);
        let m2 = xa_be_a64_term_stage_need(xa_air_blk_term(blk));
        xa_be_a64_fn_max_stage(blks, al_wrap((i + 1)), n, xa_be_a64_max2(m1, m2))
    }
}

/// Check whether a resolved parallel-copy move list references frame-relative scratch slots.
pub fn xa_be_a64_movs_need_tmp_p(movs: Val) -> Val {
    if movs.is_none() {
        None
    } else if al_truthy(&({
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
                            (al_eq(head(d), sym("simd-tmp")) || al_eq(head(d), sym("simd-tmp2")))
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
                            (al_eq(head(s), sym("simd-tmp")) || al_eq(head(s), sym("simd-tmp2")))
                        )
                    )
                )
            )
        )
    })) {
        true
    } else {
        xa_be_a64_movs_need_tmp_p(tail(movs))
    }
}

/// Check whether any RA parallel copy in the function requires frame scratch slots.
pub fn xa_be_a64_parcopies_need_tmp_p(pcs: Val) -> Val {
    if pcs.is_none() {
        None
    } else if al_truthy(&(xa_be_a64_movs_need_tmp_p(nth(2, head(pcs))))) {
        true
    } else {
        xa_be_a64_parcopies_need_tmp_p(tail(pcs))
    }
}

/// Detect terminators (>8 GPR / >=2 FP tailcalls, jump-table switches, MV ret) that may need `x29` scratch slots.
pub fn xa_be_a64_term_may_use_tmp_p(tm: Val, valtbl: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        let op = xa_air_term_op(tm).to_string();
        let args = xa_air_term_args(tm);
        al_or(
            if ((op == "tailcall") || (op == "tailcall.u") || (op == "tailcall.rt")) {
                if pairp(args) {
                    {
                        let kc = xa_be_a64_count_args_kinds(tail(args), 0, 0, valtbl);
                        ((head(kc) > 8) || (tail(kc) >= 2))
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
                            (!(xa_be_a64_switch_jtbl_info(args, valtbl)).is_none())
                        )
                    )
                ) ||
                ((op == "ret") && (xa_list_len(args) > 1))
            )
        )
    }
}

/// Check whether any block terminator in a function may require frame scratch slots.
pub fn xa_be_a64_fn_uses_tmp_p(blks: Val, i: Val, n: Val, valtbl: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        if al_truthy(&(xa_be_a64_term_may_use_tmp_p(xa_air_blk_term(blk), valtbl))) {
            true
        } else {
            xa_be_a64_fn_uses_tmp_p(blks, al_wrap((i + 1)), n, valtbl)
        }
    }
}

/// Build a lookup set of vreg ids with valid live-interval starts (filtering unused params/defs).
pub fn xa_be_a64_live_vids_map(ivs: Val, m: Val) -> Val {
    if ivs.is_none() {
        m
    } else {
        let iv = head(ivs);
        let s = xa_air_ra_iv_start(iv);
        xa_be_a64_live_vids_map(tail(ivs), (if (s >= 0) { map_put(m, xa_air_ra_iv_vid(iv), true) } else { m }))
    }
}

/// Single-pass scan for `(list max-stage has-call has-sw has-fp)` over all A64 blocks/instructions.
pub fn xa_be_a64_scan_blk_frame(insts: Val, i: Val, n: Val, mx: Val, hc: Val, hfp: Val) -> Val {
    if (i >= n) {
        vec![mx, hc, hfp]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_be_a64_op_str(xa_air_inst_op(ins));
        let c0 = (if (op.len() > 0) { al_at(op, 0) } else { 0 });
        if (c0 == 108) {
            let c2 = (if (op.len() > 2) { al_at(op, 2) } else { 0 });
            if ((c2 == 97) && (op == "l.alloc")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true, hfp)
            } else if ((c2 == 97) && (op == "l.alloc.fill")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, 1), true, hfp)
            } else if (((c2 == 115) && (op == "l.store.wb")) || ((c2 == 109) && (op == "l.memset"))) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true, hfp)
            } else if ((c2 == 102) && (op == "l.fp.get")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc, true)
            } else {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc, hfp)
            }
        } else if (c0 == 99) {
            if ((op == "call") || (op == "call.u") || (op == "call.ext") || (op == "call.ext.raw")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true, hfp)
            } else if (op == "call.clo") {
                let need = xa_be_a64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)));
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true, hfp)
            } else if (op == "call.rt") {
                let args = xa_air_inst_args(ins);
                let rt_name = xa_air_v_callee_name(args);
                let need = if (stringp(rt_name) && al_truthy(&(xa_be_a64_rt_variadic_p(rt_name)))) {
                    xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)))
                } else {
                    0
                };
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true, hfp)
            } else {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc, hfp)
            }
        } else if (c0 == 104) {
            if (op == "h.mv.call") {
                let need = xa_be_a64_max2(0, al_wrap((xa_list_len(xa_air_inst_args(ins)) - 1)));
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true, hfp)
            } else if (op == "h.arena.exit") {
                let need = (if (xa_list_len(xa_air_inst_dsts(ins)) > 1) { xa_list_len(xa_air_inst_args(ins)) } else { 0 });
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, need), true, hfp)
            } else if (op == "h.clo.new") {
                let na = xa_list_len(xa_air_inst_args(ins));
                if (na > 1) {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, xa_be_a64_max2(mx, na), true, hfp)
                } else {
                    xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc, hfp)
                }
            } else if ((op == "h.arena.enter") || (op == "h.catch.enter")) {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, true, hfp)
            } else {
                xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc, hfp)
            }
        } else {
            xa_be_a64_scan_blk_frame(insts, al_wrap((i + 1)), n, mx, hc, hfp)
        }
    }
}

/// Scan all blocks for peak staging slots, call presence, switch presence, and `l.fp.get` usage in one pass.
pub fn xa_be_a64_scan_fn_frame(blks: Val, i: Val, n: Val, mx: Val, hc: Val, hsw: Val, hfp: Val) -> Val {
    if (i >= n) {
        vec![mx, hc, hsw, hfp]
    } else {
        let blk = xa_air_v_blk_at(blks, i);
        let insts = xa_air_blk_insts(blk);
        let r1 = xa_be_a64_scan_blk_frame(insts, 0, xa_air_v_ninsts(insts), mx, hc, hfp);
        let mx1 = nth(0, r1);
        let hc1 = nth(1, r1);
        let hfp1 = nth(2, r1);
        let term = xa_air_blk_term(blk);
        if term.is_none() {
            xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1, hsw, hfp1)
        } else {
            let tm_op = xa_be_a64_op_str(xa_air_term_op(term));
            if ((tm_op == "tailcall.clo") || (tm_op == "tailcall.rt")) {
                let tneed = xa_be_a64_term_stage_need(term);
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_a64_max2(mx1, tneed), true, hsw, hfp1)
            } else if (tm_op == "trap") {
                let targs = xa_air_term_args(term);
                let user_p = (pairp(targs) && (xa_be_a64_op_str(xa_air_v_op_arg1(head(targs))) == "user"));
                let tneed = (if al_truthy(&(user_p)) { xa_be_a64_max2(0, al_wrap((xa_list_len(targs) - 1))) } else { 0 });
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, xa_be_a64_max2(mx1, tneed), (if al_truthy(&(hc1)) { hc1 } else { user_p }), hsw, hfp1)
            } else if (tm_op == "h.catch-ret") {
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, true, hsw, hfp1)
            } else if (tm_op == "switch") {
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1, true, hfp1)
            } else {
                xa_be_a64_scan_fn_frame(blks, al_wrap((i + 1)), n, mx1, hc1, hsw, hfp1)
            }
        }
    }
}

/// Read a vreg's allocated location from the dense RA result, or a legacy fixture map.
pub fn xa_be_a64_ra_loc(locs: Val, vid: Val) -> Val {
    if vecp(locs) {
        if vid.is_none() {
            None
        } else {
            al_vec_ref(locs, vid)
        }
    } else {
        locs.get(vid)
    }
}

/// Resolve static locations once in vreg order, including nil for unallocated registers.
// local
fn xa_be_a64_build_xlocs(vregs: Val, i: Val, n: Val, locs: Val, fr: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let vr = al_vec_ref(vregs, i);
        let loc = xa_be_a64_ra_loc(locs, xa_air_ra_vreg_id(vr));
        let xloc = if loc.is_none() {
            None
        } else {
            xa_be_a64_resolve_loc_typed(loc, (xa_air_ra_vreg_rep(vr) == "simd"), fr)
        };
        xa_be_a64_build_xlocs(vregs, al_wrap((i + 1)), n, locs, fr, cons(xloc, acc))
    }
}

/// Compute the complete 16B-aligned AArch64 stack frame layout using a precomputed `(max-stage has-call has-sw has-fp)` scan.
pub fn xa_be_a64_build_frame_with_scan(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val, fscan: Val, force_frame_p: Val) -> Val {
    let blks = xa_air_fn_blocks(air_fn);
    let nb = xa_air_v_nblks(blks);
    let vregs = xa_air_ra_mfn_vregs(mfn);
    let nv = vregs.len();
    let loc_map = al_or(xa_air_ra_res_loc_vec(ra_res), || xa_air_ra_res_loc_map(ra_res));
    let ra_counted = xa_air_ra_res_counted_p(ra_res);
    let ra_ngc = xa_air_ra_res_n_gc_slots(ra_res);
    let fscan1 = if fscan.is_none() {
        xa_be_a64_scan_fn_frame(blks, 0, nb, 0, None, None, None)
    } else {
        fscan
    };
    let max_stage = nth(0, fscan1);
    let has_call = nth(1, fscan1);
    let has_simd = xa_be_a64_vregs_has_simd_p(vregs, 0, nv);
    let live_m = xa_be_a64_live_vids_map(xa_air_ra_ivinfo_ivs(xa_air_ra_res_ivinfo(ra_res)), HashMap::new());
    let saved_roots = xa_be_a64_extract_root_regs(xa_air_ra_res_saved_roots(ra_res), None);
    let saved_rawsave = xa_air_ra_res_saved_rawsave(ra_res);
    let saved_fpsave = xa_air_ra_res_saved_fpsave(ra_res);
    let k_roots = xa_list_len(saved_roots);
    let eff_counted = (if al_truthy(&(ra_counted)) { ra_counted } else { (max_stage > 0) });
    let eff_ngc_ra = if al_truthy(&(eff_counted)) {
        (if al_truthy(&(ra_counted)) { ra_ngc } else { k_roots })
    } else {
        0
    };
    let n_tot0 = (if al_truthy(&(eff_counted)) { al_wrap((eff_ngc_ra + max_stage)) } else { 0 });
    let n_tot = if (al_truthy(&(eff_counted)) && (al_mod(al_wrap((1 + n_tot0)), 2) == 1)) {
        al_wrap((n_tot0 + 1))
    } else {
        n_tot0
    };
    let stage_start = eff_ngc_ra;
    let rscan = xa_be_a64_scan_raw_slots(vregs, 0, nv, loc_map, HashMap::new(), -1);
    let simd_m = head(rscan);
    let max_raw_idx = xa_be_a64_plan_max_raw(xa_air_ra_res_save_plan(ra_res), tail(rscan));
    let has_raw = (max_raw_idx >= 0);
    let prof_h = xa_air_v_get_attr(xa_air_fn_attrs(air_fn), "prof-fid");
    let prof_fid = (if ((!prof_h.is_none()) && numberp(tail(prof_h))) { tail(prof_h) } else { None });
    let alloca_scan = xa_air_ra_scan_allocas(air_fn);
    let total_alloca_bytes = head(alloca_scan);
    let alloca_offs_map = tail(alloca_scan);
    let has_alloca = (total_alloca_bytes > 0);
    let isr_p = xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "isr");
    let t2_out = xa_be_a64_tier2_out_bytes(air_fn);
    let can_frameless_base = (
        (!al_truthy(&(force_frame_p))) &&
        (
            (t2_out == 0) &&
            (
                (!al_truthy(&(xa_be_a64_tier2_in_p(air_fn)))) &&
                (
                    (!al_truthy(&(eff_counted))) &&
                    (
                        (!al_truthy(&(isr_p))) &&
                        (
                            (!al_truthy(&(has_call))) &&
                            (
                                (!al_truthy(&(has_simd))) &&
                                (
                                    saved_roots.is_none() &&
                                    (
                                        saved_rawsave.is_none() &&
                                        (
                                            saved_fpsave.is_none() &&
                                            ((!al_truthy(&(has_raw))) && (prof_fid.is_none() && (!al_truthy(&(has_alloca)))))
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
    let frameless_p = if al_truthy(&(can_frameless_base)) {
        (
            (!al_truthy(&(xa_be_a64_parcopies_need_tmp_p(xa_air_ra_res_parcopies(ra_res))))) &&
            (!(al_truthy(&(xa_be_a64_fn_uses_tmp_p(blks, 0, nb, xa_air_fn_valtbl(air_fn))))))
        )
    } else {
        None
    };
    let rsplit = if al_truthy(&(has_raw)) {
        xa_be_a64_split_raw_slots(0, max_raw_idx, simd_m, None, None)
    } else {
        cons(None, None)
    };
    let s16 = head(rsplit);
    let s8 = tail(rsplit);
    let n16 = xa_list_len(s16);
    let n8 = xa_list_len(s8);
    let top_used = al_wrap((8 * al_wrap((1 + n_tot))));
    let pos_after_16 = if (n16 > 0) {
        {
            let first16 = xa_be_a64_align_up(top_used, 16);
            al_wrap((first16 + al_wrap((16 * n16))))
        }
    } else {
        top_used
    };
    let rmap0 = if (n16 > 0) {
        xa_be_a64_map_16b_slots(s16, xa_be_a64_align_up(top_used, 16), HashMap::new())
    } else {
        HashMap::new()
    };
    let saved_raw_regs = (if al_truthy(&(eff_counted)) { None } else { (if al_truthy(&(isr_p)) { xa_append_fast(
        saved_roots,
        vec![
            "x16",
            "x17",
            "x1",
            "x2",
            "x3",
            "x4",
            "x5",
            "x6",
            "x7",
            "x8",
            "x9",
            "x10",
            "x11",
            "x12",
            "x13",
            "x14",
            "x15"
        ]
    ) } else { saved_roots }) });
    let saved_raw_offs = xa_be_a64_map_saved_regs(saved_raw_regs, pos_after_16, None);
    let pos_after_rr = al_wrap((pos_after_16 + al_wrap((8 * xa_list_len(saved_raw_regs)))));
    let saved_rawsave_offs = xa_be_a64_map_saved_regs(saved_rawsave, pos_after_rr, None);
    let pos_after_rs = al_wrap((pos_after_rr + al_wrap((8 * xa_list_len(saved_rawsave)))));
    let saved_fpsave_offs = xa_be_a64_map_saved_regs(saved_fpsave, pos_after_rs, None);
    let pos_after_fs = al_wrap((pos_after_rs + al_wrap((8 * xa_list_len(saved_fpsave)))));
    let rmap1 = xa_be_a64_map_8b_slots(s8, pos_after_fs, rmap0);
    let pos_after_8 = al_wrap((pos_after_fs + al_wrap((8 * n8))));
    let prof_off = (if prof_fid.is_none() { 0 } else { al_wrap((0 - al_wrap((pos_after_8 + 8)))) });
    let pos_after_prof = (if prof_fid.is_none() { pos_after_8 } else { al_wrap((pos_after_8 + 8)) });
    let tmp_base = xa_be_a64_align_up(pos_after_prof, 16);
    let tmp0_off = al_wrap((0 - al_wrap((tmp_base + 16))));
    let tmp1_off = al_wrap((0 - al_wrap((tmp_base + 32))));
    let tmp2_off = al_wrap((0 - al_wrap((tmp_base + 48))));
    let tmp3_off = al_wrap((0 - al_wrap((tmp_base + 64))));
    let alloca_start_pos = xa_be_a64_align_up(al_wrap((tmp_base + 64)), 16);
    let alloca_end_pos = xa_be_a64_align_up(al_wrap((alloca_start_pos + total_alloca_bytes)), 16);
    let alloca_base_fp_off = (if al_truthy(&(has_alloca)) { al_wrap((0 - alloca_end_pos)) } else { 0 });
    let total_below = (if al_truthy(&(frameless_p)) { 0 } else { (if al_truthy(&(has_alloca)) { al_wrap((alloca_end_pos + t2_out)) } else { al_wrap((xa_be_a64_align_up(al_wrap((tmp_base + 64)), 16) + t2_out)) }) });
    let fr = vec![
        sym("a64-frame"),
        eff_counted,
        frameless_p,
        eff_ngc_ra,
        max_stage,
        n_tot,
        stage_start,
        saved_roots,
        saved_raw_offs,
        saved_rawsave_offs,
        saved_fpsave_offs,
        rmap1,
        tmp0_off,
        tmp1_off,
        tmp2_off,
        tmp3_off,
        total_below,
        vrep_m,
        has_simd,
        live_m,
        prof_fid,
        prof_off,
        alloca_base_fp_off,
        alloca_offs_map,
        pos_after_prof,
        None,
        t2_out
    ];
    map_put(fr, 25, xa_be_a64_build_xlocs(vregs, 0, nv, loc_map, fr, None))
}

/// Compute the complete 16B-aligned AArch64 stack frame layout: counted GC area, callee-saved
/// roots/raw/FP regs, 16B SIMD + 8B raw spill offsets, tmp0..tmp3, prof slot, and l.alloca area.
pub fn xa_be_a64_build_frame_opts(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val, force_frame_p: Val) -> Val {
    xa_be_a64_build_frame_with_scan(air_fn, mfn, ra_res, vrep_m, None, force_frame_p)
}

/// Build an AArch64 frame descriptor allowing optimistic frameless leaf emission.
pub fn xa_be_a64_build_frame(air_fn: Val, mfn: Val, ra_res: Val, vrep_m: Val) -> Val {
    xa_be_a64_build_frame_opts(air_fn, mfn, ra_res, vrep_m, None)
}

/// Convert an RA location (reg name, gc-slot, raw/simd-slot, scratch/tmp) into a concrete AArch64 operand.
pub fn xa_be_a64_resolve_loc_typed(loc: Val, simd_p: Val, fr: Val) -> Val {
    if stringp(loc) {
        let gid = xa_be_a64_gpr_id(loc);
        if (gid >= 0) {
            cons(sym("gpr"), gid)
        } else {
            let fid = xa_be_a64_fpr_id(loc);
            if (fid >= 0) {
                cons(sym("fpr"), fid)
            } else {
                panic!("{}", concat("Unknown A64 register: ", loc));
            }
        }
    } else if pairp(loc) {
        let tag = head(loc);
        if al_eq(tag, sym("gc-slot")) {
            cons(sym("mem"), al_wrap((-16 - al_wrap((8 * nth(1, loc))))))
        } else if al_eq(tag, sym("raw-slot")) {
            let off = xa_be_a64_fr_raw_map(fr).get(nth(1, loc));
            if off.is_none() {
                panic!("{}", concat("Missing raw-slot offset: ", (nth(1, loc)).to_string()));
            } else {
                cons((if al_truthy(&(simd_p)) { sym("mem-simd") } else { sym("mem") }), off)
            }
        } else if al_eq(tag, sym("simd-slot")) {
            let off = xa_be_a64_fr_raw_map(fr).get(nth(1, loc));
            if off.is_none() {
                panic!("{}", concat("Missing simd-slot offset: ", (nth(1, loc)).to_string()));
            } else {
                cons(sym("mem-simd"), off)
            }
        } else if al_eq(tag, sym("scratch-slot")) {
            cons(sym("mem"), xa_be_a64_fr_tmp0(fr))
        } else if al_eq(tag, sym("fp-tmp")) {
            cons(sym("mem-16tmp"), xa_be_a64_fr_tmp0(fr))
        } else if al_eq(tag, sym("fp-tmp2")) {
            cons(sym("mem-16tmp"), xa_be_a64_fr_tmp1(fr))
        } else if al_eq(tag, sym("simd-tmp")) {
            cons(sym("mem-simd"), xa_be_a64_fr_tmp0(fr))
        } else if al_eq(tag, sym("simd-tmp2")) {
            cons(sym("mem-simd"), xa_be_a64_fr_tmp1(fr))
        } else {
            panic!("{}", concat("Unsupported A64 loc: ", format_sexp(loc)));
        }
    } else {
        panic!("{}", concat("Invalid A64 loc: ", format_sexp(loc)));
    }
}

/// Resolve an RA location to a non-SIMD concrete AArch64 operand.
pub fn xa_be_a64_resolve_loc(loc: Val, fr: Val) -> Val {
    xa_be_a64_resolve_loc_typed(loc, None, fr)
}

/// Compute the `x29` byte offset for counted GC slot `s`: `-16 - 8*s` (below `[x29 - 8]` slot count).
pub fn xa_be_a64_gc_slot_off(s: Val) -> Val {
    al_wrap((-16 - al_wrap((8 * s))))
}

/// Compute the `x29` byte offset for reusable GC staging slot `idx`.
pub fn xa_be_a64_stage_slot_off(fr: Val, idx: Val) -> Val {
    xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + idx)))
}

/// Return the lowest `x29` offset of a reverse-staged argv array so `[argv + 8*j]` increases with `j`.
pub fn xa_be_a64_stage_argv_off(fr: Val, argc: Val) -> Val {
    xa_be_a64_gc_slot_off(al_wrap((xa_be_a64_fr_stage_start(fr) + al_wrap((argc - 1)))))
}

/// State threaded through codegen: (list acc cold-acc cmod)
/// Prepend one AArch64 IR instruction onto the hot code accumulator.
pub fn xa_be_a64_emit(ins: Val, st: Val) -> Val {
    cons(cons(ins, head(st)), tail(st))
}

/// Prepend one AArch64 IR instruction onto the out-of-line cold code accumulator.
pub fn xa_be_a64_emit_cold(ins: Val, st: Val) -> Val {
    let t1 = tail(st);
    cons(head(st), cons(cons(ins, head(t1)), tail(t1)))
}

/// Allocate a fresh numeric/local code label from `cmod` while preserving codegen accumulators.
pub fn xa_be_a64_new_lbl(pfx: Val, st: Val) -> Val {
    let t1 = tail(st);
    let lp = xa_cmod_label(pfx, head(tail(t1)));
    cons(head(lp), cons(head(st), cons(head(t1), cons(tail(lp), None))))
}

/// Allocate a unique parallel-safe static data label carrying the module's object prefix.
pub fn xa_be_a64_new_data_lbl(pfx: Val, st: Val) -> Val {
    let t1 = tail(st);
    let lp = xa_cmod_next_id(head(tail(t1)));
    let cm1 = tail(lp);
    cons(xa_obj_sym(pfx, head(lp), cm1), cons(head(st), cons(head(t1), cons(cm1, None))))
}

/// Emit a 64-bit immediate load into `reg` directly onto codegen state.
pub fn xa_be_a64_emit_imm64(reg: Val, val: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_imm64_onto(reg, val, head(st)), tail(st))
}

/// Emit `rd = rn + off` directly onto codegen state.
pub fn xa_be_a64_emit_add_off(rd: Val, rn: Val, off: Val, tmp: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_add_off_onto(rd, rn, off, tmp, head(st)), tail(st))
}

/// Emit a typed load from `[rn + off]` directly onto codegen state.
pub fn xa_be_a64_emit_load_off(wk: Val, rt: Val, rn: Val, off: Val, tmp_hint: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_load_off_onto(wk, rt, rn, off, tmp_hint, head(st)), tail(st))
}

/// Emit a typed store to `[rn + off]` directly onto codegen state.
pub fn xa_be_a64_emit_store_off(wk: Val, rt: Val, rn: Val, off: Val, tmp_hint: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_store_off_onto(wk, rt, rn, off, tmp_hint, head(st)), tail(st))
}

/// Emit a logical bitmask operation (immediate or materialized via `tmp`) onto codegen state.
pub fn xa_be_a64_emit_bitm(bm_op: Val, rr_op: Val, rd: Val, rn: Val, val: Val, tmp: Val, st: Val) -> Val {
    cons(xa_be_a64_emit_bitm_op_onto(bm_op, rr_op, rd, rn, val, tmp, head(st)), tail(st))
}

/// Extract the GPR number (0..30) from a resolved operand, or -1 if memory/FPR.
pub fn xa_be_a64_op_gpr_id(xloc: Val) -> Val {
    if (pairp(xloc) && al_eq(head(xloc), sym("gpr"))) {
        tail(xloc)
    } else {
        -1
    }
}

/// Extract the FPR/SIMD register number (0..31) from a resolved operand, or -1 if memory/GPR.
pub fn xa_be_a64_op_fpr_id(xloc: Val) -> Val {
    if (pairp(xloc) && al_eq(head(xloc), sym("fpr"))) {
        tail(xloc)
    } else {
        -1
    }
}

/// Return the first candidate register id not in the forbidden list (defaulting to x8).
pub fn xa_be_a64_pick_temp_loop(cands: XaBeA64I64List, forbid: XaBeA64I64List) -> i64 {
    if cands.is_none() {
        8
    } else if al_truthy(&(xa_be_a64_in_list_p(head(cands), forbid))) {
        xa_be_a64_pick_temp_loop(tail(cands), forbid)
    } else {
        head(cands)
    }
}

/// Scratch temps from caller-saved x8..x15, x0..x7 (never x16/x17/x18/x26..x31)
pub fn xa_be_a64_pick_gpr_temp(forbid: XaBeA64I64List) -> i64 {
    xa_be_a64_pick_temp_loop(vec![11, 12, 13, 14, 15, 8, 9, 10, 0, 1, 2, 3, 4, 5, 6, 7], forbid)
}

/// Pick a temporary caller-saved FPR outside the forbidden list (preferring d29..d22, never d30/d31).
pub fn xa_be_a64_pick_fpr_temp(forbid: XaBeA64I64List) -> i64 {
    xa_be_a64_pick_temp_loop(vec![29, 28, 27, 26, 25, 24, 23, 22, 0, 1, 2, 3, 4, 5], forbid)
}

/// Load a resolved GPR, any `x29`-relative slot (8 bytes, the low lane of a 16-byte `mem-simd`/`mem-16tmp` slot such as
/// a parcopy FP cycle temp), or FPR operand into GPR `reg`; a dead (nil) location is a no-op, anything else fails closed.
pub fn xa_be_a64_load_gpr(xloc: Val, reg: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("gpr")) {
        if (val == reg) {
            st
        } else {
            xa_be_a64_emit(vec![sym("mov-rr"), reg, val], st)
        }
    } else if (al_eq(tag, sym("mem")) || al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_a64_emit_load_off(sym("x"), reg, 29, val, (if (reg == 17) { 16 } else { 17 }), st)
    } else if al_eq(tag, sym("fpr")) {
        xa_be_a64_emit(vec![sym("fmov-xd"), reg, val], st)
    } else if tag.is_none() {
        st
    } else {
        panic!("{}", concat("a64: GPR load from unsupported location ", format_sexp(xloc)));
    }
}

/// Store GPR `reg` into a resolved GPR, any `x29`-relative slot (8 bytes, including `mem-simd`/`mem-16tmp`), or FPR,
/// preserving `x16` via a temporary stack push if storing `x17` to a deep frame offset; nil is a no-op, else fail closed.
pub fn xa_be_a64_store_gpr(xloc: Val, reg: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("gpr")) {
        if (val == reg) {
            st
        } else {
            xa_be_a64_emit(vec![sym("mov-rr"), val, reg], st)
        }
    } else if (al_eq(tag, sym("mem")) || al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        if ((reg == 17) && (!(al_truthy(&(xa_be_a64_off_direct_p(val, 8)))))) {
            let __th_1 = st;
            let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
            let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 31, 0], __th_2);
            let __th_4 = xa_be_a64_emit_add_off(16, 29, val, 16, __th_3);
            let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 17, 16, 0], __th_4);
            let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 31, 0], __th_5);
            xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_6)
        } else {
            xa_be_a64_emit_store_off(sym("x"), reg, 29, val, (if (reg == 17) { 16 } else { 17 }), st)
        }
    } else if al_eq(tag, sym("fpr")) {
        xa_be_a64_emit(vec![sym("fmov-dx"), val, reg], st)
    } else if tag.is_none() {
        st
    } else {
        panic!("{}", concat("a64: GPR store to unsupported location ", format_sexp(xloc)));
    }
}

/// Load a resolved operand into FPR `freg`; FPR->FPR copies keep all 128 bits (`v-mov`) when SIMD is active. A dead
/// (nil) location is a no-op and any unknown location fails closed.
pub fn xa_be_a64_load_fpr(xloc: Val, freg: Val, fr: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("fpr")) {
        if (val == freg) {
            st
        } else if al_truthy(&(xa_be_a64_fr_has_simd(fr))) {
            xa_be_a64_emit(vec![sym("v-mov"), freg, val], st)
        } else {
            xa_be_a64_emit(vec![sym("fmov-dd"), freg, val], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_a64_emit_load_off(sym("d"), freg, 29, val, 17, st)
    } else if (al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_a64_emit_load_off(sym("q"), freg, 29, val, 17, st)
    } else if al_eq(tag, sym("gpr")) {
        xa_be_a64_emit(vec![sym("fmov-dx"), freg, val], st)
    } else if tag.is_none() {
        st
    } else {
        panic!("{}", concat("a64: FPR load from unsupported location ", format_sexp(xloc)));
    }
}

/// Save an FPR to `[base + off]` using 16B `str-q`/`stur-q` when SIMD is active, else 8B `str-d`/`stur-d`.
pub fn xa_be_a64_fpr_save_st(fr: Val, base: Val, off: Val, freg: Val, st: Val) -> Val {
    xa_be_a64_emit_store_off((if al_truthy(&(xa_be_a64_fr_has_simd(fr))) { sym("q") } else { sym("d") }), freg, base, off, 17, st)
}

/// Restore an FPR from `[base + off]` using 16B `ldr-q`/`ldur-q` when SIMD is active, else 8B `ldr-d`/`ldur-d`.
pub fn xa_be_a64_fpr_rest_st(fr: Val, freg: Val, base: Val, off: Val, st: Val) -> Val {
    xa_be_a64_emit_load_off((if al_truthy(&(xa_be_a64_fr_has_simd(fr))) { sym("q") } else { sym("d") }), freg, base, off, 17, st)
}

/// Store FPR `freg` into a resolved destination, preserving full 128-bit lanes when SIMD is active. A dead (nil)
/// location is a no-op and any unknown location fails closed.
pub fn xa_be_a64_store_fpr(xloc: Val, freg: Val, fr: Val, st: Val) -> Val {
    let tag = head(xloc);
    let val = tail(xloc);
    if al_eq(tag, sym("fpr")) {
        if (val == freg) {
            st
        } else if al_truthy(&(xa_be_a64_fr_has_simd(fr))) {
            xa_be_a64_emit(vec![sym("v-mov"), val, freg], st)
        } else {
            xa_be_a64_emit(vec![sym("fmov-dd"), val, freg], st)
        }
    } else if al_eq(tag, sym("mem")) {
        xa_be_a64_emit_store_off(sym("d"), freg, 29, val, 17, st)
    } else if (al_eq(tag, sym("mem-simd")) || al_eq(tag, sym("mem-16tmp"))) {
        xa_be_a64_emit_store_off(sym("q"), freg, 29, val, 17, st)
    } else if al_eq(tag, sym("gpr")) {
        xa_be_a64_emit(vec![sym("fmov-xd"), val, freg], st)
    } else if tag.is_none() {
        st
    } else {
        panic!("{}", concat("a64: FPR store to unsupported location ", format_sexp(xloc)));
    }
}

/// Never clobbers x16 (parcopy cycle temp)!
/// Emit a move between any two resolved AArch64 locations (routing mem-to-mem via x17 or q30)
/// while strictly preserving parcopy cycle temporary `x16`.
pub fn xa_be_a64_mov_xloc(dst_xloc: Val, src_xloc: Val, fr: Val, st: Val) -> Val {
    if (dst_xloc == src_xloc) {
        st
    } else {
        let dt = head(dst_xloc);
        let dv = tail(dst_xloc);
        let s_t = head(src_xloc);
        let sv = tail(src_xloc);
        if al_eq(dt, sym("gpr")) {
            xa_be_a64_load_gpr(src_xloc, dv, st)
        } else if al_eq(s_t, sym("gpr")) {
            xa_be_a64_store_gpr(dst_xloc, sv, st)
        } else if al_eq(dt, sym("fpr")) {
            xa_be_a64_load_fpr(src_xloc, dv, fr, st)
        } else if al_eq(s_t, sym("fpr")) {
            xa_be_a64_store_fpr(dst_xloc, sv, fr, st)
        } else if ((al_eq(dt, sym("mem-simd")) || al_eq(dt, sym("mem-16tmp"))) &&
            (al_eq(s_t, sym("mem-simd")) || al_eq(s_t, sym("mem-16tmp")))) {
            if (al_truthy(&(xa_be_a64_off_direct_p(sv, 16))) && al_truthy(&(xa_be_a64_off_direct_p(dv, 16)))) {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit_load_off(sym("q"), 30, 29, sv, 17, __th_1);
                xa_be_a64_emit_store_off(sym("q"), 30, 29, dv, 17, __th_2)
            } else {
                let __th_1 = st;
                let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 31, 0], __th_2);
                let __th_4 = xa_be_a64_emit_load_off(sym("q"), 30, 29, sv, 17, __th_3);
                let __th_5 = xa_be_a64_emit_store_off(sym("q"), 30, 29, dv, 17, __th_4);
                let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 31, 0], __th_5);
                xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_6)
            }
        } else {
            let st1 = xa_be_a64_emit_load_off(sym("x"), 17, 29, sv, 17, st);
            if al_truthy(&(xa_be_a64_off_direct_p(dv, 8))) {
                xa_be_a64_emit_store_off(sym("x"), 17, 29, dv, 17, st1)
            } else {
                let __th_1 = st1;
                let __th_2 = xa_be_a64_emit(vec![sym("sub-i"), 31, 31, 16], __th_1);
                let __th_3 = xa_be_a64_emit(vec![sym("str-x"), 16, 31, 0], __th_2);
                let __th_4 = xa_be_a64_emit_add_off(16, 29, dv, 16, __th_3);
                let __th_5 = xa_be_a64_emit(vec![sym("str-x"), 17, 16, 0], __th_4);
                let __th_6 = xa_be_a64_emit(vec![sym("ldr-x"), 16, 31, 0], __th_5);
                xa_be_a64_emit(vec![sym("add-i"), 31, 31, 16], __th_6)
            }
        }
    }
}

/// Fast O(1) resolver for 0- and 1-move parallel copies, delegating 2+ moves to `xa-air-ra-resolve-parcopy`.
pub fn xa_be_a64_resolve_parcopy_fast(pairs: Val) -> Val {
    if pairs.is_none() {
        None
    } else if tail(pairs).is_none() {
        let p = head(pairs);
        if (head(p) == tail(p)) {
            None
        } else {
            vec![vec![sym("mov"), head(p), tail(p)]]
        }
    } else {
        xa_air_ra_resolve_parcopy(pairs, "x16")
    }
}

/// Lower a cycle-free RA parallel-copy move list into AArch64 instructions.
pub fn xa_be_a64_emit_parcopy_movs(movs: Val, fr: Val, st: Val) -> Val {
    if movs.is_none() {
        st
    } else {
        let m = head(movs);
        let dloc = xa_be_a64_resolve_loc(nth(1, m), fr);
        let sloc = xa_be_a64_resolve_loc(nth(2, m), fr);
        xa_be_a64_emit_parcopy_movs(tail(movs), fr, xa_be_a64_mov_xloc(dloc, sloc, fr, st))
    }
}

/// Emit an 8B-aligned immutable f64 heap box (header 4312 + bits) in `.data` and load its tag-5 pointer.
pub fn xa_be_a64_emit_static_f64_box(bits: Val, reg: Val, st: Val) -> Val {
    let lp = xa_be_a64_new_data_lbl("xba_df64_", st);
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
    xa_be_a64_emit(vec![sym("adr-lbl-add"), reg, lbl, 5], __th_2)
}

/// Append a raw string .data record: 8-aligned label, the bytes, then 1..8 NULs so it stays NUL-terminated AND ends
/// 8-aligned. Records after it assume an aligned start (a static closure at an odd address tags as 5, "Not callable").
pub fn xa_be_a64_emit_raw_str_data(lbl: Val, payload: Val, cm: Val) -> Val {
    let n = payload.len();
    let __th_1 = cm;
    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
    let __th_4 = xa_cmod_emit_data(vec![48, payload], __th_3);
    xa_cmod_emit_data(vec![49, (xa_be_a64_align_up((n + 1), 8) - n)], __th_4)
}

/// Self-test helper: a (data "rs" "raw" s) operand of every length n..0, materialized by xa-be-a64-load-const-reg and laid
/// out by the AArch64 data pipeline from an odd offset, must get an 8-aligned label and >= 1 NUL, and end 8-aligned.
pub fn xa_be_a64_raw_str_align_ok_p(n: Val) -> Val {
    if (n < 0) {
        true
    } else {
        let dm = xa_sb_put(
            "rs",
            vec![
                "raw",
                (&"0123456789abcdefghijklmnopqrstuvwxyz"[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            ],
            HashMap::new()
        );
        let st = xa_be_a64_load_const_reg(vec![sym("imm-data"), "rs"], 0, None, dm, vec![None, None, xa_cmod_new()]);
        let forms = xa_be_a64_x86data_to_a64_loop(reverse(xa_cmod_xcmdata(nth(2, st))), None);
        let lay = xa_be_a64_layout_loop(forms, 3, 0, None, HashMap::new());
        let li = nth(1, forms);
        if (al_eq(head(li), sym("lbl")) &&
            (xa_be_a64_lookup_lbl(nth(1, li), tail(lay), None) == 8) &&
            (head(lay) == (8 + xa_be_a64_align_up((n + 1), 8)))) {
            xa_be_a64_raw_str_align_ok_p((n - 1))
        } else {
            None
        }
    }
}

/// Self-test helper: an xa-rt-data-bclo static closure record, converted and laid out like AArch64 .data from an odd
/// offset, must self-align to 8 (its tagged value is address + 4) and span exactly 40 bytes.
pub fn xa_be_a64_bclo_align_ok_p() -> Val {
    let lay = xa_be_a64_layout_loop(
        xa_be_a64_x86data_to_a64_loop(reverse(xa_rt_data_bclo("c", "f", 1, None)), None),
        3,
        0,
        None,
        HashMap::new()
    );
    ((xa_be_a64_lookup_lbl("c", tail(lay), None) == 8) && (head(lay) == 48))
}

/// Pack a list of bytes little-endian into 64-bit data words in the module data section.
pub fn xa_be_a64_emit_byte_list_data(xs: Val, cm: Val) -> Val {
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
        let qw = xa_be_a64_u64_to_i64((lo32 + (hi32 * 4294967296)));
        xa_be_a64_emit_byte_list_data(rest, xa_cmod_emit_data(vec![46, qw], cm))
    }
}

/// Emit a sequence of 64-bit integer words into the module data section.
pub fn xa_be_a64_emit_i64_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        xa_be_a64_emit_i64_list_data(tail(xs), xa_cmod_emit_data(vec![46, head(xs)], cm))
    }
}

/// Pack pairs of 32-bit integers little-endian into 64-bit words in the module data section.
pub fn xa_be_a64_emit_i32_list_data(xs: Val, cm: Val) -> Val {
    if xs.is_none() {
        cm
    } else {
        let w0 = al_mod((head(xs) + 4294967296), 4294967296);
        let w1 = (if pairp(tail(xs)) { al_mod((head(tail(xs)) + 4294967296), 4294967296) } else { 0 });
        let rest = (if pairp(tail(xs)) { tail(tail(xs)) } else { None });
        let qw = xa_be_a64_u64_to_i64((w0 + (w1 * 4294967296)));
        xa_be_a64_emit_i32_list_data(rest, xa_cmod_emit_data(vec![46, qw], cm))
    }
}

/// Load constant operand into GPR `reg` (reg != x17 if cmod load/adr needed)
pub fn xa_be_a64_load_const_reg(op: Val, reg: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    let a1 = xa_air_v_op_arg1(op);
    if al_eq(tag, sym("imm-nil")) {
        xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
    } else if al_eq(tag, sym("imm-t")) {
        xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, "rt_val_t"], st)
    } else if al_eq(tag, sym("imm-i")) {
        if al_truthy(&(box_int_p)) {
            if al_truthy(&(xa_be_a64_fixnum_fits(a1))) {
                xa_be_a64_emit_imm64(reg, (a1 * 8), st)
            } else {
                let pair = xa_cmod_intern_big(number_to_string(a1), nth(2, st));
                let lbl = xa_obj_sym("xbig_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, lbl], st1)
            }
        } else {
            xa_be_a64_emit_imm64(reg, a1, st)
        }
    } else if al_eq(tag, sym("imm-sym")) {
        let low = string_downcase(a1);
        if (low == "t") {
            xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, "rt_val_t"], st)
        } else {
            let pair = xa_cmod_intern_sym(low, nth(2, st));
            let lbl = xa_obj_sym("xsym_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, lbl], st1)
        }
    } else if al_eq(tag, sym("imm-str")) {
        if (a1.len() == 0) {
            xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, "rt_val_empty_str"], st)
        } else {
            let pair = xa_cmod_intern_str(a1, nth(2, st));
            let lbl = xa_obj_sym("xstr_", head(pair), tail(pair));
            let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
            xa_be_a64_emit(vec![sym("adr-lbl-add"), reg, lbl, 2], st1)
        }
    } else if al_eq(tag, sym("imm-f")) {
        let spbits = xa_be_a64_float_special_bits(a1);
        if (!spbits.is_none()) {
            if al_truthy(&(box_int_p)) {
                xa_be_a64_emit_static_f64_box(spbits, reg, st)
            } else {
                xa_be_a64_emit_imm64(reg, spbits, st)
            }
        } else if al_truthy(&(xa_air_hex_imm_p(a1))) {
            let hbits = xa_be_a64_parse_hex_i64(a1);
            if al_truthy(&(box_int_p)) {
                xa_be_a64_emit_static_f64_box(hbits, reg, st)
            } else {
                xa_be_a64_emit_imm64(reg, hbits, st)
            }
        } else {
            let bits = xa_be_a64_f64_to_bits(f64(a1));
            if al_truthy(&(box_int_p)) {
                xa_be_a64_emit_static_f64_box(bits, reg, st)
            } else {
                xa_be_a64_emit_imm64(reg, bits, st)
            }
        }
    } else if al_eq(tag, sym("imm-data")) {
        let entry = (if data_map.is_none() { None } else { data_map.get(a1) });
        if entry.is_none() {
            xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
        } else {
            let kind = nth(0, entry);
            let payload = nth(1, entry);
            if (kind == "string") {
                xa_be_a64_load_const_reg(vec![sym("imm-str"), payload], reg, box_int_p, data_map, st)
            } else if (kind == "bytes") {
                if stringp(payload) {
                    xa_be_a64_load_const_reg(vec![sym("imm-str"), payload], reg, box_int_p, data_map, st)
                } else {
                    let lp = xa_be_a64_new_data_lbl("xba_db_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let bs = xa_be_a64_vec_to_list(payload);
                    let n = xa_list_len(bs);
                    let aligned = xa_be_a64_align_up((17 + n), 8);
                    let hdr = (16 + (aligned * 256));
                    let cm0 = {
                        let __th_1 = nth(2, st1);
                        let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
                        let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
                        let __th_4 = xa_cmod_emit_data(vec![46, hdr], __th_3);
                        let __th_5 = xa_cmod_emit_data(vec![46, n], __th_4);
                        xa_be_a64_emit_byte_list_data(bs, __th_5)
                    };
                    let cm1 = (if (al_mod(n, 8) == 0) { xa_cmod_emit_data(vec![46, 0], cm0) } else { cm0 });
                    xa_be_a64_emit(vec![sym("adr-lbl-add"), reg, lbl, 2], vec![nth(0, st1), nth(1, st1), cm1])
                }
            } else if (kind == "raw") {
                if numberp(payload) {
                    xa_be_a64_emit_imm64(reg, payload, st)
                } else if stringp(payload) {
                    let lp = xa_be_a64_new_data_lbl("xba_dr_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let cm1 = xa_be_a64_emit_raw_str_data(lbl, payload, nth(2, st1));
                    xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
                } else if (pairp(payload) || vecp(payload)) {
                    let lp = xa_be_a64_new_data_lbl("xba_dr_", st);
                    let lbl = head(lp);
                    let st1 = tail(lp);
                    let bs = xa_be_a64_vec_to_list(payload);
                    let cm1 = xa_be_a64_emit_byte_list_data(bs, xa_cmod_emit_data(vec![0, lbl], xa_cmod_emit_data(vec![50], nth(2, st1))));
                    xa_be_a64_emit(vec![sym("adr-lbl"), reg, lbl], vec![nth(0, st1), nth(1, st1), cm1])
                } else {
                    xa_be_a64_emit(vec![sym("movz"), reg, 0, 0], st)
                }
            } else if (kind == "symbol") {
                xa_be_a64_load_const_reg(vec![sym("imm-sym"), payload.to_string()], reg, box_int_p, data_map, st)
            } else if (kind == "bigint") {
                let dec = (if stringp(payload) { payload } else { number_to_string(payload) });
                let pair = xa_cmod_intern_big(dec, nth(2, st));
                let lbl = xa_obj_sym("xbig_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, lbl], st1)
            } else if (kind == "f64") {
                let s = (if f64p(payload) { f64_to_str(payload) } else { payload.to_string() });
                if (al_truthy(&(box_int_p)) && f64p(payload) && xa_be_a64_float_special_bits(s).is_none()) {
                    let pair = xa_be_a64_data_quote(kind, a1, payload, nth(2, st));
                    let lbl = xa_obj_sym("xq_", head(pair), tail(pair));
                    let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                    xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, lbl], st1)
                } else {
                    xa_be_a64_load_const_reg(vec![sym("imm-f"), s], reg, box_int_p, data_map, st)
                }
            } else if ((kind == "u8-vec") || (kind == "i32-vec") || (kind == "i64-vec")) {
                let lp = xa_be_a64_new_data_lbl("xba_dtv_", st);
                let lbl = head(lp);
                let st1 = tail(lp);
                let xs = (if payload.is_none() { None } else { xa_be_a64_vec_to_list(payload) });
                let n = xa_list_len(xs);
                let knum = (if (kind == "u8-vec") { 248 } else { (if (kind == "i32-vec") { 184 } else { 136 }) });
                let eb = (if (kind == "u8-vec") { 1 } else { (if (kind == "i32-vec") { 4 } else { 8 }) });
                let aligned = xa_be_a64_align_up((16 + (n * eb)), 8);
                let hdr = (knum + (aligned * 256));
                let cm1 = {
                    let __th_1 = nth(2, st1);
                    let __th_2 = xa_cmod_emit_data(vec![50], __th_1);
                    let __th_3 = xa_cmod_emit_data(vec![0, lbl], __th_2);
                    let __th_4 = xa_cmod_emit_data(vec![46, hdr], __th_3);
                    xa_cmod_emit_data(vec![46, n], __th_4)
                };
                let __th_1 = (if (kind == "u8-vec") { xa_be_a64_emit_byte_list_data(xs, cm1) } else { (if (kind == "i32-vec") { xa_be_a64_emit_i32_list_data(xs, cm1) } else { xa_be_a64_emit_i64_list_data(xs, cm1) }) });
                let __th_2 = vec![nth(0, st1), nth(1, st1), __th_1];
                xa_be_a64_emit(vec![sym("adr-lbl-add"), reg, lbl, 5], __th_2)
            } else if ((kind == "pair") || (kind == "vec") || (kind == "map")) {
                let cm = nth(2, st);
                let pair = xa_be_a64_data_quote(kind, a1, payload, cm);
                let lbl = xa_obj_sym("xq_", head(pair), tail(pair));
                let st1 = vec![nth(0, st), nth(1, st), tail(pair)];
                xa_be_a64_emit(vec![sym("adr-ldr-x"), reg, lbl], st1)
            } else {
                xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
            }
        }
    } else {
        xa_be_a64_emit(vec![sym("movz"), reg, 7, 0], st)
    }
}

/// Look up an AIR vreg's concrete AArch64 operand by id, preserving missing-vreg diagnostics.
pub fn xa_be_a64_vreg_loc(vname: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    let vid = xa_air_ra_vmap_get(vmap, vname);
    if vid.is_none() {
        panic!("{}", concat("Unknown AIR vreg: ", vname));
    } else {
        let tbl = al_at(fr, 25);
        let xloc = (if vecp(tbl) { al_vec_ref(tbl, vid) } else { tbl.get(vname) });
        if (!xloc.is_none()) {
            xloc
        } else {
            let loc = xa_be_a64_ra_loc(loc_map, vid);
            if loc.is_none() {
                panic!("{}", concat("Unallocated AIR vreg: ", vname));
            } else {
                xa_be_a64_resolve_loc_typed(loc, (xa_air_ra_vrep_get(xa_be_a64_fr_vrep_m(fr), vid) == "simd"), fr)
            }
        }
    }
}

/// Load either a vreg or a constant AIR operand into target GPR `reg`.
pub fn xa_be_a64_load_op_gpr(op: Val, reg: Val, loc_map: Val, vmap: Val, fr: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        xa_be_a64_load_gpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), reg, st)
    } else {
        xa_be_a64_load_const_reg(op, reg, box_int_p, data_map, st)
    }
}

/// Load a vreg or constant AIR operand into FPR `freg`; f64 immediates take the shortest `movi`/`fmov #imm`/pool form and
/// other constants are staged through `tmp-gpr` (see `xa-be-a64-load-const-fpr`).
pub fn xa_be_a64_load_op_fpr_with_tmp(op: Val, freg: Val, tmp_gpr: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    let tag = xa_air_v_op_tag(op);
    if al_eq(tag, sym("var")) {
        xa_be_a64_load_fpr(xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr), freg, fr, st)
    } else {
        xa_be_a64_load_const_fpr(op, freg, tmp_gpr, data_map, st)
    }
}

/// Load a vreg or constant AIR operand into FPR `freg` using default scratch `x16`.
pub fn xa_be_a64_load_op_fpr(op: Val, freg: Val, loc_map: Val, vmap: Val, fr: Val, data_map: Val, st: Val) -> Val {
    xa_be_a64_load_op_fpr_with_tmp(op, freg, 16, loc_map, vmap, fr, data_map, st)
}

/// Materialize a constant AIR operand into a GPR or memory destination (routing mem stores through `x16`).
pub fn xa_be_a64_store_const_xloc(dst_xloc: Val, op: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(head(dst_xloc), sym("gpr")) {
        xa_be_a64_load_const_reg(op, tail(dst_xloc), box_int_p, data_map, st)
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_a64_load_const_reg(op, 16, box_int_p, data_map, __th_1);
        xa_be_a64_store_gpr(dst_xloc, 16, __th_2)
    }
}

/// Move any AIR operand (vreg or constant) into any resolved AArch64 destination.
pub fn xa_be_a64_move_op_to_xloc(dst_xloc: Val, op: Val, loc_map: Val, vmap: Val, fr: Val, box_int_p: Val, data_map: Val, st: Val) -> Val {
    if al_eq(xa_air_v_op_tag(op), sym("var")) {
        let sloc = xa_be_a64_vreg_loc(xa_air_v_op_arg1(op), loc_map, vmap, fr);
        xa_be_a64_mov_xloc(dst_xloc, sloc, fr, st)
    } else if al_eq(head(dst_xloc), sym("fpr")) {
        xa_be_a64_load_op_fpr(op, tail(dst_xloc), loc_map, vmap, fr, data_map, st)
    } else {
        xa_be_a64_store_const_xloc(dst_xloc, op, box_int_p, data_map, st)
    }
}

/// Classify an AIR-L opcode's fixed AArch64 input register constraint family (0 none, 1 memcpy/memset, 2 l.sys).
pub fn xa_be_a64_mir_use_kind(opstr: Val) -> Val {
    let n = opstr.len();
    if ((n < 5) || (!(al_at(opstr, 0) == 108))) {
        0
    } else {
        match al_at(opstr, 2) {
            109 => {
                if ((opstr == "l.memcpy") || (opstr == "l.memset")) {
                    1
                } else {
                    0
                }
            }
            115 => {
                if (opstr == "l.sys") {
                    2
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

/// Bundle per-instruction AArch64 RA use-constraint parameters (op name, arg/ret regs, FP regs, call flag).
pub fn xa_be_a64_mir_mk_use_cfg(opstr: Val, target: Val, fixed_call_p: Val, ret_p: Val, lay: Val) -> Val {
    let ukind = (if al_truthy(&(fixed_call_p)) { 0 } else { xa_be_a64_mir_use_kind(opstr) });
    let arg_regs = if al_truthy(&(fixed_call_p)) {
        (if al_truthy(&(ret_p)) { xa_air_ra_tgt_rets(target) } else { xa_air_ra_tgt_args(target) })
    } else {
        None
    };
    let n_targs = (if arg_regs.is_none() { 0 } else { xa_list_len(arg_regs) });
    let tfp = (if al_truthy(&(fixed_call_p)) { xa_air_ra_tgt_fp(target) } else { None });
    vec![ukind, arg_regs, tfp, fixed_call_p, n_targs, lay, ret_p]
}

/// Fast O(1) first-byte check whether a normalized RA representation string is `"f64"`, `"f32"`, or `"simd"`.
pub fn xa_be_a64_rep_fp_simd_p(rh: Val) -> Val {
    if (!rh.is_none()) {
        {
            let c0 = al_at(rh, 0);
            (((c0 == 102) && ((rh == "f64") || (rh == "f32"))) || ((c0 == 115) && (rh == "simd")))
        }
    } else {
        None
    }
}

/// Fast-path operand use builder for integer/val-only functions (no FP/SIMD vregs, skips `vrep-m` lookups).
// local
fn xa_be_a64_mir_add_uses_nofixed_int(raw_args: Val, vmap: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_a64_mir_add_uses_nofixed_int(tail(raw_args), vmap, acc)
        } else {
            let vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_a64_mir_add_uses_nofixed_int(tail(raw_args), vmap, acc)
            } else {
                xa_be_a64_mir_add_uses_nofixed_int(tail(raw_args), vmap, cons(xa_air_ra_mk_use(vid, sym("any")), acc))
            }
        }
    }
}

/// Fast path translating AIR operand uses with no fixed-register constraints into `'any`/`'fp` MIR use descriptors.
pub fn xa_be_a64_mir_add_uses_nofixed(raw_args: Val, vmap: Val, vrep_m: Val, acc: Val) -> Val {
    if vrep_m.is_none() {
        xa_be_a64_mir_add_uses_nofixed_int(raw_args, vmap, acc)
    } else if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
        } else {
            let vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, acc)
            } else {
                let con = if al_truthy(&(xa_be_a64_rep_fp_simd_p(xa_air_ra_vrep_get(vrep_m, vid)))) {
                    sym("fp")
                } else {
                    sym("any")
                };
                xa_be_a64_mir_add_uses_nofixed(tail(raw_args), vmap, vrep_m, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Translate AIR operand uses into AArch64 RA constraints (x0..x7 / d0..d7 for calls/rets,
/// x0..x2 for memcpy/memset, x8+x0..x5 for Linux AArch64 syscalls), relaxing duplicate fixed vreg uses.
pub fn xa_be_a64_mir_add_uses_raw(raw_args: Val, raw_idx: Val, vmap: Val, vrep_m: Val, ucfg: Val, gidx: Val, fidx: Val, fixed_seen: Val, acc: Val) -> Val {
    if raw_args.is_none() {
        reverse(acc)
    } else {
        let a = head(raw_args);
        if (!(al_eq(xa_air_v_op_tag(a), sym("var")))) {
            xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
        } else {
            let vid = xa_air_ra_vmap_get(vmap, xa_air_v_op_arg1(a));
            if vid.is_none() {
                xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx, fidx, fixed_seen, acc)
            } else {
                let fp_or_simd = if (!vrep_m.is_none()) {
                    xa_be_a64_rep_fp_simd_p(xa_air_ra_vrep_get(vrep_m, vid))
                } else {
                    None
                };
                let ukind = nth(0, ucfg);
                let targs = nth(1, ucfg);
                let tfp = nth(2, ucfg);
                let fixed_call_p = nth(3, ucfg);
                let n_targs = nth(4, ucfg);
                let con_raw = (if al_truthy(&(fixed_call_p)) { (if al_truthy(&(fp_or_simd)) { if al_truthy(&(if al_truthy(&(nth(6, ucfg))) {
                        xa_air_int_fp_ret_reg_p(nth(5, ucfg), fidx)
                    } else {
                        xa_air_int_fp_arg_reg_p(nth(5, ucfg), fidx)
                    })) {
                    vec![sym("fixed"), nth(fidx, tfp)]
                } else {
                    sym("fp")
                } } else { (if (gidx < n_targs) { vec![sym("fixed"), nth(gidx, targs)] } else { sym("any") }) }) } else { (if ((ukind == 1) && (raw_idx < 3)) { vec![sym("fixed"), nth(raw_idx, vec!["x0", "x1", "x2"])] } else { (if ((ukind == 2) && (raw_idx < 7)) { vec![sym("fixed"), nth(raw_idx, vec!["x8", "x0", "x1", "x2", "x3", "x4", "x5"])] } else { (if al_truthy(&(fp_or_simd)) { sym("fp") } else { sym("any") }) }) }) });
                let is_fixed = (pairp(con_raw) && al_eq(head(con_raw), sym("fixed")));
                let dup_fixed = if al_truthy(&(is_fixed)) {
                    ((!fixed_seen.is_none()) && fixed_seen.contains_key(vid))
                } else {
                    None
                };
                let con = if al_truthy(&(dup_fixed)) {
                    (if al_truthy(&(fp_or_simd)) { sym("fp") } else { sym("any") })
                } else {
                    con_raw
                };
                let fseen1 = if (al_truthy(&(is_fixed)) && (!al_truthy(&(dup_fixed)))) {
                    map_put((if fixed_seen.is_none() { HashMap::new() } else { fixed_seen }), vid, true)
                } else {
                    fixed_seen
                };
                let gidx1 = if (al_truthy(&(fixed_call_p)) && (!al_truthy(&(fp_or_simd)))) {
                    al_wrap((gidx + 1))
                } else {
                    gidx
                };
                let fidx1 = if (al_truthy(&(fixed_call_p)) && al_truthy(&(fp_or_simd))) {
                    al_wrap((fidx + 1))
                } else {
                    fidx
                };
                xa_be_a64_mir_add_uses_raw(tail(raw_args), al_wrap((raw_idx + 1)), vmap, vrep_m, ucfg, gidx1, fidx1, fseen1, cons(xa_air_ra_mk_use(vid, con), acc))
            }
        }
    }
}

/// Attach AArch64 RA definition constraints (x0 for `l.sys`, x0..x7 / d0..d7 for calls/rets) to instruction defs.
pub fn xa_be_a64_mir_build_defs_loop(dvids: Val, idx: Val, vrep_m: Val, sys_p: Val, trets: Val, n_trets: Val, tfp: Val, call_or_ret: Val, gidx: Val, fidx: Val, acc: Val, lay: Val) -> Val {
    if dvids.is_none() {
        reverse(acc)
    } else {
        let vid = head(dvids);
        let fp_or_simd = if (!vrep_m.is_none()) {
            xa_be_a64_rep_fp_simd_p(xa_air_ra_vrep_get(vrep_m, vid))
        } else {
            None
        };
        let con = (if ((idx == 0) && al_truthy(&(sys_p))) { vec![sym("fixed"), "x0"] } else { (if al_truthy(&(call_or_ret)) { (if al_truthy(&(fp_or_simd)) { if al_truthy(&(xa_air_int_fp_ret_reg_p(lay, fidx))) {
            vec![sym("fixed"), nth(fidx, tfp)]
        } else {
            sym("fp")
        } } else { (if (gidx < n_trets) { vec![sym("fixed"), nth(gidx, trets)] } else { sym("any") }) }) } else { (if al_truthy(&(fp_or_simd)) { sym("fp") } else { sym("any") }) }) });
        let gidx1 = if (al_truthy(&(call_or_ret)) && (!al_truthy(&(fp_or_simd)))) {
            al_wrap((gidx + 1))
        } else {
            gidx
        };
        let fidx1 = if (al_truthy(&(call_or_ret)) && al_truthy(&(fp_or_simd))) {
            al_wrap((fidx + 1))
        } else {
            fidx
        };
        xa_be_a64_mir_build_defs_loop(tail(dvids), al_wrap((idx + 1)), vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx1, fidx1, cons(xa_air_ra_mk_def(vid, con), acc), lay)
    }
}

/// Build RA MIR definition constraints for an AArch64 instruction using its opcode and call/return ABI registers (the
/// result half of the call's layout `lay`, nil for today's convention).
pub fn xa_be_a64_mir_build_defs(dvids: Val, idx: Val, vrep_m: Val, opstr: Val, target: Val, call_p: Val, ret_p: Val, gidx: Val, fidx: Val, acc: Val, lay: Val) -> Val {
    let call_or_ret = (if al_truthy(&(call_p)) { call_p } else { ret_p });
    let sys_p = ((!al_truthy(&(call_or_ret))) && (opstr == "l.sys"));
    let trets = (if al_truthy(&(call_or_ret)) { xa_air_ra_tgt_rets(target) } else { None });
    let n_trets = (if al_truthy(&(call_or_ret)) { xa_list_len(trets) } else { 0 });
    let tfp = (if al_truthy(&(call_or_ret)) { xa_air_ra_tgt_fp(target) } else { None });
    xa_be_a64_mir_build_defs_loop(dvids, idx, vrep_m, sys_p, trets, n_trets, tfp, call_or_ret, gidx, fidx, acc, lay)
}

/// Check whether any vreg in a function carries an FP or SIMD representation so integer-only functions skip `vrep-m` lookups.
// local
fn xa_be_a64_vregs_has_fp_p(vregs: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_be_a64_rep_fp_simd_p((al_vec_ref(vregs, i))[2]))) {
        true
    } else {
        xa_be_a64_vregs_has_fp_p(vregs, al_wrap((i + 1)), n)
    }
}

/// Return true when plain `l.alloc` arguments qualify for the constant-size bump-pointer fast path.
pub fn xa_be_a64_alloc_const_fast_p(args: Val) -> Val {
    if (args.is_none() || tail(args).is_none()) {
        None
    } else {
        let op_sz = nth(0, args);
        let op_hdr = nth(1, args);
        let sz_imm_p = if al_eq(xa_air_v_op_tag(op_sz), sym("imm-i")) {
            xa_be_a64_i32_fits(xa_air_v_op_arg1(op_sz))
        } else {
            None
        };
        let imm_raw_sz = (if al_truthy(&(sz_imm_p)) { xa_air_v_op_arg1(op_sz) } else { 0 });
        if al_truthy(&(sz_imm_p)) {
            (
                (imm_raw_sz > 0) &&
                (
                    (imm_raw_sz <= 536870912) &&
                    ((al_mod(imm_raw_sz, 8) == 0) && al_eq(xa_air_v_op_tag(op_hdr), sym("imm-i")))
                )
            )
        } else {
            None
        }
    }
}

/// Lower one AIR instruction into an RA MIR instruction with safepoint/call/arena/catch flags and clobbers.
pub fn xa_be_a64_mir_inst(ins: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val) -> Val {
    let opstr = xa_be_a64_op_str(xa_air_inst_op(ins));
    let c0 = (if (opstr.len() > 0) { al_at(opstr, 0) } else { 0 });
    xa_be_a64_mir_inst_op(ins, opstr, c0, vmap, vrep_m, target, all_caller_clobs)
}

/// Build MIR defs for a normal non-call non-syscall instruction without loop allocation on 0/1 integer defs.
// local
fn xa_be_a64_mir_plain_defs(def_vids: Val, vrep_m: Val) -> Val {
    if def_vids.is_none() {
        None
    } else if (vrep_m.is_none() && tail(def_vids).is_none()) {
        vec![xa_air_ra_mk_def(head(def_vids), sym("any"))]
    } else {
        xa_be_a64_mir_build_defs_loop(def_vids, 0, vrep_m, None, None, 0, None, None, 0, 0, None, None)
    }
}

/// Lower one AIR instruction using its already-decoded opcode string and leading byte without symbol interning.
// local
fn xa_be_a64_mir_inst_op(ins: Val, opstr: Val, c0: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val) -> Val {
    let raw_args = xa_air_inst_args(ins);
    let dsts = xa_air_inst_dsts(ins);
    let def_vids = (if dsts.is_none() { None } else { (if tail(dsts).is_none() { {
        let dv = xa_air_ra_vmap_get(vmap, xa_air_v_dst_name(head(dsts)));
        if dv.is_none() {
            None
        } else {
            vec![dv]
        }
    } } else { xa_air_ra_bridge_dst_vids(dsts, vmap, None) }) });
    if (c0 == 108) {
        let c2 = (if (opstr.len() > 2) { al_at(opstr, 2) } else { 0 });
        if ((c2 == 99) && (opstr == "l.clo.self")) {
            xa_air_ra_mk_minst(
                opstr,
                xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None),
                None,
                None,
                0
            )
        } else if ((c2 == 97) && (opstr == "l.alloc")) {
            let cold_const_p = xa_be_a64_alloc_const_fast_p(raw_args);
            let clobbers = (if al_truthy(&(cold_const_p)) { None } else { vec!["x0", "x1"] });
            let uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
            let defs = xa_be_a64_mir_plain_defs(def_vids, vrep_m);
            xa_air_ra_mk_minst(opstr, uses, defs, clobbers, 257)
        } else if ((c2 == 97) && (opstr == "l.alloc.fill")) {
            let uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
            let defs = xa_be_a64_mir_plain_defs(def_vids, vrep_m);
            xa_air_ra_mk_minst(opstr, uses, defs, all_caller_clobs, 1)
        } else if ((c2 == 115) && (opstr == "l.store.wb")) {
            xa_air_ra_mk_minst(
                opstr,
                xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None),
                None,
                all_caller_clobs,
                0
            )
        } else if ((c2 == 109) && ((opstr == "l.memcpy") || (opstr == "l.memset"))) {
            let uses = xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, vec![1, None, None, None, 0], 0, 0, None, None);
            let clobbers = (if (opstr == "l.memset") { all_caller_clobs } else { vec!["x0", "x1", "x2", "x3"] });
            xa_air_ra_mk_minst(opstr, uses, None, clobbers, 0)
        } else if ((c2 == 115) && (opstr == "l.sys")) {
            let uses = xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, vec![2, None, None, None, 0], 0, 0, None, None);
            let defs = if def_vids.is_none() {
                None
            } else {
                xa_be_a64_mir_build_defs_loop(def_vids, 0, vrep_m, true, None, 0, None, None, 0, 0, None, None)
            };
            xa_air_ra_mk_minst(opstr, uses, defs, vec!["x0", "x1", "x2", "x3", "x4", "x5", "x8"], 0)
        } else if ((c2 == 105) && (opstr == "l.isa")) {
            let ka = xa_air_v_get_attr(xa_air_inst_attrs(ins), "isa");
            let kind = (if ((!ka.is_none()) && stringp(tail(ka))) { tail(ka) } else { "" });
            let clobbers = (if ((kind == "a64-hvc0") || (kind == "a64-smc0")) { cons("flags", all_caller_clobs) } else { (if ((kind == "a64-rndr") || (kind == "a64-rndrrs")) { vec!["flags"] } else { None }) });
            let uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
            let defs = xa_be_a64_mir_plain_defs(def_vids, vrep_m);
            xa_air_ra_mk_minst(opstr, uses, defs, clobbers, 0)
        } else {
            let uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
            let defs = xa_be_a64_mir_plain_defs(def_vids, vrep_m);
            xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
        }
    } else if ((c0 == 118) || ((c0 == 104) && ((opstr == "h.const") || (opstr == "h.refine")))) {
        let uses = xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None);
        let defs = xa_be_a64_mir_plain_defs(def_vids, vrep_m);
        xa_air_ra_mk_minst(opstr, uses, defs, None, 0)
    } else if ((c0 == 99) && (opstr == "call.ext")) {
        let cargs = (if (pairp(raw_args) && pairp(tail(raw_args))) { tail(tail(raw_args)) } else { None });
        let uses = xa_be_a64_mir_add_uses_nofixed(cargs, vmap, vrep_m, None);
        let defs = if def_vids.is_none() {
            None
        } else {
            xa_be_a64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, true, None, 0, 0, None, None)
        };
        let clobs = xa_append_fast(all_caller_clobs, xa_air_ra_tgt_root(target));
        xa_air_ra_mk_minst(opstr, uses, defs, clobs, 3)
    } else if ((c0 == 99) && (opstr == "call.ext.raw")) {
        let cargs = (if (pairp(raw_args) && pairp(tail(raw_args))) { tail(tail(raw_args)) } else { None });
        let uses = xa_be_a64_mir_add_uses_nofixed(cargs, vmap, vrep_m, None);
        let defs = if def_vids.is_none() {
            None
        } else {
            xa_be_a64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, true, None, 0, 0, None, None)
        };
        xa_air_ra_mk_minst(opstr, uses, defs, all_caller_clobs, 2)
    } else {
        let attrs = xa_air_inst_attrs(ins);
        let call_p = if (c0 == 99) {
            ((opstr == "call") || ((opstr == "call.u") || ((opstr == "call.clo") || (opstr == "call.rt"))))
        } else {
            (opstr == "h.mv.call")
        };
        let clo_call_p = ((opstr == "call.clo") || (opstr == "h.mv.call"));
        let rt_call_p = ((c0 == 99) && (opstr == "call.rt"));
        let rt_callee = if (al_truthy(&(rt_call_p)) && pairp(raw_args)) {
            xa_air_v_callee_name(raw_args)
        } else {
            None
        };
        let rt_gc_p = (if rt_callee.is_none() { true } else { (!al_truthy(&(xa_be_a64_rt_nogc_p(rt_callee)))) });
        let nogc_call_p = if al_truthy(&(rt_call_p)) {
            if al_truthy(&(if (!al_truthy(&(rt_gc_p))) {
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
                })) {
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
            (if al_truthy(&(call_p)) { (!al_truthy(&(nogc_call_p))) } else { None }),
            || if al_truthy(&(arena_exit_p)) {
                arena_exit_p
            } else {
                if al_truthy(&(catch_enter_p)) {
                    catch_enter_p
                } else {
                    if al_truthy(&(clo_new_sp_p)) {
                        clo_new_sp_p
                    } else {
                        (if (c0 == 104) { xa_air_ra_bridge_is_h_gc_op_p(opstr) } else { None })
                    }
                }
            }
        );
        let f0 = (if al_truthy(&(safepoint_p)) { 1 } else { 0 });
        let f1 = (if al_truthy(&(call_p)) { (f0 | 2) } else { f0 });
        let f4 = (if al_truthy(&(arena_enter_p)) { (f1 | 16) } else { f1 });
        let f5 = (if al_truthy(&(arena_exit_p)) { (f4 | 32) } else { f4 });
        let f6 = (if al_truthy(&(catch_enter_p)) { (f5 | 64) } else { f5 });
        let flags = (if al_truthy(&(catch_exit_p)) { (f6 | 128) } else { f6 });
        let clobbers = if (al_truthy(&(call_p)) ||
                al_truthy(&(arena_exit_p)) ||
                al_truthy(&(safepoint_p)) ||
                al_truthy(&(arena_enter_p))) {
            all_caller_clobs
        } else {
            None
        };
        let var_rt_p = if al_truthy(&(rt_call_p)) {
            (if (!rt_callee.is_none()) { xa_be_a64_rt_variadic_p(rt_callee) } else { None })
        } else {
            None
        };
        let lay = (if al_truthy(&(call_p)) { xa_air_int_call_layout(ins, target) } else { None });
        let fixed_call_p = if al_truthy(&(call_p)) {
            ((!al_truthy(&(clo_call_p))) && (!al_truthy(&(var_rt_p))))
        } else {
            None
        };
        let uses = if al_truthy(&(fixed_call_p)) {
            {
                let ucfg = xa_be_a64_mir_mk_use_cfg(opstr, target, true, None, lay);
                xa_be_a64_mir_add_uses_raw(raw_args, 0, vmap, vrep_m, ucfg, 0, 0, None, None)
            }
        } else {
            xa_be_a64_mir_add_uses_nofixed(raw_args, vmap, vrep_m, None)
        };
        let defs = if def_vids.is_none() {
            None
        } else {
            xa_be_a64_mir_build_defs(def_vids, 0, vrep_m, opstr, target, call_p, None, 0, 0, None, lay)
        };
        xa_air_ra_mk_minst(opstr, uses, defs, clobbers, flags)
    }
}

/// Collect `l.clo.self` destination vreg ids in one block so closure-self is captured from `x9` at entry.
pub fn xa_be_a64_collect_clo_self_insts(insts: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (al_eq(op, sym("l.clo.self")) || (op == "l.clo.self")) {
            let dvids = xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None);
            xa_be_a64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, xa_rev_prepend(dvids, acc))
        } else {
            xa_be_a64_collect_clo_self_insts(insts, al_wrap((i + 1)), n, vmap, acc)
        }
    }
}

/// Scan all blocks for `l.clo.self` destinations to attach them to the entry block's live parameters.
pub fn xa_be_a64_collect_clo_self_blks(blocks: Val, i: Val, n: Val, vmap: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let insts = xa_air_blk_insts(blk);
        let acc1 = xa_be_a64_collect_clo_self_insts(insts, 0, xa_air_v_ninsts(insts), vmap, acc);
        xa_be_a64_collect_clo_self_blks(blocks, al_wrap((i + 1)), n, vmap, acc1)
    }
}

/// Lower a block's AIR instructions into a list of RA MIR instructions.
pub fn xa_be_a64_mir_insts_loop(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_a64_mir_insts_loop(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(xa_be_a64_mir_inst(xa_air_v_inst_at(insts, i), vmap, vrep_m, target, all_caller_clobs), acc))
    }
}

/// Lower a block's AIR instructions into reversed RA MIR order while collecting flag bitmask (bit 512 for `h.case`)
/// and `l.clo.self` destination vreg ids in one pass.
// local
fn xa_be_a64_mir_insts_rev_cs(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val, fmask: Val, cs_acc: Val) -> Val {
    if (i >= n) {
        vec![acc, fmask, cs_acc]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_be_a64_op_str(xa_air_inst_op(ins));
        let c0 = (if (op.len() > 0) { al_at(op, 0) } else { 0 });
        let mi = xa_be_a64_mir_inst_op(ins, op, c0, vmap, vrep_m, target, all_caller_clobs);
        let cs1 = if ((c0 == 108) && (op.len() > 2) && (al_at(op, 2) == 99) && (op == "l.clo.self")) {
            xa_rev_prepend(xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None), cs_acc)
        } else {
            cs_acc
        };
        let extra = (if ((c0 == 104) && (op == "h.case")) { 512 } else { 0 });
        xa_be_a64_mir_insts_rev_cs(insts, al_wrap((i + 1)), n, vmap, vrep_m, target, all_caller_clobs, cons(mi, acc), (fmask | (xa_air_ra_minst_flags(mi) | extra)), cs1)
    }
}

/// Lower a block's AIR instructions into reversed RA MIR order while OR-ing their safepoint/call/catch flag bitmask.
pub fn xa_be_a64_mir_insts_rev(insts: Val, i: Val, n: Val, vmap: Val, vrep_m: Val, target: Val, all_caller_clobs: Val, acc: Val, fmask: Val) -> Val {
    let r = xa_be_a64_mir_insts_rev_cs(insts, i, n, vmap, vrep_m, target, all_caller_clobs, acc, fmask, None);
    cons(head(r), head(tail(r)))
}

/// Lower all AIR blocks and terminators into RA MIR blocks while collecting `l.clo.self` vreg ids,
/// `h.case` hints, frame-retaining tailcall safepoints, and abnormal catch edges in a single pass.
// local
fn xa_be_a64_mir_blocks_loop_cs(blocks: Val, i: Val, n: Val, bmap: Val, bpvids: Val, vmap: Val, vrep_m: Val, abn_edges_m: Val, target: Val, all_caller_clobs: Val, blk_acc: Val, sp_p: Val, catch_p: Val, cs_acc: Val, fn_lay: Val) -> Val {
    if (i >= n) {
        let cs_vids = (if cs_acc.is_none() { None } else { reverse(cs_acc) });
        let mblks0 = xa_air_list_to_vec(reverse(blk_acc));
        let mblks = if (pairp(cs_vids) && (mblks0.len() > 0)) {
            {
                let b0 = mblks0[0];
                map_put(mblks0, 0, map_put(b0, 3, xa_append_fast(b0[3], cs_vids)))
            }
        } else {
            mblks0
        };
        vec![mblks, sp_p, catch_p, cs_vids]
    } else {
        let blk = xa_air_v_blk_at(blocks, i);
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let cold_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "cold") } else { None });
        let handler_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "handler") } else { None });
        let params = al_vec_ref(bpvids, i);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let mi_res = xa_be_a64_mir_insts_rev_cs(insts, 0, ni, vmap, vrep_m, target, all_caller_clobs, None, 0, cs_acc);
        let minsts_rev = nth(0, mi_res);
        let body_fmask = nth(1, mi_res);
        let cs_acc1 = nth(2, mi_res);
        let tm = xa_air_blk_term(blk);
        let tm_op = xa_be_a64_op_str(xa_air_term_op(tm));
        let tm_args = xa_air_term_args(tm);
        let tcall_p = xa_air_v_tailcall_op_p(tm_op);
        let clo_tcall_p = (tm_op == "tailcall.clo");
        let ret_p = (tm_op == "ret");
        let cret_p = (tm_op == "h.catch-ret");
        let user_trap_p = (
            (tm_op == "trap") &&
            (pairp(tm_args) && (xa_be_a64_op_str(xa_air_v_op_arg1(head(tm_args))) == "user"))
        );
        let var_trt_p = if (tm_op == "tailcall.rt") {
            (if pairp(tm_args) { xa_be_a64_rt_variadic_p(xa_air_v_callee_name(tm_args)) } else { None })
        } else {
            None
        };
        let tm_fixed_call_p = if al_truthy(&((if al_truthy(&(ret_p)) { ret_p } else { tcall_p }))) {
            ((!al_truthy(&(clo_tcall_p))) && (!al_truthy(&(var_trt_p))))
        } else {
            None
        };
        let tm_uses = if al_truthy(&(tm_fixed_call_p)) {
            {
                let tm_ucfg = xa_be_a64_mir_mk_use_cfg(tm_op, target, true, ret_p, xa_air_int_term_layout(tm, tm_op, fn_lay, target));
                xa_be_a64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None)
            }
        } else {
            xa_be_a64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None)
        };
        let tm_flags = ((if al_truthy(&(tcall_p)) { 2 } else { 0 }) | if (al_truthy(&(clo_tcall_p)) ||
                al_truthy(&(var_trt_p)) ||
                al_truthy(&(cret_p)) ||
                al_truthy(&(user_trap_p))) {
            1
        } else {
            0
        });
        let tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags);
        let minsts = reverse(cons(tm_minst, minsts_rev));
        let all_fmask = (body_fmask | tm_flags);
        let hcase_refs = if ((body_fmask & 512) == 0) {
            cons(None, None)
        } else {
            xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None)
        };
        let trefs = xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None);
        let abn_succs = abn_edges_m.get(i);
        let norm_succs = xa_air_ra_iset_from_list(
            if head(hcase_refs).is_none() {
                head(trefs)
            } else {
                xa_append_fast(head(hcase_refs), head(trefs))
            }
        );
        let succs = (if abn_succs.is_none() { norm_succs } else { xa_air_ra_iset_union(abn_succs, norm_succs) });
        let ecs = if tail(hcase_refs).is_none() {
            tail(trefs)
        } else {
            xa_append_fast(tail(hcase_refs), tail(trefs))
        };
        let ce_targets = if (!((body_fmask & 64) == 0)) {
            xa_air_ra_bridge_catch_enters_insts(insts, 0, ni, bmap, None)
        } else {
            None
        };
        let blk_catch = if al_truthy(&(handler_p)) {
            handler_p
        } else {
            (if (!((all_fmask & 192) == 0)) { true } else { cret_p })
        };
        let blk_sp = (if al_truthy(&(blk_catch)) { blk_catch } else { (!((all_fmask & 1) == 0)) });
        let mblk = if abn_succs.is_none() {
            xa_air_ra_mk_mblk_hc(i, bname, cold_p, handler_p, params, minsts, succs, ecs, ce_targets)
        } else {
            xa_air_ra_mk_mblk_hca(
                i,
                bname,
                cold_p,
                handler_p,
                params,
                minsts,
                succs,
                ecs,
                ce_targets,
                norm_succs
            )
        };
        xa_be_a64_mir_blocks_loop_cs(blocks, al_wrap((i + 1)), n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, cons(mblk, blk_acc), (if al_truthy(&(sp_p)) { sp_p } else { blk_sp }), (if al_truthy(&(catch_p)) { catch_p } else { blk_catch }), cs_acc1, fn_lay)
    }
}

/// Lower all AIR blocks and terminators into RA MIR blocks, marking frame-retaining tailcalls
/// (`tailcall.clo`, variadic `tailcall.rt`) as safepoints and attaching abnormal catch edges.
pub fn xa_be_a64_mir_blocks_loop(blocks: Val, i: Val, n: Val, bmap: Val, bpvids: Val, vmap: Val, vrep_m: Val, abn_edges_m: Val, target: Val, all_caller_clobs: Val, clo_self_vids: Val, blk_acc: Val, sp_p: Val, catch_p: Val) -> Val {
    let res = xa_be_a64_mir_blocks_loop_cs(blocks, i, n, bmap, bpvids, vmap, vrep_m, abn_edges_m, target, all_caller_clobs, blk_acc, sp_p, catch_p, None, None);
    let mblks0 = nth(0, res);
    let mblks = if (pairp(clo_self_vids) && (nth(3, res)).is_none() && (mblks0.len() > 0)) {
        {
            let b0 = mblks0[0];
            map_put(mblks0, 0, map_put(b0, 3, xa_append_fast(b0[3], clo_self_vids)))
        }
    } else {
        mblks0
    };
    vec![mblks, nth(1, res), nth(2, res)]
}

/// Fast pre-check for any `handler` block so catch-reachability worklist is skipped in non-catching functions.
pub fn xa_be_a64_any_handler_blk_p(blocks: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else if al_truthy(&(xa_air_v_has_attr_p(xa_air_blk_attrs(xa_air_v_blk_at(blocks, i)), "handler"))) {
        true
    } else {
        xa_be_a64_any_handler_blk_p(blocks, al_wrap((i + 1)), n)
    }
}

/// Read vreg use count from either a dense `(vmap . i64-vec)` pair or a legacy HAMT map (nil when 0/absent).
pub fn xa_be_a64_use_cnt_get(use_cnt: Val, vname: Val) -> Val {
    if mapp(use_cnt) {
        use_cnt.get(vname)
    } else {
        let vid = xa_air_ra_vmap_get(head(use_cnt), vname);
        if vid.is_none() {
            None
        } else {
            let c = al_vec_ref(tail(use_cnt), vid);
            if (c > 0) {
                c
            } else {
                None
            }
        }
    }
}

/// Test whether `vname` has at least one recorded use in either a dense `(vmap . i64-vec)` pair or a legacy HAMT map.
pub fn xa_be_a64_use_cnt_has(use_cnt: Val, vname: Val) -> Val {
    if mapp(use_cnt) {
        use_cnt.contains_key(vname)
    } else {
        let vid = xa_air_ra_vmap_get(head(use_cnt), vname);
        ((!vid.is_none()) && (al_vec_ref(tail(use_cnt), vid) > 0))
    }
}

/// Single self-tail-recursive 6-arg scanner counting all vreg uses across all blocks directly into mutable `!i64-vec` `uvec`
/// (`binfo = (vec blks nb vmap)`, `iinfo = (cons insts ni)`). Zero HAMT allocations and zero cross-function `!i64-vec` calls.
// local
// !unique: uvec: !i64-vec
fn xa_be_a64_count_fn_uses_loop(binfo: Val, bi: Val, iinfo: Val, ii: Val, ops: Val, uvec: Vec<i64>) -> Val {
    if pairp(ops) {
        let op = head(ops);
        let rest = tail(ops);
        let tag = xa_air_v_op_tag(op);
        if al_eq(tag, sym("var")) {
            let vid = xa_air_ra_vmap_get(al_at(binfo, 2), xa_air_v_op_arg1(op));
            xa_be_a64_count_fn_uses_loop(binfo, bi, iinfo, ii, rest, if vid.is_none() {
                uvec
            } else {
                i64_vec_set(uvec, vid, al_wrap((al_vec_ref(uvec, vid) + 1)))
            })
        } else if al_eq(tag, sym("blk-ref")) {
            let ba = xa_air_v_op_arg2(op);
            xa_be_a64_count_fn_uses_loop(binfo, bi, iinfo, ii, (if ba.is_none() { rest } else { xa_append_fast(ba, rest) }), uvec)
        } else if al_eq(tag, sym("sw-arm")) {
            let ba = xa_air_v_op_arg2(xa_air_v_op_arg2(op));
            xa_be_a64_count_fn_uses_loop(binfo, bi, iinfo, ii, (if ba.is_none() { rest } else { xa_append_fast(ba, rest) }), uvec)
        } else {
            xa_be_a64_count_fn_uses_loop(binfo, bi, iinfo, ii, rest, uvec)
        }
    } else if ((!iinfo.is_none()) && (ii < tail(iinfo))) {
        xa_be_a64_count_fn_uses_loop(binfo, bi, iinfo, al_wrap((ii + 1)), xa_air_inst_args(xa_air_v_inst_at(head(iinfo), ii)), uvec)
    } else if (!iinfo.is_none()) {
        let tm = xa_air_blk_term(xa_air_v_blk_at(al_at(binfo, 0), bi));
        xa_be_a64_count_fn_uses_loop(binfo, al_wrap((bi + 1)), None, 0, (if tm.is_none() { None } else { xa_air_term_args(tm) }), uvec)
    } else if (bi < al_at(binfo, 1)) {
        let blk = xa_air_v_blk_at(al_at(binfo, 0), bi);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        if (ni > 0) {
            xa_be_a64_count_fn_uses_loop(binfo, bi, cons(insts, ni), 1, xa_air_inst_args(xa_air_v_inst_at(insts, 0)), uvec)
        } else {
            let tm = xa_air_blk_term(blk);
            xa_be_a64_count_fn_uses_loop(binfo, al_wrap((bi + 1)), None, 0, (if tm.is_none() { None } else { xa_air_term_args(tm) }), uvec)
        }
    } else {
        uvec
    }
}

/// Accumulate per-vreg use counts across all blocks into a dense `!i64-vec` with zero HAMT allocations.
pub fn xa_be_a64_count_fn_uses_v(blks: Val, nblks: Val, vmap: Val, n_vregs: Val) -> Val {
    xa_be_a64_count_fn_uses_loop(vec![blks, nblks, vmap], 0, None, 0, None, vec![0; (n_vregs) as usize])
}

/// Update fused `(mx hc hfp cmap)` scan tuple for one instruction during MIR lowering (zero allocation on plain ALU/mem ops).
// local
fn xa_be_a64_mir_scan_inst(ins: Val, op: Val, c0: Val, valtbl: Val, fn_lbl_map: Val, sc: Val) -> Val {
    if (c0 == 108) {
        let c2 = (if (op.len() > 2) { al_at(op, 2) } else { 0 });
        if ((c2 == 97) && (op == "l.alloc")) {
            vec![nth(0, sc), true, nth(2, sc), xa_be_a64_call_use_put(nth(3, sc), "rt_alloc", 1)]
        } else if ((c2 == 97) && (op == "l.alloc.fill")) {
            vec![
                xa_be_a64_max2(nth(0, sc), 1),
                true,
                nth(2, sc),
                xa_be_a64_call_use_put(xa_be_a64_call_use_put(nth(3, sc), "rt_alloc", 1), "rt_rem_slot", 3)
            ]
        } else if ((c2 == 115) && (op == "l.store.wb")) {
            vec![nth(0, sc), true, nth(2, sc), xa_be_a64_call_use_put(nth(3, sc), "rt_rem_slot", 3)]
        } else if ((c2 == 109) && (op == "l.memset")) {
            if al_truthy(&(nth(1, sc))) {
                sc
            } else {
                vec![nth(0, sc), true, nth(2, sc), nth(3, sc)]
            }
        } else if ((c2 == 102) && (op == "l.fp.get")) {
            if al_truthy(&(nth(2, sc))) {
                sc
            } else {
                vec![nth(0, sc), nth(1, sc), true, nth(3, sc)]
            }
        } else {
            sc
        }
    } else if (c0 == 99) {
        let args = xa_air_inst_args(ins);
        if ((op == "call") || (op == "call.u")) {
            let flbl = xa_be_a64_fn_lbl(xa_air_v_callee_name(args), fn_lbl_map);
            vec![
                nth(0, sc),
                true,
                nth(2, sc),
                xa_be_a64_call_use_put(nth(3, sc), flbl, xa_be_a64_args_gpr_mask(tail(args), valtbl))
            ]
        } else if ((op == "call.ext") || (op == "call.ext.raw")) {
            if al_truthy(&(nth(1, sc))) {
                sc
            } else {
                vec![nth(0, sc), true, nth(2, sc), nth(3, sc)]
            }
        } else if (op == "call.rt") {
            let rt_name = xa_air_v_callee_name(args);
            let var_p = (if stringp(rt_name) { xa_be_a64_rt_variadic_p(rt_name) } else { None });
            let need = (if al_truthy(&(var_p)) { xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1))) } else { 0 });
            let cm1 = if stringp(rt_name) {
                xa_be_a64_call_use_put(
                    nth(3, sc),
                    rt_name,
                    (if al_truthy(&(var_p)) { 3 } else { xa_be_a64_args_gpr_mask(tail(args), valtbl) })
                )
            } else {
                nth(3, sc)
            };
            vec![xa_be_a64_max2(nth(0, sc), need), true, nth(2, sc), cm1]
        } else if (op == "call.clo") {
            let need = xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)));
            vec![
                xa_be_a64_max2(nth(0, sc), need),
                true,
                nth(2, sc),
                xa_be_a64_call_use_put(nth(3, sc), "rt_call_clo", 7)
            ]
        } else {
            sc
        }
    } else if (c0 == 104) {
        let args = xa_air_inst_args(ins);
        if (op == "h.mv.call") {
            let need = xa_be_a64_max2(0, al_wrap((xa_list_len(args) - 1)));
            vec![
                xa_be_a64_max2(nth(0, sc), need),
                true,
                nth(2, sc),
                xa_be_a64_call_use_put(nth(3, sc), "rt_call_clo", 7)
            ]
        } else if (op == "h.arena.enter") {
            vec![nth(0, sc), true, nth(2, sc), xa_be_a64_call_use_put(nth(3, sc), "rt_arena_enter", 0)]
        } else if (op == "h.arena.exit") {
            let mv_p = (xa_list_len(xa_air_inst_dsts(ins)) > 1);
            let need = (if al_truthy(&(mv_p)) { xa_list_len(args) } else { 0 });
            vec![
                xa_be_a64_max2(nth(0, sc), need),
                true,
                nth(2, sc),
                xa_be_a64_call_use_put(
                    nth(3, sc),
                    (if al_truthy(&(mv_p)) { "rt_arena_exit_mv" } else { "rt_arena_exit" }),
                    (if al_truthy(&(mv_p)) { 0 } else { 1 })
                )
            ]
        } else if (op == "h.clo.new") {
            let na = xa_list_len(args);
            if (na > 1) {
                vec![
                    xa_be_a64_max2(nth(0, sc), na),
                    true,
                    nth(2, sc),
                    xa_be_a64_call_use_put(xa_be_a64_call_use_put(nth(3, sc), "rt_alloc_clo", 15), "rt_rem_slot", 3)
                ]
            } else {
                sc
            }
        } else if (op == "h.catch.enter") {
            if al_truthy(&(nth(1, sc))) {
                sc
            } else {
                vec![nth(0, sc), true, nth(2, sc), nth(3, sc)]
            }
        } else {
            sc
        }
    } else {
        sc
    }
}

/// Compact 7-arg fused MIR + frame/callee-mask instruction loop
/// (`menv = (vec blocks bmap bpvids vmap vrep-m abn target clobs valtbl fn-lbl-map nhr-m fn-lay)`).
// local
fn xa_be_a64_mir_insts_rev_scan(insts: Val, i: Val, n: Val, menv: Val, acc: Val, fmask: Val, cs_sc: Val) -> Val {
    if (i >= n) {
        vec![acc, fmask, head(cs_sc), tail(cs_sc)]
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_be_a64_op_str(xa_air_inst_op(ins));
        let c0 = (if (op.len() > 0) { al_at(op, 0) } else { 0 });
        let vmap = al_at(menv, 3);
        let mi = xa_be_a64_nhr_demote_call(
            xa_be_a64_mir_inst_op(ins, op, c0, vmap, al_at(menv, 4), al_at(menv, 6), al_at(menv, 7)),
            ins,
            op,
            c0,
            al_at(menv, 10)
        );
        let cs0 = head(cs_sc);
        let sc0 = tail(cs_sc);
        let cs1 = if ((c0 == 108) && (op.len() > 2) && (al_at(op, 2) == 99) && (op == "l.clo.self")) {
            xa_rev_prepend(xa_air_ra_bridge_dst_vids(xa_air_inst_dsts(ins), vmap, None), cs0)
        } else {
            cs0
        };
        let sc1 = xa_be_a64_mir_scan_inst(ins, op, c0, al_at(menv, 8), al_at(menv, 9), sc0);
        let extra = (if ((c0 == 104) && (op == "h.case")) { 512 } else { 0 });
        xa_be_a64_mir_insts_rev_scan(insts, al_wrap((i + 1)), n, menv, cons(mi, acc), (fmask | (xa_air_ra_minst_flags(mi) | extra)), (if (al_eq(cs1, cs0) && al_eq(sc1, sc0)) { cs_sc } else { cons(cs1, sc1) }))
    }
}

/// Compact 7-arg fused MIR + frame/callee-mask block loop skipping `blk-refs-loop` on non-CFG terminators.
/// `bflags`: bit 0 = `sp-p`, bit 1 = `catch-p`, bit 2 = `has-sw`.
// local
fn xa_be_a64_mir_blocks_loop_scan(i: Val, n: Val, menv: Val, blk_acc: Val, bflags: Val, cs_acc: Val, sc: Val) -> Val {
    if (i >= n) {
        let cs_vids = (if cs_acc.is_none() { None } else { reverse(cs_acc) });
        let mblks0 = xa_air_list_to_vec(reverse(blk_acc));
        let mblks = if (pairp(cs_vids) && (mblks0.len() > 0)) {
            {
                let b0 = mblks0[0];
                map_put(mblks0, 0, map_put(b0, 3, xa_append_fast(b0[3], cs_vids)))
            }
        } else {
            mblks0
        };
        vec![
            mblks,
            (!((bflags & 1) == 0)),
            (!((bflags & 2) == 0)),
            cs_vids,
            vec![nth(0, sc), nth(1, sc), (!((bflags & 4) == 0)), nth(2, sc)],
            nth(3, sc)
        ]
    } else {
        let blocks = al_at(menv, 0);
        let bmap = al_at(menv, 1);
        let bpvids = al_at(menv, 2);
        let vmap = al_at(menv, 3);
        let vrep_m = al_at(menv, 4);
        let abn_edges_m = al_at(menv, 5);
        let target = al_at(menv, 6);
        let valtbl = al_at(menv, 8);
        let fn_lbl_map = al_at(menv, 9);
        let blk = xa_air_v_blk_at(blocks, i);
        let bname = xa_air_blk_name(blk);
        let battrs = xa_air_blk_attrs(blk);
        let cold_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "cold") } else { None });
        let handler_p = (if pairp(battrs) { xa_air_v_has_attr_p(battrs, "handler") } else { None });
        let params = al_vec_ref(bpvids, i);
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_v_ninsts(insts);
        let mi_res = xa_be_a64_mir_insts_rev_scan(insts, 0, ni, menv, None, 0, cons(cs_acc, sc));
        let minsts_rev = nth(0, mi_res);
        let body_fmask = nth(1, mi_res);
        let cs_acc1 = nth(2, mi_res);
        let sc1 = nth(3, mi_res);
        let tm = xa_air_blk_term(blk);
        let tm_op = xa_be_a64_op_str(xa_air_term_op(tm));
        let tm_args = xa_air_term_args(tm);
        let tc0 = (if (tm_op.len() > 0) { al_at(tm_op, 0) } else { 0 });
        let tcall_p = (if (tc0 == 116) { xa_air_v_tailcall_op_p(tm_op) } else { None });
        let clo_tcall_p = (if al_truthy(&(tcall_p)) { (tm_op == "tailcall.clo") } else { None });
        let ret_p = ((tc0 == 114) && (tm_op == "ret"));
        let cret_p = ((tc0 == 104) && (tm_op == "h.catch-ret"));
        let user_trap_p = (
            (tc0 == 116) &&
            (
                (tm_op == "trap") &&
                (pairp(tm_args) && (xa_be_a64_op_str(xa_air_v_op_arg1(head(tm_args))) == "user"))
            )
        );
        let var_trt_p = if al_truthy(&(tcall_p)) {
            if (tm_op == "tailcall.rt") {
                (if pairp(tm_args) { xa_be_a64_rt_variadic_p(xa_air_v_callee_name(tm_args)) } else { None })
            } else {
                None
            }
        } else {
            None
        };
        let tm_fixed_call_p = if al_truthy(&((if al_truthy(&(ret_p)) { ret_p } else { tcall_p }))) {
            ((!al_truthy(&(clo_tcall_p))) && (!al_truthy(&(var_trt_p))))
        } else {
            None
        };
        let tm_uses = if al_truthy(&(tm_fixed_call_p)) {
            {
                let tm_ucfg = xa_be_a64_mir_mk_use_cfg(tm_op, target, true, ret_p, xa_air_int_term_layout(tm, tm_op, al_at(menv, 11), target));
                xa_be_a64_mir_add_uses_raw(tm_args, 0, vmap, vrep_m, tm_ucfg, 0, 0, None, None)
            }
        } else {
            xa_be_a64_mir_add_uses_nofixed(tm_args, vmap, vrep_m, None)
        };
        let tm_flags = ((if al_truthy(&(tcall_p)) { 2 } else { 0 }) | if (al_truthy(&(clo_tcall_p)) ||
                al_truthy(&(var_trt_p)) ||
                al_truthy(&(cret_p)) ||
                al_truthy(&(user_trap_p))) {
            1
        } else {
            0
        });
        let tm_minst = xa_air_ra_mk_minst(tm_op, tm_uses, None, None, tm_flags);
        let minsts = reverse(cons(tm_minst, minsts_rev));
        let all_fmask = (body_fmask | tm_flags);
        let hcase_refs = if ((body_fmask & 512) == 0) {
            cons(None, None)
        } else {
            xa_air_ra_bridge_hcase_refs_insts(insts, 0, ni, bmap, bpvids, vmap, None, None)
        };
        let has_cfg_p = (
            ((tc0 == 98) && (tm_op == "br")) ||
            (((tc0 == 106) && (tm_op == "jump")) || ((tc0 == 115) && (tm_op == "switch")))
        );
        let trefs = if al_truthy(&(has_cfg_p)) {
            xa_air_ra_bridge_blk_refs_loop(tm_args, bmap, bpvids, vmap, None, None)
        } else {
            cons(None, None)
        };
        let abn_succs = abn_edges_m.get(i);
        let norm_succs = xa_air_ra_iset_from_list(
            if head(hcase_refs).is_none() {
                head(trefs)
            } else {
                xa_append_fast(head(hcase_refs), head(trefs))
            }
        );
        let succs = (if abn_succs.is_none() { norm_succs } else { xa_air_ra_iset_union(abn_succs, norm_succs) });
        let ecs = if tail(hcase_refs).is_none() {
            tail(trefs)
        } else {
            xa_append_fast(tail(hcase_refs), tail(trefs))
        };
        let ce_targets = if (!((body_fmask & 64) == 0)) {
            xa_air_ra_bridge_catch_enters_insts(insts, 0, ni, bmap, None)
        } else {
            None
        };
        let blk_catch = if al_truthy(&(handler_p)) {
            handler_p
        } else {
            (if (!((all_fmask & 192) == 0)) { true } else { cret_p })
        };
        let blk_sp = (if al_truthy(&(blk_catch)) { blk_catch } else { (!((all_fmask & 1) == 0)) });
        let is_sw = ((tc0 == 115) && (tm_op == "switch"));
        let bf1 = (bflags | ((if al_truthy(&(blk_sp)) { 1 } else { 0 }) | ((if al_truthy(&(blk_catch)) { 2 } else { 0 }) | (if al_truthy(&(is_sw)) { 4 } else { 0 }))));
        let sc2 = (if al_truthy(&(tcall_p)) { (if ((tm_op == "tailcall") || (tm_op == "tailcall.u")) { {
            let flbl = xa_be_a64_fn_lbl(xa_air_v_callee_name(tm_args), fn_lbl_map);
            vec![
                nth(0, sc1),
                nth(1, sc1),
                nth(2, sc1),
                xa_be_a64_call_use_put(nth(3, sc1), flbl, xa_be_a64_args_gpr_mask(tail(tm_args), valtbl))
            ]
        } } else { (if al_truthy(&(clo_tcall_p)) { {
            let tneed = xa_be_a64_max2(0, al_wrap((xa_list_len(tm_args) - 1)));
            vec![
                xa_be_a64_max2(nth(0, sc1), tneed),
                true,
                nth(2, sc1),
                xa_be_a64_call_use_put(nth(3, sc1), "rt_call_clo", 7)
            ]
        } } else { (if (tm_op == "tailcall.rt") { {
            let rt_name = xa_air_v_callee_name(tm_args);
            let tneed = if al_truthy(&(var_trt_p)) {
                xa_be_a64_max2(0, al_wrap((xa_list_len(tm_args) - 1)))
            } else {
                0
            };
            let cm2 = if stringp(rt_name) {
                xa_be_a64_call_use_put(
                    nth(3, sc1),
                    rt_name,
                    (if al_truthy(&(var_trt_p)) { 3 } else { xa_be_a64_args_gpr_mask(tail(tm_args), valtbl) })
                )
            } else {
                nth(3, sc1)
            };
            vec![xa_be_a64_max2(nth(0, sc1), tneed), true, nth(2, sc1), cm2]
        } } else { sc1 }) }) }) } else { (if al_truthy(&(user_trap_p)) { {
            let tneed = xa_be_a64_max2(0, al_wrap((xa_list_len(tm_args) - 1)));
            vec![
                xa_be_a64_max2(nth(0, sc1), tneed),
                true,
                nth(2, sc1),
                xa_be_a64_call_use_put(nth(3, sc1), "rt_b_error", 3)
            ]
        } } else { (if al_truthy(&(cret_p)) { vec![nth(0, sc1), true, nth(2, sc1), xa_be_a64_call_use_put(nth(3, sc1), "rt_arena_unwind_to", 3)] } else { sc1 }) }) });
        let mblk = if abn_succs.is_none() {
            xa_air_ra_mk_mblk_hc(i, bname, cold_p, handler_p, params, minsts, succs, ecs, ce_targets)
        } else {
            xa_air_ra_mk_mblk_hca(
                i,
                bname,
                cold_p,
                handler_p,
                params,
                minsts,
                succs,
                ecs,
                ce_targets,
                norm_succs
            )
        };
        xa_be_a64_mir_blocks_loop_scan(al_wrap((i + 1)), n, menv, cons(mblk, blk_acc), bf1, cs_acc1, sc2)
    }
}

/// Build AArch64 MIR together with fused frame scan `(max-stage has-call has-sw has-fp)` and `call-use-m` in one pass.
pub fn xa_be_a64_build_mir_with_scan(air_fn: Val, target: Val, fn_lbl_map: Val) -> Val {
    xa_be_a64_build_mir_with_scan_nhr(air_fn, target, fn_lbl_map, None)
}

/// `xa-be-a64-build-mir-with-scan` with an NHR callee map `nhr-m`: direct calls to its members are not GC safepoints.
pub fn xa_be_a64_build_mir_with_scan_nhr(air_fn: Val, target: Val, fn_lbl_map: Val, nhr_m: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    let nblks = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let vars = xa_air_v_ordered_vars(air_fn);
    let vr = xa_air_ra_bridge_vregs_v(vars, valtbl);
    let vmap = nth(0, vr);
    let vrep_m = nth(1, vr);
    let vregs = nth(2, vr);
    let bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, HashMap::new());
    let bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None);
    let abn_edges_m = if ((nblks == 0) || (!(al_truthy(&(xa_be_a64_any_handler_blk_p(blocks, 0, nblks)))))) {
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
    let all_caller_clobs = xa_air_ra_tgt_all_caller(target);
    let mir_vrep_m = (if al_truthy(&(xa_be_a64_vregs_has_fp_p(vregs, 0, vregs.len()))) { vrep_m } else { None });
    let menv = vec![
        blocks,
        bmap,
        bpvids,
        vmap,
        mir_vrep_m,
        abn_edges_m,
        target,
        all_caller_clobs,
        valtbl,
        fn_lbl_map,
        nhr_m,
        xa_air_int_fn_layout(air_fn, target)
    ];
    let bres = xa_be_a64_mir_blocks_loop_scan(0, nblks, menv, None, 0, None, vec![0, None, None, HashMap::new()]);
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
        nth(3, bres),
        nth(4, bres),
        nth(5, bres)
    ]
}

/// Build the AArch64 MIR function, vreg/block maps, representation map, and closure-self vregs for RA.
pub fn xa_be_a64_build_mir(air_fn: Val, target: Val) -> Val {
    let blocks = xa_air_fn_blocks(air_fn);
    let nblks = xa_air_v_nblks(blocks);
    let valtbl = xa_air_fn_valtbl(air_fn);
    let vars = xa_air_v_ordered_vars(air_fn);
    let vr = xa_air_ra_bridge_vregs_v(vars, valtbl);
    let vmap = nth(0, vr);
    let vrep_m = nth(1, vr);
    let vregs = nth(2, vr);
    let bmap = xa_air_ra_bridge_blk_map_loop(blocks, 0, nblks, HashMap::new());
    let bpvids = xa_air_ra_bridge_blk_param_vids_loop(blocks, 0, nblks, vmap, None);
    let abn_edges_m = if ((nblks == 0) || (!(al_truthy(&(xa_be_a64_any_handler_blk_p(blocks, 0, nblks)))))) {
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
    let all_caller_clobs = xa_air_ra_tgt_all_caller(target);
    let mir_vrep_m = (if al_truthy(&(xa_be_a64_vregs_has_fp_p(vregs, 0, vregs.len()))) { vrep_m } else { None });
    let bres = xa_be_a64_mir_blocks_loop_cs(blocks, 0, nblks, bmap, bpvids, vmap, mir_vrep_m, abn_edges_m, target, all_caller_clobs, None, None, None, None, xa_air_int_fn_layout(air_fn, target));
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
        nth(3, bres)
    ]
}

/// Lower one AIR `c` instruction (`call`, `call.u`, `call.rt`, `call.ext*`, `call.clo`); direct calls stage arguments and
/// receive results only through the B-owned xa-be-a64-call-stage-args / xa-be-a64-call-recv protocol helpers.
pub fn xa_be_a64_lower_inst_op_c(ins: Val, ctx: Val, st: Val, opstr: Val, args: Val, dsts: Val, valtbl: Val) -> Val {
    let fn_lbl_map = al_at(ctx, 0);
    let data_map = al_at(ctx, 1);
    let loc_map = al_at(ctx, 2);
    let vmap = al_at(ctx, 3);
    let fr = al_at(ctx, 4);
    if ((opstr == "call") || (opstr == "call.u")) {
        let cname = xa_air_v_callee_name(args);
        let flbl = xa_be_a64_fn_lbl(cname, fn_lbl_map);
        let use_cnt_m = al_at(ctx, 8);
        let st0 = if al_truthy(&(xa_be_a64_dsts_need_mv_p(dsts, use_cnt_m, None))) {
            xa_be_a64_emit(vec![sym("str-x"), 31, 28, 224], st)
        } else {
            st
        };
        let st1 = {
            let __th_1 = st0;
            let __th_2 = xa_be_a64_call_stage_args(ins, args, valtbl, loc_map, vmap, fr, data_map, __th_1);
            xa_be_a64_emit(vec![sym("bl"), flbl], __th_2)
        };
        xa_be_a64_call_recv(ins, dsts, loc_map, vmap, fr, use_cnt_m, st1)
    } else if (opstr == "call.rt") {
        xa_be_a64_emit_call_rt_ex(dsts, args, loc_map, vmap, fr, valtbl, data_map, al_at(ctx, 8), st)
    } else if ((opstr == "call.ext") || (opstr == "call.ext.raw")) {
        let cmod_c = (if (ctx.len() > 13) { al_at(ctx, 13) } else { None });
        let td = (if cmod_c.is_none() { None } else { xa_cmod_target_desc(cmod_c) });
        xa_be_a64_emit_call_ext(
            (opstr == "call.ext.raw"),
            dsts,
            args,
            loc_map,
            vmap,
            fr,
            valtbl,
            data_map,
            cmod_c,
            td,
            st
        )
    } else if (opstr == "call.clo") {
        xa_be_a64_emit_call_clo_ex(dsts, args, loc_map, vmap, fr, valtbl, data_map, al_at(ctx, 8), st)
    } else {
        panic!("{}", concat("Unsupported AIR-L instruction in xa_be_a64: ", opstr));
    }
}

/// Root symbol of AArch64 MIR dumps: `xa-air-a64-mir-dump` until W13-A switches to `xa-air-a64-mir-dump-v2`.
pub fn xa_be_a64_mir_dump_root() -> Val {
    "xa-air-a64-mir-dump"
}

/// Collect all rodata pool labels referenced by `adr-lbl`/`adrp`/`add-lo12` in AArch64 MIR `insts`.
pub fn xa_be_a64_t2_collect_ro_lbls(insts: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { None });
        let lbl = (if ((al_eq(op, sym("adr-lbl")) || al_eq(op, sym("adrp"))) &&
            (xa_list_len(ins) >= 3) &&
            stringp(nth(2, ins))) { nth(2, ins) } else { (if (al_eq(op, sym("add-lo12")) && (xa_list_len(ins) >= 4) && stringp(nth(3, ins))) { nth(3, ins) } else { None }) });
        xa_be_a64_t2_collect_ro_lbls(tail(insts), (if stringp(lbl) { map_put(acc, lbl, true) } else { acc }))
    }
}

/// Scan reversed `xcmdata` for immutable 8B AArch64 pool entries `(50) (0 lbl) (46 bits)` whose `lbl` is in `want`.
pub fn xa_be_a64_t2_rodata_scan(xs: Val, want: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        let d0 = head(xs);
        let r1 = tail(xs);
        if (pairp(d0) &&
            al_eq(head(d0), 46) &&
            numberp(head(tail(d0))) &&
            pairp(r1) &&
            pairp(head(r1)) &&
            al_eq(head(head(r1)), 0) &&
            stringp(head(tail(head(r1)))) &&
            want.contains_key(head(tail(head(r1)))) &&
            (!seen.contains_key(head(tail(head(r1))))) &&
            pairp(tail(r1)) &&
            (head(tail(r1)) == vec![50])) {
            let lbl = head(tail(head(r1)));
            let bits = head(tail(d0));
            let row = concat(" (", concat(xa_ir_sexp_esc(lbl), concat(" ", concat(bits.to_string(), ")"))));
            xa_be_a64_t2_rodata_scan(tail(r1), want, map_put(seen, lbl, true), concat(row, acc))
        } else {
            xa_be_a64_t2_rodata_scan(r1, want, seen, acc)
        }
    }
}

/// Format optional ` (rodata (LBL BITS) ...)` evidence section for AArch64 rodata constants referenced in `ir-list`.
pub fn xa_be_a64_t2_fmt_rodata(ir_list: Val, xcmdata: Val) -> Val {
    if xcmdata.is_none() {
        ""
    } else {
        let want = xa_be_a64_t2_collect_ro_lbls(ir_list, HashMap::new());
        if (want.len() == 0) {
            ""
        } else {
            let rows = xa_be_a64_t2_rodata_scan(xcmdata, want, HashMap::new(), "");
            if (rows == "") {
                ""
            } else {
                concat(" (rodata", concat(rows, ")"))
            }
        }
    }
}

/// Text appended to one AArch64 dump entry for AIR function `afn`, MIR `ir-list` and `xcmdata`: includes `(rodata ...)`
/// when `ir-list` loads rodata pool constants for Tier-2 out-slot calls.
pub fn xa_be_a64_mir_dump_ev_data(afn: Val, ir_list: Val, xcmdata: Val) -> Val {
    let t2 = xa_be_a64_tier2_dump_ev(afn, ir_list);
    if (t2 == "") {
        ""
    } else {
        let ro = if (xa_be_a64_tier2_out_bytes(afn) > 0) {
            xa_be_a64_t2_fmt_rodata(ir_list, xcmdata)
        } else {
            ""
        };
        concat(" (ev 1 ", concat(t2, concat(ro, ")")))
    }
}

/// Text appended to one AArch64 dump entry for AIR function `afn` and its MIR `ir-list`: the evidence element
/// ` (ev 1 (air-fn ...) (tier2-v1 ...))` of xa-be-a64-mir-dump-ev-data, carried under today's `-v1` root too (W13-A adds
/// `csp-v1` with the `-v2` root).
pub fn xa_be_a64_mir_dump_ev(afn: Val, ir_list: Val) -> Val {
    xa_be_a64_mir_dump_ev_data(afn, ir_list, None)
}

/// Header of a Typed Alien-S AArch64 MIR dump in `mode`: today's `-v1` root with no AIR-H and no AIR-L (W13-A prints
/// the `-v2` root with the verified AIR-L module `air-l`).
pub fn xa_be_a64_mir_dump_head(mode: Val, air_h: Val, air_l: Val) -> Val {
    concat("(", concat(xa_be_a64_mir_dump_root(), concat(" \"", concat(mode, "\" nil nil\n"))))
}

