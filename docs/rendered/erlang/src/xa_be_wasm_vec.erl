% [Alien pure view (erlang) | 39 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xa_be_wasm_vec_ready_p/0, xa_be_wasm_emit_fma/5, xa_be_wasm_emit_f16/5, xa_be_wasm_emit_vfma/4, xa_be_wasm_emit_vf16/5, xa_be_wasm_emit_vsdot/4, xa_be_wasm_sdot_fixture_bytes/1, xa_be_wasm_sdot_fixture_cli/0, xa_be_wasm_mem_plan/4, xa_be_wasm_init_heap_pages/1, xa_be_wasm_env_import_p/2, xa_be_wasm_scan_rec_body/4, xa_be_wasm_scan_recs/5, xa_be_wasm_split_data_blocks/6, xa_be_wasm_flatten_live_blks/3, xa_be_wasm_layout_data_shaken/5, xa_be_wasm_finish_funcs_live/8]).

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

%% Scan one forward unresolved Wasm body for direct call/ref targets (`call`/`return_call`/`ref.func`/`tbr`) and
%% data-label placeholders (`a32`/`a64`), returning `(cons targets refs)`.
xa_be_wasm_scan_rec_body(Xs, OobFidx, Tgs, Refs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(Tgs, Refs);
        false -> case al_pairp(al_car(Xs)) of
            true -> H = al_car(al_car(Xs)),
            case ((H =:= a32) orelse (H =:= a64)) of
                true -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, Tgs, al_cons(al_nth(1, al_car(Xs)), Refs));
                false -> case (H =:= tbr) of
                    true -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, al_cons(OobFidx, Tgs), Refs);
                    false -> xa_be_wasm_scan_rec_body(al_cdr(Xs), OobFidx, Tgs, Refs)
                end
            end;
            false -> case ((al_car(Xs) =:= 16) orelse (al_car(Xs) =:= 18) orelse (al_car(Xs) =:= 210)) of
                true -> R = xa_obj_wasm_pp_uleb(al_cdr(Xs), 0, 1),
                xa_be_wasm_scan_rec_body(al_cdr(R), OobFidx, al_cons(al_car(R), Tgs), Refs);
                false -> xa_be_wasm_scan_rec_body(
                    al_car(xa_obj_wasm_pp_copy_imm(al_car(Xs), al_cdr(Xs), nil)),
                    OobFidx,
                    Tgs,
                    Refs
                )
            end
        end
    end.

%% Scan all pre-finished records starting at index `idx`, building `(cons callmap refmap)`.
xa_be_wasm_scan_recs(Recs, Idx, OobFidx, Cmap, Rmap) ->
    case (Recs =:= nil orelse Recs =:= []) of
        true -> al_cons(Cmap, Rmap);
        false ->
            Sr = xa_be_wasm_scan_rec_body(lists:reverse(al_nth(4, al_car(Recs))), OobFidx, nil, nil),
            xa_be_wasm_scan_recs(
                al_cdr(Recs),
                al_wrap((Idx + 1)),
                OobFidx,
                al_put(Cmap, Idx, al_car(Sr)),
                al_put(Rmap, Idx, al_cdr(Sr))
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

%% Scan closure-thunk bodies for any newly reached code labels in `ks`, collecting new call targets and data refs.
% local
xa_be_wasm_scan_code_thunks(Ks, Mc3, OobFidx, SeenTh, Tgs, Refs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> [SeenTh, Tgs, Refs];
        false ->
            Fnm = xa_be_wasm_code_lbl_name(al_car(Ks), Mc3),
            case ((Fnm =:= nil orelse Fnm =:= []) orelse (not al_null(maps:get(Fnm, SeenTh, nil)))) of
                true -> xa_be_wasm_scan_code_thunks(al_cdr(Ks), Mc3, OobFidx, SeenTh, Tgs, Refs);
                false ->
                    Sr = xa_be_wasm_scan_rec_body(lists:reverse(xa_be_wasm_thunk_body(Fnm, Mc3)), OobFidx, Tgs, Refs),
                    xa_be_wasm_scan_code_thunks(
                        al_cdr(Ks),
                        Mc3,
                        OobFidx,
                        al_put(SeenTh, Fnm, true),
                        al_car(Sr),
                        al_cdr(Sr)
                    )
            end
    end.

%% Scan pre-allocated dynamic-closure thunks in `ord` for initial call targets and data refs.
% local
xa_be_wasm_scan_dyn_thunks(Ord, Mc3, OobFidx, SeenTh, Tgs, Refs) ->
    case (Ord =:= nil orelse Ord =:= []) of
        true -> [SeenTh, Tgs, Refs];
        false ->
            Fnm = al_car(Ord),
            case (not al_null(maps:get(Fnm, SeenTh, nil))) of
                true -> xa_be_wasm_scan_dyn_thunks(al_cdr(Ord), Mc3, OobFidx, SeenTh, Tgs, Refs);
                false ->
                    Sr = xa_be_wasm_scan_rec_body(lists:reverse(xa_be_wasm_thunk_body(Fnm, Mc3)), OobFidx, Tgs, Refs),
                    xa_be_wasm_scan_dyn_thunks(
                        al_cdr(Ord),
                        Mc3,
                        OobFidx,
                        al_put(SeenTh, Fnm, true),
                        al_car(Sr),
                        al_cdr(Sr)
                    )
            end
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

%% Iterate joint function + data + closure-thunk reachability to a fixed point.
% local
xa_be_wasm_joint_loop(Roots, Seen, SeenTh, Ref, Cmap, Rmap, Mod, Funord, Strord, RtBlks, RawBlks, Mc3, OobFidx) ->
    Seen1 = xa_obj_wasm_pp_reach(Roots, Cmap, Seen),
    Ref1 = xa_be_wasm_add_fidx_refs(maps:keys(Seen1), Rmap, Ref),
    Df = xa_be_wasm_data_fix(Mod, Funord, Strord, RtBlks, RawBlks, Ref1),
    Ref2 = al_nth(0, Df),
    Tr = xa_be_wasm_scan_code_thunks(maps:keys(Ref2), Mc3, OobFidx, SeenTh, nil, nil),
    SeenTh2 = al_nth(0, Tr),
    NewTgs = xa_be_wasm_unseen_tgs(al_nth(1, Tr), Seen1, nil),
    Ref3 = xa_be_wasm_put_lbls(al_nth(2, Tr), Ref2),
    case ((is_list(NewTgs) andalso NewTgs =/= []) orelse (al_len(Ref3) > al_len(Ref2))) of
        true ->
            xa_be_wasm_joint_loop(
                NewTgs,
                Seen1,
                SeenTh2,
                Ref3,
                Cmap,
                Rmap,
                Mod,
                Funord,
                Strord,
                RtBlks,
                RawBlks,
                Mc3,
                OobFidx
            );
        false -> [Seen1, Ref3, al_nth(1, Df), al_nth(2, Df)]
    end.

%% Jointly shake wasm32 functions, runtime `.data`, pooled raw data, static closures, and interned strings.
%% Returns `(list segs amap ffi-base ffi-limit mmap-base mc4 live-seen)`.
xa_be_wasm_layout_data_shaken(PreRecs, Nimp, ExportFidxs, BcloRefs, Mc3) ->
    Mod = maps:get("cmod", Mc3, nil),
    OobFidx = xa_be_wasm_fidx("rt_wasm_oob_trap", Mc3),
    Sr = xa_be_wasm_scan_recs(PreRecs, Nimp, OobFidx, #{}, #{}),
    Dt = xa_be_wasm_scan_dyn_thunks(maps:get("thunk-ord", Mc3, nil), Mc3, OobFidx, #{}, ExportFidxs, nil),
    RtBlks = xa_be_wasm_split_data_blocks(xa_norm_insts(xa_be_wasm_rt_data(BcloRefs)), nil, nil, nil, nil, nil),
    Owndata = xa_be_wasm_own_data(),
    Rbigs = lists:reverse(xa_cmod_xcmbigord(Mod)),
    Rsyms = lists:reverse(xa_cmod_xcmsymord(Mod)),
    D7 = begin
        _Th1 = xa_asm(nil, label("xa_user_globals_start"), label("xa_const_globals_start")),
        _Th2 = xa_emit_data_bigslots(Rbigs, Mod, _Th1),
        _Th3 = xa_emit_data_quoslots(lists:reverse(xa_cmod_xcmquos(Mod)), Mod, _Th2),
        _Th4 = xa_emit_data_symslots(Rsyms, Mod, _Th3),
        _Th5 = xa_asm_lbl("xa_const_globals_end", _Th4),
        _Th6 = xa_asm_lbl("xa_mut_globals_start", _Th5),
        _Th7 = xa_emit_data_globs(lists:reverse(xa_cmod_xcmglobord(Mod)), Mod, _Th6),
        _Th8 = xa_asm_lbl("xa_mut_globals_end", _Th7),
        _Th9 = xa_asm_lbl("xa_user_globals_end", _Th8),
        _Th10 = xa_emit_data_symstrs(Rsyms, Mod, _Th9),
        xa_emit_data_bigstrs(Rbigs, Mod, _Th10)
    end,
    TailRev = begin
        _Th1_1 = xa_asm(nil, label("xa_exports_table")),
        _Th2_1 = xa_emit_data_exports_body(xa_export_names_for(Mod), Mod, _Th1_1),
        _Th3_1 = xa_emit_exports_term_onto(_Th2_1),
        xa_emit_data_prof_table(Mod, _Th3_1)
    end,
    RawBlks = xa_be_wasm_split_data_blocks(
        xa_norm_insts(xa_air_pool_raw_data(xa_cmod_xcmdata(Mod))),
        nil,
        nil,
        nil,
        nil,
        nil
    ),
    BaseRef = begin
        _Th1_2 = al_put(al_put(al_put(#{}, "rt_static_roots_start", true), "rt_str_empty", true), "rt_semi_size", true),
        _Th2_2 = xa_be_wasm_put_lbls(al_nth(2, Dt), _Th1_2),
        _Th3_2 = xa_be_wasm_collect_data_refs(Owndata, _Th2_2),
        _Th4_1 = xa_be_wasm_collect_data_refs(xa_norm_insts(lists:reverse(D7)), _Th3_2),
        xa_be_wasm_collect_data_refs(xa_norm_insts(lists:reverse(TailRev)), _Th4_1)
    end,
    Jf = xa_be_wasm_joint_loop(
        al_nth(1, Dt),
        #{},
        al_nth(0, Dt),
        BaseRef,
        al_car(Sr),
        al_cdr(Sr),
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
    Rtdata = xa_be_wasm_flatten_live_blks(RtBlks, RefFinal, nil),
    RawKept = xa_be_wasm_flatten_live_blks(RawBlks, RefFinal, nil),
    Udata = begin
        _Th1_3 = D7,
        _Th2_3 = xa_emit_data_strs(al_nth(2, Jf), Mod, _Th1_3),
        _Th3_3 = xa_rev_prepend(RawKept, _Th2_3),
        _Th4_2 = xa_emit_data_fnclos(al_nth(3, Jf), Mod, _Th3_3),
        _Th5_1 = xa_rev_prepend(lists:reverse(TailRev), _Th4_2),
        _Th6_1 = lists:reverse(_Th5_1),
        xa_norm_insts(_Th6_1)
    end,
    DataAll = xa_append_fast(Rtdata, xa_append_fast(Udata, Owndata)),
    Base = xa_be_wasm_data_base(Mc3),
    P1 = xa_be_wasm_data_pass1(DataAll, Base, #{}),
    FfiBase = xa_be_wasm_align(al_car(P1), 65536),
    FfiLimit = (FfiBase + xa_be_wasm_ffi_size(Mc3)),
    MmapBase = FfiLimit,
    Amap = begin
        _Th1_4 = al_cdr(P1),
        _Th2_4 = xa_be_wasm_mput("rt_wasm_scratch_cells", xa_be_wasm_scratch(Mc3), _Th1_4),
        _Th3_4 = xa_be_wasm_mput("rt_wasm_mmap_base", MmapBase, _Th2_4),
        _Th4_3 = xa_be_wasm_mput("rt_wasm_ffi_base", FfiBase, _Th3_4),
        xa_be_wasm_mput("rt_wasm_ffi_limit", FfiLimit, _Th4_3)
    end,
    P2 = xa_be_wasm_data_pass2(DataAll, Base, Amap, Mc3, nil),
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
                    Pp = xa_obj_wasm_pp_body(
                        xa_be_wasm_resolve_body(al_nth(4, R), Amap, nil),
                        xa_obj_wasm_len(al_nth(1, R)),
                        al_nth(3, R),
                        al_nth(2, R),
                        xa_be_wasm_fidx("rt_wasm_oob_trap", Mc)
                    ),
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

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

