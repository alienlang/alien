% [Alien pure view (erlang) | 74 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_rt_emit_abig_sbchk_onto/1, xa_rt_emit_big_alloc_onto/1, xa_rt_emit_big_norm_onto/1, xa_rt_f64_dyn_guard/4, xa_rt_f64_div_guard/1, xa_rt_emit_f64_dyn_onto/1, xa_rt_emit_f64_dyn2_onto/1, xa_rt_emit_apply_tp_onto/1, xa_rt_emit_fix_to_big_onto/1, xa_rt_emit_num_cmp_onto/1, xa_rt_emit_num_cmp_main_onto/1, xa_rt_emit_cmp_one/4, xa_rt_emit_cmp_wrappers_onto/1, xa_rt_emit_big_addsub_abs_onto/1, xa_rt_emit_big_sub_abs_onto/1, xa_rt_emit_neg_add_sub_onto/1, xa_rt_emit_add2_sub2_onto/1, xa_rt_emit_mul_fuel_onto/1, xa_rt_emit_mul2_onto/1, xa_rt_emit_mul2_loop_onto/1, xa_rt_emit_divmod_fast_onto/1, xa_rt_emit_divmod_big_part1_onto/1, xa_rt_emit_dmb_fuel_onto/1, xa_rt_emit_divmod_big_bitwise_onto/1, xa_rt_emit_divmod_big_cmpsub_onto/1, xa_rt_emit_divmod_big_adjust_onto/1, xa_rt_emit_variadic_arith_onto/1, xa_rt_emit_num_to_str_onto/1, xa_rt_emit_n2sb_sb_chk_onto/1, xa_rt_emit_n2sb_stk_onto/1, xa_rt_emit_n2sb_mmap_rec_onto/1, xa_rt_emit_n2sb_d1_fuel_onto/1, xa_rt_emit_n2sb_mmap_clr_onto/1, xa_rt_emit_num_to_str_big_onto/1, xa_rt_emit_num_to_str_big_loop_onto/1, xa_rt_emit_s2n_sb_chk_onto/1, xa_rt_emit_s2n_mmap_rec_onto/1, xa_rt_emit_s2n_mmap_clr_onto/1, xa_rt_emit_str_to_num_onto/1, xa_rt_emit_str_to_num_body_onto/1, xa_rt_emit_s2n_stk_onto/1, xa_rt_emit_str_to_num_bigloop_onto/1, xa_rt_emit_fx_ops_onto/1, xa_rt_emit_fx_cmp_bits_onto/1, xa_rt_emit_f64_box_unbox_onto/1, xa_rt_emit_f64_unbox_onto/1, xa_rt_emit_f64_unbox2_pow10_onto/1, xa_rt_emit_f64_i64min_chk_onto/1, xa_rt_emit_f64_arith_cmp_onto/1, xa_rt_emit_f64_ctor_onto/1, xa_rt_emit_f64_parse_str_onto/1, xa_rt_emit_f64_parse_special_onto/1, xa_rt_emit_f64_parse_digits_onto/1, xa_rt_emit_f64_parse_exp_onto/1, xa_rt_emit_f64_parse_build_onto/1, xa_rt_f64p_slowchk/1, xa_rt_emit_insts_onto/2, xa_rt_emit_f64_to_str_onto/1, xa_rt_emit_ryu_data_onto/1, xa_rt_f64s_insts/0, xa_rt_f64slow_insts/0, xa_rt_ryu_bsp_list/0, xa_rt_ryu_binv_list/0, xa_rt_ryu_csp_list/0, xa_rt_ryu_cinv_list/0, xa_rt_emit_f64_ops_onto/1, xa_rt_emit_val_to_int_range_onto/7, xa_rt_emit_val_to_f32_onto/1, xa_rt_emit_pvec_conv_onto/1, xa_rt_emit_num_all_onto/1, xa_rt_fw_save_xmm/1, xa_rt_fw_rest_xmm/1, xa_rt_fw_arith/3, xa_rt_emit_f64_wrap_onto/1]).

%% Enforce the sandbox 4096-limb BigInt cap (TLS[320]==2) before allocating a BigInt object.
xa_rt_emit_abig_sbchk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_abig_sbok"), cmp_ri(7, 4096), jcc("a", "rt_sandbox_mem_err"), label("rt_abig_sbok")).

%% Emit rt_alloc_big: allocate and zero-fill a base-2^32 BigInt object (tag 6, header tag 48, sign, nlimbs).
xa_rt_emit_big_alloc_onto(Acc) ->
    xa_asm(Acc, label("rt_alloc_big"), fun xa_rt_emit_abig_sbchk_onto/1, xa_rt_pro_with(3, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), shl_ri(7, 2), add_ri(7, 31), and_ri(7, -8), mov_mr(5, -56, 7), call("rt_alloc"), mov_rm(1, 5, -56), mov_rr(2, 1), shl_ri(2, 8), or_ri(2, 48), mov_mr(0, 0, 2), mov_rm(2, 5, -48), mov_mr(0, 8, 2), mov_rm(2, 5, -40), mov_mr(0, 16, 2), mov_ri(2, 24), mov_ri(8, 0), label("rt_abig_zloop"), cmp_rr(2, 1), jcc("ae", "rt_abig_zdone"), mov_rr(9, 0), add_rr(9, 2), mov_mr(9, 0, 8), add_ri(2, 8), jmp("rt_abig_zloop"), label("rt_abig_zdone"), add_ri(0, 6), 'xa-rt-epi-onto').

%% Emit rt_big_norm: strip leading zero limbs and demote BigInts fitting in 61-bit signed fixnums back to tag 0.
xa_rt_emit_big_norm_onto(Acc) ->
    xa_asm(Acc, label("rt_big_norm"), lea_rm(8, 7, -6), mov_rm(1, 8, 16), lea_rm(9, 8, 24), label("rt_bnorm_strip"), cmp_ri(1, 0), jcc("le", "rt_bnorm_zero"), mov_rr(2, 1), sub_ri(2, 1), mov_rx32(10, 9, 2), cmp_ri(10, 0), jcc("ne", "rt_bnorm_check"), sub_ri(1, 1), jmp("rt_bnorm_strip"), label("rt_bnorm_zero"), mov_ri(0, 0), ret(), label("rt_bnorm_check"), mov_mr(8, 16, 1), cmp_ri(1, 2), jcc("a", "rt_bnorm_keep"), mov_ri(2, 0), mov_rx32(10, 9, 2), cmp_ri(1, 2), jcc("ne", "rt_bnorm_fit"), mov_ri(2, 1), mov_rx32(11, 9, 2), shl_ri(11, 32), or_rr(10, 11), label("rt_bnorm_fit"), mov_rm(6, 8, 8), cmp_ri(6, 0), jcc("l", "rt_bnorm_neg"), mov_ri(11, 1152921504606846975), cmp_rr(10, 11), jcc("a", "rt_bnorm_keep"), mov_rr(0, 10), shl_ri(0, 3), ret(), label("rt_bnorm_neg"), mov_ri(11, 1152921504606846976), cmp_rr(10, 11), jcc("a", "rt_bnorm_keep"), mov_rr(0, 10), neg_r(0), shl_ri(0, 3), ret(), label("rt_bnorm_keep"), mov_rr(0, 7), ret()).

%% Dynamic f64 arithmetic/comparison: the generic numeric slow paths accept two boxed f64 operands with the
%% typed (f64+ f64- f64* f64/ f64< f64> f64=) semantics. Mixed int/f64 operands keep raising "Expected integer".
xa_rt_f64_dyn_guard(Lbl, Target, Inner, Acc) ->
    xa_asm(Acc, label(Lbl), call("rt_f64_both"), jcc("ne", Inner), jmp(Target), label(Inner)).

%% Route dynamic (/) with two boxed f64 operands to rt_fw_div while rejecting f64 for (mod).
xa_rt_f64_div_guard(Acc) ->
    xa_asm(Acc, label("rt_divmod_big"), cmp_ri(8, 0), jcc("ne", "rt_divmod_big_i"), call("rt_f64_both"), jcc("ne", "rt_divmod_big_i"), jmp("rt_fw_div"), label("rt_divmod_big_i")).

%% rt_f64_both: ZF=1 iff rdi and rsi are both boxed f64 (clobbers rax only).
%% rt_cmp_f64: three-way compare of two boxed f64 (-1/0/1; 2 = unordered/NaN, which every comparison treats as false).
%% rt_cmp_i: rt_cmp for <= / >= : like rt_cmp, but a pair of boxed f64 is rejected (typed f64 <= / >= is an error too).
xa_rt_emit_f64_dyn_onto(Acc) ->
    xa_asm(Acc, label("rt_f64_both"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_f64_both_no"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("ne", "rt_f64_both_no"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_f64_both_no"), mov_rm(0, 6, -5), and_ri(0, 248), cmp_ri(0, 216), ret(), label("rt_f64_both_no"), mov_ri(0, 1), cmp_ri(0, 0), ret(), fun xa_rt_emit_f64_dyn2_onto/1).

%% Emit rt_cmp_f64 (three-way IEEE compare returning 2 on NaN) and rt_cmp_i (integer-only <=/>= guard).
xa_rt_emit_f64_dyn2_onto(Acc) ->
    xa_asm(Acc, label("rt_cmp_f64"), call("rt_f64_unbox2"), ucomisd_xx(0, 0), jcc("b", "rt_cmp_f64_nan"), ucomisd_xx(1, 1), jcc("b", "rt_cmp_f64_nan"), ucomisd_xx(0, 1), jcc("b", "rt_cmp_f64_lt"), jcc("a", "rt_cmp_f64_gt"), mov_ri(0, 0), ret(), label("rt_cmp_f64_lt"), mov_ri(0, -1), ret(), label("rt_cmp_f64_gt"), mov_ri(0, 1), ret(), label("rt_cmp_f64_nan"), mov_ri(0, 2), ret(), label("rt_cmp_i"), call("rt_f64_both"), jcc("ne", "rt_cmp"), jmp("rt_err_not_num"), fun xa_rt_emit_f64_wrap_onto/1).

%% Tail-position (apply f a... lst): stages the call into argument registers and returns 1 (r10 = closure) when the
%% target is a fixed-arity closure whose arity equals the spread argument count (<= 6 and a proper list), else 0 and the
%% caller falls back to the regular rt_b_apply path (which raises the precise errors). Charges the same per-element tick.
xa_rt_emit_apply_tp_onto(Acc) ->
    xa_asm(Acc, label("rt_apply_tp"), cmp_ri(7, 2), jcc("l", "rt_atp_fail"), mov_rm(10, 6, 0), mov_rr(0, 10), and_ri(0, 7), cmp_ri(0, 4), jcc("ne", "rt_atp_fail"), mov_rm(8, 10, 12), cmp_ri(8, 0), jcc("l", "rt_atp_fail"), cmp_ri(8, 6), jcc("g", "rt_atp_fail"), mov_rr(11, 7), sub_ri(11, 2), mov_rr(0, 8), sub_rr(0, 11), jcc("l", "rt_atp_fail"), mov_rr(1, 7), sub_ri(1, 1), mov_rx64(9, 6, 1), mov_ri(2, 0), label("rt_atp_cnt"), mov_rr(1, 9), and_ri(1, 7), cmp_ri(1, 1), jcc("ne", "rt_atp_end"), cmp_rr(2, 0), jcc("ge", "rt_atp_fail"), add_ri(2, 1), mov_rm(9, 9, 15), jmp("rt_atp_cnt"), label("rt_atp_end"), cmp_ri(9, 7), jcc("ne", "rt_atp_fail"), cmp_rr(2, 0), jcc("ne", "rt_atp_fail"), mov_rr(11, 2), label("rt_atp_tick"), cmp_ri(11, 0), jcc("e", "rt_atp_tickd"), call("rt_sandbox_tick"), sub_ri(11, 1), jmp("rt_atp_tick"), label("rt_atp_tickd"), sub_ri(4, 48), mov_ri(1, 0), mov_rr(11, 7), sub_ri(11, 2), label("rt_atp_pf"), cmp_rr(1, 11), jcc("ge", "rt_atp_pdone"), mov_rr(0, 1), add_ri(0, 1), mov_rx64(0, 6, 0), mov_xr64(4, 1, 0), add_ri(1, 1), jmp("rt_atp_pf"), label("rt_atp_pdone"), mov_rr(0, 7), sub_ri(0, 1), mov_rx64(9, 6, 0), label("rt_atp_lf"), cmp_rr(1, 8), jcc("ge", "rt_atp_ldone"), mov_rm(0, 9, 7), mov_xr64(4, 1, 0), mov_rm(9, 9, 15), add_ri(1, 1), jmp("rt_atp_lf"), label("rt_atp_ldone"), mov_rm(7, 4, 0), mov_rm(6, 4, 8), mov_rm(2, 4, 16), mov_rm(1, 4, 24), mov_rm(8, 4, 32), mov_rm(9, 4, 40), add_ri(4, 48), mov_ri(0, 1), ret(), label("rt_atp_fail"), mov_ri(0, 0), ret()).

%% Emit rt_to_big / rt_fix_to_big: validate numeric tag and promote a 61-bit fixnum into a 1- or 2-limb BigInt.
xa_rt_emit_fix_to_big_onto(Acc) ->
    xa_asm(Acc, label("rt_to_big"), test_ri(7, 7), jcc("e", "rt_fix_to_big"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_to_big_err"), mov_rr(0, 7), ret(), label("rt_to_big_err"), lea_rip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_fix_to_big"), xa_rt_pro_with(3, 32), sar_ri(7, 3), mov_ri(6, 1), cmp_ri(7, 0), jcc("ge", "rt_f2b_pos"), mov_ri(6, -1), neg_r(7), label("rt_f2b_pos"), mov_mr(5, -40, 7), mov_rr(8, 7), shr_ri(8, 32), mov_ri(7, 1), cmp_ri(8, 0), jcc("e", "rt_f2b_alloc"), mov_ri(7, 2), label("rt_f2b_alloc"), mov_mr(5, -48, 7), call("rt_alloc_big"), lea_rm(8, 0, 18), mov_rm(1, 5, -40), mov_ri(2, 0), mov_xr32(8, 2, 1), mov_rm(9, 5, -48), cmp_ri(9, 2), jcc("ne", "rt_f2b_done"), shr_ri(1, 32), mov_ri(2, 1), mov_xr32(8, 2, 1), label("rt_f2b_done"), 'xa-rt-epi-onto').

%% Emit rt_big_cmp_abs: compare magnitudes of two normalized BigInts by limb count then high-to-low limb order.
xa_rt_emit_num_cmp_onto(Acc) ->
    xa_asm(Acc, label("rt_big_cmp_abs"), push(8), push(9), push(10), push(11), mov_rm(1, 7, 10), mov_rm(2, 6, 10), cmp_rr(1, 2), jcc("b", "rt_bca_lt"), jcc("a", "rt_bca_gt"), lea_rm(8, 7, 18), lea_rm(9, 6, 18), label("rt_bca_loop"), cmp_ri(1, 0), jcc("le", "rt_bca_eq"), sub_ri(1, 1), mov_rx32(10, 8, 1), mov_rx32(11, 9, 1), cmp_rr(10, 11), jcc("b", "rt_bca_lt"), jcc("a", "rt_bca_gt"), jmp("rt_bca_loop"), label("rt_bca_lt"), mov_ri(0, -1), pop(11), pop(10), pop(9), pop(8), ret(), label("rt_bca_gt"), mov_ri(0, 1), pop(11), pop(10), pop(9), pop(8), ret(), label("rt_bca_eq"), mov_ri(0, 0), pop(11), pop(10), pop(9), pop(8), ret(), fun xa_rt_emit_num_cmp_main_onto/1).

%% Emit rt_cmp: fast-path 61-bit fixnum three-way compare with fallback to boxed f64 and signed BigInt comparisons.
xa_rt_emit_num_cmp_main_onto(Acc) ->
    xa_asm(Acc, label("rt_cmp"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_cmp_slow"), cmp_rr(7, 6), jcc("l", "rt_cmp_lt"), jcc("g", "rt_cmp_gt"), mov_ri(0, 0), ret(), label("rt_cmp_lt"), mov_ri(0, -1), ret(), label("rt_cmp_gt"), mov_ri(0, 1), ret(), xa_rt_f64_dyn_guard("rt_cmp_slow", "rt_fw_cmp", "rt_cmp_slow_i"), test_ri(7, 7), jcc("e", "rt_cmp_afix"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_cmp_err"), test_ri(6, 7), jcc("e", "rt_cmp_abig_bfix"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_cmp_err"), mov_rm(1, 7, 2), mov_rm(2, 6, 2), cmp_rr(1, 2), jcc("ne", "rt_cmp_diffsign"), push(1), call("rt_big_cmp_abs"), pop(1), cmp_ri(1, 0), jcc("ge", "rt_cmp_ret"), neg_r(0), label("rt_cmp_ret"), ret(), label("rt_cmp_diffsign"), mov_rr(0, 1), ret(), label("rt_cmp_abig_bfix"), mov_rm(0, 7, 2), ret(), label("rt_cmp_afix"), mov_rr(0, 6), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_cmp_err"), mov_rm(0, 6, 2), neg_r(0), ret(), label("rt_cmp_err"), lea_rip(7, "rt_msg_not_num"), jmp("rt_fatal"), fun xa_rt_emit_cmp_wrappers_onto/1).

%% Generate a boolean relational primitive wrapper (<, >, <=, >=, =) returning nil on NaN (code 2) or mismatch.
xa_rt_emit_cmp_one(Lbl, Cc, Cmpfn, Acc) ->
    xa_asm(Acc, label(Lbl), call(Cmpfn), cmp_ri(0, 2), jcc("e", (Lbl ++ "_nan")), cmp_ri(0, 0), mov_ri(0, 7), jcc(Cc, (Lbl ++ "_t")), ret(), label((Lbl ++ "_nan")), mov_ri(0, 7), ret(), label((Lbl ++ "_t")), mov_rrip(0, "rt_val_t"), ret()).

%% Emit the five generic relational builtins (rt_b_lt, rt_b_gt, rt_b_le, rt_b_ge, rt_b_num_eq).
xa_rt_emit_cmp_wrappers_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_cmp_one("rt_b_lt", "l", "rt_cmp", _Th1),
    _Th3 = xa_rt_emit_cmp_one("rt_b_gt", "g", "rt_cmp", _Th2),
    _Th4 = xa_rt_emit_cmp_one("rt_b_le", "le", "rt_cmp_i", _Th3),
    _Th5 = xa_rt_emit_cmp_one("rt_b_ge", "ge", "rt_cmp_i", _Th4),
    xa_rt_emit_cmp_one("rt_b_num_eq", "e", "rt_cmp", _Th5).

%% Emit rt_big_add_abs: add two BigInt magnitudes limb-by-limb with carry and normalize the result.
xa_rt_emit_big_addsub_abs_onto(Acc) ->
    xa_asm(Acc, label("rt_big_add_abs"), xa_rt_pro_with(6, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -64, 2), mov_rm(1, 7, 10), mov_rm(2, 6, 10), cmp_rr(1, 2), jcc("ae", "rt_baa_m"), mov_rr(1, 2), label("rt_baa_m"), add_ri(1, 1), mov_mr(5, -72, 1), mov_rr(7, 1), mov_rm(6, 5, -64), call("rt_alloc_big"), mov_mr(5, -56, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -48), mov_rm(8, 7, 10), mov_rm(9, 6, 10), lea_rm(7, 7, 18), lea_rm(6, 6, 18), lea_rm(10, 0, 18), mov_rm(11, 5, -72), mov_ri(1, 0), mov_ri(2, 0), label("rt_baa_loop"), cmp_rr(1, 11), jcc("ae", "rt_baa_done"), cmp_rr(1, 8), jcc("ae", "rt_baa_noa"), mov_rx32(0, 7, 1), add_rr(2, 0), label("rt_baa_noa"), cmp_rr(1, 9), jcc("ae", "rt_baa_nob"), mov_rx32(0, 6, 1), add_rr(2, 0), label("rt_baa_nob"), mov_xr32(10, 1, 2), shr_ri(2, 32), add_ri(1, 1), jmp("rt_baa_loop"), label("rt_baa_done"), mov_rm(7, 5, -56), call("rt_big_norm"), 'xa-rt-epi-onto', fun xa_rt_emit_big_sub_abs_onto/1).

%% Emit rt_big_sub_abs: subtract smaller BigInt magnitude from larger (|a| >= |b|) with borrow and normalize.
xa_rt_emit_big_sub_abs_onto(Acc) ->
    xa_asm(Acc, label("rt_big_sub_abs"), xa_rt_pro_with(6, 16), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -64, 2), mov_rm(7, 7, 10), mov_rr(6, 2), call("rt_alloc_big"), mov_mr(5, -56, 0), mov_rm(7, 5, -40), mov_rm(6, 5, -48), mov_rm(8, 7, 10), mov_rm(9, 6, 10), lea_rm(7, 7, 18), lea_rm(6, 6, 18), lea_rm(10, 0, 18), mov_ri(1, 0), mov_ri(2, 0), label("rt_bsa_loop"), cmp_rr(1, 8), jcc("ae", "rt_bsa_done"), mov_rx32(0, 7, 1), sub_rr(0, 2), cmp_rr(1, 9), jcc("ae", "rt_bsa_nob"), mov_rx32(11, 6, 1), sub_rr(0, 11), label("rt_bsa_nob"), mov_ri(2, 0), cmp_ri(0, 0), jcc("ge", "rt_bsa_st"), mov_ri(2, 1), label("rt_bsa_st"), mov_xr32(10, 1, 0), add_ri(1, 1), jmp("rt_bsa_loop"), label("rt_bsa_done"), mov_rm(7, 5, -56), call("rt_big_norm"), 'xa-rt-epi-onto').

%% Emit rt_neg: fast-path fixnum negation with overflow fallback to BigInt sign-flip copy and normalization.
xa_rt_emit_neg_add_sub_onto(Acc) ->
    xa_asm(Acc, label("rt_neg"), test_ri(7, 7), jcc("ne", "rt_neg_big"), mov_rr(0, 7), neg_r(0), jcc("o", "rt_neg_big"), ret(), label("rt_neg_big"), xa_rt_pro_with(5, 0), mov_mr(5, -40, 7), call("rt_to_big"), mov_mr(5, -40, 0), mov_rm(7, 0, 10), mov_rm(6, 0, 2), neg_r(6), call("rt_alloc_big"), mov_rm(7, 5, -40), mov_rm(1, 7, 10), lea_rm(8, 7, 18), lea_rm(9, 0, 18), mov_ri(2, 0), label("rt_neg_cp"), cmp_rr(2, 1), jcc("ae", "rt_neg_norm"), mov_rx32(10, 8, 2), mov_xr32(9, 2, 10), add_ri(2, 1), jmp("rt_neg_cp"), label("rt_neg_norm"), mov_rr(7, 0), call("rt_big_norm"), 'xa-rt-epi-onto', fun xa_rt_emit_add2_sub2_onto/1).

%% Emit rt_add2 and rt_sub2: fixnum overflow-checked fast paths with dynamic f64 and signed BigInt slow paths.
xa_rt_emit_add2_sub2_onto(Acc) ->
    xa_asm(Acc, label("rt_add2"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_add2_slow"), mov_rr(0, 7), add_rr(0, 6), jcc("o", "rt_add2_slow"), ret(), xa_rt_f64_dyn_guard("rt_add2_slow", "rt_fw_add", "rt_add2_slow_i"), xa_rt_pro_with(5, 0), mov_mr(5, -40, 7), mov_mr(5, -48, 6), call("rt_to_big"), mov_mr(5, -40, 0), mov_rm(7, 5, -48), call("rt_to_big"), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rr(6, 0), mov_rm(1, 7, 2), mov_rm(2, 6, 2), cmp_rr(1, 2), jcc("ne", "rt_add2_diff"), mov_rr(2, 1), call("rt_big_add_abs"), 'xa-rt-epi-onto', label("rt_add2_diff"), call("rt_big_cmp_abs"), cmp_ri(0, 0), jcc("l", "rt_add2_blarger"), mov_rm(7, 5, -40), mov_rm(6, 5, -48), mov_rm(2, 7, 2), call("rt_big_sub_abs"), 'xa-rt-epi-onto', label("rt_add2_blarger"), mov_rm(7, 5, -48), mov_rm(6, 5, -40), mov_rm(2, 7, 2), call("rt_big_sub_abs"), 'xa-rt-epi-onto', label("rt_sub2"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_sub2_slow"), mov_rr(0, 7), sub_rr(0, 6), jcc("o", "rt_sub2_slow"), ret(), xa_rt_f64_dyn_guard("rt_sub2_slow", "rt_fw_sub", "rt_sub2_slow_i"), xa_rt_pro_with(5, 0), mov_mr(5, -40, 7), mov_rr(7, 6), call("rt_neg"), mov_rm(7, 5, -40), mov_rr(6, 0), call("rt_add2_slow"), 'xa-rt-epi-onto').

%% Counts native inner-loop limb products against an active sandbox budget.
xa_rt_emit_mul_fuel_onto(Acc) ->
    xa_asm(Acc, mov_rgs(8, 320), cmp_ri(8, 2), jcc("ne", "rt_mul_fuel_ok"), mov_rr(8, 1), add_rr(8, 2), cmp_ri(8, 4096), jcc("a", "rt_sandbox_mem_err"), mov_rr(8, 1), imul_rr(8, 2), jcc("o", "rt_sandbox_fuel_err"), mov_rgs(9, 328), cmp_rr(9, 8), jcc("b", "rt_sandbox_fuel_err"), sub_rr(9, 8), mov_gsr(328, 9), label("rt_mul_fuel_ok")).

%% Emit rt_mul2: overflow-checked fixnum multiply with dynamic f64 guard, sandbox fuel check, and BigInt setup.
xa_rt_emit_mul2_onto(Acc) ->
    xa_asm(Acc, label("rt_mul2"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_mul2_slow"), mov_rr(0, 7), sar_ri(0, 3), imul_rr(0, 6), jcc("o", "rt_mul2_slow"), ret(), xa_rt_f64_dyn_guard("rt_mul2_slow", "rt_fw_mul", "rt_mul2_slow_i"), xa_rt_pro_with(6, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), call("rt_to_big"), mov_mr(5, -40, 0), mov_rm(7, 5, -48), call("rt_to_big"), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rm(1, 7, 10), mov_rm(2, 0, 10), mov_mr(5, -72, 1), mov_mr(5, -80, 2), fun xa_rt_emit_mul_fuel_onto/1, mov_rm(6, 7, 2), mov_rm(8, 0, 2), imul_rr(6, 8), mov_rr(7, 1), add_rr(7, 2), call("rt_alloc_big"), mov_mr(5, -56, 0), fun xa_rt_emit_mul2_loop_onto/1).

%% Emit the schoolbook O(n*m) 32x32->64 limb multiply-accumulate loop and final rt_big_norm for rt_mul2.
xa_rt_emit_mul2_loop_onto(Acc) ->
    xa_asm(Acc, mov_rm(7, 5, -40), mov_rm(6, 5, -48), mov_rm(8, 5, -56), lea_rm(7, 7, 18), lea_rm(6, 6, 18), lea_rm(8, 8, 18), mov_ri(1, 0), mov_mr(5, -64, 1), label("rt_mul_outer"), call("rt_sandbox_tick"), mov_rm(1, 5, -64), mov_rm(2, 5, -72), cmp_rr(1, 2), jcc("ae", "rt_mul_done"), mov_rx32(0, 7, 1), mov_mr(5, -88, 0), mov_ri(9, 0), mov_ri(10, 0), label("rt_mul_inner"), mov_rm(2, 5, -80), cmp_rr(9, 2), jcc("ae", "rt_mul_in_end"), mov_rx32(0, 6, 9), mov_rm(11, 5, -88), imul_rr(0, 11), mov_rr(11, 1), add_rr(11, 9), mov_rx32(2, 8, 11), add_rr(0, 2), add_rr(0, 10), mov_xr32(8, 11, 0), shr_ri(0, 32), mov_rr(10, 0), add_ri(9, 1), jmp("rt_mul_inner"), label("rt_mul_in_end"), mov_rr(11, 1), add_rr(11, 9), mov_xr32(8, 11, 10), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_mul_outer"), label("rt_mul_done"), mov_rm(7, 5, -56), call("rt_big_norm"), 'xa-rt-epi-onto').

%% Emit rt_div2 and rt_mod2: non-negative unsigned fixnum fast paths with Euclidean signed/BigInt fallbacks.
xa_rt_emit_divmod_fast_onto(Acc) ->
    xa_asm(Acc, label("rt_div2"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_div2_big"), cmp_ri(6, 0), jcc("le", "rt_div2_signed"), cmp_ri(7, 0), jcc("l", "rt_div2_signed"), mov_rr(0, 7), xor_rr(2, 2), div_r(6), shl_ri(0, 3), ret(), label("rt_div2_signed"), mov_ri(8, 0), jmp("rt_divmod_signed"), label("rt_div2_big"), mov_ri(8, 0), jmp("rt_divmod_big"), label("rt_mod2"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_mod2_big"), cmp_ri(6, 0), jcc("le", "rt_mod2_signed"), cmp_ri(7, 0), jcc("l", "rt_mod2_signed"), lea_rm(1, 6, -1), test_rr(6, 1), jcc("ne", "rt_mod2_udiv"), mov_rr(0, 7), and_rr(0, 1), ret(), label("rt_mod2_udiv"), mov_rr(0, 7), xor_rr(2, 2), div_r(6), mov_rr(0, 2), ret(), label("rt_mod2_big"), mov_ri(8, 1), jmp("rt_divmod_big"), label("rt_mod2_signed"), mov_ri(8, 1), label("rt_divmod_signed"), cmp_ri(6, 0), jcc("e", "rt_div_zero"), mov_ri(9, -9223372036854775808), cmp_rr(7, 9), jcc("ne", "rt_dm_ok"), cmp_ri(6, -8), jcc("e", "rt_divmod_big"), label("rt_dm_ok"), mov_rr(0, 7), sar_ri(0, 3), mov_rr(1, 6), sar_ri(1, 3), cqo(), idiv_r(1), cmp_ri(2, 0), jcc("e", "rt_dm_pick"), mov_rr(9, 2), xor_rr(9, 1), cmp_ri(9, 0), jcc("ge", "rt_dm_pick"), sub_ri(0, 1), add_rr(2, 1), label("rt_dm_pick"), cmp_ri(8, 0), jcc("e", "rt_dm_tag"), mov_rr(0, 2), label("rt_dm_tag"), shl_ri(0, 3), ret(), label("rt_div_zero"), lea_rip(7, "rt_msg_div_zero"), jmp("rt_fatal"), fun xa_rt_emit_divmod_big_part1_onto/1).

%% Emit BigInt div/mod preamble and single-limb Knuth/x86 div-r fast path before general multi-limb division.
xa_rt_emit_divmod_big_part1_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_f64_div_guard/1, xa_rt_pro_with(7, 32), mov_mr(5, -40, 7), mov_mr(5, -48, 6), mov_mr(5, -72, 8), cmp_ri(6, 0), jcc("e", "rt_div_zero"), call("rt_to_big"), mov_mr(5, -40, 0), mov_rm(7, 5, -48), call("rt_to_big"), mov_mr(5, -48, 0), mov_rm(7, 5, -40), mov_rm(1, 7, 2), mov_rm(2, 0, 2), mov_mr(5, -88, 1), mov_mr(5, -96, 2), mov_rm(7, 7, 10), mov_ri(6, 1), call("rt_alloc_big"), mov_mr(5, -56, 0), mov_rm(7, 5, -48), mov_rm(7, 7, 10), add_ri(7, 1), mov_ri(6, 1), call("rt_alloc_big"), mov_mr(5, -64, 0), mov_rm(6, 5, -48), mov_rm(1, 6, 10), cmp_ri(1, 1), jcc("ne", "rt_dm_bitwise"), mov_rm(7, 5, -40), mov_rm(8, 5, -56), mov_rm(1, 7, 10), lea_rm(9, 6, 18), mov_ri(2, 0), mov_rx32(11, 9, 2), lea_rm(7, 7, 18), lea_rm(8, 8, 18), mov_ri(2, 0), label("rt_dm_1loop"), call("rt_sandbox_tick"), cmp_ri(1, 0), jcc("le", "rt_dm_1done"), sub_ri(1, 1), mov_rx32(0, 7, 1), shl_ri(2, 32), or_rr(0, 2), mov_ri(2, 0), div_r(11), mov_xr32(8, 1, 0), jmp("rt_dm_1loop"), label("rt_dm_1done"), mov_rm(9, 5, -64), lea_rm(9, 9, 18), mov_ri(1, 0), mov_xr32(9, 1, 2), jmp("rt_dm_adjust"), fun xa_rt_emit_divmod_big_bitwise_onto/1).

%% Charge sandbox fuel proportional to divisor limb count per bit step in multi-limb BigInt division.
xa_rt_emit_dmb_fuel_onto(Acc) ->
    xa_asm(Acc, label("rt_dmb_loop"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_dmb_tkok"), mov_rm(8, 5, -64), mov_rm(9, 8, 10), shr_ri(9, 4), add_ri(9, 1), mov_rgs(0, 328), sub_rr(0, 9), mov_gsr(328, 0), jcc("le", "rt_sandbox_fuel_err"), label("rt_dmb_tkok")).

%% Emit the bit-by-bit restoring shift-left loop of multi-limb BigInt division (rt_dm_bitwise).
xa_rt_emit_divmod_big_bitwise_onto(Acc) ->
    xa_asm(Acc, label("rt_dm_bitwise"), mov_rm(7, 5, -40), mov_rm(1, 7, 10), shl_ri(1, 5), mov_mr(5, -80, 1), fun xa_rt_emit_dmb_fuel_onto/1, mov_rm(1, 5, -80), cmp_ri(1, 0), jcc("le", "rt_dm_adjust"), sub_ri(1, 1), mov_mr(5, -80, 1), mov_rr(2, 1), shr_ri(2, 5), mov_rm(7, 5, -40), lea_rm(7, 7, 18), mov_rx32(10, 7, 2), and_ri(1, 31), shr_rcl(10), and_ri(10, 1), mov_rm(8, 5, -64), mov_rm(9, 8, 10), lea_rm(8, 8, 18), mov_ri(2, 0), label("rt_dmb_shl"), cmp_rr(2, 9), jcc("ae", "rt_dmb_cmp"), mov_rx32(0, 8, 2), shl_ri(0, 1), or_rr(0, 10), mov_xr32(8, 2, 0), shr_ri(0, 32), mov_rr(10, 0), add_ri(2, 1), jmp("rt_dmb_shl"), fun xa_rt_emit_divmod_big_cmpsub_onto/1).

%% Emit the remainder-vs-divisor compare, subtract, and quotient bit-set steps of multi-limb BigInt division.
xa_rt_emit_divmod_big_cmpsub_onto(Acc) ->
    xa_asm(Acc, label("rt_dmb_cmp"), mov_rm(6, 5, -48), mov_rm(8, 5, -64), mov_rm(9, 6, 10), lea_rm(6, 6, 18), lea_rm(8, 8, 18), mov_rx32(0, 8, 9), cmp_ri(0, 0), jcc("ne", "rt_dmb_sub"), mov_rr(2, 9), label("rt_dmb_cloop"), cmp_ri(2, 0), jcc("le", "rt_dmb_sub"), sub_ri(2, 1), mov_rx32(0, 8, 2), mov_rx32(11, 6, 2), cmp_rr(0, 11), jcc("b", "rt_dmb_loop"), jcc("a", "rt_dmb_sub"), jmp("rt_dmb_cloop"), label("rt_dmb_sub"), mov_ri(2, 0), mov_ri(10, 0), label("rt_dmb_sloop"), cmp_rr(2, 9), jcc("ae", "rt_dmb_stop"), mov_rx32(0, 8, 2), mov_rx32(11, 6, 2), sub_rr(0, 11), sub_rr(0, 10), mov_ri(10, 0), cmp_ri(0, 0), jcc("ge", "rt_dmb_sst"), mov_ri(10, 1), label("rt_dmb_sst"), mov_xr32(8, 2, 0), add_ri(2, 1), jmp("rt_dmb_sloop"), label("rt_dmb_stop"), mov_rx32(0, 8, 9), sub_rr(0, 10), mov_xr32(8, 9, 0), mov_rm(1, 5, -80), mov_rr(2, 1), shr_ri(2, 5), and_ri(1, 31), mov_ri(10, 1), shl_rcl(10), mov_rm(7, 5, -56), lea_rm(7, 7, 18), mov_rx32(0, 7, 2), or_rr(0, 10), mov_xr32(7, 2, 0), jmp("rt_dmb_loop"), fun xa_rt_emit_divmod_big_adjust_onto/1).

%% Emit rt_dm_adjust: normalize quotient/remainder and apply Euclidean floor-division sign adjustments.
xa_rt_emit_divmod_big_adjust_onto(Acc) ->
    xa_asm(Acc, label("rt_dm_adjust"), mov_rm(7, 5, -64), call("rt_big_norm"), mov_mr(5, -64, 0), mov_rm(7, 5, -56), call("rt_big_norm"), mov_mr(5, -56, 0), mov_rm(1, 5, -88), mov_rm(2, 5, -96), cmp_rr(1, 2), jcc("ne", "rt_dm_opp"), mov_rm(8, 5, -72), cmp_ri(8, 0), jcc("ne", "rt_dm_same_rem"), mov_rm(0, 5, -56), 'xa-rt-epi-onto', label("rt_dm_same_rem"), mov_rm(7, 5, -64), cmp_ri(7, 0), jcc("e", "rt_dm_ret_r7"), cmp_ri(2, 0), jcc("ge", "rt_dm_ret_r7"), call("rt_neg"), 'xa-rt-epi-onto', label("rt_dm_ret_r7"), mov_rr(0, 7), 'xa-rt-epi-onto', label("rt_dm_opp"), mov_rm(8, 5, -72), cmp_ri(8, 0), jcc("ne", "rt_dm_opp_rem"), mov_rm(7, 5, -56), mov_rm(6, 5, -64), cmp_ri(6, 0), jcc("e", "rt_dm_opp_qneg"), mov_ri(6, 8), call("rt_add2"), mov_rr(7, 0), label("rt_dm_opp_qneg"), call("rt_neg"), 'xa-rt-epi-onto', label("rt_dm_opp_rem"), mov_rm(6, 5, -64), cmp_ri(6, 0), jcc("ne", "rt_dm_opp_rnz"), mov_ri(0, 0), 'xa-rt-epi-onto', label("rt_dm_opp_rnz"), mov_rr(7, 6), call("rt_to_big"), mov_rm(7, 5, -48), mov_rr(6, 0), mov_rm(2, 5, -96), call("rt_big_sub_abs"), 'xa-rt-epi-onto').

%% Emit variadic arithmetic builtins rt_b_add (+), rt_b_mul (*), and unary/n-ary rt_b_sub (-).
%% + and * fold as f64 when argv[0] and argv[1] are both boxed f64, requiring every later element to be f64 too (alien-eval's
%% "expected an f64 value, got <type>"); otherwise they fold exactly from 0 / 1, so a lone or mixed f64 still fails (R2-11).
xa_rt_emit_variadic_arith_onto(Acc) ->
    xa_asm(Acc, label("rt_b_add"), xa_rt_pro_with(4, 32), mov_mr(5, -48, 7), mov_mr(5, -56, 6), mov_ri(0, 0), mov_mr(5, -40, 0), mov_ri(1, 0), mov_mr(5, -64, 1), cmp_ri(7, 2), jcc("l", "rt_badd_loop"), mov_rr(8, 6), mov_rm(7, 8, 0), mov_rm(6, 8, 8), call("rt_f64_both"), jcc("ne", "rt_badd_loop"), call("rt_add2"), mov_mr(5, -40, 0), mov_ri(1, 2), mov_mr(5, -64, 1), label("rt_badd_floop"), mov_rm(1, 5, -64), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("ge", "rt_badd_done"), mov_rm(8, 5, -56), mov_rx64(6, 8, 1), mov_rm(7, 5, -40), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call("rt_add2"), mov_mr(5, -40, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_badd_floop"), label("rt_badd_loop"), mov_rm(1, 5, -64), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("ge", "rt_badd_done"), mov_rm(8, 5, -56), mov_rx64(6, 8, 1), mov_rm(7, 5, -40), call("rt_add2"), mov_mr(5, -40, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_badd_loop"), label("rt_badd_done"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_b_mul"), xa_rt_pro_with(4, 32), mov_mr(5, -48, 7), mov_mr(5, -56, 6), mov_ri(0, 8), mov_mr(5, -40, 0), mov_ri(1, 0), mov_mr(5, -64, 1), cmp_ri(7, 2), jcc("l", "rt_bmul_loop"), mov_rr(8, 6), mov_rm(7, 8, 0), mov_rm(6, 8, 8), call("rt_f64_both"), jcc("ne", "rt_bmul_loop"), call("rt_mul2"), mov_mr(5, -40, 0), mov_ri(1, 2), mov_mr(5, -64, 1), label("rt_bmul_floop"), mov_rm(1, 5, -64), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("ge", "rt_bmul_done"), mov_rm(8, 5, -56), mov_rx64(6, 8, 1), mov_rm(7, 5, -40), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call("rt_mul2"), mov_mr(5, -40, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_bmul_floop"), label("rt_bmul_loop"), mov_rm(1, 5, -64), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("ge", "rt_bmul_done"), mov_rm(8, 5, -56), mov_rx64(6, 8, 1), mov_rm(7, 5, -40), call("rt_mul2"), mov_mr(5, -40, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_bmul_loop"), label("rt_bmul_done"), mov_rm(0, 5, -40), 'xa-rt-epi-onto', label("rt_b_sub"), cmp_ri(7, 1), jcc("l", "rt_err_arity"), xa_rt_pro_with(4, 32), cmp_ri(7, 1), jcc("g", "rt_bsub_multi"), mov_rm(7, 6, 0), call("rt_neg"), 'xa-rt-epi-onto', label("rt_bsub_multi"), mov_mr(5, -48, 7), mov_mr(5, -56, 6), mov_rm(0, 6, 0), mov_mr(5, -40, 0), mov_ri(1, 1), mov_mr(5, -64, 1), label("rt_bsub_loop"), mov_rm(1, 5, -64), mov_rm(2, 5, -48), cmp_rr(1, 2), jcc("ge", "rt_bsub_done"), mov_rm(8, 5, -56), mov_rx64(6, 8, 1), mov_rm(7, 5, -40), call("rt_sub2"), mov_mr(5, -40, 0), mov_rm(1, 5, -64), add_ri(1, 1), mov_mr(5, -64, 1), jmp("rt_bsub_loop"), label("rt_bsub_done"), mov_rm(0, 5, -40), 'xa-rt-epi-onto').

%% Emit rt_b_number_to_string: stack-buffer decimal formatting for fixnums with BigInt fallback.
xa_rt_emit_num_to_str_onto(Acc) ->
    xa_asm(Acc, label("rt_b_number_to_string"), test_ri(7, 7), jcc("ne", "rt_n2s_big"), xa_rt_pro_with(3, 48), sar_ri(7, 3), mov_ri(9, 0), cmp_ri(7, 0), jcc("ge", "rt_n2s_fpos"), mov_ri(9, 1), neg_r(7), label("rt_n2s_fpos"), lea_rm(8, 5, -40), mov_rr(0, 7), mov_ri(1, 10), label("rt_n2s_floop"), mov_ri(2, 0), div_r(1), add_ri(2, 48), sub_ri(8, 1), mov_mr8(8, 0, 2), cmp_ri(0, 0), jcc("ne", "rt_n2s_floop"), cmp_ri(9, 0), jcc("e", "rt_n2s_fmake"), sub_ri(8, 1), mov_ri(2, 45), mov_mr8(8, 0, 2), label("rt_n2s_fmake"), mov_rr(7, 8), lea_rm(6, 5, -40), sub_rr(6, 8), call("rt_str_from_buf"), 'xa-rt-epi-onto', fun xa_rt_emit_num_to_str_big_onto/1).

%% Enforce sandbox 4096-limb cap and remaining heap/memory quota before mmap'ing BigInt-to-string scratch.
xa_rt_emit_n2sb_sb_chk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_n2sb_sbok"), cmp_ri(2, 4096), jcc("a", "rt_sandbox_mem_err"), mov_rr(10, 12), mov_rgs(11, 408), sub_rr(10, 11), mov_rgs(11, 336), cmp_rr(10, 11), jcc("a", "rt_sandbox_mem_err"), sub_rr(11, 10), cmp_rr(6, 11), jcc("a", "rt_sandbox_mem_err"), label("rt_n2sb_sbok")).

%% BigInt-to-string scratch (rsi = units*16 + 4096 bytes) on the stack below the frame instead of an mmap when it is
%% <= 8192 bytes (<= 256 32-bit units), outside the sandbox (quota-charged mmap) and with rsp - size - 4096 above the
%% stack floor TLS[504]; sets base/end/write pointers like the mmap path, marks [rbp-64] = 0 (no munmap) and jumps to
%% the limb copy. Falls through to the mmap path otherwise. The buffer is raw (never GC-scanned).
xa_rt_emit_n2sb_stk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(6, 8192), jcc("a", "rt_n2sb_mmap"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_n2sb_mmap"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_n2sb_mmap"), mov_rr(2, 4), sub_rr(2, 6), sub_ri(2, 4096), cmp_rr(2, 0), jcc("be", "rt_n2sb_mmap"), sub_rr(4, 6), mov_rr(0, 4), mov_mr(5, -56, 0), add_rr(6, 0), mov_mr(5, -80, 6), mov_mr(5, -88, 6), mov_ri(6, 0), mov_mr(5, -64, 6), jmp("rt_n2sb_cp0"), label("rt_n2sb_mmap")).

%% Execute scratch mmap syscall and record base/size in TLS[88]/TLS[312] so sandbox unwinds cannot leak it.
xa_rt_emit_n2sb_mmap_rec_onto(Acc) ->
    xa_asm(Acc, syscall(), cmp_ri(0, 0), jcc("le", "rt_io_err"), mov_gsr(88, 0), mov_rm(10, 5, -64), mov_gsr(312, 10)).

%% Deduct sandbox fuel per 9-digit base-10^9 division pass during BigInt-to-string conversion.
xa_rt_emit_n2sb_d1_fuel_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_n2sb_d1fok"), mov_rgs(0, 328), sub_rr(0, 1), mov_gsr(328, 0), jcc("l", "rt_sandbox_fuel_err"), label("rt_n2sb_d1fok")).

%% Clear the TLS scratch-mmap tracking slots (TLS[88]/TLS[312]) immediately prior to munmap cleanup.
xa_rt_emit_n2sb_mmap_clr_onto(Acc) ->
    xa_asm(Acc, mov_ri(10, 0), mov_gsr(88, 10), mov_gsr(312, 10)).

%% Emit rt_n2s_big: mmap temporary limb/digit scratch and copy BigInt limbs for destructive base-10^9 division.
xa_rt_emit_num_to_str_big_onto(Acc) ->
    xa_asm(Acc, label("rt_n2s_big"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 6), jcc("ne", "rt_cmp_err"), xa_rt_pro_with(4, 48), mov_mr(5, -40, 7), mov_rm(1, 7, 2), mov_mr(5, -48, 1), mov_rm(2, 7, 10), mov_mr(5, -72, 2), mov_rr(6, 2), shl_ri(6, 4), add_ri(6, 4096), mov_mr(5, -64, 6), fun xa_rt_emit_n2sb_stk_onto/1, fun xa_rt_emit_n2sb_sb_chk_onto/1, mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), fun xa_rt_emit_n2sb_mmap_rec_onto/1, mov_mr(5, -56, 0), mov_rm(6, 5, -64), add_rr(6, 0), mov_mr(5, -80, 6), mov_mr(5, -88, 6), label("rt_n2sb_cp0"), mov_rm(7, 5, -40), lea_rm(7, 7, 18), mov_rm(1, 5, -72), mov_ri(2, 0), label("rt_n2sb_cp"), cmp_rr(2, 1), jcc("ae", "rt_n2sb_div"), mov_rx32(8, 7, 2), mov_xr32(0, 2, 8), add_ri(2, 1), jmp("rt_n2sb_cp"), fun xa_rt_emit_num_to_str_big_loop_onto/1).

%% Emit repeated division by 10^9, leading-zero stripping, sign prefix, string allocation, and scratch munmap.
xa_rt_emit_num_to_str_big_loop_onto(Acc) ->
    xa_asm(Acc, label("rt_n2sb_div"), call("rt_sandbox_tick"), mov_rm(7, 5, -56), mov_rm(1, 5, -72), label("rt_n2sb_trim"), cmp_ri(1, 0), jcc("le", "rt_n2sb_finish"), mov_rr(2, 1), sub_ri(2, 1), mov_rx32(8, 7, 2), cmp_ri(8, 0), jcc("ne", "rt_n2sb_d1"), sub_ri(1, 1), jmp("rt_n2sb_trim"), label("rt_n2sb_d1"), fun xa_rt_emit_n2sb_d1_fuel_onto/1, mov_mr(5, -72, 1), mov_ri(11, 1000000000), mov_ri(2, 0), label("rt_n2sb_dloop"), cmp_ri(1, 0), jcc("le", "rt_n2sb_emit9"), sub_ri(1, 1), mov_rx32(0, 7, 1), shl_ri(2, 32), or_rr(0, 2), mov_ri(2, 0), div_r(11), mov_xr32(7, 1, 0), jmp("rt_n2sb_dloop"), label("rt_n2sb_emit9"), mov_rr(0, 2), mov_rm(8, 5, -88), mov_ri(1, 10), mov_ri(9, 9), label("rt_n2sb_9loop"), mov_ri(2, 0), div_r(1), add_ri(2, 48), sub_ri(8, 1), mov_mr8(8, 0, 2), sub_ri(9, 1), cmp_ri(9, 0), jcc("g", "rt_n2sb_9loop"), mov_mr(5, -88, 8), jmp("rt_n2sb_div"), label("rt_n2sb_finish"), mov_rm(8, 5, -88), mov_rm(9, 5, -80), sub_ri(9, 1), label("rt_n2sb_strip0"), cmp_rr(8, 9), jcc("ae", "rt_n2sb_sign"), movzx_rm8(0, 8, 0), cmp_ri(0, 48), jcc("ne", "rt_n2sb_sign"), add_ri(8, 1), jmp("rt_n2sb_strip0"), label("rt_n2sb_sign"), mov_rm(1, 5, -48), cmp_ri(1, 0), jcc("ge", "rt_n2sb_mk"), sub_ri(8, 1), mov_ri(2, 45), mov_mr8(8, 0, 2), label("rt_n2sb_mk"), mov_rr(7, 8), mov_rm(6, 5, -80), sub_rr(6, 8), call("rt_str_from_buf"), mov_mr(5, -40, 0), mov_rm(6, 5, -64), cmp_ri(6, 0), jcc("e", "rt_n2sb_nounmap"), fun xa_rt_emit_n2sb_mmap_clr_onto/1, mov_ri(0, 11), mov_rm(7, 5, -56), syscall(), label("rt_n2sb_nounmap"), mov_rm(0, 5, -40), 'xa-rt-epi-onto').

%% Account for string-to-BigInt scratch mmap against the sandbox memory quota and tighten heap-limit r13.
xa_rt_emit_s2n_sb_chk_onto(Acc) ->
    xa_asm(Acc, mov_rgs(0, 320), cmp_ri(0, 2), jcc("ne", "rt_s2n_sb_ok"), mov_rr(10, 12), mov_rgs(11, 408), sub_rr(10, 11), mov_rgs(11, 336), cmp_rr(10, 11), jcc("a", "rt_sandbox_mem_err"), sub_rr(11, 10), cmp_rr(6, 11), jcc("a", "rt_sandbox_mem_err"), mov_rgs(11, 336), sub_rr(11, 6), mov_gsr(336, 11), mov_rgs(10, 408), add_rr(10, 11), cmp_rr(10, 13), jcc("ae", "rt_s2n_sb_ok"), mov_rr(13, 10), label("rt_s2n_sb_ok")).

%% Record string-to-BigInt scratch mmap base/size in TLS[88]/TLS[312] for sandbox fault cleanup.
xa_rt_emit_s2n_mmap_rec_onto(Acc) ->
    xa_asm(Acc, mov_gsr(88, 0), mov_rm(10, 5, -80), mov_gsr(312, 10)).

%% Clear TLS[88]/TLS[312] scratch-mmap tracking before unmapping the string-to-BigInt buffer.
xa_rt_emit_s2n_mmap_clr_onto(Acc) ->
    xa_asm(Acc, mov_ri(10, 0), mov_gsr(88, 10), mov_gsr(312, 10)).

%% Emit rt_b_string_to_number and rt_cstr_to_num: skip ASCII whitespace and parse optional +/- sign.
xa_rt_emit_str_to_num_onto(Acc) ->
    xa_asm(Acc, label("rt_b_string_to_number"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 2), jcc("ne", "rt_cca_notstr"), mov_rm(6, 7, 6), lea_rm(7, 7, 14), label("rt_cstr_to_num"), xa_rt_pro_with(5, 32), mov_mr(5, -56, 7), mov_mr(5, -64, 6), mov_ri(1, 0), mov_ri(9, 0), label("rt_s2n_ws"), call("rt_sandbox_tick"), cmp_rr(1, 6), jcc("ge", "rt_s2n_sign"), movzx_rx8(0, 7, 1), cmp_ri(0, 32), jcc("e", "rt_s2n_ws_next"), cmp_ri(0, 10), jcc("e", "rt_s2n_ws_next"), cmp_ri(0, 9), jcc("e", "rt_s2n_ws_next"), cmp_ri(0, 13), jcc("ne", "rt_s2n_sign"), label("rt_s2n_ws_next"), add_ri(1, 1), jmp("rt_s2n_ws"), label("rt_s2n_sign"), cmp_rr(1, 6), jcc("ge", "rt_s2n_zero"), movzx_rx8(0, 7, 1), cmp_ri(0, 45), jcc("ne", "rt_s2n_plus"), mov_ri(9, 1), add_ri(1, 1), jmp("rt_s2n_fast_chk"), label("rt_s2n_plus"), cmp_ri(0, 43), jcc("ne", "rt_s2n_fast_chk"), add_ri(1, 1), fun xa_rt_emit_str_to_num_body_onto/1).

%% Emit <=18-digit fixnum fast path and >18-digit BigInt scratch-copy setup (capped at 64 MiB) for string->number.
xa_rt_emit_str_to_num_body_onto(Acc) ->
    xa_asm(Acc, label("rt_s2n_fast_chk"), mov_mr(5, -72, 9), mov_rr(8, 6), sub_rr(8, 1), cmp_ri(8, 18), jcc("g", "rt_s2n_big"), mov_ri(0, 0), label("rt_s2n_floop"), cmp_rr(1, 6), jcc("ge", "rt_s2n_fdone"), movzx_rx8(2, 7, 1), sub_ri(2, 48), cmp_ri(2, 9), jcc("a", "rt_s2n_fdone"), mov_ri(10, 10), imul_rr(0, 10), add_rr(0, 2), add_ri(1, 1), jmp("rt_s2n_floop"), label("rt_s2n_fdone"), cmp_ri(9, 0), jcc("e", "rt_s2n_ftag"), neg_r(0), label("rt_s2n_ftag"), shl_ri(0, 3), 'xa-rt-epi-onto', label("rt_s2n_zero"), mov_ri(0, 0), 'xa-rt-epi-onto', label("rt_s2n_big"), cmp_ri(8, 67108864), jcc("a", "rt_err_not_num"), fun xa_rt_emit_s2n_stk_onto/1, mov_rr(6, 8), add_ri(6, 4096), fun xa_rt_emit_s2n_sb_chk_onto/1, mov_mr(5, -80, 6), mov_mr(5, -64, 8), add_rr(7, 1), mov_mr(5, -56, 7), mov_ri(0, 9), mov_ri(7, 0), mov_ri(2, 3), mov_ri(10, 34), mov_ri(8, -1), mov_ri(9, 0), syscall(), cmp_ri(0, 0), jcc("le", "rt_io_err"), fun xa_rt_emit_s2n_mmap_rec_onto/1, mov_rr(7, 0), mov_rm(6, 5, -56), mov_rm(1, 5, -64), rep_movsb(), mov_mr(5, -56, 0), mov_ri(0, 0), mov_mr(5, -40, 0), mov_mr(5, -48, 0), fun xa_rt_emit_str_to_num_bigloop_onto/1).

%% Copy a short BigInt digit string (<= 2048 bytes, rdi+rcx = its start, r8 = its length) into a 16-byte-aligned
%% scratch below the frame instead of an mmap, then start the chunk loop. Only outside the sandbox (whose scratch mmap
%% is charged to its memory quota) and when rsp - 6144 stays above the thread's stack floor TLS[504] (which already
%% sits a reserve above the true stack end); otherwise falls through to the mmap path. [rbp-80] = 0 marks the stack
%% copy (no munmap); the buffer is never GC-scanned (below the frame's counted slots) and the epilogue frees it.
xa_rt_emit_s2n_stk_onto(Acc) ->
    xa_asm(Acc, cmp_ri(8, 2048), jcc("a", "rt_s2n_mmap"), mov_rgs(0, 320), cmp_ri(0, 2), jcc("e", "rt_s2n_mmap"), mov_rgs(0, 504), cmp_ri(0, 0), jcc("e", "rt_s2n_mmap"), lea_rm(2, 4, -6144), cmp_rr(2, 0), jcc("be", "rt_s2n_mmap"), mov_ri(0, 0), mov_mr(5, -80, 0), mov_mr(5, -64, 8), add_rr(7, 1), mov_rr(6, 7), mov_rr(2, 8), add_ri(2, 15), and_ri(2, -16), sub_rr(4, 2), mov_rr(7, 4), mov_rr(1, 8), rep_movsb(), mov_mr(5, -56, 4), mov_mr(5, -40, 0), mov_mr(5, -48, 0), jmp("rt_s2n_bloop"), label("rt_s2n_mmap")).

%% Emit 9-digit chunk accumulation via rt_mul2/rt_add2, scratch munmap, and sign negation for large integer parsing.
xa_rt_emit_str_to_num_bigloop_onto(Acc) ->
    xa_asm(Acc, label("rt_s2n_bloop"), mov_rm(1, 5, -48), sar_ri(1, 3), mov_rm(2, 5, -64), cmp_rr(1, 2), jcc("ge", "rt_s2n_bdone"), mov_rm(7, 5, -56), mov_ri(8, 0), mov_ri(9, 1), mov_ri(10, 0), label("rt_s2n_chunk"), cmp_rr(1, 2), jcc("ge", "rt_s2n_capply"), cmp_ri(10, 9), jcc("ge", "rt_s2n_capply"), movzx_rx8(0, 7, 1), sub_ri(0, 48), cmp_ri(0, 9), jcc("a", "rt_s2n_cdone"), mov_ri(11, 10), imul_rr(8, 11), add_rr(8, 0), imul_rr(9, 11), add_ri(1, 1), add_ri(10, 1), jmp("rt_s2n_chunk"), label("rt_s2n_cdone"), mov_rr(1, 2), label("rt_s2n_capply"), shl_ri(1, 3), mov_mr(5, -48, 1), cmp_ri(10, 0), jcc("e", "rt_s2n_bdone"), shl_ri(8, 3), shl_ri(9, 3), sub_ri(4, 8), push(8), mov_rm(7, 5, -40), mov_rr(6, 9), call("rt_mul2"), pop(6), add_ri(4, 8), mov_rr(7, 0), call("rt_add2"), mov_mr(5, -40, 0), jmp("rt_s2n_bloop"), label("rt_s2n_bdone"), mov_rm(6, 5, -80), cmp_ri(6, 0), jcc("e", "rt_s2n_nounmap"), fun xa_rt_emit_s2n_mmap_clr_onto/1, mov_ri(0, 11), mov_rm(7, 5, -56), syscall(), label("rt_s2n_nounmap"), mov_rm(0, 5, -40), mov_rm(9, 5, -72), cmp_ri(9, 0), jcc("e", "rt_s2n_bret"), mov_rr(7, 0), call("rt_neg"), label("rt_s2n_bret"), 'xa-rt-epi-onto').

%% Emit rt_fx_chk2 and unchecked wrapping 61-bit fixnum arithmetic builtins (fx+, fx-, fx*, fx/, fxmod).
xa_rt_emit_fx_ops_onto(Acc) ->
    xa_asm(Acc, label("rt_fx_chk2"), mov_rr(0, 7), or_rr(0, 6), test_ri(0, 7), jcc("ne", "rt_err_not_num"), ret(), label("rt_b_fx_add"), call("rt_fx_chk2"), mov_rr(0, 7), add_rr(0, 6), ret(), label("rt_b_fx_sub"), call("rt_fx_chk2"), mov_rr(0, 7), sub_rr(0, 6), ret(), label("rt_b_fx_mul"), call("rt_fx_chk2"), mov_rr(0, 7), sar_ri(0, 3), imul_rr(0, 6), ret(), label("rt_b_fx_div"), call("rt_fx_chk2"), cmp_ri(6, 0), jcc("e", "rt_div_zero"), mov_rr(0, 7), sar_ri(0, 3), mov_rr(1, 6), sar_ri(1, 3), cqo(), idiv_r(1), cmp_ri(2, 0), jcc("e", "rt_fx_div_done"), xor_rr(2, 1), cmp_ri(2, 0), jcc("ge", "rt_fx_div_done"), sub_ri(0, 1), label("rt_fx_div_done"), shl_ri(0, 3), ret(), label("rt_b_fx_mod"), call("rt_fx_chk2"), cmp_ri(6, 0), jcc("e", "rt_div_zero"), mov_rr(0, 7), sar_ri(0, 3), mov_rr(1, 6), sar_ri(1, 3), cqo(), idiv_r(1), cmp_ri(2, 0), jcc("e", "rt_fx_mod_done"), mov_rr(9, 2), xor_rr(9, 1), cmp_ri(9, 0), jcc("ge", "rt_fx_mod_done"), add_rr(2, 1), label("rt_fx_mod_done"), mov_rr(0, 2), shl_ri(0, 3), ret(), fun xa_rt_emit_fx_cmp_bits_onto/1).

%% Emit 61-bit fixnum relational comparisons (fx<..fx=) and bitwise/shift ops (fxand, fxor, fxxor, fxshl, fxshr).
xa_rt_emit_fx_cmp_bits_onto(Acc) ->
    xa_asm(Acc, label("rt_b_fx_lt"), call("rt_fx_chk2"), cmp_rr(7, 6), jcc("l", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_gt"), call("rt_fx_chk2"), cmp_rr(7, 6), jcc("g", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_le"), call("rt_fx_chk2"), cmp_rr(7, 6), jcc("le", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_ge"), call("rt_fx_chk2"), cmp_rr(7, 6), jcc("ge", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fx_eq"), call("rt_fx_chk2"), cmp_rr(7, 6), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_fxand"), call("rt_fx_chk2"), mov_rr(0, 7), and_rr(0, 6), ret(), label("rt_b_fxor"), call("rt_fx_chk2"), mov_rr(0, 7), or_rr(0, 6), ret(), label("rt_b_fxxor"), call("rt_fx_chk2"), mov_rr(0, 7), xor_rr(0, 6), ret(), label("rt_b_fxshl"), call("rt_fx_chk2"), mov_rr(1, 6), sar_ri(1, 3), mov_rr(0, 7), shl_rcl(0), ret(), label("rt_b_fxshr"), call("rt_fx_chk2"), mov_rr(0, 7), sar_ri(0, 3), mov_rr(1, 6), sar_ri(1, 3), sar_rcl(0), shl_ri(0, 3), ret()).

%% Emit numeric error stubs and rt_f64_box: fast bump-allocate a 16-byte tag-5 boxed f64 (header 4312) with GC slow path.
xa_rt_emit_f64_box_unbox_onto(Acc) ->
    xa_asm(Acc, label("rt_err_f64_int"), lea_rip(7, "rt_msg_f64_int"), jmp("rt_fatal"), label("rt_err_not_num"), lea_rip(7, "rt_msg_not_num"), jmp("rt_fatal"), label("rt_f64_box"), mov_rr(0, 12), add_ri(0, 16), cmp_rr(0, 13), jcc("a", "rt_f64_box_slow"), mov_ri(1, 4312), mov_mr(12, 0, 1), movq_rx(2, 0), mov_mr(12, 8, 2), lea_rm(0, 12, 5), add_ri(12, 16), ret(), label("rt_f64_box_slow"), xa_rt_pro_with(3, 16), movq_rx(0, 0), mov_mr(5, -40, 0), mov_ri(7, 16), call("rt_alloc"), mov_ri(1, 4312), mov_mr(0, 0, 1), mov_rm(2, 5, -40), mov_mr(0, 8, 2), add_ri(0, 5), 'xa-rt-epi-onto', fun xa_rt_emit_f64_unbox_onto/1).

%% Emit rt_f64_unbox: extract xmm0 from boxed f64, fixnum, or correctly round-to-nearest-even BigInt (overflowing to +-inf).
xa_rt_emit_f64_unbox_onto(Acc) ->
    xa_asm(Acc, label("rt_f64_unbox"), test_ri(7, 7), jcc("e", "rt_f64_ub_fix"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_f64_ub_big"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("ne", "rt_err_not_num"), mov_rm(0, 7, 3), movq_xr(0, 0), ret(), label("rt_f64_ub_fix"), mov_rr(0, 7), sar_ri(0, 3), cvtsi2sd_xr(0, 0), ret(), label("rt_f64_ub_big"), cmp_ri(0, 6), jcc("ne", "rt_err_not_num"), push(11), xor_rr(11, 11), jmp("rt_num_ub_big"), label("rt_f32_ub_big"), push(11), mov_ri(11, 1), label("rt_num_ub_big"), push(2), push(3), push(9), push(10), mov_rm(1, 7, 10), lea_rm(8, 7, 18), xor_rr(10, 10), label("rt_f64_ub_strip"), cmp_ri(1, 0), jcc("le", "rt_f64_ub_zero"), sub_ri(1, 1), mov_rx32(0, 8, 1), test_rr(0, 0), jcc("e", "rt_f64_ub_strip"), mov_rr(9, 1), mov_rr(2, 0), shl_ri(2, 32), xor_rr(3, 3), cmp_ri(9, 1), jcc("l", "rt_f64_ub_nob"), mov_rr(1, 9), sub_ri(1, 1), mov_rx32(0, 8, 1), or_rr(2, 0), cmp_ri(9, 2), jcc("l", "rt_f64_ub_nob"), mov_rr(1, 9), sub_ri(1, 2), mov_rx32(3, 8, 1), label("rt_f64_ub_stk"), cmp_ri(1, 0), jcc("le", "rt_f64_ub_nob"), sub_ri(1, 1), mov_rx32(0, 8, 1), or_rr(10, 0), jmp("rt_f64_ub_stk"), label("rt_f64_ub_nob"), xor_rr(1, 1), label("rt_f64_ub_norm"), test_rr(2, 2), jcc("l", "rt_f64_ub_normd"), shl_ri(2, 1), add_ri(1, 1), jmp("rt_f64_ub_norm"), label("rt_f64_ub_normd"), shl_rcl(3), mov_rr(0, 3), shr_ri(0, 32), or_rr(2, 0), mov_rr(0, 3), shl_ri(0, 32), or_rr(10, 0), shl_ri(9, 5), add_ri(9, 31), sub_rr(9, 1), mov_rr(0, 2), shr_ri(0, 11), mov_rr(3, 2), and_ri(3, 2047), test_ri(11, 1), jcc("ne", "rt_f32_ub_odd"), mov_rr(1, 3), and_ri(1, 1023), or_rr(1, 10), shr_ri(3, 10), test_rr(3, 3), jcc("e", "rt_f64_ub_nornd"), test_rr(1, 1), jcc("ne", "rt_f64_ub_up"), test_ri(0, 1), jcc("e", "rt_f64_ub_nornd"), label("rt_f64_ub_up"), add_ri(0, 1), mov_rr(1, 0), shr_ri(1, 53), test_rr(1, 1), jcc("e", "rt_f64_ub_nornd"), shr_ri(0, 1), add_ri(9, 1), jmp("rt_f64_ub_nornd"), label("rt_f32_ub_odd"), or_rr(3, 10), jcc("e", "rt_f64_ub_nornd"), or_ri(0, 1), label("rt_f64_ub_nornd"), add_ri(9, 1023), cmp_ri(9, 2047), jcc("ge", "rt_f64_ub_inf"), shl_ri(0, 12), shr_ri(0, 12), shl_ri(9, 52), or_rr(0, 9), jmp("rt_f64_ub_sgn"), label("rt_f64_ub_inf"), mov_ri(0, 9218868437227405312), jmp("rt_f64_ub_sgn"), label("rt_f64_ub_zero"), xor_rr(0, 0), label("rt_f64_ub_sgn"), mov_rm(2, 7, 2), cmp_ri(2, 0), jcc("ge", "rt_f64_ub_bret"), mov_ri(2, -9223372036854775808), xor_rr(0, 2), label("rt_f64_ub_bret"), movq_xr(0, 0), test_ri(11, 1), pop(10), pop(9), pop(3), pop(2), pop(11), jcc("ne", "rt_v2f32_narrow"), ret(), fun xa_rt_emit_f64_unbox2_pow10_onto/1).

%% Emit rt_f64_unbox2 (unbox two args into xmm0/xmm1) and rt_f64_pow10 (binary exponentiation of 10^r11 in xmm1).
xa_rt_emit_f64_unbox2_pow10_onto(Acc) ->
    xa_asm(Acc, label("rt_f64_unbox2"), mov_rr(10, 7), mov_rr(7, 6), call("rt_f64_unbox"), movq_rx(0, 0), movq_xr(1, 0), mov_rr(7, 10), jmp("rt_f64_unbox"), label("rt_f64_pow10"), mov_ri(0, 4607182418800017408), movq_xr(1, 0), mov_ri(0, 4621819117588971520), movq_xr(2, 0), label("rt_f64_p10_loop"), test_ri(11, 1), jcc("e", "rt_f64_p10_even"), mulsd_xx(1, 2), label("rt_f64_p10_even"), shr_ri(11, 1), cmp_ri(11, 0), jcc("e", "rt_f64_p10_done"), mulsd_xx(2, 2), jmp("rt_f64_p10_loop"), label("rt_f64_p10_done"), ret()).

%% Distinguish true -2^63 (0xC3E0000000000000) from cvttsd2si overflow sentinel 0x8000000000000000.
xa_rt_emit_f64_i64min_chk_onto(Acc) ->
    xa_asm(Acc, jcc("ne", "rt_i64_to_val"), movq_rx(1, 0), mov_ri(2, 50144), shl_ri(2, 48), cmp_rr(1, 2), jcc("ne", "rt_err_f64_int")).

%% Emit f64p, f64->int (rejecting NaN/Inf/out-of-i64), and SSE2 arithmetic/comparison builtins (f64+, f64-, f64*, f64/, f64sqrt, f64<, f64>, f64=).
xa_rt_emit_f64_arith_cmp_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64p"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_ret_nil"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_to_int"), call("rt_f64_unbox"), label("rt_f64_xmm0_to_int"), movq_rx(1, 0), shr_ri(1, 52), and_ri(1, 2047), cmp_ri(1, 2047), jcc("e", "rt_err_f64_int"), cvttsd2si_rx(7, 0), mov_ri(1, 1), shl_ri(1, 63), cmp_rr(7, 1), fun xa_rt_emit_f64_i64min_chk_onto/1, jmp("rt_i64_to_val"), label("rt_b_f64_add"), call("rt_f64_unbox2"), addsd_xx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_sub"), call("rt_f64_unbox2"), subsd_xx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_mul"), call("rt_f64_unbox2"), mulsd_xx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_div"), call("rt_f64_unbox2"), divsd_xx(0, 1), jmp("rt_f64_box"), label("rt_b_f64_sqrt"), call("rt_f64_unbox"), sqrtsd_xx(0, 0), jmp("rt_f64_box"), label("rt_b_f64_lt"), call("rt_f64_unbox2"), ucomisd_xx(1, 0), jcc("a", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_gt"), call("rt_f64_unbox2"), ucomisd_xx(0, 1), jcc("a", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_f64_eq"), call("rt_f64_unbox2"), ucomisd_xx(0, 1), jcc("b", "rt_ret_nil"), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), fun xa_rt_emit_f64_dyn_onto/1).

%% Emit rt_b_f64: coerce boxed f64, fixnum, BigInt, or decimal string into a boxed IEEE-754 f64.
xa_rt_emit_f64_ctor_onto(Acc) ->
    xa_asm(Acc, label("rt_b_f64"), test_ri(7, 7), jcc("e", "rt_f64_from_fix"), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 5), jcc("ne", "rt_f64_chk_str"), mov_rm(0, 7, -5), and_ri(0, 248), cmp_ri(0, 216), jcc("ne", "rt_err_not_num"), mov_rr(0, 7), ret(), label("rt_f64_from_fix"), mov_rr(0, 7), sar_ri(0, 3), cvtsi2sd_xr(0, 0), jmp("rt_f64_box"), label("rt_f64_chk_str"), cmp_ri(0, 6), jcc("e", "rt_f64_from_big"), cmp_ri(0, 2), jcc("ne", "rt_err_not_num"), jmp("rt_f64_parse_str"), label("rt_f64_from_big"), call("rt_f64_unbox"), jmp("rt_f64_box"), fun xa_rt_emit_f64_parse_str_onto/1).

%% Emit rt_f64_parse_str: strip leading whitespace and capture optional +/- sign into r9 bit 0.
xa_rt_emit_f64_parse_str_onto(Acc) ->
    xa_asm(Acc, label("rt_f64_parse_str"), mov_rm(6, 7, 6), lea_rm(7, 7, 14), mov_ri(1, 0), mov_ri(9, 0), label("rt_f64p_ws"), cmp_rr(1, 6), jcc("ge", "rt_f64p_zero"), movzx_rx8(0, 7, 1), cmp_ri(0, 32), jcc("e", "rt_f64p_ws_nxt"), cmp_ri(0, 10), jcc("e", "rt_f64p_ws_nxt"), cmp_ri(0, 9), jcc("e", "rt_f64p_ws_nxt"), cmp_ri(0, 13), jcc("ne", "rt_f64p_sign"), label("rt_f64p_ws_nxt"), add_ri(1, 1), jmp("rt_f64p_ws"), label("rt_f64p_sign"), cmp_rr(1, 6), jcc("ge", "rt_f64p_zero"), movzx_rx8(0, 7, 1), cmp_ri(0, 45), jcc("ne", "rt_f64p_plus"), mov_ri(9, 1), add_ri(1, 1), jmp("rt_f64p_special"), label("rt_f64p_plus"), cmp_ri(0, 43), jcc("ne", "rt_f64p_special"), add_ri(1, 1), fun xa_rt_emit_f64_parse_special_onto/1).

%% Recognize case-insensitive 'nan' and 'inf' prefixes during string-to-f64 parsing.
xa_rt_emit_f64_parse_special_onto(Acc) ->
    xa_asm(Acc, label("rt_f64p_special"), mov_rr(2, 6), sub_rr(2, 1), cmp_ri(2, 3), jcc("l", "rt_f64p_digits"), movzx_rx8(0, 7, 1), or_ri(0, 32), cmp_ri(0, 105), jcc("e", "rt_f64p_chkinf"), cmp_ri(0, 110), jcc("ne", "rt_f64p_digits"), mov_rr(2, 1), add_ri(2, 1), movzx_rx8(0, 7, 2), or_ri(0, 32), cmp_ri(0, 97), jcc("ne", "rt_f64p_digits"), add_ri(2, 1), movzx_rx8(0, 7, 2), or_ri(0, 32), cmp_ri(0, 110), jcc("ne", "rt_f64p_digits"), mov_ri(0, 9221120237041090560), movq_xr(0, 0), jmp("rt_f64_box"), label("rt_f64p_chkinf"), mov_rr(2, 1), add_ri(2, 1), movzx_rx8(0, 7, 2), or_ri(0, 32), cmp_ri(0, 110), jcc("ne", "rt_f64p_digits"), add_ri(2, 1), movzx_rx8(0, 7, 2), or_ri(0, 32), cmp_ri(0, 102), jcc("ne", "rt_f64p_digits"), mov_ri(0, 9218868437227405312), movq_xr(0, 0), jmp("rt_f64p_apply_sign"), fun xa_rt_emit_f64_parse_digits_onto/1).

%% Scan integer and fractional decimal digits into an 18-digit significand (r8) and base-10 exponent (r11).
xa_rt_emit_f64_parse_digits_onto(Acc) ->
    xa_asm(Acc, label("rt_f64p_digits"), mov_ri(8, 0), mov_ri(10, 0), mov_ri(11, 0), label("rt_f64p_int_loop"), cmp_rr(1, 6), jcc("ge", "rt_f64p_chk_exp"), movzx_rx8(0, 7, 1), sub_ri(0, 48), cmp_ri(0, 9), jcc("a", "rt_f64p_chk_dot"), or_ri(9, 4), cmp_ri(10, 0), jcc("ne", "rt_f64p_int_add"), cmp_ri(0, 0), jcc("e", "rt_f64p_int_nxt"), label("rt_f64p_int_add"), cmp_ri(10, 18), jcc("ge", "rt_f64p_int_ovf"), imul_rri(8, 8, 10), add_rr(8, 0), add_ri(10, 1), jmp("rt_f64p_int_nxt"), label("rt_f64p_int_ovf"), add_ri(11, 1), label("rt_f64p_int_nxt"), add_ri(1, 1), jmp("rt_f64p_int_loop"), label("rt_f64p_chk_dot"), movzx_rx8(0, 7, 1), cmp_ri(0, 46), jcc("ne", "rt_f64p_chk_exp"), add_ri(1, 1), label("rt_f64p_frac_loop"), cmp_rr(1, 6), jcc("ge", "rt_f64p_chk_exp"), movzx_rx8(0, 7, 1), sub_ri(0, 48), cmp_ri(0, 9), jcc("a", "rt_f64p_chk_exp"), or_ri(9, 4), cmp_ri(10, 0), jcc("ne", "rt_f64p_frac_add"), cmp_ri(0, 0), jcc("ne", "rt_f64p_frac_add"), sub_ri(11, 1), jmp("rt_f64p_frac_nxt"), label("rt_f64p_frac_add"), cmp_ri(10, 18), jcc("ge", "rt_f64p_frac_nxt"), imul_rri(8, 8, 10), add_rr(8, 0), add_ri(10, 1), sub_ri(11, 1), label("rt_f64p_frac_nxt"), add_ri(1, 1), jmp("rt_f64p_frac_loop"), fun xa_rt_emit_f64_parse_exp_onto/1).

%% Record the significand width once, then parse the optional scientific-notation exponent into r11.
xa_rt_emit_f64_parse_exp_onto(Acc) ->
    xa_asm(Acc, label("rt_f64p_chk_exp"), cmp_ri(10, 16), jcc("l", "rt_f64p_width_done"), or_ri(9, 2), label("rt_f64p_width_done"), cmp_rr(1, 6), jcc("ge", "rt_f64p_build"), movzx_rx8(0, 7, 1), cmp_ri(0, 101), jcc("e", "rt_f64p_exp_go"), cmp_ri(0, 69), jcc("ne", "rt_f64p_build"), label("rt_f64p_exp_go"), add_ri(1, 1), mov_ri(10, 0), mov_ri(2, 0), cmp_rr(1, 6), jcc("ge", "rt_f64p_build"), movzx_rx8(0, 7, 1), cmp_ri(0, 45), jcc("ne", "rt_f64p_eplus"), mov_ri(10, 1), add_ri(1, 1), jmp("rt_f64p_eloop"), label("rt_f64p_eplus"), cmp_ri(0, 43), jcc("ne", "rt_f64p_eloop"), add_ri(1, 1), label("rt_f64p_eloop"), cmp_rr(1, 6), jcc("ge", "rt_f64p_edone"), movzx_rx8(0, 7, 1), sub_ri(0, 48), cmp_ri(0, 9), jcc("a", "rt_f64p_edone"), cmp_ri(2, 10000), jcc("l", "rt_f64p_eacc"), or_ri(9, 2), jmp("rt_f64p_enxt"), label("rt_f64p_eacc"), imul_rri(2, 2, 10), add_rr(2, 0), label("rt_f64p_enxt"), add_ri(1, 1), jmp("rt_f64p_eloop"), label("rt_f64p_edone"), cmp_ri(10, 0), jcc("e", "rt_f64p_eadd"), neg_r(2), label("rt_f64p_eadd"), add_rr(11, 2), fun xa_rt_emit_f64_parse_build_onto/1).

%% Convert parsed decimal mantissa/exponent via fast exact double scaling (or route to Eisel-Lemire/bignum slow path) and apply sign.
xa_rt_emit_f64_parse_build_onto(Acc) ->
    xa_asm(Acc, label("rt_f64p_build"), cmp_ri(8, 0), jcc("e", "rt_f64p_mzero"), fun xa_rt_f64p_slowchk/1, cvtsi2sd_xr(0, 8), cmp_ri(11, 0), jcc("e", "rt_f64p_apply_sign"), jcc("l", "rt_f64p_neg_exp"), cmp_ri(11, 308), jcc("g", "rt_f64p_ovf_inf"), call("rt_f64_pow10"), mulsd_xx(0, 1), jmp("rt_f64p_apply_sign"), label("rt_f64p_ovf_inf"), mov_ri(0, 9218868437227405312), movq_xr(0, 0), jmp("rt_f64p_apply_sign"), label("rt_f64p_neg_exp"), neg_r(11), cmp_ri(11, 343), jcc("g", "rt_f64p_zero"), cmp_ri(11, 308), jcc("le", "rt_f64p_ndiv"), mov_ri(0, 6103021453049119613), movq_xr(2, 0), divsd_xx(0, 2), sub_ri(11, 100), label("rt_f64p_ndiv"), call("rt_f64_pow10"), divsd_xx(0, 1), jmp("rt_f64p_apply_sign"), label("rt_f64p_mzero"), test_ri(9, 4), jcc("ne", "rt_f64p_zero"), and_ri(9, -2), label("rt_f64p_zero"), mov_ri(0, 0), movq_xr(0, 0), label("rt_f64p_apply_sign"), test_ri(9, 1), jcc("e", "rt_f64p_box_ret"), movq_rx(0, 0), mov_ri(2, -9223372036854775808), xor_rr(0, 2), movq_xr(0, 0), label("rt_f64p_box_ret"), jmp("rt_f64_box")).

%% Branch to rt_f64p_slow whenever >15 significant digits or |exponent| > 22 exceeds single-rounding f64 fast-path exactness.
xa_rt_f64p_slowchk(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_op2("test-ri", 9, 2, _Th1),
    _Th3 = xa_op2("jcc", "ne", "rt_f64p_slow", _Th2),
    _Th4 = xa_op2("cmp-ri", 11, 22, _Th3),
    _Th5 = xa_op2("jcc", "g", "rt_f64p_slow", _Th4),
    _Th6 = xa_op2("cmp-ri", 11, -22, _Th5),
    xa_op2("jcc", "l", "rt_f64p_slow", _Th6).

%% Normalize and append a literal list of mnemonic-head IR instructions onto a reverse accumulator.
xa_rt_emit_insts_onto(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            xa_rt_emit_insts_onto(al_cdr(Insts), [[xa_op_id(al_car(Ins)) | al_cdr(Ins)] | Acc])
    end.

%% Native f64 text conversion (no bignums, bounded work).
%%  f64->str / str / print of a number: every fixnum, BigInt and f64 goes through rt_b_f64_to_str, which unboxes the
%%  value (non-numbers raise there), prints nan / inf / -inf / 0.0 / -0.0 directly and hands every other finite value to
%%  rt_ryu: Ulf Adams' Ryu (shortest round-trip digits, closest to the true value, ties to even) with the 125-bit
%%  POW5_SPLIT / POW5_INV_SPLIT tables (rebuilt per use from 26-spaced base entries plus 2-bit corrections, ry_ent), laid out as positional "123.5" / "0.0001" when 1e-4 <= |x| < 1e15 and as
%%  "d.ddde+X" / "d.ddde-X" otherwise (an integral value keeps a ".0").
%%  (f64 "...") slow path (more than 15 significant digits or |exponent| > 22): rt_el_scan re-reads the text and runs
%%  Eisel-Lemire with the same tables (their 125-bit entries widened to 128 bits; answers within 16 ulps of the 128-bit
%%  product of a rounding boundary, subnormals and no-digit strings are not trusted). Whatever it cannot decide goes to
%%  the exact correctly-rounded bignum parser xa-std-f64-parse (hook xfn___xa_f64_parse).
xa_rt_emit_f64_to_str_onto(Acc) ->
    xa_asm(Acc, label("rt_f64p_slow"), lea_rm(7, 7, -14), xa_rt_pro_with(3, 224), xa_rt_emit_insts_onto(xa_rt_f64slow_insts()), xa_sys_emit_group("f64-el"), label("rt_f64_to_str_raw"), xa_rt_pro_with(3, 464), call("rt_sandbox_tick"), jmp("rt_f64s_from_xmm0"), label("rt_b_f64_to_str"), xa_rt_pro_with(3, 464), xa_rt_emit_insts_onto(xa_rt_f64s_insts()), xa_sys_emit_group("f64-ryu")).

%% Emit the compressed 125-bit POW5_SPLIT/POW5_INV_SPLIT base and 2-bit correction tables into .data for Ryu and Eisel-Lemire.
xa_rt_emit_ryu_data_onto(Acc) ->
    xa_asm(Acc, align8(), label("rt_ryu_bsp"), xa_rt_act_emit_quads_onto(xa_rt_ryu_bsp_list()), label("rt_ryu_binv"), xa_rt_act_emit_quads_onto(xa_rt_ryu_binv_list()), label("rt_ryu_csp"), xa_rt_act_emit_quads_onto(xa_rt_ryu_csp_list()), label("rt_ryu_cinv"), xa_rt_act_emit_quads_onto(xa_rt_ryu_cinv_list())).

%% f64->str entry.
xa_rt_f64s_insts() ->
    [["label", "rt_f64s_main"], ["call", "rt_sandbox_tick"], ["call", "rt_f64_unbox"], ["label", "rt_f64s_from_xmm0"], ["movq-rx", 0, 0], ["mov-rr", 1, 0], ["shr-ri", 1, 63], ["mov-mr", 5, -40, 1], ["mov-ri", 2, 9223372036854775807], ["and-rr", 0, 2], ["mov-ri", 2, 9218868437227405312], ["cmp-rr", 0, 2], ["jcc", "a", "rf_nan"], ["lea-rm", 8, 5, -128], ["mov-rm", 1, 5, -40], ["test-rr", 1, 1], ["jcc", "e", "rf_pos"], ["mov-ri", 2, 45], ["mov-mr8", 8, 0, 2], ["add-ri", 8, 1], ["label", "rf_pos"], ["mov-ri", 2, 9218868437227405312], ["cmp-rr", 0, 2], ["jcc", "e", "rf_inf"], ["test-rr", 0, 0], ["jcc", "e", "rf_zero"], ["mov-rr", 7, 0], ["call", "rt_ryu"], ["label", "rf_fin"], ["lea-rm", 7, 5, -128], ["mov-rr", 6, 8], ["sub-rr", 6, 7], ["call", "rt_str_from_buf"], ["mov-rm", 15, 5, -32], ["mov-rm", 14, 5, -24], ["mov-rm", 3, 5, -16], ["mov-rr", 4, 5], ["pop", 5], ["ret"], ["label", "rf_nan"], ["lea-rm", 8, 5, -128], ["mov-ri", 0, 110], ["mov-mr8", 8, 0, 0], ["mov-ri", 0, 97], ["mov-mr8", 8, 1, 0], ["mov-ri", 0, 110], ["mov-mr8", 8, 2, 0], ["add-ri", 8, 3], ["jmp", "rf_fin"], ["label", "rf_inf"], ["mov-ri", 0, 105], ["mov-mr8", 8, 0, 0], ["mov-ri", 0, 110], ["mov-mr8", 8, 1, 0], ["mov-ri", 0, 102], ["mov-mr8", 8, 2, 0], ["add-ri", 8, 3], ["jmp", "rf_fin"], ["label", "rf_zero"], ["mov-ri", 0, 48], ["mov-mr8", 8, 0, 0], ["mov-ri", 0, 46], ["mov-mr8", 8, 1, 0], ["mov-ri", 0, 48], ["mov-mr8", 8, 2, 0], ["add-ri", 8, 3], ["jmp", "rf_fin"]].

%% f64 parse slow path.
xa_rt_f64slow_insts() ->
    [["label", "rt_f64p_slow2"], ["mov-mr", 5, -40, 7], ["call", "rt_el_scan"], ["cmp-ri", 0, -1], ["jcc", "e", "rf_slowfb"], ["movq-xr", 0, 0], ["mov-rm", 15, 5, -32], ["mov-rm", 14, 5, -24], ["mov-rm", 3, 5, -16], ["mov-rr", 4, 5], ["pop", 5], ["jmp", "rt_f64_box"], ["label", "rf_slowfb"], ["mov-rm", 7, 5, -40], ["mov-rm", 15, 5, -32], ["mov-rm", 14, 5, -24], ["mov-rm", 3, 5, -16], ["mov-rr", 4, 5], ["pop", 5], ["jmp", "xfn___xa_f64_parse"]].

%% 26-spaced 125-bit base table entries for POW5_SPLIT (5^i scaled to 125 bits) shared by Ryu and Eisel-Lemire.
xa_rt_ryu_bsp_list() ->
    [0, 1152921504606846976, 0, 1490116119384765625, 1032610780636961552, 1925929944387235853, 7910200175544436838, 1244603055572228341, 16941905809032713930, 1608611746708759036, 13024893955298202172, 2079081953128979843, 6607496772837067824, 1343575221513417750, 17332926989895652603, 1736530273035216783, 13037379183483547984, 2244412773384604712, 1605989338741628675, 1450417759929778918, 9630225068416591280, 1874621017369538693, 665883850346957067, 1211445438634777304, 14931890668723713708, 1565756531257009982].

%% 26-spaced 125-bit base table entries for POW5_INV_SPLIT (ceil(2^(pow5bits(i)+124)/5^i)) for Ryu and Eisel-Lemire.
xa_rt_ryu_binv_list() ->
    [1, 2305843009213693952, 5955668970331000884, 1784059615882449851, 8982663654677661702, 1380349269358112757, 7286864317269821294, 2135987035920910082, 7005857020398200553, 1652639921975621497, 17965325103354776697, 1278668206209430417, 8928596168509315048, 1978643211784836272, 10075671573058298858, 1530901034580419511, 597001226353042382, 1184477304306571148, 1527430471115325346, 1832889850782397517, 12533209867169019542, 1418129833677084982, 5577825024675947042, 2194449627517475473, 11006974540203867551, 1697873161311732311, 10313493231639821582, 1313665730009899186, 12701016819766672773, 2032799256770390445].

%% Packed 2-bit per-step rounding correction words used by ry_ent to reconstruct all 326 POW5_SPLIT entries on demand.
xa_rt_ryu_csp_list() ->
    [0, 0, 6442779239488946176, 6220972010396472661, 4635703820235900164, 4922510535042617669, 4611756388334785872, 6149196236022088768, 4617668810500292677, 5854773340573897045, 261].

%% Packed 2-bit per-step rounding correction words used by ry_ent to reconstruct all 343 POW5_INV_SPLIT entries on demand.
xa_rt_ryu_cinv_list() ->
    [289731507291178324, 18018882724040704, 4689748411610628096, 281767034487892, 4899916674825715712, 6148821228368249936, 4611756388537161044, 286972551626753, 384307163839943697, 4612811919680673024, 84148496].

%% Emit the complete IEEE-754 f64 runtime subsystem: boxing, unboxing, arithmetic, constructors, Eisel-Lemire, and Ryu formatting.
xa_rt_emit_f64_ops_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_f64_box_unbox_onto(_Th1),
    _Th3 = xa_rt_emit_f64_arith_cmp_onto(_Th2),
    _Th4 = xa_rt_emit_f64_ctor_onto(_Th3),
    xa_rt_emit_f64_to_str_onto(_Th4).

%% Generate a tagged-integer range-checked converter (fixnum fast path + BigInt slow path) for packed typed vectors.
xa_rt_emit_val_to_int_range_onto(Flbl, SlowLbl, ChkLbl, Lo, Hi, Msg, Acc) ->
    xa_asm(Acc, label(Flbl), test_ri(7, 7), jcc("ne", SlowLbl), mov_rr(0, 7), sar_ri(0, 3), label(ChkLbl), cmp_ri(0, Lo), jcc("l", (Flbl ++ "_rng")), cmp_ri(0, Hi), jcc("g", (Flbl ++ "_rng")), ret(), label((Flbl ++ "_rng")), lea_rip(7, Msg), jmp("rt_fatal"), label(SlowLbl), mov_rr(0, 7), and_ri(0, 7), cmp_ri(0, 6), jcc("e", (Flbl ++ "_rng")), jmp("rt_err_not_num")).

%% Emits packed f32 conversion, jamming lost integer bits into an odd f64 significand before narrowing.
xa_rt_emit_val_to_f32_onto(Acc) ->
    xa_asm(Acc, label("rt_val_to_f32_bits"), mov_rr(0, 7), and_ri(0, 7), jcc("e", "rt_v2f32_fix"), cmp_ri(0, 6), jcc("e", "rt_f32_ub_big"), sub_ri(4, 8), call("rt_f64_unbox"), add_ri(4, 8), label("rt_v2f32_narrow"), cvtsd2ss_xx(0, 0), movq_rx(0, 0), shl_ri(0, 32), shr_ri(0, 32), ret(), label("rt_v2f32_fix"), mov_rr(0, 7), sar_ri(0, 3), mov_rr(1, 0), sar_ri(1, 53), cmp_ri(1, -1), jcc("l", "rt_v2f32_fix_odd"), cmp_ri(1, 0), jcc("g", "rt_v2f32_fix_odd"), cvtsi2sd_xr(0, 0), jmp("rt_v2f32_narrow"), label("rt_v2f32_fix_odd"), mov_rr(1, 0), sar_ri(0, 8), test_ri(1, 255), jcc("e", "rt_v2f32_fix_scale"), or_ri(0, 1), label("rt_v2f32_fix_scale"), shl_ri(0, 8), cvtsi2sd_xr(0, 0), jmp("rt_v2f32_narrow")).

%% Emit packed-vector element converters rt_val_to_f32_bits, rt_val_to_i32, and rt_val_to_u8.
xa_rt_emit_pvec_conv_onto(Acc) ->
    xa_asm(Acc, fun xa_rt_emit_val_to_f32_onto/1, xa_rt_emit_val_to_int_range_onto("rt_val_to_i32", "rt_v2i32_slow", "rt_v2i32_chk", -2147483648, 2147483647, "rt_msg_i32_rng"), xa_rt_emit_val_to_int_range_onto("rt_val_to_u8", "rt_v2u8_slow", "rt_v2u8_chk", 0, 255, "rt_msg_u8_rng")).

%% Top-level emitter assembling all numeric runtime routines (BigInt, fixnum, fx*, f64, Ryu/Eisel-Lemire, pvec conversions).
xa_rt_emit_num_all_onto(Acc) ->
    _Th1 = Acc,
    _Th2 = xa_rt_emit_big_alloc_onto(_Th1),
    _Th3 = xa_rt_emit_big_norm_onto(_Th2),
    _Th4 = xa_rt_emit_fix_to_big_onto(_Th3),
    _Th5 = xa_rt_emit_num_cmp_onto(_Th4),
    _Th6 = xa_rt_emit_big_addsub_abs_onto(_Th5),
    _Th7 = xa_rt_emit_neg_add_sub_onto(_Th6),
    _Th8 = xa_rt_emit_mul2_onto(_Th7),
    _Th9 = xa_rt_emit_divmod_fast_onto(_Th8),
    _Th10 = xa_rt_emit_variadic_arith_onto(_Th9),
    _Th11 = xa_rt_emit_num_to_str_onto(_Th10),
    _Th12 = xa_rt_emit_str_to_num_onto(_Th11),
    _Th13 = xa_rt_emit_fx_ops_onto(_Th12),
    _Th14 = xa_rt_emit_f64_ops_onto(_Th13),
    xa_rt_emit_pvec_conv_onto(_Th14).

%% Register-contract wrappers for the dynamic boxed-f64 slow paths of the generic numeric helpers.
%% rt_cmp preserves rdi/rsi/r8..r11 and xmm0..3 (O1 branch codegen keeps operands in r8..r11); rt_add2/sub2/mul2/div2
%% preserve xmm0..3. The raw f64 helpers (rt_f64_unbox2, rt_f64_box, ...) clobber r8/r10/rcx/rdx/xmm0..3, so the
%% dynamic entries run them inside a frame that saves and restores exactly the registers the integer paths preserve.
%% Spill xmm0..xmm3 into the dynamic f64 wrapper frame so generic numeric calls preserve caller FP registers.
xa_rt_fw_save_xmm(Buf) ->
    xa_asm(Buf, movsd_mx(5, -40, 0), movsd_mx(5, -48, 1), movsd_mx(5, -56, 2), movsd_mx(5, -64, 3)).

%% Restore caller xmm0..xmm3 from the dynamic f64 wrapper frame before returning.
xa_rt_fw_rest_xmm(Buf) ->
    xa_asm(Buf, movsd_xm(0, 5, -40), movsd_xm(1, 5, -48), movsd_xm(2, 5, -56), movsd_xm(3, 5, -64)).

%% Generate an xmm0..3-preserving dynamic f64 arithmetic wrapper around a raw rt_b_f64_* routine.
xa_rt_fw_arith(Lbl, Target, Acc) ->
    xa_asm(Acc, label(Lbl), xa_rt_pro_with(3, 64), fun xa_rt_fw_save_xmm/1, call(Target), fun xa_rt_fw_rest_xmm/1, 'xa-rt-epi-onto').

%% Emit the register-preserving dynamic f64 wrappers (rt_fw_add/sub/mul/div/cmp) used by generic numeric slow paths.
xa_rt_emit_f64_wrap_onto(Acc) ->
    xa_asm(Acc, xa_rt_fw_arith("rt_fw_add", "rt_b_f64_add"), xa_rt_fw_arith("rt_fw_sub", "rt_b_f64_sub"), xa_rt_fw_arith("rt_fw_mul", "rt_b_f64_mul"), xa_rt_fw_arith("rt_fw_div", "rt_b_f64_div"), label("rt_fw_cmp"), xa_rt_pro_with(3, 64), fun xa_rt_fw_save_xmm/1, mov_mr(5, -72, 8), mov_mr(5, -80, 9), mov_mr(5, -88, 10), mov_mr(5, -96, 11), call("rt_cmp_f64"), mov_rm(8, 5, -72), mov_rm(9, 5, -80), mov_rm(10, 5, -88), mov_rm(11, 5, -96), fun xa_rt_fw_rest_xmm/1, 'xa-rt-epi-onto', 'xa-rt-emit-init-oom-onto').

%% Alien semantics helpers

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

