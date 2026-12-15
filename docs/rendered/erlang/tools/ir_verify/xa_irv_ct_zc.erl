% [Alien pure view (erlang) | 93 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xct_entry_c_struct/3, xct_entry_args_zc/7, xct_precompute_rec_fns/2, xcb_precompute_rec_fns/2, xcb_mir_air_tag/1, xcb_gen_mir_lbl_p/1, xcb_exact_lbl_ok_p/2, xcb_mir_air_fn/5, xcb_mir_bind_prio/5, xcb_resolve_mir_lbl/5, xcb_pick_mir_lbl/7, xcb_mir_pos_order_ok_p/2, xcb_mir_all_untagged_in_fns_p/2, xcb_mir_put_name/6, xct_fn_rec_p/2, xct_alloca_rec_p/2, xct_rec_mark/2, xct_eval_alloca/3, xct_rt_hw_leaf_kind_p/1, xct_alloca_access_check/9, xct_di_inter/2, xct_di_union/2, xct_di_only/1, xct_refine_u_facts/4, xct_apply_call_sum/3, xct_fld_load_di/5, xct_po_join/2, xct_po_sum/2, xct_po_add/2, xct_po_addsub/3, xct_di_ser/1, xcb_di/1, xcb_diz/1, xcb_set_di/2, xcb_join_diz/2, xcb_mark_di/5, xcb_di_drop_pfx/2, xcb_regs_drop_di_pfx/2, xcb_a64_lr_reg_p/1, xcb_a64_mark_lr_slot/1, xcb_a64_lr_saved_p/3, xcb_restore_a64_lr/5, xct_zc_rawbuf_ptr_p/2, xcb_zc_ffi_disjoint_p/3, xcb_mnames_has_val_p/2, xcb_apply_diz/2, xct_eval_vload/3, xct_eval_vstore/2, xct_rt_ext_probe_apply/4, xct_eval_ext_raw/3, xct_zc_buf_alloca_err/5, xct_rt_zc_aead_hw/5, xct_rt_zc_shani/4, xct_rt_zc_ffi/4, xcb_rt_extra_arg_n/2, xcb_rt_load_extra/6, xcb_build_alloca_map/4, xcb_try_alloca_mat/3, xcb_alloca_access_check/9, xcb_alloca_all_ids/2, xcb_any_stack_sec_p/1, xcb_alloca_spill_err/3, xcb_step_zc_ops/4, xcb_rt_ext_call/5]).

%% Build a field-tracked raw C-ABI struct/array region at byte offsets 0, 8, 16, ... (untagged pointer, po = 0).
%% Undeclared offsets read as secret fail-closed (`ms = t, cs = t`). Returns `(values c ptr-av)`.
% -spec xct_entry_c_struct(xai_cfg_map(), list(), string()) -> any().
xct_entry_c_struct(C, Fs, Id) ->
    {values, C2, M} = xct_entry_c_fields(C, Fs, Id, 0, 0, #{}),
    {values, xct_fld_init(al_put(xct_rg_put(C2, Id, true, true, nil, "obj"), "sspec", true), Id, M), xct_with_po(xct_mk(nil, 0, 0, nil, nil, al_put(#{}, Id, true), nil), 0)}.

%% Populate field-map slots at 8-byte offsets `off` for raw C struct fields `fs`: `(values c slots)`.
% local
% -spec xct_entry_c_fields(xai_cfg_map(), list(), string(), integer(), integer(), xct_amap()) -> any().
xct_entry_c_fields(C, Fs, Id, Off, K, M) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> {values, C, M};
        false ->
            {values, C2, V} = xct_entry_c_field(C, al_car(Fs), (Id ++ "." ++ al_str(K))),
            xct_entry_c_fields(C2, al_cdr(Fs), Id, al_wrap((Off + 8)), al_wrap((K + 1)), al_put(M, Off, V))
    end.

%% Abstract value of one raw C-struct field spec (`p` public i64, `x` secret i64, `b` borrowed secret raw buffer,
%% `B` borrowed public raw buffer, integer `N` exact public constant, or nested `c[...]`): `(values c av)`.
% local
% -spec xct_entry_c_field(xai_cfg_map(), any(), string()) -> any().
xct_entry_c_field(C, F, Id) ->
    case (is_list(F) andalso F =/= []) of
        true -> xct_entry_c_struct(C, al_nth(1, F), Id);
        false -> case is_number(F) of
            true -> {values, C, xct_const(F)};
            false -> case (F =:= "p") of
                true -> {values, C, xct_pub()};
                false -> case (F =:= "x") of
                    true -> {values, C, xct_sec()};
                    false -> case (F =:= "b") of
                        true -> xct_entry_av(C, "rawbuf-s", Id, true);
                        false -> case (F =:= "B") of
                            true -> xct_entry_av(C, "rawbuf-p", Id, nil);
                            false -> {values, C, xct_top()}
                        end
                    end
                end
            end
        end
    end.

%% Build entry argument values, tagging exact boxed `(rawbuf, fix)` entry span pairs `(i, i+1)` with
%% `"p:arg<i>"` and `"c:arg<i>"` in slot 13 for proven-disjoint `rt_ffi_zc_*` output span verification.
% -spec xct_entry_args_zc(xai_cfg_map(), xai_str_list(), integer(), list(), xct_amap(), any(), list()) -> any().
xct_entry_args_zc(C, Kinds, I, Idxs, Ovr, PrevId, Acc) ->
    case (Kinds =:= nil orelse Kinds =:= []) of
        true -> {values, C, lists:reverse(Acc)};
        false ->
            Ki = al_car(Kinds),
            Oi = maps:get(I, Ovr, nil),
            K = case (Oi =:= nil orelse Oi =:= []) of
                true -> Ki;
                false -> Oi
            end,
            Sec = xav_list_any_p(fun(J) -> (J =:= I) end, Idxs),
            Id = ("arg" ++ al_str(I)),
            PairP = case (PrevId =:= nil orelse PrevId =:= []) of
                true ->
                    case ((Oi =:= "rawbuf-s") orelse (Oi =:= "rawbuf-p")) of
                        true ->
                            case ((Ki =:= "fix") orelse (Ki =:= "val")) of
                                true ->
                                    case al_pairp(al_cdr(Kinds)) of
                                        true ->
                                            case (al_car(al_cdr(Kinds)) =:= "fix") of
                                                true ->
                                                    case al_truthy(begin
                                                        On = maps:get(al_wrap((I + 1)), Ovr, nil),
                                                        ((On =:= nil orelse On =:= []) orelse (On =:= "fix"))
                                                    end) of
                                                        true ->
                                                            (not al_truthy(xav_list_any_p(fun(J_1) -> (J_1 =:= al_wrap((I + 1))) end, Idxs)));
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
            {values, C2, Av0} = xct_entry_arg(C, K, I, Sec),
            Av = case al_truthy(PairP) of
                true -> al_put(Av0, 13, ("p:" ++ Id));
                false -> case is_list(PrevId) of
                    true -> al_put(Av0, 13, ("c:" ++ PrevId));
                    false -> Av0
                end
            end,
            xct_entry_args_zc(
                C2,
                al_cdr(Kinds),
                al_wrap((I + 1)),
                Idxs,
                Ovr,
                case al_truthy(PairP) of
                    true -> Id;
                    false -> nil
                end,
                al_cons(Av, Acc)
            )
    end.

%% Return the set of functions in call graph `adj` (`fn -> (list callee)`) lying on any directed cycle (`u ->+ u`).
% local
% -spec xct_cg_rec_fns(xct_amap()) -> xct_amap().
xct_cg_rec_fns(Adj) ->
    xav_list_fold(
        fun(Acc, U) -> case al_truthy(xct_cg_reaches_p(Adj, U, maps:get(U, Adj, nil), #{})) of
                true -> al_put(Acc, U, true);
                false -> Acc
            end end,
        #{},
        maps:keys(Adj)
    ).

%% True when `want` is reachable from worklist `wl` in call graph `adj` (BFS/DFS with visited map `vis`).
% local
% -spec xct_cg_reaches_p(xct_amap(), string(), list(), xct_amap()) -> boolean().
xct_cg_reaches_p(Adj, Want, Wl, Vis) ->
    case (Wl =:= nil orelse Wl =:= []) of
        true -> nil;
        false ->
            V = al_car(Wl),
            case (V =:= Want) of
                true -> true;
                false -> case maps:is_key(V, Vis) of
                    true -> xct_cg_reaches_p(Adj, Want, al_cdr(Wl), Vis);
                    false -> xct_cg_reaches_p(
                        Adj,
                        Want,
                        xav_append_fast(al_map_get_or(Adj, V, nil), al_cdr(Wl)),
                        al_put(Vis, V, true)
                    )
                end
            end
    end.

%% Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` before memoized rounds.
% -spec xct_precompute_rec_fns(xai_cfg_map(), boolean()) -> xct_amap().
xct_precompute_rec_fns(Fns, RtMode) ->
    Adj = xav_list_fold(
        fun(Acc, Fn) -> F = maps:get(Fn, Fns, nil),
            Bs = case ((is_list(F) andalso F =/= []) andalso (xav_list_len(F) >= 4)) of
                true -> al_cdr(al_cdr(al_cdr(F)));
                false -> nil
            end,
            al_put(Acc, Fn, maps:keys(xct_air_cg_blks(Bs, Fns, RtMode, #{}))) end,
        #{},
        maps:keys(Fns)
    ),
    xct_cg_rec_fns(Adj).

%% Collect direct module-callee names from AIR-L blocks `bs` into deduplicated set `seen`.
% local
% -spec xct_air_cg_blks(any(), xai_cfg_map(), boolean(), xct_amap()) -> xct_amap().
xct_air_cg_blks(Bs, Fns, RtMode, Seen) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> Seen;
        false ->
            B = al_car(Bs),
            case ((is_list(B) andalso B =/= []) andalso
                (xav_air_id(al_car(B)) =:= "block") andalso
                (xav_list_len(B) >= 4)) of
                true ->
                    xct_air_cg_blks(
                        al_cdr(Bs),
                        Fns,
                        RtMode,
                        xct_air_cg_forms(al_cdr(al_cdr(al_cdr(B))), Fns, RtMode, Seen)
                    );
                false -> xct_air_cg_blks(al_cdr(Bs), Fns, RtMode, Seen)
            end
    end.

%% Collect direct module-callee names from one AIR-L block's instructions and terminator into `seen`.
% local
% -spec xct_air_cg_forms(any(), xai_cfg_map(), boolean(), xct_amap()) -> xct_amap().
xct_air_cg_forms(Forms, Fns, RtMode, Seen) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Seen;
        false ->
            Fm = al_car(Forms),
            case ((is_list(Fm) andalso Fm =/= []) andalso (xav_air_id(al_car(Fm)) =:= "attrs")) of
                true -> xct_air_cg_forms(al_cdr(Forms), Fns, RtMode, Seen);
                false ->
                    {values, Ok, P, _Err} = xav_air_parse_inst(Fm),
                    Op = case al_truthy(Ok) of
                        true -> al_nth(1, P);
                        false -> ""
                    end,
                    Args = case al_truthy(Ok) of
                        true -> al_nth(2, P);
                        false -> nil
                    end,
                    CallP = case al_truthy(Ok) of
                        true ->
                            case (Op =:= "call") of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (Op =:= "tailcall") of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case (Op =:= "call.u") of
                                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                                _ ->
                                                    case (Op =:= "tailcall.u") of
                                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                        _ ->
                                                            case al_truthy(RtMode) of
                                                                true ->
                                                                    ((Op =:= "call.rt") orelse (Op =:= "tailcall.rt"));
                                                                false -> nil
                                                            end
                                                    end
                                            end
                                    end
                            end;
                        false -> nil
                    end,
                    Tgt = case (al_truthy(CallP) andalso (is_list(Args) andalso Args =/= [])) of
                        true -> xct_sym_name(al_car(Args));
                        false -> nil
                    end,
                    Seen2 = case (is_list(Tgt) andalso maps:is_key(Tgt, Fns)) of
                        true -> al_put(Seen, Tgt, true);
                        false -> Seen
                    end,
                    xct_air_cg_forms(al_cdr(Forms), Fns, RtMode, Seen2)
            end
    end.

%% Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns`.
% -spec xcb_precompute_rec_fns(xai_cfg_map(), boolean()) -> xct_amap().
xcb_precompute_rec_fns(Mfns, A64P) ->
    Adj = xav_list_fold(
        fun(Acc, Lbl) -> Ent = maps:get(Lbl, Mfns, nil),
            Insts = case ((is_list(Ent) andalso Ent =/= []) andalso (xav_list_len(Ent) >= 5)) of
                true -> al_nth(4, Ent);
                false -> nil
            end,
            al_put(Acc, Lbl, maps:keys(xcb_mir_cg_insts(Insts, Mfns, A64P, #{}))) end,
        #{},
        maps:keys(Mfns)
    ),
    xct_cg_rec_fns(Adj).

%% Collect direct module-function call and tail-transfer targets from MIR instruction list `insts` into `seen`.
% local
% -spec xcb_mir_cg_insts(any(), xai_cfg_map(), boolean(), xct_amap()) -> xct_amap().
xcb_mir_cg_insts(Insts, Mfns, A64P, Seen) ->
    case (not (is_list(Insts) andalso Insts =/= [])) of
        true -> Seen;
        false ->
            Ins = al_car(Insts),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> nil
            end,
            Al = case (is_list(Ins) andalso Ins =/= []) of
                true -> xav_list_len(Ins);
                false -> 0
            end,
            Tgt = case (not (is_list(Ins) andalso Ins =/= [])) of
                true -> nil;
                false -> case al_truthy(A64P) of
                    true -> case (((Op =:= bl) orelse (Op =:= b)) andalso (Al >= 2)) of
                        true -> al_nth(1, Ins);
                        false -> case (((Op =:= bcond) orelse (Op =:= cbz) orelse (Op =:= cbnz)) andalso (Al >= 3)) of
                            true -> al_nth(2, Ins);
                            false -> case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso (Al >= 4)) of
                                true -> al_nth(3, Ins);
                                false -> nil
                            end
                        end
                    end;
                    false -> case (is_number(Op) andalso ((Op =:= 9) orelse (Op =:= 7)) andalso (Al >= 2)) of
                        true -> al_nth(1, Ins);
                        false -> case (is_number(Op) andalso ((Op =:= 5) orelse (Op =:= 6)) andalso (Al >= 3)) of
                            true -> al_nth(2, Ins);
                            false -> nil
                        end
                    end
                end
            end,
            Seen2 = case (is_list(Tgt) andalso maps:is_key(Tgt, Mfns)) of
                true -> al_put(Seen, Tgt, true);
                false -> Seen
            end,
            xcb_mir_cg_insts(al_cdr(Insts), Mfns, A64P, Seen2)
    end.

%% Extract the explicit `(ev ... (air-fn NAME))` tag from MIR entry `fe`, or nil when absent.
% -spec xcb_mir_air_tag(any()) -> string() | nil.
xcb_mir_air_tag(Fe) ->
    Ev = case ((is_list(Fe) andalso Fe =/= []) andalso (xav_list_len(Fe) >= 7)) of
        true -> al_nth(6, Fe);
        false -> nil
    end,
    case ((is_list(Ev) andalso Ev =/= []) andalso (al_car(Ev) =:= ev)) of
        true -> xav_t2_find_air_fn_tag(Ev);
        false -> nil
    end.

%% True when every byte of `s` in `[i, n)` is an ASCII digit `'0'..'9'`.
% local
% -spec xcb_digits_p(string(), integer(), integer()) -> boolean().
xcb_digits_p(S, I, N) ->
    case (I >= N) of
        true -> true;
        false -> case al_truthy(begin
            C = al_at(S, I),
            ((C >= 48) andalso (C =< 57))
        end) of
            true -> xcb_digits_p(S, al_wrap((I + 1)), N);
            false -> nil
        end
    end.

%% True when `lbl` has the compiler-generated numbered MIR label form `xfn_<digits>`.
% -spec xcb_gen_mir_lbl_p(string()) -> boolean().
xcb_gen_mir_lbl_p(Lbl) ->
    case (al_len(Lbl) > 4) of
        true ->
            case al_truthy(xav_str_starts_with_p(Lbl, "xfn_")) of
                true ->
                    xcb_digits_p(Lbl, 4, al_len(Lbl));
                false -> nil
            end;
        false -> nil
    end.

%% True when untagged MIR label `lbl` may bind by exact name (`all-in-fns` or non-generated symbol name).
% -spec xcb_exact_lbl_ok_p(string(), boolean()) -> boolean().
xcb_exact_lbl_ok_p(Lbl, AllInFns) ->
    case AllInFns of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (not al_truthy(xcb_gen_mir_lbl_p(Lbl)))
    end.

%% Resolve AIR-L function matching MIR entry `fe`: `(values f err)`. Rejects unresolved or conflicting explicit
%% `(air-fn NAME)` tags when AIR-L is present instead of silently falling back to raw GPR argument kinds.
% -spec xcb_mir_air_fn(xai_cfg_map(), any(), any(), string(), boolean()) -> any().
xcb_mir_air_fn(Fns, ByAir, Fe, Lbl, AllInFns) ->
    Anm = xcb_mir_air_tag(Fe),
    case is_list(Anm) of
        true -> case (not maps:is_key(Anm, Fns)) of
            true -> {values, nil, (Lbl ++ ": MIR air-fn tag '" ++ Anm ++ "' names absent AIR-L function")};
            false -> case ((not (ByAir =:= nil orelse ByAir =:= [])) andalso (not (Anm =:= ByAir))) of
                true -> {values, nil, (Lbl ++ ": MIR air-fn tag '" ++ Anm ++ "' disagrees with AIR function '" ++ ByAir ++ "'")};
                false -> {values, maps:get(Anm, Fns, nil), nil}
            end
        end;
        false -> case (not (ByAir =:= nil orelse ByAir =:= [])) of
            true -> {values, maps:get(ByAir, Fns, nil), nil};
            false -> case (al_truthy(xcb_exact_lbl_ok_p(Lbl, AllInFns)) andalso maps:is_key(Lbl, Fns)) of
                true -> {values, maps:get(Lbl, Fns, nil), nil};
                false -> {values, nil, nil}
            end
        end
    end.

%% Priority of MIR label `l` matching AIR name `by-air`: 3 = explicit `air-fn` tag, 2 = exact name matching `mnames`, 1 = positional, 0 = none.
% -spec xcb_mir_bind_prio(xai_cfg_map(), xai_cfg_map(), string(), string(), boolean()) -> integer().
xcb_mir_bind_prio(Mfns, Mnames, L, ByAir, AllInFns) ->
    Tag = xcb_mir_air_tag(maps:get(L, Mfns, nil)),
    case is_list(Tag) of
        true -> case (Tag =:= ByAir) of
            true -> 3;
            false -> 0
        end;
        false -> case (al_truthy(xcb_exact_lbl_ok_p(L, AllInFns)) andalso
            (L =:= ByAir) andalso
            (maps:get(L, Mnames, nil) =:= ByAir)) of
            true -> 2;
            false -> case (maps:get(L, Mnames, nil) =:= ByAir) of
                true -> 1;
                false -> 0
            end
        end
    end.

%% Resolve the unique highest-priority MIR label matching AIR name `by-air`: `(values lbl err)`, rejecting ties.
% -spec xcb_resolve_mir_lbl(xai_cfg_map(), xai_cfg_map(), list(), string(), boolean()) -> any().
xcb_resolve_mir_lbl(Mfns, Mnames, Labels, ByAir, AllInFns) ->
    xcb_resolve_mir_lbl_loop(Mfns, Mnames, Labels, ByAir, AllInFns, 0, nil, nil).

%% Pick the unique MIR label for `want`/`by-air`, checking AIR-name priority/ties before eligible raw MIR label fallback.
% -spec xcb_pick_mir_lbl(xai_cfg_map(), xai_cfg_map(), list(), any(), string(), boolean(), boolean()) -> any().
xcb_pick_mir_lbl(Mfns, Mnames, Labels, ByAir, Want, ExactP, AllInFns) ->
    case (not (ByAir =:= nil orelse ByAir =:= [])) of
        true -> {values, Rl, Re} = xcb_resolve_mir_lbl(Mfns, Mnames, Labels, ByAir, AllInFns),
        case (not (Re =:= nil orelse Re =:= [])) of
            true -> {values, nil, Re};
            false -> case (not (Rl =:= nil orelse Rl =:= [])) of
                true -> {values, Rl, nil};
                false -> case ((not al_truthy(ExactP)) andalso
                    maps:is_key(Want, Mfns) andalso
                    (is_list(xcb_mir_air_tag(maps:get(Want, Mfns, nil))) orelse
                        (al_truthy(xcb_exact_lbl_ok_p(Want, AllInFns)) andalso (maps:get(Want, Mnames, nil) =:= ByAir)))) of
                    true -> {values, Want, nil};
                    false -> {values, nil, nil}
                end
            end
        end;
        false -> case ((not al_truthy(ExactP)) andalso maps:is_key(Want, Mfns)) of
            true -> {values, Want, nil};
            false -> {values, nil, nil}
        end
    end.

%% Tail loop scanning `labels` for the unique highest-priority MIR binding to `by-air`.
% local
% -spec xcb_resolve_mir_lbl_loop(xai_cfg_map(), xai_cfg_map(), list(), string(), boolean(), integer(), any(), boolean()) -> any().
xcb_resolve_mir_lbl_loop(Mfns, Mnames, Labels, ByAir, AllInFns, Bp, Bl, Tied) ->
    case (Labels =:= nil orelse Labels =:= []) of
        true ->
            case al_truthy(Tied) of
                true -> {values, nil, ("ambiguous MIR binding for AIR function " ++ ByAir)};
                false -> {values, Bl, nil}
            end;
        false ->
            L = al_car(Labels),
            P = xcb_mir_bind_prio(Mfns, Mnames, L, ByAir, AllInFns),
            case (P > Bp) of
                true -> xcb_resolve_mir_lbl_loop(Mfns, Mnames, al_cdr(Labels), ByAir, AllInFns, P, L, nil);
                false -> case ((P > 0) andalso (P =:= Bp)) of
                    true -> xcb_resolve_mir_lbl_loop(Mfns, Mnames, al_cdr(Labels), ByAir, AllInFns, Bp, Bl, true);
                    false -> xcb_resolve_mir_lbl_loop(Mfns, Mnames, al_cdr(Labels), ByAir, AllInFns, Bp, Bl, Tied)
                end
            end
    end.

%% True when `mir` and `lnames` have equal length and no explicit `(air-fn NAME)` tag contradicts its positional `lnames` entry.
% -spec xcb_mir_pos_order_ok_p(list(), list()) -> boolean().
xcb_mir_pos_order_ok_p(Mir, Lnames) ->
    case ((Mir =:= nil orelse Mir =:= []) andalso (Lnames =:= nil orelse Lnames =:= [])) of
        true -> true;
        false -> case ((Mir =:= nil orelse Mir =:= []) orelse (Lnames =:= nil orelse Lnames =:= [])) of
            true -> nil;
            false -> Tag = xcb_mir_air_tag(al_car(Mir)),
            case (is_list(Tag) andalso (not (Tag =:= al_car(Lnames)))) of
                true -> nil;
                false -> xcb_mir_pos_order_ok_p(al_cdr(Mir), al_cdr(Lnames))
            end
        end
    end.

%% True when every untagged MIR entry label in `mir` matches a function name in `fns` (pure name-matched dump).
% -spec xcb_mir_all_untagged_in_fns_p(list(), xai_cfg_map()) -> boolean().
xcb_mir_all_untagged_in_fns_p(Mir, Fns) ->
    case (Mir =:= nil orelse Mir =:= []) of
        true -> true;
        false -> case al_truthy(begin
            E = al_car(Mir),
            Lbl = case (is_list(E) andalso E =/= []) of
                true -> al_nth(0, E);
                false -> nil
            end,
            ((not is_list(Lbl)) orelse is_list(xcb_mir_air_tag(E)) orelse maps:is_key(Lbl, Fns))
        end) of
            true -> xcb_mir_all_untagged_in_fns_p(al_cdr(Mir), Fns);
            false -> nil
        end
    end.

%% Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
%% (`all-in-fns` or non-`xfn_<digits>` label when positional order is absent or all untagged labels match), else positional `lnames`.
% -spec xcb_mir_put_name(xai_cfg_map(), string(), any(), xai_cfg_map(), list(), boolean()) -> xai_cfg_map().
xcb_mir_put_name(Nm, Lbl, Fe, Fns, Lnames, AllInFns) ->
    Tag = xcb_mir_air_tag(Fe),
    case is_list(Tag) of
        true -> al_put(Nm, Lbl, Tag);
        false -> case (maps:is_key(Lbl, Fns) andalso
            (al_truthy(AllInFns) orelse
                ((Lnames =:= nil orelse Lnames =:= []) andalso (not al_truthy(xcb_gen_mir_lbl_p(Lbl)))))) of
            true -> al_put(Nm, Lbl, Lbl);
            false -> case (is_list(Lnames) andalso Lnames =/= []) of
                true -> al_put(Nm, Lbl, al_car(Lnames));
                false -> Nm
            end
        end
    end.

%% True when function `fn` lies on a static or observed recursive call cycle (direct or mutual).
% -spec xct_fn_rec_p(xai_cfg_map(), string()) -> boolean().
xct_fn_rec_p(C, Fn) ->
    maps:is_key(Fn, al_map_get_or(C, "rec-fns", #{})).

%% True when `l.alloca` region `id` belongs to a recursive function (definite-init and `fld` must fail closed).
% -spec xct_alloca_rec_p(xai_cfg_map(), string()) -> boolean().
xct_alloca_rec_p(C, Id) ->
    Ow = maps:get(Id, al_map_get_or(C, "alown", #{}), nil),
    case is_list(Ow) of true -> xct_fn_rec_p(C, Ow); false -> nil end.

%% If `fn` is already in `c["act-stack"]`, mark `fn` and every function in the active cycle sticky in `c["rec-fns"]`.
% -spec xct_rec_mark(xai_cfg_map(), string()) -> xai_cfg_map().
xct_rec_mark(C, Fn) ->
    Stk = maps:get("act-stack", C, nil),
    case (not al_truthy(xav_list_any_p(fun(S) -> (S =:= Fn) end, Stk))) of
        true -> C;
        false -> xct_rec_mark_loop(C, Stk, Fn)
    end.

%% Mark active stack frames down to cycle target `stop` in `c["rec-fns"]`, bumping `sver` on any new entry.
% local
% -spec xct_rec_mark_loop(xai_cfg_map(), list(), string()) -> xai_cfg_map().
xct_rec_mark_loop(C, Stk, Stop) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> C;
        false ->
            S = al_car(Stk),
            Rf = al_map_get_or(C, "rec-fns", #{}),
            C1 = case maps:is_key(S, Rf) of
                true -> C;
                false -> al_put(al_put(C, "rec-fns", al_put(Rf, S, true)), "sver", al_wrap((al_map_get_or(C, "sver", 0) + 1)))
            end,
            case (S =:= Stop) of
                true -> C1;
                false -> xct_rec_mark_loop(C1, al_cdr(Stk), Stop)
            end
    end.

%% Level A transfer for `l.alloca (i N)`: creates a fresh field-tracked stack region with exact requested byte size
%% `alsz[site] = N` whose unwritten bytes read as secret (`ms = t, cs = t`, empty `fld` map, zero definite-init facts).
%% Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
% -spec xct_eval_alloca(xai_cfg_map(), string(), list()) -> xai_cfg_map().
xct_eval_alloca(C, Dst, Args) ->
    N = case (is_list(Args) andalso Args =/= []) of
        true -> xct_imm(al_car(Args));
        false -> nil
    end,
    Fn = maps:get("fn", C, nil),
    Site = (Fn ++ "@al@" ++ Dst),
    case ((N =:= nil orelse N =:= []) orelse (N < 1) orelse (N > 65536)) of
        true -> xct_viol(C, (xct_where(C) ++ ": invalid l.alloca size (fail closed)"));
        false ->
            C0 = xct_rg_put(C, Site, true, true, nil, "obj"),
            C1 = case al_truthy(xct_fn_rec_p(C0, Fn)) of
                true -> xct_fld_kill(C0, Site);
                false -> xct_fld_init(C0, Site, #{})
            end,
            C2 = al_put(al_put(C1, "alsz", al_put(al_map_get_or(C1, "alsz", #{}), Site, N)), "alown", al_put(al_map_get_or(C1, "alown", #{}), Site, Fn)),
            Pfx = ("di:" ++ Site ++ ":"),
            F1 = xav_list_fold(
                fun(Acc, K) -> case al_truthy(xav_str_starts_with_p(K, Pfx)) of
                        true -> maps:remove(K, Acc);
                        false -> Acc
                    end end,
                maps:get("facts", C2, nil),
                maps:keys(maps:get("facts", C2, nil))
            ),
            xct_def(
                al_put(C2, "facts", F1),
                Dst,
                xct_with_po(xct_mk(nil, 0, 0, nil, nil, al_put(#{}, Site, true), nil), 0)
            )
    end.

%% True when `kind` is one of the trusted `--ct-leaf`-audited HW leaf summary kinds that may never be shadowed by a stub.
% -spec xct_rt_hw_leaf_kind_p(any()) -> boolean().
xct_rt_hw_leaf_kind_p(Kind) ->
    (is_list(Kind) andalso
        ((Kind =:= "hw-probe") orelse
            (Kind =:= "zc-gcm-hw") orelse
            (Kind =:= "zc-cc-hw") orelse
            (Kind =:= "zc-shani"))).

%% Level A `l.alloca` span check for scalar/vector access `[base + disp (+ idx*sc)]` of width `w`: `(values oerr widen-p)`.
% -spec xct_alloca_access_check(xai_cfg_map(), xai_str_list(), any(), boolean(), any(), any(), any(), any(), integer()) -> any().
xct_alloca_access_check(C, Ids, Base, Indexed, Idx, Sc, Disp, RawOrel, W) ->
    Alsz = maps:get("alsz", C, nil),
    case ((Alsz =:= nil orelse Alsz =:= []) orelse
        (not al_truthy(xav_list_any_p(fun(Id) -> maps:is_key(Id, Alsz) end, Ids)))) of
        true -> {values, nil, nil};
        false -> case ((not al_truthy(fixnump(W))) orelse (W =< 0) orelse (W > 65536)) of
            true -> {values, "invalid access width on l.alloca region (fail closed)", true};
            false -> Po = xct_po(Base),
            D = case is_number(Disp) of
                true -> Disp;
                false -> nil
            end,
            ExactOff = case ((not al_truthy(Indexed)) andalso is_number(RawOrel)) of
                true -> RawOrel;
                false -> case (al_truthy(Indexed) andalso
                    is_number(Po) andalso
                    is_number(D) andalso
                    is_number(Sc) andalso
                    (Sc >= 0) andalso
                    (Sc =< 1024) andalso
                    (not (Idx =:= nil orelse Idx =:= [])) andalso
                    al_truthy(xct_known_p(Idx))) of
                    true -> K = xct_ko(Idx),
                    P1 = xcb_fx_add(Po, D),
                    case ((P1 =:= nil orelse P1 =:= []) orelse (K < -67108864) orelse (K > 67108864)) of
                        true -> nil;
                        false -> xcb_fx_add(P1, al_wrap((K * Sc)))
                    end;
                    false -> nil
                end
            end,
            BndHi = case (not (ExactOff =:= nil orelse ExactOff =:= [])) of
                true -> nil;
                false -> case ((not al_truthy(Indexed)) andalso
                    (is_list(RawOrel) andalso RawOrel =/= []) andalso
                    is_number(al_cdr(RawOrel)) andalso
                    (al_car(RawOrel) >= 0)) of
                    true -> xcb_fx_add(al_cdr(RawOrel), W);
                    false -> case (al_truthy(Indexed) andalso
                        is_number(xct_po_lb(Po)) andalso
                        is_number(xct_po_ub(Po)) andalso
                        is_number(D) andalso
                        is_number(Sc) andalso
                        (Sc >= 0) andalso
                        (Sc =< 1024) andalso
                        (not (Idx =:= nil orelse Idx =:= [])) andalso
                        al_truthy(xct_nn(Idx)) andalso
                        is_number(xct_max_of(Idx)) andalso
                        (xct_max_of(Idx) =< 67108864)) of
                        true -> Lo1 = xcb_fx_add(xct_po_lb(Po), D),
                        Hi1 = xcb_fx_add(xct_po_ub(Po), D),
                        Sw = xcb_fx_add(al_wrap((xct_max_of(Idx) * Sc)), W),
                        case ((not (Lo1 =:= nil orelse Lo1 =:= [])) andalso
                            (Lo1 >= 0) andalso
                            (not (Hi1 =:= nil orelse Hi1 =:= [])) andalso
                            (not (Sw =:= nil orelse Sw =:= []))) of
                            true -> xcb_fx_add(Hi1, Sw);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end,
            xcb_alloca_chk_ids(Alsz, Ids, ExactOff, BndHi, W, nil, nil)
        end
    end.

%% Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
xct_di_inter(A, B) ->
    case (A =:= nil orelse A =:= []) of
        true -> B;
        false -> case (B =:= nil orelse B =:= []) of
            true -> A;
            false -> xav_list_fold(
                fun(Acc, K) -> case maps:is_key(K, B) of
                        true -> al_put(Acc, K, true);
                        false -> Acc
                    end end,
                #{},
                maps:keys(A)
            )
        end
    end.

%% Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
% -spec xct_di_union(any(), any()) -> xct_amap().
xct_di_union(Dst, Src) ->
    D = case is_map(Dst) of
        true -> Dst;
        false -> #{}
    end,
    case (not is_map(Src)) of
        true -> D;
        false -> xav_list_fold(fun(Acc, K) -> al_put(Acc, K, true) end, D, maps:keys(Src))
    end.

%% Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
% -spec xct_di_only(any()) -> xct_amap().
xct_di_only(Fm) ->
    case (not is_map(Fm)) of
        true -> #{};
        false ->
            xav_list_fold(
                fun(Acc, K) -> case al_truthy(xav_str_starts_with_p(K, "di:")) of
                        true -> al_put(Acc, K, true);
                        false -> Acc
                    end end,
                #{},
                maps:keys(Fm)
            )
    end.

%% Tighten exclusive unsigned upper bound (slot 12) on `v` from any `"u:<U>:<name>"` fact in `ks` (intersecting, never widening).
% -spec xct_refine_u_facts(xai_str_list(), string(), string(), any()) -> any().
xct_refine_u_facts(Ks, N, Vn, V) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> V;
        false ->
            K = al_car(Ks),
            case al_truthy(xav_str_starts_with_p(K, "u:")) of
                true ->
                    C2 = string_find(K, ":", 2),
                    case ((C2 > 2) andalso
                        ((al_sub(K, al_wrap((C2 + 1)), al_len(K)) =:= N) orelse
                            (al_sub(K, al_wrap((C2 + 1)), al_len(K)) =:= Vn))) of
                        true ->
                            U = xcb_digits(al_sub(K, 2, C2), 0, 0),
                            Old = xct_uub(V),
                            Nv0 = case (is_number(U) andalso (U > 0) andalso ((not is_number(Old)) orelse (U < Old))) of
                                true -> al_put(V, 12, U);
                                false -> V
                            end,
                            Nv = case (is_number(xct_uub(Nv0)) andalso (xct_uub(Nv0) =< 65536)) of
                                true -> al_put(al_put(xct_with_nn(Nv0), 3, true), 4, true);
                                false -> Nv0
                            end,
                            xct_refine_u_facts(al_cdr(Ks), N, Vn, Nv);
                        false -> xct_refine_u_facts(al_cdr(Ks), N, Vn, V)
                    end;
                false -> xct_refine_u_facts(al_cdr(Ks), N, Vn, V)
            end
    end.

%% Apply a memoized callee summary `(list r rdi rdz)` back into caller `c` (updating `facts` and `cdefs["diz:<dst>"]`).
% -spec xct_apply_call_sum(xai_cfg_map(), any(), string()) -> any().
xct_apply_call_sum(C, Sum, Dst) ->
    case (Sum =:= nil orelse Sum =:= []) of
        true -> {values, C, nil};
        false ->
            R = al_nth(0, Sum),
            Rdi = al_nth(1, Sum),
            Rdz = al_nth(2, Sum),
            C1 = case is_map(Rdi) of
                true -> al_put(C, "facts", xct_di_union(maps:get("facts", C, nil), Rdi));
                false -> C
            end,
            C2 = case ((al_len(Dst) > 0) andalso is_map(Rdz) andalso (al_len(Rdz) > 0)) of
                true -> al_put(C1, "cdefs", al_put(maps:get("cdefs", C1, nil), ("diz:" ++ Dst), Rdz));
                false -> C1
            end,
            {values, C2, R}
    end.

%% Exact value of an aligned word load at objrel through regions ids, requiring definite initialization on non-recursive
%% `alloca` sites via `di-m` (Level B `"di"` map) or `c["facts"]` (Level A `"di:<site>:<off>"`).
% -spec xct_fld_load_di(xai_cfg_map(), xai_str_list(), any(), integer(), any()) -> any().
xct_fld_load_di(C, Ids, Objrel, W, DiM) ->
    Alsz = maps:get("alsz", C, nil),
    case (al_truthy(xct_fld_word_p(Objrel, W)) andalso
        al_truthy(xav_list_all_p(
            fun(Id) -> case al_truthy(xct_fld_live_p(C, Id)) of
                    true ->
                        case maps:is_key(Objrel, maps:get(Id, maps:get("fld", C, nil), nil)) of
                            true ->
                                case (Alsz =:= nil orelse Alsz =:= []) of
                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                    _ ->
                                        case (not maps:is_key(Id, Alsz)) of
                                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                            _ ->
                                                case (not al_truthy(xct_alloca_rec_p(C, Id))) of
                                                    true ->
                                                        case is_map(DiM) of
                                                            true -> maps:is_key((Id ++ ":" ++ al_str(Objrel)), DiM);
                                                            false ->
                                                                Fs = maps:get("facts", C, nil),
                                                                (is_map(Fs) andalso maps:is_key(("di:" ++ Id ++ ":" ++ al_str(Objrel)), Fs))
                                                        end;
                                                    false -> nil
                                                end
                                        end
                                end;
                            false -> nil
                        end;
                    false -> nil
                end end,
            Ids
        ))) of
        true ->
            xav_list_fold(
                fun(Acc, Id_1) -> xct_join(Acc, maps:get(Objrel, maps:get(Id_1, maps:get("fld", C, nil), nil), nil)) end,
                nil,
                Ids
            );
        false -> nil
    end.

%% Join of two object positions: exact match stays unchanged; two distinct exact integers widen immediately (stopping
%% `p += k` streaming pointer loops in 1 step); merging with a finite interval `(lo . hi)` up to 4096 preserves bounded
%% `l.alloca` loop offsets in Level A SSA joins without climbing on streaming pointers.
xct_po_join(A, B) ->
    case ((A =:= nil orelse A =:= []) orelse (B =:= nil orelse B =:= [])) of
        true -> nil;
        false -> case (A =:= B) of
            true -> A;
            false -> Lo = case (xct_po_lb(A) < xct_po_lb(B)) of
                true -> xct_po_lb(A);
                false -> xct_po_lb(B)
            end,
            Ua = xct_po_ub(A),
            Ub = xct_po_ub(B),
            case (is_number(A) andalso is_number(B)) of
                true -> [Lo];
                false -> case (is_number(Ua) andalso is_number(Ub) andalso (Lo >= 0)) of
                    true -> Hi = case (Ua > Ub) of
                        true -> Ua;
                        false -> Ub
                    end,
                    case (Hi =< 4096) of
                        true -> al_cons(Lo, Hi);
                        false -> [Lo]
                    end;
                    false -> [Lo]
                end
            end
        end
    end.

%% Add two fixnums, returning nil if either operand or the sum leaves [-2^58, 2^58] so object positions stay below 2^63.
% -spec xct_po_sum(integer(), integer()) -> any().
xct_po_sum(A, B) ->
    Lim = 288230376151711744,
    case ((A < al_wrap((0 - Lim))) orelse (A > Lim) orelse (B < al_wrap((0 - Lim))) orelse (B > Lim)) of
        true -> nil;
        false -> S = al_wrap((A + B)),
        case ((S < al_wrap((0 - Lim))) orelse (S > Lim)) of
            true -> nil;
            false -> S
        end
    end.

%% Shift an object position by a constant (preserving exact integers and `(lo . hi)` intervals).
% -spec xct_po_add(any(), integer()) -> any().
xct_po_add(P, K) ->
    case (P =:= nil orelse P =:= []) of
        true -> nil;
        false ->
            S = xct_po_sum(xct_po_lb(P), K),
            U = xct_po_ub(P),
            case (S =:= nil orelse S =:= []) of
                true -> nil;
                false -> case (not (is_list(P) andalso P =/= [])) of
                    true -> S;
                    false -> case is_number(U) of
                        true -> Su = xct_po_sum(U, K),
                        case (Su =:= nil orelse Su =:= []) of
                            true -> [S];
                            false -> al_cons(S, Su)
                        end;
                        false -> [S]
                    end
                end
            end
    end.

%% Position of a + b (or a - b): pointer plus a known constant shifts it; a pointer with a known upper bound plus a
%% bounded non-negative scalar keeps an exact `(lo . hi)` interval; an exact pointer plus an unbounded nn scalar
%% keeps a lower bound `(lo)` (chaining a second unbounded nn offset fails closed against 2^64 wrap).
% -spec xct_po_addsub(any(), any(), boolean()) -> any().
xct_po_addsub(A, B, SubP) ->
    Pa = xct_po(A),
    Pb = xct_po(B),
    case ((not (Pa =:= nil orelse Pa =:= [])) andalso
        (Pb =:= nil orelse Pb =:= []) andalso
        al_truthy(xct_known_p(B))) of
        true -> xct_po_add(
            Pa,
            case al_truthy(SubP) of
                true -> al_wrap((0 - xct_ko(B)));
                false -> xct_ko(B)
            end
        );
        false -> case ((not (Pa =:= nil orelse Pa =:= [])) andalso
            (Pb =:= nil orelse Pb =:= []) andalso
            (not al_truthy(SubP)) andalso
            al_truthy(xct_nn(B)) andalso
            al_null(xct_rs(B))) of
            true -> Ua = xct_po_ub(Pa),
            Mb = xct_max_of(B),
            Lbb = xct_lb_of(B),
            case (is_number(Ua) andalso is_number(Mb) andalso (Mb =< 67108864)) of
                true -> Lo0 = case (is_number(Lbb) andalso (Lbb >= 0)) of
                    true -> xct_po_sum(xct_po_lb(Pa), Lbb);
                    false -> xct_po_lb(Pa)
                end,
                Lo = case (Lo0 =:= nil orelse Lo0 =:= []) of
                    true -> xct_po_lb(Pa);
                    false -> Lo0
                end,
                Hi = xct_po_sum(Ua, Mb),
                case (Hi =:= nil orelse Hi =:= []) of
                    true -> [Lo];
                    false -> al_cons(Lo, Hi)
                end;
                false -> case is_number(Pa) of
                    true -> [Pa];
                    false -> nil
                end
            end;
            false -> case ((not al_truthy(SubP)) andalso
                (not (Pb =:= nil orelse Pb =:= [])) andalso
                (Pa =:= nil orelse Pa =:= []) andalso
                al_truthy(xct_known_p(A))) of
                true -> xct_po_add(Pb, xct_ko(A));
                false -> case ((not al_truthy(SubP)) andalso
                    (not (Pb =:= nil orelse Pb =:= [])) andalso
                    (Pa =:= nil orelse Pa =:= []) andalso
                    al_truthy(xct_nn(A)) andalso
                    al_null(xct_rs(A))) of
                    true -> Ub = xct_po_ub(Pb),
                    Ma = xct_max_of(A),
                    Lba = xct_lb_of(A),
                    case (is_number(Ub) andalso is_number(Ma) andalso (Ma =< 67108864)) of
                        true -> Lo0_1 = case (is_number(Lba) andalso (Lba >= 0)) of
                            true -> xct_po_sum(xct_po_lb(Pb), Lba);
                            false -> xct_po_lb(Pb)
                        end,
                        Lo_1 = case (Lo0_1 =:= nil orelse Lo0_1 =:= []) of
                            true -> xct_po_lb(Pb);
                            false -> Lo0_1
                        end,
                        Hi_1 = xct_po_sum(Ub, Ma),
                        case (Hi_1 =:= nil orelse Hi_1 =:= []) of
                            true -> [Lo_1];
                            false -> al_cons(Lo_1, Hi_1)
                        end;
                        false -> case is_number(Pb) of
                            true -> [Pb];
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
        end
    end.

%% Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
% -spec xct_di_ser(any()) -> string().
xct_di_ser(M) ->
    case (M =:= nil orelse M =:= []) of
        true -> "_";
        false -> case (M =:= bot) of
            true -> "!";
            false -> xav_list_fold(fun(Acc, K) -> (Acc ++ ";" ++ K) end, "", maps:keys(M))
        end
    end.

%% Level B helper: read the definite-init map stored under `"di"` in `st`'s register map.
% -spec xcb_di(any()) -> xct_amap().
xcb_di(St) ->
    M = maps:get("di", al_at(St, 0), nil),
    case is_map(M) of
        true -> M;
        false -> #{}
    end.

%% Level B helper: read the conditional `r0 == 0` definite-init map (`nil` when `'bot` = no `r0 == 0` path reaches `st`).
xcb_diz(St) ->
    M = maps:get("diz", al_at(St, 0), nil),
    case (M =:= bot) of
        true -> nil;
        false -> case is_map(M) of
            true -> M;
            false -> xcb_di(St)
        end
    end.

%% Level B helper: return `st` with `"di"` updated to `dm` (also updating `"diz"` unless `'bot`).
% -spec xcb_set_di(any(), xct_amap()) -> any().
xcb_set_di(St, Dm) ->
    Rm = al_put(al_at(St, 0), "di", Dm),
    Oz = maps:get("diz", Rm, nil),
    Rm2 = case (Oz =:= bot) of
        true -> Rm;
        false -> case is_map(Oz) of
            true -> al_put(Rm, "diz", xct_di_union(Oz, Dm));
            false -> Rm
        end
    end,
    al_vec([Rm2, al_at(St, 1), al_at(St, 2), al_at(St, 3)]).

%% Level B helper: join two `"diz"` entries across a CFG merge (`'bot` is bottom; absent defaults to sibling `"di"`).
xcb_join_diz(A, B) ->
    Xa = case maps:is_key("diz", A) of
        true -> maps:get("diz", A, nil);
        false ->
            D = maps:get("di", A, nil),
            case is_map(D) of
                true -> D;
                false -> #{}
            end
    end,
    Xb = case maps:is_key("diz", B) of
        true -> maps:get("diz", B, nil);
        false ->
            D_1 = maps:get("di", B, nil),
            case is_map(D_1) of
                true -> D_1;
                false -> #{}
            end
    end,
    case ((Xa =:= bot) andalso (Xb =:= bot)) of
        true -> bot;
        false -> case (Xa =:= bot) of
            true -> Xb;
            false -> case (Xb =:= bot) of
                true -> Xa;
                false -> case (is_map(Xa) andalso is_map(Xb)) of
                    true -> xct_di_inter(Xa, Xb);
                    false -> #{}
                end
            end
        end
    end.

%% Level B helper: mark exact aligned word `(id, off)` definitely initialized in `st` when `id` is a non-recursive `l.alloca` region.
% -spec xcb_mark_di(xai_cfg_map(), any(), xai_str_list(), any(), integer()) -> any().
xcb_mark_di(C, St, Ids, Objrel, W) ->
    Alsz = maps:get("alsz", C, nil),
    case ((not (Alsz =:= nil orelse Alsz =:= [])) andalso
        (xav_list_len(Ids) =:= 1) andalso
        al_truthy(xct_fld_word_p(Objrel, W)) andalso
        maps:is_key(al_car(Ids), Alsz) andalso
        (not al_truthy(xct_alloca_rec_p(C, al_car(Ids))))) of
        true -> xcb_set_di(St, al_put(xcb_di(St), (al_car(Ids) ++ ":" ++ al_str(Objrel)), true));
        false -> St
    end.

%% Remove all definite-init keys starting with prefix `pfx` from map `m` (preserving `'bot` / non-maps).
% -spec xcb_di_drop_pfx(any(), string()) -> any().
xcb_di_drop_pfx(M, Pfx) ->
    case (not is_map(M)) of
        true -> M;
        false ->
            xav_list_fold(
                fun(Acc, K) -> case al_truthy(xav_str_starts_with_p(K, Pfx)) of
                        true -> maps:remove(K, Acc);
                        false -> Acc
                    end end,
                M,
                maps:keys(M)
            )
    end.

%% Drop all `di` and `diz` entries matching prefix `pfx` from register map `regs`.
% -spec xcb_regs_drop_di_pfx(xct_amap(), string()) -> xct_amap().
xcb_regs_drop_di_pfx(Regs, Pfx) ->
    R1 = case maps:is_key("di", Regs) of
        true -> al_put(Regs, "di", xcb_di_drop_pfx(maps:get("di", Regs, nil), Pfx));
        false -> Regs
    end,
    R2 = case maps:is_key("diz", R1) of
        true -> al_put(R1, "diz", xcb_di_drop_pfx(maps:get("diz", R1, nil), Pfx));
        false -> R1
    end,
    R2.

%% True when register `x30` currently holds the uncorrupted incoming return address on AArch64.
% -spec xcb_a64_lr_reg_p(any()) -> boolean().
xcb_a64_lr_reg_p(St) ->
    V = maps:get("lr-reg", al_at(St, 0), nil),
    case (not (V =:= nil orelse V =:= [])) of
        true ->
            case al_truthy(xct_known_p(V)) of true -> (xct_ko(V) =:= 1); false -> nil end;
        false -> nil
    end.

%% Record explicit saved-link-register (`x30`) provenance for AArch64 stack slot `entry_sp - 8`.
xcb_a64_mark_lr_slot(St) ->
    al_vec([al_put(al_at(St, 0), "lr-slot", xct_const(1)), al_at(St, 1), al_at(St, 2), al_at(St, 3)]).

%% True when AArch64 stack slot `entry_sp - 8` is active, public, and holds explicit saved-`x30` provenance.
% -spec xcb_a64_lr_saved_p(xai_cfg_map(), any(), any()) -> boolean().
xcb_a64_lr_saved_p(C, St, Sp) ->
    Lv = maps:get("lr-slot", al_at(St, 0), nil),
    case (maps:get("arch", C, nil) =:= "a64") of
        true ->
            case is_number(Sp) of
                true ->
                    case (Sp =< -16) of
                        true ->
                            case maps:is_key(-8, al_at(St, 2)) of
                                true ->
                                    case (not al_truthy(xct_s(maps:get(-8, al_at(St, 2), nil)))) of
                                        true ->
                                            case (not (Lv =:= nil orelse Lv =:= [])) of
                                                true ->
                                                    case al_truthy(xct_known_p(Lv)) of true -> (xct_ko(Lv) =:= 1); false -> nil end;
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
    end.

%% Preserve AArch64 saved-`x30` slot `entry_sp - 8` ONLY when `disjoint-p` proves the call's write spans
%% cannot overlap the saved-LR slot AND explicit `lr-slot` provenance holds.
% -spec xcb_restore_a64_lr(xai_cfg_map(), any(), any(), any(), boolean()) -> any().
xcb_restore_a64_lr(C, St, St2, Sp, DisjointP) ->
    case (al_truthy(DisjointP) andalso al_truthy(xcb_a64_lr_saved_p(C, St, Sp))) of
        true -> xcb_a64_mark_lr_slot(xcb_set_slot(St2, Sp, -8, xct_pub()));
        false -> St2
    end.

%% True when `v` is a public, non-stack pointer attributed exclusively to external borrowed `"rawbuf"` region(s)
%% at exact zero offset (`po == 0`, never a shifted/interval pointer that could escape its borrowed buffer).
% -spec xct_zc_rawbuf_ptr_p(xai_cfg_map(), any()) -> boolean().
xct_zc_rawbuf_ptr_p(C, V) ->
    Rs = xct_rs(V),
    Alsz = maps:get("alsz", C, nil),
    case (not (V =:= nil orelse V =:= [])) of
        true ->
            case (not al_truthy(xct_s(V))) of
                true ->
                    case al_null(xct_so(V)) of
                        true ->
                            case (not (Rs =:= nil orelse Rs =:= [])) of
                                true ->
                                    case (xct_po(V) =:= 0) of
                                        true ->
                                            xav_list_all_p(
                                                fun(Id) -> ((not (Id =:= "unk")) andalso
                                                        (not (Id =:= "tcb")) andalso
                                                        ((Alsz =:= nil orelse Alsz =:= []) orelse (not maps:is_key(Id, Alsz))) andalso
                                                        (al_at(xct_rg_get(C, Id), 3) =:= "rawbuf")) end,
                                                maps:keys(Rs)
                                            );
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `(pv, cv)` is an exact, unmodified boxed entry borrowed-buffer `(ptr, cap)` span pair (`"p:arg<i>"`
%% paired with fixnum `"c:arg<i>"` on single `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_u64(pv)`
%% and `rt_ffi_val_to_i64(cv)` decode the exact caller-borrowed span validated by `rt_zc_span_bad` before any write.
% local
% -spec xcb_zc_ffi_span_ok_p(xai_cfg_map(), any(), any()) -> boolean().
xcb_zc_ffi_span_ok_p(C, Pv, Cv) ->
    Pz = case (Pv =:= nil orelse Pv =:= []) of
        true -> nil;
        false -> xct_zct(Pv)
    end,
    Cz = case (Cv =:= nil orelse Cv =:= []) of
        true -> nil;
        false -> xct_zct(Cv)
    end,
    Rs = case (Pv =:= nil orelse Pv =:= []) of
        true -> nil;
        false -> xct_rs(Pv)
    end,
    case al_truthy(xct_zc_rawbuf_ptr_p(C, Pv)) of
        true ->
            case (not (Cv =:= nil orelse Cv =:= [])) of
                true ->
                    case (not al_truthy(xct_s(Cv))) of
                        true ->
                            case al_null(xct_so(Cv)) of
                                true ->
                                    case al_null(xct_rs(Cv)) of
                                        true ->
                                            case al_truthy(xct_fixnum_p(Cv)) of
                                                true ->
                                                    case is_list(Pz) of
                                                        true ->
                                                            case is_list(Cz) of
                                                                true ->
                                                                    case al_truthy(xav_str_starts_with_p(Pz, "p:")) of
                                                                        true ->
                                                                            case al_truthy(xav_str_starts_with_p(Cz, "c:")) of
                                                                                true ->
                                                                                    begin
                                                                                        Id = al_sub(Pz, 2, al_len(Pz)),
                                                                                        ((al_sub(Cz, 2, al_len(Cz)) =:= Id) andalso
                                                                                            (xav_list_len(maps:keys(Rs)) =:= 1) andalso
                                                                                            maps:is_key(Id, Rs))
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
%% entry borrowed-buffer parameter pair (proven disjoint from saved-LR slot `entry_sp - 8` and every Alien frame).
% -spec xcb_zc_ffi_disjoint_p(xai_cfg_map(), string(), list()) -> boolean().
xcb_zc_ffi_disjoint_p(C, Name, Args) ->
    case (Name =:= "rt_ffi_zc_sha256") of
        true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 2), xct_arg(Args, 3));
        false -> case (Name =:= "rt_ffi_zc_hmac_sha256") of
            true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 4), xct_arg(Args, 5));
            false -> case al_truthy(xav_str_ends_with_p(Name, "_seal")) of
                true -> case al_truthy(xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 8), xct_arg(Args, 9))) of
                    true ->
                        xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 10), xct_arg(Args, 11));
                    false -> nil
                end;
                false -> case al_truthy(xav_str_ends_with_p(Name, "_open")) of
                    true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 10), xct_arg(Args, 11));
                    false -> nil
                end
            end
        end
    end.

%% True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`.
% -spec xcb_mnames_has_val_p(xct_amap(), string()) -> boolean().
xcb_mnames_has_val_p(M, Want) ->
    case is_map(M) of
        true ->
            xav_list_any_p(fun(K) -> (maps:get(K, M, nil) =:= Want) end, maps:keys(M));
        false -> nil
    end.

%% Level B helper: apply conditional zero-return definite-init map `diz:<vn>` onto `st` when `vn == 0` holds.
xcb_apply_diz(St, Vn) ->
    case (Vn =:= nil orelse Vn =:= []) of
        true -> St;
        false ->
            Diz = maps:get(("diz:" ++ al_str(Vn)), al_at(St, 3), nil),
            case (is_map(Diz) andalso (al_len(Diz) > 0)) of
                true -> xcb_set_di(St, xct_di_union(xcb_di(St), Diz));
                false -> St
            end
    end.

%% Byte width of a supported AIR-L vector type `(type (v T N))` or `(type (vec T N))` (8, 16, 32, or 64 bytes),
%% or 0 (fail closed) on invalid element type, non-fixnum/out-of-range lane count, or unsupported vector width.
% local
% -spec xct_vtype_bytes(any()) -> integer().
xct_vtype_bytes(Tform) ->
    case ((is_list(Tform) andalso Tform =/= []) andalso
        (xav_air_id(al_car(Tform)) =:= "type") andalso
        al_pairp(al_cdr(Tform))) of
        true ->
            Vt = al_car(al_cdr(Tform)),
            Vk = case (is_list(Vt) andalso Vt =/= []) of
                true -> xav_air_id(al_car(Vt));
                false -> ""
            end,
            case ((is_list(Vt) andalso Vt =/= []) andalso
                ((Vk =:= "v") orelse (Vk =:= "vec")) andalso
                (xav_list_len(Vt) =:= 3) andalso
                al_truthy(fixnump(al_nth(2, Vt))) andalso
                (al_nth(2, Vt) > 0) andalso
                (al_nth(2, Vt) =< 64)) of
                true ->
                    El = xav_air_id(al_nth(1, Vt)),
                    Eb = case ((El =:= "i8") orelse (El =:= "u8")) of
                        true -> 1;
                        false -> case ((El =:= "i16") orelse (El =:= "u16")) of
                            true -> 2;
                            false -> case ((El =:= "i32") orelse (El =:= "u32") orelse (El =:= "f32")) of
                                true -> 4;
                                false -> case ((El =:= "i64") orelse
                                    (El =:= "u64") orelse
                                    (El =:= "f64") orelse
                                    (El =:= "val") orelse
                                    (El =:= "ptr")) of
                                    true -> 8;
                                    false -> 0
                                end
                            end
                        end
                    end,
                    W = case (Eb > 0) of
                        true -> al_wrap((Eb * al_nth(2, Vt)));
                        false -> 0
                    end,
                    case ((W =:= 8) orelse (W =:= 16) orelse (W =:= 32) orelse (W =:= 64)) of
                        true -> W;
                        false -> 0
                    end;
                false -> 0
            end;
        false -> 0
    end.

%% Level A transfer for `v.load ((type V) base off)`: checks base, offset, and `l.alloca` span bounds, reading vector width.
% -spec xct_eval_vload(xai_cfg_map(), list(), list()) -> xai_cfg_map().
xct_eval_vload(C, Dsts, Args) ->
    case (xav_list_len(Args) < 3) of
        true -> xct_viol(C, (xct_where(C) ++ ": malformed v.load arity (fail closed)"));
        false ->
            Base = xct_opnd(C, al_nth(1, Args)),
            Off = xct_opnd(C, al_nth(2, Args)),
            W = xct_vtype_bytes(al_nth(0, Args)),
            case (not al_truthy(xct_all_p([Base, Off]))) of
                true -> C;
                false -> case (W =< 0) of
                    true -> xct_viol(C, (xct_where(C) ++ ": unrecognized vector type in v.load (fail closed)"));
                    false -> C1 = xct_addr_check(C, "v.load", Base, xct_const(0), Off),
                    Ids0 = xct_base_ids(Base),
                    Disp = xct_disp_of(al_nth(2, Args)),
                    DynD = (Disp =:= nil orelse Disp =:= []),
                    Raw = xct_objrel(Base, Disp, nil, nil),
                    Orel = xct_orel_w(Raw, W),
                    {values, Oerr, Alw} = xct_alloca_access_check(
                        C1,
                        Ids0,
                        Base,
                        DynD,
                        case al_truthy(DynD) of
                            true -> Off;
                            false -> nil
                        end,
                        1,
                        case al_truthy(DynD) of
                            true -> 0;
                            false -> Disp
                        end,
                        Raw,
                        W
                    ),
                    C1b = case (Oerr =:= nil orelse Oerr =:= []) of
                        true -> C1;
                        false -> xct_viol(C1, (xct_where(C1) ++ ": " ++ Oerr))
                    end,
                    Rids = case al_truthy(Alw) of
                        true -> al_cons("unk", xcb_alloca_all_ids(C1b, Ids0));
                        false -> Ids0
                    end,
                    {values, S, _Fx} = xct_rg_read_loop(
                        C1b,
                        Rids,
                        case al_truthy(Alw) of
                            true -> nil;
                            false -> Orel
                        end,
                        nil,
                        true
                    ),
                    xct_def_dsts(C1b, Dsts, xct_mk(S, 0, 0, nil, nil, nil, nil))
                end
            end
    end.

%% Level A transfer for `v.store ((type V) base off val)`: checks base, offset, and `l.alloca` span bounds, joining val taint.
% -spec xct_eval_vstore(xai_cfg_map(), list()) -> xai_cfg_map().
xct_eval_vstore(C, Args) ->
    case (xav_list_len(Args) < 4) of
        true -> xct_viol(C, (xct_where(C) ++ ": malformed v.store arity (fail closed)"));
        false ->
            Base = xct_opnd(C, al_nth(1, Args)),
            Off = xct_opnd(C, al_nth(2, Args)),
            Val = xct_opnd(C, al_nth(3, Args)),
            W = xct_vtype_bytes(al_nth(0, Args)),
            case (not al_truthy(xct_all_p([Base, Off, Val]))) of
                true -> C;
                false -> case (W =< 0) of
                    true -> xct_viol(C, (xct_where(C) ++ ": unrecognized vector type in v.store (fail closed)"));
                    false -> C1 = xct_addr_check(C, "v.store", Base, xct_const(0), Off),
                    Ids0 = xct_base_ids(Base),
                    Disp = xct_disp_of(al_nth(2, Args)),
                    DynD = (Disp =:= nil orelse Disp =:= []),
                    Raw = xct_objrel(Base, Disp, nil, nil),
                    Orel = xct_orel_w(Raw, W),
                    {values, Oerr, Alw} = xct_alloca_access_check(
                        C1,
                        Ids0,
                        Base,
                        DynD,
                        case al_truthy(DynD) of
                            true -> Off;
                            false -> nil
                        end,
                        1,
                        case al_truthy(DynD) of
                            true -> 0;
                            false -> Disp
                        end,
                        Raw,
                        W
                    ),
                    C1b = case (Oerr =:= nil orelse Oerr =:= []) of
                        true -> C1;
                        false -> xct_viol(C1, (xct_where(C1) ++ ": " ++ Oerr))
                    end,
                    Wids = case al_truthy(Alw) of
                        true -> al_cons("unk", xcb_alloca_all_ids(C1b, Ids0));
                        false -> Ids0
                    end,
                    xct_rg_write_loop(
                        C1b,
                        Wids,
                        case al_truthy(Alw) of
                            true -> nil;
                            false -> Orel
                        end,
                        xct_store_taint(C1b, Val),
                        nil
                    )
                end
            end
    end.

%% Exact public-only summary for OS capability probes (`getenv`, `getauxval`) in `--ct-rt` mode only:
%% rejects any secret, stack, or unattributed pointer passed to `getenv`, and fails closed on every other symbol.
% -spec xct_rt_ext_probe_apply(xai_cfg_map(), string(), list(), string()) -> any().
xct_rt_ext_probe_apply(C, Name, Args, Where) ->
    case (not al_truthy(maps:get("rt-mode", C, nil))) of
        true -> {values, xct_viol(C, (Where ++ ": external C call " ++ Name ++ " forbidden outside --ct-rt (fail closed)")), xct_top(), nil};
        false -> case (Name =:= "getenv") of
            true -> A0 = xct_arg(Args, 0),
            C1 = xct_need_pub(C, A0, "name pointer passed to getenv", Where),
            C2 = case (not al_null(xct_so(A0))) of
                true -> xct_viol(C1, (Where ++ ": stack pointer passed to getenv (fail closed)"));
                false -> case (not al_truthy(xct_zc_attr_ptr_p(A0))) of
                    true -> xct_viol(C1, (Where ++ ": unattributed pointer passed to getenv (fail closed)"));
                    false -> case al_truthy(xct_reach_secret_p(C1, A0)) of
                        true -> xct_viol(C1, (Where ++ ": secret string content passed to getenv (fail closed)"));
                        false -> C1
                    end
                end
            end,
            {values, C2, xct_ptr_av("const", "obj"), true};
            false -> case (Name =:= "getauxval") of
                true -> A0_1 = xct_arg(Args, 0),
                C1_1 = xct_need_pub(C, A0_1, "type passed to getauxval", Where),
                C2_1 = case al_truthy(xct_reach_secret_p(C1_1, A0_1)) of
                    true -> xct_viol(C1_1, (Where ++ ": secret input passed to getauxval (fail closed)"));
                    false -> C1_1
                end,
                {values, C2_1, xct_pub(), true};
                false -> {values, xct_viol(C, (Where ++ ": unaudited external C call " ++ Name ++ " (fail closed)")), xct_top(), nil}
            end
        end
    end.

%% Level A transfer for `call.ext.raw ((sym NAME) (i nfixed) args...)` in `--ct-rt` mode.
% -spec xct_eval_ext_raw(xai_cfg_map(), list(), list()) -> xai_cfg_map().
xct_eval_ext_raw(C, Dsts, Args) ->
    Name = xct_sym_name(al_car(Args)),
    Avs = xct_opnds(C, al_cdr(al_cdr(Args))),
    Where = xct_where(C),
    case (not al_truthy(xct_all_p(Avs))) of
        true -> C;
        false -> case (Name =:= nil orelse Name =:= []) of
            true -> xct_viol(C, (Where ++ ": indirect call.ext.raw (fail closed)"));
            false -> {values, C2, R, _H} = xct_rt_ext_probe_apply(C, Name, Avs, Where),
            xct_def_dsts(C2, Dsts, R)
        end
    end.

%% True when every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
% local
% -spec xct_zc_attr_ptr_p(any()) -> boolean().
xct_zc_attr_ptr_p(V) ->
    Rs = xct_rs(V),
    case (not (Rs =:= nil orelse Rs =:= [])) of
        true ->
            xav_list_all_p(fun(Id) -> ((not (Id =:= "unk")) andalso (not (Id =:= "tcb"))) end, maps:keys(Rs));
        false -> nil
    end.

%% Read exact aligned 8-byte `ctx` slot `off` from `ids`, verifying it exists in `fld` and is public: `(values c av ok)`.
% local
% -spec xct_zc_ctx_word(xai_cfg_map(), xai_str_list(), integer(), string(), string()) -> any().
xct_zc_ctx_word(C, Ids, Off, Name, Where) ->
    Fv = xct_fld_load(C, Ids, Off, 8),
    case (Fv =:= nil orelse Fv =:= []) of
        true -> {values, xct_viol(
    C,
    (Where ++ ": unverified or missing ctx[" ++ al_str(Off) ++ "] word passed to " ++ Name ++ " (fail closed)")
), xct_top(), nil};
        false -> case al_truthy(xct_s(Fv)) of
            true -> {values, xct_viol(
    C,
    (Where ++ ": secret ctx[" ++ al_str(Off) ++ "] metadata word passed to " ++ Name ++ " (fail closed)")
), Fv, nil};
            false -> {values, C, Fv, true}
        end
    end.

%% Verify all `offs` in `ctx` are present and public, returning `(values c words-map ok)`.
% local
% -spec xct_zc_ctx_check(xai_cfg_map(), xai_str_list(), list(), string(), string(), xct_amap(), boolean()) -> any().
xct_zc_ctx_check(C, Ids, Offs, Name, Where, Wm, Ok) ->
    case (Offs =:= nil orelse Offs =:= []) of
        true -> {values, C, Wm, Ok};
        false ->
            {values, C1, V, Wok} = xct_zc_ctx_word(C, Ids, al_car(Offs), Name, Where),
            xct_zc_ctx_check(
                C1,
                Ids,
                al_cdr(Offs),
                Name,
                Where,
                al_put(Wm, al_car(Offs), V),
                case al_truthy(Ok) of true -> Wok; false -> nil end
            )
    end.

%% True when `fn` is one of the 5 audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
%% single `--ct-leaf`-audited MAC verdict branch.
% local
% -spec xct_zc_hw_open_owner_p(string()) -> boolean().
xct_zc_hw_open_owner_p(Fn) ->
    ((Fn =:= "rt_zc_aes_gcm_open_k") orelse
        (Fn =:= "rt_zc_aes128_gcm_open_ctx") orelse
        (Fn =:= "rt_zc_aes256_gcm_open_ctx") orelse
        (Fn =:= "rt_zc_cc_aead_hw") orelse
        (Fn =:= "rt_zc_chacha20_poly1305_open_ctx")).

%% Fail-closed `l.alloca` size check for a buffer pointer `pv` accessed for up to `nbytes` bytes: returns error suffix or nil.
% -spec xct_zc_buf_alloca_err(xai_cfg_map(), any(), any(), string(), string()) -> string() | nil.
xct_zc_buf_alloca_err(C, Pv, Nbytes, Role, Name) ->
    Alsz = maps:get("alsz", C, nil),
    case ((Alsz =:= nil orelse Alsz =:= []) orelse al_null(xct_rs(Pv))) of
        true -> nil;
        false ->
            Po = xct_po(Pv),
            Lo = xct_po_lb(Po),
            Hi = xct_po_ub(Po),
            xav_list_fold(
                fun(Acc, Id) -> case (not (Acc =:= nil orelse Acc =:= [])) of
                        true -> Acc;
                        false ->
                            Sz = maps:get(Id, Alsz, nil),
                            case (not is_number(Sz)) of
                                true -> nil;
                                false -> HiEnd = case (is_number(Hi) andalso al_truthy(fixnump(Nbytes)) andalso (Nbytes >= 0)) of
                                    true -> xcb_fx_add(Hi, Nbytes);
                                    false -> nil
                                end,
                                case ((not is_number(Lo)) orelse
                                    (Lo < 0) orelse
                                    (HiEnd =:= nil orelse HiEnd =:= []) orelse
                                    (HiEnd > Sz)) of
                                    true -> (Role ++ " buffer into l.alloca region " ++ Id ++ " (size " ++ al_str(Sz) ++ ") not proven in-bounds in " ++ Name ++ " (fail closed)");
                                    false -> nil
                                end
                            end
                    end end,
                nil,
                maps:keys(xct_rs(Pv))
            )
    end.

%% Exact CT summary for the `--ct-leaf`-audited GCM and ChaCha20-Poly1305 HW leaves in `--ct-rt` mode only.
%% Validates `ctx`, `outp`, `tagp`, and all input spans (`kp`, `np`, `ap`, `inp`) against `l.alloca` sizes.
% -spec xct_rt_zc_aead_hw(xai_cfg_map(), boolean(), string(), list(), string()) -> any().
xct_rt_zc_aead_hw(C, GcmP, Name, Args, Where) ->
    Ctx = xct_arg(Args, 0),
    C1 = xct_need_pub(C, Ctx, ("ctx pointer passed to " ++ Name), Where),
    CtxOk = case (xct_po(Ctx) =:= 0) of true -> xct_zc_attr_ptr_p(Ctx); false -> nil end,
    CtxSz = case al_truthy(GcmP) of
        true -> 112;
        false -> 88
    end,
    CtxAe = case al_truthy(CtxOk) of
        true -> xct_zc_buf_alloca_err(C1, Ctx, CtxSz, "ctx", Name);
        false -> nil
    end,
    C2 = case (not al_truthy(CtxOk)) of
        true -> xct_viol(C1, (Where ++ ": unattributed or misaligned ctx passed to " ++ Name ++ " (fail closed)"));
        false -> case (not (CtxAe =:= nil orelse CtxAe =:= [])) of
            true -> xct_viol(C1, (Where ++ ": " ++ CtxAe));
            false -> C1
        end
    end,
    Offs = case al_truthy(GcmP) of
        true -> [0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 104];
        false -> [0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80]
    end,
    case ((not al_truthy(CtxOk)) orelse (not (CtxAe =:= nil orelse CtxAe =:= []))) of
        true -> {values, C2, xct_sec()};
        false ->
            {values, C3, Wm, Ok} = xct_zc_ctx_check(C2, xct_base_ids(Ctx), Offs, Name, Where, #{}, true),
            case (not al_truthy(Ok)) of
                true -> {values, C3, xct_sec()};
                false ->
                    Kp = maps:get(0, Wm, nil),
                    Np = maps:get(8, Wm, nil),
                    Ap = maps:get(16, Wm, nil),
                    Alen = maps:get(24, Wm, nil),
                    Inp = maps:get(32, Wm, nil),
                    Ilen = maps:get(40, Wm, nil),
                    Outp = maps:get(48, Wm, nil),
                    Tagp = maps:get(56, Wm, nil),
                    Isdec = maps:get(64, Wm, nil),
                    DecKnown = case al_truthy(xct_known_p(Isdec)) of
                        true ->
                            ((xct_ko(Isdec) =:= 0) orelse (xct_ko(Isdec) =:= 1));
                        false -> nil
                    end,
                    FastOk = case al_truthy(GcmP) of
                        true ->
                            case al_truthy(xct_known_p(maps:get(88, Wm, nil))) of
                                true ->
                                    case (xct_ko(maps:get(88, Wm, nil)) =:= 0) of
                                        true ->
                                            case al_truthy(xct_known_p(maps:get(96, Wm, nil))) of
                                                true ->
                                                    case (xct_ko(maps:get(96, Wm, nil)) =:= 0) of
                                                        true ->
                                                            case al_truthy(xct_known_p(maps:get(104, Wm, nil))) of
                                                                true ->
                                                                    (xct_ko(maps:get(104, Wm, nil)) =:= 0);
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
                        false ->
                            case al_truthy(xct_known_p(maps:get(72, Wm, nil))) of
                                true ->
                                    (xct_ko(maps:get(72, Wm, nil)) =:= 0);
                                false -> nil
                            end
                    end,
                    C4a = case al_truthy(DecKnown) of
                        true -> C3;
                        false ->
                            xct_viol(
                                C3,
                                (Where ++ ": non-constant or out-of-range isdec in ctx passed to " ++ Name ++ " (fail closed)")
                            )
                    end,
                    C4 = case al_truthy(FastOk) of
                        true -> C4a;
                        false ->
                            xct_viol(
                                C4a,
                                (Where ++ ": non-zero auxiliary ctx slot outside exact ZC fast path in " ++ Name ++ " (fail closed)")
                            )
                    end,
                    DstOk = case al_truthy(xct_zc_attr_ptr_p(Outp)) of true -> xct_zc_attr_ptr_p(Tagp); false -> nil end,
                    Klen = case (Name =:= "rt_aead_aes128_gcm_hw") of
                        true -> 16;
                        false -> 32
                    end,
                    Nlen = case al_truthy(GcmP) of
                        true ->
                            case al_truthy(xct_known_p(maps:get(80, Wm, nil))) of
                                true -> xct_ko(maps:get(80, Wm, nil));
                                false -> nil
                            end;
                        false -> 12
                    end,
                    An = case al_truthy(xct_known_p(Alen)) of
                        true -> xct_ko(Alen);
                        false -> nil
                    end,
                    InN = case al_truthy(xct_known_p(Ilen)) of
                        true -> xct_ko(Ilen);
                        false -> nil
                    end,
                    BufAe = case xct_zc_buf_alloca_err(C4, Outp, InN, "out", Name) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xct_zc_buf_alloca_err(C4, Tagp, 16, "tag", Name) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xct_zc_buf_alloca_err(C4, Kp, Klen, "key", Name) of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            case xct_zc_buf_alloca_err(C4, Np, Nlen, "nonce", Name) of
                                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                _ ->
                                                    case xct_zc_buf_alloca_err(C4, Ap, An, "aad", Name) of
                                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                                        _ ->
                                                            xct_zc_buf_alloca_err(C4, Inp, InN, "in", Name)
                                                    end
                                            end
                                    end
                            end
                    end,
                    C5 = case (not al_truthy(DstOk)) of
                        true -> xct_viol(
                            C4,
                            (Where ++ ": unattributed out/tag pointer in ctx passed to " ++ Name ++ " (fail closed)")
                        );
                        false -> case (not (BufAe =:= nil orelse BufAe =:= [])) of
                            true -> xct_viol(C4, (Where ++ ": " ++ BufAe));
                            false -> C4
                        end
                    end,
                    InIds = (xct_base_ids(Kp) ++ (xct_base_ids(Np) ++ (xct_base_ids(Ap) ++ (xct_base_ids(Inp) ++ xct_base_ids(Tagp))))),
                    {values, Cs, _Cfx} = xct_rg_read_loop(C5, InIds, nil, nil, true),
                    C6 = xct_rg_write_loop(C5, xct_base_ids(Outp), nil, Cs, nil),
                    OpenOnly = case al_truthy(DecKnown) of true -> (xct_ko(Isdec) =:= 1); false -> nil end,
                    C7 = case al_truthy(OpenOnly) of
                        true -> C6;
                        false -> xct_rg_write_loop(C6, xct_base_ids(Tagp), nil, Cs, nil)
                    end,
                    Fn = maps:get("fn", C, nil),
                    PubOpen = case al_truthy(OpenOnly) of
                        true ->
                            case xct_declass_p(C, Fn) of
                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                _ ->
                                    case al_truthy(maps:get("rt-mode", C, nil)) of
                                        true ->
                                            xct_zc_hw_open_owner_p(Fn);
                                        false -> nil
                                    end
                            end;
                        false -> nil
                    end,
                    Ret = case (al_truthy(DecKnown) andalso (xct_ko(Isdec) =:= 0)) of
                        true -> xct_const(1);
                        false -> case al_truthy(PubOpen) of
                            true -> xct_mk(nil, 65534, 0, true, true, nil, nil);
                            false -> xct_mk(true, 65534, 0, true, true, nil, nil)
                        end
                    end,
                    {values, C7, Ret}
            end
    end.

%% Exact CT summary for `--ct-leaf`-audited void leaf `rt_sha256_blocks_shani(st, blk, nblks)` (`--ct-rt` only):
%% requires all 3 args public, `st` attributed and `alloca`-bounded; joins `st` + `blk` taints into `st`.
%% Returns `(xct-sec)` because the void leaf leaves `rax`/`x0` unmodified (preventing laundering and branch pruning).
% -spec xct_rt_zc_shani(xai_cfg_map(), string(), list(), string()) -> any().
xct_rt_zc_shani(C, Name, Args, Where) ->
    St = xct_arg(Args, 0),
    Blk = xct_arg(Args, 1),
    Nblks = xct_arg(Args, 2),
    C1 = xct_need_pub(
        xct_need_pub(
            xct_need_pub(C, St, ("state pointer passed to " ++ Name), Where),
            Blk,
            ("block pointer passed to " ++ Name),
            Where
        ),
        Nblks,
        ("block count passed to " ++ Name),
        Where
    ),
    StOk = xct_zc_attr_ptr_p(St),
    StAe = case al_truthy(StOk) of
        true -> xct_zc_buf_alloca_err(C1, St, 32, "state", Name);
        false -> nil
    end,
    BlkAe = xct_zc_buf_alloca_err(
        C1,
        Blk,
        case (al_truthy(xct_known_p(Nblks)) andalso (xct_ko(Nblks) >= 0) andalso (xct_ko(Nblks) =< 67108864)) of
            true -> al_wrap((xct_ko(Nblks) * 64));
            false -> nil
        end,
        "block",
        Name
    ),
    C2 = case (not al_truthy(StOk)) of
        true -> xct_viol(C1, (Where ++ ": unattributed state pointer passed to " ++ Name ++ " (fail closed)"));
        false -> case (not (StAe =:= nil orelse StAe =:= [])) of
            true -> xct_viol(C1, (Where ++ ": " ++ StAe));
            false -> case (not (BlkAe =:= nil orelse BlkAe =:= [])) of
                true -> xct_viol(C1, (Where ++ ": " ++ BlkAe));
                false -> C1
            end
        end
    end,
    {values, Cs, _Cfx} = xct_rg_read_loop(C2, (xct_base_ids(St) ++ xct_base_ids(Blk)), nil, nil, true),
    {values, xct_rg_write_loop(C2, xct_base_ids(St), nil, Cs, nil), xct_sec()}.

%% Conservatively record an arbitrary raw-pointer secret write from `rt_ffi_zc_*`: kills every field-tracked
%% slot and taints every non-TCB heap/global/borrowed-buffer region in `c["store"]` (preserving `"rawbuf"` kind
%% on external borrowed buffers) without poisoning `TCB[504]` stack guards or `TCB[512..]` extra-argument spill words.
% local
% -spec xct_zc_ffi_taint_mem(xai_cfg_map()) -> xai_cfg_map().
xct_zc_ffi_taint_mem(C) ->
    C1 = xav_list_fold(fun(Acc, Id) -> xct_fld_kill(Acc, Id) end, C, maps:keys(maps:get("fld", C, nil))),
    xav_list_fold(
        fun(Acc_1, Id_1) -> case (Id_1 =:= "tcb") of
                true -> Acc_1;
                false ->
                    K = case (al_at(xct_rg_get(Acc_1, Id_1), 3) =:= "rawbuf") of
                        true -> "rawbuf";
                        false -> "obj"
                    end,
                    xct_rg_put(xct_mark_dhdr(Acc_1, Id_1), Id_1, true, true, nil, K)
            end end,
        C1,
        maps:keys(maps:get("store", C1, nil))
    ).

%% Exact CT summary for the 8 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`):
%% requires all 4 / 6 / 12 boxed `(ptr, len)` arguments public (never secret pointers or secret lengths), conservatively
%% applies an unattributed secret memory write over all non-TCB heap/global/buffer regions (killing all `fld` slots),
%% and returns a secret fixnum on `*_open` unless explicitly `--ct-declassify`'d.
% -spec xct_rt_zc_ffi(xai_cfg_map(), string(), list(), string()) -> any().
xct_rt_zc_ffi(C, Name, Args, Where) ->
    N = case (Name =:= "rt_ffi_zc_sha256") of
        true -> 4;
        false -> case (Name =:= "rt_ffi_zc_hmac_sha256") of
            true -> 6;
            false -> 12
        end
    end,
    C1 = case (xav_list_len(Args) < N) of
        true -> xct_viol(C, (Where ++ ": missing arguments to " ++ Name ++ " (fail closed)"));
        false -> xct_rt_zc_ffi_chk(C, Args, 0, N, Name, Where)
    end,
    C2 = xct_zc_ffi_taint_mem(C1),
    OpenP = xav_str_ends_with_p(Name, "_open"),
    SecRet = case al_truthy(OpenP) of
        true ->
            (not al_truthy(xct_declass_p(C, maps:get("fn", C, nil))));
        false -> nil
    end,
    {values, C2, xct_fixnum_av(SecRet)}.

%% Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no secret pointer targets or raw stack pointers.
% local
% -spec xct_rt_zc_ffi_chk(xai_cfg_map(), list(), integer(), integer(), string(), string()) -> xai_cfg_map().
xct_rt_zc_ffi_chk(C, Args, I, N, Name, Where) ->
    case (I >= N) of
        true -> C;
        false ->
            V = xct_arg(Args, I),
            C1 = xct_need_pub(C, V, ("argument #" ++ al_str(I) ++ " passed to " ++ Name), Where),
            C2 = case (not al_null(xct_so(V))) of
                true -> xct_viol(
                    C1,
                    (Where ++ ": raw stack pointer argument #" ++ al_str(I) ++ " passed to " ++ Name ++ " (fail closed)")
                );
                false -> case (al_truthy(xct_reach_secret_p(C1, V)) andalso
                    (not (((I band 1) =:= 0) andalso al_truthy(xct_zc_rawbuf_ptr_p(C1, V))))) of
                    true -> xct_viol(
                        C1,
                        (Where ++ ": argument #" ++ al_str(I) ++ " reaching secret heap data passed to " ++ Name ++ " (fail closed)")
                    );
                    false -> C1
                end
            end,
            xct_rt_zc_ffi_chk(C2, Args, al_wrap((I + 1)), N, Name, Where)
    end.

%% Number of extra arguments spilled to TCB `[512 + 8*k]` for a runtime helper on `arch` ("x64": >6, "a64": >8).
% -spec xcb_rt_extra_arg_n(string(), string()) -> integer().
xcb_rt_extra_arg_n(Name, Arch) ->
    Kind = xct_rt_kind(Name),
    Nreg = xcb_nreg(Arch),
    case (Kind =:= "sslot-quic-seal") of
        true -> case (Nreg < 8) of
            true -> al_wrap((8 - Nreg));
            false -> 0
        end;
        false -> case ((Kind =:= "argon2-fill") orelse
            (Kind =:= "sslot-seal-into") orelse
            (Kind =:= "sslot-open-into") orelse
            (Kind =:= "sslot-quic-open")) of
            true -> case (Nreg < 7) of
                true -> al_wrap((7 - Nreg));
                false -> 0
            end;
            false -> case (Kind =:= "zc-ffi-aead") of
                true -> al_wrap((12 - Nreg));
                false -> 0
            end
        end
    end.

%% Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc`: `(values c args)`.
% -spec xcb_rt_load_extra(xai_cfg_map(), any(), integer(), integer(), string(), list()) -> any().
xcb_rt_load_extra(C, St, I, K, Where, Acc) ->
    case (I >= K) of
        true -> {values, C, xav_append_fast(Acc, nil)};
        false ->
            {values, C1, V} = xcb_tc_path_load(C, St, al_wrap((512 + al_wrap((8 * I)))), Where),
            xcb_rt_load_extra(C1, St, al_wrap((I + 1)), K, Where, xav_append_fast(Acc, [V]))
    end.

%% Scan AIR-L function form `f` for all `(l.alloca (i N))` sizes (16-byte aligned), in block/instruction order.
% local
% -spec xcb_scan_alloca_blks(any(), any()) -> list().
xcb_scan_alloca_blks(Bs, Acc) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            B = al_car(Bs),
            case ((is_list(B) andalso B =/= []) andalso
                (xav_air_id(al_car(B)) =:= "block") andalso
                (xav_list_len(B) >= 4)) of
                true -> xcb_scan_alloca_blks(al_cdr(Bs), xcb_scan_alloca_insts(al_cdr(al_cdr(al_cdr(B))), Acc));
                false -> xcb_scan_alloca_blks(al_cdr(Bs), Acc)
            end
    end.

%% Scan one block's forms for `l.alloca (i N)` instructions, consing `(exact-size . aligned16-stride)` onto `acc`.
% local
% -spec xcb_scan_alloca_insts(any(), any()) -> list().
xcb_scan_alloca_insts(Forms, Acc) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> Acc;
        false ->
            {values, Ok, P, _Err} = xav_air_parse_inst(al_car(Forms)),
            case (al_truthy(Ok) andalso (al_nth(1, P) =:= "l.alloca") andalso al_pairp(al_nth(2, P))) of
                true ->
                    N = xct_imm(al_car(al_nth(2, P))),
                    case ((not (N =:= nil orelse N =:= [])) andalso (N > 0)) of
                        true -> xcb_scan_alloca_insts(al_cdr(Forms), al_cons(al_cons(N, (al_wrap((N + 15)) band -16)), Acc));
                        false -> xcb_scan_alloca_insts(al_cdr(Forms), Acc)
                    end;
                false -> xcb_scan_alloca_insts(al_cdr(Forms), Acc)
            end
    end.

%% True when any instruction in AIR-L blocks `bs` is a `call`/`call.u`/`tailcall`/`tailcall.u` targeting a
%% `raw-f64-v2` Tier-2 layout (checked via emitted `(attr abi ...)`, call-site `(attrs ...)`, and callee attrs).
% local
% -spec xcb_has_tier2_call_blks(any(), xct_amap()) -> boolean().
xcb_has_tier2_call_blks(Bs, Afns) ->
    case (Bs =:= nil orelse Bs =:= []) of
        true -> nil;
        false -> case (al_pairp(al_car(Bs)) andalso
            (xav_air_id(al_car(al_car(Bs))) =:= "block") andalso
            (xav_list_len(al_car(Bs)) >= 4) andalso
            al_truthy(begin
                B0 = al_cdr(al_cdr(al_cdr(al_car(Bs)))),
                Body = case ((is_list(B0) andalso B0 =/= []) andalso
                    al_pairp(al_car(B0)) andalso
                    (xav_air_id(al_car(al_car(B0))) =:= "attrs")) of
                    true -> al_cdr(B0);
                    false -> B0
                end,
                xcb_has_tier2_call_insts(Body, Afns)
            end)) of
            true -> true;
            false -> xcb_has_tier2_call_blks(al_cdr(Bs), Afns)
        end
    end.

%% Scan one AIR-L block's instructions for any call/tailcall carrying a `raw-f64-v2` Tier-2 ABI call layout.
% local
% -spec xcb_has_tier2_call_insts(any(), xct_amap()) -> boolean().
xcb_has_tier2_call_insts(Forms, Afns) ->
    case (not (is_list(Forms) andalso Forms =/= [])) of
        true -> nil;
        false ->
            {values, Ok, P, _Err} = xav_air_parse_inst(al_car(Forms)),
            Op = case al_truthy(Ok) of
                true -> al_nth(1, P);
                false -> ""
            end,
            IsC = case al_truthy(Ok) of
                true ->
                    ((Op =:= "call") orelse
                        (Op =:= "call.u") orelse
                        (Op =:= "tailcall") orelse
                        (Op =:= "tailcall.u"));
                false -> nil
            end,
            T2 = case al_truthy(IsC) of
                true ->
                    case xav_list_any_p(
                        fun(Cl) -> case (is_list(Cl) andalso Cl =/= []) of
                                true ->
                                    case case (xav_air_id(al_car(Cl)) =:= "attr") of
                                        true ->
                                            case (xav_list_len(Cl) >= 3) of
                                                true ->
                                                    case (xav_air_id(al_nth(1, Cl)) =:= "abi") of
                                                        true ->
                                                            xav_t2_conv_has_p(al_nth(2, Cl), "raw-f64-v2");
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case (xav_air_id(al_car(Cl)) =:= "attrs") of
                                                true ->
                                                    xav_t2_conv_has_p(al_cdr(Cl), "raw-f64-v2");
                                                false -> nil
                                            end
                                    end;
                                false -> nil
                            end end,
                        al_nth(3, P)
                    ) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            begin
                                Nm = case al_pairp(al_nth(2, P)) of
                                    true -> xct_sym_name(al_car(al_nth(2, P)));
                                    false -> nil
                                end,
                                Cf = case (Nm =:= nil orelse Nm =:= []) of
                                    true -> nil;
                                    false -> maps:get(Nm, Afns, nil)
                                end,
                                case (is_list(Cf) andalso Cf =/= []) of
                                    true ->
                                        xav_list_any_p(
                                            fun(It) -> case (is_list(It) andalso It =/= []) of
                                                    true ->
                                                        case (xav_air_id(al_car(It)) =:= "attrs") of
                                                            true ->
                                                                xav_t2_conv_has_p(al_cdr(It), "raw-f64-v2");
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end end,
                                            Cf
                                        );
                                    false -> nil
                                end
                            end
                    end;
                false -> nil
            end,
            case al_truthy(T2) of
                true -> true;
                false -> xcb_has_tier2_call_insts(al_cdr(Forms), Afns)
            end
    end.

%% Index of the first prologue instruction after the admitted entry label (allowing an optional leading entry
%% alignment directive at index 0 matching `xcb-admit-mir-loop`, plus optional alignment directives after the label).
% local
% -spec xcb_prol_start(any(), boolean()) -> integer().
xcb_prol_start(Iv, A64P) ->
    N = al_len(Iv),
    I0 = case (N > 0) of
        true -> al_at(Iv, 0);
        false -> nil
    end,
    HasAl = case (is_list(I0) andalso I0 =/= []) of
        true ->
            case (N > 1) of
                true ->
                    case al_truthy(A64P) of
                        true -> (al_car(I0) =:= align32);
                        false -> (is_number(al_car(I0)) andalso ((al_car(I0) =:= 191) orelse (al_car(I0) =:= 267)))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Eidx = case al_truthy(HasAl) of
        true -> 1;
        false -> 0
    end,
    Eins = case (Eidx < N) of
        true -> al_at(Iv, Eidx);
        false -> nil
    end,
    Eok = case (is_list(Eins) andalso Eins =/= []) of
        true ->
            case (xav_list_len(Eins) =:= 2) of
                true ->
                    case al_truthy(A64P) of
                        true -> (al_car(Eins) =:= lbl);
                        false -> (is_number(al_car(Eins)) andalso (al_car(Eins) =:= 0))
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case (not al_truthy(Eok)) of
        true -> -1;
        false -> xcb_prol_skip_align(Iv, al_wrap((Eidx + 1)), al_wrap((Eidx + 6)), N, A64P)
    end.

%% Skip up to 5 optional alignment directives immediately following the admitted entry label (`lim = start + 5`).
% local
% -spec xcb_prol_skip_align(any(), integer(), integer(), integer(), boolean()) -> integer().
xcb_prol_skip_align(Iv, I, Lim, N, A64P) ->
    case ((I >= N) orelse (I >= Lim)) of
        true -> I;
        false ->
            Ins = al_at(Iv, I),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                al_truthy(case al_truthy(A64P) of
                    true -> ((al_car(Ins) =:= align32) orelse (al_car(Ins) =:= align16) orelse (al_car(Ins) =:= align));
                    false ->
                        (is_number(al_car(Ins)) andalso
                            ((al_car(Ins) =:= 51) orelse (al_car(Ins) =:= 191) orelse (al_car(Ins) =:= 267)))
                end)) of
                true -> xcb_prol_skip_align(Iv, al_wrap((I + 1)), Lim, N, A64P);
                false -> I
            end
    end.

%% Verify the MIR function prologue's exact frame-record push (`stp-pre 29 30 31 -2` / `push rbp`) and stack
%% reservation below `fp` relative to the admitted entry label, returning exact byte size or -1 (fail closed).
% local
% -spec xcb_prol_frame_sz(any(), boolean()) -> integer().
xcb_prol_frame_sz(Iv, A64P) ->
    N = al_len(Iv),
    P = xcb_prol_start(Iv, A64P),
    case ((P < 0) orelse (al_wrap((N - P)) < 2)) of
        true -> -1;
        false -> case al_truthy(A64P) of
            true -> S1 = al_at(Iv, P),
            S2 = al_at(Iv, al_wrap((P + 1))),
            case ((is_list(S1) andalso S1 =/= []) andalso
                (xav_list_len(S1) =:= 5) andalso
                (al_car(S1) =:= 'stp-pre') andalso
                (al_nth(1, S1) =:= 29) andalso
                (al_nth(2, S1) =:= 30) andalso
                (al_nth(3, S1) =:= 31) andalso
                (al_nth(4, S1) =:= -2) andalso
                (is_list(S2) andalso S2 =/= []) andalso
                (xav_list_len(S2) =:= 3) andalso
                (al_car(S2) =:= 'mov-rr') andalso
                (al_nth(1, S2) =:= 29) andalso
                (al_nth(2, S2) =:= 31)) of
                true -> xcb_prol_a64_loop(Iv, al_wrap((P + 2)), al_wrap((P + 8)), N, 0);
                false -> -1
            end;
            false -> S1_1 = al_at(Iv, P),
            S2_1 = al_at(Iv, al_wrap((P + 1))),
            case ((is_list(S1_1) andalso S1_1 =/= []) andalso
                (xav_list_len(S1_1) =:= 2) andalso
                (al_nth(0, S1_1) =:= 18) andalso
                (al_nth(1, S1_1) =:= 5) andalso
                (is_list(S2_1) andalso S2_1 =/= []) andalso
                (xav_list_len(S2_1) =:= 3) andalso
                (al_nth(0, S2_1) =:= 1) andalso
                (al_nth(1, S2_1) =:= 5) andalso
                (al_nth(2, S2_1) =:= 4)) of
                true -> xcb_prol_x64_loop(Iv, al_wrap((P + 2)), al_wrap((P + 8)), N, 0);
                false -> -1
            end
        end
    end.

%% Accumulate x86-64 prologue `push imm` (`op 20`) / `sub rsp, k` (`op 12`) reservation after `mov rbp, rsp`.
% local
% -spec xcb_prol_x64_loop(any(), integer(), integer(), integer(), integer()) -> integer().
xcb_prol_x64_loop(Iv, I, Lim, N, Acc) ->
    case ((I >= N) orelse (I > Lim)) of
        true -> Acc;
        false ->
            Ins = al_at(Iv, I),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                (al_nth(0, Ins) =:= 20) andalso
                (xav_list_len(Ins) =:= 2)) of
                true -> xcb_prol_x64_loop(Iv, al_wrap((I + 1)), Lim, N, al_wrap((Acc + 8)));
                false -> case ((is_list(Ins) andalso Ins =/= []) andalso
                    (al_nth(0, Ins) =:= 12) andalso
                    (xav_list_len(Ins) =:= 3) andalso
                    (al_nth(1, Ins) =:= 4) andalso
                    is_number(al_nth(2, Ins)) andalso
                    (al_nth(2, Ins) >= 0)) of
                    true -> xcb_prol_x64_loop(Iv, al_wrap((I + 1)), Lim, N, al_wrap((Acc + al_nth(2, Ins))));
                    false -> Acc
                end
            end
    end.

%% Accumulate AArch64 prologue `sub-i`/`sub-i12 sp, sp, k` reservation after `mov x29, sp`.
% local
% -spec xcb_prol_a64_loop(any(), integer(), integer(), integer(), integer()) -> integer().
xcb_prol_a64_loop(Iv, I, Lim, N, Acc) ->
    case ((I >= N) orelse (I > Lim)) of
        true -> Acc;
        false ->
            Ins = al_at(Iv, I),
            case ((is_list(Ins) andalso Ins =/= []) andalso
                (al_car(Ins) =:= 'sub-i') andalso
                (xav_list_len(Ins) =:= 4) andalso
                (al_nth(1, Ins) =:= 31) andalso
                (al_nth(2, Ins) =:= 31) andalso
                is_number(al_nth(3, Ins)) andalso
                (al_nth(3, Ins) >= 0)) of
                true -> xcb_prol_a64_loop(Iv, al_wrap((I + 1)), Lim, N, al_wrap((Acc + al_nth(3, Ins))));
                false -> case ((is_list(Ins) andalso Ins =/= []) andalso
                    (al_car(Ins) =:= 'sub-i12') andalso
                    (xav_list_len(Ins) =:= 4) andalso
                    (al_nth(1, Ins) =:= 31) andalso
                    (al_nth(2, Ins) =:= 31) andalso
                    is_number(al_nth(3, Ins)) andalso
                    (al_nth(3, Ins) >= 0)) of
                    true -> xcb_prol_a64_loop(Iv, al_wrap((I + 1)), Lim, N, al_wrap((Acc + al_wrap((al_nth(3, Ins) * 4096)))));
                    false -> Acc
                end
            end
    end.

%% Build per-function `l.alloca` map `entry_sp_off -> exact_req_size` and `altop` boundary for `--ct-rt` MIR function `lbl`:
%% verifies the MIR prologue's actual stack reservation equals `tot`, advances slots by exact 16B stride while storing
%% exact requested `n` in `almap`, and returns `(values almap altop alerr)` failing closed on prologue/Tier-2 mismatch.
% -spec xcb_build_alloca_map(xai_cfg_map(), string(), integer(), any()) -> any().
xcb_build_alloca_map(C, Lbl, Tot, Iv) ->
    case (not al_truthy(maps:get("rt-mode", C, nil))) of
        true -> {values, nil, nil, nil};
        false ->
            Fname = al_map_get_or(maps:get("mnames", C, nil), Lbl, Lbl),
            Afns = maps:get("afns", C, nil),
            Afn = maps:get(Fname, Afns, nil),
            Sizes = case ((is_list(Afn) andalso Afn =/= []) andalso (xav_list_len(Afn) >= 4)) of
                true -> xcb_scan_alloca_blks(al_cdr(al_cdr(al_cdr(Afn))), nil);
                false -> nil
            end,
            case (Sizes =:= nil orelse Sizes =:= []) of
                true -> {values, nil, nil, nil};
                false ->
                    A64P = (maps:get("arch", C, nil) =:= "a64"),
                    Prol = xcb_prol_frame_sz(Iv, A64P),
                    case ((Tot =< 0) orelse (not (Prol =:= Tot))) of
                        true -> {values, nil, nil, ("[B] " ++ Fname ++ ": MIR prologue reservation (" ++ al_str(Prol) ++ ") mismatches frame metadata (" ++ al_str(Tot) ++ ") for l.alloca partition (fail closed)")};
                        false -> case al_truthy(xcb_has_tier2_call_blks(al_cdr(al_cdr(al_cdr(Afn))), Afns)) of
                            true -> {values, nil, nil, ("[B] " ++ Fname ++ ": Tier-2 raw-f64-v2 call combined with l.alloca in --ct-rt is unsupported (fail closed)")};
                            false -> FpOff = case al_truthy(A64P) of
                                true -> -16;
                                false -> -8
                            end,
                            Base = al_wrap((FpOff - Tot)),
                            {values, Am, Atop} = xcb_build_alloca_loop(Sizes, Base, FpOff, #{}),
                            case (Am =:= nil orelse Am =:= []) of
                                true -> {values, nil, nil, ("[B] " ++ Fname ++ ": l.alloca total size exceeds MIR frame below fp (fail closed)")};
                                false -> {values, Am, Atop, nil}
                            end
                        end
                    end
            end
    end.

%% Accumulate `(lo -> exact_req_size)` entries advancing `cur` by 16-byte aligned stride; fails closed (`nil`) if > `fp-off`.
% local
% -spec xcb_build_alloca_loop(list(), integer(), integer(), xct_amap()) -> any().
xcb_build_alloca_loop(Sizes, Cur, FpOff, M) ->
    case (Sizes =:= nil orelse Sizes =:= []) of
        true ->
            case (Cur =< FpOff) of
                true -> {values, M, Cur};
                false -> {values, nil, nil}
            end;
        false ->
            P = al_car(Sizes),
            Req = al_car(P),
            Stride = al_cdr(P),
            xcb_build_alloca_loop(al_cdr(Sizes), al_wrap((Cur + Stride)), FpOff, al_put(M, Cur, Req))
    end.

%% Check whether computing `so + disp` into a non-SP register in `--ct-rt` mode materializes an exact `l.alloca`
%% buffer base from `c["almap"]`: returns `(values c av)` when matched, else `(values c nil)`.
%% Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
% -spec xcb_try_alloca_mat(xai_cfg_map(), any(), integer()) -> any().
xcb_try_alloca_mat(C, Base, Disp) ->
    Almap = maps:get("almap", C, nil),
    So = xct_so(Base),
    case ((Almap =:= nil orelse Almap =:= []) orelse (So =:= nil orelse So =:= [])) of
        true -> {values, C, nil};
        false ->
            Eff = xcb_fx_add(So, Disp),
            Sz = case (Eff =:= nil orelse Eff =:= []) of
                true -> nil;
                false -> maps:get(Eff, Almap, nil)
            end,
            case (Sz =:= nil orelse Sz =:= []) of
                true -> {values, C, nil};
                false ->
                    Fn = maps:get("fn", C, nil),
                    Id = ("al:" ++ Fn ++ "@" ++ al_str(Eff)),
                    C0 = xct_rg_put(C, Id, true, true, nil, "obj"),
                    C1 = case al_truthy(xct_fn_rec_p(C0, Fn)) of
                        true -> xct_fld_kill(C0, Id);
                        false -> xct_fld_init(C0, Id, #{})
                    end,
                    C2 = al_put(al_put(C1, "alsz", al_put(al_map_get_or(C1, "alsz", #{}), Id, Sz)), "alown", al_put(al_map_get_or(C1, "alown", #{}), Id, Fn)),
                    {values, C2, xct_with_po(xct_mk(nil, 0, 0, nil, nil, al_put(#{}, Id, true), nil), 0)}
            end
    end.

%% Sound bounds check on an access `[ab + disp (+ ix*sc)]` of width `w` when `ids` includes any `al:...` region.
%% Evaluates raw `raw-orel` (before `xct-orel-w`) and indexed offsets: returns `(values oerr widen-p)` where `oerr`
%% flags a provably out-of-bounds constant access and `widen-p` flags an unproved dynamic/indexed access that must
%% conservatively widen across all `al:...` regions and active stack slots.
% -spec xcb_alloca_access_check(xai_cfg_map(), xai_str_list(), any(), integer(), any(), integer(), integer(), any(), integer()) -> any().
xcb_alloca_access_check(C, Ids, Ab, Ix, Ixv, Sc, Disp, RawOrel, W) ->
    Alsz = maps:get("alsz", C, nil),
    case ((Alsz =:= nil orelse Alsz =:= []) orelse
        (not al_truthy(xav_list_any_p(fun(Id) -> maps:is_key(Id, Alsz) end, Ids)))) of
        true -> {values, nil, nil};
        false -> case ((not al_truthy(fixnump(W))) orelse (W =< 0) orelse (W > 65536)) of
            true -> {values, "invalid access width on l.alloca region (fail closed)", true};
            false -> Po = xct_po(Ab),
            ExactOff = case ((Ix < 0) andalso is_number(RawOrel)) of
                true -> RawOrel;
                false -> case ((Ix >= 0) andalso
                    is_number(Po) andalso
                    (Sc >= 0) andalso
                    (Sc =< 1024) andalso
                    (not (Ixv =:= nil orelse Ixv =:= [])) andalso
                    al_truthy(xct_known_p(Ixv))) of
                    true -> K = xct_ko(Ixv),
                    P1 = xcb_fx_add(Po, Disp),
                    case ((P1 =:= nil orelse P1 =:= []) orelse (K < -67108864) orelse (K > 67108864)) of
                        true -> nil;
                        false -> xcb_fx_add(P1, al_wrap((K * Sc)))
                    end;
                    false -> nil
                end
            end,
            BndHi = case (not (ExactOff =:= nil orelse ExactOff =:= [])) of
                true -> nil;
                false -> case ((Ix < 0) andalso
                    (is_list(RawOrel) andalso RawOrel =/= []) andalso
                    is_number(al_cdr(RawOrel)) andalso
                    (al_car(RawOrel) >= 0)) of
                    true -> xcb_fx_add(al_cdr(RawOrel), W);
                    false -> case ((Ix >= 0) andalso
                        is_number(xct_po_lb(Po)) andalso
                        is_number(xct_po_ub(Po)) andalso
                        (Sc >= 0) andalso
                        (Sc =< 1024) andalso
                        (not (Ixv =:= nil orelse Ixv =:= [])) andalso
                        al_truthy(xct_nn(Ixv)) andalso
                        is_number(xct_max_of(Ixv)) andalso
                        (xct_max_of(Ixv) =< 67108864)) of
                        true -> Lo1 = xcb_fx_add(xct_po_lb(Po), Disp),
                        Hi1 = xcb_fx_add(xct_po_ub(Po), Disp),
                        Sw = xcb_fx_add(al_wrap((xct_max_of(Ixv) * Sc)), W),
                        case ((not (Lo1 =:= nil orelse Lo1 =:= [])) andalso
                            (Lo1 >= 0) andalso
                            (not (Hi1 =:= nil orelse Hi1 =:= [])) andalso
                            (not (Sw =:= nil orelse Sw =:= []))) of
                            true -> xcb_fx_add(Hi1, Sw);
                            false -> nil
                        end;
                        false -> nil
                    end
                end
            end,
            xcb_alloca_chk_ids(Alsz, Ids, ExactOff, BndHi, W, nil, nil)
        end
    end.

%% Fold helper for `xcb-alloca-access-check` over `ids`: `(values oerr widen-p)`.
% local
% -spec xcb_alloca_chk_ids(any(), xai_str_list(), any(), any(), integer(), any(), boolean()) -> any().
xcb_alloca_chk_ids(Alsz, Ids, ExactOff, BndHi, W, Oerr, Widen) ->
    case (Ids =:= nil orelse Ids =:= []) of
        true -> {values, Oerr, Widen};
        false ->
            Id = al_car(Ids),
            Sz = maps:get(Id, Alsz, nil),
            case (not is_number(Sz)) of
                true -> xcb_alloca_chk_ids(Alsz, al_cdr(Ids), ExactOff, BndHi, W, Oerr, Widen);
                false -> case is_number(ExactOff) of
                    true -> Eend = xcb_fx_add(ExactOff, W),
                    case ((ExactOff < 0) orelse (Eend =:= nil orelse Eend =:= []) orelse (Eend > Sz)) of
                        true ->
                            {values, ("out-of-bounds access [" ++ al_str(ExactOff) ++ ".." ++ al_str(case (Eend =:= nil orelse Eend =:= []) of
    true -> ExactOff;
    false -> Eend
end) ++ ") on l.alloca region " ++ Id ++ " (size " ++ al_str(Sz) ++ ") (fail closed)"), true};
                        false -> xcb_alloca_chk_ids(Alsz, al_cdr(Ids), ExactOff, BndHi, W, Oerr, Widen)
                    end;
                    false -> case (is_number(BndHi) andalso (BndHi =< Sz)) of
                        true -> xcb_alloca_chk_ids(Alsz, al_cdr(Ids), ExactOff, BndHi, W, Oerr, Widen);
                        false -> xcb_alloca_chk_ids(Alsz, al_cdr(Ids), ExactOff, BndHi, W, Oerr, true)
                    end
                end
            end
    end.

%% Return all `al:...` region ids in `c["alsz"]` appended onto `ids` (for conservative dynamic-offset widening).
% -spec xcb_alloca_all_ids(xai_cfg_map(), xai_str_list()) -> xai_str_list().
xcb_alloca_all_ids(C, Ids) ->
    Alsz = maps:get("alsz", C, nil),
    case (Alsz =:= nil orelse Alsz =:= []) of
        true -> Ids;
        false -> (maps:keys(Alsz) ++ Ids)
    end.

%% True when any tracked active stack slot in `st` holds a secret value (used when widening an unproved dynamic `al:` load).
% -spec xcb_any_stack_sec_p(any()) -> boolean().
xcb_any_stack_sec_p(St) ->
    xav_list_any_p(fun(A) -> xct_s(maps:get(A, al_at(St, 2), nil)) end, maps:keys(al_at(St, 2))).

%% Fail-closed disjointness check on a direct stack access `[off, off + w)` in a function with `l.alloca` buffers.
% -spec xcb_alloca_spill_err(xai_cfg_map(), integer(), integer()) -> string() | nil.
xcb_alloca_spill_err(C, Off, W) ->
    Altop = maps:get("altop", C, nil),
    case (is_number(Altop) andalso (Off < Altop)) of
        true -> ("direct stack spill [" ++ al_str(Off) ++ ".." ++ al_str(al_wrap((Off + W))) ++ ") overlaps l.alloca area below " ++ al_str(Altop) ++ " (fail closed)");
        false -> nil
    end.

%% Level B x86-64 MIR transfer for opcodes 54 (`rep movsb`), 55 (`rep movsq`), and 73 (`lock xchg [b+disp], r`).
% -spec xcb_step_zc_ops(xai_cfg_map(), any(), any(), integer()) -> any().
xcb_step_zc_ops(C, St, Ins, Idx) ->
    Op = al_nth(0, Ins),
    Al = xav_list_len(Ins),
    case ((Op =:= 54) orelse (Op =:= 55)) of
        true -> case (not (Al =:= 1)) of
            true -> {values, xct_viol(C, (xcb_where(C, Idx) ++ ": malformed rep movs arity (fail closed)")), St, 3, nil};
            false ->
                Dv = xcb_reg(St, 7),
                Sv = xcb_reg(St, 6),
                Cv = xcb_reg(St, 1),
                Step = case (Op =:= 55) of
                    true -> 8;
                    false -> 1
                end,
                Nbytes = case (al_truthy(xct_known_p(Cv)) andalso (xct_ko(Cv) >= 0) andalso (xct_ko(Cv) =< 67108864)) of
                    true -> al_wrap((xct_ko(Cv) * Step));
                    false -> case (al_truthy(xct_nn(Cv)) andalso is_number(xct_max_of(Cv)) andalso (xct_max_of(Cv) =< 67108864)) of
                        true -> al_wrap((xct_max_of(Cv) * Step));
                        false -> nil
                    end
                end,
                Where = xcb_where(C, Idx),
                C1 = xct_need_pub(
                    xct_need_pub(
                        xct_need_pub(C, Dv, "destination pointer in rep movs", Where),
                        Sv,
                        "source pointer in rep movs",
                        Where
                    ),
                    Cv,
                    "count in rep movs",
                    Where
                ),
                TcHit = case xca_tc_p(Dv) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xca_tc_p(Sv)
                end,
                DAe = xct_zc_buf_alloca_err(C1, Dv, Nbytes, "destination", "rep movs"),
                SAe = xct_zc_buf_alloca_err(C1, Sv, Nbytes, "source", "rep movs"),
                C2 = case al_truthy(TcHit) of
                    true -> xct_viol(C1, (Where ++ ": rep movs through TCB pointer (fail closed)"));
                    false -> case (not al_null(xct_so(Dv))) of
                        true -> xct_viol(C1, (Where ++ ": rep movs into unpartitioned stack frame (fail closed)"));
                        false -> case (not al_null(xct_so(Sv))) of
                            true -> xct_viol(C1, (Where ++ ": rep movs from unpartitioned stack frame (fail closed)"));
                            false -> case (not (DAe =:= nil orelse DAe =:= [])) of
                                true -> xct_viol(C1, (Where ++ ": " ++ DAe));
                                false -> case (not (SAe =:= nil orelse SAe =:= [])) of
                                    true -> xct_viol(C1, (Where ++ ": " ++ SAe));
                                    false -> C1
                                end
                            end
                        end
                    end
                end,
                {values, Rs0, _Rfx} = xct_rg_read_loop(
                    C2,
                    case (SAe =:= nil orelse SAe =:= []) of
                        true -> xct_base_ids(Sv);
                        false -> xcb_alloca_all_ids(C2, xct_base_ids(Sv))
                    end,
                    nil,
                    nil,
                    true
                ),
                Rs = case Rs0 of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        case (not (SAe =:= nil orelse SAe =:= [])) of true -> xcb_any_stack_sec_p(St); false -> nil end
                end,
                Dids0 = xct_base_ids(Dv),
                UnkD = case TcHit of
                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                    _ ->
                        case (not (DAe =:= nil orelse DAe =:= [])) of
                            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                            _ ->
                                xav_list_any_p(fun(Id) -> (Id =:= "unk") end, Dids0)
                        end
                end,
                Dids = case (not (DAe =:= nil orelse DAe =:= [])) of
                    true -> al_cons("unk", xcb_alloca_all_ids(C2, Dids0));
                    false -> case al_truthy(TcHit) of
                        true -> al_cons("unk", Dids0);
                        false -> Dids0
                    end
                end,
                C3 = xct_rg_write_loop(C2, Dids, nil, Rs, nil),
                Ndv = xct_mk(xct_s(Dv), 0, 0, nil, nil, xct_mem_rs(Dv), nil),
                Nsv = xct_mk(xct_s(Sv), 0, 0, nil, nil, xct_mem_rs(Sv), nil),
                St1 = xcb_set(xcb_set(xcb_set(St, 1, xct_const(0)), 7, Ndv), 6, Nsv),
                case al_truthy(UnkD) of
                    true ->
                        {values, C4, St4} = xcb_unk_store(C3, St1, xct_mk(Rs, 0, 0, nil, nil, xct_unk_rs(), nil)),
                        {values, C4, St4, 0, nil};
                    false -> {values, C3, St1, 0, nil}
                end
        end;
        false -> case (Op =:= 73) of
            true -> case (not ((Al =:= 4) andalso
                al_truthy(xav_reg_ok_p(al_nth(1, Ins))) andalso
                al_truthy(xav_i32_ok_p(al_nth(2, Ins))) andalso
                al_truthy(xav_reg_ok_p(al_nth(3, Ins))))) of
                true -> {values, xct_viol(C, (xcb_where(C, Idx) ++ ": invalid operand in lock xchg (fail closed)")), St, 3, nil};
                false ->
                    B = al_nth(1, Ins),
                    Disp = al_nth(2, Ins),
                    R = al_nth(3, Ins),
                    {values, C1_1, Old} = xcb_load(C, St, B, -1, Disp, 8, nil, Idx),
                    {values, C2_1, St2} = xcb_store(C1_1, St, B, -1, Disp, 8, xcb_reg(St, R), Idx),
                    {values, C2_1, xcb_set_vn(St2, R, Old, xcb_fresh(Idx)), 0, nil}
            end;
            false -> {values, xct_viol(C, (xcb_where(C, Idx) ++ ": unmodeled MIR opcode " ++ al_str(Op) ++ " (fail closed)")), St, 3, nil}
        end
    end.

%% Level B external C probe call (`getenv`, `getauxval`) in `--ct-rt` mode only (x86-64 / AArch64): `(values c st-or-nil)`.
% -spec xcb_rt_ext_call(xai_cfg_map(), any(), string(), integer(), boolean()) -> any().
xcb_rt_ext_call(C, St, Name, Idx, A64P) ->
    Where = xcb_where(C, Idx),
    Args = case al_truthy(A64P) of
        true -> xca_arg_avs(St);
        false -> xcb_arg_avs(St)
    end,
    {values, C2, R, Handled} = xct_rt_ext_probe_apply(C, Name, Args, Where),
    case (not al_truthy(Handled)) of
        true -> {values, C2, nil};
        false -> case al_truthy(A64P) of
            true -> {values, C2, xcb_drop_sv(
    xcb_kill_below_sp(
        xcb_drop_tc_words(xcb_set_flags(xcb_set(xcb_set(xca_clobber(St, 0), 0, R), 30, xct_pub()), true, nil)),
        xca_sp(St)
    )
)};
            false -> St2 = xcb_clobber(xcb_clobber(xcb_drop_tc_words(St), 4039, 0, 0), 65535, 16, 0),
            {values, C2, xcb_drop_sv(xcb_kill_below_sp(xcb_set_flags(xcb_set(St2, 0, R), true, nil), xcb_sp(St2)))}
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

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

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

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

