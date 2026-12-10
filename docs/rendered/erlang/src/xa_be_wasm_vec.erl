% [Alien pure view (erlang) | 172 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xa_be_wasm_vec_ready_p/0, xa_be_wasm_emit_fma/5, xa_be_wasm_emit_f16/5, xa_be_wasm_emit_vfma/4, xa_be_wasm_emit_vf16/5, xa_be_wasm_emit_vsdot/4, xa_be_wasm_sdot_fixture_bytes/1, xa_be_wasm_sdot_fixture_cli/0, xa_be_wasm_mem_plan/4, xa_be_wasm_init_heap_pages/1, xa_be_wasm_env_import_p/2, xa_be_wasm_scan_rec_body/5, xa_be_wasm_scan_recs/6, xa_be_wasm_split_data_blocks/6, xa_be_wasm_flatten_live_blks/3, xa_be_wasm_layout_data_shaken/5, xa_be_wasm_finish_funcs_live/8, xa_be_wasm_shake_user_lmod/6, xa_be_wasm_refine_caps_from_rt/3, xa_be_wasm_analyze_caps/5, xa_be_wasm_extra_roots/4, xa_be_wasm_gen_init_program_diet/3, xa_be_wasm_filter_present_forms/3, xa_be_wasm_rt_diet_overrides/2, xa_be_wasm_prune_fn/1, xa_be_wasm_build_trees/5, xa_be_wasm_tree_of/2, xa_be_wasm_push_alu/6, xa_be_wasm_push_cmp/6, xa_be_wasm_push_br_cond/5, xa_be_wasm_emit_tree/5, xa_be_wasm_peep_setget/2, xa_be_wasm_diet_stub_specs/0, xa_be_wasm_diet_stub_body/2, xa_be_wasm_divrem_norm/4, xa_be_wasm_divrem_diet/5, xa_be_wasm_emit_loadx_diet/4, xa_be_wasm_fcmp_diet/4, xa_be_wasm_emit_storex_diet/4, xa_be_wasm_w256_fn/2, xa_be_wasm_vpair_plan/7, xa_be_wasm_emit_vpair/5, xa_be_wasm_nloops/4, xa_be_wasm_emit_nloop_br/5, xa_be_wasm_emit_nloop_back/5, xa_be_wasm_w256_selftest/0, xa_be_wasm_w256_selftest_cli/0]).

%% Keep the scaffolding readiness query until all SIMD128 lowering has moved to this shard.
xa_be_wasm_vec_ready_p() ->
    nil.

%% Select the exact fused helper at the AIR precision; subtraction is a distinct operation, not a negation.
% local
xa_be_wasm_fma_helper(F32p, SubP) ->
    case al_truthy(SubP) of
        true -> case al_truthy(F32p) of
            true -> "rt_fmsub_soft_f32";
            false -> "rt_fmsub_soft_f64"
        end;
        false -> case al_truthy(F32p) of
            true -> "rt_fma_soft_f32";
            false -> "rt_fma_soft_f64"
        end
    end.

%% Lower scalar fused add or c - a*b without an intermediate floating-point operation or width change.
xa_be_wasm_emit_fma(Ins, SubP, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    F32p = (xa_be_wasm_tyname(xa_air_v_dst_type(D)) =:= "f32"),
    Vt = case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    R = xa_be_wasm_ops(xa_air_inst_args(Ins), [Vt, Vt, Vt], Fx, Mc, Acc),
    A = xa_obj_wasm_call(xa_be_wasm_fidx(xa_be_wasm_fma_helper(F32p, SubP), al_cdr(R)), al_car(R)),
    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), Vt, Fx, A), al_cdr(R)).

%% Map both FP16 shapes to the same exact bit-conversion ABI.
% local
xa_be_wasm_f16_helper(WidenP) ->
    case al_truthy(WidenP) of
        true -> "rt_f16_to_f32";
        false -> "rt_f32_to_f16"
    end.

%% Convert a raw half word or a binary32 value without routing through binary64.
xa_be_wasm_emit_f16(Ins, WidenP, Fx, Mc, Acc) ->
    D = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    R = xa_be_wasm_op(
        al_car(xa_air_inst_args(Ins)),
        case al_truthy(WidenP) of
            true -> 126;
            false -> 125
        end,
        nil,
        Fx,
        Mc,
        Acc
    ),
    A = xa_obj_wasm_call(xa_be_wasm_fidx(xa_be_wasm_f16_helper(WidenP), al_cdr(R)), al_car(R)),
    al_cons(xa_be_wasm_set(
    D,
    case al_truthy(WidenP) of
        true -> 125;
        false -> 126
    end,
    Fx,
    A
), al_cdr(R)).

%% Push one native-width lane without promoting f32 or altering its bit pattern.
% local
xa_be_wasm_lane(Op, Code, K, Fx, Mc, Acc) ->
    R = xa_be_wasm_op(Op, 123, nil, Fx, Mc, Acc),
    al_cons(xa_obj_wasm_simd_lane(Code, K, al_car(R)), al_cdr(R)).

%% Rebuild a fused float vector by applying the exact scalar helper independently to each lane.
% local
xa_be_wasm_vfma_lanes(Args, F32p, K, N, CallIdx, Fx, Mc, Acc) ->
    case (K >= N) of
        true -> al_cons(Acc, Mc);
        false ->
            Code = case al_truthy(F32p) of
                true -> 31;
                false -> 33
            end,
            Ra = xa_be_wasm_lane(al_nth(0, Args), Code, K, Fx, Mc, Acc),
            Rb = xa_be_wasm_lane(al_nth(1, Args), Code, K, Fx, al_cdr(Ra), al_car(Ra)),
            Rc = xa_be_wasm_lane(al_nth(2, Args), Code, K, Fx, al_cdr(Rb), al_car(Rb)),
            A = xa_obj_wasm_simd_lane(
                case al_truthy(F32p) of
                    true -> 32;
                    false -> 34
                end,
                K,
                xa_obj_wasm_call(CallIdx, al_car(Rc))
            ),
            xa_be_wasm_vfma_lanes(Args, F32p, al_wrap((K + 1)), N, CallIdx, Fx, al_cdr(Rc), A)
    end.

%% Lower integer v.fma lanes as a wrapping product and wrapping sum.
% local
xa_be_wasm_vfma_int(Args, Ety, Fx, Mc, Acc) ->
    A = al_nth(0, Args),
    B = al_nth(1, Args),
    R0 = case (Ety =:= "i8") of
        true -> xa_be_wasm_emit_v_i8mul(A, B, Fx, Mc, Acc);
        false -> xa_be_wasm_vpush2(A, B, xa_be_wasm_vbin_code("v.mul", Ety), Fx, Mc, Acc)
    end,
    R1 = xa_be_wasm_op(al_nth(2, Args), 123, nil, Fx, al_cdr(R0), al_car(R0)),
    al_cons(xa_obj_wasm_simd(xa_be_wasm_vbin_code("v.add", Ety), al_car(R1)), al_cdr(R1)).

%% Select lane-wise exact float fusion or the existing wrapping integer behavior for v.fma.
xa_be_wasm_emit_vfma(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    Vi = xa_be_wasm_vinfo(xa_be_wasm_vop_ty(al_car(Args), Fx)),
    Ety = al_car(Vi),
    R = case al_truthy(xa_be_wasm_vfl_p(Ety)) of
        true ->
            F32p = (Ety =:= "f32"),
            Idx = xa_be_wasm_fidx(xa_be_wasm_fma_helper(F32p, nil), Mc),
            R0 = xa_be_wasm_op(al_car(Args), 123, nil, Fx, Mc, Acc),
            xa_be_wasm_vfma_lanes(Args, F32p, 0, al_nth(1, Vi), Idx, Fx, al_cdr(R0), al_car(R0));
        false -> xa_be_wasm_vfma_int(Args, Ety, Fx, Mc, Acc)
    end,
    al_cons(xa_be_wasm_set(D, 123, Fx, al_car(R)), al_cdr(R)).

%% Widen four unsigned half-word patterns from the selected half of the source vector.
% local
xa_be_wasm_vf16_widen(Src, Base, K, Idx, Fx, Mc, Acc) ->
    case (K >= 4) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_lane(Src, 25, al_wrap((Base + K)), Fx, Mc, Acc),
            A = xa_obj_wasm_simd_lane(32, K, xa_obj_wasm_call(Idx, al_cons(173, al_car(R)))),
            xa_be_wasm_vf16_widen(Src, Base, al_wrap((K + 1)), Idx, Fx, al_cdr(R), A)
    end.

%% Round four binary32 lanes and insert the returned half words at the given result offset.
% local
xa_be_wasm_vf16_narrow(Src, Base, K, Idx, Fx, Mc, Acc) ->
    case (K >= 4) of
        true -> al_cons(Acc, Mc);
        false ->
            R = xa_be_wasm_lane(Src, 31, K, Fx, Mc, Acc),
            A = xa_obj_wasm_simd_lane(26, al_wrap((Base + K)), al_cons(167, xa_obj_wasm_call(Idx, al_car(R)))),
            xa_be_wasm_vf16_narrow(Src, Base, al_wrap((K + 1)), Idx, Fx, al_cdr(R), A)
    end.

%% Build the FP16 SIMD result entirely on the operand stack, without raw shadow-stack scratch.
xa_be_wasm_emit_vf16(Ins, WidenP, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    Idx = xa_be_wasm_fidx(xa_be_wasm_f16_helper(WidenP), Mc),
    A0 = xa_obj_wasm_simd_bytes(12, xa_be_wasm_vconst_rep(0, 8, 2, nil), Acc),
    R = case al_truthy(WidenP) of
        true ->
            xa_be_wasm_vf16_widen(
                al_car(Args),
                al_wrap((4 * xa_air_v_op_arg1(al_nth(1, Args)))),
                0,
                Idx,
                Fx,
                Mc,
                A0
            );
        false ->
            Lo = xa_be_wasm_vf16_narrow(al_car(Args), 0, 0, Idx, Fx, Mc, A0),
            xa_be_wasm_vf16_narrow(al_nth(1, Args), 4, 0, Idx, Fx, al_cdr(Lo), al_car(Lo))
    end,
    al_cons(xa_be_wasm_set(D, 123, Fx, al_car(R)), al_cdr(R)).

%% Push a signed byte dot's four pair sums from the selected half of both inputs.
% local
xa_be_wasm_sdot_byte_half(A, B, Extend, Fx, Mc, Acc) ->
    Ra = xa_be_wasm_op(A, 123, nil, Fx, Mc, Acc),
    Rb = xa_be_wasm_op(B, 123, nil, Fx, al_cdr(Ra), xa_obj_wasm_simd(Extend, al_car(Ra))),
    al_cons(xa_obj_wasm_simd(186, xa_obj_wasm_simd(Extend, al_car(Rb))), al_cdr(Rb)).

%% Combine the selected pair sums across both halves; recompute the dots to avoid scratch locals.
% local
xa_be_wasm_sdot_byte_shuffle(A, B, Mask, Fx, Mc, Acc) ->
    Lo = xa_be_wasm_sdot_byte_half(A, B, 135, Fx, Mc, Acc),
    Hi = xa_be_wasm_sdot_byte_half(A, B, 136, Fx, al_cdr(Lo), al_car(Lo)),
    al_cons(xa_obj_wasm_simd_bytes(13, Mask, al_car(Hi)), al_cdr(Hi)).

%% Lower signed dot and add the i32x4 accumulator with wrapping SIMD128 addition.
xa_be_wasm_emit_vsdot(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    A = al_nth(1, Args),
    B = al_nth(2, Args),
    D0 = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    Ety = al_car(xa_be_wasm_vinfo(xa_be_wasm_vop_ty(A, Fx))),
    R0 = xa_be_wasm_op(al_car(Args), 123, nil, Fx, Mc, Acc),
    R = case (Ety =:= "i16") of
        true -> xa_be_wasm_vpush2(A, B, 186, Fx, al_cdr(R0), al_car(R0));
        false ->
            Ev = xa_be_wasm_sdot_byte_shuffle(
                A,
                B,
                [0, 1, 2, 3, 8, 9, 10, 11, 16, 17, 18, 19, 24, 25, 26, 27],
                Fx,
                al_cdr(R0),
                al_car(R0)
            ),
            Od = xa_be_wasm_sdot_byte_shuffle(
                A,
                B,
                [4, 5, 6, 7, 12, 13, 14, 15, 20, 21, 22, 23, 28, 29, 30, 31],
                Fx,
                al_cdr(Ev),
                al_car(Ev)
            ),
            al_cons(xa_obj_wasm_simd(174, al_car(Od)), al_cdr(Od))
    end,
    al_cons(xa_be_wasm_set(D0, 123, Fx, xa_obj_wasm_simd(174, al_car(R))), al_cdr(R)).

%% Lower one zero-argument AIR-L SIMD test body with the ordinary function encoder and memory-check stub.
xa_be_wasm_sdot_fixture_bytes(Src) ->
    Parsed = xa_air_parse_str(Src),
    M = case al_truthy(xa_air_err_p(Parsed)) of
        true -> error(al_cdr(Parsed));
        false -> al_cdr(Parsed)
    end,
    Ok = xa_air_verify_mod_opts(M, true),
    Fns = case al_truthy(al_car(Ok)) of
        true -> xa_air_mod_funcs(M);
        false -> error(xa_air_drv_join_errs(al_nth(1, Ok), ""))
    end,
    Infos = al_put(al_put(al_put(#{}, "rt_wasm_oob_trap", [0]), "rt_wasm_stack_trap", [0]), "__wasm_chk16_off", [2]),
    Mc = al_put(al_put(#{}, "nogc", #{}), "fns", Infos),
    Chk = al_nth(1, xa_be_wasm_stub_body("__wasm_chk16_off", Mc)),
    xa_obj_wasm_emit(
        [
            al_cons(types, [[nil, [126]], [nil, nil], [[126, 126], [127]]]),
            al_cons(imports, [["host", "trap", 1], ["host", "unused", 1]]),
            [funcs | [[2, nil, lists:reverse(Chk)], xa_be_wasm_simd_fn(al_car(Fns), 0, 0, Mc)]],
            al_cons(memory, [19, 19]),
            al_cons(globals, xa_be_wasm_globals(1245184, 0, 0, Mc)),
            al_cons(exports, [["check", 0, 3], ["memory", 2, 0]])
        ]
    ).

%% Use the production shaker and emitter for raw SIMD tests that require exact runtime fallbacks.
% local
% !caps: (!io !try !jit)
xa_be_wasm_fpx_fixture_bytes(Src) ->
    Parsed = xa_air_parse_str(Src),
    Raw = case al_truthy(xa_air_err_p(Parsed)) of
        true -> error(al_cdr(Parsed));
        false -> al_cdr(Parsed)
    end,
    Verified = xa_air_m4b_require_verified(xa_air_verify_mod_opts(Raw, true)),
    Td = xa_tgt_lookup("wasm32-unknown-unknown"),
    P = xa_obj_prep_lmod(
        [['extern-c', dummy, "dummy", nil, '->', i64], [def, noop, nil, '!ffi', [dummy]]],
        Td,
        nil,
        "",
        nil,
        nil,
        "all",
        true,
        nil,
        nil,
        nil,
        nil
    ),
    Prepared = al_nth(1, P),
    M = xa_air_mk_mod(
        "fixture",
        xa_air_mod_data(Prepared),
        xa_append_fast(xa_air_mod_funcs(Raw), xa_air_mod_funcs(Prepared)),
        al_cons("privileged", xa_air_mod_attrs(Prepared))
    ),
    xa_be_wasm_compile_mod(
        al_nth(0, P),
        M,
        al_nth(2, P),
        al_nth(3, P),
        al_nth(4, P),
        nil,
        "",
        nil,
        al_nth(6, P),
        Td,
        65536
    ).

%% Write the signed-dot encoding fixture or a full-runtime FP regression fixture.
% !caps: (!io !fs !try !jit)
xa_be_wasm_sdot_fixture_cli() ->
    Args = xa_obj_cli_after_dd(sys_argv()),
    Src = read_file(al_car(Args)),
    xa_obj_write_file(
        al_nth(1, Args),
        case al_truthy(al_nth(2, Args)) of
            true -> xa_be_wasm_fpx_fixture_bytes(Src);
            false -> xa_be_wasm_sdot_fixture_bytes(Src)
        end
    ),
    0.

%% Resolve and validate wasm32 linear-memory limits and import mode, returning `(list init-pages max-pages import-p)`.
%% The maximum must hold the static image plus the startup heap (xa-be-wasm-init-heap-pages), and an imported memory
%% owns the `env.memory` import name, which no function import of `imports` may reuse (the module could never link).
%% Placed in this shard to keep xa_be_wasm.aln below the 3,000-line file cap.
xa_be_wasm_mem_plan(ImagePages, Wasi, Imports, Mc) ->
    RawMax = xa_be_wasm_o(Mc, "max-pages"),
    MaxPages = case is_number(RawMax) of
        true -> RawMax;
        false -> xa_be_wasm_max_pages()
    end,
    _Mchk = case ((MaxPages < 1) orelse (MaxPages > 65536)) of
        true -> error(("xa-be-wasm: invalid max-pages " ++ al_str(MaxPages) ++ " (expected 1..65536)"));
        false -> true
    end,
    ImpMem = (not al_null(xa_be_wasm_o(Mc, "import-memory"))),
    _Ichk = case (al_truthy(ImpMem) andalso al_truthy(Wasi)) of
        true -> error("xa-be-wasm: --wasm-import-memory is only supported on wasm32-web (wasm32-unknown-unknown)");
        false -> true
    end,
    _Cchk = case (al_truthy(ImpMem) andalso al_truthy(xa_be_wasm_env_import_p(Imports, "memory"))) of
        true -> error(("xa-be-wasm: --wasm-import-memory reserves the env.memory import, but extern-c symbol " ++ "\"memory\" also imports env.memory (rename the extern-c symbol)"));
        false -> true
    end,
    RawMin = xa_be_wasm_o(Mc, "min-pages"),
    MinPages = case is_number(RawMin) of
        true -> RawMin;
        false -> case (MaxPages < 128) of
            true -> MaxPages;
            false -> 128
        end
    end,
    _Nchk = case ((MinPages < 1) orelse (MinPages > MaxPages)) of
        true -> error(("xa-be-wasm: min-pages (" ++ al_str(MinPages) ++ ") exceeds max-pages (" ++ al_str(MaxPages) ++ ")"));
        false -> true
    end,
    InitPages = case (ImagePages > MinPages) of
        true -> ImagePages;
        false -> MinPages
    end,
    NeedPages = al_wrap((ImagePages + xa_be_wasm_init_heap_pages(Mc))),
    case (ImagePages >= MaxPages) of
        true -> error(("xa-be-wasm: static image (" ++ al_str(ImagePages) ++ " pages) meets or exceeds wasm32 memory maximum (" ++ al_str(MaxPages) ++ " pages)"));
        false -> case (NeedPages > MaxPages) of
            true -> error(("xa-be-wasm: wasm32 memory maximum (" ++ al_str(MaxPages) ++ " pages) cannot hold the static image (" ++ al_str(ImagePages) ++ " pages) plus the runtime startup heap; it needs at least " ++ al_str(NeedPages) ++ " pages"));
            false -> [InitPages, MaxPages, ImpMem]
        end
    end.

%% Whole 64 KiB pages the runtime maps above the static image while it starts (rt_init_main_tc): the --gc-size
%% nursery and the 135168-byte symbol table. A smaller maximum builds a module whose initialization always fails.
xa_be_wasm_init_heap_pages(Mc) ->
    Nb = xa_be_wasm_mg(Mc, "nursery"),
    al_div(al_wrap((al_wrap((case is_number(Nb) of
    true -> Nb;
    false -> 4194304
end + 135168)) + 65535)), 65536).

%% True when an import entry of `imps` (`(module field ...)`) is `env.<field>`.
xa_be_wasm_env_import_p(Imps, Field) ->
    case (Imps =:= nil orelse Imps =:= []) of
        true -> nil;
        false -> case ((al_nth(0, al_car(Imps)) =:= "env") andalso (al_nth(1, al_car(Imps)) =:= Field)) of
            true -> true;
            false -> xa_be_wasm_env_import_p(al_cdr(Imps), Field)
        end
    end.

%% Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`),
%% data-label placeholders (`a32`/`a64`), and lazy thunk-slot placeholders (`tslot`).
xa_be_wasm_scan_rec_body(Xs, OobFidx, Tgs, Refs, Tns) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Tgs, Refs, Tns];
        false -> case al_pairp(al_car(Xs)) of
            true -> H = al_car(al_car(Xs)),
            case ((H =:= a32) orelse (H =:= a64)) of
                true -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, Tgs, al_cons(al_nth(1, al_car(Xs)), Refs), Tns);
                false -> case (H =:= tslot) of
                    true -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, Tgs, Refs, al_cons(al_nth(1, al_car(Xs)), Tns));
                    false -> case (H =:= tbr) of
                        true -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, al_cons(OobFidx, Tgs), Refs, Tns);
                        false -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, Tgs, Refs, Tns)
                    end
                end
            end;
            false -> case ((al_car(Xs) =:= 16) orelse (al_car(Xs) =:= 18) orelse (al_car(Xs) =:= 210)) of
                true -> R = xa_obj_wasm_pp_uleb(al_cdr(Xs), 0, 1),
                xa_be_wasm_scan_rec_body(al_cdr(R), OobFidx, al_cons(al_car(R), Tgs), Refs, Tns);
                false -> xa_be_wasm_scan_rec_body(
                    al_car(xa_obj_wasm_pp_copy_imm(al_car(Xs), al_cdr(Xs), nil)),
                    OobFidx,
                    Tgs,
                    Refs,
                    Tns
                )
            end
        end
    end.

%% Scan all pre-finished records starting at index `idx`, building `(list callmap refmap tslotmap)`.
xa_be_wasm_scan_recs(Recs, Idx, OobFidx, Cmap, Rmap, Tmap) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> [Cmap, Rmap, Tmap];
        false ->
            Sr = xa_be_wasm_scan_rec_body(lists:reverse(al_nth(4, al_car(Recs))), OobFidx, nil, nil, nil),
            xa_be_wasm_scan_recs(
                al_cdr(Recs),
                al_wrap((Idx + 1)),
                OobFidx,
                al_put(Cmap, Idx, al_nth(0, Sr)),
                al_put(Rmap, Idx, al_nth(1, Sr)),
                al_put(Tmap, Idx, al_nth(2, Sr))
            )
    end.

%% First non-label opcode in a forward data block, or -1 if none.
% local
xa_be_wasm_blk_first_op(Ins) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true -> -1;
        false -> case (al_car(al_car(Ins)) =:= 0) of
            true -> xa_be_wasm_blk_first_op(al_cdr(Ins));
            false -> al_car(al_car(Ins))
        end
    end.

%% Finalize one reversed data block with its leading align directives, enforcing align8 before quad/zero payloads.
% local
xa_be_wasm_finalize_blk(AlRev, BodyRev) ->
    Body = lists:reverse(BodyRev),
    Fop = xa_be_wasm_blk_first_op(Body),
    case (is_list(AlRev) andalso AlRev =/= []) of
        true -> xa_append_fast(lists:reverse(AlRev), Body);
        false -> case ((Fop =:= 46) orelse (Fop =:= 47) orelse (Fop =:= 49)) of
            true -> al_cons([50], Body);
            false -> Body
        end
    end.

%% True when reversed block body `body` contains any data payload op (anything other than label/align8/align16).
% local
xa_be_wasm_body_has_payload_p(Body) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> nil;
        false ->
            Op = al_car(al_car(Body)),
            case ((Op =:= 0) orelse (Op =:= 50) orelse (Op =:= 51)) of
                true -> xa_be_wasm_body_has_payload_p(al_cdr(Body));
                false -> true
            end
    end.

%% Split normalized data IR into atomic `(list labels insts)` blocks, keeping `rt_static_roots_start..end` contiguous.
%% Fails closed if any data payload appears without a preceding label.
xa_be_wasm_split_data_blocks(Ins, Al, Lbls, Body, InRoots, Acc) ->
    case (Ins =:= nil orelse Ins =:= []) of
        true ->
            case ((is_list(Body) andalso Body =/= []) andalso (Lbls =:= nil orelse Lbls =:= [])) of
                true -> error("xa-be-wasm-split-data-blocks: unlabeled data item");
                false -> lists:reverse(case (is_list(Lbls) andalso Lbls =/= []) of
    true -> al_cons([Lbls, xa_be_wasm_finalize_blk(Al, Body)], Acc);
    false -> Acc
end)
            end;
        false ->
            X = al_car(Ins),
            Op = al_car(X),
            case al_truthy(InRoots) of
                true -> Lbls1 = case (Op =:= 0) of
                    true -> al_cons(al_nth(1, X), Lbls);
                    false -> Lbls
                end,
                Body1 = al_cons(X, Body),
                case ((Op =:= 0) andalso (al_nth(1, X) =:= "rt_static_roots_end")) of
                    true ->
                        xa_be_wasm_split_data_blocks(
                            al_cdr(Ins),
                            nil,
                            nil,
                            nil,
                            nil,
                            al_cons([Lbls1, xa_be_wasm_finalize_blk(Al, Body1)], Acc)
                        );
                    false -> xa_be_wasm_split_data_blocks(al_cdr(Ins), Al, Lbls1, Body1, true, Acc)
                end;
                false -> case ((Op =:= 50) orelse (Op =:= 51)) of
                    true -> case al_truthy(xa_be_wasm_body_has_payload_p(Body)) of
                        true -> case (Lbls =:= nil orelse Lbls =:= []) of
                            true -> error("xa-be-wasm-split-data-blocks: unlabeled data item");
                            false ->
                                xa_be_wasm_split_data_blocks(
                                    al_cdr(Ins),
                                    [X],
                                    nil,
                                    nil,
                                    nil,
                                    al_cons([Lbls, xa_be_wasm_finalize_blk(Al, Body)], Acc)
                                )
                        end;
                        false -> case (is_list(Body) andalso Body =/= []) of
                            true -> xa_be_wasm_split_data_blocks(al_cdr(Ins), Al, Lbls, al_cons(X, Body), nil, Acc);
                            false -> xa_be_wasm_split_data_blocks(al_cdr(Ins), al_cons(X, Al), Lbls, Body, nil, Acc)
                        end
                    end;
                    false -> case (Op =:= 0) of
                        true -> Nm = al_nth(1, X),
                        case (Nm =:= "rt_static_roots_start") of
                            true -> case ((is_list(Body) andalso Body =/= []) andalso (Lbls =:= nil orelse Lbls =:= [])) of
                                true -> error("xa-be-wasm-split-data-blocks: unlabeled data item");
                                false ->
                                    Acc1 = case (is_list(Lbls) andalso Lbls =/= []) of
                                        true -> al_cons([Lbls, xa_be_wasm_finalize_blk(Al, Body)], Acc);
                                        false -> Acc
                                    end,
                                    xa_be_wasm_split_data_blocks(
                                        al_cdr(Ins),
                                        case (is_list(Body) andalso Body =/= []) of
                                            true -> nil;
                                            false -> Al
                                        end,
                                        [Nm],
                                        [X],
                                        true,
                                        Acc1
                                    )
                            end;
                            false -> case al_truthy(xa_be_wasm_body_has_payload_p(Body)) of
                                true -> case (Lbls =:= nil orelse Lbls =:= []) of
                                    true -> error("xa-be-wasm-split-data-blocks: unlabeled data item");
                                    false ->
                                        xa_be_wasm_split_data_blocks(
                                            al_cdr(Ins),
                                            nil,
                                            [Nm],
                                            [X],
                                            nil,
                                            al_cons([Lbls, xa_be_wasm_finalize_blk(Al, Body)], Acc)
                                        )
                                end;
                                false -> xa_be_wasm_split_data_blocks(al_cdr(Ins), Al, al_cons(Nm, Lbls), al_cons(X, Body), nil, Acc)
                            end
                        end;
                        false -> case (Lbls =:= nil orelse Lbls =:= []) of
                            true -> error(("xa-be-wasm-split-data-blocks: unlabeled data item op " ++ al_str(Op)));
                            false -> xa_be_wasm_split_data_blocks(al_cdr(Ins), Al, Lbls, al_cons(X, Body), nil, Acc)
                        end
                    end
                end
            end
    end.

%% True when any label in `lbls` is present in `ref`.
% local
xa_be_wasm_blk_live_p(Lbls, Ref) ->
    case (Lbls =:= nil orelse Lbls =:= []) of
        true -> nil;
        false -> case (not al_null(maps:get(al_car(Lbls), Ref, nil))) of
            true -> true;
            false -> xa_be_wasm_blk_live_p(al_cdr(Lbls), Ref)
        end
    end.

%% Collect quad-label references from every block in `blks` that is currently live in `ref`.
% local
xa_be_wasm_filter_blks_refs(Blks, Ref) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> Ref;
        false ->
            B = al_car(Blks),
            xa_be_wasm_filter_blks_refs(
                al_cdr(Blks),
                case al_truthy(xa_be_wasm_blk_live_p(al_car(B), Ref)) of
                    true -> xa_be_wasm_collect_data_refs(al_nth(1, B), Ref);
                    false -> Ref
                end
            )
    end.

%% Flatten instructions of all live blocks in `blks` in original emission order.
xa_be_wasm_flatten_live_blks(Blks, Ref, Acc) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Blks),
            xa_be_wasm_flatten_live_blks(
                al_cdr(Blks),
                Ref,
                case al_truthy(xa_be_wasm_blk_live_p(al_car(B), Ref)) of
                    true -> xa_rev_prepend(al_nth(1, B), Acc);
                    false -> Acc
                end
            )
    end.

%% Insert every string in `xs` into label-set map `m`.
% local
xa_be_wasm_put_lbls(Xs, M) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> M;
        false -> xa_be_wasm_put_lbls(al_cdr(Xs), al_put(M, al_car(Xs), true))
    end.

%% Add all data-label references of reachable function indices `ks` from `rmap` into `ref`.
% local
xa_be_wasm_add_fidx_refs(Ks, Rmap, Ref) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Ref;
        false ->
            xa_be_wasm_add_fidx_refs(
                al_cdr(Ks),
                Rmap,
                xa_be_wasm_put_lbls(maps:get(al_car(Ks), Rmap, nil), Ref)
            )
    end.

%% Compute least-fixpoint data reachability across `rt-blks`, `raw-blks`, `fnclos`, and `strs`.
% local
xa_be_wasm_data_fix(Mod, Funord, Strord, RtBlks, RawBlks, Ref) ->
    Ref1 = xa_be_wasm_filter_blks_refs(RtBlks, Ref),
    Ref2 = xa_be_wasm_filter_blks_refs(RawBlks, Ref1),
    UsedClos = xa_be_wasm_used_fnclos(Funord, Mod, Ref2, nil),
    UsedStrs = xa_be_wasm_used_strs(Strord, Mod, Ref2, nil),
    Ref3 = xa_be_wasm_collect_data_refs(
        xa_norm_insts(lists:reverse(xa_emit_data_fnclos(UsedClos, Mod, nil))),
        Ref2
    ),
    Ref4 = xa_be_wasm_collect_data_refs(
        xa_norm_insts(lists:reverse(xa_emit_data_strs(UsedStrs, Mod, nil))),
        Ref3
    ),
    case (al_len(Ref4) > al_len(Ref)) of
        true -> xa_be_wasm_data_fix(Mod, Funord, Strord, RtBlks, RawBlks, Ref4);
        false -> [Ref4, UsedStrs, UsedClos]
    end.

%% Collect all lazy thunk-slot function names referenced by reachable function indices `ks` via `tmap`.
% local
xa_be_wasm_add_fidx_thunks(Ks, Tmap, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false -> xa_be_wasm_add_fidx_thunks(al_cdr(Ks), Tmap, xa_rev_prepend(maps:get(al_car(Ks), Tmap, nil), Acc))
    end.

%% Scan closure-thunk bodies for newly reached function names `fnms`, threading `(list seen-th ord-rev tgs refs)`.
% local
xa_be_wasm_scan_thunks_list(Fnms, Mc3, OobFidx, SeenTh, OrdRev, Tgs, Refs) ->
    case (Fnms =:= nil orelse Fnms =:= []) of
        true -> [SeenTh, OrdRev, Tgs, Refs];
        false ->
            Fnm = al_car(Fnms),
            case ((Fnm =:= nil orelse Fnm =:= []) orelse (not al_null(maps:get(Fnm, SeenTh, nil)))) of
                true -> xa_be_wasm_scan_thunks_list(al_cdr(Fnms), Mc3, OobFidx, SeenTh, OrdRev, Tgs, Refs);
                false ->
                    Sr = xa_be_wasm_scan_rec_body(lists:reverse(xa_be_wasm_thunk_body(Fnm, Mc3)), OobFidx, Tgs, Refs, nil),
                    xa_be_wasm_scan_thunks_list(
                        xa_append_fast(al_nth(2, Sr), al_cdr(Fnms)),
                        Mc3,
                        OobFidx,
                        al_put(SeenTh, Fnm, true),
                        al_cons(Fnm, OrdRev),
                        al_nth(0, Sr),
                        al_nth(1, Sr)
                    )
            end
    end.

%% Map reachable data labels `ks` that name code labels to their AIR function names onto `acc`.
% local
xa_be_wasm_code_lbls_to_fnms(Ks, Mc3, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Fnm = xa_be_wasm_code_lbl_name(al_car(Ks), Mc3),
            xa_be_wasm_code_lbls_to_fnms(
                al_cdr(Ks),
                Mc3,
                case (Fnm =:= nil orelse Fnm =:= []) of
                    true -> Acc;
                    false -> al_cons(Fnm, Acc)
                end
            )
    end.

%% Filter `tgs` to function indices not yet present in `seen`.
% local
xa_be_wasm_unseen_tgs(Tgs, Seen, Acc) ->
    case (Tgs =:= nil orelse Tgs =:= []) of
        true -> Acc;
        false -> case (not al_null(maps:get(al_car(Tgs), Seen, nil))) of
            true -> xa_be_wasm_unseen_tgs(al_cdr(Tgs), Seen, Acc);
            false -> xa_be_wasm_unseen_tgs(al_cdr(Tgs), Seen, al_cons(al_car(Tgs), Acc))
        end
    end.

%% Iterate joint function + data + lazy closure-thunk reachability to a fixed point.
% local
xa_be_wasm_joint_loop(Roots, Seen, SeenTh, OrdRev, Ref, Cmap, Rmap, Tmap, Mod, Funord, Strord, RtBlks, RawBlks, Mc3, OobFidx) ->
    Seen1 = xa_obj_wasm_pp_reach(Roots, Cmap, Seen),
    Ks = maps:keys(Seen1),
    Ref1 = xa_be_wasm_add_fidx_refs(Ks, Rmap, Ref),
    Df = xa_be_wasm_data_fix(Mod, Funord, Strord, RtBlks, RawBlks, Ref1),
    Ref2 = al_nth(0, Df),
    ThCands = xa_be_wasm_code_lbls_to_fnms(maps:keys(Ref2), Mc3, xa_be_wasm_add_fidx_thunks(Ks, Tmap, nil)),
    Tr = xa_be_wasm_scan_thunks_list(ThCands, Mc3, OobFidx, SeenTh, OrdRev, nil, nil),
    SeenTh2 = al_nth(0, Tr),
    OrdRev2 = al_nth(1, Tr),
    NewTgs = xa_be_wasm_unseen_tgs(al_nth(2, Tr), Seen1, nil),
    Ref3 = xa_be_wasm_put_lbls(al_nth(3, Tr), Ref2),
    case ((is_list(NewTgs) andalso NewTgs =/= []) orelse
        (al_len(Ref3) > al_len(Ref2)) orelse
        (al_len(SeenTh2) > al_len(SeenTh))) of
        true ->
            xa_be_wasm_joint_loop(
                NewTgs,
                Seen1,
                SeenTh2,
                OrdRev2,
                Ref3,
                Cmap,
                Rmap,
                Tmap,
                Mod,
                Funord,
                Strord,
                RtBlks,
                RawBlks,
                Mc3,
                OobFidx
            );
        false -> [Seen1, Ref3, al_nth(1, Df), al_nth(2, Df), lists:reverse(OrdRev2)]
    end.

%% Allocate final closure table slots 1..N in deterministic order for all surviving reached thunks.
% local
xa_be_wasm_alloc_thunks(Fnms, Mc) ->
    case (Fnms =:= nil orelse Fnms =:= []) of
        true -> Mc;
        false -> xa_be_wasm_alloc_thunks(al_cdr(Fnms), al_cdr(xa_be_wasm_thunk_slot(al_car(Fnms), Mc)))
    end.

%% Filter public export names to functions whose static closure label is already live in `ref-final`.
% local
xa_be_wasm_filter_live_exports(Names, Mod, RefFinal, Acc) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fname = al_car(Names),
            Frec = al_cdr(xa_sb_get(Fname, xa_cmod_xcmfuns(Mod))),
            Clbl = xa_clo_lbl_of(al_car(Frec), Fname, Mod),
            xa_be_wasm_filter_live_exports(
                al_cdr(Names),
                Mod,
                RefFinal,
                case (not al_null(maps:get(Clbl, RefFinal, nil))) of
                    true -> al_cons(Fname, Acc);
                    false -> Acc
                end
            )
    end.

%% Emit zero-initialized 8-byte slots for `xsym_*` / `xq_*` so the active data segment skips the zero run.
% local
xa_be_wasm_emit_zero_slots(Ents, Pfx, Mod, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Acc;
        false ->
            xa_be_wasm_emit_zero_slots(
                al_cdr(Ents),
                Pfx,
                Mod,
                xa_asm(Acc, label(xa_obj_sym(Pfx, al_car(al_car(Ents)), Mod)), quad_data(0))
            )
    end.

%% Emit a packed byte blob of `(u32-le len, raw bytes)` entries for startup symbol or BigInt loops.
% local
xa_be_wasm_emit_packed_blob(Ents, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> Acc;
        false ->
            S = al_cdr(al_car(Ents)),
            N = al_len(S),
            B0 = (N band 255),
            B1 = ((N bsr 8) band 255),
            B2 = ((N bsr 16) band 255),
            B3 = ((N bsr 24) band 255),
            Hdr = bytes_concat([bytes_byte(B0), bytes_byte(B1), bytes_byte(B2), bytes_byte(B3)]),
            xa_be_wasm_emit_packed_blob(al_cdr(Ents), [[48, S] | al_cons([48, Hdr], Acc)])
    end.

%% Build the globals/slots/blobs prefix `d7` for live BigInts, quotes, symbols, and mutable globals.
% local
xa_be_wasm_build_d7(Mod, Lbigs, Lquos, Lsyms) ->
    D0 = begin
        _Th1 = xa_asm(nil, label("xa_user_globals_start"), label("xa_const_globals_start")),
        _Th2 = xa_asm_lbl("xa_wasm_big_slots_start", _Th1),
        _Th3 = xa_be_wasm_emit_zero_slots(Lbigs, "xbig_", Mod, _Th2),
        _Th4 = xa_be_wasm_emit_zero_slots(Lquos, "xq_", Mod, _Th3),
        _Th5 = xa_asm_lbl("xa_wasm_sym_slots_start", _Th4),
        _Th6 = xa_be_wasm_emit_zero_slots(Lsyms, "xsym_", Mod, _Th5),
        _Th7 = xa_asm_lbl("xa_const_globals_end", _Th6),
        _Th8 = xa_asm_lbl("xa_mut_globals_start", _Th7),
        _Th9 = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod)), Mod, _Th8),
        _Th10 = xa_asm_lbl("xa_mut_globals_end", _Th9),
        xa_asm_lbl("xa_user_globals_end", _Th10)
    end,
    D1 = case (Lsyms =:= nil orelse Lsyms =:= []) of
        true -> D0;
        false -> al_cons([50], xa_be_wasm_emit_packed_blob(Lsyms, xa_asm(D0, label("xa_wasm_sym_blob"))))
    end,
    D2 = case (Lbigs =:= nil orelse Lbigs =:= []) of
        true -> D1;
        false -> al_cons([50], xa_be_wasm_emit_packed_blob(Lbigs, xa_asm(D1, label("xa_wasm_big_blob"))))
    end,
    D2.

%% Build `xa_exports_table` (only for live static closures) and `xa_prof_table` strictly when referenced in `ref-final`.
% local
xa_be_wasm_build_tail_rev(Mod, RefFinal) ->
    T0 = case al_null(maps:get("xa_exports_table", RefFinal, nil)) of
        true -> nil;
        false ->
            _Th1 = xa_asm(nil, label("xa_exports_table")),
            _Th2 = xa_emit_data_exports_body(
                xa_be_wasm_filter_live_exports(xa_export_names_for(Mod), Mod, RefFinal, nil),
                Mod,
                _Th1
            ),
            xa_emit_exports_term_onto(_Th2)
    end,
    case al_null(maps:get("xa_prof_table", RefFinal, nil)) of
        true -> T0;
        false -> xa_emit_data_prof_table(Mod, T0)
    end.

%% Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
%% Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
xa_be_wasm_layout_data_shaken(PreRecs, Nimp, ExportFidxs, BcloRefs, Mc3) ->
    Mod = maps:get("cmod", Mc3, nil),
    OobFidx = xa_be_wasm_fidx("rt_wasm_oob_trap", Mc3),
    Sr = xa_be_wasm_scan_recs(PreRecs, Nimp, OobFidx, #{}, #{}, #{}),
    RtBlks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_be_wasm_rt_data(BcloRefs)), nil, nil, nil, nil, nil),
    Owndata = xa_be_wasm_own_data(),
    D7 = xa_be_wasm_build_d7(
        Mod,
        maps:get("live-bigs", Mc3, nil),
        maps:get("live-quos", Mc3, nil),
        maps:get("live-syms", Mc3, nil)
    ),
    RawBlks = xa_be_wasm_split_data_blocks(
        xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(Mod))),
        nil,
        nil,
        nil,
        nil,
        nil
    ),
    BaseRef = begin
        _Th1 = al_put(al_put(al_put(#{}, "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true),
        _Th2 = xa_be_wasm_collect_data_refs(Owndata, _Th1),
        xa_be_wasm_collect_data_refs(xa_norm_insts(lists:reverse(D7)), _Th2)
    end,
    Jf = xa_be_wasm_joint_loop(
        ExportFidxs,
        #{},
        #{},
        nil,
        BaseRef,
        al_nth(0, Sr),
        al_nth(1, Sr),
        al_nth(2, Sr),
        Mod,
        xa_cmod_xcmfunord(Mod),
        lists:reverse(xa_cmod_xcmstrord(Mod)),
        RtBlks,
        RawBlks,
        Mc3,
        OobFidx
    ),
    LiveSeen = al_nth(0, Jf),
    RefFinal = al_nth(1, Jf),
    Mc3b = xa_be_wasm_alloc_thunks(al_nth(4, Jf), Mc3),
    TailRev = xa_be_wasm_build_tail_rev(Mod, RefFinal),
    Rtdata = xa_be_wasm_flatten_live_blks(RtBlks, RefFinal, nil),
    RawKept = xa_be_wasm_flatten_live_blks(RawBlks, RefFinal, nil),
    Udata = begin
        _Th1_1 = D7,
        _Th2_1 = xa_emit_data_strs(al_nth(2, Jf), Mod, _Th1_1),
        _Th3 = xa_rev_prepend(RawKept, _Th2_1),
        _Th4 = xa_emit_data_fnclos(al_nth(3, Jf), Mod, _Th3),
        _Th5 = xa_rev_prepend(lists:reverse(TailRev), _Th4),
        _Th6 = lists:reverse(_Th5),
        xa_norm_insts(_Th6)
    end,
    DataAll = xa_append_fast(Rtdata, xa_append_fast(Udata, Owndata)),
    Base = xa_be_wasm_data_base(Mc3b),
    P1 = xa_be_wasm_data_pass1(DataAll, Base, #{}),
    FfiBase = xa_be_wasm_align(al_car(P1), 65536),
    FfiLimit = (FfiBase + xa_be_wasm_ffi_size(Mc3b)),
    MmapBase = FfiLimit,
    Amap = begin
        _Th1_2 = al_cdr(P1),
        _Th2_2 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(Mc3b), _Th1_2),
        _Th3_1 = xa_be_wasm_mput("rt_wasm_mmap_base", MmapBase, _Th2_2),
        _Th4_1 = xa_be_wasm_mput("rt_wasm_ffi_base", FfiBase, _Th3_1),
        xa_be_wasm_mput("rt_wasm_ffi_limit", FfiLimit, _Th4_1)
    end,
    P2 = xa_be_wasm_data_pass2(DataAll, Base, Amap, Mc3b, nil),
    Segs = xa_be_wasm_segments(lists:reverse(al_car(P2)), Base),
    [Segs, Amap, FfiBase, FfiLimit, MmapBase, al_cdr(P2), LiveSeen].

%% Finish live records and thunks into post-processed funcs; provably unreachable pre-recs become empty stubs.
xa_be_wasm_finish_funcs_live(Recs, Idx, ThunkBase, LiveSeen, Amap, Mc, Acc, Names) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> [lists:reverse(Acc), Mc, lists:reverse(Names)];
        false ->
            R = al_car(Recs),
            case ((Idx < ThunkBase) andalso al_null(maps:get(Idx, LiveSeen, nil))) of
                true ->
                    xa_be_wasm_finish_funcs_live(
                        al_cdr(Recs),
                        al_wrap((Idx + 1)),
                        ThunkBase,
                        LiveSeen,
                        Amap,
                        Mc,
                        al_cons([0, nil, nil, nil, nil], Acc),
                        al_cons(al_nth(0, R), Names)
                    );
                false ->
                    Tr = xa_be_wasm_type_idx(al_nth(1, R), al_nth(2, R), Mc),
                    Np = xa_obj_wasm_len(al_nth(1, R)),
                    Res0 = xa_be_wasm_resolve_body(al_nth(4, R), Amap, maps:get("thunks", Mc, nil), nil),
                    Res1 = xa_be_wasm_peep_setget(Res0, Np),
                    Pp = xa_obj_wasm_pp_body(Res1, Np, al_nth(3, R), al_nth(2, R), xa_be_wasm_fidx("rt_wasm_oob_trap", Mc)),
                    xa_be_wasm_finish_funcs_live(
                        al_cdr(Recs),
                        al_wrap((Idx + 1)),
                        ThunkBase,
                        LiveSeen,
                        Amap,
                        al_cdr(Tr),
                        al_cons([al_car(Tr), al_nth(2, Pp), al_nth(0, Pp), al_nth(1, Pp), al_nth(3, Pp)], Acc),
                        al_cons(al_nth(0, R), Names)
                    )
            end
    end.

%% Map every user function label (flbl and clbl) in `fn-lbl-map` back to its AIR function name.
% local
xa_be_wasm_ufn_lbl_rev(Flm, Ks, M) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> M;
        false ->
            Nm = al_car(Ks),
            H = maps:get(Nm, Flm, nil),
            case (H =:= nil orelse H =:= []) of
                true -> xa_be_wasm_ufn_lbl_rev(Flm, al_cdr(Ks), M);
                false ->
                    M1 = case is_list(al_nth(0, H)) of
                        true -> al_put(M, al_nth(0, H), Nm);
                        false -> M
                    end,
                    M2 = case is_list(al_nth(1, H)) of
                        true -> al_put(M1, al_nth(1, H), Nm);
                        false -> M1
                    end,
                    xa_be_wasm_ufn_lbl_rev(Flm, al_cdr(Ks), M2)
            end
    end.

%% Resolve an AIR callee or label string `s` to a user function name in `ufn-set`, or nil.
% local
xa_be_wasm_ufn_resolve(S, UfnSet, LblRev) ->
    case (not is_list(S)) of
        true -> nil;
        false -> case (not al_null(maps:get(S, UfnSet, nil))) of
            true -> S;
            false -> Hit = maps:get(S, LblRev, nil),
            case (is_list(Hit) andalso (not al_null(maps:get(Hit, UfnSet, nil)))) of
                true -> Hit;
                false -> nil
            end
        end
    end.

%% Collect user function names referenced by instructions `i..n-1` of a block.
% local
xa_be_wasm_ufn_scan_insts(Insts, I, N, UfnSet, LblRev, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            Cand = case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "h.clo.new")) of
                true -> xa_air_v_callee_name(Args);
                false -> case (Op =:= "l.sym.addr") of
                    true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                    false -> nil
                end
            end,
            Hit = case (Cand =:= nil orelse Cand =:= []) of
                true -> nil;
                false -> xa_be_wasm_ufn_resolve(Cand, UfnSet, LblRev)
            end,
            xa_be_wasm_ufn_scan_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                UfnSet,
                LblRev,
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Acc;
                    false -> al_cons(Hit, Acc)
                end
            )
    end.

%% Collect user function names referenced by blocks `bi..nb-1` (instructions and terminators).
% local
xa_be_wasm_ufn_scan_blks(Blks, Bi, Nb, UfnSet, LblRev, Acc) ->
    case (Bi >= Nb) of
        true -> Acc;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            A1 = xa_be_wasm_ufn_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), UfnSet, LblRev, Acc),
            Tm = xa_air_blk_term(B),
            Op = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Hit = case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u")) of
                true -> xa_be_wasm_ufn_resolve(xa_air_v_callee_name(xa_air_term_args(Tm)), UfnSet, LblRev);
                false -> nil
            end,
            xa_be_wasm_ufn_scan_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                UfnSet,
                LblRev,
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> A1;
                    false -> al_cons(Hit, A1)
                end
            )
    end.

%% Worklist DFS marking every user function transitively reachable from `wl`.
% local
xa_be_wasm_ufn_reach(Wl, Seen, FnMap, UfnSet, LblRev) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Seen;
        false -> case (not al_null(maps:get(al_car(Wl), Seen, nil))) of
            true -> xa_be_wasm_ufn_reach(al_cdr(Wl), Seen, FnMap, UfnSet, LblRev);
            false -> Nm = al_car(Wl),
            F = maps:get(Nm, FnMap, nil),
            Blks = case (F =:= nil orelse F =:= []) of
                true -> nil;
                false -> xa_air_fn_blocks(F)
            end,
            Refs = case (Blks =:= nil orelse Blks =:= []) of
                true -> nil;
                false -> xa_be_wasm_ufn_scan_blks(Blks, 0, xa_air_v_nblks(Blks), UfnSet, LblRev, nil)
            end,
            xa_be_wasm_ufn_reach(
                xa_rev_prepend(Refs, al_cdr(Wl)),
                al_put(Seen, Nm, true),
                FnMap,
                UfnSet,
                LblRev
            )
        end
    end.

%% Index AIR functions by name into `(cons name->fn name->t)`.
% local
xa_be_wasm_index_fns(Fns, FnM, SetM) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(FnM, SetM);
        false ->
            F = al_car(Fns),
            Nm = xa_air_fn_name(F),
            xa_be_wasm_index_fns(al_cdr(Fns), al_put(FnM, Nm, F), al_put(SetM, Nm, true))
    end.

%% Collect export-c Alien target names into root list `acc`.
% local
xa_be_wasm_exp_targets(Exps, Acc) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> Acc;
        false -> xa_be_wasm_exp_targets(al_cdr(Exps), al_cons(xa_ffi_exp_alien_fn(al_car(Exps)), Acc))
    end.

%% Filter AIR functions to those marked in `seen`, preserving module order.
% local
xa_be_wasm_filter_air_fns(Fns, Seen, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fns),
            xa_be_wasm_filter_air_fns(
                al_cdr(Fns),
                Seen,
                case al_null(maps:get(xa_air_fn_name(F), Seen, nil)) of
                    true -> Acc;
                    false -> al_cons(F, Acc)
                end
            )
    end.

%% Shake dead user AIR functions from Wasm32 entry roots (`main`/`xa-cli-main`, `top-fn`, `export-c` targets) before
%% runtime lowering so dead user modules never pull in runtime routines, symbols, or quotes.
xa_be_wasm_shake_user_lmod(Lmod, Cmod, TopFn, FnLblMap, LibP, Exps) ->
    Ufns = xa_air_mod_funcs(Lmod),
    Idx = xa_be_wasm_index_fns(Ufns, #{}, #{}),
    FnM = al_car(Idx),
    UfnSet = al_cdr(Idx),
    LblRev = xa_be_wasm_ufn_lbl_rev(FnLblMap, maps:keys(FnLblMap), #{}),
    R0 = xa_be_wasm_exp_targets(Exps, nil),
    R1 = case ((not al_null(xa_cmod_xcmtops(Cmod))) andalso
        is_list(TopFn) andalso
        (not al_null(maps:get(TopFn, UfnSet, nil)))) of
        true -> al_cons(TopFn, R0);
        false -> R0
    end,
    R2 = case al_truthy(LibP) of
        true -> R1;
        false -> case (not al_null(maps:get("xa-cli-main", UfnSet, nil))) of
            true -> al_cons("xa-cli-main", R1);
            false -> case (not al_null(maps:get("main", UfnSet, nil))) of
                true -> al_cons("main", R1);
                false -> R1
            end
        end
    end,
    Seen = xa_be_wasm_ufn_reach(R2, #{}, FnM, UfnSet, LblRev),
    Kept = xa_be_wasm_filter_air_fns(Ufns, Seen, nil),
    xa_air_mk_mod(xa_air_mod_name(Lmod), xa_air_mod_data(Lmod), Kept, xa_air_mod_attrs(Lmod)).

%% True when string `s` contains substring `needle`.
% local
xa_be_wasm_str_has_p(S, Needle) ->
    (is_list(S) andalso (string_find(S, Needle, 0) >= 0)).

%% Mark all optional subtypes conservatively present (used when a dynamic allocation header is seen).
% local
xa_be_wasm_caps_all_subtypes(M) ->
    _Th1 = M,
    _Th2 = xa_be_wasm_mput("uses-heap", true, _Th1),
    _Th3 = xa_be_wasm_mput("has-f64", true, _Th2),
    _Th4 = xa_be_wasm_mput("has-f32v", true, _Th3),
    _Th5 = xa_be_wasm_mput("has-f64v", true, _Th4),
    _Th6 = xa_be_wasm_mput("has-i32v", true, _Th5),
    _Th7 = xa_be_wasm_mput("has-i64v", true, _Th6),
    _Th8 = xa_be_wasm_mput("has-u8v", true, _Th7),
    _Th9 = xa_be_wasm_mput("has-f64s", true, _Th8),
    _Th10 = xa_be_wasm_mput("has-i64s", true, _Th9),
    _Th11 = xa_be_wasm_mput("has-slice", true, _Th10),
    _Th12 = xa_be_wasm_mput("has-map", true, _Th11),
    _Th13 = xa_be_wasm_mput("has-vec", true, _Th12),
    xa_be_wasm_mput("has-big", true, _Th13).

%% Update capability flags from an immediate `l.alloc` / `l.alloc.fill` header word.
% local
xa_be_wasm_caps_alloc_hdr(OpH, M) ->
    case (not (xa_air_v_op_tag(OpH) =:= 'imm-i')) of
        true -> xa_be_wasm_caps_all_subtypes(M);
        false ->
            Sub = (xa_air_v_op_arg1(OpH) band 248),
            case (Sub =:= 24) of
                true -> al_put(al_put(M, "uses-heap", true), "uses-syms", true);
                false -> case (Sub =:= 56) of
                    true -> al_put(al_put(M, "uses-heap", true), "has-f64v", true);
                    false -> case (Sub =:= 88) of
                        true -> al_put(al_put(M, "uses-heap", true), "has-f32v", true);
                        false -> case (Sub =:= 104) of
                            true -> al_put(al_put(M, "uses-heap", true), "has-vec", true);
                            false -> case (Sub =:= 120) of
                                true -> al_put(al_put(al_put(M, "uses-heap", true), "has-f64s", true), "has-f64", true);
                                false -> case (Sub =:= 136) of
                                    true -> al_put(al_put(M, "uses-heap", true), "has-i64v", true);
                                    false -> case (Sub =:= 152) of
                                        true -> al_put(al_put(M, "uses-heap", true), "has-i64s", true);
                                        false -> case (Sub =:= 168) of
                                            true -> al_put(al_put(M, "uses-heap", true), "has-map", true);
                                            false -> case (Sub =:= 184) of
                                                true -> al_put(al_put(M, "uses-heap", true), "has-i32v", true);
                                                false -> case (Sub =:= 200) of
                                                    true -> al_put(al_put(M, "uses-heap", true), "has-slice", true);
                                                    false -> case (Sub =:= 216) of
                                                        true -> al_put(al_put(M, "uses-heap", true), "has-f64", true);
                                                        false -> case (Sub =:= 248) of
                                                            true -> al_put(al_put(M, "uses-heap", true), "has-u8v", true);
                                                            false -> al_put(M, "uses-heap", true)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Update capability flags from a runtime callee or builtin-closure target name `nm`.
% local
xa_be_wasm_caps_rt_name(Nm, M) ->
    case ((not is_list(Nm)) orelse (not al_truthy(string_eq_at(Nm, 0, "rt_")))) of
        true -> M;
        false ->
            M0 = case (al_truthy(xa_be_wasm_rt_nogc_p(Nm)) orelse
                al_truthy(string_eq_at(Nm, 0, "rt_err_")) orelse
                (Nm =:= "rt_fatal_str") orelse
                (Nm =:= "rt_div_zero") orelse
                (Nm =:= "rt_prim_oob") orelse
                (Nm =:= "rt_sb_stack_err")) of
                true -> M;
                false -> al_put(M, "uses-heap", true)
            end,
            M1 = case ((Nm =:= "rt_intern_buf") orelse
                (Nm =:= "rt_intern_buf_ptr") orelse
                (Nm =:= "rt_b_string_to_symbol") orelse
                (Nm =:= "rt_b_sym") orelse
                (Nm =:= "rt_str_range_to_sym") orelse
                (Nm =:= "rt_b_slice_to_symbol") orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "parse_lisp")) orelse
                (Nm =:= "rt_b_format_program") orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "wire_dec"))) of
                true -> al_put(M0, "uses-syms", true);
                false -> M0
            end,
            M2 = case (al_truthy(string_eq_at(Nm, 0, "rt_arena_")) orelse
                (Nm =:= "rt_b_pmap_vec") orelse
                (Nm =:= "rt_b_pfold") orelse
                (Nm =:= "rt_b_par_run") orelse
                (Nm =:= "rt_b_future") orelse
                (Nm =:= "rt_b_force")) of
                true -> al_put(M1, "uses-arena", true);
                false -> M1
            end,
            M3 = case (al_truthy(xa_be_wasm_str_has_p(Nm, "ffi_cleanup")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "val_to_cstr"))) of
                true -> al_put(M2, "uses-ffi-cleanup", true);
                false -> M2
            end,
            M4 = case (al_truthy(xa_be_wasm_str_has_p(Nm, "f64")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "f32")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "f16")) orelse
                (Nm =:= "rt_b_sys_wall_seconds") orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "parse_lisp")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "wire_dec"))) of
                true -> al_put(M3, "has-f64", true);
                false -> M3
            end,
            M5 = case al_truthy(xa_be_wasm_str_has_p(Nm, "f32_vec")) of
                true -> al_put(M4, "has-f32v", true);
                false -> M4
            end,
            M6 = case al_truthy(xa_be_wasm_str_has_p(Nm, "f64_vec")) of
                true -> al_put(M5, "has-f64v", true);
                false -> M5
            end,
            M7 = case al_truthy(xa_be_wasm_str_has_p(Nm, "i32_vec")) of
                true -> al_put(M6, "has-i32v", true);
                false -> M6
            end,
            M8 = case al_truthy(xa_be_wasm_str_has_p(Nm, "i64_vec")) of
                true -> al_put(M7, "has-i64v", true);
                false -> M7
            end,
            M9 = case (al_truthy(xa_be_wasm_str_has_p(Nm, "u8_vec")) orelse (Nm =:= "rt_b_bytes_from_tvec")) of
                true -> al_put(M8, "has-u8v", true);
                false -> M8
            end,
            M10 = case al_truthy(xa_be_wasm_str_has_p(Nm, "slice")) of
                true -> al_put(M9, "has-slice", true);
                false -> M9
            end,
            M11 = case (al_truthy(xa_be_wasm_str_has_p(Nm, "_map")) orelse
                (Nm =:= "rt_b_make_map") orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "parse_lisp")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "wire_dec"))) of
                true -> al_put(M10, "has-map", true);
                false -> M10
            end,
            M12 = case (al_truthy(xa_be_wasm_str_has_p(Nm, "_vec")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "vecx")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "parse_lisp")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "wire_dec"))) of
                true -> al_put(M11, "has-vec", true);
                false -> M11
            end,
            M13 = case al_truthy(xa_be_wasm_str_has_p(Nm, "wire_dec")) of
                true -> xa_be_wasm_caps_all_subtypes(M12);
                false -> M12
            end,
            case (al_truthy(xa_be_wasm_str_has_p(Nm, "big")) orelse
                (Nm =:= "rt_cstr_to_num") orelse
                (Nm =:= "rt_i64_to_val") orelse
                (Nm =:= "rt_u64_to_val") orelse
                (Nm =:= "rt_w1d_i64_to_val") orelse
                (Nm =:= "rt_w1d_raws_at") orelse
                (Nm =:= "rt_add2") orelse
                (Nm =:= "rt_sub2") orelse
                (Nm =:= "rt_mul2") orelse
                (Nm =:= "rt_div2") orelse
                (Nm =:= "rt_mod2") orelse
                (Nm =:= "rt_b_add") orelse
                (Nm =:= "rt_b_sub") orelse
                (Nm =:= "rt_b_mul") orelse
                (Nm =:= "rt_b_int") orelse
                (Nm =:= "rt_b_string_to_number") orelse
                (Nm =:= "rt_b_f64_to_int") orelse
                (Nm =:= "rt_b_f64_to_bits") orelse
                (Nm =:= "rt_b_sys_time_ns") orelse
                (Nm =:= "rt_b_bytes_u64_at") orelse
                (Nm =:= "rt_b_bytes_i64_at") orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "parse_lisp")) orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "wire_dec")) orelse
                (Nm =:= "rt_ffi_i64_to_val") orelse
                (Nm =:= "rt_ffi_u64_to_val") orelse
                (Nm =:= "rt_ffi_read_i64") orelse
                al_truthy(xa_be_wasm_str_has_p(Nm, "i64_vec"))) of
                true -> al_put(M13, "has-big", true);
                false -> M13
            end
    end.

%% Push vector elements `0..i` of `v` onto worklist `wl`.
% local
xa_be_wasm_caps_push_vec(V, I, Wl) ->
    case (I < 0) of
        true -> Wl;
        false -> xa_be_wasm_caps_push_vec(V, al_wrap((I - 1)), al_cons(al_at(V, I), Wl))
    end.

%% Push map keys and values of `mp` onto worklist `wl`.
% local
xa_be_wasm_caps_push_map(Ks, Mp, Wl) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Wl;
        false ->
            K = al_car(Ks),
            xa_be_wasm_caps_push_map(al_cdr(Ks), Mp, [K | al_cons(maps:get(K, Mp, nil), Wl)])
    end.

%% Recursively scan quoted/data constant payloads on worklist `wl` for floats, BigInts, symbols, vecs, and maps.
% local
xa_be_wasm_caps_scan_qval(Wl, M) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> M;
        false ->
            X = al_car(Wl),
            Rem = al_cdr(Wl),
            case (X =:= nil orelse X =:= []) of
                true -> xa_be_wasm_caps_scan_qval(Rem, M);
                false -> case is_float(X) of
                    true -> xa_be_wasm_caps_scan_qval(Rem, al_put(M, "has-f64", true));
                    false -> case is_number(X) of
                        true -> xa_be_wasm_caps_scan_qval(
                            Rem,
                            case al_truthy(xa_be_a64_fixnum_fits(X)) of
                                true -> M;
                                false -> al_put(al_put(M, "has-big", true), "uses-heap", true)
                            end
                        );
                        false -> case is_atom(X) of
                            true -> xa_be_wasm_caps_scan_qval(
                                Rem,
                                case (string:lowercase(al_str(X)) =:= "t") of
                                    true -> M;
                                    false -> al_put(al_put(M, "uses-syms", true), "uses-heap", true)
                                end
                            );
                            false -> case (is_list(X) andalso X =/= []) of
                                true -> xa_be_wasm_caps_scan_qval([al_car(X) | al_cons(al_cdr(X), Rem)], al_put(M, "uses-heap", true));
                                false -> case (is_tuple(X) andalso element(1, X) =:= al_vec) of
                                    true -> xa_be_wasm_caps_scan_qval(
                                        xa_be_wasm_caps_push_vec(X, al_wrap((al_len(X) - 1)), Rem),
                                        al_put(al_put(M, "has-vec", true), "uses-heap", true)
                                    );
                                    false -> case is_map(X) of
                                        true -> xa_be_wasm_caps_scan_qval(
                                            xa_be_wasm_caps_push_map(maps:keys(X), X, Rem),
                                            al_put(al_put(M, "has-map", true), "uses-heap", true)
                                        );
                                        false -> xa_be_wasm_caps_scan_qval(Rem, M)
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Update capability flags from an `imm-data` label looked up in `dm` (scanning vector/map/pair payloads recursively).
% local
xa_be_wasm_caps_data_lbl(Lbl, Dm, M) ->
    E = case (Dm =:= nil orelse Dm =:= []) of
        true -> nil;
        false -> maps:get(Lbl, Dm, nil)
    end,
    case (E =:= nil orelse E =:= []) of
        true -> M;
        false ->
            Kd = al_nth(0, E),
            Pl = al_nth(1, E),
            case (Kd =:= "symbol") of
                true -> al_put(al_put(M, "uses-syms", true), "uses-heap", true);
                false -> case (Kd =:= "bigint") of
                    true -> al_put(al_put(M, "has-big", true), "uses-heap", true);
                    false -> case (Kd =:= "f64") of
                        true -> al_put(M, "has-f64", true);
                        false -> case (Kd =:= "u8-vec") of
                            true -> al_put(M, "has-u8v", true);
                            false -> case (Kd =:= "i32-vec") of
                                true -> al_put(M, "has-i32v", true);
                                false -> case (Kd =:= "i64-vec") of
                                    true -> al_put(M, "has-i64v", true);
                                    false -> case (Kd =:= "map") of
                                        true -> xa_be_wasm_caps_scan_qval([Pl], al_put(al_put(M, "has-map", true), "uses-heap", true));
                                        false -> case (Kd =:= "vec") of
                                            true -> xa_be_wasm_caps_scan_qval([Pl], al_put(al_put(M, "has-vec", true), "uses-heap", true));
                                            false -> case (Kd =:= "pair") of
                                                true -> xa_be_wasm_caps_scan_qval([Pl], al_put(M, "uses-heap", true));
                                                false -> M
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
% local
xa_be_wasm_generic_f64_hub_p(Nm) ->
    xa_be_wasm_str_case(
        Nm,
        (("rt_add2")("rt_sub2", "rt_mul2", "rt_div2", "rt_mod2", "rt_w1n_add_slow", "rt_w1n_sub_slow", "rt_w1n_mul_slow", "rt_b_f64_add", "rt_b_f64_sub", "rt_b_f64_mul", "rt_b_f64_div", "rt_w1n_f64_add_slow", "rt_w1n_f64_sub_slow", "rt_w1n_f64_mul_slow", "rt_w1n_f64_div_slow", "rt_w1d_raws_at", "rt_w1d_fmt_inner", "rt_f64_box", "rt_w1d_f64_box", "rt_ffi_box_f64", "rt_b_f64_vec_ref", "rt_b_f32_vec_ref", "rt_vec_ref_raw"))(true),
        else_(nil)
    ).

%% True when instructions `i..n-1` of a runtime block call `rt_f64_box` or `rt_w1d_f64_box`.
% local
xa_be_wasm_insts_call_f64box_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Hit = case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
                true ->
                    begin
                        Cn = xa_air_v_callee_name(xa_air_inst_args(Ins)),
                        ((Cn =:= "rt_f64_box") orelse (Cn =:= "rt_w1d_f64_box"))
                    end;
                false -> nil
            end,
            case al_truthy(Hit) of
                true -> true;
                false -> xa_be_wasm_insts_call_f64box_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when any block of runtime AIR function `fn` calls or tailcalls `rt_f64_box` / `rt_w1d_f64_box`.
% local
xa_be_wasm_fn_calls_f64box_p(Blks, Bi, Nb) ->
    case (Bi >= Nb) of
        true -> nil;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            Tm = xa_air_blk_term(B),
            Top = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Thit = case ((Top =:= "tailcall") orelse (Top =:= "tailcall.u") orelse (Top =:= "tailcall.rt")) of
                true ->
                    begin
                        Cn = xa_air_v_callee_name(xa_air_term_args(Tm)),
                        ((Cn =:= "rt_f64_box") orelse (Cn =:= "rt_w1d_f64_box"))
                    end;
                false -> nil
            end,
            case (al_truthy(Thit) orelse
                al_truthy(xa_be_wasm_insts_call_f64box_p(Insts, 0, xa_air_v_ninsts(Insts)))) of
                true -> true;
                false -> xa_be_wasm_fn_calls_f64box_p(Blks, al_wrap((Bi + 1)), Nb)
            end
    end.

%% True when any non-hub surviving function in `rt-fns` boxes an `f64`.
% local
xa_be_wasm_rt_has_f64_producer_p(RtFns) ->
    case (RtFns =:= nil orelse RtFns =:= []) of
        true -> nil;
        false ->
            F = al_car(RtFns),
            Nm = xa_air_fn_name(F),
            Blks = xa_air_fn_blocks(F),
            case ((not al_truthy(xa_be_wasm_generic_f64_hub_p(Nm))) andalso
                al_truthy(xa_be_wasm_fn_calls_f64box_p(Blks, 0, xa_air_v_nblks(Blks)))) of
                true -> true;
                false -> xa_be_wasm_rt_has_f64_producer_p(al_cdr(RtFns))
            end
    end.

%% True when any routine name in `names` is retained in shaken runtime set `rt-set`.
% local
xa_be_wasm_rt_any_p(Names, RtSet) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> nil;
        false -> case (not al_null(maps:get(al_car(Names), RtSet, nil))) of
            true -> true;
            false -> xa_be_wasm_rt_any_p(al_cdr(Names), RtSet)
        end
    end.

%% Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
% local
xa_be_wasm_cap_or_rt(M, K, Prods, RtSet) ->
    case ((not al_null(maps:get(K, M, nil))) orelse al_truthy(xa_be_wasm_rt_any_p(Prods, RtSet))) of
        true -> al_put(M, K, true);
        false -> M
    end.

%% Refine closed-world capability flags from the shaken runtime call graph (`rt-mod` + `rt-set`), ensuring
%% runtime-constructed BigInts (e.g. `bytes-xxh64`, `i32-vec-dot`), typed vectors (e.g. `i32-vec-mask-range`,
%% `f64-vec-mask-filter`, `f64-vec-filter-sel`, `i32-vec-hist`, `i64-vec-hash-sum`, `rt_ffi_read_bytes`),
%% slices, and floats are never missed.
xa_be_wasm_refine_caps_from_rt(Caps0, RtMod, RtSet) ->
    C1 = xa_be_wasm_cap_or_rt(
        Caps0,
        "has-big",
        [
            "rt_alloc_big",
            "rt_w1n_alloc_big_raw",
            "rt_i64_to_val",
            "rt_u64_to_val",
            "rt_w1d_i64_to_val",
            "rt_big_norm",
            "rt_cstr_to_num"
        ],
        RtSet
    ),
    C2 = xa_be_wasm_cap_or_rt(
        C1,
        "has-u8v",
        [
            "rt_b_u8_vec_make",
            "rt_b_u8_vec_from_list",
            "rt_w1d_u8_vec_make_slow",
            "rt_b_f64_vec_mask_filter",
            "rt_b_i32_vec_mask_range",
            "rt_b_sys_fd_read_bytes",
            "rt_ffi_read_bytes"
        ],
        RtSet
    ),
    C3 = xa_be_wasm_cap_or_rt(
        C2,
        "has-i32v",
        [
            "rt_b_i32_vec_make",
            "rt_b_i32_vec_from_list",
            "rt_w1d_i32_vec_make_slow",
            "rt_b_f64_vec_filter_sel",
            "rt_b_i32_vec_filter_range",
            "rt_b_i32_vec_filter_sel",
            "rt_b_i32_vec_pack_cond",
            "rt_b_i32_vec_add"
        ],
        RtSet
    ),
    C4 = xa_be_wasm_cap_or_rt(
        C3,
        "has-i64v",
        [
            "rt_b_i64_vec_make",
            "rt_b_i64_vec_from_list",
            "rt_w1d_i64_vec_make_slow",
            "rt_b_i32_vec_hist",
            "rt_b_i64_vec_radix_part8",
            "rt_ffi_read_i64_vec"
        ],
        RtSet
    ),
    C5 = xa_be_wasm_cap_or_rt(
        C4,
        "has-f32v",
        [
            "rt_b_f32_vec_make",
            "rt_b_f32_vec_from_list",
            "rt_w1d_f32_vec_make_slow",
            "rt_b_f32_vec_add",
            "rt_b_f32_vec_scale"
        ],
        RtSet
    ),
    C6 = xa_be_wasm_cap_or_rt(
        C5,
        "has-f64v",
        [
            "rt_b_f64_vec_make",
            "rt_b_f64_vec_from_list",
            "rt_w1d_f64_vec_make_slow",
            "rt_b_i64_vec_hash_sum",
            "rt_b_i64_vec_radix_part8",
            "rt_ffi_read_f64_vec",
            "rt_b_fd_mmap_read_f64_vec"
        ],
        RtSet
    ),
    C7 = xa_be_wasm_cap_or_rt(C6, "has-slice", ["rt_b_slice", "rt_w1d_slice_alloc_slow"], RtSet),
    HasF64 = case (not al_null(maps:get("has-f64", C7, nil))) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (not al_null(maps:get("has-f64v", C7, nil))) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (not al_null(maps:get("has-f32v", C7, nil))) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case ((not al_null(maps:get("rt_f64_box", RtSet, nil))) orelse
                                (not al_null(maps:get("rt_w1d_f64_box", RtSet, nil)))) of
                                true ->
                                    xa_be_wasm_rt_has_f64_producer_p(xa_air_mod_funcs(RtMod));
                                false -> nil
                            end
                    end
            end
    end,
    case al_truthy(HasF64) of
        true -> al_put(C7, "has-f64", true);
        false -> C7
    end.

%% Update capability flags from one operand list `ops`.
% local
xa_be_wasm_caps_ops(Ops, Dm, M) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> M;
        false ->
            Op = al_car(Ops),
            Tg = xa_air_v_op_tag(Op),
            A1 = xa_air_v_op_arg1(Op),
            M1 = case (Tg =:= 'imm-sym') of
                true -> case (string:lowercase(al_str(A1)) =:= "t") of
                    true -> M;
                    false -> al_put(al_put(M, "uses-syms", true), "uses-heap", true)
                end;
                false -> case (Tg =:= 'imm-f') of
                    true -> al_put(M, "has-f64", true);
                    false -> case ((Tg =:= 'imm-i') andalso
                        is_number(A1) andalso
                        (not is_float(A1)) andalso
                        (not al_truthy(xa_be_a64_fixnum_fits(A1)))) of
                        true -> al_put(al_put(M, "has-big", true), "uses-heap", true);
                        false -> case (Tg =:= 'imm-data') of
                            true -> xa_be_wasm_caps_data_lbl(A1, Dm, M);
                            false -> M
                        end
                    end
                end
            end,
            xa_be_wasm_caps_ops(al_cdr(Ops), Dm, M1)
    end.

%% Scan instructions `i..n-1` of a user AIR block updating capability flags `m`.
% local
xa_be_wasm_caps_insts(Insts, I, N, Dm, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            M1 = xa_be_wasm_caps_ops(Args, Dm, M),
            M2 = case ((Op =:= "call") orelse (Op =:= "call.u") orelse (Op =:= "call.rt")) of
                true -> xa_be_wasm_caps_rt_name(xa_air_v_callee_name(Args), M1);
                false -> case ((Op =:= "l.alloc") orelse (Op =:= "l.alloc.fill")) of
                    true -> xa_be_wasm_caps_alloc_hdr(al_nth(1, Args), M1);
                    false -> case (Op =:= "h.clo.new") of
                        true -> M1b = case (xa_list_len(Args) > 1) of
                            true -> al_put(M1, "uses-heap", true);
                            false -> M1
                        end,
                        Bi = xa_builtin_info(xa_air_v_callee_name(Args)),
                        case (Bi =:= nil orelse Bi =:= []) of
                            true -> M1b;
                            false -> xa_be_wasm_caps_rt_name(al_nth(1, Bi), M1b)
                        end;
                        false -> case ((Op =:= "h.arena.enter") orelse (Op =:= "h.arena.exit")) of
                            true -> al_put(al_put(M1, "uses-arena", true), "uses-heap", true);
                            false -> case ((Op =:= "call.clo") orelse (Op =:= "h.mv.call")) of
                                true -> al_put(M1, "uses-heap", true);
                                false -> M1
                            end
                        end
                    end
                end
            end,
            xa_be_wasm_caps_insts(Insts, al_wrap((I + 1)), N, Dm, M2)
    end.

%% Scan all blocks and terminators of one user AIR function updating capability flags `m`.
% local
xa_be_wasm_caps_blks(Blks, Bi, Nb, Dm, M) ->
    case (Bi >= Nb) of
        true -> M;
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            M1 = xa_be_wasm_caps_insts(Insts, 0, xa_air_v_ninsts(Insts), Dm, M),
            Tm = xa_air_blk_term(B),
            Op = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Args = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            M2 = xa_be_wasm_caps_ops(Args, Dm, M1),
            M3 = case ((Op =:= "tailcall") orelse (Op =:= "tailcall.u") orelse (Op =:= "tailcall.rt")) of
                true -> xa_be_wasm_caps_rt_name(xa_air_v_callee_name(Args), M2);
                false -> M2
            end,
            xa_be_wasm_caps_blks(Blks, al_wrap((Bi + 1)), Nb, Dm, M3)
    end.

%% Scan all user functions `fns` for capability flags.
% local
xa_be_wasm_caps_fns(Fns, Dm, M) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> M;
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_be_wasm_caps_fns(al_cdr(Fns), Dm, xa_be_wasm_caps_blks(Blks, 0, xa_air_v_nblks(Blks), Dm, M))
    end.

%% Update capability flags from export-c parameter types (which allocate strings/f64/BigInts on entry).
% local
xa_be_wasm_caps_exp_params(Ps, M) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> M;
        false ->
            Ty = al_str(al_cdr(al_car(Ps))),
            M1 = case ((Ty =:= "f64") orelse (Ty =:= "f32")) of
                true -> al_put(al_put(M, "has-f64", true), "uses-heap", true);
                false -> case ((Ty =:= "i64") orelse (Ty =:= "u64") orelse (Ty =:= "int")) of
                    true -> al_put(al_put(M, "has-big", true), "uses-heap", true);
                    false -> case (Ty =:= "c-str") of
                        true -> al_put(M, "uses-heap", true);
                        false -> M
                    end
                end
            end,
            xa_be_wasm_caps_exp_params(al_cdr(Ps), M1)
    end.

%% Update capability flags across all export-c descriptors `exps`.
% local
xa_be_wasm_caps_exps(Exps, M) ->
    case (Exps =:= nil orelse Exps =:= []) of
        true -> M;
        false -> xa_be_wasm_caps_exps(al_cdr(Exps), xa_be_wasm_caps_exp_params(xa_ffi_exp_params(al_car(Exps)), M))
    end.

%% Update capability flags from all referenced builtin-closure target names `flbls`.
% local
xa_be_wasm_caps_flbls(Flbls, M) ->
    case (Flbls =:= nil orelse Flbls =:= []) of
        true -> M;
        false -> xa_be_wasm_caps_flbls(al_cdr(Flbls), xa_be_wasm_caps_rt_name(al_car(Flbls), M))
    end.

%% Update capability flags from extern-c return types (host imports returning f64/f32/i64/u64 can introduce floats/BigInts).
% local
xa_be_wasm_caps_exts(Exts, M) ->
    case (Exts =:= nil orelse Exts =:= []) of
        true -> M;
        false ->
            Rt = al_str(xa_ffi_ext_ret(al_car(Exts))),
            M1 = case ((Rt =:= "f64") orelse (Rt =:= "f32")) of
                true -> al_put(al_put(M, "has-f64", true), "uses-heap", true);
                false -> case ((Rt =:= "i64") orelse (Rt =:= "u64") orelse (Rt =:= "int")) of
                    true -> al_put(al_put(M, "has-big", true), "uses-heap", true);
                    false -> M
                end
            end,
            xa_be_wasm_caps_exts(al_cdr(Exts), M1)
    end.

%% Compute closed-world capability and constructible-subtype flags for a shaken wasm32 user module.
xa_be_wasm_analyze_caps(Lmod, Dm, Exps, Exts, BcloFlbls) ->
    M0 = case (is_list(Exts) andalso Exts =/= []) of
        true -> xa_be_wasm_caps_exts(Exts, al_put(#{}, "uses-ffi-cleanup", true));
        false -> #{}
    end,
    M1 = xa_be_wasm_caps_exps(Exps, M0),
    M2 = xa_be_wasm_caps_flbls(BcloFlbls, M1),
    M3 = xa_be_wasm_caps_fns(xa_air_mod_funcs(Lmod), Dm, M2),
    case al_truthy(maps:get("uses-syms", M3, nil)) of
        true -> al_put(M3, "uses-heap", true);
        false -> M3
    end.

%% Build the Wasm32 runtime shaking root list, gating `rt_cstr_to_num` and `rt_u64_to_val` so `rt-set` cleanly
%% detects runtime-internal BigInt producers without false positives.
xa_be_wasm_extra_roots(HasFfi, BcloFlbls, Caps0, Cmod) ->
    R0 = [
        "rt_init_main_tc",
        "rt_intern_buf",
        "rt_old_alloc",
        "rt_b_cons",
        "rt_b_map_from_pairs",
        "rt_b_vec",
        "rt_err_arity_clo",
        "rt_err_notfn",
        "rt_err_not_vec",
        "rt_fatal_str",
        "rt_alloc_clo",
        "rt_rem_slot",
        "rt_arena_enter",
        "rt_arena_exit",
        "rt_arena_exit_mv",
        "rt_arena_unwind_to_depth",
        "rt_ffi_cleanup_unwind",
        "rt_div_zero",
        "rt_err_type",
        "rt_b_error",
        "rt_sb_stack_err",
        "rt_gc_run",
        "rt_w1s_io_err",
        "rt_w1s_chk_cap"
    ],
    R1 = case (al_truthy(HasFfi) orelse al_truthy(maps:get("has-big", Caps0, nil))) of
        true -> al_cons("rt_u64_to_val", R0);
        false -> R0
    end,
    R2 = case (al_truthy(maps:get("has-big", Caps0, nil)) orelse
        al_pairp(xa_cmod_xcmbigord(Cmod)) orelse
        al_pairp(xa_cmod_xcmquos(Cmod))) of
        true -> al_cons("rt_cstr_to_num", R1);
        false -> R1
    end,
    xa_append_fast(xa_obj_rt_extra_roots(nil, HasFfi, BcloFlbls), R2).

%% Scan compiled record bodies for referenced `xsym_*`, `xbig_*`, and `xq_*` data labels into set `m`.
% local
xa_be_wasm_rec_data_lbls(Rev, M) ->
    case (Rev =:= nil orelse Rev =:= []) of
        true -> M;
        false ->
            X = al_car(Rev),
            xa_be_wasm_rec_data_lbls(
                al_cdr(Rev),
                case ((is_list(X) andalso X =/= []) andalso ((al_car(X) =:= a32) orelse (al_car(X) =:= a64))) of
                    true -> al_put(M, al_nth(1, X), true);
                    false -> M
                end
            )
    end.

%% Collect referenced data labels across a list of compiled function records.
% local
xa_be_wasm_recs_data_lbls(Recs, M) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> M;
        false -> xa_be_wasm_recs_data_lbls(al_cdr(Recs), xa_be_wasm_rec_data_lbls(al_nth(4, al_car(Recs)), M))
    end.

%% Filter `(id . val)` entries to those whose `<pfx><id>` label appears in `ref`.
% local
xa_be_wasm_filter_id_ents(Ents, Pfx, Mod, Ref, Acc) ->
    case (Ents =:= nil orelse Ents =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ent = al_car(Ents),
            Lbl = xa_obj_sym(Pfx, al_car(Ent), Mod),
            xa_be_wasm_filter_id_ents(
                al_cdr(Ents),
                Pfx,
                Mod,
                Ref,
                case al_null(maps:get(Lbl, Ref, nil)) of
                    true -> Acc;
                    false -> al_cons(Ent, Acc)
                end
            )
    end.

%% Collect symbol and BigInt labels needed by quoted literal `qv` onto set `ref`.
% local
xa_be_wasm_quote_refs(Qv, Mod, Ref) ->
    case (Qv =:= nil orelse Qv =:= []) of
        true -> Ref;
        false -> case is_atom(Qv) of
            true -> Low = string:lowercase(al_str(Qv)),
            case (Low =:= "t") of
                true -> Ref;
                false ->
                    Hit = xa_sb_get(Low, xa_cmod_xcmsyms(Mod)),
                    case (Hit =:= nil orelse Hit =:= []) of
                        true -> Ref;
                        false -> al_put(Ref, xa_obj_sym("xsym_", al_cdr(Hit), Mod), true)
                    end
            end;
            false -> case (is_number(Qv) andalso (not is_float(Qv)) andalso (not al_truthy(xa_be_a64_fixnum_fits(Qv)))) of
                true -> Hit_1 = xa_sb_get(al_str(Qv), xa_cmod_xcmbigs(Mod)),
                case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                    true -> Ref;
                    false -> al_put(Ref, xa_obj_sym("xbig_", al_cdr(Hit_1), Mod), true)
                end;
                false -> case (is_list(Qv) andalso Qv =/= []) of
                    true -> xa_be_wasm_quote_refs_list(Qv, Mod, Ref);
                    false -> Ref
                end
            end
        end
    end.

%% Collect symbol and BigInt labels across a quoted list spine (including dotted tails).
% local
xa_be_wasm_quote_refs_list(Xs, Mod, Ref) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Ref;
        false -> case (is_list(Xs) andalso Xs =/= []) of
            true -> xa_be_wasm_quote_refs_list(al_cdr(Xs), Mod, xa_be_wasm_quote_refs(al_car(Xs), Mod, Ref));
            false -> xa_be_wasm_quote_refs(Xs, Mod, Ref)
        end
    end.

%% Collect symbol and BigInt labels across all live quotes `quos`.
% local
xa_be_wasm_quotes_refs(Quos, Mod, Ref) ->
    case (Quos =:= nil orelse Quos =:= []) of
        true -> Ref;
        false -> xa_be_wasm_quotes_refs(al_cdr(Quos), Mod, xa_be_wasm_quote_refs(al_cdr(al_car(Quos)), Mod, Ref))
    end.

%% Generate compact `xa_init_program`: loops over packed symbol/BigInt blobs and initializes only live quotes/tops.
%% Records `(live-syms live-bigs live-quos has-init)` in `mc3`; returns `(cons record mc3)`.
xa_be_wasm_gen_init_program_diet(TopFn, Recs, Mc0) ->
    Ref0 = xa_be_wasm_recs_data_lbls(Recs, #{}),
    Cm0 = maps:get("cmod", Mc0, nil),
    Lquos = xa_be_wasm_filter_id_ents(lists:reverse(xa_cmod_xcmquos(Cm0)), "xq_", Cm0, Ref0, nil),
    Mc = xa_be_wasm_q_intern_all(Lquos, Mc0),
    Cm = maps:get("cmod", Mc, nil),
    Ref1 = xa_be_wasm_quotes_refs(Lquos, Cm, Ref0),
    Lsyms = xa_be_wasm_filter_id_ents(lists:reverse(xa_cmod_xcmsymord(Cm)), "xsym_", Cm, Ref1, nil),
    Lbigs = xa_be_wasm_filter_id_ents(lists:reverse(xa_cmod_xcmbigord(Cm)), "xbig_", Cm, Ref1, nil),
    HasTop = ((not al_null(xa_cmod_xcmtops(Cm))) andalso (not al_null(xa_be_wasm_fn_info(TopFn, Mc)))),
    Nsyms = xa_list_len(Lsyms),
    Nbigs = xa_list_len(Lbigs),
    EmptyP = ((Nsyms =:= 0) andalso
        (Nbigs =:= 0) andalso
        (Lquos =:= nil orelse Lquos =:= []) andalso
        (not al_truthy(HasTop))),
    case al_truthy(EmptyP) of
        true ->
            al_cons(["xa_init_program", nil, nil, nil, nil], begin
    _Th1 = Mc,
    _Th2 = xa_be_wasm_mput("live-syms", nil, _Th1),
    _Th3 = xa_be_wasm_mput("live-bigs", nil, _Th2),
    _Th4 = xa_be_wasm_mput("live-quos", nil, _Th3),
    xa_be_wasm_mput("has-init", nil, _Th4)
end);
        false ->
            NeedQ = (is_list(Lquos) andalso Lquos =/= []),
            Fx = case al_truthy(NeedQ) of
                true -> xa_be_wasm_gen_fx(0, 256);
                false -> nil
            end,
            A0 = case al_truthy(NeedQ) of
                true -> xa_be_wasm_pro(Fx, Mc, nil);
                false -> nil
            end,
            A1 = case (Nsyms =:= 0) of
                true -> A0;
                false ->
                    _Th1_1 = A0,
                    _Th2_1 = xa_be_wasm_addr64("xa_wasm_sym_slots_start", 0, _Th1_1),
                    _Th3_1 = xa_obj_wasm_i64_const(Nsyms, _Th2_1),
                    _Th4_1 = xa_be_wasm_addr64("xa_wasm_sym_blob", 0, _Th3_1),
                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_syms_wasm", Mc), _Th4_1)
            end,
            A2 = case (Nbigs =:= 0) of
                true -> A1;
                false ->
                    _Th1_2 = A1,
                    _Th2_2 = xa_be_wasm_addr64("xa_wasm_big_slots_start", 0, _Th1_2),
                    _Th3_2 = xa_obj_wasm_i64_const(Nbigs, _Th2_2),
                    _Th4_2 = xa_be_wasm_addr64("xa_wasm_big_blob", 0, _Th3_2),
                    xa_obj_wasm_call(xa_be_wasm_fidx("rt_init_bigs_wasm", Mc), _Th4_2)
            end,
            R3 = case al_truthy(NeedQ) of
                true -> xa_be_wasm_init_quotes(Lquos, Fx, Mc, A2);
                false -> al_cons(A2, Mc)
            end,
            Mc3 = al_cdr(R3),
            A4 = case al_truthy(HasTop) of
                true ->
                    A = xa_obj_wasm_call(xa_be_wasm_fidx(TopFn, Mc3), al_car(R3)),
                    Info = xa_be_wasm_fn_info(TopFn, Mc3),
                    case al_null(xa_be_wasm_info_rvt(Info)) of
                        true -> A;
                        false -> xa_obj_wasm_drop(xa_be_wasm_call_legacy(Info, A))
                    end;
                false -> al_car(R3)
            end,
            A5 = case al_truthy(NeedQ) of
                true -> xa_be_wasm_epi(Fx, Mc3, A4);
                false -> A4
            end,
            al_cons([
    "xa_init_program",
    nil,
    nil,
    case al_truthy(NeedQ) of
        true -> xa_be_wasm_gen_locals();
        false -> nil
    end,
    A5
], begin
    _Th1_3 = Mc3,
    _Th2_3 = xa_be_wasm_mput("live-syms", Lsyms, _Th1_3),
    _Th3_3 = xa_be_wasm_mput("live-bigs", Lbigs, _Th2_3),
    _Th4_3 = xa_be_wasm_mput("live-quos", Lquos, _Th3_3),
    xa_be_wasm_mput("has-init", true, _Th4_3)
end)
    end.

%% Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
%% Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
%% so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
% local
xa_be_wasm_diet_gc_hooks(UsesSyms, RtSet) ->
    H0 = [
        case al_truthy(UsesSyms) of
            true ->
                [
                    routine,
                    "rt_w1s_gc_sweep_syms_2gen",
                    [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
                    '->',
                    nil,
                    [attrs, noguard],
                    [
                        'let',
                        [[dirty, i64, ['tc-load', 'weak-sym-dirty']]],
                        [
                            'if',
                            ['==', is_maj, 0],
                            ['if', ['==', ['and', dirty, 1], 0], [ret]],
                            ['if', ['==', ['and', dirty, 3], 0], [ret]]
                        ],
                        [
                            'let',
                            [[bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]]],
                            ['if', ['==', bkts, 0], [ret]],
                            [
                                'let*',
                                [
                                    [nsz, i64, ['if', ['and', ['!=', ns, 0], ['u>', ne, ns]], ['-', ne, ns], 0]],
                                    [osz, i64, ['if', ['and', ['!=', is_maj, 0], ['!=', os, 0], ['u>', oe, os]], ['-', oe, os], 0]],
                                    [bp, i64, bkts],
                                    [bend, i64, ['+', bkts, 131072]],
                                    [any_surv, i64, 0]
                                ],
                                [
                                    while,
                                    ['u<', bp, bend],
                                    [
                                        'let',
                                        [[cur, i64, [load, i64, ['i64->ptr', bp], 0]]],
                                        [
                                            'if',
                                            ['!=', cur, 0],
                                            [
                                                'let',
                                                [[pa, i64, bp]],
                                                [
                                                    while,
                                                    ['!=', cur, 0],
                                                    [
                                                        'let',
                                                        [[nxt, i64, [load, i64, ['i64->ptr', cur], 24]]],
                                                        [
                                                            'if',
                                                            ['or', ['u<', ['-', cur, ns], nsz], ['u<', ['-', cur, os], osz]],
                                                            [
                                                                'let',
                                                                [[hdr, i64, [load, i64, ['i64->ptr', cur], 0]]],
                                                                [
                                                                    'if',
                                                                    ['!=', ['and', hdr, 1], 0],
                                                                    [
                                                                        'let',
                                                                        [[mv, i64, ['-', hdr, 1]]],
                                                                        [store, i64, ['i64->ptr', pa], 0, mv],
                                                                        [store, i64, ['i64->ptr', mv], 24, nxt],
                                                                        ['set!', pa, ['+', mv, 24]],
                                                                        ['set!', any_surv, 1]
                                                                    ],
                                                                    [store, i64, ['i64->ptr', pa], 0, nxt]
                                                                ]
                                                            ],
                                                            ['set!', pa, ['+', cur, 24]]
                                                        ],
                                                        ['set!', cur, nxt]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    ['set!', bp, ['+', bp, 8]]
                                ],
                                [
                                    'if',
                                    ['!=', is_maj, 0],
                                    ['tc-store', 'weak-sym-dirty', ['if', ['!=', any_surv, 0], 2, 0]],
                                    [
                                        'if',
                                        ['==', ['tc-load', 'old-start'], 0],
                                        ['tc-store', 'weak-sym-dirty', ['if', ['!=', any_surv, 0], 1, 0]],
                                        [
                                            'tc-store',
                                            'weak-sym-dirty',
                                            ['if', ['or', ['!=', any_surv, 0], ['!=', ['and', dirty, 2], 0]], 2, 0]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ];
            false ->
                [
                    routine,
                    "rt_w1s_gc_sweep_syms_2gen",
                    [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
                    '->',
                    nil,
                    [attrs, noguard],
                    [ret]
                ]
        end,
        [
            routine,
            "rt_w1s_fut_weak_sweep",
            [[tc, i64], [ns, i64], [ne, i64], [os, i64], [oe, i64], [is_maj, i64]],
            '->',
            nil,
            [attrs, noguard],
            [ret]
        ],
        [routine, "rt_w1s_sbin_sweep", [[tc, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_w1s_ring_ok", [[ns, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
        [routine, "rt_w1s_ring_leave", [[os, i64], [oe, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_w1s_ring_cap", nil, '->', [i64], [attrs, noguard], [ret, 0]],
        [
            routine,
            "rt_w1s_thp_hint",
            [[base, i64], [sz, i64], [skip, i64]],
            '->',
            nil,
            [attrs, noguard],
            [ret]
        ],
        [routine, "rt_w1s_thp_hint_heap", [[base, i64], [sz, i64]], '->', nil, [attrs, noguard], [ret]],
        [routine, "rt_w1s_env_old_va_cap", nil, '->', [i64], [attrs, noguard], [ret, -1]]
    ],
    case (not al_null(maps:get("rt_w1s_gc_scan_major_loop", RtSet, nil))) of
        true ->
            al_cons([
    routine,
    "rt_w1s_gc_scan_major_loop_sbin",
    [[scan_s, i64], [to_p_in, i64], [ns, i64], [nsz, i64], [os, i64], [osz, i64]],
    '->',
    [i64],
    [attrs, noguard],
    [tailcall, "rt_w1s_gc_scan_major_loop", scan_s, to_p_in, ns, nsz, os, osz]
], H0);
        false -> H0
    end.

%% Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
% local
xa_be_wasm_diet_sym_core() ->
    [
        [
            routine,
            "rt_wasm_sym_hash",
            [[buf, i64], [n, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[h, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0]], [i, i64, 0]],
                [
                    while,
                    ['<', i, n],
                    [
                        'let*',
                        [
                            [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                            [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                        ],
                        ['set!', h, ['*', ['xor', h, c], 1099511628211]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ],
                [ret, ['xor', h, [shr, h, 33]]]
            ]
        ],
        [
            routine,
            "rt_wasm_intern_hit",
            [[buf, i64], [n, i64], [h, i64]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [
                    [bkts, i64, [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0]],
                    [cur, i64, [load, i64, ['i64->ptr', ['+', bkts, [shl, ['and', h, 16383], 3]]], 0]]
                ],
                [
                    while,
                    ['!=', cur, 0],
                    [
                        'if',
                        ['==', [load, i64, ['i64->ptr', cur], 16], h],
                        [
                            'let*',
                            [
                                [nm, i64, ['-', [load, i64, ['i64->ptr', cur], 8], 2]],
                                [nlen, i64, [load, i64, ['i64->ptr', nm], 8]]
                            ],
                            [
                                'if',
                                ['==', nlen, n],
                                [
                                    'let',
                                    [[k, i64, 0], [eqp, i64, 1]],
                                    [
                                        while,
                                        ['<', k, n],
                                        [
                                            'let*',
                                            [
                                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], k]]],
                                                [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                            ],
                                            [
                                                'if',
                                                ['!=', c, [zext, i64, [load, i8, ['i64->ptr', ['+', nm, 16]], k]]],
                                                [progn, ['set!', eqp, 0], [break]]
                                            ]
                                        ],
                                        ['set!', k, ['+', k, 1]]
                                    ],
                                    ['if', ['!=', eqp, 0], [ret, ['i64->val', ['or', cur, 3]]]]
                                ]
                            ]
                        ]
                    ],
                    ['set!', cur, [load, i64, ['i64->ptr', cur], 24]]
                ],
                [ret, [nil]]
            ]
        ],
        [
            routine,
            "rt_intern_str_wasm",
            [[n, i64]],
            '->',
            [val],
            ['if', ['==', ['tc-load', 'arena-depth'], 0], [tailcall, "rt_str_alloc", n]],
            [
                'let*',
                [
                    [sz, i64, ['and', ['+', ['+', n, 16], 7], -8]],
                    [p, i64, [call, "rt_old_alloc", sz]],
                    [pp, ptr, ['i64->ptr', p]]
                ],
                [store, i64, pp, 0, ['or', [shl, sz, 8], 16]],
                [store, i64, pp, 8, n],
                [ret, ['i64->val', ['or', p, 2]]]
            ]
        ],
        [
            routine,
            "rt_intern_link_wasm",
            [[nm, val], [h, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [in_ar, i64, ['if', ['!=', ['tc-load', 'arena-depth'], 0], 1, 0]],
                    [p, i64, ['if', ['!=', in_ar, 0], [call, "rt_old_alloc", 32], [call, "rt_alloc", 32]]],
                    [pp, ptr, ['i64->ptr', p]],
                    [
                        slot_a,
                        i64,
                        ['+', [load, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0], [shl, ['and', h, 16383], 3]]
                    ],
                    [head, i64, [load, i64, ['i64->ptr', slot_a], 0]]
                ],
                [store, i64, pp, 0, 8216],
                [store, val, pp, 8, nm],
                [store, i64, pp, 16, h],
                [store, i64, pp, 24, head],
                [store, i64, ['i64->ptr', slot_a], 0, p],
                [
                    'tc-store',
                    'weak-sym-dirty',
                    ['or', ['tc-load', 'weak-sym-dirty'], ['if', ['!=', in_ar, 0], 2, 1]]
                ],
                [ret, ['i64->val', ['or', p, 3]]]
            ]
        ],
        [
            routine,
            "rt_intern_buf_ptr",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [
                'let*',
                [[h, i64, [call, "rt_wasm_sym_hash", buf, n]], [hit, val, [call, "rt_wasm_intern_hit", buf, n, h]]],
                ['if', ['!=', ['val->i64', hit], 7], [ret, hit]],
                [
                    'if',
                    ['==', n, 0],
                    [tailcall, "rt_intern_link_wasm", [load, val, ['i64->ptr', ['sym-addr', "rt_val_empty_str"]], 0], h]
                ],
                [
                    'if',
                    ['<=', n, 512],
                    [
                        'let',
                        [[tmp, ptr, [alloca, 512]], [i, i64, 0]],
                        [
                            while,
                            ['<', i, n],
                            [
                                'let*',
                                [
                                    [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                                    [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                ],
                                [store, i8, tmp, i, [trunc, i8, c]],
                                ['set!', i, ['+', i, 1]]
                            ]
                        ],
                        [
                            'let',
                            [[nm, val, [call, "rt_intern_str_wasm", n]]],
                            [memcpy, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], tmp, n],
                            [tailcall, "rt_intern_link_wasm", nm, h]
                        ]
                    ]
                ],
                [
                    'let',
                    [[nm, val, [call, "rt_intern_str_wasm", n]], [i, i64, 0]],
                    [
                        while,
                        ['<', i, n],
                        [
                            'let*',
                            [
                                [c0, i64, [zext, i64, [load, i8, ['i64->ptr', buf], i]]],
                                [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                            ],
                            [store, i8, ['i64->ptr', ['+', ['-', ['val->i64', nm], 2], 16]], i, [trunc, i8, c]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    [tailcall, "rt_intern_link_wasm", nm, h]
                ]
            ]
        ],
        [
            routine,
            "rt_intern_buf",
            [[buf, i64], [n, i64]],
            '->',
            [val],
            [tailcall, "rt_intern_buf_ptr", buf, n]
        ]
    ].

%% Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
% local
xa_be_wasm_diet_sym_routines(HasCstrNum) ->
    Tail = [
        [
            routine,
            "rt_b_string_to_symbol",
            [[s, val]],
            '->',
            [val],
            [
                'let',
                [[ws, i64, ['val->i64', s]]],
                ['if', ['!=', ['and', ws, 7], 2], [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]],
                [
                    'let',
                    [[slen, i64, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]]],
                    ['if', ['<=', slen, 512], [tailcall, "rt_intern_buf_ptr", ['+', ['-', ws, 2], 16], slen]],
                    [
                        'let*',
                        [
                            [h, i64, [call, "rt_wasm_sym_hash", ['+', ['-', ws, 2], 16], slen]],
                            [hit, val, [call, "rt_wasm_intern_hit", ['+', ['-', ws, 2], 16], slen, h]]
                        ],
                        ['if', ['!=', ['val->i64', hit], 7], [ret, hit]],
                        [
                            'let',
                            [[nm, val, [call, "rt_intern_str_wasm", slen]], [i, i64, 0]],
                            [
                                'let',
                                [
                                    [src, i64, ['+', ['-', ['val->i64', s], 2], 16]],
                                    [dst, i64, ['+', ['-', ['val->i64', nm], 2], 16]]
                                ],
                                [
                                    while,
                                    ['<', i, slen],
                                    [
                                        'let*',
                                        [
                                            [c0, i64, [zext, i64, [load, i8, ['i64->ptr', src], i]]],
                                            [c, i64, ['if', ['and', ['>=', c0, 65], ['<=', c0, 90]], ['+', c0, 32], c0]]
                                        ],
                                        [store, i8, ['i64->ptr', dst], i, [trunc, i8, c]],
                                        ['set!', i, ['+', i, 1]]
                                    ]
                                ]
                            ],
                            [tailcall, "rt_intern_link_wasm", nm, h]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_str_range_to_sym",
            [[s, val], [i, val], [j, val]],
            '->',
            [val],
            [
                'let',
                [[wi, i64, ['val->i64', i]], [wj, i64, ['val->i64', j]]],
                [
                    'if',
                    ['or', ['!=', ['and', wi, 7], 0], ['!=', ['and', wj, 7], 0]],
                    [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                ],
                [
                    'let*',
                    [
                        [si, i64, [sar, wi, 3]],
                        [sj, i64, [sar, wj, 3]],
                        [ws, i64, ['val->i64', s]],
                        [ts, i64, ['and', ws, 7]],
                        [bstr, val, s],
                        [off, i64, 0],
                        [slen, i64, 0]
                    ],
                    [
                        'if',
                        ['==', ts, 2],
                        ['set!', slen, [load, i64, ['i64->ptr', ['-', ws, 2]], 8]],
                        [
                            'if',
                            ['and', ['==', ts, 5], ['==', ['and', [load, i64, ['i64->ptr', ['-', ws, 5]], 0], 248], 200]],
                            [
                                'let',
                                [[sp, ptr, ['i64->ptr', ['-', ws, 5]]]],
                                ['set!', bstr, [load, val, sp, 8]],
                                ['set!', off, [load, i64, sp, 16]],
                                ['set!', slen, [load, i64, sp, 24]]
                            ],
                            [progn, ['call-void', "rt_err_not_str"], [ret, [nil]]]
                        ]
                    ],
                    [
                        'if',
                        ['or', ['<', si, 0], ['>', si, sj], ['>', sj, slen]],
                        [progn, ['call-void', "rt_prim_oob"], [ret, [nil]]]
                    ],
                    [
                        'let',
                        [[rlen, i64, ['-', sj, si]]],
                        [
                            'if',
                            ['<=', rlen, 512],
                            [
                                tailcall,
                                "rt_intern_buf_ptr",
                                ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si],
                                rlen
                            ]
                        ],
                        [
                            'let',
                            [[tmp, val, [call, "rt_str_alloc", rlen]]],
                            [
                                memcpy,
                                ['i64->ptr', ['+', ['-', ['val->i64', tmp], 2], 16]],
                                ['i64->ptr', ['+', ['+', ['-', ['val->i64', bstr], 2], ['+', 16, off]], si]],
                                rlen
                            ],
                            [tailcall, "rt_b_string_to_symbol", tmp]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_init_syms_wasm",
            [[slots, i64], [cnt, i64], [blob, i64]],
            '->',
            nil,
            [
                'let',
                [[i, i64, 0], [p, i64, blob]],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [n, i64, [zext, i64, [load, i32, ['i64->ptr', p], 0]]],
                            [sv, val, [call, "rt_intern_buf_ptr", ['+', p, 4], n]]
                        ],
                        [store, val, ['i64->ptr', ['+', slots, [shl, i, 3]]], 0, sv],
                        ['set!', p, ['+', ['+', p, 4], n]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ]
    ],
    xa_append_fast(
        xa_be_wasm_diet_sym_core(),
        case al_truthy(HasCstrNum) of
            true ->
                al_cons([
            routine,
            "rt_init_bigs_wasm",
            [[slots, i64], [cnt, i64], [blob, i64]],
            '->',
            nil,
            [
                'let',
                [[i, i64, 0], [p, i64, blob]],
                [
                    while,
                    ['<', i, cnt],
                    [
                        'let*',
                        [
                            [n, i64, [zext, i64, [load, i32, ['i64->ptr', p], 0]]],
                            [bv, val, [call, "rt_cstr_to_num", ['+', p, 4], n]]
                        ],
                        [store, val, ['i64->ptr', ['+', slots, [shl, i, 3]]], 0, bv],
                        ['set!', p, ['+', ['+', p, 4], n]],
                        ['set!', i, ['+', i, 1]]
                    ]
                ]
            ]
        ], Tail);
            false -> Tail
        end
    ).

%% Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
%% and skips unused nursery mmap when `uses-heap` is nil.
% local
xa_be_wasm_diet_init_tc_routine(UsesSyms, UsesHeap) ->
    [
        routine,
        "rt_init_main_tc",
        [[argc, i64], [argv, i64], [nursery_bytes, i64]],
        '->',
        nil,
        [attrs, noguard],
        case al_truthy(UsesHeap) of
            true ->
                [
                    'let',
                    [[nur, i64, [call, "rt_pal_mmap_anon_raw", nursery_bytes]]],
                    ['if', ['or', ['<=', nur, 0], ['u>', nur, -4096]], ['call-void', "rt_pal_exit", 1]],
                    [store, i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0, nursery_bytes],
                    [
                        'let',
                        [['end', i64, ['+', nur, nursery_bytes]]],
                        ['tc-store', 'nursery-start', nur],
                        ['tc-store', 'nursery-end', 'end'],
                        ['tc-store', 'nursery-size', nursery_bytes],
                        ['tc-store', 'semi-size', nursery_bytes],
                        ['tc-store', 'ffi-saved-hp', nur],
                        ['tc-store', 'ffi-saved-hl', 'end'],
                        ['hp-set', nur],
                        ['hl-set', 'end']
                    ]
                ];
            false -> [store, i64, ['i64->ptr', ['sym-addr', "rt_semi_size"]], 0, nursery_bytes]
        end,
        [store, i64, ['i64->ptr', ['sym-addr', "rt_hash_seed"]], 0, -7046029254386353131],
        [
            store,
            i64,
            ['i64->ptr', ['sym-addr', "rt_val_empty_str"]],
            0,
            ['+', ['sym-addr', "rt_str_empty"], 2]
        ],
        case al_truthy(UsesSyms) of
            true ->
                [
                    progn,
                    [
                        'let',
                        [[tab, i64, [call, "rt_pal_mmap_anon_raw", 135168]]],
                        ['if', ['or', ['<=', tab, 0], ['u>', tab, -4096]], ['call-void', "rt_pal_exit", 1]],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_sym_buckets"]], 0, tab]
                    ],
                    [
                        'let',
                        [[tv, val, [call, "rt_intern_buf_ptr", ['+', ['sym-addr', "rt_wasm_static_str_t"], 16], 1]]],
                        [store, val, ['i64->ptr', ['sym-addr', "rt_val_t"]], 0, tv]
                    ]
                ];
            false ->
                [
                    progn,
                    [
                        store,
                        i64,
                        ['i64->ptr', ['sym-addr', "rt_wasm_static_sym_t"]],
                        8,
                        ['+', ['sym-addr', "rt_wasm_static_str_t"], 2]
                    ],
                    [
                        store,
                        i64,
                        ['i64->ptr', ['sym-addr', "rt_val_t"]],
                        0,
                        ['+', ['sym-addr', "rt_wasm_static_sym_t"], 3]
                    ]
                ]
        end,
        ['tc-store', 'ffi-saved-hp', ['hp-get']],
        ['tc-store', 'ffi-saved-hl', ['hl-get']],
        ['tc-store', 'ffi-tramp-prev', 1]
    ].

%% Compact `rt_b_number_to_string` keeping fast portable `rt_w1n_fmt_u64` while dropping the 2.4 KiB `rt_d_w1n_i100_strs`
%% table and pruning `rt_w1n_fmt_big` when `has-big` is provably false.
% local
xa_be_wasm_diet_fmt_num_routines(HasBig) ->
    [
        [
            routine,
            "rt_b_number_to_string",
            [[n, val]],
            '->',
            [val],
            [attrs, noguard],
            [
                'let',
                [[w, i64, ['val->i64', n]]],
                [
                    'if',
                    ['==', ['and', w, 7], 0],
                    [
                        'let',
                        [[mask, i64, [sar, w, 63]], [x, i64, [sar, w, 3]]],
                        [tailcall, "rt_w1n_fmt_u64", ['-', ['xor', x, mask], mask], ['and', mask, 1]]
                    ]
                ],
                case al_truthy(HasBig) of
                    true -> ['if', ['==', ['and', w, 7], 6], [tailcall, "rt_w1n_fmt_big", n]];
                    false -> ['set!', w, w]
                end,
                ['call-void', "rt_err_not_num"],
                [ret, [nil]]
            ]
        ]
    ].

%% Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
% local
xa_be_wasm_diet_strbuf_i64_routines() ->
    [
        [
            routine,
            "rt_w1d_strbuf_push_i64",
            [[sb, val], [value, val], [unique, i64]],
            '->',
            [val],
            [
                'let*',
                [
                    [x, i64, [call, "rt_w1d_val_to_i64", value]],
                    [neg, i64, ['if', ['<', x, 0], 1, 0]],
                    [u, i64, ['if', ['<', x, 0], ['-', 0, x], x]],
                    [buf, ptr, [alloca, 24]],
                    [idx, i64, 24]
                ],
                [
                    'if',
                    ['==', u, 0],
                    [progn, ['set!', idx, 23], [store, i8, buf, 23, [trunc, i8, 48]]],
                    [
                        while,
                        ['!=', u, 0],
                        ['set!', idx, ['-', idx, 1]],
                        [store, i8, buf, idx, [trunc, i8, ['+', [urem, u, 10], 48]]],
                        ['set!', u, [udiv, u, 10]]
                    ]
                ],
                [
                    'if',
                    ['!=', neg, 0],
                    [progn, ['set!', idx, ['-', idx, 1]], [store, i8, buf, idx, [trunc, i8, 45]]]
                ],
                [
                    'let',
                    [[cnt, i64, ['-', 24, idx]]],
                    [
                        'let-mv',
                        [[out, val], [n, i64]],
                        [call, "rt_w1d_strbuf_reserve", sb, cnt, unique],
                        [
                            'let',
                            [[p, ptr, ['i64->ptr', ['val->i64', out]]]],
                            [memcpy, ['ptr+', p, ['+', n, 19]], ['ptr+', buf, idx], cnt],
                            [store, i64, p, 3, ['+', n, cnt]],
                            [ret, out]
                        ]
                    ]
                ]
            ]
        ],
        [
            routine,
            "rt_fbip_strbuf_push_i64",
            [[sb, val], [x, val]],
            '->',
            [val],
            [attrs, noguard],
            [tailcall, "rt_w1d_strbuf_push_i64", sb, x, 1]
        ]
    ].

%% Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
% local
xa_be_wasm_diet_crc32c_routines() ->
    [
        [
            routine,
            "rt_crc32c_sw",
            [[seed, i64], [base, i64], [len, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let',
                [[tab, i64, ['sym-addr', "rt_wasm_crc32c_tab"]]],
                [
                    'if',
                    ['==', [load, i64, ['i64->ptr', ['sym-addr', "rt_wasm_crc32c_init"]], 0], 0],
                    [
                        'let',
                        [[i, i64, 0]],
                        [
                            while,
                            ['<', i, 256],
                            [
                                'let',
                                [[c, i64, i], [k, i64, 0]],
                                [
                                    while,
                                    ['<', k, 8],
                                    ['set!', c, ['if', ['!=', ['and', c, 1], 0], ['xor', [shr, c, 1], 2197175160], [shr, c, 1]]],
                                    ['set!', k, ['+', k, 1]]
                                ],
                                [store, i32, ['i64->ptr', tab], [shl, i, 2], [trunc, i32, c]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        ['set!', i, 0],
                        [
                            while,
                            ['<', i, 256],
                            [
                                'let*',
                                [
                                    [c0, i64, [zext, i64, [load, i32, ['i64->ptr', tab], [shl, i, 2]]]],
                                    [
                                        c1,
                                        i64,
                                        ['xor', [shr, c0, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', c0, 255], 2]]]]
                                    ],
                                    [
                                        c2,
                                        i64,
                                        ['xor', [shr, c1, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', c1, 255], 2]]]]
                                    ],
                                    [
                                        c3,
                                        i64,
                                        ['xor', [shr, c2, 8], [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', c2, 255], 2]]]]
                                    ]
                                ],
                                [store, i32, ['i64->ptr', ['+', tab, 1024]], [shl, i, 2], [trunc, i32, c1]],
                                [store, i32, ['i64->ptr', ['+', tab, 2048]], [shl, i, 2], [trunc, i32, c2]],
                                [store, i32, ['i64->ptr', ['+', tab, 3072]], [shl, i, 2], [trunc, i32, c3]]
                            ],
                            ['set!', i, ['+', i, 1]]
                        ],
                        [store, i64, ['i64->ptr', ['sym-addr', "rt_wasm_crc32c_init"]], 0, 1]
                    ]
                ],
                [
                    'let',
                    [
                        [crc, i64, ['xor', ['and', seed, 4294967295], 4294967295]],
                        [pos, i64, 0],
                        [lim4, i64, ['-', len, 3]]
                    ],
                    [
                        while,
                        ['<', pos, lim4],
                        [
                            'let*',
                            [
                                [w, i64, ['xor', crc, [zext, i64, [load, i32, ['i64->ptr', base], pos]]]],
                                [t3, i64, [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 3072]], [shl, ['and', w, 255], 2]]]],
                                [
                                    t2,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 2048]], [shl, ['and', [shr, w, 8], 255], 2]]]
                                ],
                                [
                                    t1,
                                    i64,
                                    [zext, i64, [load, i32, ['i64->ptr', ['+', tab, 1024]], [shl, ['and', [shr, w, 16], 255], 2]]]
                                ],
                                [t0, i64, [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', [shr, w, 24], 255], 2]]]]
                            ],
                            ['set!', crc, ['xor', ['xor', t3, t2], ['xor', t1, t0]]],
                            ['set!', pos, ['+', pos, 4]]
                        ]
                    ],
                    [
                        while,
                        ['<', pos, len],
                        [
                            'let',
                            [[b, i64, [zext, i64, [load, i8, ['i64->ptr', base], pos]]]],
                            [
                                'set!',
                                crc,
                                [
                                    'xor',
                                    [shr, crc, 8],
                                    [zext, i64, [load, i32, ['i64->ptr', tab], [shl, ['and', ['xor', crc, b], 255], 2]]]
                                ]
                            ],
                            ['set!', pos, ['+', pos, 1]]
                        ]
                    ],
                    [ret, ['xor', ['and', crc, 4294967295], 4294967295]]
                ]
            ]
        ]
    ].

%% Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks.
% local
xa_be_wasm_diet_error_routines() ->
    [
        [
            routine,
            "rt_b_error",
            [[argc, i64], [argv, ptr]],
            '->',
            nil,
            [attrs, noguard, noreturn],
            [
                'let',
                [[av, i64, ['ptr->i64', argv]], [i, i64, 0]],
                ['call-void', "rt_restore_heap_regs"],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_err_pfx"]],
                ['if', ['<=', argc, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_msg_error"]]],
                [
                    while,
                    ['<', i, argc],
                    ['if', ['>', i, 0], ['call-void', "rt_write_cstr", 2, [data, "rt_d_sp"]]],
                    [
                        'let*',
                        [
                            [a, val, [loadx, val, ['i64->ptr', av], i, 8, 0]],
                            [s, val, ['if', ['==', ['and', ['val->i64', a], 7], 2], a, [call, "rt_b_format_sexp", a]]]
                        ],
                        ['call-void', "rt_write_cstr", 2, s]
                    ],
                    ['set!', i, ['+', i, 1]]
                ],
                ['call-void', "rt_write_cstr", 2, [data, "rt_d_nl"]],
                ['sys-void', exit_group, 1],
                [ret]
            ]
        ]
    ].

%% Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
% local
xa_be_wasm_diet_has_nan_routines(HasFlt) ->
    case (not al_truthy(HasFlt)) of
        true ->
            [
                [routine, "rt_w1d_has_nan", [[root_w, i64]], '->', [i64], [attrs, noguard], [ret, 0]],
                [routine, "rt_w1d_eq_self_fast", [[w, i64]], '->', [i64], [attrs, noguard], [ret, 1]]
            ];
        false ->
            [
                [
                    routine,
                    "rt_wasm_nan_vis",
                    [[w, i64], [st, ptr]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let*',
                        [[vp, i64, [load, i64, st, 0]], [vc, i64, [load, i64, st, 8]], [vl, i64, [load, i64, st, 16]]],
                        [
                            'if',
                            ['>=', ['+', vl, vl], vc],
                            [
                                'let*',
                                [
                                    [nc, i64, ['if', ['==', vc, 64], 512, [shl, vc, 1]]],
                                    [nv, i64, [sys, mmap, 0, [shl, nc, 3], 3, 34, -1, 0]]
                                ],
                                ['if', ['or', ['<=', nv, 0], ['u>', nv, -4096]], [ret, -1]],
                                [
                                    'let',
                                    [[j, i64, 0], [nm, i64, ['-', nc, 1]]],
                                    [
                                        while,
                                        ['<', j, vc],
                                        [
                                            'let',
                                            [[k, i64, [loadx, i64, ['i64->ptr', vp], j, 8, 0]]],
                                            [
                                                'if',
                                                ['!=', k, 0],
                                                [
                                                    'let',
                                                    [[sl, i64, ['and', ['*', [shr, k, 3], -7046029254386353131], nm]]],
                                                    [
                                                        while,
                                                        ['!=', [loadx, i64, ['i64->ptr', nv], sl, 8, 0], 0],
                                                        ['set!', sl, ['and', ['+', sl, 1], nm]]
                                                    ],
                                                    [storex, i64, ['i64->ptr', nv], sl, 8, 0, k]
                                                ]
                                            ]
                                        ],
                                        ['set!', j, ['+', j, 1]]
                                    ]
                                ],
                                ['if', ['!=', vc, 64], ['sys-void', munmap, vp, [shl, vc, 3]]],
                                ['set!', vp, nv],
                                ['set!', vc, nc],
                                [store, i64, st, 0, vp],
                                [store, i64, st, 8, vc]
                            ]
                        ],
                        [
                            'let*',
                            [[msk, i64, ['-', vc, 1]], [sl, i64, ['and', ['*', [shr, w, 3], -7046029254386353131], msk]]],
                            [
                                while,
                                ['==', 1, 1],
                                [
                                    'let',
                                    [[e, i64, [loadx, i64, ['i64->ptr', vp], sl, 8, 0]]],
                                    ['if', ['==', e, w], [ret, 1]],
                                    [
                                        'if',
                                        ['==', e, 0],
                                        [progn, [storex, i64, ['i64->ptr', vp], sl, 8, 0, w], [store, i64, st, 16, ['+', vl, 1]], [ret, 0]]
                                    ],
                                    ['set!', sl, ['and', ['+', sl, 1], msk]]
                                ]
                            ],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    routine,
                    "rt_wasm_nan_push",
                    [[w, i64], [st, ptr]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let',
                        [[tg, i64, ['and', w, 7]]],
                        ['if', ['and', ['!=', tg, 1], ['!=', tg, 5]], [ret, 0]],
                        [
                            'let',
                            [[sp, i64, [load, i64, st, 24]], [sc, i64, [load, i64, st, 32]], [sl, i64, [load, i64, st, 40]]],
                            [
                                'if',
                                ['>=', sl, sc],
                                [
                                    'let*',
                                    [
                                        [nc, i64, ['if', ['==', sc, 64], 512, [shl, sc, 1]]],
                                        [ns, i64, [sys, mmap, 0, [shl, nc, 3], 3, 34, -1, 0]]
                                    ],
                                    ['if', ['or', ['<=', ns, 0], ['u>', ns, -4096]], [ret, 1]],
                                    [memcpy, ['i64->ptr', ns], ['i64->ptr', sp], [shl, sl, 3]],
                                    ['if', ['!=', sc, 64], ['sys-void', munmap, sp, [shl, sc, 3]]],
                                    ['set!', sp, ns],
                                    ['set!', sc, nc],
                                    [store, i64, st, 24, sp],
                                    [store, i64, st, 32, sc]
                                ]
                            ],
                            [storex, i64, ['i64->ptr', sp], sl, 8, 0, w],
                            [store, i64, st, 40, ['+', sl, 1]],
                            [ret, 0]
                        ]
                    ]
                ],
                [
                    routine,
                    "rt_w1d_has_nan",
                    [[root_w, i64]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let',
                        [[tg0, i64, ['and', root_w, 7]]],
                        ['if', ['and', ['!=', tg0, 1], ['!=', tg0, 5]], [ret, 0]],
                        [
                            'let*',
                            [[vbuf, ptr, [alloca, 512]], [sbuf, ptr, [alloca, 512]], [st, ptr, [alloca, 48]], [res, i64, 0]],
                            [memset, vbuf, [trunc, i8, 0], 512],
                            [store, i64, st, 0, ['ptr->i64', vbuf]],
                            [store, i64, st, 8, 64],
                            [store, i64, st, 16, 0],
                            [store, i64, st, 24, ['ptr->i64', sbuf]],
                            [store, i64, st, 32, 64],
                            [store, i64, st, 40, 1],
                            [store, i64, sbuf, 0, root_w],
                            [
                                while,
                                ['>', [load, i64, st, 40], 0],
                                [
                                    'let*',
                                    [
                                        [sl, i64, ['-', [load, i64, st, 40], 1]],
                                        [cur, i64, [loadx, i64, ['i64->ptr', [load, i64, st, 24]], sl, 8, 0]],
                                        [tg, i64, ['and', cur, 7]]
                                    ],
                                    [store, i64, st, 40, sl],
                                    [
                                        'if',
                                        ['==', tg, 1],
                                        [
                                            'let',
                                            [[vr, i64, [call, "rt_wasm_nan_vis", cur, st]]],
                                            ['if', ['<', vr, 0], [progn, ['set!', res, 4], [break]]],
                                            [
                                                'if',
                                                ['==', vr, 0],
                                                [
                                                    'let',
                                                    [[pp, ptr, ['i64->ptr', ['-', cur, 1]]]],
                                                    [
                                                        'if',
                                                        [
                                                            'or',
                                                            ['!=', [call, "rt_wasm_nan_push", [load, i64, pp, 16], st], 0],
                                                            ['!=', [call, "rt_wasm_nan_push", [load, i64, pp, 8], st], 0]
                                                        ],
                                                        [progn, ['set!', res, 4], [break]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            'if',
                                            ['==', tg, 5],
                                            [
                                                'let*',
                                                [
                                                    [op, ptr, ['i64->ptr', ['-', cur, 5]]],
                                                    [hdr, i64, [load, i64, op, 0]],
                                                    [sub, i64, ['and', hdr, 248]]
                                                ],
                                                [
                                                    'if',
                                                    ['==', sub, 216],
                                                    [
                                                        'let',
                                                        [[fv, f64, [load, f64, op, 8]]],
                                                        ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                    ],
                                                    [
                                                        'if',
                                                        ['or', ['==', sub, 56], ['==', sub, 88], ['==', sub, 120]],
                                                        [
                                                            'let',
                                                            [[vr, i64, [call, "rt_wasm_nan_vis", cur, st]]],
                                                            ['if', ['<', vr, 0], [progn, ['set!', res, 4], [break]]],
                                                            [
                                                                'if',
                                                                ['==', vr, 0],
                                                                [
                                                                    'let',
                                                                    [
                                                                        [n, i64, ['if', ['==', sub, 120], [shr, ['-', [shr, hdr, 8], 16], 3], [load, i64, op, 8]]],
                                                                        [k, i64, 0]
                                                                    ],
                                                                    [
                                                                        'if',
                                                                        ['and', ['==', sub, 120], ['!=', [call, "rt_wasm_nan_push", [load, i64, op, 8], st], 0]],
                                                                        [progn, ['set!', res, 4], [break]]
                                                                    ],
                                                                    [
                                                                        while,
                                                                        ['<', k, n],
                                                                        [
                                                                            'let',
                                                                            [
                                                                                [
                                                                                    fv,
                                                                                    f64,
                                                                                    ['if', ['==', sub, 88], ['f32->f64', [loadx, f32, op, k, 4, 16]], [loadx, f64, op, k, 8, 16]]
                                                                                ]
                                                                            ],
                                                                            ['if', ['not', ['f-ord', fv, fv]], [progn, ['set!', res, 1], [break]]]
                                                                        ],
                                                                        ['set!', k, ['+', k, 1]]
                                                                    ],
                                                                    ['if', ['!=', res, 0], [break]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            'if',
                                                            ['==', sub, 168],
                                                            [
                                                                'let',
                                                                [[rh, i64, [load, i64, op, 16]]],
                                                                [
                                                                    'if',
                                                                    ['and', ['>', [load, i64, op, 8], 0], ['!=', rh, 7]],
                                                                    ['if', ['!=', [call, "rt_wasm_nan_push", rh, st], 0], [progn, ['set!', res, 4], [break]]]
                                                                ]
                                                            ],
                                                            [
                                                                'if',
                                                                ['or', ['==', sub, 104], ['==', sub, 232]],
                                                                [
                                                                    'let',
                                                                    [[vr, i64, [call, "rt_wasm_nan_vis", cur, st]]],
                                                                    ['if', ['<', vr, 0], [progn, ['set!', res, 4], [break]]],
                                                                    [
                                                                        'if',
                                                                        ['==', vr, 0],
                                                                        [
                                                                            'let',
                                                                            [
                                                                                [n, i64, ['if', ['==', sub, 104], [load, i64, op, 8], [shr, ['-', [shr, hdr, 8], 16], 3]]],
                                                                                [k, i64, 0]
                                                                            ],
                                                                            [
                                                                                while,
                                                                                ['<', k, n],
                                                                                [
                                                                                    'if',
                                                                                    ['!=', [call, "rt_wasm_nan_push", [loadx, i64, op, k, 8, 16], st], 0],
                                                                                    [progn, ['set!', res, 4], [break]]
                                                                                ],
                                                                                ['set!', k, ['+', k, 1]]
                                                                            ],
                                                                            ['if', ['!=', res, 0], [break]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                'if',
                                ['!=', [load, i64, st, 8], 64],
                                ['sys-void', munmap, [load, i64, st, 0], [shl, [load, i64, st, 8], 3]]
                            ],
                            [
                                'if',
                                ['!=', [load, i64, st, 32], 64],
                                ['sys-void', munmap, [load, i64, st, 24], [shl, [load, i64, st, 32], 3]]
                            ],
                            ['if', ['==', res, 4], [progn, ['call-void', "rt_gc_oom"], [ret, 0]]],
                            [ret, res]
                        ]
                    ]
                ],
                [
                    routine,
                    "rt_w1d_eq_self_fast",
                    [[w, i64]],
                    '->',
                    [i64],
                    [attrs, noguard],
                    [
                        'let',
                        [[tg, i64, ['and', w, 7]]],
                        ['if', ['and', ['!=', tg, 1], ['!=', tg, 5]], [ret, 1]],
                        [ret, ['if', ['==', [call, "rt_w1d_has_nan", w], 0], 1, 0]]
                    ]
                ]
            ]
    end.

%% Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
% local
xa_be_wasm_diet_put_routine(Caps, RtSet) ->
    A0 = case (al_truthy(maps:get("has-u8v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_u8_vec_set", RtSet, nil)))) of
        true -> [['if', ['==', sub, 248], [tailcall, "rt_b_u8_vec_set", col, k, v]]];
        false -> nil
    end,
    A1 = case (al_truthy(maps:get("has-i32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i32_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 184], [tailcall, "rt_b_i32_vec_set", col, k, v]], A0);
        false -> A0
    end,
    A2 = case (al_truthy(maps:get("has-f32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f32_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 88], [tailcall, "rt_b_f32_vec_set", col, k, v]], A1);
        false -> A1
    end,
    A3 = case (al_truthy(maps:get("has-f64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 56], [tailcall, "rt_b_f64_vec_set", col, k, v]], A2);
        false -> A2
    end,
    A4 = case (al_truthy(maps:get("has-i64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i64_vec_set", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 136], [tailcall, "rt_b_i64_vec_set", col, k, v]], A3);
        false -> A3
    end,
    A5 = case ((al_truthy(maps:get("has-vec", Caps, nil)) orelse
            al_truthy(maps:get("has-f64s", Caps, nil)) orelse
            al_truthy(maps:get("has-i64s", Caps, nil))) andalso
        (not al_null(maps:get("rt_b_vec_set", RtSet, nil)))) of
        true ->
            al_cons([
    'if',
    ['or', ['==', sub, 104], ['==', sub, 120], ['==', sub, 152]],
    [tailcall, "rt_b_vec_set", col, k, v]
], A4);
        false -> A4
    end,
    A6 = case (al_truthy(maps:get("has-map", Caps, nil)) andalso
        (not al_null(maps:get("rt_w1d_map_put_unchecked", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 168], [tailcall, "rt_w1d_map_put_unchecked", col, k, v]], A5);
        false -> A5
    end,
    [
        routine,
        "rt_b_put",
        [[col, val], [k, val], [v, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
            case (A6 =:= nil orelse A6 =:= []) of
                true -> ['set!', tg, tg];
                false ->
                    [
                        'if',
                        ['==', tg, 5],
                        ['let' | al_cons([[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]], A6)]
                    ]
            end,
            [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_put"], w]
        ]
    ].

%% Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
% local
xa_be_wasm_diet_at_routine(Caps, RtSet) ->
    A0 = case (al_truthy(maps:get("has-u8v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_u8_vec_ref", RtSet, nil)))) of
        true -> [['if', ['==', sub, 248], [tailcall, "rt_b_u8_vec_ref", col, idx]]];
        false -> nil
    end,
    A1 = case (al_truthy(maps:get("has-i32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i32_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 184], [tailcall, "rt_b_i32_vec_ref", col, idx]], A0);
        false -> A0
    end,
    A2 = case (al_truthy(maps:get("has-f32v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f32_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 88], [tailcall, "rt_b_f32_vec_ref", col, idx]], A1);
        false -> A1
    end,
    A3 = case (al_truthy(maps:get("has-f64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 56], [tailcall, "rt_b_f64_vec_ref", col, idx]], A2);
        false -> A2
    end,
    A4 = case (al_truthy(maps:get("has-i64v", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_i64_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 136], [tailcall, "rt_b_i64_vec_ref", col, idx]], A3);
        false -> A3
    end,
    A5 = case (al_truthy(maps:get("has-slice", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_slice_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 200], [tailcall, "rt_b_slice_ref", col, idx]], A4);
        false -> A4
    end,
    A6 = case (al_truthy(maps:get("has-i64s", Caps, nil)) andalso
        (not al_null(maps:get("rt_w1d_raws_at", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 152], [tailcall, "rt_w1d_raws_at", col, idx, 1]], A5);
        false -> A5
    end,
    A7 = case (al_truthy(maps:get("has-f64s", Caps, nil)) andalso
        (not al_null(maps:get("rt_w1d_raws_at", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 120], [tailcall, "rt_w1d_raws_at", col, idx, 0]], A6);
        false -> A6
    end,
    A8 = case (al_truthy(maps:get("has-vec", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_vec_ref", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 104], [tailcall, "rt_b_vec_ref", col, idx]], A7);
        false -> A7
    end,
    [
        routine,
        "rt_b_at",
        [[col, val], [idx, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', col]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 2], [tailcall, "rt_b_char_code_at", col, idx]],
            ['if', ['or', ['==', tg, 1], ['==', w, 7]], [tailcall, "rt_b_nth", idx, col]],
            case (A8 =:= nil orelse A8 =:= []) of
                true -> ['set!', tg, tg];
                false ->
                    [
                        'if',
                        ['==', tg, 5],
                        ['let' | al_cons([[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]], A8)]
                    ]
            end,
            [tailcall, "rt_w1d_err_expects_val", [data, "rt_d_ef_at"], w]
        ]
    ].

%% Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
% local
xa_be_wasm_diet_str_routine(Caps, RtSet) ->
    A0 = case (al_truthy(maps:get("has-f64", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_to_str", RtSet, nil)))) of
        true -> [['if', ['==', sub, 216], [tailcall, "rt_b_f64_to_str", x]]];
        false -> nil
    end,
    A1 = case (al_truthy(maps:get("has-slice", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_slice_to_string", RtSet, nil)))) of
        true -> al_cons(['if', ['==', sub, 200], [tailcall, "rt_b_slice_to_string", x]], A0);
        false -> A0
    end,
    [
        routine,
        "rt_b_str",
        [[x, val]],
        '->',
        [val],
        [attrs, noguard],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', tg, 2], [ret, x]],
            ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [tailcall, "rt_b_number_to_string", x]],
            ['if', ['or', ['==', tg, 3], ['==', w, 7]], [tailcall, "rt_b_symbol_to_string", x]],
            case (A1 =:= nil orelse A1 =:= []) of
                true -> ['set!', tg, tg];
                false ->
                    [
                        'if',
                        ['==', tg, 5],
                        ['let' | al_cons([[sub, i64, ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248]]], A1)]
                    ]
            end,
            [tailcall, "rt_b_format_sexp", x]
        ]
    ].

%% Subtype-pruned `rt_w1d_fmt_inner` omitting `rt_b_f64_to_str` / `rt_f64_box` when `has-f64` is nil.
% local
xa_be_wasm_diet_fmt_inner_routine(Caps, RtSet) ->
    F64Arm = case (al_truthy(maps:get("has-f64", Caps, nil)) andalso
        (not al_null(maps:get("rt_b_f64_to_str", RtSet, nil)))) of
        true -> ['if', ['==', sub, 216], [ret, ['call-rt', "rt_b_f64_to_str", x]]];
        false -> ['set!', sub, sub]
    end,
    RawsArm = case ((al_truthy(maps:get("has-f64s", Caps, nil)) orelse al_truthy(maps:get("has-i64s", Caps, nil))) andalso
        (not al_null(maps:get("rt_w1d_i64_to_val", RtSet, nil)))) of
        true ->
            [
                'if',
                ['or', ['==', sub, 120], ['==', sub, 152]],
                [
                    'let',
                    [
                        [n, i64, [shr, ['-', [shr, hdr, 8], 8], 3]],
                        [rchunks, val, [call, "rt_b_cons", [data, "rt_d_vec_open"], [nil]]],
                        [tot, i64, 2],
                        [i, i64, 0]
                    ],
                    [
                        while,
                        ['<', i, n],
                        [
                            'if',
                            ['>', i, 0],
                            [
                                progn,
                                ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_sp"], rchunks]],
                                ['set!', tot, ['+', tot, 1]]
                            ]
                        ],
                        [
                            'let*',
                            [
                                [oc, i64, ['-', ['val->i64', x], 5]],
                                [
                                    el,
                                    val,
                                    [
                                        'if',
                                        ['==', i, 0],
                                        [load, val, ['i64->ptr', oc], 8],
                                        case (al_truthy(maps:get("has-f64s", Caps, nil)) andalso
                                            (not al_null(maps:get("rt_f64_box", RtSet, nil)))) of
                                            true ->
                                                [
                                                    'if',
                                                    ['==', sub, 120],
                                                    [call, "rt_f64_box", [loadx, f64, ['i64->ptr', oc], i, 8, 8]],
                                                    [call, "rt_w1d_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]]
                                                ];
                                            false -> [call, "rt_w1d_i64_to_val", [loadx, i64, ['i64->ptr', oc], i, 8, 8]]
                                        end
                                    ]
                                ],
                                [es, val, [call, "rt_b_format_sexp", el]]
                            ],
                            ['set!', rchunks, [call, "rt_b_cons", es, rchunks]],
                            ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', es], 2]], 8]]],
                            ['set!', i, ['+', i, 1]]
                        ]
                    ],
                    ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_rparen"], rchunks]],
                    [tailcall, "rt_w1d_join_rev_chunks", rchunks, ['+', tot, 1]]
                ]
            ];
        false -> ['set!', sub, sub]
    end,
    [
        routine,
        "rt_w1d_fmt_inner",
        [[x, val]],
        '->',
        [val],
        [
            'let*',
            [[w, i64, ['val->i64', x]], [tg, i64, ['and', w, 7]]],
            ['if', ['==', w, 7], [ret, [data, "rt_d_nil"]]],
            ['if', ['==', w, ['val->i64', ['$alien:sym:true']]], [ret, [data, "rt_d_t"]]],
            ['if', ['or', ['==', tg, 0], ['==', tg, 6]], [tailcall, "rt_b_number_to_string", x]],
            ['if', ['==', tg, 2], [tailcall, "rt_w1d_quote_bytes", x, 0]],
            ['if', ['==', tg, 3], [tailcall, "rt_w1d_fmt_sym", x]],
            ['if', ['==', tg, 4], [ret, [data, "rt_d_clo_str"]]],
            ['if', ['==', tg, 1], [tailcall, "rt_w1d_fmt_list", x]],
            [
                'if',
                ['==', tg, 5],
                [
                    'let*',
                    [
                        [op_i, i64, ['-', w, 5]],
                        [hdr, i64, [load, i64, ['i64->ptr', op_i], 0]],
                        [sub, i64, ['and', hdr, 248]]
                    ],
                    F64Arm,
                    ['if', ['==', sub, 200], [tailcall, "rt_w1d_quote_bytes", x, 1]],
                    [
                        'if',
                        ['==', sub, 168],
                        [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_map_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                    ],
                    [
                        'if',
                        ['==', sub, 136],
                        [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_i64v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                    ],
                    [
                        'if',
                        ['==', sub, 56],
                        [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_f64v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                    ],
                    [
                        'if',
                        ['==', sub, 88],
                        [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_f32v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                    ],
                    [
                        'if',
                        ['==', sub, 184],
                        [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_i32v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                    ],
                    [
                        'if',
                        ['==', sub, 248],
                        [tailcall, "rt_w1d_fmt_tag_len", [data, "rt_d_fmt_u8v_pfx"], [load, i64, ['i64->ptr', op_i], 8]]
                    ],
                    ['if', ['==', sub, 176], [ret, [data, "rt_d_fmt_fut"]]],
                    [
                        'if',
                        ['==', sub, 72],
                        [
                            'let*',
                            [
                                [pv, i64, [load, i64, ['i64->ptr', op_i], 8]],
                                [ns, val, [call, "rt_w1d_u64_to_str", [shr, pv, 32]]],
                                [ls, val, [call, "rt_w1d_u64_to_str", ['and', pv, 4294967295]]],
                                [s1, val, [call, "rt_str_append2", [data, "rt_d_fmt_pid_pfx"], ns]],
                                [s2, val, [call, "rt_str_append2", s1, [data, "rt_d_fmt_dotch"]]],
                                [s3, val, [call, "rt_str_append2", s2, ls]]
                            ],
                            [tailcall, "rt_str_append2", s3, [data, "rt_d_fmt_gt"]]
                        ]
                    ],
                    [
                        'if',
                        ['==', sub, 104],
                        [
                            'let',
                            [
                                [n, i64, [load, i64, ['i64->ptr', op_i], 8]],
                                [rchunks, val, [call, "rt_b_cons", [data, "rt_d_vec_open"], [nil]]],
                                [tot, i64, 2],
                                [i, i64, 0]
                            ],
                            [
                                while,
                                ['<', i, n],
                                [
                                    'if',
                                    ['>', i, 0],
                                    [
                                        progn,
                                        ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_sp"], rchunks]],
                                        ['set!', tot, ['+', tot, 1]]
                                    ]
                                ],
                                [
                                    'let*',
                                    [
                                        [el, val, [loadx, val, ['i64->ptr', ['-', ['val->i64', x], 5]], i, 8, 16]],
                                        [es, val, [call, "rt_b_format_sexp", el]]
                                    ],
                                    ['set!', rchunks, [call, "rt_b_cons", es, rchunks]],
                                    ['set!', tot, ['+', tot, [load, i64, ['i64->ptr', ['-', ['val->i64', es], 2]], 8]]],
                                    ['set!', i, ['+', i, 1]]
                                ]
                            ],
                            ['set!', rchunks, [call, "rt_b_cons", [data, "rt_d_rparen"], rchunks]],
                            [tailcall, "rt_w1d_join_rev_chunks", rchunks, ['+', tot, 1]]
                        ]
                    ],
                    RawsArm
                ]
            ],
            [ret, [data, "rt_d_obj_str"]]
        ]
    ].

%% Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
% local
xa_be_wasm_diet_no_f64_one(Nm) ->
    [
        routine,
        Nm,
        [[a, val], [b, val]],
        '->',
        [val],
        [attrs, noguard],
        ['call-void', "rt_err_not_num"],
        [ret, [nil]]
    ].

%% Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
% local
xa_be_wasm_diet_no_f64_arith(RtSet) ->
    R0 = case (not al_null(maps:get("rt_b_f64_div", RtSet, nil))) of
        true -> [xa_be_wasm_diet_no_f64_one("rt_b_f64_div")];
        false -> nil
    end,
    R1 = case (not al_null(maps:get("rt_b_f64_mul", RtSet, nil))) of
        true -> al_cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_mul"), R0);
        false -> R0
    end,
    R2 = case (not al_null(maps:get("rt_b_f64_sub", RtSet, nil))) of
        true -> al_cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_sub"), R1);
        false -> R1
    end,
    case (not al_null(maps:get("rt_b_f64_add", RtSet, nil))) of
        true -> al_cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_add"), R2);
        false -> R2
    end.

%% Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
%% dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
% local
xa_be_wasm_diet_hamt_routines(RtSet) ->
    HasErr = (not al_null(maps:get("rt_w1d_err_not_map_val", RtSet, nil))),
    P0 = case (al_truthy(HasErr) andalso (not al_null(maps:get("rt_w1d_map_put_slow", RtSet, nil)))) of
        true ->
            [
                [
                    routine,
                    "rt_w1d_map_put_unchecked",
                    [[m, val], [k, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [tailcall, "rt_w1d_map_put_slow", m, k, v]
                ],
                [
                    routine,
                    "rt_b_map_put",
                    [[m, val], [k, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[w, i64, ['val->i64', m]]],
                        [
                            'if',
                            [
                                'or',
                                ['!=', ['and', w, 7], 5],
                                ['!=', ['and', [load, i64, ['i64->ptr', ['-', w, 5]], 0], 248], 168]
                            ],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [tailcall, "rt_w1d_map_put_slow", m, k, v]
                    ]
                ],
                [
                    routine,
                    "rt_fbip_map_put",
                    [[m, val], [k, val], [v, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [tailcall, "rt_b_map_put", m, k, v]
                ]
            ];
        false -> nil
    end,
    G0 = case (al_truthy(HasErr) andalso (not al_null(maps:get("rt_w1d_map_find_slow", RtSet, nil)))) of
        true ->
            [
                [
                    routine,
                    "rt_b_map_get_raw",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[r, val, [load, val, ['i64->ptr', ['val->i64', m]], 11]]],
                        ['if', ['==', ['val->i64', r], 7], [ret, [nil]]],
                        [tailcall, "rt_w1d_map_find_slow", r, k, 1]
                    ]
                ],
                [
                    routine,
                    "rt_b_map_has_raw",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[r, val, [load, val, ['i64->ptr', ['val->i64', m]], 11]]],
                        ['if', ['==', ['val->i64', r], 7], [ret, [nil]]],
                        [tailcall, "rt_w1d_map_find_slow", r, k, 2]
                    ]
                ],
                [
                    routine,
                    "rt_b_map_get",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[w, i64, ['val->i64', m]]],
                        [
                            'if',
                            ['or', ['!=', ['and', w, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 168]],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [tailcall, "rt_b_map_get_raw", m, k]
                    ]
                ],
                [
                    routine,
                    "rt_b_map_has",
                    [[m, val], [k, val]],
                    '->',
                    [val],
                    [attrs, noguard],
                    [
                        'let',
                        [[w, i64, ['val->i64', m]]],
                        [
                            'if',
                            ['or', ['!=', ['and', w, 7], 5], ['!=', ['and', [load, i64, ['i64->ptr', w], -5], 248], 168]],
                            [tailcall, "rt_w1d_err_not_map_val"]
                        ],
                        [tailcall, "rt_b_map_has_raw", m, k]
                    ]
                ]
            ];
        false -> nil
    end,
    xa_append_fast(P0, G0).

%% Keep only Alien-S override forms whose routine name was retained in shaken `rt-set`.
xa_be_wasm_filter_present_forms(Forms, RtSet, Acc) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Forms),
            Nm = xa_air_rt_routine_name(F),
            xa_be_wasm_filter_present_forms(
                al_cdr(Forms),
                RtSet,
                case al_null(maps:get(Nm, RtSet, nil)) of
                    true -> Acc;
                    false -> al_cons(F, Acc)
                end
            )
    end.

%% Assemble all compact Wasm32 runtime overrides gated on presence in `rt-set` and closed-world `caps`.
xa_be_wasm_rt_diet_overrides(Caps, RtSet) ->
    UsesSyms = (not al_null(maps:get("uses-syms", Caps, nil))),
    UsesHeap = (not al_null(maps:get("uses-heap", Caps, nil))),
    HasCstrNum = (not al_null(maps:get("rt_cstr_to_num", RtSet, nil))),
    HasBig = ((not al_null(maps:get("has-big", Caps, nil))) andalso
        (not al_null(maps:get("rt_w1n_fmt_big", RtSet, nil)))),
    HasFlt = ((not al_null(maps:get("has-f64", Caps, nil))) orelse
        (not al_null(maps:get("has-f64v", Caps, nil))) orelse
        (not al_null(maps:get("has-f32v", Caps, nil))) orelse
        (not al_null(maps:get("has-f64s", Caps, nil)))),
    R0 = [[routine, "rt_restore_heap_regs", nil, '->', nil, [attrs, noguard], [ret]] | al_cons(xa_be_wasm_diet_init_tc_routine(UsesSyms, UsesHeap), xa_append_fast(
    xa_be_wasm_diet_gc_hooks(UsesSyms, RtSet),
    xa_append_fast(xa_be_wasm_diet_hamt_routines(RtSet), xa_be_wasm_diet_sym_routines(HasCstrNum))
))],
    R0b = case al_truthy(HasFlt) of
        true -> R0;
        false -> xa_append_fast(xa_be_wasm_diet_no_f64_arith(RtSet), R0)
    end,
    R0c = case ((not al_null(maps:get("rt_f64_parse_fast_raw", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1n_f64_parse_general", RtSet, nil)))) of
        true ->
            al_cons([
    routine,
    "rt_f64_parse_fast_raw",
    [[s, val], [slen, i64]],
    '->',
    [val],
    [attrs, noguard],
    [tailcall, "rt_w1n_f64_parse_general", s, slen]
], R0b);
        false -> R0b
    end,
    R1 = case ((not al_null(maps:get("rt_b_number_to_string", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1n_fmt_u64", RtSet, nil)))) of
        true -> xa_append_fast(xa_be_wasm_diet_fmt_num_routines(HasBig), R0c);
        false -> R0c
    end,
    R2 = case (not al_null(maps:get("rt_w1d_strbuf_push_i64", RtSet, nil))) of
        true -> xa_append_fast(xa_be_wasm_diet_strbuf_i64_routines(), R1);
        false -> R1
    end,
    R3 = case (not al_null(maps:get("rt_crc32c_sw", RtSet, nil))) of
        true -> xa_append_fast(xa_be_wasm_diet_crc32c_routines(), R2);
        false -> R2
    end,
    R4 = case ((not al_null(maps:get("rt_b_error", RtSet, nil))) andalso
        (not al_null(maps:get("rt_b_format_sexp", RtSet, nil)))) of
        true -> xa_append_fast(xa_be_wasm_diet_error_routines(), R3);
        false -> R3
    end,
    R5 = case (not al_null(maps:get("rt_w1d_has_nan", RtSet, nil))) of
        true -> xa_append_fast(xa_be_wasm_diet_has_nan_routines(HasFlt), R4);
        false -> R4
    end,
    R6 = case ((not al_null(maps:get("rt_b_put", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_err_expects_val", RtSet, nil)))) of
        true -> al_cons(xa_be_wasm_diet_put_routine(Caps, RtSet), R5);
        false -> R5
    end,
    R7 = case ((not al_null(maps:get("rt_b_at", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_err_expects_val", RtSet, nil))) andalso
        (not al_null(maps:get("rt_b_char_code_at", RtSet, nil))) andalso
        (not al_null(maps:get("rt_b_nth", RtSet, nil)))) of
        true -> al_cons(xa_be_wasm_diet_at_routine(Caps, RtSet), R6);
        false -> R6
    end,
    R8 = case ((not al_null(maps:get("rt_b_str", RtSet, nil))) andalso
        (not al_null(maps:get("rt_b_number_to_string", RtSet, nil))) andalso
        (not al_null(maps:get("rt_b_symbol_to_string", RtSet, nil))) andalso
        (not al_null(maps:get("rt_b_format_sexp", RtSet, nil)))) of
        true -> al_cons(xa_be_wasm_diet_str_routine(Caps, RtSet), R7);
        false -> R7
    end,
    case ((not al_null(maps:get("rt_w1d_fmt_inner", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_fmt_sym", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_fmt_list", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_fmt_tag_len", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_quote_bytes", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_join_rev_chunks", RtSet, nil))) andalso
        (not al_null(maps:get("rt_w1d_u64_to_str", RtSet, nil)))) of
        true -> al_cons(xa_be_wasm_diet_fmt_inner_routine(Caps, RtSet), R8);
        false -> R8
    end.

%% Wrap integer `v` to signed two's-complement width of AIR type `ty` (`0`/`1` for `b1`), or nil for other types.
% local
xa_be_wasm_pconst_wrap(V, Ty) ->
    case (Ty =:= "b1") of
        true -> case (al_mod(V, 2) == 0) of
            true -> 0;
            false -> 1
        end;
        false -> case (Ty =:= "i8") of
            true -> U = al_mod(V, 256),
            case (U >= 128) of
                true -> (U - 256);
                false -> U
            end;
            false -> case (Ty =:= "i16") of
                true -> U_1 = al_mod(V, 65536),
                case (U_1 >= 32768) of
                    true -> (U_1 - 65536);
                    false -> U_1
                end;
                false -> case (Ty =:= "i32") of
                    true -> U_2 = al_mod(V, 4294967296),
                    case (U_2 >= 2147483648) of
                        true -> (U_2 - 4294967296);
                        false -> U_2
                    end;
                    false -> case ((Ty =:= "i64") orelse (Ty =:= "ptr") orelse (Ty =:= "val")) of
                        true -> xa_obj_wasm_norm_i64(V);
                        false -> nil
                    end
                end
            end
        end
    end.

%% AIR type name of operand `op` using function value table `valtbl`.
% local
xa_be_wasm_pconst_opty(Op, Valtbl) ->
    case (xa_air_v_op_tag(Op) =:= var) of
        true -> xa_be_wasm_vty(xa_air_v_op_arg1(Op), Valtbl);
        false -> xa_be_wasm_tyname(xa_air_v_op_type(Op, nil))
    end.

%% Look up signed 64-bit integer constant value of operand `op` under known-constant map `cm`, or nil.
% local
xa_be_wasm_pconst_of(Op, Cm) ->
    Tg = xa_air_v_op_tag(Op),
    case (Tg =:= 'imm-i') of
        true -> V = xa_air_v_op_arg1(Op),
        case is_number(V) of
            true -> xa_obj_wasm_norm_i64(V);
            false -> nil
        end;
        false -> case (Tg =:= var) of
            true -> maps:get(xa_air_v_op_arg1(Op), Cm, nil);
            false -> nil
        end
    end.

%% Constant-fold binary integer ALU (width-wrapped) and full signed i64 compare ops under Wasm32/AIR semantics.
% local
xa_be_wasm_pconst_bin(Op, Ins, Args, Cm) ->
    A = xa_be_wasm_pconst_of(al_nth(0, Args), Cm),
    B = xa_be_wasm_pconst_of(al_nth(1, Args), Cm),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(al_car(xa_air_inst_dsts(Ins)))),
    CmpP = ((Op =:= "l.eq") orelse
        (Op =:= "l.ne") orelse
        (Op =:= "l.lt") orelse
        (Op =:= "l.le") orelse
        (Op =:= "l.gt") orelse
        (Op =:= "l.ge")),
    case ((Op =:= "l.and") andalso
        ((is_number(A) andalso (A == 0)) orelse (is_number(B) andalso (B == 0)))) of
        true -> 0;
        false -> case ((Op =:= "l.or") andalso
            (Dt =:= "b1") andalso
            ((is_number(A) andalso (not (xa_obj_wasm_norm_i32(A) == 0))) orelse
                (is_number(B) andalso (not (xa_obj_wasm_norm_i32(B) == 0))))) of
            true -> 1;
            false -> case ((not is_number(A)) orelse (not is_number(B))) of
                true -> nil;
                false -> case al_truthy(CmpP) of
                    true -> Wa = xa_obj_wasm_norm_i64(A),
                    Wb = xa_obj_wasm_norm_i64(B),
                    case (Op =:= "l.eq") of
                        true -> case (Wa == Wb) of
                            true -> 1;
                            false -> 0
                        end;
                        false -> case (Op =:= "l.ne") of
                            true -> case (not (Wa == Wb)) of
                                true -> 1;
                                false -> 0
                            end;
                            false -> case (Op =:= "l.lt") of
                                true -> case (Wa < Wb) of
                                    true -> 1;
                                    false -> 0
                                end;
                                false -> case (Op =:= "l.le") of
                                    true -> case (Wa =< Wb) of
                                        true -> 1;
                                        false -> 0
                                    end;
                                    false -> case (Op =:= "l.gt") of
                                        true -> case (Wa > Wb) of
                                            true -> 1;
                                            false -> 0
                                        end;
                                        false -> case (Wa >= Wb) of
                                            true -> 1;
                                            false -> 0
                                        end
                                    end
                                end
                            end
                        end
                    end;
                    false -> case (Dt =:= "b1") of
                        true -> Ba = xa_obj_wasm_norm_i32(A),
                        Bb = xa_obj_wasm_norm_i32(B),
                        case (Op =:= "l.and") of
                            true -> xa_obj_wasm_norm_i32((Ba band Bb));
                            false -> case (Op =:= "l.or") of
                                true -> xa_obj_wasm_norm_i32((Ba bor Bb));
                                false -> case (Op =:= "l.xor") of
                                    true -> xa_obj_wasm_norm_i32((Ba bxor Bb));
                                    false -> nil
                                end
                            end
                        end;
                        false -> Wa_1 = xa_be_wasm_pconst_wrap(A, Dt),
                        Wb_1 = xa_be_wasm_pconst_wrap(B, Dt),
                        case ((Wa_1 =:= nil orelse Wa_1 =:= []) orelse (Wb_1 =:= nil orelse Wb_1 =:= [])) of
                            true -> nil;
                            false -> case (Op =:= "l.add") of
                                true -> xa_be_wasm_pconst_wrap((Wa_1 + Wb_1), Dt);
                                false -> case (Op =:= "l.sub") of
                                    true -> xa_be_wasm_pconst_wrap((Wa_1 - Wb_1), Dt);
                                    false -> case ((Op =:= "l.and") andalso
                                        al_truthy(xa_be_a64_fixnum_fits(Wa_1)) andalso
                                        al_truthy(xa_be_a64_fixnum_fits(Wb_1))) of
                                        true -> xa_be_wasm_pconst_wrap((Wa_1 band Wb_1), Dt);
                                        false -> case ((Op =:= "l.or") andalso
                                            al_truthy(xa_be_a64_fixnum_fits(Wa_1)) andalso
                                            al_truthy(xa_be_a64_fixnum_fits(Wb_1))) of
                                            true -> xa_be_wasm_pconst_wrap((Wa_1 bor Wb_1), Dt);
                                            false -> case ((Op =:= "l.xor") andalso
                                                al_truthy(xa_be_a64_fixnum_fits(Wa_1)) andalso
                                                al_truthy(xa_be_a64_fixnum_fits(Wb_1))) of
                                                true -> xa_be_wasm_pconst_wrap((Wa_1 bxor Wb_1), Dt);
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Evaluate a constant-foldable Wasm32 instruction under `cm` (TC[base]=4096, TC[sandbox]=0, cpu.has=0); returns int or nil.
% local
xa_be_wasm_pconst_inst(Ins, Cm, Valtbl) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    case (Op =:= "l.tc.load") of
        true -> Ty = xa_be_wasm_imm_type(Args),
        Rem = case (Ty =:= nil orelse Ty =:= []) of
            true -> Args;
            false -> al_cdr(Args)
        end,
        Sn = xa_air_v_tc_slot_name(al_car(Rem)),
        case al_pairp(al_cdr(Rem)) of
            true -> nil;
            false -> case (Sn =:= "base") of
                true -> 4096;
                false -> case (Sn =:= "sandbox") of
                    true -> 0;
                    false -> nil
                end
            end
        end;
        false -> case (Op =:= "l.cpu.has") of
            true -> 0;
            false -> case ((Op =:= "l.load") orelse
                (Op =:= "l.load.imm") orelse
                (Op =:= "l.load.acq") orelse
                (Op =:= "l.load.sc")) of
                true -> Ty_1 = xa_be_wasm_imm_type(Args),
                Rem_1 = case (Ty_1 =:= nil orelse Ty_1 =:= []) of
                    true -> Args;
                    false -> al_cdr(Args)
                end,
                Ba = xa_be_wasm_pconst_of(al_nth(0, Rem_1), Cm),
                Oa = case al_pairp(al_cdr(Rem_1)) of
                    true -> xa_be_wasm_pconst_of(al_nth(1, Rem_1), Cm);
                    false -> 0
                end,
                case (is_number(Ba) andalso is_number(Oa) andalso (xa_obj_wasm_norm_i64((Ba + Oa)) == 4416)) of
                    true -> 0;
                    false -> nil
                end;
                false -> case ((Op =:= "l.i64.to.ptr") orelse (Op =:= "l.ptr.to.i64") orelse (Op =:= "h.refine")) of
                    true -> xa_be_wasm_pconst_of(al_car(Args), Cm);
                    false -> case ((Op =:= "l.zext") orelse (Op =:= "l.sext") orelse (Op =:= "l.trunc")) of
                        true -> Ty_2 = xa_be_wasm_imm_type(Args),
                        Src = case (Ty_2 =:= nil orelse Ty_2 =:= []) of
                            true -> al_car(Args);
                            false -> al_nth(1, Args)
                        end,
                        V = xa_be_wasm_pconst_of(Src, Cm),
                        Dt = xa_be_wasm_tyname(xa_air_v_dst_type(al_car(xa_air_inst_dsts(Ins)))),
                        Sty = xa_be_wasm_pconst_opty(Src, Valtbl),
                        case (not is_number(V)) of
                            true -> nil;
                            false -> case (V == 0) of
                                true -> 0;
                                false -> case ((Op =:= "l.sext") andalso (Sty =:= "b1")) of
                                    true -> case (V == 1) of
                                        true -> -1;
                                        false -> nil
                                    end;
                                    false -> case (V == 1) of
                                        true -> xa_be_wasm_pconst_wrap(1, Dt);
                                        false -> nil
                                    end
                                end
                            end
                        end;
                        false -> case (Op =:= "l.not") of
                            true -> D = al_car(xa_air_inst_dsts(Ins)),
                            Dt_1 = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
                            V_1 = xa_be_wasm_pconst_of(al_car(Args), Cm),
                            case ((Dt_1 =:= "b1") andalso is_number(V_1)) of
                                true ->
                                    case (V_1 == 0) of
                                        true -> 1;
                                        false -> 0
                                    end;
                                false -> nil
                            end;
                            false -> case (Op =:= "l.select") of
                                true -> C = xa_be_wasm_pconst_of(al_nth(0, Args), Cm),
                                case is_number(C) of
                                    true ->
                                        V_2 = xa_be_wasm_pconst_of(
                                            case (C == 0) of
                                                true -> al_nth(2, Args);
                                                false -> al_nth(1, Args)
                                            end,
                                            Cm
                                        ),
                                        case is_number(V_2) of
                                            true -> xa_be_wasm_pconst_wrap(V_2, xa_be_wasm_tyname(xa_air_v_dst_type(al_car(xa_air_inst_dsts(Ins)))));
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                                false -> case ((Op =:= "l.add") orelse
                                    (Op =:= "l.sub") orelse
                                    (Op =:= "l.and") orelse
                                    (Op =:= "l.or") orelse
                                    (Op =:= "l.xor") orelse
                                    (Op =:= "l.eq") orelse
                                    (Op =:= "l.ne") orelse
                                    (Op =:= "l.lt") orelse
                                    (Op =:= "l.le") orelse
                                    (Op =:= "l.gt") orelse
                                    (Op =:= "l.ge")) of
                                    true -> xa_be_wasm_pconst_bin(Op, Ins, Args, Cm);
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Scan instructions `i..n-1` of a block, recording constant results into `cm`.
% local
xa_be_wasm_pconst_insts(Insts, I, N, Cm, Valtbl) ->
    case (I >= N) of
        true -> Cm;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            V = case ((is_list(Ds) andalso Ds =/= []) andalso al_null(al_cdr(Ds))) of
                true -> xa_be_wasm_pconst_inst(Ins, Cm, Valtbl);
                false -> nil
            end,
            xa_be_wasm_pconst_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                case (V =:= nil orelse V =:= []) of
                    true -> Cm;
                    false -> al_put(Cm, xa_air_v_dst_name(al_car(Ds)), V)
                end,
                Valtbl
            )
    end.

%% Collect known Wasm32 constants across all blocks of a function (instruction defs only, never block params).
% local
xa_be_wasm_pconst_blks(Blks, Bi, Nb, Cm, Valtbl) ->
    case (Bi >= Nb) of
        true -> Cm;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            xa_be_wasm_pconst_blks(
                Blks,
                al_wrap((Bi + 1)),
                Nb,
                xa_be_wasm_pconst_insts(Insts, 0, xa_air_v_ninsts(Insts), Cm, Valtbl),
                Valtbl
            )
    end.

%% Fold constant `br` terminators to `jump` across blocks `bi..nb-1`; returns `(cons blocks-rev folded-p)`.
% local
xa_be_wasm_prune_fold_blks(Blks, Bi, Nb, Cm, Acc, Folded) ->
    case (Bi >= Nb) of
        true -> al_cons(Acc, Folded);
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Tm = xa_air_blk_term(B),
            case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "br")) of
                true ->
                    Args = xa_air_term_args(Tm),
                    Cv = xa_be_wasm_pconst_of(al_nth(0, Args), Cm),
                    case is_number(Cv) of
                        true ->
                            Tgt = case (Cv == 0) of
                                true -> al_nth(2, Args);
                                false -> al_nth(1, Args)
                            end,
                            Ntm = xa_air_mk_term("jump", [Tgt], nil, xa_air_term_attrs(Tm)),
                            Nb1 = xa_air_mk_blk(
                                xa_air_blk_id(B),
                                xa_air_blk_name(B),
                                xa_air_blk_params(B),
                                xa_air_blk_insts(B),
                                Ntm,
                                xa_air_blk_attrs(B)
                            ),
                            xa_be_wasm_prune_fold_blks(Blks, al_wrap((Bi + 1)), Nb, Cm, al_cons(Nb1, Acc), true);
                        false -> xa_be_wasm_prune_fold_blks(Blks, al_wrap((Bi + 1)), Nb, Cm, al_cons(B, Acc), Folded)
                    end;
                false -> xa_be_wasm_prune_fold_blks(Blks, al_wrap((Bi + 1)), Nb, Cm, al_cons(B, Acc), Folded)
            end
    end.

%% Index block list by block name.
% local
xa_be_wasm_prune_blk_map(Blks, M) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> M;
        false -> xa_be_wasm_prune_blk_map(al_cdr(Blks), al_put(M, xa_air_blk_name(al_car(Blks)), al_car(Blks)))
    end.

%% BFS marking every block name reachable from `wl`.
% local
xa_be_wasm_prune_reach(Wl, Seen, Bmap) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> Seen;
        false -> case (not al_null(maps:get(al_car(Wl), Seen, nil))) of
            true -> xa_be_wasm_prune_reach(al_cdr(Wl), Seen, Bmap);
            false -> B = maps:get(al_car(Wl), Bmap, nil),
            Succs = case (B =:= nil orelse B =:= []) of
                true -> nil;
                false -> xa_be_wasm_term_succs(xa_air_blk_term(B))
            end,
            xa_be_wasm_prune_reach(xa_rev_prepend(Succs, al_cdr(Wl)), al_put(Seen, al_car(Wl), true), Bmap)
        end
    end.

%% Filter block list to those present in `seen`, preserving original order.
% local
xa_be_wasm_prune_keep_blks(Blks, Seen, Acc) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Blks),
            xa_be_wasm_prune_keep_blks(
                al_cdr(Blks),
                Seen,
                case al_null(maps:get(xa_air_blk_name(B), Seen, nil)) of
                    true -> Acc;
                    false -> al_cons(B, Acc)
                end
            )
    end.

%% True when an instruction is pure and safe to delete if its single result has zero uses.
% local
xa_be_wasm_prune_dce_op_p(Ins, Cm, Valtbl) ->
    Op = al_str(xa_air_inst_op(Ins)),
    case ((Op =:= "l.tc.load") orelse
        (Op =:= "l.cpu.has") orelse
        (Op =:= "l.add") orelse
        (Op =:= "l.sub") orelse
        (Op =:= "l.mul") orelse
        (Op =:= "l.and") orelse
        (Op =:= "l.or") orelse
        (Op =:= "l.xor") orelse
        (Op =:= "l.eq") orelse
        (Op =:= "l.ne") orelse
        (Op =:= "l.lt") orelse
        (Op =:= "l.le") orelse
        (Op =:= "l.gt") orelse
        (Op =:= "l.ge") orelse
        (Op =:= "l.ult") orelse
        (Op =:= "l.ule") orelse
        (Op =:= "l.ugt") orelse
        (Op =:= "l.uge") orelse
        (Op =:= "l.not") orelse
        (Op =:= "l.neg") orelse
        (Op =:= "l.select") orelse
        (Op =:= "l.zext") orelse
        (Op =:= "l.sext") orelse
        (Op =:= "l.trunc") orelse
        (Op =:= "l.i64.to.ptr") orelse
        (Op =:= "l.ptr.to.i64") orelse
        (Op =:= "l.val.bits") orelse
        (Op =:= "l.val.from.i64") orelse
        (Op =:= "h.refine") orelse
        (Op =:= "h.const")) of
        true -> true;
        false -> case ((Op =:= "l.load") orelse
            (Op =:= "l.load.imm") orelse
            (Op =:= "l.load.acq") orelse
            (Op =:= "l.load.sc")) of
            true -> (not al_null(xa_be_wasm_pconst_inst(Ins, Cm, Valtbl)));
            false -> nil
        end
    end.

%% Drop dead pure instructions in one block whose single destination has zero uses in `uses`.
% local
xa_be_wasm_prune_dce_insts(Insts, I, N, Uses, Cm, Valtbl, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Ds = xa_air_inst_dsts(Ins),
            DropP = case (is_list(Ds) andalso Ds =/= []) of
                true ->
                    case al_null(al_cdr(Ds)) of
                        true ->
                            case al_null(maps:get(xa_air_v_dst_name(al_car(Ds)), Uses, nil)) of
                                true ->
                                    xa_be_wasm_prune_dce_op_p(Ins, Cm, Valtbl);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_be_wasm_prune_dce_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Uses,
                Cm,
                Valtbl,
                case al_truthy(DropP) of
                    true -> Acc;
                    false -> al_cons(Ins, Acc)
                end
            )
    end.

%% Run one DCE sweep across block list `blks`.
% local
xa_be_wasm_prune_dce_pass(Blks, Uses, Cm, Valtbl, Acc) ->
    case (Blks =:= nil orelse Blks =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Blks),
            Insts = xa_air_blk_insts(B),
            Ni = xa_be_wasm_prune_dce_insts(Insts, 0, xa_air_v_ninsts(Insts), Uses, Cm, Valtbl, nil),
            Nb1 = xa_air_mk_blk(
                xa_air_blk_id(B),
                xa_air_blk_name(B),
                xa_air_blk_params(B),
                xa_air_list_to_vec(Ni),
                xa_air_blk_term(B),
                xa_air_blk_attrs(B)
            ),
            xa_be_wasm_prune_dce_pass(al_cdr(Blks), Uses, Cm, Valtbl, al_cons(Nb1, Acc))
    end.

%% Prune Wasm32 dead sandbox (`TC[320] == 0`) and CPU-feature (`l.cpu.has == 0`) branches and unreachable blocks.
xa_be_wasm_prune_fn(Fn) ->
    Blks = xa_air_fn_blocks(Fn),
    Nb = xa_air_v_nblks(Blks),
    Valtbl = xa_air_fn_valtbl(Fn),
    case (Nb =< 0) of
        true -> Fn;
        false ->
            Cm = xa_be_wasm_pconst_blks(Blks, 0, Nb, #{}, Valtbl),
            Fr = case (al_len(Cm) =:= 0) of
                true -> [nil];
                false -> xa_be_wasm_prune_fold_blks(Blks, 0, Nb, Cm, nil, nil)
            end,
            case (not al_truthy(al_cdr(Fr))) of
                true -> Fn;
                false ->
                    Blks1 = lists:reverse(al_car(Fr)),
                    Bmap = xa_be_wasm_prune_blk_map(Blks1, #{}),
                    Seen = xa_be_wasm_prune_reach([xa_air_blk_name(al_car(Blks1))], #{}, Bmap),
                    Kept = xa_be_wasm_prune_keep_blks(Blks1, Seen, nil),
                    V1 = xa_air_list_to_vec(Kept),
                    U1 = xa_be_wasm_kconst_uses(V1, 0, xa_air_v_nblks(V1), #{}),
                    K2 = xa_be_wasm_prune_dce_pass(Kept, U1, Cm, Valtbl, nil),
                    V2 = xa_air_list_to_vec(K2),
                    U2 = xa_be_wasm_kconst_uses(V2, 0, xa_air_v_nblks(V2), #{}),
                    K3 = xa_be_wasm_prune_dce_pass(K2, U2, Cm, Valtbl, nil),
                    xa_air_mk_fn(
                        xa_air_fn_name(Fn),
                        xa_air_fn_params(Fn),
                        xa_air_fn_rets(Fn),
                        xa_air_fn_effects(Fn),
                        xa_air_fn_caps(Fn),
                        xa_air_list_to_vec(K3),
                        Valtbl,
                        xa_air_fn_valord(Fn),
                        xa_air_fn_blkidx(Fn),
                        xa_air_fn_attrs(Fn)
                    )
            end
    end.

%% True when `ins` is a zero-temp, pure, non-trapping single-result op safe to tree inline at its sole same-block use.
% local
xa_be_wasm_treeable_op_p(Op) ->
    xa_be_wasm_str_case(
        Op,
        (("l.add")("l.sub", "l.mul", "l.and", "l.or", "l.xor", "l.eq", "l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge", "l.shl", "l.shr", "l.sar", "l.not", "l.neg", "l.clz", "l.ctz", "l.popcnt", "l.zext", "l.sext", "l.trunc", "l.bitcast", "l.fadd", "l.fsub", "l.fmul", "l.fdiv", "l.fsqrt", "l.cvt.f64.i64", "l.cvt.f32.f64", "l.cvt.f64.f32", "l.tag", "l.addr", "l.fix.word", "l.val.bits", "l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine", "l.select", "l.rotr32", "l.alloca", "l.sym.addr", "v.add", "v.sub", "v.mul", "v.div", "v.sqrt", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(true),
        else_(nil)
    ).

%% Exclude multi-eval SIMD expansions (`v.mul` on `i8`, `v.min`/`v.max` on `i64`) from expression treeing.
% local
xa_be_wasm_treeable_inst_p(Op, Dty) ->
    case al_truthy(xa_be_wasm_treeable_op_p(Op)) of
        true ->
            ((not ((Op =:= "v.mul") andalso
                    (is_list(Dty) andalso Dty =/= []) andalso
                    (al_str(al_nth(1, Dty)) =:= "i8"))) andalso
                (not (((Op =:= "v.min") orelse (Op =:= "v.max")) andalso
                    (is_list(Dty) andalso Dty =/= []) andalso
                    (al_str(al_nth(1, Dty)) =:= "i64"))));
        false -> nil
    end.

%% True when an instruction is a safepoint barrier for expression treeing.
% local
xa_be_wasm_tree_barrier_p(Op) ->
    ((Op =:= "call") orelse
        (Op =:= "call.u") orelse
        (Op =:= "call.rt") orelse
        (Op =:= "call.clo") orelse
        (Op =:= "h.mv.call") orelse
        (Op =:= "call.ext") orelse
        (Op =:= "call.ext.raw") orelse
        (Op =:= "h.clo.new") orelse
        (Op =:= "l.alloc") orelse
        (Op =:= "l.alloc.fill") orelse
        (Op =:= "h.arena.enter") orelse
        (Op =:= "h.arena.exit")).

%% True when an instruction evaluates operands AFTER an embedded safepoint (bump epoch before recording its uses).
% local
xa_be_wasm_tree_pre_barrier_p(Op) ->
    ((Op =:= "l.alloc") orelse
        (Op =:= "l.alloc.fill") orelse
        (Op =:= "h.clo.new") orelse
        (Op =:= "h.arena.exit")).

%% Record variable uses `vs` occurring in block `bi` at safepoint epoch `ep` onto `(list ucnt ublk uep)`.
% local
xa_be_wasm_tree_rec_uses(Vs, Bi, Ep, St) ->
    case (Vs =:= nil orelse Vs =:= []) of
        true -> St;
        false ->
            V = al_car(Vs),
            Uc = al_nth(0, St),
            C = maps:get(V, Uc, nil),
            xa_be_wasm_tree_rec_uses(
                al_cdr(Vs),
                Bi,
                Ep,
                [
                    al_put(Uc, V, case (C =:= nil orelse C =:= []) of
                        true -> 1;
                        false -> al_wrap((C + 1))
                    end),
                    al_put(al_nth(1, St), V, Bi),
                    al_put(al_nth(2, St), V, Ep)
                ]
            )
    end.

%% Scan instructions `i..n-1` of block `bi`, recording treeable defs and safepoint-epoch uses.
% local
xa_be_wasm_tree_scan_insts(Insts, I, N, Bi, Ep, Ust, Dst) ->
    case (I >= N) of
        true -> [Ep, Ust, Dst];
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ep0 = case al_truthy(xa_be_wasm_tree_pre_barrier_p(Op)) of
                true -> al_wrap((Ep + 1));
                false -> Ep
            end,
            Ust1 = xa_be_wasm_tree_rec_uses(xa_be_wasm_ops_vars(xa_air_inst_args(Ins), nil), Bi, Ep0, Ust),
            Ep1 = case al_truthy(xa_be_wasm_tree_barrier_p(Op)) of
                true -> al_wrap((Ep0 + 1));
                false -> Ep0
            end,
            Ds = xa_air_inst_dsts(Ins),
            Dst1 = case ((is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                al_truthy(xa_be_wasm_treeable_inst_p(Op, xa_air_v_dst_type(al_car(Ds))))) of
                true ->
                    Nm = xa_air_v_dst_name(al_car(Ds)),
                    [al_put(al_nth(0, Dst), Nm, Bi), al_put(al_nth(1, Dst), Nm, Ep1), al_put(al_nth(2, Dst), Nm, Ins)];
                false -> Dst
            end,
            xa_be_wasm_tree_scan_insts(Insts, al_wrap((I + 1)), N, Bi, Ep1, Ust1, Dst1)
    end.

%% Scan all blocks for single-use same-block same-epoch treeable expressions.
% local
xa_be_wasm_tree_scan_blks(Blks, Bi, Nb, Ust, Dst) ->
    case (Bi >= Nb) of
        true -> al_cons(Ust, Dst);
        false ->
            B = xa_air_v_blk_at(Blks, Bi),
            Insts = xa_air_blk_insts(B),
            R = xa_be_wasm_tree_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), Bi, 0, Ust, Dst),
            Tm = xa_air_blk_term(B),
            Ep = al_nth(0, R),
            Ust1 = case (Tm =:= nil orelse Tm =:= []) of
                true -> al_nth(1, R);
                false ->
                    Op = al_str(xa_air_term_op(Tm)),
                    Args = xa_air_term_args(Tm),
                    U0 = xa_be_wasm_tree_rec_uses(xa_be_wasm_ops_vars(Args, nil), Bi, Ep, al_nth(1, R)),
                    case ((Op =:= "switch") andalso
                        (is_list(Args) andalso Args =/= []) andalso
                        (xa_air_v_op_tag(al_car(Args)) =:= var)) of
                        true -> xa_be_wasm_tree_rec_uses([xa_air_v_op_arg1(al_car(Args))], Bi, Ep, U0);
                        false -> U0
                    end
            end,
            xa_be_wasm_tree_scan_blks(Blks, al_wrap((Bi + 1)), Nb, Ust1, al_nth(2, R))
    end.

%% Filter candidate defs `ks` to valid treed instructions `(name -> ins)`.
% local
xa_be_wasm_tree_select(Ks, Ucnt, Ublk, Uep, Dblk, Dep, Dins, Kc, Srm, Slots, Out) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Out;
        false ->
            K = al_car(Ks),
            Ok = ((maps:get(K, Ucnt, nil) =:= 1) andalso
                (maps:get(K, Dblk, nil) =:= maps:get(K, Ublk, nil)) andalso
                (maps:get(K, Dep, nil) =:= maps:get(K, Uep, nil)) andalso
                al_null(maps:get(K, Kc, nil)) andalso
                al_null(maps:get(K, Srm, nil)) andalso
                al_null(maps:get(K, Slots, nil))),
            xa_be_wasm_tree_select(
                al_cdr(Ks),
                Ucnt,
                Ublk,
                Uep,
                Dblk,
                Dep,
                Dins,
                Kc,
                Srm,
                Slots,
                case al_truthy(Ok) of
                    true -> al_put(Out, K, maps:get(K, Dins, nil));
                    false -> Out
                end
            )
    end.

%% Build intra-block single-use pure expression tree map `(ssa-name -> inst)` for `xa-be-wasm-mk-fx`.
xa_be_wasm_build_trees(Blks, Nb, Kc, Srm, Slots) ->
    Sc = xa_be_wasm_tree_scan_blks(Blks, 0, Nb, [#{}, #{}, #{}], [#{}, #{}, #{}]),
    Ust = al_car(Sc),
    Dst = al_cdr(Sc),
    xa_be_wasm_tree_select(
        maps:keys(al_nth(2, Dst)),
        al_nth(0, Ust),
        al_nth(1, Ust),
        al_nth(2, Ust),
        al_nth(0, Dst),
        al_nth(1, Dst),
        al_nth(2, Dst),
        Kc,
        Srm,
        Slots,
        #{}
    ).

%% Return the treed defining instruction of SSA name `nm`, or nil.
xa_be_wasm_tree_of(Nm, Fx) ->
    Tm = maps:get("tree", Fx, nil),
    case (Tm =:= nil orelse Tm =:= []) of
        true -> nil;
        false -> maps:get(Nm, Tm, nil)
    end.

%% Push a binary integer ALU expression onto the Wasm stack (peepholes `& 0xffffffff`, `+ 0`, `- 0`).
xa_be_wasm_push_alu(Ins, Op64, Op32, Fx, Mc, Acc) ->
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    B1p = (Dt =:= "b1"),
    Args = xa_air_inst_args(Ins),
    A0 = al_nth(0, Args),
    A1 = al_nth(1, Args),
    case al_truthy(B1p) of
        true -> R = xa_be_wasm_op2(Args, 127, Fx, Mc, Acc),
        [al_cons(Op32, al_car(R)), al_cdr(R), 127];
        false -> case ((Op64 =:= 131) andalso
            (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
            (xa_air_v_op_arg1(A1) == 4294967295)) of
            true -> R_1 = xa_be_wasm_op(A0, 126, nil, Fx, Mc, Acc),
            [xa_be_wasm_wrap(Dt, [173 | al_cons(167, al_car(R_1))]), al_cdr(R_1), 126];
            false -> case ((Op64 =:= 131) andalso
                (xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(A0) == 4294967295)) of
                true -> R_2 = xa_be_wasm_op(A1, 126, nil, Fx, Mc, Acc),
                [xa_be_wasm_wrap(Dt, [173 | al_cons(167, al_car(R_2))]), al_cdr(R_2), 126];
                false -> case ((Dt =:= "i64") andalso
                    ((Op64 =:= 124) orelse (Op64 =:= 125)) andalso
                    (xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(A1) == 0)) of
                    true -> R_3 = xa_be_wasm_op(A0, 126, nil, Fx, Mc, Acc),
                    [al_car(R_3), al_cdr(R_3), 126];
                    false -> case ((Dt =:= "i64") andalso
                        (Op64 =:= 124) andalso
                        (xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(A0) == 0)) of
                        true -> R_4 = xa_be_wasm_op(A1, 126, nil, Fx, Mc, Acc),
                        [al_car(R_4), al_cdr(R_4), 126];
                        false -> R_5 = xa_be_wasm_op2(Args, 126, Fx, Mc, Acc),
                        [xa_be_wasm_wrap(Dt, al_cons(Op64, al_car(R_5))), al_cdr(R_5), 126]
                    end
                end
            end
        end
    end.

%% Push a pure unary op expression onto the Wasm stack; returns `(list acc mc valtype)`.
% local
xa_be_wasm_push_unary(Ins, Op, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Src = case (Ty =:= nil orelse Ty =:= []) of
        true -> al_car(Args);
        false -> al_nth(1, Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Sty = xa_be_wasm_opty(Src, Fx),
    xa_be_wasm_str_case(
        Op,
        ("l.zext")(case (Sty =:= "b1") of
            true ->
                R = xa_be_wasm_op(Src, 127, nil, Fx, Mc, Acc),
                [al_cons(173, al_car(R)), al_cdr(R), 126];
            false ->
                R_1 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                Zm = xa_be_wasm_zmask(Sty),
                [
                    case (Zm =:= nil orelse Zm =:= []) of
                        true -> al_car(R_1);
                        false -> case (Zm == 4294967295) of
                            true -> [173 | al_cons(167, al_car(R_1))];
                            false -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R_1)))
                        end
                    end,
                    al_cdr(R_1),
                    126
                ]
        end),
        ("l.sext")(case (Sty =:= "b1") of
            true ->
                R_2 = xa_be_wasm_op(Src, 127, nil, Fx, Mc, xa_obj_wasm_i64_const(0, Acc)),
                [[125 | al_cons(173, al_car(R_2))], al_cdr(R_2), 126];
            false ->
                R_3 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                [xa_be_wasm_wrap(Dt, xa_be_wasm_wrap(Sty, al_car(R_3))), al_cdr(R_3), 126]
        end),
        ("l.trunc")(case (Dt =:= "b1") of
            true ->
                R_4 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                [al_cons(113, xa_obj_wasm_i32_const(1, al_cons(167, al_car(R_4)))), al_cdr(R_4), 127];
            false ->
                R_5 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                [xa_be_wasm_wrap(Dt, al_car(R_5)), al_cdr(R_5), 126]
        end),
        ("l.bitcast")(begin
            Svt = xa_be_wasm_vt(Sty),
            Dvt = xa_be_wasm_vt(Dt),
            R_6 = xa_be_wasm_op(Src, Svt, nil, Fx, Mc, Acc),
            A1 = case ((Svt =:= 125) andalso (Dvt =:= 126)) of
                true -> [172 | al_cons(188, al_car(R_6))];
                false -> case ((Svt =:= 126) andalso (Dvt =:= 125)) of
                    true -> [190 | al_cons(167, al_car(R_6))];
                    false -> xa_be_wasm_conv(Svt, Dvt, al_car(R_6))
                end
            end,
            A2 = case ((Dvt =:= 126) andalso (Dt =:= "i32") andalso (not (Svt =:= 125))) of
                true -> al_cons(196, A1);
                false -> A1
            end,
            [A2, al_cdr(R_6), Dvt]
        end),
        ("l.not")(case (Dt =:= "b1") of
            true ->
                R_7 = xa_be_wasm_op(Src, 127, nil, Fx, Mc, Acc),
                [al_cons(69, al_car(R_7)), al_cdr(R_7), 127];
            false ->
                R_8 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
                [xa_be_wasm_wrap(Dt, al_cons(133, xa_obj_wasm_i64_const(-1, al_car(R_8)))), al_cdr(R_8), 126]
        end),
        ("l.neg")(begin
            R_9 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, xa_obj_wasm_i64_const(0, Acc)),
            [xa_be_wasm_wrap(Dt, al_cons(125, al_car(R_9))), al_cdr(R_9), 126]
        end),
        ("l.clz")(begin
            R_10 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            [al_cons(121, al_car(R_10)), al_cdr(R_10), 126]
        end),
        ("l.ctz")(begin
            R_11 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            [al_cons(122, al_car(R_11)), al_cdr(R_11), 126]
        end),
        ("l.popcnt")(begin
            R_12 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            Zm_1 = xa_be_wasm_zmask(Dt),
            A1_1 = case (Zm_1 =:= nil orelse Zm_1 =:= []) of
                true -> al_car(R_12);
                false -> al_cons(131, xa_obj_wasm_i64_const(Zm_1, al_car(R_12)))
            end,
            [al_cons(123, A1_1), al_cdr(R_12), 126]
        end),
        ("l.fsqrt")(begin
            F32p = (Dt =:= "f32"),
            R_13 = xa_be_wasm_op(
                Src,
                case al_truthy(F32p) of
                    true -> 125;
                    false -> 124
                end,
                nil,
                Fx,
                Mc,
                Acc
            ),
            [
                al_cons(case al_truthy(F32p) of
                    true -> 145;
                    false -> 159
                end, al_car(R_13)),
                al_cdr(R_13),
                case al_truthy(F32p) of
                    true -> 125;
                    false -> 124
                end
            ]
        end),
        ("l.cvt.f64.i64")(begin
            F32p_1 = (Dt =:= "f32"),
            R_14 = xa_be_wasm_op(Src, 126, nil, Fx, Mc, Acc),
            [
                al_cons(case al_truthy(F32p_1) of
                    true -> 180;
                    false -> 185
                end, al_car(R_14)),
                al_cdr(R_14),
                case al_truthy(F32p_1) of
                    true -> 125;
                    false -> 124
                end
            ]
        end),
        ("l.cvt.f32.f64")(begin
            R_15 = xa_be_wasm_op(Src, 124, nil, Fx, Mc, Acc),
            [al_cons(182, al_car(R_15)), al_cdr(R_15), 125]
        end),
        ("l.cvt.f64.f32")(begin
            R_16 = xa_be_wasm_op(Src, 125, nil, Fx, Mc, Acc),
            [al_cons(187, al_car(R_16)), al_cdr(R_16), 124]
        end),
        else_(error(("xa-be-wasm-push-unary: unexpected op " ++ Op)))
    ).

%% Push an integer comparison (`l.eq`..`l.uge`, optionally inverted for `br`), emitting 1-byte `i64.eqz`/`i32.eqz` for `== 0`.
xa_be_wasm_push_cmp(Op, Args, InvertP, Fx, Mc, Acc) ->
    Eff = case (not al_truthy(InvertP)) of
        true -> Op;
        false ->
            xa_be_wasm_str_case(
                Op,
                ("l.eq")("l.ne"),
                ("l.ne")("l.eq"),
                ("l.lt")("l.ge"),
                ("l.ge")("l.lt"),
                ("l.le")("l.gt"),
                ("l.gt")("l.le"),
                ("l.ult")("l.uge"),
                ("l.uge")("l.ult"),
                ("l.ule")("l.ugt"),
                ("l.ugt")("l.ule"),
                else_(Op)
            )
    end,
    Vt = xa_be_wasm_cmp_vt(Args, Fx),
    A0 = al_nth(0, Args),
    A1 = al_nth(1, Args),
    case ((Eff =:= "l.eq") andalso (xa_air_v_op_tag(A1) =:= 'imm-i') andalso (xa_air_v_op_arg1(A1) == 0)) of
        true -> R = xa_be_wasm_op(A0, Vt, nil, Fx, Mc, Acc),
        al_cons(al_cons(case (Vt =:= 127) of
    true -> 69;
    false -> 80
end, al_car(R)), al_cdr(R));
        false -> case ((Eff =:= "l.eq") andalso (xa_air_v_op_tag(A0) =:= 'imm-i') andalso (xa_air_v_op_arg1(A0) == 0)) of
            true -> R_1 = xa_be_wasm_op(A1, Vt, nil, Fx, Mc, Acc),
            al_cons(al_cons(case (Vt =:= 127) of
    true -> 69;
    false -> 80
end, al_car(R_1)), al_cdr(R_1));
            false -> R_2 = xa_be_wasm_op2(Args, Vt, Fx, Mc, Acc),
            O64 = xa_be_wasm_str_case(
                Eff,
                ("l.eq")(81),
                ("l.ne")(82),
                ("l.lt")(83),
                ("l.le")(87),
                ("l.gt")(85),
                ("l.ge")(89),
                ("l.ult")(84),
                ("l.ule")(88),
                ("l.ugt")(86),
                else_(90)
            ),
            O32 = xa_be_wasm_str_case(
                Eff,
                ("l.eq")(70),
                ("l.ne")(71),
                ("l.lt")(72),
                ("l.le")(76),
                ("l.gt")(74),
                ("l.ge")(78),
                ("l.ult")(73),
                ("l.ule")(77),
                ("l.ugt")(75),
                else_(79)
            ),
            al_cons(al_cons(case (Vt =:= 127) of
    true -> O32;
    false -> O64
end, al_car(R_2)), al_cdr(R_2))
        end
    end.

%% Push a branch condition (optionally inverted), folding negated treed comparisons directly into inverted opcodes.
xa_be_wasm_push_br_cond(CondOp, InvertP, Fx, Mc, Acc) ->
    Tr = case (xa_air_v_op_tag(CondOp) =:= var) of
        true -> xa_be_wasm_tree_of(xa_air_v_op_arg1(CondOp), Fx);
        false -> nil
    end,
    Top = case (Tr =:= nil orelse Tr =:= []) of
        true -> "";
        false -> al_str(xa_air_inst_op(Tr))
    end,
    case ((Top =:= "l.eq") orelse
        (Top =:= "l.ne") orelse
        (Top =:= "l.lt") orelse
        (Top =:= "l.le") orelse
        (Top =:= "l.gt") orelse
        (Top =:= "l.ge") orelse
        (Top =:= "l.ult") orelse
        (Top =:= "l.ule") orelse
        (Top =:= "l.ugt") orelse
        (Top =:= "l.uge")) of
        true -> xa_be_wasm_push_cmp(Top, xa_air_inst_args(Tr), InvertP, Fx, Mc, Acc);
        false ->
            R = xa_be_wasm_op(CondOp, 127, nil, Fx, Mc, Acc),
            al_cons(case al_truthy(InvertP) of
    true -> al_cons(69, al_car(R));
    false -> al_car(R)
end, al_cdr(R))
    end.

%% Emit a treed single-use pure instruction inline onto the Wasm stack, converted to valtype `want`.
xa_be_wasm_emit_tree(Ins, Want, Fx, Mc, Acc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dn = xa_air_v_dst_name(D),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Res = xa_be_wasm_str_case(
        Op,
        ("l.add")(xa_be_wasm_push_alu(Ins, 124, 106, Fx, Mc, Acc)),
        ("l.sub")(xa_be_wasm_push_alu(Ins, 125, 107, Fx, Mc, Acc)),
        ("l.mul")(xa_be_wasm_push_alu(Ins, 126, 108, Fx, Mc, Acc)),
        ("l.and")(xa_be_wasm_push_alu(Ins, 131, 113, Fx, Mc, Acc)),
        ("l.or")(xa_be_wasm_push_alu(Ins, 132, 114, Fx, Mc, Acc)),
        ("l.xor")(xa_be_wasm_push_alu(Ins, 133, 115, Fx, Mc, Acc)),
        (("l.eq")("l.ne", "l.lt", "l.le", "l.gt", "l.ge", "l.ult", "l.ule", "l.ugt", "l.uge"))(begin
            R = xa_be_wasm_push_cmp(Op, Args, nil, Fx, Mc, Acc),
            [al_car(R), al_cdr(R), 127]
        end),
        (("l.shl")("l.shr", "l.sar"))(begin
            R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
            Zm = xa_be_wasm_zmask(Dt),
            A1 = case ((Op =:= "l.shr") andalso (not (Zm =:= nil orelse Zm =:= []))) of
                true ->
                    case (Zm == 4294967295) of
                        true -> [173 | al_cons(167, al_car(R0))];
                        false -> al_cons(131, xa_obj_wasm_i64_const(Zm, al_car(R0)))
                    end;
                false -> al_car(R0)
            end,
            R1 = xa_be_wasm_op(al_nth(1, Args), 126, nil, Fx, al_cdr(R0), A1),
            Opc = case (Op =:= "l.shl") of
                true -> 134;
                false -> case (Op =:= "l.shr") of
                    true -> 136;
                    false -> 135
                end
            end,
            [xa_be_wasm_wrap(Dt, al_cons(Opc, al_car(R1))), al_cdr(R1), 126]
        end),
        (("l.fadd")("l.fsub", "l.fmul", "l.fdiv"))(begin
            F32p = (Dt =:= "f32"),
            Vt = case al_truthy(F32p) of
                true -> 125;
                false -> 124
            end,
            R_1 = xa_be_wasm_op2(Args, Vt, Fx, Mc, Acc),
            Opc_1 = xa_be_wasm_str_case(
                Op,
                ("l.fadd")(case al_truthy(F32p) of
                    true -> 146;
                    false -> 160
                end),
                ("l.fsub")(case al_truthy(F32p) of
                    true -> 147;
                    false -> 161
                end),
                ("l.fmul")(case al_truthy(F32p) of
                    true -> 148;
                    false -> 162
                end),
                else_(
                    case al_truthy(F32p) of
                        true -> 149;
                        false -> 163
                    end
                )
            ),
            [al_cons(Opc_1, al_car(R_1)), al_cdr(R_1), Vt]
        end),
        (("l.val.bits")("l.ptr.to.i64", "l.i64.to.ptr", "l.val.from.i64", "h.refine"))(begin
            Vt_1 = xa_be_wasm_vt(Dt),
            R_2 = xa_be_wasm_op(al_car(Args), Vt_1, nil, Fx, Mc, Acc),
            [al_car(R_2), al_cdr(R_2), Vt_1]
        end),
        ("l.fix.word")(begin
            R_3 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            [
                case (not al_null(xa_air_v_get_attr(xa_air_inst_attrs(Ins), "tag0"))) of
                    true -> al_car(R_3);
                    false -> al_cons(131, xa_obj_wasm_i64_const(-8, al_car(R_3)))
                end,
                al_cdr(R_3),
                126
            ]
        end),
        ("l.tag")(begin
            R_4 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            [
                al_cons(124, xa_obj_wasm_i64_const(xa_air_v_op_arg1(al_nth(1, Args)), al_car(R_4))),
                al_cdr(R_4),
                126
            ]
        end),
        ("l.addr")(begin
            R_5 = xa_be_wasm_op(al_car(Args), 126, nil, Fx, Mc, Acc),
            [al_cons(131, xa_obj_wasm_i64_const(-8, al_car(R_5))), al_cdr(R_5), 126]
        end),
        ("l.select")(begin
            Vt_2 = xa_be_wasm_vt(Dt),
            R0_1 = xa_be_wasm_op(al_nth(1, Args), Vt_2, nil, Fx, Mc, Acc),
            R1_1 = xa_be_wasm_op(al_nth(2, Args), Vt_2, nil, Fx, al_cdr(R0_1), al_car(R0_1)),
            R2 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, al_cdr(R1_1), al_car(R1_1)),
            [xa_obj_wasm_select(al_car(R2)), al_cdr(R2), Vt_2]
        end),
        ("l.rotr32")(begin
            R0_2 = xa_be_wasm_op(al_nth(0, Args), 127, nil, Fx, Mc, Acc),
            R1_2 = xa_be_wasm_op(al_nth(1, Args), 127, nil, Fx, al_cdr(R0_2), al_car(R0_2)),
            [
                [case (Dt =:= "i32") of
                    true -> 172;
                    false -> 173
                end | al_cons(120, al_car(R1_2))],
                al_cdr(R1_2),
                126
            ]
        end),
        ("l.alloca")(begin
            Off = maps:get(Dn, maps:get("alloca", Fx, nil), nil),
            [
                case (Off == 0) of
                    true -> xa_be_wasm_asm(Acc, lget(maps:get("tlow", Fx, nil)), Op(173));
                    false -> xa_be_wasm_asm(Acc, lget(maps:get("tlow", Fx, nil)), Op(173), i64(Off), Op(124))
                end,
                Mc,
                126
            ]
        end),
        ("l.sym.addr")(begin
            Lbl = al_str(xa_air_v_op_arg1(al_car(Args))),
            Fnm = xa_be_wasm_code_lbl_name(Lbl, Mc),
            [
                case (Fnm =:= nil orelse Fnm =:= []) of
                    true -> xa_be_wasm_addr64(Lbl, 0, Acc);
                    false -> al_cons([tslot, Fnm], Acc)
                end,
                Mc,
                126
            ]
        end),
        (("v.add")("v.sub", "v.mul", "v.div", "v.min", "v.max", "v.and", "v.or", "v.xor", "v.cmpeq", "v.cmpgt"))(begin
            R_6 = xa_be_wasm_push_vbin(Ins, Op, Fx, Mc, Acc),
            [al_car(R_6), al_cdr(R_6), 123]
        end),
        ("v.sqrt")(begin
            R_7 = xa_be_wasm_push_vsqrt(Ins, Fx, Mc, Acc),
            [al_car(R_7), al_cdr(R_7), 123]
        end),
        else_(xa_be_wasm_push_unary(Ins, Op, Fx, Mc, Acc))
    ),
    al_cons(xa_be_wasm_conv(al_nth(2, Res), Want, al_nth(0, Res)), al_nth(1, Res)).

%% Count `local.get` (32), `local.set` (33), and `local.tee` (34) occurrences per local in a resolved body.
% local
xa_be_wasm_peep_count(Xs, Gc, Sc, Tc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> [Gc, Sc, Tc];
        false -> case al_pairp(al_car(Xs)) of
            true -> xa_be_wasm_peep_count(al_cdr(Xs), Gc, Sc, Tc);
            false -> case (al_car(Xs) =:= 32) of
                true -> R = xa_obj_wasm_pp_uleb(al_cdr(Xs), 0, 1),
                Idx = al_car(R),
                C = maps:get(Idx, Gc, nil),
                xa_be_wasm_peep_count(
                    al_cdr(R),
                    al_put(Gc, Idx, case (C =:= nil orelse C =:= []) of
                        true -> 1;
                        false -> al_wrap((C + 1))
                    end),
                    Sc,
                    Tc
                );
                false -> case (al_car(Xs) =:= 33) of
                    true -> R_1 = xa_obj_wasm_pp_uleb(al_cdr(Xs), 0, 1),
                    Idx_1 = al_car(R_1),
                    C_1 = maps:get(Idx_1, Sc, nil),
                    xa_be_wasm_peep_count(
                        al_cdr(R_1),
                        Gc,
                        al_put(Sc, Idx_1, case (C_1 =:= nil orelse C_1 =:= []) of
                            true -> 1;
                            false -> al_wrap((C_1 + 1))
                        end),
                        Tc
                    );
                    false -> case (al_car(Xs) =:= 34) of
                        true -> R_2 = xa_obj_wasm_pp_uleb(al_cdr(Xs), 0, 1),
                        Idx_2 = al_car(R_2),
                        C_2 = maps:get(Idx_2, Tc, nil),
                        xa_be_wasm_peep_count(
                            al_cdr(R_2),
                            Gc,
                            Sc,
                            al_put(Tc, Idx_2, case (C_2 =:= nil orelse C_2 =:= []) of
                                true -> 1;
                                false -> al_wrap((C_2 + 1))
                            end)
                        );
                        false -> xa_be_wasm_peep_count(al_car(xa_obj_wasm_pp_copy_imm(al_car(Xs), al_cdr(Xs), nil)), Gc, Sc, Tc)
                    end
                end
            end
        end
    end.

%% Remove adjacent `local.set L; local.get L` pairs whenever `L >= np` has exactly 1 set, 1 get, and 0 tees.
% local
xa_be_wasm_peep_rw(Xs, Np, Gc, Sc, Tc, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false -> case al_pairp(al_car(Xs)) of
            true -> xa_be_wasm_peep_rw(al_cdr(Xs), Np, Gc, Sc, Tc, al_cons(al_car(Xs), Acc));
            false -> case (al_car(Xs) =:= 33) of
                true -> R1 = xa_obj_wasm_pp_uleb(al_cdr(Xs), 0, 1),
                Idx = al_car(R1),
                Rest = al_cdr(R1),
                case ((Idx >= Np) andalso
                    (maps:get(Idx, Sc, nil) =:= 1) andalso
                    (maps:get(Idx, Gc, nil) =:= 1) andalso
                    al_null(maps:get(Idx, Tc, nil)) andalso
                    (is_list(Rest) andalso Rest =/= []) andalso
                    (not al_pairp(al_car(Rest))) andalso
                    (al_car(Rest) =:= 32)) of
                    true ->
                        R2 = xa_obj_wasm_pp_uleb(al_cdr(Rest), 0, 1),
                        case (al_car(R2) =:= Idx) of
                            true -> xa_be_wasm_peep_rw(al_cdr(R2), Np, Gc, Sc, Tc, Acc);
                            false ->
                                Cp = xa_obj_wasm_pp_copy_imm(33, al_cdr(Xs), al_cons(33, Acc)),
                                xa_be_wasm_peep_rw(al_car(Cp), Np, Gc, Sc, Tc, al_cdr(Cp))
                        end;
                    false ->
                        Cp_1 = xa_obj_wasm_pp_copy_imm(33, al_cdr(Xs), al_cons(33, Acc)),
                        xa_be_wasm_peep_rw(al_car(Cp_1), Np, Gc, Sc, Tc, al_cdr(Cp_1))
                end;
                false -> Cp_2 = xa_obj_wasm_pp_copy_imm(al_car(Xs), al_cdr(Xs), al_cons(al_car(Xs), Acc)),
                xa_be_wasm_peep_rw(al_car(Cp_2), Np, Gc, Sc, Tc, al_cdr(Cp_2))
            end
        end
    end.

%% Run the single-use adjacent `local.set L; local.get L` elimination peephole on a resolved forward Wasm body.
xa_be_wasm_peep_setget(Body, Np) ->
    Cnt = xa_be_wasm_peep_count(Body, #{}, #{}, #{}),
    xa_be_wasm_peep_rw(Body, Np, al_nth(0, Cnt), al_nth(1, Cnt), al_nth(2, Cnt), nil).

%% Wave 2 outlined compact helper stub specs (registered at low indices < 128 for 2-byte calls).
xa_be_wasm_diet_stub_specs() ->
    [
        ["__wasm_pro_nat", ["i32"], nil, [127], nil],
        ["__wasm_pro_nat_ng", ["i32"], nil, [127], nil],
        ["__wasm_ld32", ["i64"], ["i64"], [126], [126]],
        ["__wasm_ld32_o", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_st32", ["i64", "i64"], nil, [126, 126], nil],
        ["__wasm_st32_o", ["i64", "i64", "i64"], nil, [126, 126, 126], nil],
        ["__wasm_ld64_x8", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["__wasm_st64_x8", ["i64", "i64", "i64", "i64"], nil, [126, 126, 126, 126], nil],
        ["__wasm_ld32_x4", ["i64", "i64", "i64"], ["i64"], [126, 126, 126], [126]],
        ["__wasm_st32_x4", ["i64", "i64", "i64", "i64"], nil, [126, 126, 126, 126], nil],
        ["__wasm_sdiv", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_udiv", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_srem", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_urem", ["i64", "i64"], ["i64"], [126, 126], [126]],
        ["__wasm_f64_to_i64", ["f64"], ["i64"], [124], [126]],
        ["__wasm_memcpy", ["i64", "i64", "i64"], nil, [126, 126, 126], nil],
        ["__wasm_memset", ["i64", "i32", "i64"], nil, [126, 127, 126], nil],
        ["__wasm_chk32", ["i64"], ["i32"], [126], [127]],
        ["__wasm_chk32_off", ["i64", "i64"], ["i32"], [126, 126], [127]]
    ].

%% Body of `__wasm_pro_nat` / `__wasm_pro_nat_ng`: 1-arg shadow-frame prologue for framed `N=0, alloca=0` functions.
% local
xa_be_wasm_pro_nat_body(Ng, Mc) ->
    Lim = case al_truthy(Ng) of
        true -> xa_be_wasm_shadow_lo();
        false -> xa_be_wasm_shadow_soft()
    end,
    Err = case al_truthy(Ng) of
        true -> "rt_wasm_stack_trap";
        false -> "rt_sb_stack_err"
    end,
    [
        [126, 127],
        xa_be_wasm_asm(
            nil,
            gget(xa_be_wasm_g_ssp()),
            lget(0),
            op(173),
            op(125),
            ltee(1),
            i64(Lim),
            op(83),
            trap_if(Err, Mc),
            gget(xa_be_wasm_g_ssp()),
            op(167),
            i32(16),
            op(107),
            ltee(2),
            gget(xa_be_wasm_g_fp()),
            mem(55, 3, 8),
            lget(2),
            i64(0),
            mem(55, 3, 0),
            lget(2),
            i32(8),
            op(106),
            op(173),
            gset(xa_be_wasm_g_fp()),
            lget(1),
            gset(xa_be_wasm_g_ssp())
        )
    ].

%% Bodies of Wave 2 outlined compact helper stubs (`pro_nat`, `ld32`/`st32`, `x8`/`x4`, `div`/`rem`, `f64_to_i64`, `memcpy`/`memset`).
xa_be_wasm_diet_stub_body(Nm, Mc) ->
    xa_be_wasm_str_case(
        Nm,
        ("__wasm_pro_nat")(xa_be_wasm_pro_nat_body(nil, Mc)),
        ("__wasm_pro_nat_ng")(xa_be_wasm_pro_nat_body(true, Mc)),
        ("__wasm_ld32")([nil, xa_be_wasm_asm(nil, lget(0), call_fn("__wasm_chk4", Mc), mem(52, 2, 0))]),
        ("__wasm_ld32_o")([nil, xa_be_wasm_asm(nil, lget(0), lget(1), op(124), call_fn("__wasm_chk4", Mc), mem(52, 2, 0))]),
        ("__wasm_st32")([nil, xa_be_wasm_asm(nil, lget(0), call_fn("__wasm_chk4", Mc), lget(1), mem(62, 2, 0))]),
        ("__wasm_st32_o")([
            nil,
            xa_be_wasm_asm(nil, lget(0), lget(1), op(124), call_fn("__wasm_chk4", Mc), lget(2), mem(62, 2, 0))
        ]),
        ("__wasm_ld64_x8")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                lget(1),
                i64(3),
                op(134),
                op(124),
                lget(2),
                op(124),
                rcall(xa_be_wasm_fidx("__wasm_ld64", Mc), Mc)
            )
        ]),
        ("__wasm_st64_x8")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                lget(1),
                i64(3),
                op(134),
                op(124),
                lget(2),
                op(124),
                lget(3),
                rcall(xa_be_wasm_fidx("__wasm_st64", Mc), Mc)
            )
        ]),
        ("__wasm_ld32_x4")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                lget(1),
                i64(2),
                op(134),
                op(124),
                lget(2),
                op(124),
                rcall(xa_be_wasm_fidx("__wasm_ld32", Mc), Mc)
            )
        ]),
        ("__wasm_st32_x4")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                lget(1),
                i64(2),
                op(134),
                op(124),
                lget(2),
                op(124),
                lget(3),
                rcall(xa_be_wasm_fidx("__wasm_st32", Mc), Mc)
            )
        ]),
        ("__wasm_udiv")([nil, xa_be_wasm_asm(nil, lget(1), op(80), trap_if("rt_div_zero", Mc), lget(0), lget(1), op(128))]),
        ("__wasm_urem")([nil, xa_be_wasm_asm(nil, lget(1), op(80), trap_if("rt_div_zero", Mc), lget(0), lget(1), op(130))]),
        ("__wasm_sdiv")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(1),
                op(80),
                trap_if("rt_div_zero", Mc),
                lget(1),
                i64(-1),
                op(81),
                nil,
                i64(0),
                lget(0),
                op(125),
                else_(),
                lget(0),
                lget(1),
                op(127),
                end_()
            )
        ]),
        ("__wasm_srem")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(1),
                op(80),
                trap_if("rt_div_zero", Mc),
                lget(1),
                i64(-1),
                op(81),
                nil,
                i64(0),
                else_(),
                lget(0),
                lget(1),
                op(129),
                end_()
            )
        ]),
        ("__wasm_f64_to_i64")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                lget(0),
                op(97),
                lget(0),
                f64b(-4332462841530417152),
                op(102),
                op(113),
                lget(0),
                f64b(4890909195324358656),
                op(99),
                op(113),
                nil,
                lget(0),
                op(176),
                else_(),
                i64(-9223372036854775808),
                end_()
            )
        ]),
        ("__wasm_memcpy")([
            [127, 127],
            xa_be_wasm_asm(
                nil,
                lget(2),
                i64(0),
                op(85),
                nil,
                lget(2),
                gget(xa_be_wasm_g_memlim()),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(0),
                call_fn("__wasm_chk1", Mc),
                lset(3),
                lget(0),
                i64(4096),
                op(125),
                lget(2),
                op(124),
                gget(xa_be_wasm_g_memlim()),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(1),
                call_fn("__wasm_chk1", Mc),
                lset(4),
                lget(1),
                i64(4096),
                op(125),
                lget(2),
                op(124),
                gget(xa_be_wasm_g_memlim()),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(3),
                lget(4),
                lget(2),
                op(167),
                mcopy(),
                end_()
            )
        ]),
        ("__wasm_memset")([
            [127],
            xa_be_wasm_asm(
                nil,
                lget(2),
                i64(0),
                op(85),
                nil,
                lget(2),
                gget(xa_be_wasm_g_memlim()),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(0),
                call_fn("__wasm_chk1", Mc),
                lset(3),
                lget(0),
                i64(4096),
                op(125),
                lget(2),
                op(124),
                gget(xa_be_wasm_g_memlim()),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(3),
                lget(1),
                lget(2),
                op(167),
                mfill(),
                end_()
            )
        ]),
        ("__wasm_chk32")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                i64(4096),
                op(125),
                gget(xa_be_wasm_g_lim(16)),
                i64(16),
                op(125),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(0),
                op(167)
            )
        ]),
        ("__wasm_chk32_off")([
            nil,
            xa_be_wasm_asm(
                nil,
                lget(0),
                lget(1),
                op(125),
                gget(xa_be_wasm_g_lim(16)),
                i64(16),
                op(125),
                op(86),
                trap_if("rt_wasm_oob_trap", Mc),
                lget(0),
                op(167)
            )
        ]),
        else_(error(("xa-be-wasm: no stub body for " ++ Nm)))
    ).

%% Normalize a division/remainder operand on the Wasm stack to the signed or unsigned width of `dt`.
xa_be_wasm_divrem_norm(Unsigned, Dt, Zm, Acc) ->
    case (al_truthy(Unsigned) andalso al_truthy(Zm)) of
        true -> case (Zm == 4294967295) of
            true -> [173 | al_cons(167, Acc)];
            false -> al_cons(131, xa_obj_wasm_i64_const(Zm, Acc))
        end;
        false -> case ((not al_truthy(Unsigned)) andalso al_truthy(Zm)) of
            true -> xa_be_wasm_wrap(Dt, Acc);
            false -> Acc
        end
    end.

%% Compact division/remainder lowering: inline constant non-zero divisors (3B), else call 2-byte outlined stub.
xa_be_wasm_divrem_diet(Ins, Kind, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    D = al_car(xa_air_inst_dsts(Ins)),
    Dt = xa_be_wasm_tyname(xa_air_v_dst_type(D)),
    Zm = xa_be_wasm_zmask(Dt),
    Unsigned = ((Kind =:= "udiv") orelse (Kind =:= "urem")),
    Bop = al_nth(1, Args),
    ImmK0 = case (xa_air_v_op_tag(Bop) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Bop);
        false -> nil
    end,
    ImmK = case (not is_number(ImmK0)) of
        true -> nil;
        false -> case (al_truthy(Unsigned) andalso al_truthy(Zm)) of
            true -> al_mod(ImmK0, (Zm + 1));
            false -> case al_truthy(Unsigned) of
                true -> al_mod(ImmK0, 18446744073709551616);
                false -> xa_be_wasm_pconst_wrap(ImmK0, Dt)
            end
        end
    end,
    SafeImm = case is_number(ImmK) of
        true ->
            case (not (ImmK == 0)) of
                true ->
                    case Unsigned of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            (not (ImmK == -1))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    StubNm = ("__wasm_" ++ Kind),
    StubInfo = xa_be_wasm_fn_info(StubNm, Mc),
    R0 = xa_be_wasm_op(al_nth(0, Args), 126, nil, Fx, Mc, Acc),
    A0 = xa_be_wasm_divrem_norm(Unsigned, Dt, Zm, al_car(R0)),
    case al_truthy(SafeImm) of
        true -> Opc = xa_be_wasm_str_case(Kind, ("sdiv")(127), ("udiv")(128), ("srem")(129), else_(130)),
        al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_be_wasm_wrap(Dt, al_cons(Opc, xa_obj_wasm_i64_const(ImmK, A0)))
), al_cdr(R0));
        false -> case (not (StubInfo =:= nil orelse StubInfo =:= [])) of
            true -> R1 = xa_be_wasm_op(Bop, 126, nil, Fx, al_cdr(R0), A0),
            A1 = xa_be_wasm_divrem_norm(Unsigned, Dt, Zm, al_car(R1)),
            al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    126,
    Fx,
    xa_be_wasm_wrap(Dt, xa_obj_wasm_call(al_nth(0, StubInfo), A1))
), al_cdr(R1));
            false -> xa_be_wasm_divrem_fallback(Ins, Kind, Fx, Mc, Acc)
        end
    end.

%% Compact `l.loadx` lowering using outlined `__wasm_ld64_x8` / `__wasm_ld32_x4` when scale matches 8 / 4.
xa_be_wasm_emit_loadx_diet(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    D = al_car(xa_air_inst_dsts(Ins)),
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_tyname(xa_air_v_dst_type(D));
        false -> Ty
    end,
    Scale = al_nth(2, Rest),
    Off = case (xa_list_len(Rest) >= 4) of
        true -> al_nth(3, Rest);
        false -> ['imm-i', 0]
    end,
    Sk = case (xa_air_v_op_tag(Scale) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Scale);
        false -> 0
    end,
    X8Info = case ((Sk =:= 8) andalso (xa_be_wasm_mem_vt(Mty) =:= 126) andalso (xa_be_wasm_mem_width(Mty) =:= 8)) of
        true -> xa_be_wasm_fn_info("__wasm_ld64_x8", Mc);
        false -> nil
    end,
    X4Info = case ((Sk =:= 4) andalso (Mty =:= "i32")) of
        true -> xa_be_wasm_fn_info("__wasm_ld32_x4", Mc);
        false -> nil
    end,
    Stub = case (not (X8Info =:= nil orelse X8Info =:= [])) of
        true -> X8Info;
        false -> X4Info
    end,
    case (not (Stub =:= nil orelse Stub =:= [])) of
        true ->
            R0 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
            R1 = xa_be_wasm_op(al_nth(1, Rest), 126, nil, Fx, al_cdr(R0), al_car(R0)),
            R2 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R1), al_car(R1)),
            al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), 126, Fx, xa_obj_wasm_call(al_nth(0, Stub), al_car(R2))), al_cdr(R2));
        false ->
            ChkP = (not al_null(xa_be_wasm_fn_info("__wasm_chk8", Mc))),
            case al_truthy(ChkP) of
                true ->
                    R = xa_be_wasm_addrx(
                        al_nth(0, Rest),
                        al_nth(1, Rest),
                        Scale,
                        Off,
                        xa_be_wasm_mem_width(Mty),
                        Fx,
                        Mc,
                        Acc
                    ),
                    al_cons(xa_be_wasm_set(xa_air_v_dst_name(D), xa_be_wasm_mem_vt(Mty), Fx, xa_be_wasm_load_ty(Mty, al_car(R))), al_cdr(R));
                false ->
                    R_1 = xa_be_wasm_addrx_b(
                        al_nth(0, Rest),
                        al_nth(1, Rest),
                        Scale,
                        Off,
                        xa_be_wasm_mem_width(Mty),
                        Fx,
                        Mc,
                        Acc
                    ),
                    al_cons(xa_be_wasm_set(
    xa_air_v_dst_name(D),
    xa_be_wasm_mem_vt(Mty),
    Fx,
    xa_be_wasm_load_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R_1))
), al_cdr(R_1))
            end
    end.

%% Lower l.fcmp (pred a b) producing b1, directly on the stack for simple IEEE predicates and `ord x x`.
xa_be_wasm_fcmp_diet(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    HasPred = ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')),
    P0 = case al_truthy(HasPred) of
        true -> string:lowercase(xa_air_v_op_arg1(al_car(Args)));
        false -> "eq"
    end,
    Pred = xa_be_wasm_str_case(
        P0,
        ("==")("eq"),
        ("!=")("une"),
        ("<")("olt"),
        ("<=")("ole"),
        (">")("ogt"),
        (">=")("oge"),
        else_(P0)
    ),
    Rem = case al_truthy(HasPred) of
        true -> al_cdr(Args);
        false -> Args
    end,
    F32p = ((xa_be_wasm_opty(al_nth(0, Rem), Fx) =:= "f32") orelse
        (xa_be_wasm_opty(al_nth(1, Rem), Fx) =:= "f32")),
    Vt = case al_truthy(F32p) of
        true -> 125;
        false -> 124
    end,
    O = case al_truthy(F32p) of
        true -> -6;
        false -> 0
    end,
    Dn = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins))),
    case ((Pred =:= "eq") orelse
        (Pred =:= "oeq") orelse
        (Pred =:= "ne") orelse
        (Pred =:= "une") orelse
        (Pred =:= "lt") orelse
        (Pred =:= "olt") orelse
        (Pred =:= "gt") orelse
        (Pred =:= "ogt") orelse
        (Pred =:= "le") orelse
        (Pred =:= "ole") orelse
        (Pred =:= "ge") orelse
        (Pred =:= "oge") orelse
        (Pred =:= "ult") orelse
        (Pred =:= "ule") orelse
        (Pred =:= "ugt") orelse
        (Pred =:= "uge")) of
        true -> R = xa_be_wasm_op2(Rem, Vt, Fx, Mc, Acc),
        A2 = xa_be_wasm_str_case(
            Pred,
            (("eq")("oeq"))(al_cons((97 + O), al_car(R))),
            (("ne")("une"))(al_cons((98 + O), al_car(R))),
            (("lt")("olt"))(al_cons((99 + O), al_car(R))),
            (("gt")("ogt"))(al_cons((100 + O), al_car(R))),
            (("le")("ole"))(al_cons((101 + O), al_car(R))),
            (("ge")("oge"))(al_cons((102 + O), al_car(R))),
            ("ult")([69 | al_cons((102 + O), al_car(R))]),
            ("ule")([69 | al_cons((100 + O), al_car(R))]),
            ("ugt")([69 | al_cons((101 + O), al_car(R))]),
            else_([69 | al_cons((99 + O), al_car(R))])
        ),
        al_cons(xa_be_wasm_set(Dn, 127, Fx, A2), al_cdr(R));
        false -> case (((Pred =:= "ord") orelse (Pred =:= "uno")) andalso (al_nth(0, Rem) =:= al_nth(1, Rem))) of
            true -> Tf = case al_truthy(F32p) of
                true -> maps:get("tg", Fx, nil);
                false -> maps:get("tf", Fx, nil)
            end,
            R0 = xa_be_wasm_op(al_nth(0, Rem), Vt, nil, Fx, Mc, Acc),
            A1 = xa_be_wasm_asm(
                al_car(R0),
                ltee(Tf),
                lget(Tf),
                cons(
                    (case (Pred =:= "ord") of
                        true -> 97;
                        false -> 98
                    end + O)
                )
            ),
            al_cons(xa_be_wasm_set(Dn, 127, Fx, A1), al_cdr(R0));
            false -> Tf_1 = case al_truthy(F32p) of
                true -> maps:get("tg", Fx, nil);
                false -> maps:get("tf", Fx, nil)
            end,
            Tf2 = case al_truthy(F32p) of
                true -> maps:get("tg2", Fx, nil);
                false -> maps:get("tf2", Fx, nil)
            end,
            R0_1 = xa_be_wasm_op(al_nth(0, Rem), Vt, nil, Fx, Mc, Acc),
            A0 = xa_obj_wasm_local_set(Tf_1, al_car(R0_1)),
            R1 = xa_be_wasm_op(al_nth(1, Rem), Vt, nil, Fx, al_cdr(R0_1), A0),
            A1_1 = xa_obj_wasm_local_set(Tf2, al_car(R1)),
            Ord = xa_be_wasm_asm(
                nil,
                lget(Tf_1),
                lget(Tf_1),
                cons((97 + O)),
                lget(Tf2),
                lget(Tf2),
                cons((97 + O)),
                cons(113)
            ),
            One = xa_be_wasm_asm(
                nil,
                lget(Tf_1),
                lget(Tf2),
                cons((99 + O)),
                lget(Tf_1),
                lget(Tf2),
                cons((100 + O)),
                cons(114)
            ),
            A2_1 = xa_be_wasm_str_case(
                Pred,
                ("ord")(xa_be_wasm_acc_append(Ord, A1_1)),
                ("uno")(xa_be_wasm_acc_append(al_cons(69, Ord), A1_1)),
                ("one")(xa_be_wasm_acc_append(One, A1_1)),
                ("ueq")(xa_be_wasm_acc_append(al_cons(69, One), A1_1)),
                else_(error(("unsupported on wasm32: fcmp predicate " ++ Pred)))
            ),
            al_cons(xa_be_wasm_set(Dn, 127, Fx, A2_1), al_cdr(R1))
        end
    end.

%% Compact `l.storex` lowering using outlined `__wasm_st64_x8` / `__wasm_st32_x4` when scale matches 8 / 4.
xa_be_wasm_emit_storex_diet(Ins, Fx, Mc, Acc) ->
    Args = xa_air_inst_args(Ins),
    Ty = xa_be_wasm_imm_type(Args),
    Rest = case (Ty =:= nil orelse Ty =:= []) of
        true -> Args;
        false -> al_cdr(Args)
    end,
    N = xa_list_len(Rest),
    Vop = al_nth(al_wrap((N - 1)), Rest),
    Scale = al_nth(2, Rest),
    Off = case (N >= 5) of
        true -> al_nth(3, Rest);
        false -> ['imm-i', 0]
    end,
    Mty = case (Ty =:= nil orelse Ty =:= []) of
        true -> xa_be_wasm_opty(Vop, Fx);
        false -> Ty
    end,
    Sk = case (xa_air_v_op_tag(Scale) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Scale);
        false -> 0
    end,
    X8Info = case ((Sk =:= 8) andalso (xa_be_wasm_mem_vt(Mty) =:= 126) andalso (xa_be_wasm_mem_width(Mty) =:= 8)) of
        true -> xa_be_wasm_fn_info("__wasm_st64_x8", Mc);
        false -> nil
    end,
    X4Info = case ((Sk =:= 4) andalso (Mty =:= "i32")) of
        true -> xa_be_wasm_fn_info("__wasm_st32_x4", Mc);
        false -> nil
    end,
    Stub = case (not (X8Info =:= nil orelse X8Info =:= [])) of
        true -> X8Info;
        false -> X4Info
    end,
    case (not (Stub =:= nil orelse Stub =:= [])) of
        true ->
            R0 = xa_be_wasm_op(al_nth(0, Rest), 126, nil, Fx, Mc, Acc),
            R1 = xa_be_wasm_op(al_nth(1, Rest), 126, nil, Fx, al_cdr(R0), al_car(R0)),
            R2 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R1), al_car(R1)),
            R3 = xa_be_wasm_op(Vop, 126, nil, Fx, al_cdr(R2), al_car(R2)),
            al_cons(xa_obj_wasm_call(al_nth(0, Stub), al_car(R3)), al_cdr(R3));
        false ->
            ChkP = (not al_null(xa_be_wasm_fn_info("__wasm_chk8", Mc))),
            case al_truthy(ChkP) of
                true ->
                    R0_1 = xa_be_wasm_addrx(
                        al_nth(0, Rest),
                        al_nth(1, Rest),
                        Scale,
                        Off,
                        xa_be_wasm_mem_width(Mty),
                        Fx,
                        Mc,
                        Acc
                    ),
                    R1_1 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_1), al_car(R0_1)),
                    al_cons(xa_be_wasm_store_ty(Mty, al_car(R1_1)), al_cdr(R1_1));
                false ->
                    R0_2 = xa_be_wasm_addrx_b(
                        al_nth(0, Rest),
                        al_nth(1, Rest),
                        Scale,
                        Off,
                        xa_be_wasm_mem_width(Mty),
                        Fx,
                        Mc,
                        Acc
                    ),
                    R1_2 = xa_be_wasm_op(Vop, xa_be_wasm_mem_vt(Mty), nil, Fx, al_cdr(R0_2), al_car(R0_2)),
                    al_cons(xa_be_wasm_store_ty_o(Mty, xa_be_wasm_moff(Off), al_car(R1_2)), al_cdr(R1_2))
            end
    end.

%% True when a wide vector instruction `ins` uses only ops Wasm32 SIMD128 can lower after 2x128-bit splitting.
% local
xa_be_wasm_w256_inst_ok_p(Ins, Valtbl, Mc) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Ds = xa_air_inst_dsts(Ins),
    D0 = case (is_list(Ds) andalso Ds =/= []) of
        true -> al_car(Ds);
        false -> nil
    end,
    Dty = case (D0 =:= nil orelse D0 =:= []) of
        true -> nil;
        false -> xa_air_v_dst_type(D0)
    end,
    HasW = case xa_be_a64_v_wide_ty_p(Dty) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_be_a64_v_wide_ops_p(xa_air_inst_args(Ins), Valtbl)
    end,
    case (not al_truthy(HasW)) of
        true -> true;
        false -> case ((Op =:= "v.div") orelse (Op =:= "v.sqrt")) of
            true -> case (is_list(Dty) andalso Dty =/= []) of
                true ->
                    xa_be_wasm_vfl_p(al_str(al_nth(1, Dty)));
                false -> nil
            end;
            false -> case (Op =:= "v.fma") of
                true -> case ((is_list(Dty) andalso Dty =/= []) andalso al_truthy(xa_be_wasm_vfl_p(al_str(al_nth(1, Dty))))) of
                    true -> (not al_null(xa_be_wasm_fn_info(xa_be_wasm_fma_helper((al_str(al_nth(1, Dty)) =:= "f32"), nil), Mc)));
                    false -> true
                end;
                false -> true
            end
        end
    end.

%% Check Wasm32 SIMD128 lowering support across instructions `i..n-1` of one block.
% local
xa_be_wasm_w256_insts_ok_p(Insts, I, N, Valtbl, Mc) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(xa_be_wasm_w256_inst_ok_p(xa_air_v_inst_at(Insts, I), Valtbl, Mc)) of
            true -> xa_be_wasm_w256_insts_ok_p(Insts, al_wrap((I + 1)), N, Valtbl, Mc);
            false -> nil
        end
    end.

%% Check Wasm32 SIMD128 lowering support across all blocks `b..nb-1` before 2x128-bit legalization.
% local
xa_be_wasm_w256_blks_ok_p(Blks, B, Nb, Valtbl, Mc) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, B)),
            case al_truthy(xa_be_wasm_w256_insts_ok_p(Insts, 0, xa_air_v_ninsts(Insts), Valtbl, Mc)) of
                true -> xa_be_wasm_w256_blks_ok_p(Blks, al_wrap((B + 1)), Nb, Valtbl, Mc);
                false -> nil
            end
    end.

%% Legalize dual-width `lv-avx2` 256-bit arms into 2x128-bit Wasm32 SIMD128 loops via `xa-be-a64-neon-w256-fn`,
%% failing closed to `xa-air-opt-lv-avx2-strip-fn` on any unsupported op or malformed select.
xa_be_wasm_w256_fn(Fn, Mc) ->
    case (not al_truthy(xa_air_opt_lv_avx2_p(Fn))) of
        true -> Fn;
        false ->
            Blks = xa_air_fn_blocks(Fn),
            case al_truthy(xa_be_wasm_w256_blks_ok_p(Blks, 0, xa_air_v_nblks(Blks), xa_air_fn_valtbl(Fn), Mc)) of
                true -> xa_be_a64_neon_w256_fn(Fn);
                false -> xa_air_opt_lv_avx2_strip_fn(Fn)
            end
    end.

%% True when operand `op` has an i64-backed Wasm representation suitable for offset+16 matching.
% local
xa_be_wasm_vpair_i64_op_p(Op, Lvt) ->
    Tg = xa_air_v_op_tag(Op),
    case (Tg =:= 'imm-i') of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Tg =:= var) of
                true ->
                    begin
                        V = maps:get(xa_air_v_op_arg1(Op), Lvt, nil),
                        ((V =:= nil orelse V =:= []) orelse (V =:= 126))
                    end;
                false -> nil
            end
    end.

%% Collect same-block `v = l.add off0 (imm-i 16)` definitions of i64 type into `m` (`v -> off0`).
% local
xa_be_wasm_vpair_blk_add16(Insts, I, N, Lvt, M) ->
    case (I >= N) of
        true -> M;
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Ds = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            M1 = case ((Op =:= "l.add") andalso
                (is_list(Ds) andalso Ds =/= []) andalso
                al_null(al_cdr(Ds)) andalso
                (xa_be_wasm_tyname(xa_air_v_dst_type(al_car(Ds))) =:= "i64") andalso
                (is_list(Args) andalso Args =/= []) andalso
                al_pairp(al_cdr(Args))) of
                true ->
                    A0 = al_nth(0, Args),
                    A1 = al_nth(1, Args),
                    Dn = xa_air_v_dst_name(al_car(Ds)),
                    case ((xa_air_v_op_tag(A1) =:= 'imm-i') andalso
                        (xa_air_v_op_arg1(A1) == 16) andalso
                        al_truthy(xa_be_wasm_vpair_i64_op_p(A0, Lvt))) of
                        true -> al_put(M, Dn, A0);
                        false -> case ((xa_air_v_op_tag(A0) =:= 'imm-i') andalso
                            (xa_air_v_op_arg1(A0) == 16) andalso
                            al_truthy(xa_be_wasm_vpair_i64_op_p(A1, Lvt))) of
                            true -> al_put(M, Dn, A1);
                            false -> M
                        end
                    end;
                false -> M
            end,
            xa_be_wasm_vpair_blk_add16(Insts, al_wrap((I + 1)), N, Lvt, M1)
    end.

%% True when offset `off1` equals `off0 + 16` via immediate arithmetic or a same-block `add16` definition.
% local
xa_be_wasm_vpair_off16_p(Off0, Off1, Add16) ->
    case ((xa_air_v_op_tag(Off0) =:= 'imm-i') andalso (xa_air_v_op_tag(Off1) =:= 'imm-i')) of
        true -> K0 = xa_air_v_op_arg1(Off0),
        K1 = xa_air_v_op_arg1(Off1),
        ((K0 >= -9223372036854775808) andalso (K0 =< 9223372036854775791) andalso (K1 == (K0 + 16)));
        false -> case (xa_air_v_op_tag(Off1) =:= var) of
            true -> Src = maps:get(xa_air_v_op_arg1(Off1), Add16, nil),
            ((not (Src =:= nil orelse Src =:= [])) andalso (Src =:= Off0));
            false -> nil
        end
    end.

%% True when consecutive instructions `ins0` and `ins1` form a fusible 2x128-bit `v.load` or `v.store` pair.
% local
xa_be_wasm_vpair_match_p(Ins0, Ins1, Add16, Valtbl) ->
    Op0 = al_str(xa_air_inst_op(Ins0)),
    Op1 = al_str(xa_air_inst_op(Ins1)),
    A0 = xa_air_inst_args(Ins0),
    A1 = xa_air_inst_args(Ins1),
    case ((Op0 =:= "v.load") andalso (Op1 =:= "v.load")) of
        true -> D0 = al_car(xa_air_inst_dsts(Ins0)),
        D1 = al_car(xa_air_inst_dsts(Ins1)),
        case (al_nth(1, A0) =:= al_nth(1, A1)) of
            true ->
                case al_truthy(xa_be_wasm_vpair_off16_p(al_nth(2, A0), al_nth(2, A1), Add16)) of
                    true ->
                        case al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(D0))) of
                            true ->
                                case al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_dst_type(D1))) of
                                    true ->
                                        (not (xa_air_v_dst_name(D0) =:= xa_air_v_dst_name(D1)));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end;
        false -> case ((Op0 =:= "v.store") andalso (Op1 =:= "v.store")) of
            true -> case (al_nth(1, A0) =:= al_nth(1, A1)) of
                true ->
                    case al_truthy(xa_be_wasm_vpair_off16_p(al_nth(2, A0), al_nth(2, A1), Add16)) of
                        true ->
                            case al_truthy(xa_be_wasm_v128_ty_p(xa_air_v_op_type(al_nth(3, A0), Valtbl))) of
                                true ->
                                    xa_be_wasm_v128_ty_p(xa_air_v_op_type(al_nth(3, A1), Valtbl));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
            false -> nil
        end
    end.

%% Greedily match adjacent 2x128-bit load/store pairs in block `bi`, recording pair positions and fused `add16` uses.
% local
xa_be_wasm_vpair_scan_insts(Insts, I, N, Bi, Add16, Valtbl, Ppos, Fused) ->
    case (I >= N) of
        true -> al_cons(Ppos, Fused);
        false -> case ((al_wrap((I + 1)) < N) andalso
            al_truthy(xa_be_wasm_vpair_match_p(
                xa_air_v_inst_at(Insts, I),
                xa_air_v_inst_at(Insts, al_wrap((I + 1))),
                Add16,
                Valtbl
            ))) of
            true -> Off1 = al_nth(2, xa_air_inst_args(xa_air_v_inst_at(Insts, al_wrap((I + 1))))),
            V1 = case (xa_air_v_op_tag(Off1) =:= var) of
                true -> xa_air_v_op_arg1(Off1);
                false -> nil
            end,
            Fused1 = case ((not (V1 =:= nil orelse V1 =:= [])) andalso (not al_null(maps:get(V1, Add16, nil)))) of
                true ->
                    C = maps:get(V1, Fused, nil),
                    al_put(Fused, V1, case (C =:= nil orelse C =:= []) of
    true -> 1;
    false -> al_wrap((C + 1))
end);
                false -> Fused
            end,
            xa_be_wasm_vpair_scan_insts(
                Insts,
                al_wrap((I + 2)),
                N,
                Bi,
                Add16,
                Valtbl,
                al_put(Ppos, al_wrap((al_wrap((Bi * 4294967296)) + I)), true),
                Fused1
            );
            false -> xa_be_wasm_vpair_scan_insts(Insts, al_wrap((I + 1)), N, Bi, Add16, Valtbl, Ppos, Fused)
        end
    end.

%% Scan all blocks `bi..nb-1` for paired 2x128-bit accesses, accumulating `(ppos . fused)`.
% local
xa_be_wasm_vpair_scan_blks(Blks, Bi, Nb, Lvt, Valtbl, Ppos, Fused) ->
    case (Bi >= Nb) of
        true -> al_cons(Ppos, Fused);
        false ->
            Insts = xa_air_blk_insts(xa_air_v_blk_at(Blks, Bi)),
            N = xa_air_v_ninsts(Insts),
            Add16 = xa_be_wasm_vpair_blk_add16(Insts, 0, N, Lvt, #{}),
            R = xa_be_wasm_vpair_scan_insts(Insts, 0, N, Bi, Add16, Valtbl, Ppos, Fused),
            xa_be_wasm_vpair_scan_blks(Blks, al_wrap((Bi + 1)), Nb, Lvt, Valtbl, al_car(R), al_cdr(R))
    end.

%% Select `add16` variables whose every use across the function was absorbed into paired `offset=16` accesses.
% local
xa_be_wasm_vpair_dead(Ks, Fused, Uses, Srm, Slots, Dead) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dead;
        false ->
            K = al_car(Ks),
            Ok = ((maps:get(K, Fused, nil) =:= maps:get(K, Uses, nil)) andalso
                al_null(maps:get(K, Srm, nil)) andalso
                al_null(maps:get(K, Slots, nil))),
            xa_be_wasm_vpair_dead(
                al_cdr(Ks),
                Fused,
                Uses,
                Srm,
                Slots,
                case al_truthy(Ok) of
                    true -> al_put(Dead, K, true);
                    false -> Dead
                end
            )
    end.

%% Plan paired 2x128-bit `v.load`/`v.store` fusion for a function: returns `(cons pair-positions dead-add16-set)`.
xa_be_wasm_vpair_plan(Blks, Nb, Lvt, Valtbl, Uses, Srm, Slots) ->
    R = xa_be_wasm_vpair_scan_blks(Blks, 0, Nb, Lvt, Valtbl, #{}, #{}),
    Fused = al_cdr(R),
    al_cons(al_car(R), xa_be_wasm_vpair_dead(maps:keys(Fused), Fused, Uses, Srm, Slots, #{})).

%% Check a 32-byte vector access span `[base + off, base + off + 32)` once, folding `1..4080` into memarg offsets.
% local
xa_be_wasm_vmem_addr32(Base, Off, Fx, Mc, Acc) ->
    K = case (xa_air_v_op_tag(Off) =:= 'imm-i') of
        true -> xa_air_v_op_arg1(Off);
        false -> 0
    end,
    Ioff = xa_be_wasm_fn_info("__wasm_chk32_off", Mc),
    Ichk = xa_be_wasm_fn_info("__wasm_chk32", Mc),
    case ((not (Ioff =:= nil orelse Ioff =:= [])) andalso (1 =< K) andalso (K =< 4080)) of
        true ->
            R = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
            [xa_obj_wasm_call(al_nth(0, Ioff), xa_obj_wasm_i64_const((4096 - K), al_car(R))), al_cdr(R), K];
        false ->
            R0 = xa_be_wasm_op(Base, 126, nil, Fx, Mc, Acc),
            R1 = case ((xa_air_v_op_tag(Off) =:= 'imm-i') andalso (xa_air_v_op_arg1(Off) == 0)) of
                true -> R0;
                false ->
                    R_1 = xa_be_wasm_op(Off, 126, nil, Fx, al_cdr(R0), al_car(R0)),
                    al_cons(al_cons(124, al_car(R_1)), al_cdr(R_1))
            end,
            A = case (not (Ichk =:= nil orelse Ichk =:= [])) of
                true -> xa_obj_wasm_call(al_nth(0, Ichk), al_car(R1));
                false -> xa_be_wasm_chk_addr(32, Fx, al_cdr(R1), al_car(R1))
            end,
            [A, al_cdr(R1), 0]
    end.

%% Emit a fused 2x128-bit `v.load` or `v.store` pair sharing one checked i32 pointer and `offset=mo` / `offset=mo+16`.
xa_be_wasm_emit_vpair(Ins0, Ins1, Fx, Mc, Acc) ->
    Op = al_str(xa_air_inst_op(Ins0)),
    A0 = xa_air_inst_args(Ins0),
    A1 = xa_air_inst_args(Ins1),
    Ti = maps:get("ti", Fx, nil),
    R0 = xa_be_wasm_vmem_addr32(al_nth(1, A0), al_nth(2, A0), Fx, Mc, Acc),
    Mo = al_nth(2, R0),
    case (Op =:= "v.load") of
        true ->
            D0 = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins0))),
            D1 = xa_air_v_dst_name(al_car(xa_air_inst_dsts(Ins1))),
            A = begin
                _Th1 = al_nth(0, R0),
                _Th2 = xa_obj_wasm_local_tee(Ti, _Th1),
                _Th3 = xa_be_wasm_load_ty_o("vec", Mo, _Th2),
                _Th4 = xa_be_wasm_set(D0, 123, Fx, _Th3),
                _Th5 = xa_obj_wasm_local_get(Ti, _Th4),
                _Th6 = xa_be_wasm_load_ty_o("vec", al_wrap((Mo + 16)), _Th5),
                xa_be_wasm_set(D1, 123, Fx, _Th6)
            end,
            al_cons(A, al_nth(1, R0));
        false ->
            R1 = xa_be_wasm_op(al_nth(3, A0), 123, nil, Fx, al_nth(1, R0), xa_obj_wasm_local_tee(Ti, al_nth(0, R0))),
            ASt0 = xa_obj_wasm_local_get(Ti, xa_be_wasm_store_ty_o("vec", Mo, al_car(R1))),
            R2 = xa_be_wasm_op(al_nth(3, A1), 123, nil, Fx, al_cdr(R1), ASt0),
            al_cons(xa_be_wasm_store_ty_o("vec", al_wrap((Mo + 16)), al_car(R2)), al_cdr(R2))
    end.

%% True when every predecessor `p` of loop header `h` is either a forward entry `< h` or the loop body `b`.
% local
xa_be_wasm_nloop_preds_ok_p(Ps, H, B) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> true;
        false -> case ((al_car(Ps) < H) orelse (al_car(Ps) =:= B)) of
            true -> xa_be_wasm_nloop_preds_ok_p(al_cdr(Ps), H, B);
            false -> nil
        end
    end.

%% Detect consecutive 2-block natural loops `(h, h+1)` eligible for a native reducible Wasm `loop ... br 0 ... end`.
% local
xa_be_wasm_nloops_scan(Blks, Bidx, Preds, H, Nb, Hdrs, Bodies) ->
    case (al_wrap((H + 1)) >= Nb) of
        true -> al_cons(Hdrs, Bodies);
        false ->
            B = al_wrap((H + 1)),
            Bh = xa_air_v_blk_at(Blks, H),
            Bb = xa_air_v_blk_at(Blks, B),
            Th = xa_air_blk_term(Bh),
            Tb = xa_air_blk_term(Bb),
            OkT = case (not (Th =:= nil orelse Th =:= [])) of
                true ->
                    case (al_str(xa_air_term_op(Th)) =:= "br") of
                        true ->
                            case al_null(xa_air_blk_params(Bb)) of
                                true ->
                                    case (not (Tb =:= nil orelse Tb =:= [])) of
                                        true ->
                                            case (al_str(xa_air_term_op(Tb)) =:= "jump") of
                                                true ->
                                                    case (maps:get(xa_air_v_op_arg1(al_car(xa_air_term_args(Tb))), Bidx, nil) =:= H) of
                                                        true ->
                                                            case (maps:get(B, Preds, nil) =:= [H]) of
                                                                true ->
                                                                    xa_be_wasm_nloop_preds_ok_p(maps:get(H, Preds, nil), H, B);
                                                                false -> nil
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            case (not al_truthy(OkT)) of
                true -> xa_be_wasm_nloops_scan(Blks, Bidx, Preds, al_wrap((H + 1)), Nb, Hdrs, Bodies);
                false ->
                    Targs = xa_air_term_args(Th),
                    Bt = al_nth(1, Targs),
                    Bf = al_nth(2, Targs),
                    Ti = maps:get(xa_air_v_op_arg1(Bt), Bidx, nil),
                    Fi = maps:get(xa_air_v_op_arg1(Bf), Bidx, nil),
                    IsT = ((Ti =:= B) andalso al_null(xa_air_v_op_arg2(Bt)) andalso ((Fi < H) orelse (Fi > B))),
                    IsF = ((Fi =:= B) andalso al_null(xa_air_v_op_arg2(Bf)) andalso ((Ti < H) orelse (Ti > B))),
                    case (al_truthy(IsT) orelse al_truthy(IsF)) of
                        true ->
                            xa_be_wasm_nloops_scan(
                                Blks,
                                Bidx,
                                Preds,
                                al_wrap((H + 2)),
                                Nb,
                                al_put(Hdrs, H, al_cons(B, IsT)),
                                al_put(Bodies, B, H)
                            );
                        false -> xa_be_wasm_nloops_scan(Blks, Bidx, Preds, al_wrap((H + 1)), Nb, Hdrs, Bodies)
                    end
            end
    end.

%% Plan native reducible 2-block Wasm loops for a function: returns `(cons hdr-map body-map)`.
xa_be_wasm_nloops(Blks, Infos, Bidx, Nb) ->
    xa_be_wasm_nloops_scan(Blks, Bidx, xa_be_wasm_ssync_preds(Infos, 0, Nb, #{}), 0, Nb, #{}, #{}).

%% Emit the header branch of a native 2-block loop, exiting out of `loop` (depth +1/+2) and falling through to body `h+1`.
xa_be_wasm_emit_nloop_br(Tm, Bi, Fx, Mc, Acc) ->
    Args = xa_air_term_args(Tm),
    C0 = al_nth(0, Args),
    Bt = al_nth(1, Args),
    Bf = al_nth(2, Args),
    BodyIsT = al_cdr(maps:get(Bi, maps:get("nloop-hdr", Fx, nil), nil)),
    Ex = case al_truthy(BodyIsT) of
        true -> Bf;
        false -> Bt
    end,
    J = xa_be_wasm_edge_idx(Ex, Fx),
    case ((J > Bi) andalso al_null(xa_air_v_op_arg2(Ex))) of
        true ->
            R0 = xa_be_wasm_push_br_cond(C0, BodyIsT, Fx, Mc, Acc),
            al_cons(xa_be_wasm_brif(Ex, Bi, 1, Fx, al_car(R0)), al_cdr(R0));
        false ->
            R0_1 = xa_be_wasm_push_br_cond(C0, BodyIsT, Fx, Mc, Acc),
            R1 = xa_be_wasm_edge(Ex, Bi, 2, Fx, al_cdr(R0_1), xa_obj_wasm_if(64, al_car(R0_1))),
            al_cons(xa_obj_wasm_end(al_car(R1)), al_cdr(R1))
    end.

%% Emit the back-edge jump of a native 2-block loop body directly to its enclosing `loop` (`br 0`).
xa_be_wasm_emit_nloop_back(Tm, H, Fx, Mc, Acc) ->
    R = xa_be_wasm_edge_copy(al_car(xa_air_term_args(Tm)), H, Fx, Mc, Acc),
    al_cons(xa_obj_wasm_br(0, al_car(R)), al_cdr(R)).

%% True when forward Wasm byte list `bs` contains contiguous 4-byte sequence `(b0 b1 b2 b3)`.
% local
xa_be_wasm_bytes_has4_p(Bs, B0, B1, B2, B3) ->
    case ((Bs =:= nil orelse Bs =:= []) orelse
        al_null(al_cdr(Bs)) orelse
        al_null(al_cdr(al_cdr(Bs))) orelse
        al_null(al_cdr(al_cdr(al_cdr(Bs))))) of
        true -> nil;
        false -> case ((al_nth(0, Bs) =:= B0) andalso
            (al_nth(1, Bs) =:= B1) andalso
            (al_nth(2, Bs) =:= B2) andalso
            (al_nth(3, Bs) =:= B3)) of
            true -> true;
            false -> xa_be_wasm_bytes_has4_p(al_cdr(Bs), B0, B1, B2, B3)
        end
    end.

%% True when forward Wasm byte list `bs` contains contiguous 3-byte sequence `(b0 b1 b2)`.
% local
xa_be_wasm_bytes_has3_p(Bs, B0, B1, B2) ->
    case ((Bs =:= nil orelse Bs =:= []) orelse al_null(al_cdr(Bs)) orelse al_null(al_cdr(al_cdr(Bs)))) of
        true -> nil;
        false -> case ((al_nth(0, Bs) =:= B0) andalso (al_nth(1, Bs) =:= B1) andalso (al_nth(2, Bs) =:= B2)) of
            true -> true;
            false -> xa_be_wasm_bytes_has3_p(al_cdr(Bs), B0, B1, B2)
        end
    end.

%% Minimal `f32` `v.div` + `v.sqrt` AIR-L module verifying `f32x4.div` (231) and `f32x4.sqrt` (227) emission.
% local
xa_be_wasm_f32_divsqrt_src() ->
    ("(air-module wasm_f32_ds\n" ++ "  (func f32_ds ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec)))) -> (val)\n" ++ "    (attrs (effects read write) loop-opt)\n" ++ "    (block entry ((d val ((kind f32-vec))) (a val ((kind f32-vec))) (b val ((kind f32-vec))))\n" ++ "      (= (va (vec f32 4)) (v.load (type (vec f32 4)) a (i 11)))\n" ++ "      (= (vb (vec f32 4)) (v.load (type (vec f32 4)) b (i 11)))\n" ++ "      (= (vs (vec f32 4)) (v.sqrt va))\n" ++ "      (= (vr (vec f32 4)) (v.div vs vb))\n" ++ "      (v.store (type (vec f32 4)) d (i 11) vr)\n" ++ "      (ret d))))\n").

%% Minimal dual-width `lv-avx2` f64 add map fixture for `xa-be-wasm-w256-selftest`.
% local
xa_be_wasm_w256_st_src() ->
    ("(air-module wasm_w256\n" ++ "  (func w256_add ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64)) -> (val)\n" ++ "    (attrs (effects read write div sync) loop-opt)\n" ++ "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (b val ((kind f64-vec))) (n i64))\n" ++ "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" ++ "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n" ++ "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" ++ "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n" ++ "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (= (vb (vec f64 4)) (v.load (type (vec f64 4)) b o4))\n" ++ "      (= (vr (vec f64 4)) (v.add va vb)) (v.store (type (vec f64 4)) d o4 vr) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n" ++ "    (block vz () (v.zeroupper) (jump done i4))\n" ++ "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done i2)))\n" ++ "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n" ++ "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (= (vb2 (vec f64 2)) (v.load (type (vec f64 2)) b o2))\n" ++ "      (= (vr2 (vec f64 2)) (v.add va2 vb2)) (v.store (type (vec f64 2)) d o2 vr2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n" ++ "    (block done ((ix i64)) (ret d))))\n").

%% Mismatched-exit `lv-avx2` fixture (`vz` exits to `done`, `h2` exits to `done2`): must fail closed to 128-bit strip.
% local
xa_be_wasm_w256_bad_src() ->
    ("(air-module wasm_w256_bad\n" ++ "  (func w256_bad ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64)) -> (val)\n" ++ "    (attrs (effects read write div sync) loop-opt)\n" ++ "    (block entry ((d val ((kind f64-vec))) (a val ((kind f64-vec))) (n i64))\n" ++ "      (= (l4 i64) (l.sub n (i 4))) (= (l2 i64) (l.sub n (i 2))) (jump sel))\n" ++ "    (block sel () (attrs lv-avx2) (= (hx b1) (l.cpu.has (sym avx2-fma))) (br hx (h4 (i 0)) (h2 (i 0))))\n" ++ "    (block h4 ((i4 i64)) (attrs loop-header) (= (c4 b1) (l.le i4 l4)) (br c4 b4 vz))\n" ++ "    (block b4 () (= (s4 i64) (l.shl i4 (i 3))) (= (o4 i64) (l.add s4 (i 11)))\n" ++ "      (= (va (vec f64 4)) (v.load (type (vec f64 4)) a o4)) (v.store (type (vec f64 4)) d o4 va) (= (n4 i64) (l.add i4 (i 4))) (jump h4 n4))\n" ++ "    (block vz () (v.zeroupper) (jump done i4))\n" ++ "    (block h2 ((i2 i64)) (attrs loop-header) (= (c2 b1) (l.le i2 l2)) (br c2 b2 (done2 i2)))\n" ++ "    (block b2 () (= (s2 i64) (l.shl i2 (i 3))) (= (o2 i64) (l.add s2 (i 11)))\n" ++ "      (= (va2 (vec f64 2)) (v.load (type (vec f64 2)) a o2)) (v.store (type (vec f64 2)) d o2 va2) (= (n2 i64) (l.add i2 (i 2))) (jump h2 n2))\n" ++ "    (block done ((ix i64)) (ret d))\n" ++ "    (block done2 ((iy i64)) (ret a))))\n").

%% Unit self-test for Wasm32 2x128-bit SIMD128 legalization, `offset=16` fusion, fail-closed bad-exit, and f32 div/sqrt.
xa_be_wasm_w256_selftest() ->
    Infos = al_put(al_put(al_put(al_put(#{}, "rt_wasm_oob_trap", [0]), "__wasm_chk16", [1]), "__wasm_chk32", [2]), "__wasm_chk32_off", [3]),
    Mc = al_put(al_put(#{}, "nogc", #{}), "fns", Infos),
    Pr = xa_air_parse_str(xa_be_wasm_w256_st_src()),
    Fn0 = case al_truthy(al_car(Pr)) of
        true -> al_car(xa_air_mod_funcs(al_cdr(Pr)));
        false -> nil
    end,
    Fn1 = case (Fn0 =:= nil orelse Fn0 =:= []) of
        true -> nil;
        false -> xa_be_wasm_w256_fn(Fn0, Mc)
    end,
    Rec = case (Fn1 =:= nil orelse Fn1 =:= []) of
        true -> nil;
        false -> al_car(xa_be_wasm_compile_fn(Fn0, nil, nil, nil, Mc))
    end,
    Body = case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> lists:reverse(al_nth(4, Rec))
    end,
    HasLd16 = xa_be_wasm_bytes_has4_p(Body, 253, 0, 4, 16),
    HasSt16 = xa_be_wasm_bytes_has4_p(Body, 253, 11, 4, 16),
    HasNloop = xa_be_wasm_bytes_has3_p(Body, 12, 0, 11),
    Bpr = xa_air_parse_str(xa_be_wasm_w256_bad_src()),
    Bfn0 = case al_truthy(al_car(Bpr)) of
        true -> al_car(xa_air_mod_funcs(al_cdr(Bpr)));
        false -> nil
    end,
    Bfn1 = case (Bfn0 =:= nil orelse Bfn0 =:= []) of
        true -> nil;
        false -> xa_be_wasm_w256_fn(Bfn0, Mc)
    end,
    BadOk = ((not (Bfn1 =:= nil orelse Bfn1 =:= [])) andalso
        (not al_truthy(xa_air_opt_lv_avx2_p(Bfn1))) andalso
        al_null(maps:get("h4", xa_air_fn_blkidx(Bfn1), nil))),
    Dpr = xa_air_parse_str(xa_be_wasm_f32_divsqrt_src()),
    Dfn0 = case al_truthy(al_car(Dpr)) of
        true -> al_car(xa_air_mod_funcs(al_cdr(Dpr)));
        false -> nil
    end,
    Drec = case (Dfn0 =:= nil orelse Dfn0 =:= []) of
        true -> nil;
        false -> al_car(xa_be_wasm_compile_fn(Dfn0, nil, nil, nil, Mc))
    end,
    Dbody = case (Drec =:= nil orelse Drec =:= []) of
        true -> nil;
        false -> lists:reverse(al_nth(4, Drec))
    end,
    HasF32Sqrt = xa_be_wasm_bytes_has3_p(Dbody, 253, 227, 1),
    HasF32Div = xa_be_wasm_bytes_has3_p(Dbody, 253, 231, 1),
    Ok = case (not (Fn1 =:= nil orelse Fn1 =:= [])) of
        true ->
            case (not al_truthy(xa_air_opt_lv_avx2_p(Fn1))) of
                true ->
                    case al_truthy(HasLd16) of
                        true ->
                            case al_truthy(HasSt16) of
                                true ->
                                    case al_truthy(HasNloop) of
                                        true ->
                                            case al_truthy(BadOk) of
                                                true ->
                                                    case al_truthy(HasF32Sqrt) of true -> HasF32Div; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case al_truthy(Ok) of
        true -> true;
        false ->
            error(("wasm-w256 selftest: " ++ format_sexp(
    [
        ld16,
        HasLd16,
        st16,
        HasSt16,
        nloop,
        HasNloop,
        bad,
        BadOk,
        'f32-sqrt',
        HasF32Sqrt,
        'f32-div',
        HasF32Div
    ]
)))
    end.

%% CLI entry point for `xa-be-wasm-w256-selftest` (`--call xa-be-wasm-w256-selftest-cli`).
% !caps: !io
xa_be_wasm_w256_selftest_cli() ->
    xa_be_wasm_w256_selftest(),
    print("[PASS] wasm32 2x128 SIMD128 legalization, offset=16 fusion, native loop, bad-exit & f32 div/sqrt"),
    0.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_put(M, K, V) when is_map(M) -> maps:put(K, V, M);
al_put({al_vec, L}, I, V) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    {Prefix, [_ | Suffix]} = lists:split(K, L),
    {al_vec, Prefix ++ [V | Suffix]}.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

