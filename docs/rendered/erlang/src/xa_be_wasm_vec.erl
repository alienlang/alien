% [Alien pure view (erlang) | 21 fns, 0 structs | 2 effectful]
-module(alien_mod).
-export([xa_be_wasm_vec_ready_p/0, xa_be_wasm_emit_fma/5, xa_be_wasm_emit_f16/5, xa_be_wasm_emit_vfma/4, xa_be_wasm_emit_vf16/5, xa_be_wasm_emit_vsdot/4, xa_be_wasm_sdot_fixture_bytes/1, xa_be_wasm_sdot_fixture_cli/0, xa_be_wasm_mem_plan/4, xa_be_wasm_init_heap_pages/1, xa_be_wasm_env_import_p/2]).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

