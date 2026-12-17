// [Alien pure view (rust) | 77 fns, 0 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Accumulate upper capability bits (raws, pvec, map, pfold, pmapv, pmap, jit-sb, cli-gen) for symbol `nm`.
// local
fn xa_air_rt_diet_ref_bits_hi(nm: Val, bits: Val) -> Val {
    let b8 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "raws"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "f64_struct"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "i64_struct")))) {
        (bits | 256)
    } else {
        bits
    };
    let b9 = (if al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "pvec"))) { (b8 | 512) } else { b8 });
    let b10 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "map"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "hnode"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "json")))) {
        (b9 | 1024)
    } else {
        b9
    };
    let b11 = if (al_truthy(&(string_eq_at(nm, 0, "rt_b_pfold"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_clo_pfold"))) ||
            (nm == "rt_acr_pfold")) {
        (b10 | 2048)
    } else {
        b10
    };
    let b12 = if (al_truthy(&(string_eq_at(nm, 0, "rt_b_pmap_vec"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_clo_pmap_vec"))) ||
            (nm == "rt_acr_pmap_vec")) {
        (b11 | 4096)
    } else {
        b11
    };
    let b14 = if (al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "xa_jit_sandbox"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "xa_jit_compile"))) ||
            al_truthy(&(xa_air_rt_diet_has_sub_p(nm, "w2s_sb_common"))) ||
            (nm == "rt_sandbox_worker_main") ||
            al_truthy(&(string_eq_at(nm, 0, "rt_b_node_"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_clo_node_"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_acr_node_"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_b_recv"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_clo_recv"))) ||
            al_truthy(&(string_eq_at(nm, 0, "rt_acr_recv"))) ||
            (nm == "rt_w2p_dec_val") ||
            (nm == "rt_wire_decode")) {
        (b12 | 16384)
    } else {
        b12
    };
    if (nm == "rt_cli_validate_flags") {
        (b14 | 32768)
    } else {
        b14
    }
}

/// Scan runtime symbol list `refs` into the closed-world diet capability bitmask `bits`.
// local
fn xa_air_rt_diet_scan_bits(refs: Val, bits: Val) -> Val {
    if refs.is_none() {
        bits
    } else {
        let nm = head(refs);
        xa_air_rt_diet_scan_bits(tail(refs), if stringp(nm) {
            xa_air_rt_diet_ref_bits_hi(nm, xa_air_rt_diet_ref_bits_lo(nm, bits))
        } else {
            bits
        })
    }
}

/// Allowlist of user runtime calls proven not to allocate compound values or need generic formatting/symbol interning.
// local
fn xa_air_rt_cli_min_u_ref_ok_p(nm: Val) -> Val {
    if (!stringp(nm)) {
        true
    } else {
        xa_set_has(
            nm,
            " rt_b_print_str rt_b_print_err_str rt_b_error_str rt_b_write_stdout rt_b_null rt_b_not rt_b_eq rt_div_zero rt_prim_oob rt_sb_stack_err rt_err_type rt_err_i64_val rt_err_not_num rt_err_pair rt_err_arity rt_err_notfn rt_b_fx_add rt_b_fx_sub rt_b_fx_mul rt_b_fx_div rt_b_fx_mod rt_b_fx_lt rt_b_fx_gt rt_b_fx_le rt_b_fx_ge rt_b_fx_eq rt_b_fxand rt_b_fxor rt_b_fxxor rt_b_fxshl rt_b_fxshr rt_b_string_length rt_b_char_code_at rt_b_string_eq_at rt_b_str_eq rt_b_string_find rt_write_all rt_write_cstr "
        )
    }
}

/// True when every symbol in `u-refs` belongs to the minimal custom-CLI allowlist.
// local
fn xa_air_rt_cli_min_u_refs_ok_p(refs: Val) -> Val {
    if refs.is_none() {
        true
    } else if al_truthy(&(xa_air_rt_cli_min_u_ref_ok_p(head(refs)))) {
        xa_air_rt_cli_min_u_refs_ok_p(tail(refs))
    } else {
        None
    }
}

/// Append closed-world subtype and pool-kind aliases whose capability bit is clear in `bits` onto `acc`.
// local
fn xa_air_rt_append_sub_elf_alts(bits: Val, acc: Val) -> Val {
    let a0 = if ((bits & 4) == 0) {
        cons(
            cons("rt_b_f64_vec_set", "rt_lib_free_perm_slabs"),
            cons(
                cons("rt_b_f64_vec_ref", "rt_lib_free_perm_slabs"),
                cons(cons("rt_b_f64_vec_len", "rt_lib_free_perm_slabs"), acc)
            )
        )
    } else {
        acc
    };
    let a1 = if ((bits & 8) == 0) {
        cons(
            cons("rt_b_f32_vec_set", "rt_lib_release_msgs"),
            cons(
                cons("rt_b_f32_vec_ref", "rt_lib_release_msgs"),
                cons(cons("rt_b_f32_vec_len", "rt_lib_release_msgs"), a0)
            )
        )
    } else {
        a0
    };
    let a2 = if ((bits & 16) == 0) {
        cons(
            cons("rt_b_i64_vec_set", "rt_lib_free_orphans_raw"),
            cons(
                cons("rt_b_i64_vec_ref", "rt_lib_free_orphans_raw"),
                cons(cons("rt_b_i64_vec_len", "rt_lib_free_orphans_raw"), a1)
            )
        )
    } else {
        a1
    };
    let a3 = if ((bits & 32) == 0) {
        cons(
            cons("rt_b_i32_vec_set", "rt_lib_wake_actors"),
            cons(
                cons("rt_b_i32_vec_ref", "rt_lib_wake_actors"),
                cons(cons("rt_b_i32_vec_len", "rt_lib_wake_actors"), a2)
            )
        )
    } else {
        a2
    };
    let a4 = if ((bits & 64) == 0) {
        cons(
            cons("rt_b_u8_vec_set", "rt_lib_evict_handshakes"),
            cons(
                cons("rt_b_u8_vec_ref", "rt_lib_evict_handshakes"),
                cons(cons("rt_b_u8_vec_len", "rt_lib_evict_handshakes"), a3)
            )
        )
    } else {
        a3
    };
    let a5 = if ((bits & 128) == 0) {
        cons(
            cons("rt_b_slice_ref", "rt_lib_reap_all"),
            cons(
                cons("rt_b_slice_to_string", "rt_lib_reap_all"),
                cons(cons("rt_b_slice_to_symbol", "rt_lib_reap_all"), a4)
            )
        )
    } else {
        a4
    };
    let a6 = if ((bits & 256) == 0) {
        cons(
            cons("rt_w1d_raws_at", "rt_lib_stop_pool"),
            cons(cons("rt_w1d_eq_cross_struct", "rt_lib_stop_pool"), a5)
        )
    } else {
        a5
    };
    let a7 = if ((bits & 512) == 0) {
        cons(
            cons("rt_b_pvec_get", "rt_lib_thr_key_set"),
            cons(
                cons("rt_b_pvec_set", "rt_lib_thr_key_set"),
                cons(cons("rt_b_pvec_len", "rt_lib_thr_key_set"), a6)
            )
        )
    } else {
        a6
    };
    let a8 = if ((bits & 1024) == 0) {
        cons(
            cons("rt_w1d_map_put_unchecked", "rt_lib_thr_key_clear"),
            cons(
                cons("rt_w1d_hnode_eq", "rt_lib_thr_key_clear"),
                cons(cons("rt_w1d_hash_hnode", "rt_lib_thr_key_clear"), a7)
            )
        )
    } else {
        a7
    };
    let a9 = if ((bits & 2048) == 0) {
        cons(cons("rt_w2p_pfold_chunk_entry", "rt_lib_attach_tc"), a8)
    } else {
        a8
    };
    if ((bits & 4096) == 0) {
        cons(cons("rt_w2p_pmap_chunk_entry", "rt_lib_thread_detach"), a9)
    } else {
        a9
    }
}

/// True when any symbol in `refs` invokes `xa-try` (`rt_b_xa_try` / `rt_clo_xa_try`).
pub fn xa_air_rt_refs_use_try_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&({
        let nm = head(refs);
        (stringp(nm) && ((nm == "rt_b_xa_try") || (nm == "rt_clo_xa_try")))
    })) {
        true
    } else {
        xa_air_rt_refs_use_try_p(tail(refs))
    }
}

/// True when any symbol in `refs` interns or decodes symbols beyond static `t`.
pub fn xa_air_rt_refs_use_sym_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&({
        let nm = head(refs);
        if stringp(nm) {
            if (nm.len() >= 8) {
                if al_truthy(&(string_eq_at(nm, 0, "rt_"))) {
                    xa_set_has(
                        nm,
                        " rt_intern_buf rt_intern_buf_ptr rt_b_string_to_symbol rt_clo_string_to_symbol rt_b_sym rt_clo_sym rt_b_slice_to_symbol rt_clo_slice_to_symbol rt_str_range_to_sym rt_b_parse_lisp rt_clo_parse_lisp rt_parse_lisp rt_b_format_program rt_clo_format_program rt_cli_aln_file_arg rt_cli_aln_manifest "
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
    })) {
        true
    } else {
        xa_air_rt_refs_use_sym_p(tail(refs))
    }
}

/// True when any symbol in `refs` interns symbols on user hot paths or runtime helpers after init.
// local
fn xa_air_rt_refs_use_hot_sym_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&({
        let nm = head(refs);
        if stringp(nm) {
            if (nm.len() >= 8) {
                if al_truthy(&(string_eq_at(nm, 0, "rt_"))) {
                    xa_set_has(
                        nm,
                        " rt_b_string_to_symbol rt_clo_string_to_symbol rt_b_sym rt_clo_sym rt_b_slice_to_symbol rt_clo_slice_to_symbol rt_str_range_to_sym rt_b_parse_lisp rt_clo_parse_lisp rt_parse_lisp rt_b_format_program rt_clo_format_program rt_cli_aln_file_arg rt_cli_aln_manifest "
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
    })) {
        true
    } else {
        xa_air_rt_refs_use_hot_sym_p(tail(refs))
    }
}

/// True when any symbol in `refs` can create an `ext-bytes` or `mut-bytes` handle (including host-registered `--lib` views).
// local
fn xa_air_rt_refs_use_eb_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&({
        let nm = head(refs);
        (
            stringp(nm) &&
            (
                (nm == "rt_ext_bytes_from_str") ||
                (
                    (nm == "rt_clo_ext_bytes_from_str") ||
                    (
                        (nm == "rt_ffi_ext_bytes_wrap") ||
                        (
                            (nm == "rt_clo_ffi_ext_bytes_wrap") ||
                            (
                                (nm == "rt_ffi_cmutbytes_to_val") ||
                                (
                                    (nm == "rt_ffi_cbytes_view_to_val") ||
                                    ((nm == "rt_b_ext_bytes_from_str") || (nm == "rt_lib_ext_bytes_register"))
                                )
                            )
                        )
                    )
                )
            )
        )
    })) {
        true
    } else {
        xa_air_rt_refs_use_eb_p(tail(refs))
    }
}

/// Conservative predicate: true when runtime symbol `nm` can produce a tag-6 BigInt value.
// local
fn xa_air_rt_ref_uses_big_p(nm: Val) -> Val {
    if stringp(nm) {
        al_or(
            xa_air_rt_diet_has_sub_p(nm, "big"),
            || al_or(
                xa_air_rt_diet_has_sub_p(nm, "i64_to_val"),
                || al_or(
                    xa_air_rt_diet_has_sub_p(nm, "u64_to_val"),
                    || al_or(
                        xa_air_rt_diet_has_sub_p(nm, "u64"),
                        || al_or(
                            xa_air_rt_diet_has_sub_p(nm, "i64_at"),
                            || al_or(
                                xa_air_rt_diet_has_sub_p(nm, "cstr_to_num"),
                                || al_or(
                                    xa_air_rt_diet_has_sub_p(nm, "string_to_number"),
                                    || al_or(
                                        xa_air_rt_diet_has_sub_p(nm, "parse_lisp"),
                                        || al_or(
                                            xa_air_rt_diet_has_sub_p(nm, "f64_to_int"),
                                            || al_or(
                                                xa_air_rt_diet_has_sub_p(nm, "f64_to_bits"),
                                                || al_or(
                                                    xa_air_rt_diet_has_sub_p(nm, "read_i64"),
                                                    || al_or(
                                                        xa_air_rt_diet_has_sub_p(nm, "ptr_add"),
                                                        || al_or(
                                                            xa_air_rt_diet_has_sub_p(nm, "alloc_buf"),
                                                            || al_or(
                                                                xa_air_rt_diet_has_sub_p(nm, "secret_alloc"),
                                                                || al_or(
                                                                    xa_air_rt_diet_has_sub_p(nm, "sys_time"),
                                                                    || al_or(
                                                                        xa_air_rt_diet_has_sub_p(nm, "sys_wall"),
                                                                        || al_or(
                                                                            xa_air_rt_diet_has_sub_p(nm, "sys_stat"),
                                                                            || al_or(
                                                                                xa_air_rt_diet_has_sub_p(nm, "sys_lstat"),
                                                                                || al_or(
                                                                                    xa_air_rt_diet_has_sub_p(nm, "fd_size"),
                                                                                    || al_or(
                                                                                        xa_air_rt_diet_has_sub_p(nm, "fd_mmap"),
                                                                                        || al_or(
                                                                                            xa_air_rt_diet_has_sub_p(nm, "fd_write"),
                                                                                            || al_or(
                                                                                                xa_air_rt_diet_has_sub_p(nm, "uring"),
                                                                                                || al_or(
                                                                                                    xa_air_rt_diet_has_sub_p(nm, "proc_spawn"),
                                                                                                    || al_or(
                                                                                                        xa_air_rt_diet_has_sub_p(nm, "shm_ring"),
                                                                                                        || al_or(
                                                                                                            xa_air_rt_diet_has_sub_p(nm, "xxh64"),
                                                                                                            || al_or(
                                                                                                                xa_air_rt_diet_has_sub_p(nm, "i128"),
                                                                                                                || xa_set_has(
                                                                                                                    nm,
                                                                                                                    " rt_add2 rt_sub2 rt_mul2 rt_div2 rt_mod2 rt_neg rt_add2_fold rt_sub2_fold rt_mul2_fold rt_variadic_add rt_variadic_mul rt_b_add rt_b_sub rt_b_mul rt_b_int rt_clo_add rt_clo_sub rt_clo_mul rt_clo_div rt_clo_mod rt_clo_int rt_b_i32_vec_dot rt_clo_i32_vec_dot rt_b_i32_vec_sum rt_clo_i32_vec_sum rt_vref_i64s rt_b_pfold rt_clo_pfold "
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    }
}

/// True when any symbol in `refs` can construct a tag-6 BigInt value.
// local
fn xa_air_rt_refs_use_big_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_ref_uses_big_p(head(refs)))) {
        true
    } else {
        xa_air_rt_refs_use_big_p(tail(refs))
    }
}

/// True when every compile-time BigInt literal in `bigord` has fewer than `lim` decimal digits.
// local
fn xa_air_rt_bigs_all_small_p(bigord: Val, lim: Val) -> Val {
    if bigord.is_none() {
        true
    } else if (tail(head(bigord)).len() >= lim) {
        None
    } else {
        xa_air_rt_bigs_all_small_p(tail(bigord), lim)
    }
}

/// True when any string symbol in `refs` appears in space-delimited `set`.
// local
fn xa_air_rt_refs_in_p(refs: Val, set_2: Val) -> Val {
    if refs.is_none() {
        None
    } else if (stringp(head(refs)) && al_truthy(&(xa_set_has(head(refs), set_2)))) {
        true
    } else {
        xa_air_rt_refs_in_p(tail(refs), set_2)
    }
}

/// True when compiler-module type code `rt` may hold an arbitrary-precision BigInt (not strictly scalar/SIMD).
// local
fn xa_air_rt_rt_may_big_p(rt: Val) -> Val {
    if (rt.is_none() || (rt == 0)) {
        true
    } else if ((rt == 1) ||
        (!stringp(rt)) ||
        al_truthy(&(xa_set_has(rt, " f64 str sym bool nil u8-vec i32-vec i64-vec f32-vec f64-vec ")))) {
        None
    } else {
        al_or(
            xa_air_rt_diet_has_sub_p(rt, "int"),
            || al_or(
                xa_air_rt_diet_has_sub_p(rt, "num"),
                || al_or(
                    xa_air_rt_diet_has_sub_p(rt, "i64b"),
                    || al_or(
                        xa_air_rt_diet_has_sub_p(rt, "any"),
                        || al_or(
                            xa_air_rt_diet_has_sub_p(rt, "list"),
                            || al_or(
                                xa_air_rt_diet_has_sub_p(rt, "pair"),
                                || al_or(
                                    xa_air_rt_diet_has_sub_p(rt, "map"),
                                    || al_or(
                                        xa_air_rt_diet_has_sub_p(rt, "struct:"),
                                        || al_or(
                                            xa_air_rt_diet_has_sub_p(rt, "adt:"),
                                            || al_or(xa_air_rt_diet_has_sub_p(rt, "pvec"), || xa_air_rt_diet_has_sub_p(rt, "rec:"))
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

/// Push every `(var init)` binding init expression from `bs` onto `stk` for `xa-air-rt-trivial-work-p`.
// local
fn xa_air_rt_push_let_inits(bs: Val, stk: Val) -> Val {
    if bs.is_none() {
        stk
    } else {
        let b = head(bs);
        xa_air_rt_push_let_inits(tail(bs), (if (pairp(b) && pairp(tail(b))) { cons(head(tail(b)), stk) } else { stk }))
    }
}

/// True when every S-expression in `stk` is a pure constructor/accessor/predicate that cannot synthesize a BigInt.
// local
fn xa_air_rt_trivial_work_p(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        if (e.is_none() || symbolp(e) || numberp(e) || stringp(e)) {
            xa_air_rt_trivial_work_p(tail(stk))
        } else if (pairp(e) && symbolp(head(e))) {
            let s0 = head(e).to_string();
            let s = if ((s0.len() >= 7) &&
                    ((&s0[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_b_")) {
                (&s0[7..s0.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                s0
            };
            if (s == "quote") {
                xa_air_rt_trivial_work_p(tail(stk))
            } else if (((s == "let") || (s == "let*")) && pairp(tail(e))) {
                xa_air_rt_trivial_work_p(xa_air_rt_push_let_inits(head(tail(e)), xa_append_fast(tail(tail(e)), tail(stk))))
            } else if al_truthy(&(xa_set_has(
                s,
                " vec vec-ref vec-set vec-len vecp eq fx= fx>= fx< fx<= fx> and or not if progn error null pairp __xa_vec_lit __xa_plain_vec_p __xa_raw_f64_struct_p __xa_raw_i64_struct_p __xa_raw_f64_struct __xa_raw_i64_struct __xa_raw_f64_ref __xa_raw_i64_ref "
            ))) {
                xa_air_rt_trivial_work_p(xa_append_fast(tail(e), tail(stk)))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// True when any exported function in `cmod` has a BigInt-capable return type and a non-trivial body.
// local
fn xa_air_rt_exports_compute_big_loop(names: Val, cmod: Val, funs: Val, ftypes: Val) -> Val {
    if names.is_none() {
        None
    } else {
        let nm = head(names);
        if ((!(al_truthy(&(xa_air_m4b_export_p(cmod, nm))))) ||
            al_truthy(&(xa_set_has(nm, " vec-get-or pvec-get-or map-get-or get-or list-head-or ")))) {
            xa_air_rt_exports_compute_big_loop(tail(names), cmod, funs, ftypes)
        } else {
            let rec = xa_sb_get_val(nm, funs);
            let thit = xa_sb_get(nm, ftypes);
            let rt = (if (pairp(thit) && pairp(tail(thit))) { tail(tail(thit)) } else { 0 });
            if (al_truthy(&(xa_air_rt_rt_may_big_p(rt))) &&
                (!(al_truthy(&(xa_air_rt_trivial_work_p((if pairp(rec) { nth(3, rec) } else { None }))))))) {
                true
            } else {
                xa_air_rt_exports_compute_big_loop(tail(names), cmod, funs, ftypes)
            }
        }
    }
}

/// Append sub-quadratic BigInt s2n/fmt dead-shaking aliases onto `acc` when unreachable by module literals, refs, or exports.
// local
fn xa_air_rt_append_dc_alts(par_p: Val, cmod: Val, r1: Val, r2: Val, req_no_quos: Val, lib_p: Val, acc: Val) -> Val {
    if (al_truthy(&(par_p)) ||
        cmod.is_none() ||
        (al_truthy(&(req_no_quos)) && (!xa_cmod_xcmquos(cmod).is_none()))) {
        acc
    } else {
        let bigs = xa_cmod_xcmbigord(cmod);
        let s2n_set = " rt_b_string_to_number rt_clo_string_to_number rt_b_int rt_clo_int rt_b_parse_lisp rt_clo_parse_lisp rt_b_try_parse_lisp rt_clo_try_parse_lisp ";
        let fmt_set = " rt_b_number_to_string rt_clo_number_to_string rt_b_str rt_clo_str rt_b_format_sexp rt_clo_format_sexp rt_b_format_program rt_clo_format_program rt_b_print rt_clo_print rt_b_print_err rt_clo_print_err ";
        let a1 = if (al_truthy(&(xa_air_rt_bigs_all_small_p(bigs, 4000))) &&
                (!(al_truthy(&(xa_air_rt_refs_in_p(r1, s2n_set))))) &&
                (!(al_truthy(&(xa_air_rt_refs_in_p(r2, s2n_set)))))) {
            cons(cons("rt_w1n_s2n_dc", "rt_w1n_s2n_big_loop"), acc)
        } else {
            acc
        };
        let tt = xa_cmod_typtbl(cmod);
        let ft = (if pairp(tt) { head(tt) } else { None });
        let no_exp = if al_truthy(&(lib_p)) {
            lib_p
        } else {
            (
                (!ft.is_none()) &&
                (!(al_truthy(&(xa_air_rt_exports_compute_big_loop(xa_cmod_xcmfunord(cmod), cmod, xa_cmod_xcmfuns(cmod), ft)))))
            )
        };
        if (al_truthy(&(no_exp)) &&
            al_truthy(&(xa_air_rt_bigs_all_small_p(bigs, 2300))) &&
            (!(al_truthy(&(xa_air_rt_refs_in_p(r1, fmt_set))))) &&
            (!(al_truthy(&(xa_air_rt_refs_in_p(r2, fmt_set)))))) {
            cons(cons("rt_w1n_fmt_big_dc", "rt_w1n_fmt_big_quad"), a1)
        } else {
            a1
        }
    }
}

/// Append closed-world generic-CLI zero-arity and scalar-result aliases onto `acc`.
// local
fn xa_air_rt_append_cli_zero_alts(u_all: Val, cmod: Val, cli_main_p: Val, all_zero_p: Val, has_repl_p: Val, scalar_p: Val, cli_args_p: Val, ubits: Val, acc: Val) -> Val {
    let a0 = if (al_truthy(&(cli_main_p)) || al_truthy(&(has_repl_p))) {
        acc
    } else {
        cons(cons("rt_cli_run_repl", "rt_err_arity"), acc)
    };
    let a1 = if (al_truthy(&(cli_main_p)) || (!al_truthy(&(all_zero_p)))) {
        a0
    } else {
        {
            let b0 = cons(
                cons("rt_cli_file_arg", "rt_err_arity"),
                cons(
                    cons("rt_cli_aln_file_arg", "rt_err_arity"),
                    cons(cons("rt_cli_aln_manifest", "rt_err_arity"), a0)
                )
            );
            let parse_off = (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_parse_lisp", u_all)))));
            let cons_off = if al_truthy(&(scalar_p)) {
                ((!al_truthy(&(cli_args_p))) && (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_cons", u_all))))))
            } else {
                None
            };
            let cstr_noop = if al_truthy(&(cons_off)) {
                (
                    (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_sys_argv", u_all))))) &&
                    (!(al_truthy(&(xa_air_rt_in_list_p("rt_w1s_str_from_cstr", u_all)))))
                )
            } else {
                None
            };
            let b1 = if al_truthy(&(parse_off)) {
                cons(
                    cons(
                        "rt_b_parse_lisp",
                        (if al_truthy(&(cstr_noop)) { "rt_cli_parse_zero_args_cstr" } else { "rt_cli_parse_zero_args" })
                    ),
                    cons(cons("rt_cli_args_list", "rt_cli_noop_id"), b0)
                )
            } else {
                b0
            };
            let cstr_off = (
                (!(al_truthy(&(xa_air_rt_in_list_p("rt_cstr_to_num", u_all))))) &&
                (cmod.is_none() || xa_cmod_xcmbigord(cmod).is_none())
            );
            let b2 = (if al_truthy(&(cstr_off)) { cons(cons("rt_cstr_to_num", "rt_err_arity"), b1) } else { b1 });
            let s2n_off = if al_truthy(&(cstr_off)) {
                if al_truthy(&(parse_off)) {
                    (
                        ((ubits & 1) == 0) &&
                        (
                            (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_string_to_number", u_all))))) &&
                            (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_int", u_all)))))
                        )
                    )
                } else {
                    None
                }
            } else {
                None
            };
            let b2b = if al_truthy(&(s2n_off)) {
                cons(cons("rt_b_string_to_number", "rt_err_arity"), b2)
            } else {
                b2
            };
            let b3 = (if al_truthy(&(cons_off)) { cons(cons("rt_b_cons", "rt_err_arity"), b2b) } else { b2b });
            let b4 = if al_truthy(&(cstr_noop)) {
                cons(cons("rt_w1s_str_from_cstr", "rt_cli_noop_id"), b3)
            } else {
                b3
            };
            let b5 = if (al_truthy(&(scalar_p)) && (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_reverse", u_all)))))) {
                cons(cons("rt_b_reverse", "rt_cli_noop_id"), b4)
            } else {
                b4
            };
            let b6 = if (al_truthy(&(scalar_p)) && (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_car", u_all)))))) {
                cons(cons("rt_b_car", "rt_err_arity"), b5)
            } else {
                b5
            };
            if (al_truthy(&(scalar_p)) && (!(al_truthy(&(xa_air_rt_in_list_p("rt_b_cdr", u_all)))))) {
                cons(cons("rt_b_cdr", "rt_err_arity"), b6)
            } else {
                b6
            }
        }
    };
    if ((!al_truthy(&(cli_main_p))) && al_truthy(&(all_zero_p)) && al_truthy(&(scalar_p))) {
        cons(cons("rt_cli_emit_result", "rt_cli_emit_result_scalar"), a1)
    } else if ((!al_truthy(&(cli_main_p))) && al_truthy(&(xa_air_m4b_exports_no_ret_pair_p(cmod)))) {
        cons(cons("rt_cli_emit_result", "rt_cli_emit_result_nopair"), a1)
    } else {
        a1
    }
}

/// Build the compact standalone ELF alias list with full module/export/profile context (`u-all` = user+bclo+init refs).
pub fn xa_air_rt_compact_elf_alts_ext(u_refs: Val, u_all: Val, extra_roots: Val, daemon_p: Val, cmod: Val, cli_main_p: Val, all_zero_p: Val, has_repl_p: Val) -> Val {
    let u_both = xa_append_fast(u_refs, u_all);
    let par_p = al_or(xa_air_rt_refs_use_par_p(u_both), || xa_air_rt_refs_use_par_p(extra_roots));
    let try_p = (if al_truthy(&(par_p)) { par_p } else { xa_air_rt_refs_use_try_p(u_both) });
    let clo_p = if al_truthy(&(par_p)) {
        par_p
    } else {
        (if al_truthy(&(try_p)) { try_p } else { xa_air_rt_refs_use_clo_p(u_both) })
    };
    let arena_p = if al_truthy(&(par_p)) {
        par_p
    } else {
        al_or(xa_air_rt_refs_use_arena_p(u_both), || xa_air_rt_refs_use_arena_p(extra_roots))
    };
    let cli_args_p = al_or(
        xa_air_rt_in_list_p("rt_b_cli_args", u_both),
        || xa_air_rt_in_list_p("rt_clo_cli_args", u_both)
    );
    let all_zero_eff = if al_truthy(&(all_zero_p)) {
        (!(al_truthy(&(xa_air_rt_in_list_p("rt_w2s_jit_cli_exec", extra_roots)))))
    } else {
        None
    };
    let a0 = cons(
        cons("rt_w1n_fmt_u64_long", "rt_w1n_fmt_u64_long_diet"),
        if (al_truthy(&(xa_air_rt_in_list_p("rt_ffi_alloc_buf", u_both))) ||
                al_truthy(&(xa_air_rt_in_list_p("rt_clo_ffi_alloc_buf", u_both))) ||
                al_truthy(&(xa_air_rt_in_list_p("rt_ffi_alloc_buf", extra_roots)))) {
            xa_air_rt_standalone_jit_alts()
        } else {
            cons(
                cons("rt_ffi_slab_shutdown", "rt_lib_stop_threads_nopar"),
                cons(cons("rt_ffi_slab_free", "rt_ffi_slab_free_none"), xa_air_rt_standalone_jit_alts())
            )
        }
    );
    let a1 = if al_truthy(&(par_p)) {
        a0
    } else {
        xa_append_fast(
            vec![
                cons("rt_sb_unlock_locks", "rt_sb_unlock_locks_nopar"),
                cons("rt_w1s_acr_arena_unspill", "rt_lib_stop_threads_nopar"),
                cons("rt_w2p_poa_drop", "rt_lib_stop_threads_nopar"),
                cons("rt_w2p_sbin_drop", "rt_w1s_los_drop"),
                cons("rt_w2p_sbin_release_all_tc", "rt_w1s_los_release_all_tc"),
                cons("rt_w1s_gc_scan_major_loop_sbin", "rt_w1s_gc_scan_major_loop_sbin_diet")
            ],
            a0
        )
    };
    let a2 = (if (al_truthy(&(par_p)) ||
        al_truthy(&(xa_air_rt_refs_use_apply_p(u_both))) ||
        al_truthy(&(xa_air_rt_refs_use_apply_p(extra_roots)))) { a1 } else { (if ((!al_truthy(&(cli_main_p))) && al_truthy(&(all_zero_p))) { cons(cons("rt_apply_list", "rt_apply_list_zero"), a1) } else { cons(cons("rt_apply_list", "rt_apply_list_plain"), a1) }) });
    let a3 = if al_truthy(&(daemon_p)) {
        a2
    } else {
        xa_append_fast(
            vec![
                cons("rt_cli_run_comp_daemon", "rt_cli_no_comp_daemon"),
                cons("rt_w1s_helper_spawn", "rt_lib_stop_threads_nopar"),
                cons("rt_w1s_compile_run_p", "rt_lib_stop_threads_nopar"),
                cons("rt_w1s_helper_reap", "rt_pal_futex_table_destroy"),
                cons("rt_w1s_prefault_nursery", "rt_freeze_noop"),
                cons("rt_w1s_prefault_init", "rt_aot_jit_unwind"),
                cons("rt_w1s_nursery_grow_pf", "rt_aot_jit_unwind"),
                cons("rt_w1s_exit_detach", "rt_freeze_noop")
            ],
            a2
        )
    };
    let a3b = if ((!cmod.is_none()) && xa_cmod_xcmprof(cmod).is_none()) {
        cons(cons("rt_print_profile", "rt_print_profile_empty"), a3)
    } else {
        a3
    };
    let a3c = (if al_truthy(&(clo_p)) { a3b } else { cons(cons("rt_err_arity_clo", "rt_err_arity"), a3b) });
    let a3c1 = if (al_truthy(&(xa_air_rt_in_list_p("rt_err_i64_val", u_both))) ||
            al_truthy(&(xa_air_rt_in_list_p("rt_err_i64_val", extra_roots)))) {
        a3c
    } else {
        cons(cons("rt_err_i64_msg", "rt_err_type"), a3c)
    };
    let a3c2 = (if al_truthy(&(arena_p)) { a3c1 } else { xa_append_fast(xa_air_rt_no_arena_elf_alts(), a3c1) });
    let a3d = if al_truthy(&(try_p)) {
        a3c2
    } else {
        cons(cons("rt_fatal_str", "rt_fatal_str_plain"), a3c2)
    };
    let ubits = xa_air_rt_diet_scan_bits(u_both, 0);
    let no_consts = (
        (!cmod.is_none()) &&
        (
            xa_cmod_xcmsymord(cmod).is_none() &&
            (xa_cmod_xcmbigord(cmod).is_none() && xa_cmod_xcmquos(cmod).is_none())
        )
    );
    let no_qs = (cmod.is_none() || (xa_qs_static_quos(xa_cmod_xcmquos(cmod), None)).is_none());
    let scalar_p = if (!al_truthy(&(par_p))) {
        if (!al_truthy(&(try_p))) {
            if (!al_truthy(&(clo_p))) {
                if (!al_truthy(&(arena_p))) {
                    if al_truthy(&(no_consts)) {
                        if ((ubits & 16383) == 0) {
                            (if ((ubits & 16384) == 0) { xa_air_rt_cli_min_u_refs_ok_p(u_both) } else { None })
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
    let a3e = xa_air_rt_append_cli_zero_alts(u_both, cmod, cli_main_p, all_zero_eff, has_repl_p, scalar_p, cli_args_p, ubits, a3d);
    let no_sym_p = if (!al_truthy(&(par_p))) {
        if (!al_truthy(&(try_p))) {
            if al_truthy(&((if al_truthy(&(cli_main_p)) { cli_main_p } else { all_zero_eff }))) {
                (
                    (!cmod.is_none()) &&
                    (xa_cmod_xcmsymord(cmod).is_none() && (!al_truthy(&(xa_air_rt_refs_use_sym_p(u_both)))))
                )
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let st_sym_p = (
        (!al_truthy(&(no_sym_p))) &&
        ((!al_truthy(&(par_p))) && (!al_truthy(&(xa_air_rt_refs_use_hot_sym_p(u_both)))))
    );
    let a3f = (if al_truthy(&(no_sym_p)) { cons(
        cons("rt_intern_buf", "rt_intern_t_only"),
        cons(cons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"), a3e)
    ) } else { (if al_truthy(&(st_sym_p)) { cons(
        cons("rt_intern_buf", "rt_st_intern_buf_ptr"),
        cons(
            cons("rt_intern_buf_ptr", "rt_st_intern_buf_ptr"),
            cons(cons("rt_b_string_to_symbol", "rt_st_string_to_symbol"), a3e)
        )
    ) } else { a3e }) });
    let a3g = (if (al_truthy(&(par_p)) || (!al_truthy(&(no_qs)))) { a3f } else { (if (al_truthy(&(no_consts)) && al_truthy(&(scalar_p))) { cons(cons("rt_freeze_const_globals", "rt_freeze_noop"), a3f) } else { cons(cons("rt_freeze_const_globals", "rt_freeze_soft_init"), a3f) }) });
    let bits = if ((!al_truthy(&(cli_main_p))) && (!al_truthy(&(all_zero_p)))) {
        xa_air_rt_diet_scan_bits(extra_roots, ubits)
    } else {
        ubits
    };
    if (!((bits & 16384) == 0)) {
        a3g
    } else {
        let eb_p = al_or(xa_air_rt_refs_use_eb_p(u_both), || xa_air_rt_refs_use_eb_p(extra_roots));
        let a3h = if al_truthy(&(eb_p)) {
            a3g
        } else {
            cons(
                cons("rt_ext_bytes_prescan_no_host", "rt_pal_futex_table_destroy"),
                cons(cons("rt_ext_bytes_prescan_no_host_chk", "rt_lib_stop_threads_nopar"), a3g)
            )
        };
        let a3i = if ((!al_truthy(&(par_p))) && (!al_truthy(&(eb_p))) && ((bits & 258) == 0)) {
            cons(cons("rt_w1d_fmt_cold", "rt_w1d_fmt_obj_str"), a3h)
        } else {
            a3h
        };
        let a4 = (if ((bits & 1) == 0) { xa_append_fast(xa_air_rt_no_flt_elf_alts(), a3i) } else { (if (((ubits & 1) == 0) && al_truthy(&(xa_air_m4b_exports_no_arg_flt_p(cmod)))) { cons(
            cons("rt_f64_parse_str", "rt_f64_parse_str_diet"),
            xa_append_fast(xa_air_rt_no_flt_except_parse_alts(), a3i)
        ) } else { (if ((ubits & 1) == 0) { cons(
            cons("rt_f64_parse_str", "rt_f64_parse_str_diet"),
            cons(cons("rt_ryu_format", "rt_w1n_ryu_diet"), a3i)
        ) } else { a3i }) }) });
        let a5 = (if ((bits & 2) == 0) { xa_append_fast(xa_air_rt_no_fut_elf_alts(), a4) } else { a4 });
        let a5b = if ((bits & 508) == 0) {
            cons(
                cons("rt_w1d_eq_rec_pack", "rt_lib_stop_threads_nopar"),
                cons(
                    cons("rt_w1d_hash_d_pack", "rt_lib_stop_threads_nopar"),
                    cons(cons("rt_w1d_key_cmp_pack", "rt_lib_stop_threads_nopar"), a5)
                )
            )
        } else {
            a5
        };
        let a5d = xa_air_rt_append_dc_alts(par_p, cmod, u_both, None, None, None, a5b);
        let a6 = xa_air_rt_append_sub_elf_alts(bits, a5d);
        if ((!al_truthy(&(arena_p))) &&
            (!al_truthy(&(par_p))) &&
            (!al_truthy(&(try_p))) &&
            al_truthy(&(scalar_p)) &&
            (al_truthy(&(cli_main_p)) || al_truthy(&(all_zero_eff)))) {
            xa_append_fast(xa_air_rt_cli_min_elf_alts(), a6)
        } else {
            a6
        }
    }
}

/// Append closed-world subtype and pool-kind aliases onto `acc` for relocatable `.o`/`.obj` builds (routes dead
/// branches directly to `rt_err_type` rather than static-only `rt_lib_*` stubs).
// local
fn xa_air_rt_append_sub_obj_alts(bits: Val, acc: Val) -> Val {
    let a0 = if ((bits & 4) == 0) {
        cons(
            cons("rt_b_f64_vec_set", "rt_err_type"),
            cons(cons("rt_b_f64_vec_ref", "rt_err_type"), cons(cons("rt_b_f64_vec_len", "rt_err_type"), acc))
        )
    } else {
        acc
    };
    let a1 = if ((bits & 8) == 0) {
        cons(
            cons("rt_b_f32_vec_set", "rt_err_type"),
            cons(cons("rt_b_f32_vec_ref", "rt_err_type"), cons(cons("rt_b_f32_vec_len", "rt_err_type"), a0))
        )
    } else {
        a0
    };
    let a2 = if ((bits & 16) == 0) {
        cons(
            cons("rt_b_i64_vec_set", "rt_err_type"),
            cons(cons("rt_b_i64_vec_ref", "rt_err_type"), cons(cons("rt_b_i64_vec_len", "rt_err_type"), a1))
        )
    } else {
        a1
    };
    let a3 = if ((bits & 32) == 0) {
        cons(
            cons("rt_b_i32_vec_set", "rt_err_type"),
            cons(cons("rt_b_i32_vec_ref", "rt_err_type"), cons(cons("rt_b_i32_vec_len", "rt_err_type"), a2))
        )
    } else {
        a2
    };
    let a4 = if ((bits & 64) == 0) {
        cons(
            cons("rt_b_u8_vec_set", "rt_err_type"),
            cons(cons("rt_b_u8_vec_ref", "rt_err_type"), cons(cons("rt_b_u8_vec_len", "rt_err_type"), a3))
        )
    } else {
        a3
    };
    let a5 = if ((bits & 128) == 0) {
        cons(
            cons("rt_b_slice_ref", "rt_err_type"),
            cons(
                cons("rt_b_slice_to_string", "rt_err_type"),
                cons(cons("rt_b_slice_to_symbol", "rt_err_type"), a4)
            )
        )
    } else {
        a4
    };
    let a6 = if ((bits & 256) == 0) {
        cons(cons("rt_w1d_raws_at", "rt_err_type"), cons(cons("rt_w1d_eq_cross_struct", "rt_err_type"), a5))
    } else {
        a5
    };
    let a7 = if ((bits & 512) == 0) {
        cons(
            cons("rt_b_pvec_get", "rt_err_type"),
            cons(cons("rt_b_pvec_set", "rt_err_type"), cons(cons("rt_b_pvec_len", "rt_err_type"), a6))
        )
    } else {
        a6
    };
    let a8 = if ((bits & 1024) == 0) {
        cons(
            cons("rt_w1d_map_put_unchecked", "rt_err_type"),
            cons(cons("rt_w1d_hnode_eq", "rt_err_type"), cons(cons("rt_w1d_hash_hnode", "rt_err_type"), a7))
        )
    } else {
        a7
    };
    let a9 = if ((bits & 2048) == 0) {
        cons(cons("rt_w2p_pfold_chunk_entry", "rt_err_type"), a8)
    } else {
        a8
    };
    if ((bits & 4096) == 0) {
        cons(cons("rt_w2p_pmap_chunk_entry", "rt_err_type"), a9)
    } else {
        a9
    }
}

/// True when any symbol in `refs` enters an arena (`rt_arena_enter`).
// local
fn xa_air_rt_refs_use_arena_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if (head(refs) == "rt_arena_enter") {
        true
    } else {
        xa_air_rt_refs_use_arena_p(tail(refs))
    }
}

/// Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects with module & BTBL context.
pub fn xa_air_rt_compact_obj_alts_ext_btbl(u_refs: Val, extra_roots: Val, lib_p: Val, has_ffi: Val, all_val_p: Val, ffi_flt_p: Val, cmod: Val, btbl_p: Val) -> Val {
    let par_p = al_or(xa_air_rt_refs_use_par_p(u_refs), || xa_air_rt_refs_use_par_p(extra_roots));
    let try_p = if al_truthy(&(par_p)) {
        par_p
    } else {
        al_or(xa_air_rt_refs_use_try_p(u_refs), || xa_air_rt_refs_use_try_p(extra_roots))
    };
    let clo_p = if al_truthy(&(par_p)) {
        par_p
    } else {
        if al_truthy(&(try_p)) {
            try_p
        } else {
            al_or(xa_air_rt_refs_use_clo_p(u_refs), || xa_air_rt_refs_use_clo_p(extra_roots))
        }
    };
    let arena_p = if al_truthy(&(par_p)) {
        par_p
    } else {
        al_or(xa_air_rt_refs_use_arena_p(u_refs), || xa_air_rt_refs_use_arena_p(extra_roots))
    };
    let a0 = cons(
        cons("rt_w1n_fmt_u64_long", "rt_w1n_fmt_u64_long_diet"),
        xa_append_fast(
            xa_air_rt_standalone_jit_alts(),
            xa_append_fast(
                xa_air_rt_nonjit_sb_alts(),
                vec![
                    cons("rt_ffi_sb_cap_val", "rt_err_type"),
                    cons("rt_ffi_sb_cap_i64", "rt_err_type"),
                    cons("rt_w1s_helper_spawn", "rt_lib_stop_threads_nopar"),
                    cons("rt_w1s_helper_reap", "rt_aot_jit_unwind"),
                    cons("rt_w1s_prefault_nursery", "rt_freeze_noop"),
                    cons("rt_w1s_prefault_init", "rt_aot_jit_unwind"),
                    cons("rt_w1s_nursery_grow_pf", "rt_aot_jit_unwind"),
                    cons("rt_w1s_exit_detach", "rt_freeze_noop")
                ]
            )
        )
    );
    let a1a = if al_truthy(&(par_p)) {
        a0
    } else {
        xa_append_fast(
            vec![
                cons("rt_w2p_poa_drop", "rt_lib_stop_threads_nopar"),
                cons("rt_w2p_sbin_drop", "rt_w1s_los_drop"),
                cons("rt_w2p_sbin_release_all_tc", "rt_w1s_los_release_all_tc"),
                cons("rt_w1s_gc_scan_major_loop_sbin", "rt_w1s_gc_scan_major_loop_sbin_diet"),
                cons("rt_w2p_sym_young_clear", "rt_lib_stop_threads_nopar")
            ],
            xa_append_fast(xa_air_rt_compact_nopar_alts(), a0)
        )
    };
    let daemon_obj_p = if (!al_truthy(&(lib_p))) {
        if (!cmod.is_none()) {
            if al_truthy(&(xa_air_rt_in_list_p("xa-daemon-prefix", xa_cmod_xcmfunord(cmod)))) {
                xa_air_rt_in_list_p("xa-daemon-compile", xa_cmod_xcmfunord(cmod))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let a1b0 = if al_truthy(&(daemon_obj_p)) {
        a1a
    } else {
        cons(cons("rt_w1s_compile_run_p", "rt_lib_stop_threads_nopar"), a1a)
    };
    let a1b = if (al_truthy(&(xa_air_rt_in_list_p("rt_ffi_alloc_buf", u_refs))) ||
            al_truthy(&(xa_air_rt_in_list_p("rt_clo_ffi_alloc_buf", u_refs))) ||
            al_truthy(&(xa_air_rt_in_list_p("rt_ffi_alloc_buf", extra_roots)))) {
        a1b0
    } else {
        cons(
            cons("rt_ffi_slab_shutdown", "rt_lib_stop_threads_nopar"),
            cons(cons("rt_ffi_slab_free", "rt_ffi_slab_free_none"), a1b0)
        )
    };
    let a1c = if (!al_truthy(&(lib_p))) {
        a1b
    } else {
        xa_append_fast(
            vec![
                cons("rt_w1s_env_flag1", "rt_lib_stop_threads_nopar"),
                cons("rt_w1s_env_old_va_cap", "rt_lib_stop_threads_nopar"),
                cons("rt_w1s_env_max_heap", "rt_ret_neg1"),
                cons("rt_w1s_promote_init_prefix", "rt_lib_stop_threads_nopar")
            ],
            a1b
        )
    };
    let a1 = if (al_truthy(&(lib_p)) && (!al_truthy(&(btbl_p)))) {
        cons(cons("rt_print_backtrace", "rt_lib_stop_threads_nopar"), a1c)
    } else {
        a1c
    };
    let i64_err_p = al_or(
        xa_air_rt_in_list_p("rt_err_i64_val", u_refs),
        || xa_air_rt_in_list_p("rt_err_i64_val", extra_roots)
    );
    let a2 = (if al_truthy(&(clo_p)) { a1 } else { cons(cons("rt_err_arity_clo", "rt_err_arity"), a1) });
    let a2a = (if al_truthy(&(i64_err_p)) { a2 } else { cons(cons("rt_err_i64_msg", "rt_err_type"), a2) });
    let a2b = if al_truthy(&(arena_p)) {
        a2a
    } else {
        xa_append_fast(
            vec![
                cons("rt_arena_unwind_to", "rt_aot_jit_unwind"),
                cons("rt_arena_unwind_to_depth", "rt_aot_jit_unwind"),
                cons("rt_w1s_sync_arenas", "rt_aot_jit_unwind"),
                cons("rt_w1s_arena_grow", "rt_lib_stop_threads_nopar")
            ],
            a2a
        )
    };
    let a2c = if (al_truthy(&(lib_p)) || al_truthy(&(has_ffi)) || al_truthy(&(par_p)) || al_truthy(&(try_p))) {
        a2b
    } else {
        cons(cons("rt_fatal_str", "rt_fatal_str_plain"), a2b)
    };
    let bits0 = xa_air_rt_diet_scan_bits(extra_roots, xa_air_rt_diet_scan_bits(u_refs, 0));
    let bits = (if al_truthy(&(ffi_flt_p)) { (bits0 | 1) } else { bits0 });
    let no_consts = (
        (!cmod.is_none()) &&
        (
            xa_cmod_xcmsymord(cmod).is_none() &&
            (xa_cmod_xcmbigord(cmod).is_none() && xa_cmod_xcmquos(cmod).is_none())
        )
    );
    let no_sym_p = (
        (!al_truthy(&(par_p))) &&
        (
            (!al_truthy(&(try_p))) &&
            (
                (!al_truthy(&(all_val_p))) &&
                (
                    (!cmod.is_none()) &&
                    (
                        xa_cmod_xcmsymord(cmod).is_none() &&
                        (
                            (!al_truthy(&(xa_air_rt_refs_use_sym_p(u_refs)))) &&
                            (!al_truthy(&(xa_air_rt_refs_use_sym_p(extra_roots))))
                        )
                    )
                )
            )
        )
    );
    let st_sym_p = (
        (!al_truthy(&(no_sym_p))) &&
        (
            (!al_truthy(&(par_p))) &&
            (
                ((bits & 16384) == 0) &&
                (
                    (!(al_truthy(&(lib_p)) && (al_truthy(&(try_p)) || al_truthy(&(all_val_p))))) &&
                    (
                        (!al_truthy(&(xa_air_rt_refs_use_hot_sym_p(u_refs)))) &&
                        (!al_truthy(&(xa_air_rt_refs_use_hot_sym_p(extra_roots))))
                    )
                )
            )
        )
    );
    let a2d = (if al_truthy(&(no_sym_p)) { cons(
        cons("rt_intern_buf", "rt_intern_t_only"),
        cons(cons("rt_w1s_gc_sweep_syms_2gen", "rt_freeze_noop"), a2c)
    ) } else { (if al_truthy(&(st_sym_p)) { cons(
        cons("rt_intern_buf", "rt_st_intern_buf_ptr"),
        cons(
            cons("rt_intern_buf_ptr", "rt_st_intern_buf_ptr"),
            cons(cons("rt_b_string_to_symbol", "rt_st_string_to_symbol"), a2c)
        )
    ) } else { a2c }) });
    let no_alloc_p = if al_truthy(&(no_consts)) {
        if (!al_truthy(&(par_p))) {
            if (!al_truthy(&(try_p))) {
                if (!al_truthy(&(clo_p))) {
                    if (!al_truthy(&(arena_p))) {
                        if (!al_truthy(&(all_val_p))) {
                            if (!al_truthy(&(ffi_flt_p))) {
                                (if ((bits0 & 16383) == 0) { xa_air_rt_cli_min_u_refs_ok_p(u_refs) } else { None })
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
    let no_frz_p = if (!al_truthy(&(par_p))) {
        if al_truthy(&(no_consts)) {
            if (!al_truthy(&(lib_p))) {
                true
            } else {
                (if al_truthy(&(no_sym_p)) { xa_cmod_xcmtops(cmod).is_none() } else { None })
            }
        } else {
            None
        }
    } else {
        None
    };
    let a2e = (if (!al_truthy(&(no_frz_p))) { a2d } else { (if al_truthy(&(no_alloc_p)) { cons(
        cons("rt_freeze_const_globals", "rt_freeze_noop"),
        cons(cons("rt_lib_exit_maybe_trim", "rt_freeze_noop"), a2d)
    ) } else { (if al_truthy(&(lib_p)) { cons(cons("rt_freeze_const_globals", "rt_freeze_noop"), a2d) } else { cons(cons("rt_freeze_const_globals", "rt_freeze_soft_init"), a2d) }) }) });
    let eb_p = al_or(xa_air_rt_refs_use_eb_p(u_refs), || xa_air_rt_refs_use_eb_p(extra_roots));
    let a2f = if (al_truthy(&(lib_p)) && (!al_truthy(&(eb_p)))) {
        cons(cons("rt_lib_eb_revoke_slot", "rt_lib_stop_threads_nopar"), a2e)
    } else {
        a2e
    };
    if (!((bits & 16384) == 0)) {
        a2f
    } else {
        let a3 = (if ((bits & 2) == 0) { xa_append_fast(xa_air_rt_no_fut_elf_alts(), a2f) } else { a2f });
        if al_truthy(&(all_val_p)) {
            a3
        } else {
            let a3b = if al_truthy(&(eb_p)) {
                a3
            } else {
                cons(
                    cons("rt_ext_bytes_prescan_no_host", "rt_aot_jit_unwind"),
                    cons(cons("rt_ext_bytes_prescan_no_host_chk", "rt_lib_stop_threads_nopar"), a3)
                )
            };
            let a3c = if ((!al_truthy(&(par_p))) && (!al_truthy(&(eb_p))) && ((bits & 258) == 0)) {
                cons(cons("rt_w1d_fmt_cold", "rt_w1d_fmt_obj_str"), a3b)
            } else {
                a3b
            };
            let a4 = (if ((bits & 1) == 0) { xa_append_fast(xa_air_rt_no_flt_elf_alts(), a3c) } else { a3c });
            let no_big_p = (
                (!al_truthy(&(par_p))) &&
                (
                    ((bits & 16656) == 0) &&
                    (
                        (!cmod.is_none()) &&
                        (
                            xa_cmod_xcmbigord(cmod).is_none() &&
                            (
                                (!al_truthy(&(xa_air_rt_refs_use_big_p(u_refs)))) &&
                                (!al_truthy(&(xa_air_rt_refs_use_big_p(extra_roots))))
                            )
                        )
                    )
                )
            );
            let a4a = (if al_truthy(&(no_big_p)) { cons(cons("rt_w1n_fmt_big", "rt_err_type"), a4) } else { a4 });
            let a4a3 = xa_air_rt_append_dc_alts(par_p, cmod, u_refs, extra_roots, true, lib_p, a4a);
            let a4b = if ((bits & 508) == 0) {
                cons(
                    cons("rt_w1d_eq_rec_pack", "rt_lib_stop_threads_nopar"),
                    cons(
                        cons("rt_w1d_hash_d_pack", "rt_lib_stop_threads_nopar"),
                        cons(cons("rt_w1d_key_cmp_pack", "rt_lib_stop_threads_nopar"), a4a3)
                    )
                )
            } else {
                a4a3
            };
            xa_air_rt_append_sub_obj_alts(bits, a4b)
        }
    }
}

/// Build closed-world compact aliases for relocatable `.o`/Mach-O/Win64 `.obj` objects (keeping backtraces live).
pub fn xa_air_rt_compact_obj_alts_ext(u_refs: Val, extra_roots: Val, lib_p: Val, has_ffi: Val, all_val_p: Val, ffi_flt_p: Val, cmod: Val) -> Val {
    xa_air_rt_compact_obj_alts_ext_btbl(u_refs, extra_roots, lib_p, has_ffi, all_val_p, ffi_flt_p, cmod, true)
}

/// True when a runtime symbol name can invoke a closure indirectly through `rt_call_clo` / `rt_call_clo_vec`.
// local
fn xa_air_rt_ref_uses_clo_p(nm: Val) -> Val {
    if stringp(nm) {
        if (nm == "rt_call_clo") {
            true
        } else {
            if (nm == "rt_call_clo_vec") {
                true
            } else {
                if (nm == "rt_b_apply") {
                    true
                } else {
                    if (nm == "rt_b_funcall") {
                        true
                    } else {
                        if (nm == "rt_b_xa_try") {
                            true
                        } else {
                            if (nm == "rt_b_map_fold") {
                                true
                            } else {
                                (if (nm == "rt_b_pvec_fold") { true } else { xa_air_rt_ref_uses_par_p(nm) })
                            }
                        }
                    }
                }
            }
        }
    } else {
        None
    }
}

/// True when any symbol in `refs` can invoke a closure indirectly.
// local
fn xa_air_rt_refs_use_clo_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_ref_uses_clo_p(head(refs)))) {
        true
    } else {
        xa_air_rt_refs_use_clo_p(tail(refs))
    }
}

/// True when a runtime symbol name can initialize or spawn actors, nodes, futures, work-steal pool workers, or ACR threads.
// local
fn xa_air_rt_ref_uses_par_p(nm: Val) -> Val {
    if stringp(nm) {
        al_or(
            string_eq_at(nm, 0, "rt_b_spawn"),
            || al_or(
                string_eq_at(nm, 0, "rt_b_send"),
                || al_or(
                    string_eq_at(nm, 0, "rt_b_recv"),
                    || al_or(
                        string_eq_at(nm, 0, "rt_b_self"),
                        || al_or(
                            string_eq_at(nm, 0, "rt_b_monitor"),
                            || al_or(
                                string_eq_at(nm, 0, "rt_b_node_"),
                                || al_or(
                                    string_eq_at(nm, 0, "rt_b_par_"),
                                    || al_or(
                                        string_eq_at(nm, 0, "rt_b_pmap"),
                                        || al_or(
                                            string_eq_at(nm, 0, "rt_b_pfold"),
                                            || al_or(
                                                string_eq_at(nm, 0, "rt_b_future"),
                                                || al_or(
                                                    string_eq_at(nm, 0, "rt_b_force"),
                                                    || al_or(
                                                        string_eq_at(nm, 0, "rt_b_make_pid"),
                                                        || al_or(
                                                            string_eq_at(nm, 0, "rt_acr_"),
                                                            || al_or(
                                                                string_eq_at(nm, 0, "rt_pal_thread_"),
                                                                || ((nm == "rt_w2p_enter_multicore") || (nm == "rt_w2p_pool_init"))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    }
}

/// True when any symbol in `refs` can spawn runtime concurrency threads (actors, nodes, futures, or pool).
pub fn xa_air_rt_refs_use_par_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_ref_uses_par_p(head(refs)))) {
        true
    } else {
        xa_air_rt_refs_use_par_p(tail(refs))
    }
}

/// True when any `(orig . alt)` edge in `alts` targets routine `tgt`.
pub fn xa_air_rt_alts_has_target_p(alts: Val, tgt: Val) -> Val {
    if alts.is_none() {
        None
    } else if (tail(head(alts)) == tgt) {
        true
    } else {
        xa_air_rt_alts_has_target_p(tail(alts), tgt)
    }
}

/// Apply raw alias edges onto `(recs . aliases)` without adding implicit non-JIT defaults.
// local
fn xa_air_rt_apply_alias_edges(alts: Val, recs: Val, aliases: Val) -> Val {
    if alts.is_none() {
        cons(recs, aliases)
    } else {
        let edge = head(alts);
        xa_air_rt_apply_alias_edges(tail(alts), (if recs.is_none() { None } else { map_del(recs, head(edge)) }), xa_sb_put(head(edge), tail(edge), aliases))
    }
}

/// Override old entry names for the runtime dependency walk. When `alts` is non-nil (any non-JIT standalone or
/// compact object build), also installs the unconditional non-JIT sandbox-mode-2 aliases and (when no-par is active)
/// `rt_w1s_fut_weak_sweep -> rt_lib_actor_detach_nopar` so wave preparation and selection stay identical.
pub fn xa_air_rt_standalone_jit_aliases(alts: Val, recs: Val, aliases: Val) -> Val {
    if alts.is_none() {
        cons(recs, aliases)
    } else {
        let base = xa_air_rt_nonjit_sb_alts();
        let base1 = if al_truthy(&(xa_air_rt_alts_has_target_p(alts, "rt_sb_unlock_locks_nopar"))) {
            cons(cons("rt_w1s_fut_weak_sweep", "rt_lib_actor_detach_nopar"), base)
        } else {
            base
        };
        let p0 = xa_air_rt_apply_alias_edges(base1, recs, aliases);
        xa_air_rt_apply_alias_edges(alts, head(p0), tail(p0))
    }
}

/// Select reachable raw routines. A non-nil link mode also trims portable data; `compact` selects no-JIT
/// alternatives, and `compact-lib` (or `(compact-lib . alts)`) additionally drops unused error/arena/concurrency roots
/// for `--lib` objects. Always preserve complete signatures and the original ABI labels.
pub fn xa_air_rt_shaken_raw_from_refs_opts(target: Val, u_refs: Val, extra_roots: Val, link_mode: Val, index: Val) -> Val {
    let forms = xa_air_rt_full_merged_forms_for_lazy(target);
    let maps = xa_air_rt_raw_build_maps_and_lbls(
        forms,
        HashMap::new(),
        HashMap::new(),
        xa_air_rt_default_sigs(),
        None,
        HashMap::new()
    );
    let body_m = nth(0, maps);
    let alias_m0 = nth(1, maps);
    let sigs = nth(2, maps);
    let err_roots = nth(3, maps);
    let lbl_map = xa_air_rt_add_tramp_lbls(nth(4, maps));
    let cl_p = (
        al_eq(link_mode, sym("compact-lib")) ||
        (pairp(link_mode) && al_eq(head(link_mode), sym("compact-lib")))
    );
    let cmp_p = if al_truthy(&(cl_p)) {
        cl_p
    } else {
        (
            al_eq(link_mode, sym("compact")) ||
            (pairp(link_mode) && al_eq(head(link_mode), sym("compact")))
        )
    };
    let cl_clo_p = if al_truthy(&(cl_p)) {
        al_or(xa_air_rt_refs_use_clo_p(u_refs), || xa_air_rt_refs_use_clo_p(extra_roots))
    } else {
        None
    };
    let core_roots = (if al_truthy(&(cl_p)) { if al_truthy(&(cl_clo_p)) {
        cons("rt_err_arity_clo", xa_air_rt_compact_lib_core_roots())
    } else {
        xa_air_rt_compact_lib_core_roots()
    } } else { (if al_truthy(&(cmp_p)) { xa_air_rt_compact_core_roots() } else { xa_air_rt_shake_core_roots() }) });
    let wl0 = if al_truthy(&(cmp_p)) {
        xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs))
    } else {
        xa_rev_prepend(err_roots, xa_rev_prepend(core_roots, xa_rev_prepend(extra_roots, u_refs)))
    };
    let alts = (if (pairp(link_mode) &&
        (al_eq(head(link_mode), sym("compact")) || al_eq(head(link_mode), sym("compact-lib")))) { tail(link_mode) } else { (if al_truthy(&(cl_p)) { {
        let a0 = if (al_truthy(&(xa_air_rt_refs_use_par_p(u_refs))) ||
                al_truthy(&(xa_air_rt_refs_use_par_p(extra_roots)))) {
            xa_air_rt_standalone_jit_alts()
        } else {
            xa_append_fast(xa_air_rt_standalone_jit_alts(), xa_air_rt_compact_nopar_alts())
        };
        if al_truthy(&(cl_clo_p)) {
            a0
        } else {
            cons(cons("rt_err_arity_clo", "rt_err_arity"), a0)
        }
    } } else { (if al_eq(link_mode, sym("compact")) { if (al_truthy(&(xa_air_rt_refs_use_par_p(u_refs))) ||
            al_truthy(&(xa_air_rt_refs_use_par_p(extra_roots)))) {
        xa_air_rt_standalone_jit_alts()
    } else {
        xa_append_fast(xa_air_rt_standalone_jit_alts(), xa_air_rt_compact_nopar_alts())
    } } else { None }) }) });
    let alias_m = if alts.is_none() {
        alias_m0
    } else {
        tail(xa_air_rt_standalone_jit_aliases(alts, None, alias_m0))
    };
    let bclo_tbl = xa_air_rt_bclo_table();
    let vis_pr = if al_truthy(&(link_mode)) {
        xa_air_rt_raw_worklist_indexed_exp(wl0, HashMap::new(), alias_m, body_m, target, bclo_tbl, index)
    } else {
        cons(
            xa_air_rt_raw_worklist(wl0, HashMap::new(), alias_m, body_m, target, bclo_tbl),
            cons(None, None)
        )
    };
    let visited = head(vis_pr);
    let exp_m = head(tail(vis_pr));
    let exp_cache = tail(tail(vis_pr));
    let kept_forms0 = xa_air_rt_raw_filter_forms_cached(forms, visited, exp_m, exp_cache, None);
    let kept_forms = if al_truthy(&(xa_air_rt_static_target_p(target))) {
        xa_air_rt_drop_pal_data(
            kept_forms0,
            xa_air_rt_pal_data_label_set(xa_air_rt_pal_data(), HashMap::new()),
            (!((xa_sb_get("rt_ffi_trap_msg", visited)).is_none())),
            None
        )
    } else {
        kept_forms0
    };
    let dr = xa_air_rt_split_mod_items(kept_forms, None, None);
    vec![
        if al_truthy(&(link_mode)) {
            xa_air_rt_raw_live_data(head(dr), visited, None)
        } else {
            head(dr)
        },
        tail(dr),
        sigs,
        lbl_map,
        visited
    ]
}

/// Pre-shakes raw merged runtime routines before lowering with an explicit `link-mode`, returning (rt-mod . full-lbl-map).
pub fn xa_air_rt_shaken_mod_from_refs_mode(target: Val, u_refs: Val, extra_roots: Val, fix_eff_p: Val, link_mode: Val) -> Val {
    let raw = xa_air_rt_shaken_raw_from_refs_opts(target, u_refs, extra_roots, link_mode, None);
    let fns0 = xa_air_rt_lower_routines(nth(1, raw), target, nth(2, raw));
    let fns = (if al_truthy(&(fix_eff_p)) { xa_air_l_fix_effects_opts(fns0, true) } else { fns0 });
    cons(xa_air_mk_mod("xa_rt_full", nth(0, raw), fns, vec!["privileged"]), nth(3, raw))
}

/// Split the target's complete runtime without lowering it, including its platform-specific stubs.
pub fn xa_air_rt_full_raw_and_lbl_map_for(target: Val) -> Val {
    let forms = xa_air_rt_full_merged_forms_for(target);
    let sigs = xa_air_rt_scan_mod_sigs(forms, xa_air_rt_default_sigs());
    let dr = xa_air_rt_split_mod_items(forms, None, None);
    vec![
        head(dr),
        tail(dr),
        sigs,
        xa_air_rt_add_tramp_lbls(xa_air_rt_hdr_lbl_loop(forms, HashMap::new()))
    ]
}

/// Select the x86-64 SysV raw runtime for the template generator and stock x86-64 linker.
pub fn xa_air_rt_full_raw_and_lbl_map() -> Val {
    xa_air_rt_full_raw_and_lbl_map_for("x86-64")
}

/// Analyze feature preconditions over the entire x86-64 runtime, never an individually compiled routine.
pub fn xa_air_rt_fpre_table() -> Val {
    xa_be_x64_fpx_preconds(head(xa_air_rt_full_mod_and_lbl_map("x86-64")))
}

/// Builds a name -> t membership map over raw (routine ...) forms (stands in for lowered-function lookups).
pub fn xa_air_rt_rform_names_map(rforms: Val, m: Val) -> Val {
    if rforms.is_none() {
        m
    } else {
        let nm = xa_air_rt_routine_name(head(rforms));
        xa_air_rt_rform_names_map(tail(rforms), (if stringp(nm) { xa_sb_put(nm, true, m) } else { m }))
    }
}

/// Returns one lowered function's distinct builtin-closure labels in first-occurrence order (per-function slice
/// of `xa-air-rt-collect-fns-bclos`, so parallel workers can scan their own functions).
pub fn xa_air_rt_fn_bclo_list(fn_: Val, tbl: Val) -> Val {
    let blks = xa_air_fn_blocks(fn_);
    reverse(tail(xa_air_rt_collect_blks_bclos(blks, 0, xa_air_v_nblks(blks), tbl, HashMap::new(), None)))
}

/// Appends the not-yet-seen labels of one ordered label list onto a (seen . acc-rev) accumulator pair.
pub fn xa_air_rt_merge_bclo_list(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(seen, acc)
    } else if al_truthy(&(xa_sb_has_p(head(xs), seen))) {
        xa_air_rt_merge_bclo_list(tail(xs), seen, acc)
    } else {
        xa_air_rt_merge_bclo_list(tail(xs), xa_sb_put(head(xs), true, seen), cons(head(xs), acc))
    }
}

/// Folds per-function builtin-closure lists (in module function order) into a global (seen . acc-rev) pair,
/// matching a sequential `xa-air-rt-collect-fns-bclos` scan of the same functions.
pub fn xa_air_rt_merge_fn_bclo_lists(lists: Val, seen: Val, acc: Val) -> Val {
    if lists.is_none() {
        cons(seen, acc)
    } else {
        let m = xa_air_rt_merge_bclo_list(head(lists), seen, acc);
        xa_air_rt_merge_fn_bclo_lists(tail(lists), head(m), tail(m))
    }
}

/// Same result as `xa-air-rt-collect-bclo-refs` for a runtime module whose functions were scanned per function
/// (`fn-lists`, module order) instead of materialized: then data, `cmod` data and `cmod` quotes are scanned.
pub fn xa_air_rt_bclo_refs_from_fn_lists(fn_lists: Val, data: Val, cmod: Val, tbl: Val) -> Val {
    let r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, HashMap::new(), None);
    let r1 = xa_air_rt_scan_sexp_bclos(data, tbl, head(r0), tail(r0));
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

/// Pre-shakes and lowers the portable runtime from a user AIR module's references with explicit link mode.
pub fn xa_air_rt_shaken_mod_and_lbl_map_mode(target: Val, user_lmod: Val, extra_roots: Val, fix_eff_p: Val, link_mode: Val) -> Val {
    let u_refs = if user_lmod.is_none() {
        None
    } else {
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(user_lmod), None)
    };
    xa_air_rt_shaken_mod_from_refs_mode(target, u_refs, extra_roots, fix_eff_p, link_mode)
}

/// Pre-shakes and lowers the portable runtime from a user AIR module's references with optional effect fixup.
pub fn xa_air_rt_shaken_mod_and_lbl_map_opts(target: Val, user_lmod: Val, extra_roots: Val, fix_eff_p: Val) -> Val {
    xa_air_rt_shaken_mod_and_lbl_map_mode(target, user_lmod, extra_roots, fix_eff_p, None)
}

/// Deduplicates runtime symbol names while preserving stable export order for the JIT symbol table.
pub fn xa_air_rt_jit_syms_dedup(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let s = head(xs);
        if (stringp(s) && (xa_sb_get(s, seen)).is_none()) {
            xa_air_rt_jit_syms_dedup(tail(xs), xa_sb_put(s, true, seen), cons(s, acc))
        } else {
            xa_air_rt_jit_syms_dedup(tail(xs), seen, acc)
        }
    }
}

/// Emits rt_tail_guard_chk, the standalone return-value check of the x86-64 tail guard: rax = return value
/// (preserved), r11 = guard code (0..21); clears gs:224 (MV marker) and clobbers only r10/r11.
// local
fn xa_air_rt_emit_tail_guard_chk_x64_onto(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_tail_guard_chk"),
        mov_gsi64(224, 0),
        cmp_ri(11, 0),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(11, 1),
        jcc("ne", ".Lrt_tg_c6"),
        test_ri(0, 7),
        jcc("e", ".Lrt_tg_ok"),
        mov_rr(7, 0),
        mov_rr(6, 0),
        jmp("rt_err_i64_val"),
        label(".Lrt_tg_c6"),
        cmp_ri(11, 6),
        jcc("ne", ".Lrt_tg_c17"),
        cmp_ri(0, 7),
        jcc("e", ".Lrt_tg_ok"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 1),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_c17"),
        cmp_ri(11, 17),
        jcc("ne", ".Lrt_tg_c7"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 0),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 6),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(10, 216),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_c7"),
        cmp_ri(11, 7),
        jcc("ne", ".Lrt_tg_tags"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(10, 104),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 120),
        jcc("e", ".Lrt_tg_ok"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_tags"),
        mov_rr(10, 0),
        and_ri(10, 7),
        cmp_ri(11, 3),
        jcc("ne", ".Lrt_tg_t4"),
        cmp_ri(10, 2),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t4"),
        cmp_ri(11, 4),
        jcc("ne", ".Lrt_tg_t5"),
        cmp_ri(10, 3),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t5"),
        cmp_ri(11, 5),
        jcc("ne", ".Lrt_tg_t9"),
        cmp_ri(10, 1),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t9"),
        cmp_ri(11, 9),
        jcc("ne", ".Lrt_tg_t18"),
        cmp_ri(10, 4),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_t18"),
        cmp_ri(11, 18),
        jcc("ne", ".Lrt_tg_sub"),
        cmp_ri(10, 6),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_sub"),
        cmp_ri(10, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(10, 0, -5),
        and_ri(10, 248),
        cmp_ri(11, 2),
        jcc("ne", ".Lrt_tg_s8"),
        cmp_ri(10, 216),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s8"),
        cmp_ri(11, 8),
        jcc("ne", ".Lrt_tg_s10"),
        cmp_ri(10, 168),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s10"),
        cmp_ri(11, 10),
        jcc("ne", ".Lrt_tg_s11"),
        cmp_ri(10, 200),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s11"),
        cmp_ri(11, 11),
        jcc("ne", ".Lrt_tg_s12"),
        cmp_ri(10, 72),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s12"),
        cmp_ri(11, 12),
        jcc("ne", ".Lrt_tg_s13"),
        cmp_ri(10, 136),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s13"),
        cmp_ri(11, 13),
        jcc("ne", ".Lrt_tg_s14"),
        cmp_ri(10, 56),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s14"),
        cmp_ri(11, 14),
        jcc("ne", ".Lrt_tg_s15"),
        cmp_ri(10, 88),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s15"),
        cmp_ri(11, 15),
        jcc("ne", ".Lrt_tg_s16"),
        cmp_ri(10, 184),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s16"),
        cmp_ri(11, 16),
        jcc("ne", ".Lrt_tg_s19"),
        cmp_ri(10, 248),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s19"),
        cmp_ri(11, 19),
        jcc("ne", ".Lrt_tg_s20"),
        cmp_ri(10, 176),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s20"),
        cmp_ri(11, 20),
        jcc("ne", ".Lrt_tg_s21"),
        cmp_ri(10, 120),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s21"),
        cmp_ri(11, 21),
        jcc("ne", ".Lrt_tg_s22"),
        cmp_ri(10, 152),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s22"),
        cmp_ri(11, 22),
        jcc("ne", ".Lrt_tg_s23"),
        cmp_ri(10, 64),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_s23"),
        cmp_ri(11, 23),
        jcc("ne", "rt_err_type"),
        cmp_ri(10, 96),
        jcc("e", ".Lrt_tg_ok"),
        jmp("rt_err_type"),
        label(".Lrt_tg_ok"),
        ret()
    )
}

/// Emits the x86-64 O(1)-stack return-guard and MV-truncation trampoline (`rt_tail_guard`, `rt_tail_guard_ret`,
/// `rt_tail_guard_chk`) onto an xa-asm accumulator.
/// Entry (via jmp after caller epilogue): rdi..r9 = args 0..5, r10 = clo, r11 = target code addr,
/// rax = guard code (0 = MV truncation only, 1..23 = primitive type guard + MV truncation).
/// Pushes at most one 0-GC-slot frame ([rbp-8] = 0, [rbp-16] = 49-bit exact-order guard state):
///   bits  2..23: mask_B  (non-fix guards inner to the most recent fix guard)
///   bit   24   : has_fix (whether code 1 / i64 guard is active)
///   bits 25..48: mask_A  (non-fix guards outer to the most recent fix guard, shifted by 25)
pub fn xa_air_rt_emit_tail_guard_x64_onto(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_tail_guard"),
        push(0),
        push(1),
        push(7),
        lea_rip(7, "rt_tail_guard_ret"),
        mov_rm(1, 4, 24),
        cmp_rr(1, 7),
        jcc("ne", ".Lrt_tg_push_new"),
        cmp_ri(0, 0),
        jcc("e", ".Lrt_tg_go"),
        cmp_ri(0, 1),
        jcc("ne", ".Lrt_tg_upd_b"),
        mov_rm(1, 4, 32),
        mov_rr(7, 1),
        and_ri(7, 16777212),
        shl_ri(7, 25),
        and_ri(1, -16777216),
        or_rr(1, 7),
        or_ri(1, 16777216),
        mov_mr(4, 32, 1),
        jmp(".Lrt_tg_go"),
        label(".Lrt_tg_upd_b"),
        mov_rr(1, 0),
        mov_ri(7, 1),
        shl_rcl(7),
        mov_rm(1, 4, 32),
        or_rr(1, 7),
        mov_mr(4, 32, 1),
        label(".Lrt_tg_go"),
        pop(7),
        pop(1),
        pop(0),
        jmp_r(11),
        label(".Lrt_tg_push_new"),
        cmp_ri(0, 0),
        jcc("e", ".Lrt_tg_push"),
        cmp_ri(0, 1),
        jcc("ne", ".Lrt_tg_init_b"),
        mov_ri(0, 16777216),
        jmp(".Lrt_tg_push"),
        label(".Lrt_tg_init_b"),
        mov_rr(1, 0),
        mov_ri(0, 1),
        shl_rcl(0),
        label(".Lrt_tg_push"),
        pop(7),
        pop(1),
        add_ri(4, 8),
        push(5),
        mov_rr(5, 4),
        push_i(0),
        push(0),
        call_r(11),
        label("rt_tail_guard_ret"),
        mov_rm(11, 5, -16),
        and_ri(11, 16777212),
        call(".Lrt_tg_chk_mask"),
        mov_rm(11, 5, -16),
        test_ri(11, 16777216),
        jcc("e", ".Lrt_tg_p3"),
        mov_ri(11, 1),
        call("rt_tail_guard_chk"),
        label(".Lrt_tg_p3"),
        mov_rm(11, 5, -16),
        shr_ri(11, 25),
        call(".Lrt_tg_chk_mask"),
        mov_gsi64(224, 0),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lrt_tg_chk_mask"),
        cmp_ri(11, 0),
        jcc("e", ".Lrt_tg_cm_done"),
        push(11),
        bsf_rr(11, 11),
        call("rt_tail_guard_chk"),
        pop(11),
        lea_rm(10, 11, -1),
        and_rr(11, 10),
        jmp(".Lrt_tg_chk_mask"),
        label(".Lrt_tg_cm_done"),
        ret(),
        xa_air_rt_emit_tail_guard_chk_x64_onto
    )
}

/// Raw-pointer FD builtins (`sys-fd-read-ptr`, `sys-fd-read-exact-ptr`, `sys-fd-write-ptr`, which need `io` + `ffi`):
/// their entry routines and builtin closures.
pub fn xa_air_rt_raw_fd_ptr_sym_p(s: Val) -> Val {
    (
        (s == "rt_b_sys_fd_read_ptr") ||
        (
            (s == "rt_b_sys_fd_read_exact_ptr") ||
            (
                (s == "rt_b_sys_fd_write_ptr") ||
                (
                    (s == "rt_clo_sys_fd_read_ptr") ||
                    ((s == "rt_clo_sys_fd_read_exact_ptr") || (s == "rt_clo_sys_fd_write_ptr"))
                )
            )
        )
    )
}

/// Predicate excluding --lib/PAL/FFI routines from the static zero-libc ELF64 JIT symbol table. JIT units, Tier-1
/// sandboxes included, are never granted `ffi`, so nothing that touches raw memory is linkable from one: `rt_ffi_*`,
/// the in-place `rt_fbip_ffi_*`, the `rt_clo_ffi_*` builtin closures and the raw-pointer `sys-fd-*-ptr` symbols.
pub fn xa_air_rt_jit_skip_key_p(s: Val) -> Val {
    if stringp(s) {
        if ((s.len() >= 7) &&
                ((&s[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_lib_")) {
            true
        } else {
            if ((s.len() >= 7) &&
                    ((&s[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_pal_")) {
                true
            } else {
                if ((s.len() >= 7) &&
                        ((&s[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_ffi_")) {
                    true
                } else {
                    if ((s.len() >= 6) &&
                            ((&s[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_zc_")) {
                        true
                    } else {
                        if ((s.len() >= 12) &&
                                ((&s[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_fbip_ffi_")) {
                            true
                        } else {
                            if ((s.len() >= 11) &&
                                    ((&s[0..11] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_clo_ffi_")) {
                                true
                            } else {
                                al_or(xa_air_rt_raw_fd_ptr_sym_p(s), || (s == "rt_init_main_tc"))
                            }
                        }
                    }
                }
            }
        }
    } else {
        None
    }
}

/// Tail-recursively filters out --lib/PAL/FFI symbols from the static JIT symbol list.
pub fn xa_air_rt_jit_filter_keys(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        xa_air_rt_jit_filter_keys(tail(xs), (if al_truthy(&(xa_air_rt_jit_skip_key_p(x))) { acc } else { cons(x, acc) }))
    }
}

/// Builds the complete exported JIT symbol list (runtime functions, trampolines, BSS globals, and rt_clo_* closures);
/// every source passes the skip filter, so no hand-assembled leaf or RW global in a raw-memory namespace is exported.
// local
fn xa_air_rt_split_sp(s: Val, i: i64, n: i64, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let sp = string_find(s, " ", i);
        let end = (if (sp < 0) { n } else { sp });
        xa_air_rt_split_sp(s, al_wrap((end + 1)), n, cons((&s[i..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    }
}

pub fn xa_air_rt_jit_syms_from(lmap: Val) -> Val {
    let bclo = xa_air_rt_bclo_table();
    let ts = "_start rt_gc_entry rt_x64_wr_slow rt_call_clo rt_call_clo_vec rt_tail_guard rt_tail_guard_chk rt_b_xa_try rt_unwind_return rt_bad_ret rt_try_catch rt_clone_thread rt_jit_invoke_tramp rt_sb_longjmp rt_sha256_blocks_shani rt_crc32c_hw rt_x64_detect_avx2_fma rt_x64_detect_avx512vl_dq rt_x64_u8_copy_avx512 rt_x64_u8_copy_fast rt_x64_sys_time_ns rt_vdso_clock_fn rt_x64_detect_sse41 rt_x64_detect_sha_ni rt_aead_hw_probe rt_aead_aes128_ecb_hw rt_aead_aes256_ecb_hw rt_aead_aes_ecb_hw rt_aead_aes128_cbcmac_hw rt_aead_aes128_ctr_hw rt_aead_chacha20_block_hw rt_aead_chacha20_xor_hw rt_aead_aes128_gcm_hw rt_aead_aes256_gcm_hw rt_aead_aes128_gcm_fast_hw rt_aead_aes256_gcm_fast_hw rt_aead_chacha20_avx2 rt_aead_chacha20_avx512 rt_aead_aes256_gcm_siv_hw rt_argon2_fill_block_avx512 rt_argon2_fill_block_avx2 rt_sha512_hw_probe rt_sha512_blocks_hw rt_sha512_blocks_avx512 rt_pqc_hw_probe rt_keccak4x_hw rt_keccak1x_hw rt_keccak1x_avx512 rt_keccak1x_absorb_avx512 rt_ntt_avx2 rt_pqmul_avx2 rt_ecc_hw_probe rt_fe25519_mul_hw rt_fe25519_sq_hw rt_p256_mont_mul_hw rt_p256_mont_sq_hw rt_fe25519_add_hw rt_fe25519_sub_hw rt_p256_add_hw rt_p256_sub_hw rt_p256_dbl_hw rt_p256_madd_hw rt_fe25519_ed_dbl_hw rt_fe25519_ed_add_hw rt_ecc_lookup_hw rt_p384_mont_mul_hw rt_p384_mont_sq_hw rt_p384_add_hw rt_p384_sub_hw rt_p384_lookup_hw rt_modexp_hw_probe rt_mont_mul_hw rt_mont_sqr_hw rt_mont_gather_hw rt_mont_rmodn_hw rt_cons_slow rt_f64_xmm0_to_int rt_bytes_notstr rt_err_i64_r0 rt_err_i64_r1 rt_err_i64_r2 rt_err_i64_r3 rt_err_i64_r4 rt_err_i64_r5 rt_err_i64_r6 rt_err_i64_r7 rt_err_i64_r8 rt_err_i64_r9 rt_err_i64_r10 rt_err_i64_r11 rt_err_i64_r12 rt_err_i64_r13 rt_err_i64_r14 rt_err_i64_r15 xa_bss_base rt_static_roots_start rt_val_t rt_val_empty_str rt_user_cli_list rt_cli_call_args rt_static_roots_end rt_str_empty rt_jit_symtab rt_opt_sbworker rt_dyn_roots_head rt_mut_roots_head rt_const_roots_head rt_arena_stack rt_rem_head rt_arena_epoch_gen rt_cli_argc rt_cli_argv rt_cli_envp rt_main_stk_limit rt_const_frozen rt_perm_lock rt_perm_ptr rt_perm_end rt_sym_lock rt_sym_buckets rt_hash_seed rt_semi_size rt_multicore_active rt_weak_swept rt_node_id rt_next_local_id rt_ffi_handle_next_gen rt_actor_lock rt_actor_buckets rt_mon_fl_lock rt_mon_freelist rt_msg_slab_lock rt_msg_slab_head rt_msg_slab_cnt rt_xf_blk_lock rt_xf_blk_head rt_xf_blk_cnt rt_dead_thr_lock rt_dead_thr_head rt_pool_lock rt_pool_inited rt_pool_nworkers rt_pool_wake_seq rt_pool_l0_lock rt_pool_l0_job rt_pool_l0_gen rt_pool_l0_done rt_pool_l0_scratch rt_pool_l0_inline_job rt_pool_l1_lock rt_pool_l1_job rt_pool_l1_done rt_pool_l1_helpers rt_pool_l1_inline_job rt_pool_fut_lock rt_pool_fut_ring rt_pool_fut_head rt_pool_fut_tail rt_peer_lock rt_peer_buckets rt_listen_fd rt_listen_port rt_tcp_conn_cnt rt_remote_pend rt_cpend_next rt_conn_pend rt_hs_next rt_hs_slots rt_ux_fd_lock rt_ux_fd_generation rt_unix_fd_tab rt_shm_generation rt_shm_tab rt_proc_lock rt_proc_generation rt_rl_stdin_poison rt_media_hw_flags rt_proc_tab rt_has_avx2_fma rt_has_f16c rt_has_sse41 rt_has_avx512vl_dq rt_has_sha_ni rt_has_sse42 rt_mmap_tab rt_uring_tab rt_slab_pool rt_bss_str_cache ";
    let tg = xa_air_rt_split_sp(ts, 0, ts.len(), None);
    let all = xa_append_fast(map_keys(lmap), xa_append_fast(tg, map_keys(bclo)));
    xa_air_rt_jit_syms_dedup(xa_air_rt_jit_filter_keys(all, None), HashMap::new(), None)
}

/// Returns the full deduplicated JIT runtime symbol table derived from the full merged label map.
pub fn xa_air_rt_jit_syms() -> Val {
    xa_air_rt_jit_syms_from(xa_air_rt_full_fn_lbl_map())
}

/// Exclude closed-entry x64 routines from the JIT address table; only guarded runtime callers may reach them.
pub fn xa_air_rt_jit_syms_x64(lmap: Val, p: Val) -> Val {
    xa_air_rt_jit_drop_fpre(xa_air_rt_jit_syms_from(lmap), p, None)
}

/// Preserve export ordering while omitting entries that depend on an incoming feature proof.
// local
fn xa_air_rt_jit_drop_fpre(names: Val, p: Val, rev: Val) -> Val {
    if names.is_none() {
        reverse(rev)
    } else {
        let nm = head(names);
        xa_air_rt_jit_drop_fpre(tail(names), p, (if al_truthy(&(xa_sb_get_val(nm, p))) { rev } else { cons(nm, rev) }))
    }
}

/// Tests whether a symbol references any JIT or sandbox runtime entry point or closure.
pub fn xa_air_rt_jit_ref_p(sym_2: Val) -> Val {
    (
        (sym_2 == "rt_b_xa_jit_call") ||
        (
            (sym_2 == "rt_b_xa_jit_sandbox") ||
            (
                (sym_2 == "rt_b_xa_jit_sandbox_stats") ||
                (
                    (sym_2 == "rt_b_xa_jit_sandbox_isolated") ||
                    (
                        (sym_2 == "rt_build_jit_symalist") ||
                        (
                            (sym_2 == "rt_clo_xa_jit_call") ||
                            (
                                (sym_2 == "rt_clo_xa_jit_sandbox") ||
                                ((sym_2 == "rt_clo_xa_jit_sandbox_stats") || (sym_2 == "rt_clo_xa_jit_sandbox_isolated"))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Reports whether any symbol in a reference list invokes JIT or sandbox runtime support.
pub fn xa_air_rt_any_jit_ref_p(refs: Val) -> Val {
    if refs.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_jit_ref_p(head(refs)))) {
        true
    } else {
        xa_air_rt_any_jit_ref_p(tail(refs))
    }
}

/// Tests whether a compiled module defines a JIT compiler entry function (xa-jit-compile*).
pub fn xa_air_rt_jit_fn_name_p(nm: Val) -> Val {
    (
        (nm == "xa-jit-compile") ||
        (
            (nm == "xa-jit-compile-sandbox") ||
            ((nm == "xa_jit_compile") || (nm == "xa_jit_compile_sandbox"))
        )
    )
}

/// Reports whether any function in a module is a JIT compiler entry point.
pub fn xa_air_rt_any_jit_fn_p(fns: Val) -> Val {
    if fns.is_none() {
        None
    } else if al_truthy(&(xa_air_rt_jit_fn_name_p(xa_air_fn_name(head(fns))))) {
        true
    } else {
        xa_air_rt_any_jit_fn_p(tail(fns))
    }
}

/// Determines whether a lowered module requires the full JIT symbol table and unshaken runtime exports.
pub fn xa_air_rt_mod_uses_jit_p(lmod: Val) -> Val {
    if lmod.is_none() {
        None
    } else {
        al_or(
            xa_air_rt_any_jit_fn_p(xa_air_mod_funcs(lmod)),
            || al_or(
                xa_air_rt_any_jit_ref_p(xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)),
                || xa_air_rt_any_jit_ref_p(xa_air_rt_collect_bclo_refs(lmod, None))
            )
        )
    }
}

/// Filters candidate JIT symbol names to those actually defined in the linked symbol map.
pub fn xa_air_rt_filter_defined_syms(syms: Val, def_map: Val, acc: Val) -> Val {
    if syms.is_none() {
        reverse(acc)
    } else {
        let s = head(syms);
        xa_air_rt_filter_defined_syms(tail(syms), def_map, (if (xa_sb_get(s, def_map)).is_none() { acc } else { cons(s, acc) }))
    }
}

/// Builds a name-presence map from a list of AIR functions for subset parity assertions.
pub fn xa_air_rt_fn_names_map(fns: Val, m: Val) -> Val {
    if fns.is_none() {
        m
    } else {
        xa_air_rt_fn_names_map(tail(fns), xa_sb_put(xa_air_fn_name(head(fns)), true, m))
    }
}

/// True when the string s is an element of the list xs.
pub fn xa_air_rt_m4b_str_in_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(xs) == s) {
        true
    } else {
        xa_air_rt_m4b_str_in_p(s, tail(xs))
    }
}

/// Finds a lowered AIR function by exact string name in a module's function list.
pub fn xa_air_rt_find_fn(fns: Val, nm: Val) -> Val {
    if fns.is_none() {
        None
    } else if (xa_air_fn_name(head(fns)) == nm) {
        head(fns)
    } else {
        xa_air_rt_find_fn(tail(fns), nm)
    }
}

/// Index each named routine once: keep its first position and last definition, and retain unnamed forms in place.
pub fn xa_air_rt_index_routine_groups(groups: Val, forms: Val, by_name: Val, order: Val) -> Val {
    if (!forms.is_none()) {
        let f = head(forms);
        let nm = xa_air_rt_routine_name(f);
        if stringp(nm) {
            let order1 = (if by_name.contains_key(nm) { order } else { cons(nm, order) });
            xa_air_rt_index_routine_groups(groups, tail(forms), map_put(by_name, nm, f), order1)
        } else {
            xa_air_rt_index_routine_groups(groups, tail(forms), by_name, cons(cons(None, f), order))
        }
    } else if groups.is_none() {
        cons(by_name, order)
    } else {
        xa_air_rt_index_routine_groups(tail(groups), head(groups), by_name, order)
    }
}

/// Resolve names in declaration order without rescanning earlier waves; boxed unnamed forms bypass lookup.
pub fn xa_air_rt_emit_routine_groups(order: Val, by_name: Val, acc: Val) -> Val {
    if order.is_none() {
        acc
    } else {
        let item = head(order);
        let form = (if stringp(item) { by_name.get(item) } else { tail(item) });
        xa_air_rt_emit_routine_groups(tail(order), by_name, cons(form, acc))
    }
}

/// Merge raw runtime waves from an empty base in one index pass and one emission pass.
pub fn xa_air_rt_merge_routine_groups_indexed(groups: Val) -> Val {
    let indexed = xa_air_rt_index_routine_groups(groups, None, HashMap::new(), None);
    xa_air_rt_emit_routine_groups(tail(indexed), head(indexed), None)
}

/// Compute raw runtime reachability, also recording references to non-routine labels for static-data liveness.
/// Tail worklist helper threading the lazy-expansion table cache across indexed raw routines.
// local
fn xa_air_rt_raw_worklist_indexed_loop(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val, index: Val, cache: Val, exp_m: Val) -> Val {
    if wl.is_none() {
        cons(visited, cons(exp_m, cache))
    } else {
        let sym_2 = head(wl);
        let rest = tail(wl);
        let canon = (if stringp(sym_2) { xa_sb_get_val(sym_2, alias_m) } else { None });
        let key = (if canon.is_none() { sym_2 } else { canon });
        if ((!stringp(key)) || al_truthy(&(xa_sb_has_p(key, visited)))) {
            xa_air_rt_raw_worklist_indexed_loop(rest, visited, alias_m, body_m, target, bclo_tbl, index, cache, exp_m)
        } else {
            let visited1 = xa_sb_put(key, true, visited);
            let deps = (if canon.is_none() { None } else { xa_air_m4b_tmpl_deps(index, canon, rest) });
            if canon.is_none() {
                let clo = if ((key.len() >= 7) &&
                        ((&key[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_clo_")) {
                    xa_sb_get_val(key, bclo_tbl)
                } else {
                    None
                };
                let next = (if clo.is_none() { xa_air_rt_tramp_deps(key, rest) } else { cons(head(clo), rest) });
                xa_air_rt_raw_worklist_indexed_loop(next, visited1, alias_m, body_m, target, bclo_tbl, index, cache, exp_m)
            } else if al_truthy(&(deps)) {
                xa_air_rt_raw_worklist_indexed_loop(tail(deps), visited1, alias_m, body_m, target, bclo_tbl, index, cache, exp_m)
            } else {
                let raw_body = xa_sb_get_val(canon, body_m);
                let b0 = (if pairp(raw_body) { head(raw_body) } else { None });
                if (pairp(b0) && al_eq(head(b0), sym("xa-lazy-rt"))) {
                    let ec = xa_air_rt_w1n_expand_lazy_tag_cached(b0, cache);
                    let ef = head(ec);
                    let r5 = tail(tail(tail(tail(tail(ef)))));
                    let eb = if (pairp(r5) && pairp(head(r5)) && al_eq(head(head(r5)), sym("attrs"))) {
                        tail(r5)
                    } else {
                        r5
                    };
                    let next = xa_air_rt_raw_scan_body(eb, target, bclo_tbl, rest);
                    xa_air_rt_raw_worklist_indexed_loop(next, visited1, alias_m, body_m, target, bclo_tbl, index, tail(ec), (if exp_m.is_none() { None } else { xa_sb_put(canon, ef, exp_m) }))
                } else {
                    let next = xa_air_rt_raw_scan_body(raw_body, target, bclo_tbl, rest);
                    xa_air_rt_raw_worklist_indexed_loop(next, visited1, alias_m, body_m, target, bclo_tbl, index, cache, exp_m)
                }
            }
        }
    }
}

/// Indexed worklist returning `(visited . (exp-m . cache))` so kept lazy routines are never expanded twice.
pub fn xa_air_rt_raw_worklist_indexed_exp(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val, index: Val) -> Val {
    xa_air_rt_raw_worklist_indexed_loop(wl, visited, alias_m, body_m, target, bclo_tbl, index, None, HashMap::new())
}

/// Indexed variant of `xa-air-rt-raw-worklist`: uses template deps when available and scans raw bodies otherwise.
pub fn xa_air_rt_raw_worklist_indexed(wl: Val, visited: Val, alias_m: Val, body_m: Val, target: Val, bclo_tbl: Val, index: Val) -> Val {
    head(xa_air_rt_raw_worklist_indexed_loop(wl, visited, alias_m, body_m, target, bclo_tbl, index, None, None))
}

/// Filter portable data by label; only data referenced by a kept routine needs eager interning in a static ELF.
pub fn xa_air_rt_raw_live_data(data: Val, visited: Val, acc: Val) -> Val {
    if data.is_none() {
        reverse(acc)
    } else {
        let item = head(data);
        xa_air_rt_raw_live_data(tail(data), visited, (if al_truthy(&(xa_sb_has_p(head(item), visited))) { cons(item, acc) } else { acc }))
    }
}

/// Parse only the portable data a static ELF interns eagerly, straight from the flattened data forms: PAL-only labels
/// (pal-m) and labels the reachability walk never recorded are dropped before parsing, keeping the merged order.
/// Keep live data forms in `visited` while skipping unconditionally dropped PAL labels (`pal-m`) and
/// gating `rt_d_ffi_*` diagnostic strings on `rt_ffi_trap_msg` reachability (matching `xa-air-rt-drop-pal-data`).
pub fn xa_air_rt_live_data_forms(forms: Val, pal_m: Val, visited: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let lbl = (if (pairp(f) && pairp(tail(f))) { head(tail(f)) } else { None });
        if (stringp(lbl) &&
            (al_truthy(&(xa_sb_has_p(lbl, pal_m))) ||
                (!(al_truthy(&(xa_sb_has_p(lbl, visited))))) ||
                (al_truthy(&(xa_air_rt_pal_ffi_str_p(lbl))) &&
                    (!(al_truthy(&(xa_sb_has_p("rt_ffi_trap_msg", visited)))))))) {
            xa_air_rt_live_data_forms(tail(forms), pal_m, visited, acc)
        } else {
            let dr = xa_air_parse_data(f);
            if al_truthy(&(xa_air_err_p(dr))) {
                panic!("{}", tail(dr));
            } else if (al_truthy(&(xa_sb_has_p(head(tail(dr)), visited))) &&
                ((!al_truthy(&(xa_air_rt_pal_ffi_str_p(head(tail(dr)))))) ||
                    al_truthy(&(xa_sb_has_p("rt_ffi_trap_msg", visited))))) {
                xa_air_rt_live_data_forms(tail(forms), pal_m, visited, cons(tail(dr), acc))
            } else {
                xa_air_rt_live_data_forms(tail(forms), pal_m, visited, acc)
            }
        }
    }
}

/// The program-independent half of `xa-air-rt-live-data-forms` (a fused wave computes it on a worker): every portable
/// data form but the PAL-only ones (pal-m), parsed, each paired with the builtin-closure labels a scan of the record
/// finds, in scan order. Returns ((label kind payload) . closures) pairs in merged order.
pub fn xa_air_rt_static_data_items(forms: Val, pal_m: Val, tbl: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        let lbl = (if (pairp(f) && pairp(tail(f))) { head(tail(f)) } else { None });
        if (stringp(lbl) && al_truthy(&(xa_sb_has_p(lbl, pal_m)))) {
            xa_air_rt_static_data_items(tail(forms), pal_m, tbl, acc)
        } else {
            let dr = xa_air_parse_data(f);
            if al_truthy(&(xa_air_err_p(dr))) {
                panic!("{}", tail(dr));
            } else {
                xa_air_rt_static_data_items(tail(forms), pal_m, tbl, cons(
                    cons(tail(dr), reverse(tail(xa_air_rt_scan_sexp_bclos(vec![tail(dr)], tbl, HashMap::new(), None)))),
                    acc
                ))
            }
        }
    }
}

/// Keep the `xa-air-rt-static-data-items` records whose label the reachability walk recorded (gating `rt_d_ffi_*`
/// strings on `rt_ffi_trap_msg` reachability), in order. Returns (records . per-record-closure-lists).
pub fn xa_air_rt_live_data_items(items: Val, visited: Val, acc: Val, bacc: Val) -> Val {
    if items.is_none() {
        cons(reverse(acc), reverse(bacc))
    } else {
        let it = head(items);
        let lbl = head(head(it));
        if (al_truthy(&(xa_sb_has_p(lbl, visited))) &&
            ((!al_truthy(&(xa_air_rt_pal_ffi_str_p(lbl)))) ||
                al_truthy(&(xa_sb_has_p("rt_ffi_trap_msg", visited))))) {
            xa_air_rt_live_data_items(tail(items), visited, cons(head(it), acc), cons(tail(it), bacc))
        } else {
            xa_air_rt_live_data_items(tail(items), visited, acc, bacc)
        }
    }
}

/// `xa-air-rt-bclo-refs-from-fn-lists` without a module, for data records whose closures were scanned per record
/// (`data-lists`, in record order): the same first-occurrence merge without walking the payloads again.
pub fn xa_air_rt_bclo_refs_from_lists(fn_lists: Val, data_lists: Val) -> Val {
    let r0 = xa_air_rt_merge_fn_bclo_lists(fn_lists, HashMap::new(), None);
    let r1 = xa_air_rt_merge_fn_bclo_lists(data_lists, head(r0), tail(r0));
    reverse(tail(r1))
}

/// Map routine names (a template-selected runtime carries names) back to their merged lazy forms; forms pass through.
pub fn xa_air_rt_named_forms(rforms: Val) -> Val {
    if (rforms.is_none() || (!stringp(head(rforms)))) {
        rforms
    } else {
        xa_air_rt_names_to_forms(rforms, xa_air_rt_index_forms_by_name(xa_air_rt_full_merged_forms_lazy(), HashMap::new()), None)
    }
}

/// Index the merged raw routine forms by routine name.
pub fn xa_air_rt_index_forms_by_name(forms: Val, m: Val) -> Val {
    if forms.is_none() {
        m
    } else {
        let nm = xa_air_rt_routine_name(head(forms));
        xa_air_rt_index_forms_by_name(tail(forms), (if stringp(nm) { xa_sb_put(nm, head(forms), m) } else { m }))
    }
}

/// Look every name up in the form index, raising on a name that is not a runtime routine.
pub fn xa_air_rt_names_to_forms(names: Val, m: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let f = xa_sb_get_val(head(names), m);
        if f.is_none() {
            panic!("{}", concat("xa-air-rt: unknown runtime routine ", head(names)));
        } else {
            xa_air_rt_names_to_forms(tail(names), m, cons(f, acc))
        }
    }
}

