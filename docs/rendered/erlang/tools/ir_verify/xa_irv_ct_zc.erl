% [Alien pure view (erlang) | 148 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xct_entry_c_struct/3, xct_span_entry_p/1, xct_parse_span_cap/3, xct_span_ovr_ok_p/2, xct_span_bind_err/4, xct_and_raw/3, xct_data_unattr/1, xcb_gptr_av/1, xct_hconst_str_p/2, xct_entry_args_zc/7, xct_precompute_rec_fns/2, xcb_precompute_rec_fns/2, xcb_mir_air_tag/1, xcb_gen_mir_lbl_p/1, xcb_exact_lbl_ok_p/2, xcb_mir_air_fn/5, xcb_mir_bind_prio/5, xcb_resolve_mir_lbl/5, xcb_pick_mir_lbl/8, xcb_mir_pos_order_ok_p/3, xcb_mir_all_untagged_in_fns_p/2, xcb_mir_has_untagged_gen_p/1, xcb_mir_put_name/6, xct_fn_rec_p/2, xct_alloca_rec_p/2, xct_rec_mark/2, xct_eval_alloca/3, xct_rt_hw_leaf_kind_p/1, xct_alloca_access_check/9, xct_di_inter/2, xct_di_union/2, xct_di_only/1, xct_refine_u_facts/4, xct_ret_diz_facts/2, xct_resolve_diz_au/3, xct_apply_call_sum/3, xct_fld_load_di/5, xct_po_join/2, xct_po_sum/2, xct_po_add/2, xct_po_addsub/3, xct_di_ser/1, xcb_di/1, xcb_diz/1, xcb_set_di/2, xcb_join_diz/2, xcb_mark_di/5, xcb_di_drop_pfx/2, xcb_regs_drop_di_pfx/2, xcb_record_au_di/5, xcb_call_loc0/7, xcb_a64_lr_reg_p/1, xcb_a64_mark_lr_slot/1, xcb_a64_lr_saved_p/3, xcb_restore_a64_lr/5, xct_zc_rawbuf_ptr_p/2, xcb_zc_ffi_out_has_tc_p/2, xcb_rt_write_av/2, xcb_rt_zc_ffi_unk_write/5, xcb_zc_ffi_disjoint_p/3, xcb_mnames_has_val_p/2, xcb_apply_diz/3, xct_eval_vload/3, xct_eval_vstore/2, xct_rt_ext_probe_apply/4, xct_eval_ext_raw/3, xct_zc_buf_alloca_err/5, xct_rt_zc_ecb_hw/4, xct_rt_zc_aead_hw/5, xct_rt_zc_shani/4, xct_rt_cc_stream/6, xct_rt_zc_cc_hw/5, xct_rt_zc_kind_p/1, xct_rt_apply_zc/6, xct_rt_air_arity_err/2, xct_rt_zc_ffi/4, xct_rt_hkdf/5, xct_rt_sslot_ecb/5, xct_rt_sslot_ecb_into/5, xct_rt_sslot_ecb_word/4, xcb_rt_extra_arg_n/2, xcb_rt_load_extra/6, xcb_build_alloca_map/4, xcb_try_alloca_mat/3, xcb_alloca_access_check/9, xcb_alloca_all_ids/2, xcb_any_stack_sec_p/1, xcb_alloca_spill_err/3, xcb_step_zc_ops/4, xcb_rt_ext_call/5]).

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

%% True when an override map entry is an explicit borrowed-span declaration `('span kind cap)` or `('fspan kind sz)`.
% -spec xct_span_entry_p(any()) -> boolean().
xct_span_entry_p(V) ->
    ((is_list(V) andalso V =/= []) andalso ((al_car(V) =:= span) orelse (al_car(V) =:= fspan))).

%% Parse `<p|P>=<cap-idx>` or `<p|P>@<min-bytes>` at offset `i` of spec string `s` for pointer index `acc`:
%% returns `(cons ('span kind cap) next)`, `(cons ('fspan kind sz) next)`, or `'bad`.
% -spec xct_parse_span_cap(string(), integer(), integer()) -> any().
xct_parse_span_cap(S, I, Acc) ->
    K = xct_suffix_kind(al_at(S, I)),
    Sep = al_at(S, al_wrap((I + 1))),
    E = xct_digits_end(S, al_wrap((I + 2))),
    Nd = al_wrap((E - al_wrap((I + 2)))),
    case ((not is_list(K)) orelse (Nd =< 0) orelse (not ((E =:= al_len(S)) orelse (al_at(S, E) =:= 44)))) of
        true -> bad;
        false -> case (Sep =:= 61) of
            true -> case (Nd > 6) of
                true -> bad;
                false ->
                    Cap = xct_digits_val(S, al_wrap((I + 2)), E, 0),
                    case (Cap =:= Acc) of
                        true -> bad;
                        false -> al_cons([span, K, Cap], E)
                    end
            end;
            false -> case (Sep =:= 64) of
                true -> case (Nd > 10) of
                    true -> bad;
                    false ->
                        Sz = xct_digits_val(S, al_wrap((I + 2)), E, 0),
                        case ((Sz > 0) andalso (Sz =< 1073741824)) of
                            true -> al_cons([fspan, K, Sz], E);
                            false -> bad
                        end
                end;
                false -> bad
            end
        end
    end.

%% Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`,
%% and each `('fspan kind sz)` byte capacity must be in `1..1073741824`.
% -spec xct_span_ovr_ok_p(list(), xct_amap()) -> boolean().
xct_span_ovr_ok_p(Idxs, Ovr) ->
    al_car(xav_list_fold(
    fun(St, K) -> case (not al_truthy(al_car(St))) of
            true -> St;
            false ->
                V = maps:get(K, Ovr, nil),
                case ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= span)) of
                    true -> Cap = al_nth(2, V),
                    case ((Cap =:= K) orelse
                        maps:is_key(Cap, al_cdr(St)) orelse
                        maps:is_key(Cap, Ovr) orelse
                        al_truthy(xav_list_any_p(fun(J) -> (J =:= Cap) end, Idxs))) of
                        true -> al_cons(nil, al_cdr(St));
                        false -> al_cons(true, al_put(al_cdr(St), Cap, true))
                    end;
                    false -> case ((is_list(V) andalso V =/= []) andalso (al_car(V) =:= fspan)) of
                        true -> case (al_truthy(fixnump(al_nth(2, V))) andalso
                            (al_nth(2, V) > 0) andalso
                            (al_nth(2, V) =< 1073741824)) of
                            true -> St;
                            false -> al_cons(nil, al_cdr(St))
                        end;
                        false -> St
                    end
                end
        end end,
    al_cons(true, #{}),
    maps:keys(Ovr)
)).

%% Validate every explicit `('span kind cap)` and `('fspan kind sz)` declaration against parameter `kinds`, `idxs`, and `ovr`.
%% Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-boxed/non-fixnum binding, or nil.
% -spec xct_span_bind_err(string(), xai_str_list(), list(), xct_amap()) -> string() | nil.
xct_span_bind_err(Name, Kinds, Idxs, Ovr) ->
    N = xav_list_len(Kinds),
    al_car(xav_list_fold(
    fun(St, I) -> case (not al_null(al_car(St))) of
            true -> St;
            false ->
                Oi = maps:get(I, Ovr, nil),
                case ((is_list(Oi) andalso Oi =/= []) andalso (al_car(Oi) =:= fspan)) of
                    true -> Sz = al_nth(2, Oi),
                    Ki = case ((I >= 0) andalso (I < N)) of
                        true -> al_nth(I, Kinds);
                        false -> ""
                    end,
                    Err = case ((I < 0) orelse (I >= N)) of
                        true -> (Name ++ ": invalid borrowed-span pointer index " ++ al_str(I) ++ " out of range (arity " ++ al_str(N) ++ ")");
                        false -> case ((not al_truthy(fixnump(Sz))) orelse (Sz =< 0) orelse (Sz > 1073741824)) of
                            true -> (Name ++ ": invalid fixed context capacity " ++ al_str(Sz) ++ " on parameter " ++ al_str(I));
                            false -> case (not ((Ki =:= "fix") orelse (Ki =:= "val"))) of
                                true -> (Name ++ ": invalid borrowed-span pointer parameter " ++ al_str(I) ++ " (expected boxed fix/val, got " ++ Ki ++ ")");
                                false -> nil
                            end
                        end
                    end,
                    case (Err =:= nil orelse Err =:= []) of
                        true -> St;
                        false -> al_cons(Err, al_cdr(St))
                    end;
                    false -> case ((is_list(Oi) andalso Oi =/= []) andalso (al_car(Oi) =:= span)) of
                        true -> Cap = al_nth(2, Oi),
                        Ki_1 = case ((I >= 0) andalso (I < N)) of
                            true -> al_nth(I, Kinds);
                            false -> ""
                        end,
                        Kc = case ((Cap >= 0) andalso (Cap < N)) of
                            true -> al_nth(Cap, Kinds);
                            false -> ""
                        end,
                        Err_1 = case ((I < 0) orelse (I >= N)) of
                            true -> (Name ++ ": invalid borrowed-span pointer index " ++ al_str(I) ++ " out of range (arity " ++ al_str(N) ++ ")");
                            false -> case ((Cap < 0) orelse (Cap >= N)) of
                                true -> (Name ++ ": invalid borrowed-span capacity index " ++ al_str(Cap) ++ " out of range (arity " ++ al_str(N) ++ ")");
                                false -> case (Cap =:= I) of
                                    true -> (Name ++ ": invalid borrowed-span self-capacity on parameter " ++ al_str(I));
                                    false -> case maps:is_key(Cap, al_cdr(St)) of
                                        true -> (Name ++ ": duplicate borrowed-span capacity parameter " ++ al_str(Cap));
                                        false -> case (maps:is_key(Cap, Ovr) orelse al_truthy(xav_list_any_p(fun(J) -> (J =:= Cap) end, Idxs))) of
                                            true -> (Name ++ ": invalid borrowed-span capacity parameter " ++ al_str(Cap) ++ " is secret or overridden");
                                            false -> case (not ((Ki_1 =:= "fix") orelse (Ki_1 =:= "val"))) of
                                                true -> (Name ++ ": invalid borrowed-span pointer parameter " ++ al_str(I) ++ " (expected boxed fix/val, got " ++ Ki_1 ++ ")");
                                                false -> case (not (Kc =:= "fix")) of
                                                    true -> (Name ++ ": invalid borrowed-span capacity parameter " ++ al_str(Cap) ++ " (expected boxed fixnum, got " ++ Kc ++ ")");
                                                    false -> nil
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end,
                        case (Err_1 =:= nil orelse Err_1 =:= []) of
                            true -> al_cons(nil, al_put(al_cdr(St), Cap, true));
                            false -> al_cons(Err_1, al_cdr(St))
                        end;
                        false -> St
                    end
                end
        end end,
    al_cons(nil, #{}),
    maps:keys(Ovr)
)).

%% Shared bitwise-and core: preserves pointer region attribution only when `keep-ptr` holds (exact `-8` untagging);
%% every other pointer-derived mask marks the result unattributed (`"unk"` in `rs`, `po = nil`).
% -spec xct_and_raw(any(), any(), boolean()) -> any().
xct_and_raw(A, B, KeepPtr) ->
    Hz = case xct_hz(A) of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> xct_hz(B) end,
    Nfx = case case al_truthy(xct_nn(A)) of true -> xct_fx(A); false -> nil end of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case al_truthy(xct_nn(B)) of true -> xct_fx(B); false -> nil end
    end,
    Rs0 = xct_rs_union(xct_mem_rs(A), xct_mem_rs(B)),
    Rs = case ((Rs0 =:= nil orelse Rs0 =:= []) orelse al_truthy(KeepPtr)) of
        true -> Rs0;
        false -> xct_rs_add_unk(Rs0)
    end,
    R = xct_mk(
        case xct_s(A) of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> xct_s(B) end,
        (xct_kz(A) bor xct_kz(B)),
        (xct_ko(A) band xct_ko(B)),
        Hz,
        case Hz of
            AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
            _ ->
                case Nfx of
                    AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                    _ ->
                        case al_truthy(xct_fx(A)) of true -> xct_fx(B); false -> nil end
                end
        end,
        Rs,
        nil
    ),
    R1 = case (al_truthy(xct_nn(A)) orelse al_truthy(xct_nn(B))) of
        true -> xct_with_nn(R);
        false -> R
    end,
    Ua = case (al_truthy(xct_nn(A)) andalso al_truthy(xct_scalar_p(A)) andalso al_truthy(xct_scalar_p(B))) of
        true -> xct_uub(A);
        false -> nil
    end,
    Ub = case (al_truthy(xct_nn(B)) andalso al_truthy(xct_scalar_p(A)) andalso al_truthy(xct_scalar_p(B))) of
        true -> xct_uub(B);
        false -> nil
    end,
    U = case (is_number(Ua) andalso is_number(Ub)) of
        true -> case (Ua < Ub) of
            true -> Ua;
            false -> Ub
        end;
        false -> case is_number(Ua) of
            true -> Ua;
            false -> case is_number(Ub) of
                true -> Ub;
                false -> nil
            end
        end
    end,
    case (is_number(U) andalso (not al_truthy(xct_known_p(R1)))) of
        true -> al_put(R1, 12, U);
        false -> R1
    end.

%% Data-dependent scalar result whose pointer provenance is invalidated (`"unk"` added to any non-empty region set).
% -spec xct_data_unattr(list()) -> any().
xct_data_unattr(Avs) ->
    R = xct_data(Avs),
    Rs = xct_rs(R),
    case (Rs =:= nil orelse Rs =:= []) of
        true -> R;
        false -> xct_with_rs(R, xct_rs_add_unk(Rs), nil)
    end.

%% Global address pointer for MIR `lea`/`adr-lbl`: string literals (`xstr_*`) start at byte offset 0 so `+ 2` yields `po = 2`.
xcb_gptr_av(Lbl) ->
    P = xct_ptr_av(("g:" ++ al_str(Lbl)), "obj"),
    case (is_list(Lbl) andalso al_truthy(xav_str_starts_with_p(Lbl, "xstr_"))) of
        true -> xct_with_po(P, 0);
        false -> P
    end.

%% True when an `h.const` form is an explicit string literal or a `(data ...)` reference carrying `(facts (kind string))`.
% -spec xct_hconst_str_p(any(), any()) -> boolean().
xct_hconst_str_p(X, Cls) ->
    case ((is_list(X) andalso X =/= []) andalso (xav_air_id(al_car(X)) =:= "str")) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of
                true ->
                    case (xav_air_id(al_car(X)) =:= "data") of
                        true ->
                            case (is_list(Cls) andalso Cls =/= []) of
                                true ->
                                    xav_list_any_p(
                                        fun(Cl) -> case (is_list(Cl) andalso Cl =/= []) of
                                                true ->
                                                    case (xav_air_id(al_car(Cl)) =:= "facts") of
                                                        true ->
                                                            xct_facts_kind_p(al_cdr(Cl), "string");
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end end,
                                        Cls
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Build `(vec ptr-ok cap->pid fspan-ok)` maps from explicit `('span kind cap)` and `('fspan kind sz)` preconditions.
% local
% -spec xct_span_bind_maps(xai_str_list(), list(), xct_amap()) -> any().
xct_span_bind_maps(Kinds, Idxs, Ovr) ->
    N = xav_list_len(Kinds),
    xav_list_fold(
        fun(St, I) -> Oi = maps:get(I, Ovr, nil),
            case ((is_list(Oi) andalso Oi =/= []) andalso (al_car(Oi) =:= span)) of
                true -> Cap = al_nth(2, Oi),
                Ki = case ((I >= 0) andalso (I < N)) of
                    true -> al_nth(I, Kinds);
                    false -> ""
                end,
                Kc = case ((Cap >= 0) andalso (Cap < N)) of
                    true -> al_nth(Cap, Kinds);
                    false -> ""
                end,
                Ok = (((Ki =:= "fix") orelse (Ki =:= "val")) andalso
                    (Kc =:= "fix") andalso
                    (not maps:is_key(Cap, Ovr)) andalso
                    (not al_truthy(xav_list_any_p(fun(J) -> (J =:= Cap) end, Idxs)))),
                case al_truthy(Ok) of
                    true ->
                        al_vec([
                            al_put(al_at(St, 0), I, true),
                            al_put(al_at(St, 1), Cap, ("arg" ++ al_str(I))),
                            al_at(St, 2)
                        ]);
                    false -> St
                end;
                false -> case ((is_list(Oi) andalso Oi =/= []) andalso (al_car(Oi) =:= fspan)) of
                    true -> Sz = al_nth(2, Oi),
                    Ki_1 = case ((I >= 0) andalso (I < N)) of
                        true -> al_nth(I, Kinds);
                        false -> ""
                    end,
                    case (((Ki_1 =:= "fix") orelse (Ki_1 =:= "val")) andalso
                        al_truthy(fixnump(Sz)) andalso
                        (Sz > 0) andalso
                        (Sz =< 1073741824)) of
                        true -> al_vec([al_at(St, 0), al_at(St, 1), al_put(al_at(St, 2), I, Sz)]);
                        false -> St
                    end;
                    false -> St
                end
            end end,
        al_vec([#{}, #{}, #{}]),
        maps:keys(Ovr)
    ).

%% Build entry argument values, stamping `"p:arg<i>"`/`"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>` preconditions
%% and `"ctx:arg<i>:<sz>"` ONLY for validated boxed `p@<sz>`/`P@<sz>` fixed-capacity context preconditions.
% -spec xct_entry_args_zc(xai_cfg_map(), xai_str_list(), integer(), list(), xct_amap(), any(), list()) -> any().
xct_entry_args_zc(C, Kinds, I, Idxs, Ovr, PrevId, Acc) ->
    Bm = case (PrevId =:= nil orelse PrevId =:= []) of
        true -> xct_span_bind_maps(Kinds, Idxs, Ovr);
        false -> PrevId
    end,
    xct_entry_args_zc_loop(C, Kinds, I, Idxs, Ovr, al_at(Bm, 0), al_at(Bm, 1), al_at(Bm, 2), Acc).

%% Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p, fpok)` borrowed-span bindings.
% local
% -spec xct_entry_args_zc_loop(xai_cfg_map(), xai_str_list(), integer(), list(), xct_amap(), xct_amap(), xct_amap(), xct_amap(), list()) -> any().
xct_entry_args_zc_loop(C, Kinds, I, Idxs, Ovr, Pok, C2p, Fpok, Acc) ->
    case (Kinds =:= nil orelse Kinds =:= []) of
        true -> {values, C, lists:reverse(Acc)};
        false ->
            Ki = al_car(Kinds),
            Oi = maps:get(I, Ovr, nil),
            SpanP = ((is_list(Oi) andalso Oi =/= []) andalso (al_car(Oi) =:= span)),
            FspanP = ((is_list(Oi) andalso Oi =/= []) andalso (al_car(Oi) =:= fspan)),
            K = case (al_truthy(SpanP) orelse al_truthy(FspanP)) of
                true -> al_nth(1, Oi);
                false -> case (Oi =:= nil orelse Oi =:= []) of
                    true -> Ki;
                    false -> Oi
                end
            end,
            Sec = xav_list_any_p(fun(J) -> (J =:= I) end, Idxs),
            {values, C2, Av0} = xct_entry_arg(C, K, I, Sec),
            Av = case (al_truthy(SpanP) andalso maps:is_key(I, Pok)) of
                true -> al_put(Av0, 13, ("p:arg" ++ al_str(I)));
                false -> case (al_truthy(FspanP) andalso maps:is_key(I, Fpok)) of
                    true -> al_put(Av0, 13, ("ctx:arg" ++ al_str(I) ++ ":" ++ al_str(maps:get(I, Fpok, nil))));
                    false -> case maps:is_key(I, C2p) of
                        true -> al_put(Av0, 13, ("c:" ++ maps:get(I, C2p, nil)));
                        false -> Av0
                    end
                end
            end,
            xct_entry_args_zc_loop(
                C2,
                al_cdr(Kinds),
                al_wrap((I + 1)),
                Idxs,
                Ovr,
                Pok,
                C2p,
                Fpok,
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
%% `(air-fn NAME)` tags when AIR-L is present, and consults validated `mnames[lbl]` when selecting a raw MIR label.
% -spec xcb_mir_air_fn(xai_cfg_map(), xai_cfg_map(), any(), any(), string()) -> any().
xcb_mir_air_fn(Fns, Mnames, ByAir, Fe, Lbl) ->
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
            false -> Mair = maps:get(Lbl, Mnames, nil),
            case (is_list(Mair) andalso maps:is_key(Mair, Fns)) of
                true -> {values, maps:get(Mair, Fns, nil), nil};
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

%% Pick the unique MIR label for `want`/`by-air`: an AIR request (`by-air` non-nil) requires a priority >= 1 match
%% from `xcb-resolve-mir-lbl` (never falling back to a priority-0 raw MIR label under an AIR signature; if `want`
%% carries an explicit conflicting/unresolved `(air-fn ...)` tag, surface its exact tag error with `lbl = nil`).
% -spec xcb_pick_mir_lbl(xai_cfg_map(), xai_cfg_map(), xai_cfg_map(), list(), any(), string(), boolean(), boolean()) -> any().
xcb_pick_mir_lbl(Fns, Mfns, Mnames, Labels, ByAir, Want, ExactP, AllInFns) ->
    case (not (ByAir =:= nil orelse ByAir =:= [])) of
        true -> {values, Rl, Re} = xcb_resolve_mir_lbl(Mfns, Mnames, Labels, ByAir, AllInFns),
        case (not (Re =:= nil orelse Re =:= [])) of
            true -> {values, nil, Re};
            false -> case (not (Rl =:= nil orelse Rl =:= [])) of
                true -> {values, Rl, nil};
                false -> case ((not al_truthy(ExactP)) andalso maps:is_key(Want, Mfns)) of
                    true -> Anm = xcb_mir_air_tag(maps:get(Want, Mfns, nil)),
                    case is_list(Anm) of
                        true ->
                            {values, nil, case (not maps:is_key(Anm, Fns)) of
    true -> (Want ++ ": MIR air-fn tag '" ++ Anm ++ "' names absent AIR-L function");
    false -> (Want ++ ": MIR air-fn tag '" ++ Anm ++ "' disagrees with AIR function '" ++ ByAir ++ "'")
end};
                        false -> {values, nil, nil}
                    end;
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

%% Tail helper for `xcb-mir-pos-order-ok-p`: checks equal length, no contradicting `(air-fn NAME)` tag, no untagged
%% `fns` label contradicting its positional `lnames` entry, and strictly increasing IDs across untagged `xfn_<digits>` labels.
% local
% -spec xcb_mir_pos_order_loop(list(), list(), xai_cfg_map(), integer()) -> boolean().
xcb_mir_pos_order_loop(Mir, Lnames, Fns, PrevId) ->
    case ((Mir =:= nil orelse Mir =:= []) andalso (Lnames =:= nil orelse Lnames =:= [])) of
        true -> true;
        false -> case ((Mir =:= nil orelse Mir =:= []) orelse (Lnames =:= nil orelse Lnames =:= [])) of
            true -> nil;
            false -> E = al_car(Mir),
            Tag = xcb_mir_air_tag(E),
            Lbl = case (is_list(E) andalso E =/= []) of
                true -> al_nth(0, E);
                false -> nil
            end,
            case (is_list(Tag) andalso (not (Tag =:= al_car(Lnames)))) of
                true -> nil;
                false -> case ((Tag =:= nil orelse Tag =:= []) andalso
                    is_list(Lbl) andalso
                    maps:is_key(Lbl, Fns) andalso
                    (not (Lbl =:= al_car(Lnames)))) of
                    true -> nil;
                    false -> case ((Tag =:= nil orelse Tag =:= []) andalso is_list(Lbl) andalso al_truthy(xcb_gen_mir_lbl_p(Lbl))) of
                        true -> Id = xcb_digits(al_sub(Lbl, 4, al_len(Lbl)), 0, 0),
                        case (is_number(Id) andalso (Id > PrevId)) of
                            true -> xcb_mir_pos_order_loop(al_cdr(Mir), al_cdr(Lnames), Fns, Id);
                            false -> nil
                        end;
                        false -> xcb_mir_pos_order_loop(al_cdr(Mir), al_cdr(Lnames), Fns, PrevId)
                    end
                end
            end
        end
    end.

%% True when `mir` and `lnames` have equal length, no explicit `(air-fn NAME)` tag or untagged `fns` label contradicts
%% its positional `lnames` entry, and untagged generated `xfn_<digits>` labels are strictly increasing.
% -spec xcb_mir_pos_order_ok_p(list(), list(), xai_cfg_map()) -> boolean().
xcb_mir_pos_order_ok_p(Mir, Lnames, Fns) ->
    xcb_mir_pos_order_loop(Mir, Lnames, Fns, -1).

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

%% True when `mir` contains any untagged compiler-generated numbered label `xfn_<digits>`.
% -spec xcb_mir_has_untagged_gen_p(list()) -> boolean().
xcb_mir_has_untagged_gen_p(Mir) ->
    case (Mir =:= nil orelse Mir =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            E = al_car(Mir),
            Lbl = case (is_list(E) andalso E =/= []) of
                true -> al_nth(0, E);
                false -> nil
            end,
            case is_list(Lbl) of
                true ->
                    case al_null(xcb_mir_air_tag(E)) of true -> xcb_gen_mir_lbl_p(Lbl); false -> nil end;
                false -> nil
            end
        end) of
            true -> true;
            false -> xcb_mir_has_untagged_gen_p(al_cdr(Mir))
        end
    end.

%% Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
%% (`all-in-fns` with positional order, or non-`xfn_<digits>` label in a purely symbolic untagged dump), else positional `lnames`.
% -spec xcb_mir_put_name(xai_cfg_map(), string(), any(), xai_cfg_map(), list(), boolean()) -> xai_cfg_map().
xcb_mir_put_name(Nm, Lbl, Fe, Fns, Lnames, AllInFns) ->
    Tag = xcb_mir_air_tag(Fe),
    case is_list(Tag) of
        true -> al_put(Nm, Lbl, Tag);
        false -> case (al_truthy(AllInFns) andalso
            maps:is_key(Lbl, Fns) andalso
            ((is_list(Lnames) andalso Lnames =/= []) orelse (not al_truthy(xcb_gen_mir_lbl_p(Lbl))))) of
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
            (Kind =:= "zc-cc-blk-hw") orelse
            (Kind =:= "zc-cc-xor-hw") orelse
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
                            Nu = xct_uub(Nv0),
                            Nv = case (is_number(Nu) andalso (Nu =< 65536)) of
                                true -> al_put(al_put(xct_with_nn(Nv0), 3, true), 4, true);
                                false -> case (is_number(Nu) andalso (Nu =< 2147483649)) of
                                    true -> al_put(xct_with_nn(Nv0), 4, true);
                                    false -> Nv0
                                end
                            end,
                            xct_refine_u_facts(al_cdr(Ks), N, Vn, Nv);
                        false -> xct_refine_u_facts(al_cdr(Ks), N, Vn, V)
                    end;
                false -> xct_refine_u_facts(al_cdr(Ks), N, Vn, V)
            end
    end.

%% True when no terminator in parsed AIR-L function `pf` targets its entry block (entry parameters are immutable).
% local
% -spec xct_entry_untargeted_p(any()) -> boolean().
xct_entry_untargeted_p(Pf) ->
    Bs = al_at(Pf, 2),
    Ename = al_at(al_car(Bs), 0),
    xav_list_all_p(
        fun(B) -> Tm = al_at(B, 3),
            Op = al_nth(1, Tm),
            Args = al_nth(2, Tm),
            case (Op =:= "jump") of
                true -> (not (xav_air_id(al_car(Args)) =:= Ename));
                false -> case (Op =:= "br") of
                    true -> {values, O1, R1, _E1} = xav_air_parse_blk_ref(al_nth(1, Args)),
                    {values, O2, R2, _E2} = xav_air_parse_blk_ref(al_nth(2, Args)),
                    case al_truthy(O1) of
                        true ->
                            case al_truthy(O2) of
                                true ->
                                    ((not (al_car(R1) =:= Ename)) andalso (not (al_car(R2) =:= Ename)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                    false -> case (Op =:= "switch") of
                        true -> {values, Ok, Tgts, _Vs, _E} = xav_air_term_info(Tm),
                        case al_truthy(Ok) of
                            true ->
                                xav_list_all_p(fun(Tg) -> (not (al_car(Tg) =:= Ename)) end, Tgts);
                            false -> nil
                        end;
                        false -> true
                    end
                end
            end end,
        Bs
    ).

%% Augment `ret == 0` definite-init map `di` with proven entry-parameter upper bounds `"au:<idx>:<U>"` for Level A.
% -spec xct_ret_diz_facts(xai_cfg_map(), xct_amap()) -> xct_amap().
xct_ret_diz_facts(C, Di) ->
    Pf = maps:get("pf", C, nil),
    Fks = case (Pf =:= nil orelse Pf =:= []) of
        true -> nil;
        false -> maps:keys(maps:get("facts", C, nil))
    end,
    case ((Pf =:= nil orelse Pf =:= []) orelse
        (not al_truthy(xav_list_any_p(fun(K) -> xav_str_starts_with_p(K, "u:") end, Fks))) orelse
        (not al_truthy(xct_entry_untargeted_p(Pf)))) of
        true -> Di;
        false -> xct_ret_diz_au_loop(C, al_at(al_car(al_at(Pf, 2)), 1), 0, Fks, Di)
    end.

%% Scan entry parameters `ps` at `ret == 0` recording all proven `"au:<j>:<U>"` bounds into `acc`.
% local
% -spec xct_ret_diz_au_loop(xai_cfg_map(), list(), integer(), xai_str_list(), xct_amap()) -> xct_amap().
xct_ret_diz_au_loop(C, Ps, J, Fks, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false ->
            Pn = al_str(al_car(Ps)),
            Pv = xct_tag0_refine(C, Pn, maps:get(Pn, maps:get("vals", C, nil), nil)),
            case ((not (Pv =:= nil orelse Pv =:= [])) andalso
                (not al_truthy(xct_s(Pv))) andalso
                al_truthy(xct_scalar_p(Pv)) andalso
                al_truthy(xct_nn(Pv))) of
                true ->
                    U = xct_uub_of(Pv),
                    A1 = case (is_number(U) andalso (U > 0) andalso (U =< 2147483649)) of
                        true -> al_put(Acc, ("au:" ++ al_str(J) ++ ":" ++ al_str(U)), true);
                        false -> Acc
                    end,
                    A2 = xav_list_fold(
                        fun(M, Fk) -> case al_truthy(xav_str_starts_with_p(Fk, "u:")) of
                                true ->
                                    C2 = string_find(Fk, ":", 2),
                                    case ((C2 > 2) andalso (al_sub(Fk, al_wrap((C2 + 1)), al_len(Fk)) =:= Pn)) of
                                        true -> al_put(M, ("au:" ++ al_str(J) ++ ":" ++ al_sub(Fk, 2, C2)), true);
                                        false -> M
                                    end;
                                false -> M
                            end end,
                        A1,
                        Fks
                    ),
                    xct_ret_diz_au_loop(C, al_cdr(Ps), al_wrap((J + 1)), Fks, A2);
                false -> xct_ret_diz_au_loop(C, al_cdr(Ps), al_wrap((J + 1)), Fks, Acc)
            end
    end.

%% Translate callee `"au:<j>:<U>"` keys in `cdefs["diz:<dst>"]` into caller `"<arg>"` + `"u:<U>:<arg>"` facts.
% -spec xct_resolve_diz_au(xai_cfg_map(), string(), list()) -> xai_cfg_map().
xct_resolve_diz_au(C, Dst, ArgExprs) ->
    Dk = ("diz:" ++ Dst),
    M = case (al_len(Dst) > 0) of
        true -> maps:get(Dk, maps:get("cdefs", C, nil), nil);
        false -> nil
    end,
    case (not is_map(M)) of
        true -> C;
        false ->
            M2 = xav_list_fold(
                fun(Acc, K) -> case (not al_truthy(xav_str_starts_with_p(K, "au:"))) of
                        true -> al_put(Acc, K, true);
                        false ->
                            C2 = string_find(K, ":", 3),
                            J = case (C2 > 3) of
                                true -> xcb_digits(al_sub(K, 3, C2), 0, 0);
                                false -> nil
                            end,
                            Us = case (C2 > 3) of
                                true -> al_sub(K, al_wrap((C2 + 1)), al_len(K));
                                false -> ""
                            end,
                            U = case (al_len(Us) > 0) of
                                true -> xcb_digits(Us, 0, 0);
                                false -> nil
                            end,
                            Ae = case (is_number(J) andalso (J >= 0) andalso (J < xav_list_len(ArgExprs))) of
                                true -> al_nth(J, ArgExprs);
                                false -> nil
                            end,
                            case (is_number(U) andalso
                                (U > 0) andalso
                                (U =< 2147483649) andalso
                                is_atom(Ae) andalso
                                (not (Ae =:= nil orelse Ae =:= [])) andalso
                                (not (Ae =:= true))) of
                                true ->
                                    Nm = al_str(Ae),
                                    Vn = xct_vn(C, Ae),
                                    A1 = al_put(al_put(Acc, Nm, true), ("u:" ++ Us ++ ":" ++ Nm), true),
                                    case ((not (Vn =:= nil orelse Vn =:= [])) andalso (not (Vn =:= Nm))) of
                                        true -> al_put(al_put(A1, Vn, true), ("u:" ++ Us ++ ":" ++ Vn), true);
                                        false -> A1
                                    end;
                                false -> Acc
                            end
                    end end,
                #{},
                maps:keys(M)
            ),
            al_put(C, "cdefs", al_put(maps:get("cdefs", C, nil), Dk, M2))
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

%% Join two object positions: equal values stay unchanged, negative lowers widen to nil, distinct exact integers widen
%% to `(lo)`, and non-negative finite intervals `<= 4096` merge to `(lo . hi)` so streaming loops converge in 1 step.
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
            case (Lo < 0) of
                true -> nil;
                false -> case (is_number(A) andalso is_number(B)) of
                    true -> [Lo];
                    false -> case (is_number(Ua) andalso is_number(Ub)) of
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

%% Drop all `di` and `diz` entries matching prefix `pfx` (and callee-private `"au:"` bounds) from register map `regs`.
% -spec xcb_regs_drop_di_pfx(xct_amap(), string()) -> xct_amap().
xcb_regs_drop_di_pfx(Regs, Pfx) ->
    R1 = case maps:is_key("di", Regs) of
        true -> al_put(Regs, "di", xcb_di_drop_pfx(xcb_di_drop_pfx(maps:get("di", Regs, nil), Pfx), "au:"));
        false -> Regs
    end,
    R2 = case maps:is_key("diz", R1) of
        true -> al_put(R1, "diz", xcb_di_drop_pfx(xcb_di_drop_pfx(maps:get("diz", R1, nil), Pfx), "au:"));
        false -> R1
    end,
    R2.

%% True when any register in `st` holding VN `vn` is a public scalar satisfying `(or (not need-nn) (xct-nn v))`.
% local
% -spec xcb_vn_refinable_p(any(), string(), boolean()) -> boolean().
xcb_vn_refinable_p(St, Vn, NeedNn) ->
    xav_list_any_p(
        fun(K) -> case is_number(K) of
                true ->
                    case (maps:get(K, al_at(St, 3), nil) =:= Vn) of
                        true ->
                            begin
                                V = xcb_reg(St, K),
                                case (not al_truthy(xct_s(V))) of
                                    true ->
                                        case al_truthy(xct_scalar_p(V)) of
                                            true ->
                                                case (not al_truthy(NeedNn)) of
                                                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                                    _ ->
                                                        xct_nn(V)
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end end,
        maps:keys(al_at(St, 3))
    ).

%% Record `"au:<r>:<u>"` in `st1`'s `"di"` map when `xcb-uub-refine` refined an entry-register VN `"e0r<r>"`.
% -spec xcb_record_au_di(any(), any(), any(), integer(), boolean()) -> any().
xcb_record_au_di(St, St1, Vn, U, NeedNn) ->
    case (is_list(Vn) andalso
        al_truthy(xav_str_starts_with_p(Vn, "e0r")) andalso
        (U > 0) andalso
        (U =< 2147483649) andalso
        al_truthy(xcb_vn_refinable_p(St, Vn, NeedNn))) of
        true ->
            R = xcb_digits(al_sub(Vn, 3, al_len(Vn)), 0, 0),
            case (is_number(R) andalso (R >= 0) andalso (R =< 30)) of
                true -> xcb_set_di(St1, al_put(xcb_di(St1), ("au:" ++ al_str(R) ++ ":" ++ al_str(U)), true));
                false -> St1
            end;
        false -> St1
    end.

%% Scan pure-leaf MIR callee `fe` (zero stores, zero calls, zero external branches); return `(cons ok written-gprs)`.
%% Returns `(cons nil nil)` fail-closed if any instruction may write memory, transfer externally, or is unrecognized.
% local
% -spec xcb_leaf_written_gprs(any(), boolean(), xct_amap()) -> any().
xcb_leaf_written_gprs(Insts, A64P, W) ->
    case (not (is_list(Insts) andalso Insts =/= [])) of
        true -> al_cons(true, W);
        false ->
            Ins = al_car(Insts),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> nil
            end,
            case (not (is_list(Ins) andalso Ins =/= [])) of
                true -> [nil];
                false -> case al_truthy(A64P) of
                    true -> case al_truthy(case Op of
                        AlCase_1 when AlCase_1 =:= lbl; AlCase_1 =:= 'cmp-i'; AlCase_1 =:= 'cmp-r'; AlCase_1 =:= 'ccmp-i'; AlCase_1 =:= 'tst-bm'; AlCase_1 =:= 'tst-r'; AlCase_1 =:= ret -> true;
                        _ -> nil
                    end) of
                        true -> xcb_leaf_written_gprs(al_cdr(Insts), true, W);
                        false -> case (al_truthy(case Op of
                                AlCase_2 when AlCase_2 =:= bcond; AlCase_2 =:= cbz; AlCase_2 =:= cbnz; AlCase_2 =:= b -> true;
                                _ -> nil
                            end) andalso
                            is_number(al_nth(case (Op =:= b) of
                                true -> 1;
                                false -> 2
                            end, Ins))) of
                            true -> xcb_leaf_written_gprs(al_cdr(Insts), true, W);
                            false -> case (((Op =:= tbz) orelse (Op =:= tbnz)) andalso is_number(al_nth(3, Ins))) of
                                true -> xcb_leaf_written_gprs(al_cdr(Insts), true, W);
                                false -> case (al_truthy(case Op of
                                        AlCase_3 when AlCase_3 =:= movz; AlCase_3 =:= movn; AlCase_3 =:= movk; AlCase_3 =:= 'mov-rr'; AlCase_3 =:= 'add-i'; AlCase_3 =:= 'add-r'; AlCase_3 =:= 'sub-i'; AlCase_3 =:= 'sub-r'; AlCase_3 =:= 'and-bm'; AlCase_3 =:= 'and-bm0'; AlCase_3 =:= 'orr-bm'; AlCase_3 =:= 'orr-bm0'; AlCase_3 =:= 'eor-bm'; AlCase_3 =:= 'eor-bm0'; AlCase_3 =:= 'and-r'; AlCase_3 =:= 'orr-r'; AlCase_3 =:= 'eor-r'; AlCase_3 =:= ubfm; AlCase_3 =:= sbfm; AlCase_3 =:= csel -> true;
                                        _ -> nil
                                    end) andalso
                                    is_number(al_nth(1, Ins))) of
                                    true -> xcb_leaf_written_gprs(al_cdr(Insts), true, al_put(W, al_nth(1, Ins), true));
                                    false -> [nil]
                                end
                            end
                        end
                    end;
                    false -> case (not is_number(Op)) of
                        true -> [nil];
                        false -> case ((Op =:= 0) orelse
                            (Op =:= 10) orelse
                            (Op =:= 13) orelse
                            (Op =:= 21) orelse
                            (Op =:= 22) orelse
                            (Op =:= 28)) of
                            true -> xcb_leaf_written_gprs(al_cdr(Insts), nil, W);
                            false -> case (((Op =:= 5) orelse (Op =:= 7)) andalso
                                is_number(al_nth(case (Op =:= 7) of
                                    true -> 1;
                                    false -> 2
                                end, Ins))) of
                                true -> xcb_leaf_written_gprs(al_cdr(Insts), nil, W);
                                false -> case ((Op =:= 76) andalso is_number(al_nth(2, Ins))) of
                                    true -> xcb_leaf_written_gprs(al_cdr(Insts), nil, al_put(W, al_nth(2, Ins), true));
                                    false -> case (((Op =:= 1) orelse
                                            (Op =:= 4) orelse
                                            (Op =:= 11) orelse
                                            (Op =:= 12) orelse
                                            (Op =:= 14) orelse
                                            (Op =:= 23) orelse
                                            (Op =:= 24) orelse
                                            (Op =:= 25) orelse
                                            (Op =:= 26) orelse
                                            (Op =:= 27) orelse
                                            (Op =:= 31) orelse
                                            (Op =:= 32) orelse
                                            (Op =:= 33) orelse
                                            (Op =:= 34) orelse
                                            (Op =:= 35) orelse
                                            (Op =:= 36) orelse
                                            (Op =:= 148) orelse
                                            (Op =:= 163)) andalso
                                        is_number(al_nth(1, Ins))) of
                                        true -> xcb_leaf_written_gprs(al_cdr(Insts), nil, al_put(W, al_nth(1, Ins), true));
                                        false -> [nil]
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% True when GPR `r` may survive across a pure-leaf call (excludes r0, SP, AArch64 x30 via `gmax`, AArch64 IP0/IP1
%% linker-veneer scratch `x16`/`x17`, and any register written by the callee).
% local
% -spec xcb_auz_gpr_ok_p(integer(), integer(), integer(), boolean(), xct_amap()) -> boolean().
xcb_auz_gpr_ok_p(R, Spk, Gmax, A64P, Wr) ->
    ((R > 0) andalso
        (R < Gmax) andalso
        (not (R =:= Spk)) andalso
        (not (al_truthy(A64P) andalso ((R =:= 16) orelse (R =:= 17)))) andalso
        (not maps:is_key(R, Wr))).

%% Propagate post-call VN `cvn` to every unmodified GPR (excluding r0, sp, and AArch64 x16/x17/x30) and active aligned
%% pure-public-scalar stack slot holding pre-call VN `avn`: returns `(values any-bound-p loc-add)`.
% local
% -spec xcb_call_auz_locs(list(), any(), xct_amap(), xct_amap(), integer(), any(), integer(), boolean(), string(), string(), boolean(), xct_amap()) -> any().
xcb_call_auz_locs(Lks, St, Wr, Loc, Spk, Sp, Gmax, A64P, Avn, Cvn, AnyP, Ladd) ->
    case (Lks =:= nil orelse Lks =:= []) of
        true -> {values, AnyP, Ladd};
        false ->
            Lk = al_car(Lks),
            case (is_number(Lk) andalso
                al_truthy(xcb_auz_gpr_ok_p(Lk, Spk, Gmax, A64P, Wr)) andalso
                (maps:get(Lk, Loc, nil) =:= Avn)) of
                true -> V = xcb_reg(St, Lk),
                case ((not al_truthy(xct_s(V))) andalso al_truthy(xct_scalar_p(V))) of
                    true ->
                        xcb_call_auz_locs(
                            al_cdr(Lks),
                            St,
                            Wr,
                            Loc,
                            Spk,
                            Sp,
                            Gmax,
                            A64P,
                            Avn,
                            Cvn,
                            true,
                            al_put(Ladd, Lk, Cvn)
                        );
                    false -> xcb_call_auz_locs(al_cdr(Lks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Avn, Cvn, AnyP, Ladd)
                end;
                false -> case (is_list(Lk) andalso al_truthy(xav_str_starts_with_p(Lk, "sv"))) of
                    true -> E = maps:get(Lk, Loc, nil),
                    case ((is_list(E) andalso E =/= []) andalso
                        (al_cdr(E) =:= Avn) andalso
                        is_number(al_car(E)) andalso
                        al_truthy(xcb_active_slot_p(Sp, al_car(E)))) of
                        true ->
                            V_1 = xcb_slot(St, Sp, al_car(E)),
                            case ((not al_truthy(xct_s(V_1))) andalso al_truthy(xct_scalar_p(V_1))) of
                                true ->
                                    xcb_call_auz_locs(
                                        al_cdr(Lks),
                                        St,
                                        Wr,
                                        Loc,
                                        Spk,
                                        Sp,
                                        Gmax,
                                        A64P,
                                        Avn,
                                        Cvn,
                                        true,
                                        al_put(Ladd, Lk, al_cons(al_car(E), Cvn))
                                    );
                                false -> xcb_call_auz_locs(al_cdr(Lks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Avn, Cvn, AnyP, Ladd)
                            end;
                        false -> xcb_call_auz_locs(al_cdr(Lks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Avn, Cvn, AnyP, Ladd)
                    end;
                    false -> xcb_call_auz_locs(al_cdr(Lks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Avn, Cvn, AnyP, Ladd)
                end
            end
    end.

%% Loop over `ex-diz` keys recording `"au:<rj>:<u>"` postconditions with one compact `"auv:<idx>:<seq>"` ID per distinct incoming VN.
% local
% -spec xcb_call_auz_loop(list(), any(), xct_amap(), xct_amap(), integer(), any(), integer(), boolean(), list(), integer(), integer(), xct_amap(), list(), xct_amap()) -> any().
xcb_call_auz_loop(Dks, St, Wr, Loc, Spk, Sp, Gmax, A64P, Lks, Idx, Seq, Vmap, Auz, Ladd) ->
    case (Dks =:= nil orelse Dks =:= []) of
        true -> {values, Auz, Ladd};
        false ->
            K = al_car(Dks),
            case (not al_truthy(xav_str_starts_with_p(K, "au:"))) of
                true -> xcb_call_auz_loop(al_cdr(Dks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Lks, Idx, Seq, Vmap, Auz, Ladd);
                false ->
                    C2 = string_find(K, ":", 3),
                    Rj = case (C2 > 3) of
                        true -> xcb_digits(al_sub(K, 3, C2), 0, 0);
                        false -> nil
                    end,
                    U = case (C2 > 3) of
                        true -> xcb_digits(al_sub(K, al_wrap((C2 + 1)), al_len(K)), 0, 0);
                        false -> nil
                    end,
                    Avn = case is_number(Rj) of
                        true -> xcb_vn(St, Rj);
                        false -> nil
                    end,
                    case ((not is_number(Rj)) orelse
                        (al_truthy(A64P) andalso ((Rj =:= 16) orelse (Rj =:= 17))) orelse
                        (U =:= nil orelse U =:= []) orelse
                        (U =< 0) orelse
                        (U > 2147483649)) of
                        true -> xcb_call_auz_loop(al_cdr(Dks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Lks, Idx, Seq, Vmap, Auz, Ladd);
                        false -> case is_list(Avn) of
                            true -> Ex = maps:get(Avn, Vmap, nil),
                            case is_list(Ex) of
                                true ->
                                    xcb_call_auz_loop(
                                        al_cdr(Dks),
                                        St,
                                        Wr,
                                        Loc,
                                        Spk,
                                        Sp,
                                        Gmax,
                                        A64P,
                                        Lks,
                                        Idx,
                                        Seq,
                                        Vmap,
                                        case (al_len(Ex) > 0) of
                                            true -> al_cons(al_cons(Ex, U), Auz);
                                            false -> Auz
                                        end,
                                        Ladd
                                    );
                                false ->
                                    Cvn = ("auv:" ++ al_str(Idx) ++ ":" ++ al_str(Seq)),
                                    {values, AnyP, Ladd2} = xcb_call_auz_locs(Lks, St, Wr, Loc, Spk, Sp, Gmax, A64P, Avn, Cvn, nil, Ladd),
                                    xcb_call_auz_loop(
                                        al_cdr(Dks),
                                        St,
                                        Wr,
                                        Loc,
                                        Spk,
                                        Sp,
                                        Gmax,
                                        A64P,
                                        Lks,
                                        Idx,
                                        al_wrap((Seq + 1)),
                                        al_put(Vmap, Avn, case al_truthy(AnyP) of
                                            true -> Cvn;
                                            false -> ""
                                        end),
                                        case al_truthy(AnyP) of
                                            true -> al_cons(al_cons(Cvn, U), Auz);
                                            false -> Auz
                                        end,
                                        Ladd2
                                    )
                            end;
                            false -> Rv = xcb_reg(St, Rj),
                            case (al_truthy(xcb_auz_gpr_ok_p(Rj, Spk, Gmax, A64P, Wr)) andalso
                                (not al_truthy(xct_s(Rv))) andalso
                                al_truthy(xct_scalar_p(Rv))) of
                                true ->
                                    Ex_1 = maps:get(Rj, Vmap, nil),
                                    case is_list(Ex_1) of
                                        true ->
                                            xcb_call_auz_loop(
                                                al_cdr(Dks),
                                                St,
                                                Wr,
                                                Loc,
                                                Spk,
                                                Sp,
                                                Gmax,
                                                A64P,
                                                Lks,
                                                Idx,
                                                Seq,
                                                Vmap,
                                                al_cons(al_cons(Ex_1, U), Auz),
                                                Ladd
                                            );
                                        false ->
                                            Cvn_1 = ("auv:" ++ al_str(Idx) ++ ":" ++ al_str(Seq)),
                                            xcb_call_auz_loop(
                                                al_cdr(Dks),
                                                St,
                                                Wr,
                                                Loc,
                                                Spk,
                                                Sp,
                                                Gmax,
                                                A64P,
                                                Lks,
                                                Idx,
                                                al_wrap((Seq + 1)),
                                                al_put(Vmap, Rj, Cvn_1),
                                                al_cons(al_cons(Cvn_1, U), Auz),
                                                al_put(Ladd, Rj, Cvn_1)
                                            )
                                    end;
                                false -> xcb_call_auz_loop(al_cdr(Dks), St, Wr, Loc, Spk, Sp, Gmax, A64P, Lks, Idx, Seq, Vmap, Auz, Ladd)
                            end
                        end
                    end
            end
    end.

%% Collect surviving `(cvn . U)` refinements and preserved post-call `loc` VN bindings after a pure-leaf call.
% local
% -spec xcb_call_auz_bind(xai_cfg_map(), any(), string(), integer(), xct_amap()) -> any().
xcb_call_auz_bind(C, St, Lbl, Idx, ExDiz) ->
    Dks = maps:keys(ExDiz),
    HasAu = xav_list_any_p(fun(K) -> xav_str_starts_with_p(K, "au:") end, Dks),
    A64P = (maps:get("arch", C, nil) =:= "a64"),
    Fe = case al_truthy(HasAu) of
        true -> maps:get(Lbl, maps:get("mfns", C, nil), nil);
        false -> nil
    end,
    Insts = case ((is_list(Fe) andalso Fe =/= []) andalso (xav_list_len(Fe) >= 5)) of
        true -> al_nth(4, Fe);
        false -> nil
    end,
    Lw = case (al_truthy(HasAu) andalso
        (not (Insts =:= nil orelse Insts =:= [])) andalso
        (not al_truthy(maps:get("unkwr", C, nil))) andalso
        (not al_truthy(maps:get("unkst", C, nil))) andalso
        (not al_truthy(maps:get("unkstk", C, nil)))) of
        true -> xcb_leaf_written_gprs(Insts, A64P, #{});
        false -> [nil]
    end,
    case (not al_truthy(al_car(Lw))) of
        true -> {values, nil, #{}};
        false ->
            Wr = case al_truthy(A64P) of
                true -> al_put(al_put(al_cdr(Lw), 16, true), 17, true);
                false -> al_cdr(Lw)
            end,
            Loc = al_at(St, 3),
            Spk = al_map_get_or(C, "spreg", 4),
            Sp = xct_so(xcb_reg(St, Spk)),
            Gmax = case al_truthy(A64P) of
                true -> 30;
                false -> 16
            end,
            Lks = maps:keys(Loc),
            xcb_call_auz_loop(Dks, St, Wr, Loc, Spk, Sp, Gmax, A64P, Lks, Idx, 0, #{}, nil, #{})
    end.

%% Build post-call `loc0` for `xcb-user-call`, binding `diz:<rvn>` (without `"au:"`), `auz:<rvn>`, and surviving `"auv:..."` VNs.
% -spec xcb_call_loc0(xai_cfg_map(), any(), string(), boolean(), integer(), any(), string()) -> xct_amap().
xcb_call_loc0(C, St, Lbl, TailP, Idx, ExDiz, Cpfx) ->
    case (al_truthy(TailP) orelse (not is_map(ExDiz)) orelse (al_len(ExDiz) =:= 0)) of
        true -> #{};
        false ->
            Rvn = xcb_fresh(Idx),
            Edz0 = xcb_di_drop_pfx(ExDiz, Cpfx),
            Edz = xcb_di_drop_pfx(Edz0, "au:"),
            {values, Auz, Ladd} = xcb_call_auz_bind(C, St, Lbl, Idx, Edz0),
            M0 = case ((al_len(Edz) > 0) orelse (is_list(Auz) andalso Auz =/= [])) of
                true -> al_put(Ladd, 0, Rvn);
                false -> #{}
            end,
            M1 = case (al_len(Edz) > 0) of
                true -> al_put(M0, ("diz:" ++ Rvn), Edz);
                false -> M0
            end,
            case (is_list(Auz) andalso Auz =/= []) of
                true -> al_put(M1, ("auz:" ++ Rvn), Auz);
                false -> M1
            end
    end.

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

%% True when `(pv, cv)` is an exact unmodified entry borrowed-span pair (`"p:arg<i>"` + fixnum `"c:arg<i>"` on single
%% `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_{u64,i64}` decode a caller-owned disjoint span.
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

%% Fixed byte capacity written by a context `_init` or `_wipe` `rt_ffi_zc_*` wrapper, or 0 (fail closed).
% local
% -spec xcb_zc_ffi_ctx_need(string()) -> integer().
xcb_zc_ffi_ctx_need(Name) ->
    case ((Name =:= "rt_ffi_zc_aes128_ecb_ctx_init") orelse (Name =:= "rt_ffi_zc_aes128_ecb_ctx_wipe")) of
        true -> 256;
        false -> case ((Name =:= "rt_ffi_zc_aes256_ecb_ctx_init") orelse (Name =:= "rt_ffi_zc_aes256_ecb_ctx_wipe")) of
            true -> 320;
            false -> case ((Name =:= "rt_ffi_zc_aes128_gcm_ctx_init") orelse
                (Name =:= "rt_ffi_zc_aes128_gcm_ctx_wipe") orelse
                (Name =:= "rt_ffi_zc_aes256_gcm_ctx_init") orelse
                (Name =:= "rt_ffi_zc_aes256_gcm_ctx_wipe")) of
                true -> 2048;
                false -> 0
            end
        end
    end.

%% True when `pv` is an exact, unmodified boxed entry parameter carrying validated fixed-capacity context provenance
%% `"ctx:arg<i>:<sz>"` on single `"rawbuf"` region `arg<i>` at `po == 0` with attested capacity `sz >= need`.
% local
% -spec xcb_zc_ffi_ctx_ok_p(xai_cfg_map(), any(), integer()) -> boolean().
xcb_zc_ffi_ctx_ok_p(C, Pv, Need) ->
    Pz = case (Pv =:= nil orelse Pv =:= []) of
        true -> nil;
        false -> xct_zct(Pv)
    end,
    Rs = case (Pv =:= nil orelse Pv =:= []) of
        true -> nil;
        false -> xct_rs(Pv)
    end,
    case (Need > 0) of
        true ->
            case al_truthy(xct_zc_rawbuf_ptr_p(C, Pv)) of
                true ->
                    case is_list(Pz) of
                        true ->
                            case al_truthy(xav_str_starts_with_p(Pz, "ctx:arg")) of
                                true ->
                                    begin
                                        K = string_find(Pz, ":", 4),
                                        case (K > 7) of
                                            true ->
                                                case (al_wrap((K + 1)) < al_len(Pz)) of
                                                    true ->
                                                        begin
                                                            Id = al_sub(Pz, 4, K),
                                                            E = xct_digits_end(Pz, al_wrap((K + 1))),
                                                            Nd = al_wrap((E - al_wrap((K + 1)))),
                                                            ((E =:= al_len(Pz)) andalso
                                                                (Nd > 0) andalso
                                                                (Nd =< 10) andalso
                                                                (xct_digits_val(Pz, al_wrap((K + 1)), E, 0) >= Need) andalso
                                                                (xav_list_len(maps:keys(Rs)) =:= 1) andalso
                                                                maps:is_key(Id, Rs))
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Exact output destination argument index list for each of the 38 `rt_ffi_zc_*` wrappers (matching `xcb-zc-ffi-disjoint-p`).
% local
% -spec xcb_zc_ffi_out_idxs(string()) -> list(integer()).
xcb_zc_ffi_out_idxs(Name) ->
    case (Name =:= "rt_ffi_zc_sha256") of
        true -> [2];
        false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_init")) orelse
            al_truthy(xav_str_ends_with_p(Name, "_ctx_wipe"))) of
            true -> [0];
            false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_encrypt_block")) orelse
                al_truthy(xav_str_ends_with_p(Name, "_ctx_hp_mask"))) of
                true -> [3];
                false -> case ((Name =:= "rt_ffi_zc_hmac_sha256") orelse
                    (Name =:= "rt_ffi_zc_hmac_sha256_trunc") orelse
                    (Name =:= "rt_ffi_zc_aes128_ecb_block") orelse
                    (Name =:= "rt_ffi_zc_aes256_ecb_block") orelse
                    (Name =:= "rt_ffi_zc_chacha20_hp_mask") orelse
                    (Name =:= "rt_ffi_zc_hkdf_sha256_extract") orelse
                    (Name =:= "rt_ffi_zc_hkdf_sha256_expand")) of
                    true -> [4];
                    false -> case (Name =:= "rt_ffi_zc_chacha20_block") of
                        true -> [5];
                        false -> case (Name =:= "rt_ffi_zc_hkdf_sha256_expand_label") of
                            true -> [6];
                            false -> case (Name =:= "rt_ffi_zc_chacha20_xor") of
                                true -> [7];
                                false -> case al_truthy(xav_str_ends_with_p(Name, "_ctx_seal")) of
                                    true -> [7, 9];
                                    false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_open")) orelse
                                        al_truthy(xav_str_ends_with_p(Name, "_ctx_open_noclobb"))) of
                                        true -> [9];
                                        false -> case al_truthy(xav_str_ends_with_p(Name, "_seal")) of
                                            true -> [8, 10];
                                            false -> case (al_truthy(xav_str_ends_with_p(Name, "_open")) orelse
                                                al_truthy(xav_str_ends_with_p(Name, "_open_noclobb"))) of
                                                true -> [10];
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

%% True when any declared output destination pointer argument of `rt_ffi_zc_*` helper `name` carries TCB provenance
%% (strictly bounded to `name`'s ABI output slots, never scanning unused argument registers).
% -spec xcb_zc_ffi_out_has_tc_p(string(), list()) -> boolean().
xcb_zc_ffi_out_has_tc_p(Name, Args) ->
    N = xav_list_len(Args),
    xav_list_any_p(
        fun(Idx) -> case (Idx < N) of true -> xca_tc_p(xct_arg(Args, Idx)); false -> nil end end,
        xcb_zc_ffi_out_idxs(Name)
    ).

%% Value a runtime helper writes through its first argument (an element set, a strbuf push, an in-place vector
%% transform or the in-place `strbuf-to-str` retag), or nil when it writes nothing through it.
% -spec xcb_rt_write_av(string(), list()) -> any().
xcb_rt_write_av(Name, Args) ->
    Kind = xct_rt_kind(Name),
    case (Kind =:= "vset") of
        true -> xct_arg(Args, 2);
        false -> case (Kind =:= "sbpush") of
            true -> xct_arg(Args, 1);
            false -> case (al_truthy(xav_str_starts_with_p(Name, "rt_fbip_")) andalso
                ((Kind =:= "vntt") orelse
                    (Kind =:= "vpqmul") orelse
                    (Kind =:= "vecc") orelse
                    (Kind =:= "sbstr") orelse
                    (Kind =:= "sbpush-str") orelse
                    (Kind =:= "sbpush-slice") orelse
                    (Kind =:= "argon2-fill") orelse
                    (Kind =:= "sslot-seal-into") orelse
                    (Kind =:= "sslot-open-into") orelse
                    (Kind =:= "sslot-ecb-into") orelse
                    (Kind =:= "sslot-quic-seal") orelse
                    (Kind =:= "sslot-quic-open"))) of
                true -> xct_sec();
                false -> nil
            end
        end
    end.

%% Level B write-effect transfer for `rt_ffi_zc_*`: preserves active stack-slot facts and `tcself` when every output
%% span is proven disjoint; otherwise invalidates all stack slots, AArch64 saved LR, and x86-64 `tcself` (`xcb-unk-store`).
% -spec xcb_rt_zc_ffi_unk_write(xai_cfg_map(), any(), string(), list(), string()) -> any().
xcb_rt_zc_ffi_unk_write(C, St, Name, Args, Where) ->
    D = xct_mk(true, 0, 0, nil, nil, xct_unk_rs(), nil),
    HasTc = xcb_zc_ffi_out_has_tc_p(Name, Args),
    Disj = case (not al_truthy(HasTc)) of true -> xcb_zc_ffi_disjoint_p(C, Name, Args); false -> nil end,
    case al_truthy(Disj) of
        true -> {values, xcb_sticky(C, "unkptr", true), xcb_drop_sv(St)};
        false -> case al_truthy(HasTc) of
            true -> xcb_unk_store(xcb_tc_store_check(C, nil, 8, D, Where), St, D);
            false -> xcb_unk_store(C, St, D)
        end
    end.

%% True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
%% entry borrowed-buffer parameter pair (or fixed-capacity context parameter `>= need`), proven disjoint from stack/TCB.
% -spec xcb_zc_ffi_disjoint_p(xai_cfg_map(), string(), list()) -> boolean().
xcb_zc_ffi_disjoint_p(C, Name, Args) ->
    case (Name =:= "rt_ffi_zc_sha256") of
        true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 2), xct_arg(Args, 3));
        false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_init")) orelse
            al_truthy(xav_str_ends_with_p(Name, "_ctx_wipe"))) of
            true -> xcb_zc_ffi_ctx_ok_p(C, xct_arg(Args, 0), xcb_zc_ffi_ctx_need(Name));
            false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_encrypt_block")) orelse
                al_truthy(xav_str_ends_with_p(Name, "_ctx_hp_mask"))) of
                true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 3), xct_arg(Args, 4));
                false -> case ((Name =:= "rt_ffi_zc_hmac_sha256") orelse
                    (Name =:= "rt_ffi_zc_hmac_sha256_trunc") orelse
                    (Name =:= "rt_ffi_zc_aes128_ecb_block") orelse
                    (Name =:= "rt_ffi_zc_aes256_ecb_block") orelse
                    (Name =:= "rt_ffi_zc_chacha20_hp_mask") orelse
                    (Name =:= "rt_ffi_zc_hkdf_sha256_extract") orelse
                    (Name =:= "rt_ffi_zc_hkdf_sha256_expand")) of
                    true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 4), xct_arg(Args, 5));
                    false -> case (Name =:= "rt_ffi_zc_chacha20_block") of
                        true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 5), xct_arg(Args, 6));
                        false -> case (Name =:= "rt_ffi_zc_hkdf_sha256_expand_label") of
                            true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 6), xct_arg(Args, 7));
                            false -> case (Name =:= "rt_ffi_zc_chacha20_xor") of
                                true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 7), xct_arg(Args, 8));
                                false -> case al_truthy(xav_str_ends_with_p(Name, "_ctx_seal")) of
                                    true -> case al_truthy(xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 7), xct_arg(Args, 8))) of
                                        true ->
                                            xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 9), xct_arg(Args, 10));
                                        false -> nil
                                    end;
                                    false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_open")) orelse
                                        al_truthy(xav_str_ends_with_p(Name, "_ctx_open_noclobb"))) of
                                        true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 9), xct_arg(Args, 10));
                                        false -> case al_truthy(xav_str_ends_with_p(Name, "_seal")) of
                                            true -> case al_truthy(xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 8), xct_arg(Args, 9))) of
                                                true ->
                                                    xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 10), xct_arg(Args, 11));
                                                false -> nil
                                            end;
                                            false -> case (al_truthy(xav_str_ends_with_p(Name, "_open")) orelse
                                                al_truthy(xav_str_ends_with_p(Name, "_open_noclobb"))) of
                                                true -> xcb_zc_ffi_span_ok_p(C, xct_arg(Args, 10), xct_arg(Args, 11));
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

%% True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`.
% -spec xcb_mnames_has_val_p(xct_amap(), string()) -> boolean().
xcb_mnames_has_val_p(M, Want) ->
    case is_map(M) of
        true ->
            xav_list_any_p(fun(K) -> (maps:get(K, M, nil) =:= Want) end, maps:keys(M));
        false -> nil
    end.

%% Tighten public scalar `v` with proven non-negative exclusive upper bound `u` (never widening existing `uub`).
% local
% -spec xcb_tighten_uub(any(), integer()) -> any().
xcb_tighten_uub(V, U) ->
    case ((not (V =:= nil orelse V =:= [])) andalso
        (not al_truthy(xct_s(V))) andalso
        al_truthy(xct_scalar_p(V))) of
        true ->
            Old = xct_uub(V),
            Nu = case (is_number(Old) andalso (Old < U)) of
                true -> Old;
                false -> U
            end,
            V1 = al_put(xct_with_nn(V), 12, Nu),
            case (Nu =< 2147483649) of
                true -> al_put(V1, 4, true);
                false -> V1
            end;
        false -> V
    end.

%% Level B helper: apply conditional zero-return `diz:<vn>` definite-init and `auz:<vn>` VN-checked bounds onto `st`.
xcb_apply_diz(St, Sp, Vn) ->
    case (Vn =:= nil orelse Vn =:= []) of
        true -> St;
        false ->
            Diz = maps:get(("diz:" ++ al_str(Vn)), al_at(St, 3), nil),
            St1 = case (is_map(Diz) andalso (al_len(Diz) > 0)) of
                true -> xcb_set_di(St, xct_di_union(xcb_di(St), Diz));
                false -> St
            end,
            Auz = maps:get(("auz:" ++ al_str(Vn)), al_at(St1, 3), nil),
            case (not (is_list(Auz) andalso Auz =/= [])) of
                true -> St1;
                false ->
                    xav_list_fold(
                        fun(Acc, E) -> Cvn = al_car(E),
                            U = al_cdr(E),
                            case (is_list(Cvn) andalso is_number(U)) of
                                true -> xcb_vn_map(Acc, Sp, Cvn, fun(V) -> xcb_tighten_uub(V, U) end);
                                false -> Acc
                            end end,
                        St1,
                        Auz
                    )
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

%% True when `v` is a non-stack pointer whose every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
% local
% -spec xct_zc_attr_ptr_p(any()) -> boolean().
xct_zc_attr_ptr_p(V) ->
    Rs = case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> xct_rs(V)
    end,
    case (not (V =:= nil orelse V =:= [])) of
        true ->
            case al_null(xct_so(V)) of
                true ->
                    case (not (Rs =:= nil orelse Rs =:= [])) of
                        true ->
                            xav_list_all_p(fun(Id) -> ((not (Id =:= "unk")) andalso (not (Id =:= "tcb"))) end, maps:keys(Rs));
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when `v` is an attributed non-stack pointer whose tracked offset `po` survived address computation with finite
%% non-negative bounds (`0 <= lb(po) <= ub(po)`), rejecting bitwise-mangled, negative, or unbounded pointers.
% local
% -spec xct_zc_proven_ptr_p(any()) -> boolean().
xct_zc_proven_ptr_p(V) ->
    Po = case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> xct_po(V)
    end,
    Lo = xct_po_lb(Po),
    Hi = xct_po_ub(Po),
    case al_truthy(xct_zc_attr_ptr_p(V)) of
        true ->
            (is_number(Lo) andalso (Lo >= 0) andalso is_number(Hi));
        false -> nil
    end.

%% Proven non-negative inclusive byte/count upper bound of scalar `v` in `[0, lim]`, or nil when unproved.
% local
% -spec xct_zc_len_ub(any(), integer()) -> any().
xct_zc_len_ub(V, Lim) ->
    case (V =:= nil orelse V =:= []) of
        true -> nil;
        false -> case (al_truthy(xct_known_p(V)) andalso (xct_ko(V) >= 0) andalso (xct_ko(V) =< Lim)) of
            true -> xct_ko(V);
            false -> case (al_truthy(xct_nn(V)) andalso
                al_truthy(xct_scalar_p(V)) andalso
                is_number(xct_max_of(V)) andalso
                (xct_max_of(V) >= 0) andalso
                (xct_max_of(V) =< Lim)) of
                true -> xct_max_of(V);
                false -> nil
            end
        end
    end.

%% True when `pv` has surviving provenance (`xct-zc-proven-ptr-p`) and `nbytes` is a proven non-negative upper bound
%% whose span end `ub(po) + nbytes` does not overflow 61-bit offsets.
% local
% -spec xct_zc_span_bound_p(any(), any()) -> boolean().
xct_zc_span_bound_p(Pv, Nbytes) ->
    case al_truthy(xct_zc_proven_ptr_p(Pv)) of
        true ->
            case al_truthy(fixnump(Nbytes)) of
                true ->
                    ((Nbytes >= 0) andalso (not al_null(xcb_fx_add(xct_po_ub(xct_po(Pv)), Nbytes))));
                false -> nil
            end;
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

%% True when `fn` is one of the audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
%% single `--ct-leaf`-audited MAC verdict branch.
% local
% -spec xct_zc_hw_open_owner_p(string()) -> boolean().
xct_zc_hw_open_owner_p(Fn) ->
    ((Fn =:= "rt_zc_aes_gcm_open_k") orelse
        (Fn =:= "rt_zc_aes128_gcm_open_ctx") orelse
        (Fn =:= "rt_zc_aes256_gcm_open_ctx") orelse
        (Fn =:= "rt_zc_aes_gcm_open_noclobb_k") orelse
        (Fn =:= "rt_zc_aes128_gcm_open_noclobb_ctx") orelse
        (Fn =:= "rt_zc_aes256_gcm_open_noclobb_ctx") orelse
        (Fn =:= "rt_zc_aes_gcm_ctx_open_k") orelse
        (Fn =:= "rt_zc_aes128_gcm_ctx_open_ctx") orelse
        (Fn =:= "rt_zc_aes256_gcm_ctx_open_ctx") orelse
        (Fn =:= "rt_zc_aes_gcm_ctx_open_noclobb_k") orelse
        (Fn =:= "rt_zc_aes128_gcm_ctx_open_noclobb_ctx") orelse
        (Fn =:= "rt_zc_aes256_gcm_ctx_open_noclobb_ctx") orelse
        (Fn =:= "rt_zc_cc_aead_hw") orelse
        (Fn =:= "rt_zc_chacha20_poly1305_open_ctx") orelse
        (Fn =:= "rt_zc_chacha20_poly1305_open_noclobb_ctx")).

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

%% Enumerate all possible values in `0..7` of public value `cmv`, or nil if not proven strictly within `{0, 2, 3, 6}`.
% local
xct_zc_ecb_modes(Cmv) ->
    case (al_truthy(xct_s(Cmv)) orelse
        (not al_truthy(xct_hz(Cmv))) orelse
        (not ((xct_kz(Cmv) band 65528) =:= 65528))) of
        true -> nil;
        false ->
            Kz = xct_kz(Cmv),
            Ko = xct_ko(Cmv),
            Poss = xav_list_fold(
                fun(Acc, M) -> case (((M band Kz) =:= 0) andalso ((M band Ko) =:= Ko)) of
                        true -> al_cons(M, Acc);
                        false -> Acc
                    end end,
                nil,
                [7, 6, 5, 4, 3, 2, 1, 0]
            ),
            case ((not (Poss =:= nil orelse Poss =:= [])) andalso
                al_truthy(xav_list_all_p(
                    fun(M_1) -> ((M_1 =:= 0) orelse (M_1 =:= 2) orelse (M_1 =:= 3) orelse (M_1 =:= 6)) end,
                    Poss
                ))) of
                true -> Poss;
                false -> nil
            end
    end.

%% True when every target region of `pv` has a proven byte bound >= `need` (`l.alloca` with `ub(po)+need <= sz`,
%% or exact unmodified fixed-capacity context parameter `ctx:arg<i>:<sz>` with `sz >= need`).
% local
% -spec xct_zc_src_span_proven_p(xai_cfg_map(), any(), integer()) -> boolean().
xct_zc_src_span_proven_p(C, Pv, Need) ->
    case al_truthy(xct_zc_span_bound_p(Pv, Need)) of
        true ->
            case xcb_zc_ffi_ctx_ok_p(C, Pv, Need) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    begin
                        Alsz = maps:get("alsz", C, nil),
                        Hi = xct_po_ub(xct_po(Pv)),
                        case (not (Alsz =:= nil orelse Alsz =:= [])) of
                            true ->
                                case is_number(Hi) of
                                    true ->
                                        begin
                                            Hend = xcb_fx_add(Hi, Need),
                                            case (not (Hend =:= nil orelse Hend =:= [])) of
                                                true ->
                                                    xav_list_all_p(
                                                        fun(Id) -> Sz = maps:get(Id, Alsz, nil),
                                                            (is_number(Sz) andalso (Hend =< Sz)) end,
                                                        maps:keys(xct_rs(Pv))
                                                    );
                                                false -> nil
                                            end
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end
            end;
        false -> nil
    end.

%% Append all `al:...` region ids in `c["alsz"]` except `excl` onto `ids` (keeps pre-call `ctx` `fld` live so
%% fixpoint round 2 preserves the root-cause `l.alloca` violation while widening every other stack buffer).
% local
% -spec xct_zc_widen_other_allocas(xai_cfg_map(), xai_str_list(), xai_str_list()) -> xai_str_list().
xct_zc_widen_other_allocas(C, Ids, Excl) ->
    Alsz = maps:get("alsz", C, nil),
    case (Alsz =:= nil orelse Alsz =:= []) of
        true -> Ids;
        false ->
            xav_list_fold(
                fun(Acc, Id) -> case (not al_null(member(Id, Excl))) of
                        true -> Acc;
                        false -> al_cons(Id, Acc)
                    end end,
                Ids,
                maps:keys(Alsz)
            )
    end.

%% Exact CT summary for the `--ct-leaf`-audited AES-128/256-ECB HW leaves (`rt_aead_aes{128,256}_ecb_hw`) in `--ct-rt`.
%% Supports exact or public-joined subsets of `cmode` in `{0 (uncached 16B), 2 (HIT 16B), 3 (init-only), 6 (HIT 5B HP)}`.
% -spec xct_rt_zc_ecb_hw(xai_cfg_map(), string(), list(), string()) -> any().
xct_rt_zc_ecb_hw(C, Name, Args, Where) ->
    Ctx = xct_arg(Args, 0),
    C1 = xct_need_pub(C, Ctx, ("ctx pointer passed to " ++ Name), Where),
    CtxOk = case (xct_po(Ctx) =:= 0) of true -> xct_zc_attr_ptr_p(Ctx); false -> nil end,
    CtxAe = case al_truthy(CtxOk) of
        true -> xct_zc_buf_alloca_err(C1, Ctx, 40, "ctx", Name);
        false -> nil
    end,
    C2 = case (not al_truthy(CtxOk)) of
        true -> xct_viol(C1, (Where ++ ": unattributed or misaligned ctx passed to " ++ Name ++ " (fail closed)"));
        false -> case (not (CtxAe =:= nil orelse CtxAe =:= [])) of
            true -> xct_viol(C1, (Where ++ ": " ++ CtxAe));
            false -> C1
        end
    end,
    case ((not al_truthy(CtxOk)) orelse (not (CtxAe =:= nil orelse CtxAe =:= []))) of
        true -> {values, C2, xct_sec()};
        false ->
            {values, C3, Wm, Ok} = xct_zc_ctx_check(C2, xct_base_ids(Ctx), [0, 8, 16, 24, 32], Name, Where, #{}, true),
            case (not al_truthy(Ok)) of
                true -> {values, C3, xct_sec()};
                false ->
                    Kp = maps:get(0, Wm, nil),
                    Ip = maps:get(8, Wm, nil),
                    Op = maps:get(16, Wm, nil),
                    Cep = maps:get(24, Wm, nil),
                    Cmv = maps:get(32, Wm, nil),
                    Ms = xct_zc_ecb_modes(Cmv),
                    Klen = case (Name =:= "rt_aead_aes256_ecb_hw") of
                        true -> 32;
                        false -> 16
                    end,
                    Csz = case (Name =:= "rt_aead_aes256_ecb_hw") of
                        true -> 304;
                        false -> 240
                    end,
                    case (Ms =:= nil orelse Ms =:= []) of
                        true ->
                            {values, xct_viol(
    C3,
    (Where ++ ": unsupported or non-constant cache_mode passed to " ++ Name ++ " (fail closed)")
), xct_sec()};
                        false ->
                            Has0 = (not al_null(member(0, Ms))),
                            Has2 = (not al_null(member(2, Ms))),
                            Has3 = (not al_null(member(3, Ms))),
                            Has6 = (not al_null(member(6, Ms))),
                            HasEnc = case Has0 of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case Has2 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> Has6 end
                            end,
                            HasC = case Has2 of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case Has3 of AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4; _ -> Has6 end
                            end,
                            HasK = case Has0 of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> Has3 end,
                            OutN = case (al_truthy(Has0) orelse al_truthy(Has2)) of
                                true -> 16;
                                false -> 5
                            end,
                            OOk = case (not al_truthy(HasEnc)) of
                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                _ ->
                                    xct_zc_span_bound_p(Op, OutN)
                            end,
                            IOk = case (not al_truthy(HasEnc)) of
                                AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                _ ->
                                    xct_zc_span_bound_p(Ip, 16)
                            end,
                            COk = case (not al_truthy(HasC)) of
                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                _ ->
                                    xct_zc_span_bound_p(Cep, Csz)
                            end,
                            KOk = case (not al_truthy(HasK)) of
                                AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9;
                                _ ->
                                    xct_zc_span_bound_p(Kp, Klen)
                            end,
                            OAe = case al_truthy(HasEnc) of
                                true -> xct_zc_buf_alloca_err(C3, Op, OutN, "out", Name);
                                false -> nil
                            end,
                            IAe = case al_truthy(HasEnc) of
                                true -> xct_zc_buf_alloca_err(C3, Ip, 16, "in", Name);
                                false -> nil
                            end,
                            CAe = case al_truthy(HasC) of
                                true -> xct_zc_buf_alloca_err(C3, Cep, Csz, "cache", Name);
                                false -> nil
                            end,
                            KAe = case al_truthy(HasK) of
                                true -> xct_zc_buf_alloca_err(C3, Kp, Klen, "key", Name);
                                false -> nil
                            end,
                            C4a = case al_truthy(OOk) of
                                true -> C3;
                                false -> xct_viol(C3, (Where ++ ": unattributed out pointer in ctx passed to " ++ Name ++ " (fail closed)"))
                            end,
                            C4b = case al_truthy(COk) of
                                true -> C4a;
                                false -> xct_viol(C4a, (Where ++ ": unattributed cache_ptr in ctx passed to " ++ Name ++ " (fail closed)"))
                            end,
                            C4c = case al_truthy(KOk) of
                                true -> C4b;
                                false -> xct_viol(C4b, (Where ++ ": unattributed key pointer in ctx passed to " ++ Name ++ " (fail closed)"))
                            end,
                            C4d = case al_truthy(IOk) of
                                true -> C4c;
                                false -> xct_viol(C4c, (Where ++ ": unattributed in pointer in ctx passed to " ++ Name ++ " (fail closed)"))
                            end,
                            C4e = case (OAe =:= nil orelse OAe =:= []) of
                                true -> C4d;
                                false -> xct_viol(C4d, (Where ++ ": " ++ OAe))
                            end,
                            C4f = case (IAe =:= nil orelse IAe =:= []) of
                                true -> C4e;
                                false -> xct_viol(C4e, (Where ++ ": " ++ IAe))
                            end,
                            C4g = case (CAe =:= nil orelse CAe =:= []) of
                                true -> C4f;
                                false -> xct_viol(C4f, (Where ++ ": " ++ CAe))
                            end,
                            C4 = case (KAe =:= nil orelse KAe =:= []) of
                                true -> C4g;
                                false -> xct_viol(C4g, (Where ++ ": " ++ KAe))
                            end,
                            KSpan = case al_truthy(KOk) of
                                true ->
                                    case (KAe =:= nil orelse KAe =:= []) of
                                        true ->
                                            xct_zc_src_span_proven_p(C4, Kp, Klen);
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            KIds = case (al_truthy(KOk) andalso (KAe =:= nil orelse KAe =:= [])) of
                                true -> xct_base_ids(Kp);
                                false -> al_cons("unk", xcb_alloca_all_ids(C4, xct_base_ids(Kp)))
                            end,
                            CtxIds = xct_base_ids(Ctx),
                            CWids = case (not al_truthy(COk)) of
                                true -> al_cons("unk", xct_zc_widen_other_allocas(C4, xct_base_ids(Cep), CtxIds));
                                false -> case (not (CAe =:= nil orelse CAe =:= [])) of
                                    true -> xct_zc_widen_other_allocas(C4, xct_base_ids(Cep), CtxIds);
                                    false -> xct_base_ids(Cep)
                                end
                            end,
                            {values, Ks0, _Kfx} = case al_truthy(Has3) of
                                true -> xct_rg_read_loop(C4, KIds, nil, nil, true);
                                false -> {values, nil, nil}
                            end,
                            C5 = case al_truthy(Has3) of
                                true ->
                                    xct_rg_write_loop(
                                        C4,
                                        CWids,
                                        nil,
                                        case (not al_truthy(KSpan)) of
                                            AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
                                            _ ->
                                                Ks0
                                        end,
                                        nil
                                    );
                                false -> C4
                            end,
                            case (not al_truthy(HasEnc)) of
                                true -> {values, C5, xct_const(0)};
                                false ->
                                    SrcOk = case al_truthy(IOk) of
                                        true ->
                                            case (IAe =:= nil orelse IAe =:= []) of
                                                true ->
                                                    case ((not (al_truthy(Has2) orelse al_truthy(Has6))) orelse
                                                        (al_truthy(COk) andalso (CAe =:= nil orelse CAe =:= []))) of
                                                        true ->
                                                            case (not al_truthy(Has0)) of
                                                                AlOr_11 when AlOr_11 =/= nil, AlOr_11 =/= false -> AlOr_11;
                                                                _ ->
                                                                    case al_truthy(KOk) of true -> (KAe =:= nil orelse KAe =:= []); false -> nil end
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end,
                                    SrcSpan = case al_truthy(SrcOk) of
                                        true ->
                                            case al_truthy(xct_zc_src_span_proven_p(C5, Ip, 16)) of
                                                true ->
                                                    case ((not (al_truthy(Has2) orelse al_truthy(Has6))) orelse
                                                        al_truthy(xct_zc_src_span_proven_p(C5, Cep, Csz))) of
                                                        true ->
                                                            case (not al_truthy(Has0)) of
                                                                AlOr_12 when AlOr_12 =/= nil, AlOr_12 =/= false -> AlOr_12;
                                                                _ ->
                                                                    xct_zc_src_span_proven_p(C5, Kp, Klen)
                                                            end;
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end,
                                    InIds0 = (xct_base_ids(Ip) ++ (case (al_truthy(Has2) orelse al_truthy(Has6)) of
    true -> xct_base_ids(Cep);
    false -> nil
end ++ case al_truthy(Has0) of
    true -> xct_base_ids(Kp);
    false -> nil
end)),
                                    InIds = case al_truthy(SrcOk) of
                                        true -> InIds0;
                                        false -> al_cons("unk", xcb_alloca_all_ids(C5, InIds0))
                                    end,
                                    OWids = case (not al_truthy(OOk)) of
                                        true -> al_cons("unk", xct_zc_widen_other_allocas(C5, xct_base_ids(Op), CtxIds));
                                        false -> case (not (OAe =:= nil orelse OAe =:= [])) of
                                            true -> xct_zc_widen_other_allocas(C5, xct_base_ids(Op), CtxIds);
                                            false -> xct_base_ids(Op)
                                        end
                                    end,
                                    {values, Cs0, _Cfx} = xct_rg_read_loop(C5, InIds, nil, nil, true),
                                    {values, xct_rg_write_loop(
    C5,
    OWids,
    nil,
    case (not al_truthy(SrcSpan)) of
        AlOr_13 when AlOr_13 =/= nil, AlOr_13 =/= false -> AlOr_13;
        _ ->
            Cs0
    end,
    nil
), xct_const(0)}
                            end
                    end
            end
    end.

%% Exact CT summary for the `--ct-leaf`-audited GCM HW leaves (`rt_aead_aes{128,256}_gcm{,_fast}_hw`) and
%% ChaCha20-Poly1305 HW leaves (`rt_aead_chacha20_avx{2,512}`) in `--ct-rt` mode only.
%% Supports `cmode = 0` (uncached), `2` (pre-expanded HIT, required + `nlen=12` for `*_fast_hw`), and `3` (init-only).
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
                    Cep = case al_truthy(GcmP) of
                        true -> maps:get(88, Wm, nil);
                        false -> nil
                    end,
                    Cmv = case al_truthy(GcmP) of
                        true -> maps:get(96, Wm, nil);
                        false -> nil
                    end,
                    Cm = case (al_truthy(GcmP) andalso al_truthy(xct_known_p(Cmv))) of
                        true -> xct_ko(Cmv);
                        false -> 0
                    end,
                    FastLeaf = ((Name =:= "rt_aead_aes128_gcm_fast_hw") orelse (Name =:= "rt_aead_aes256_gcm_fast_hw")),
                    Klen = case ((Name =:= "rt_aead_aes128_gcm_hw") orelse (Name =:= "rt_aead_aes128_gcm_fast_hw")) of
                        true -> 16;
                        false -> 32
                    end,
                    DecKnown = case al_truthy(xct_known_p(Isdec)) of
                        true ->
                            case (xct_ko(Isdec) =:= 0) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    case (xct_ko(Isdec) =:= 1) of
                                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                        _ ->
                                            case al_truthy(GcmP) of true -> (xct_ko(Isdec) =:= 2); false -> nil end
                                    end
                            end;
                        false -> nil
                    end,
                    AuxOk = case al_truthy(GcmP) of
                        true ->
                            case al_truthy(xct_known_p(maps:get(104, Wm, nil))) of
                                true ->
                                    case (xct_ko(maps:get(104, Wm, nil)) =:= 0) of
                                        true ->
                                            case al_truthy(xct_known_p(Cmv)) of
                                                true ->
                                                    case al_truthy(FastLeaf) of
                                                        true -> case (Cm =:= 2) of
                                                            true ->
                                                                case al_truthy(xct_zc_attr_ptr_p(Cep)) of
                                                                    true ->
                                                                        case al_truthy(xct_known_p(maps:get(80, Wm, nil))) of
                                                                            true ->
                                                                                (xct_ko(maps:get(80, Wm, nil)) =:= 12);
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                        false -> case (Cm =:= 0) of
                                                            true -> case al_truthy(xct_known_p(Cep)) of true -> (xct_ko(Cep) =:= 0); false -> nil end;
                                                            false -> case ((Cm =:= 2) orelse (Cm =:= 3)) of
                                                                true -> xct_zc_attr_ptr_p(Cep);
                                                                false -> nil
                                                            end
                                                        end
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
                    case (al_truthy(GcmP) andalso al_truthy(AuxOk) andalso (Cm =:= 3)) of
                        true ->
                            COk = xct_zc_span_bound_p(Cep, 1600),
                            KOk = xct_zc_span_bound_p(Kp, Klen),
                            CAe = xct_zc_buf_alloca_err(C3, Cep, 1600, "cache", Name),
                            KAe = xct_zc_buf_alloca_err(C3, Kp, Klen, "key", Name),
                            C4a = case al_truthy(COk) of
                                true -> C3;
                                false ->
                                    xct_viol(
                                        C3,
                                        (Where ++ ": unattributed cache pointer in ctx passed to " ++ Name ++ " (fail closed)")
                                    )
                            end,
                            C4b = case al_truthy(KOk) of
                                true -> C4a;
                                false -> xct_viol(C4a, (Where ++ ": unattributed key pointer in ctx passed to " ++ Name ++ " (fail closed)"))
                            end,
                            CkAe = case CAe of AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3; _ -> KAe end,
                            C4 = case (CkAe =:= nil orelse CkAe =:= []) of
                                true -> C4b;
                                false -> xct_viol(C4b, (Where ++ ": " ++ CkAe))
                            end,
                            KIds = case (al_truthy(KOk) andalso (KAe =:= nil orelse KAe =:= [])) of
                                true -> xct_base_ids(Kp);
                                false -> al_cons("unk", xcb_alloca_all_ids(C4, xct_base_ids(Kp)))
                            end,
                            CIds = case (not al_truthy(COk)) of
                                true -> al_cons("unk", xcb_alloca_all_ids(C4, xct_base_ids(Cep)));
                                false -> case (not (CAe =:= nil orelse CAe =:= [])) of
                                    true -> xcb_alloca_all_ids(C4, xct_base_ids(Cep));
                                    false -> xct_base_ids(Cep)
                                end
                            end,
                            {values, Cs, _Cfx} = xct_rg_read_loop(C4, KIds, nil, nil, true),
                            {values, xct_rg_write_loop(C4, CIds, nil, Cs, nil), xct_const(1)};
                        false ->
                            C4a_1 = case al_truthy(DecKnown) of
                                true -> C3;
                                false ->
                                    xct_viol(
                                        C3,
                                        (Where ++ ": non-constant or out-of-range isdec in ctx passed to " ++ Name ++ " (fail closed)")
                                    )
                            end,
                            C4_1 = case al_truthy(AuxOk) of
                                true -> C4a_1;
                                false ->
                                    xct_viol(
                                        C4a_1,
                                        (Where ++ ": non-zero auxiliary ctx slot outside exact ZC fast path in " ++ Name ++ " (fail closed)")
                                    )
                            end,
                            UseCache = case al_truthy(GcmP) of true -> (Cm =:= 2); false -> nil end,
                            Nlen = case al_truthy(GcmP) of
                                true -> xct_zc_len_ub(maps:get(80, Wm, nil), 1073741824);
                                false -> 12
                            end,
                            An = xct_zc_len_ub(Alen, 1073741824),
                            InN = xct_zc_len_ub(Ilen, 1073741824),
                            ZeroA = case al_truthy(xct_known_p(Alen)) of true -> (xct_ko(Alen) =:= 0); false -> nil end,
                            ZeroIn = case al_truthy(xct_known_p(Ilen)) of true -> (xct_ko(Ilen) =:= 0); false -> nil end,
                            DstOk = case al_truthy(xct_zc_span_bound_p(Outp, InN)) of
                                true ->
                                    xct_zc_span_bound_p(Tagp, 16);
                                false -> nil
                            end,
                            SrcOk = case al_truthy(case al_truthy(UseCache) of
                                true -> xct_zc_span_bound_p(Cep, 1600);
                                false -> xct_zc_span_bound_p(Kp, Klen)
                            end) of
                                true ->
                                    case al_truthy(xct_zc_span_bound_p(Np, Nlen)) of
                                        true ->
                                            case (al_truthy(ZeroA) orelse al_truthy(xct_zc_span_bound_p(Ap, An))) of
                                                true ->
                                                    case ZeroIn of
                                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                        _ ->
                                                            xct_zc_span_bound_p(Inp, InN)
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end,
                            DstAe = case xct_zc_buf_alloca_err(C4_1, Outp, InN, "out", Name) of
                                AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                _ ->
                                    xct_zc_buf_alloca_err(C4_1, Tagp, 16, "tag", Name)
                            end,
                            SrcAe = case case al_truthy(UseCache) of
                                true -> xct_zc_buf_alloca_err(C4_1, Cep, 1600, "cache", Name);
                                false -> xct_zc_buf_alloca_err(C4_1, Kp, Klen, "key", Name)
                            end of
                                AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6;
                                _ ->
                                    case xct_zc_buf_alloca_err(C4_1, Np, Nlen, "nonce", Name) of
                                        AlOr_7 when AlOr_7 =/= nil, AlOr_7 =/= false -> AlOr_7;
                                        _ ->
                                            case case al_truthy(ZeroA) of
                                                true -> nil;
                                                false -> xct_zc_buf_alloca_err(C4_1, Ap, An, "aad", Name)
                                            end of
                                                AlOr_8 when AlOr_8 =/= nil, AlOr_8 =/= false -> AlOr_8;
                                                _ ->
                                                    case al_truthy(ZeroIn) of
                                                        true -> nil;
                                                        false -> xct_zc_buf_alloca_err(C4_1, Inp, InN, "in", Name)
                                                    end
                                            end
                                    end
                            end,
                            BufAe = case DstAe of AlOr_9 when AlOr_9 =/= nil, AlOr_9 =/= false -> AlOr_9; _ -> SrcAe end,
                            C5a = case al_truthy(DstOk) of
                                true -> C4_1;
                                false ->
                                    xct_viol(
                                        C4_1,
                                        (Where ++ ": unattributed out/tag pointer in ctx passed to " ++ Name ++ " (fail closed)")
                                    )
                            end,
                            C5b = case al_truthy(SrcOk) of
                                true -> C5a;
                                false ->
                                    xct_viol(
                                        C5a,
                                        (Where ++ ": unattributed source pointer in ctx passed to " ++ Name ++ " (fail closed)")
                                    )
                            end,
                            C5 = case (BufAe =:= nil orelse BufAe =:= []) of
                                true -> C5b;
                                false -> xct_viol(C5b, (Where ++ ": " ++ BufAe))
                            end,
                            KIds_1 = case al_truthy(UseCache) of
                                true -> xct_base_ids(Cep);
                                false -> xct_base_ids(Kp)
                            end,
                            InIds0 = (KIds_1 ++ (xct_base_ids(Np) ++ (case al_truthy(ZeroA) of
    true -> nil;
    false -> xct_base_ids(Ap)
end ++ (case al_truthy(ZeroIn) of
    true -> nil;
    false -> xct_base_ids(Inp)
end ++ xct_base_ids(Tagp))))),
                            InIds = case (al_truthy(SrcOk) andalso (SrcAe =:= nil orelse SrcAe =:= [])) of
                                true -> InIds0;
                                false -> al_cons("unk", xcb_alloca_all_ids(C5, InIds0))
                            end,
                            OutIds = case (not al_truthy(DstOk)) of
                                true -> al_cons("unk", xcb_alloca_all_ids(C5, xct_base_ids(Outp)));
                                false -> case (not (DstAe =:= nil orelse DstAe =:= [])) of
                                    true -> xcb_alloca_all_ids(C5, xct_base_ids(Outp));
                                    false -> xct_base_ids(Outp)
                                end
                            end,
                            TagIds = case (not al_truthy(DstOk)) of
                                true -> al_cons("unk", xcb_alloca_all_ids(C5, xct_base_ids(Tagp)));
                                false -> case (not (DstAe =:= nil orelse DstAe =:= [])) of
                                    true -> xcb_alloca_all_ids(C5, xct_base_ids(Tagp));
                                    false -> xct_base_ids(Tagp)
                                end
                            end,
                            {values, Cs_1, _Cfx_1} = xct_rg_read_loop(C5, InIds, nil, nil, true),
                            C6 = xct_rg_write_loop(C5, OutIds, nil, Cs_1, nil),
                            OpenOnly = case al_truthy(DecKnown) of
                                true ->
                                    ((xct_ko(Isdec) =:= 1) orelse (xct_ko(Isdec) =:= 2));
                                false -> nil
                            end,
                            C7 = case al_truthy(OpenOnly) of
                                true -> C6;
                                false -> xct_rg_write_loop(C6, TagIds, nil, Cs_1, nil)
                            end,
                            Fn = maps:get("fn", C, nil),
                            PubOpen = case al_truthy(OpenOnly) of
                                true ->
                                    case xct_declass_p(C, Fn) of
                                        AlOr_10 when AlOr_10 =/= nil, AlOr_10 =/= false -> AlOr_10;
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
    StOk = xct_zc_span_bound_p(St, 32),
    ZeroB = case al_truthy(xct_known_p(Nblks)) of true -> (xct_ko(Nblks) =:= 0); false -> nil end,
    NbUb = xct_zc_len_ub(Nblks, 16777216),
    BlkN = case (NbUb =:= nil orelse NbUb =:= []) of
        true -> nil;
        false -> al_wrap((NbUb * 64))
    end,
    BlkOk = case ZeroB of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xct_zc_span_bound_p(Blk, BlkN)
    end,
    StAe = case al_truthy(StOk) of
        true -> xct_zc_buf_alloca_err(C1, St, 32, "state", Name);
        false -> nil
    end,
    BlkAe = case al_truthy(ZeroB) of
        true -> nil;
        false -> xct_zc_buf_alloca_err(C1, Blk, BlkN, "block", Name)
    end,
    C2a = case al_truthy(StOk) of
        true -> C1;
        false -> xct_viol(C1, (Where ++ ": unattributed state pointer passed to " ++ Name ++ " (fail closed)"))
    end,
    C2b = case al_truthy(BlkOk) of
        true -> C2a;
        false -> xct_viol(C2a, (Where ++ ": unattributed block pointer passed to " ++ Name ++ " (fail closed)"))
    end,
    C2 = case (not (StAe =:= nil orelse StAe =:= [])) of
        true -> xct_viol(C2b, (Where ++ ": " ++ StAe));
        false -> case (not (BlkAe =:= nil orelse BlkAe =:= [])) of
            true -> xct_viol(C2b, (Where ++ ": " ++ BlkAe));
            false -> C2b
        end
    end,
    Rids0 = case al_truthy(ZeroB) of
        true -> xct_base_ids(St);
        false -> (xct_base_ids(St) ++ xct_base_ids(Blk))
    end,
    Rids = case (al_truthy(StOk) andalso
        al_truthy(BlkOk) andalso
        (StAe =:= nil orelse StAe =:= []) andalso
        (BlkAe =:= nil orelse BlkAe =:= [])) of
        true -> Rids0;
        false -> al_cons("unk", xcb_alloca_all_ids(C2, Rids0))
    end,
    Wids = case (al_truthy(StOk) andalso (StAe =:= nil orelse StAe =:= [])) of
        true -> xct_base_ids(St);
        false -> al_cons("unk", xcb_alloca_all_ids(C2, xct_base_ids(St)))
    end,
    {values, Cs, _Cfx} = xct_rg_read_loop(C2, Rids, nil, nil, true),
    {values, xct_rg_write_loop(C2, Wids, nil, Cs, nil), xct_sec()}.

%% True when every region targeted by `rawbuf` pointer `v` has proven public header metadata (`ms == nil`).
% local
% -spec xct_zc_rawbuf_hdr_pub_p(xai_cfg_map(), any()) -> boolean().
xct_zc_rawbuf_hdr_pub_p(C, V) ->
    case al_truthy(xct_zc_rawbuf_ptr_p(C, V)) of
        true ->
            xav_list_all_p(fun(Id) -> al_null(al_at(xct_rg_get(C, Id), 0)) end, maps:keys(xct_rs(V)));
        false -> nil
    end.

%% True when `name` is one of the 4 audited context-init FFI wrappers that write public header metadata [0..24)
%% and secret key material [32..) into validated `0P@<sz>` arg #0.
% local
% -spec xct_zc_ffi_ctx_init_p(string()) -> boolean().
xct_zc_ffi_ctx_init_p(Name) ->
    ((Name =:= "rt_ffi_zc_aes128_ecb_ctx_init") orelse
        (Name =:= "rt_ffi_zc_aes256_ecb_ctx_init") orelse
        (Name =:= "rt_ffi_zc_aes128_gcm_ctx_init") orelse
        (Name =:= "rt_ffi_zc_aes256_gcm_ctx_init")).

%% Single `"rawbuf"` region id of arg #0 whose public header bit `ms == nil` survives `rt_ffi_zc_*` `name`, or nil.
%% Sound against cross-parameter aliasing (`a = b + 32`): ONLY arg #0 itself is preserved, and ONLY when either
%% (a) `name` is an audited `*_ctx_init` with `disj` (writes public header `[0..24)` directly into validated `0P@<sz>` arg #0),
%% or (b) `name` is a read-only context consumer whose runtime kernel enforces `overlaps(out, ctx) == 0` and no declared
%% output targets arg #0's region; every other `"rawbuf"` region fails closed (`ms = t`).
% local
% -spec xct_zc_ffi_keep_ctx_id(xai_cfg_map(), string(), list(), boolean()) -> string() | nil.
xct_zc_ffi_keep_ctx_id(C, Name, Args, Disj) ->
    case ((not (is_list(Args) andalso Args =/= [])) orelse
        (not ((al_truthy(Disj) andalso al_truthy(xct_zc_ffi_ctx_init_p(Name))) orelse
            al_truthy(xct_zc_ffi_ctx_read_p(Name))))) of
        true -> nil;
        false ->
            A0 = xct_arg(Args, 0),
            case (not al_truthy(xct_zc_rawbuf_hdr_pub_p(C, A0))) of
                true -> nil;
                false ->
                    Ks = maps:keys(xct_rs(A0)),
                    case (not ((is_list(Ks) andalso Ks =/= []) andalso al_null(al_cdr(Ks)))) of
                        true -> nil;
                        false ->
                            Cid = al_car(Ks),
                            case al_truthy(xct_zc_ffi_ctx_init_p(Name)) of
                                true -> Cid;
                                false ->
                                    N = xav_list_len(Args),
                                    case al_truthy(xav_list_any_p(
                                        fun(Idx) -> case (Idx < N) of
                                                true ->
                                                    begin
                                                        Ors = xct_rs(xct_arg(Args, Idx)),
                                                        ((not (Ors =:= nil orelse Ors =:= [])) andalso maps:is_key(Cid, Ors))
                                                    end;
                                                false -> nil
                                            end end,
                                        xcb_zc_ffi_out_idxs(Name)
                                    )) of
                                        true -> nil;
                                        false -> Cid
                                    end
                            end
                    end
            end
    end.

%% Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld`, taints all regions in `store`, and ALWAYS
%% invalidates unrecorded mutable globals (`"unkglb"`, `"unkdhdr"`); spares `"tcb"`/`"unkst"` only when `disj` holds,
%% and preserves public header bit `ms == nil` (still tainting `cs = t`) ONLY for `keep-ctx` (arg #0 itself).
% local
% -spec xct_zc_ffi_taint_mem(xai_cfg_map(), boolean(), string() | nil) -> xai_cfg_map().
xct_zc_ffi_taint_mem(C, Disj, KeepCtx) ->
    C1 = xav_list_fold(fun(Acc, Id) -> xct_fld_kill(Acc, Id) end, C, maps:keys(maps:get("fld", C, nil))),
    C2 = xav_list_fold(
        fun(Acc_1, Id_1) -> R = xct_rg_get(Acc_1, Id_1),
            RawP = (al_at(R, 3) =:= "rawbuf"),
            case (al_truthy(Disj) andalso (Id_1 =:= "tcb")) of
                true -> Acc_1;
                false -> case (is_list(KeepCtx) andalso
                    (Id_1 =:= KeepCtx) andalso
                    al_truthy(RawP) andalso
                    al_null(al_at(R, 0))) of
                    true -> xct_rg_put(xct_mark_dhdr(Acc_1, Id_1), Id_1, nil, true, nil, "rawbuf");
                    false -> xct_rg_put(
                        xct_mark_dhdr(Acc_1, Id_1),
                        Id_1,
                        true,
                        true,
                        nil,
                        case al_truthy(RawP) of
                            true -> "rawbuf";
                            false -> "obj"
                        end
                    )
                end
            end end,
        C1,
        maps:keys(maps:get("store", C1, nil))
    ),
    C2a = case al_truthy(maps:get("unkdhdr", C2, nil)) of
        true -> C2;
        false -> al_put(al_put(C2, "unkdhdr", true), "sver", al_wrap((al_map_get_or(C2, "sver", 0) + 1)))
    end,
    C2b = case al_truthy(maps:get("unkglb", C2a, nil)) of
        true -> C2a;
        false -> al_put(al_put(C2a, "unkglb", true), "sver", al_wrap((al_map_get_or(C2a, "sver", 0) + 1)))
    end,
    case al_truthy(Disj) of
        true -> C2b;
        false ->
            C3 = xct_rg_put(C2b, "tcb", true, true, nil, "obj"),
            case al_truthy(maps:get("unkst", C3, nil)) of
                true -> C3;
                false -> al_put(al_put(C3, "unkst", true), "sver", al_wrap((al_map_get_or(C3, "sver", 0) + 1)))
            end
    end.

%% True when `v` is a proven base pointer to an Alien string (`po == 2`, attributed non-stack, non-`l.alloca`,
%% and every target region has proven `"str"` layout).
% local
% -spec xct_cc_str_base_p(xai_cfg_map(), any()) -> boolean().
xct_cc_str_base_p(C, V) ->
    Alsz = maps:get("alsz", C, nil),
    case al_truthy(xct_zc_attr_ptr_p(V)) of
        true ->
            case (xct_po(V) =:= 2) of
                true ->
                    xav_list_all_p(
                        fun(Id) -> (((Alsz =:= nil orelse Alsz =:= []) orelse (not maps:is_key(Id, Alsz))) andalso
                                (al_at(xct_rg_get(C, Id), 3) =:= "str")) end,
                        maps:keys(xct_rs(V))
                    );
                false -> nil
            end;
        false -> nil
    end.

%% Validate one string arg of `rt_b_bytes_chacha20_*`: secret-reaching regions require proven `"str"` layout and
%% `po == 2`; the public fallback requires surviving unmodified param/literal provenance (`"val0"`) or exact `po == 2`
%% over string/literal regions (`"str"` / `"g:xstr_*"`), rejecting bit-mangled, offset, or unattributed pointers.
% local
% -spec xct_cc_str_arg(xai_cfg_map(), any(), string(), string(), string()) -> any().
xct_cc_str_arg(C, V, Role, Name, Where) ->
    C1 = xct_need_pub(C, V, (Role ++ " pointer passed to " ++ Name), Where),
    Alsz = maps:get("alsz", C1, nil),
    AttrOk = case al_truthy(xct_zc_attr_ptr_p(V)) of
        true ->
            case (Alsz =:= nil orelse Alsz =:= []) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xav_list_all_p(fun(Id) -> (not maps:is_key(Id, Alsz)) end, maps:keys(xct_rs(V)))
            end;
        false -> nil
    end,
    PubProvOk = case al_truthy(AttrOk) of
        true ->
            case (xct_zct(V) =:= "val0") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (xct_po(V) =:= 2) of
                        true ->
                            xav_list_all_p(
                                fun(Id_1) -> case (al_at(xct_rg_get(C1, Id_1), 3) =:= "str") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            xav_str_starts_with_p(Id_1, "g:xstr_")
                                    end end,
                                maps:keys(xct_rs(V))
                            );
                        false -> nil
                    end
            end;
        false -> nil
    end,
    case (not al_truthy(AttrOk)) of
        true -> {values, xct_viol(
    C1,
    (Where ++ ": unattributed or non-base " ++ Role ++ " string pointer passed to " ++ Name ++ " (fail closed)")
), true};
        false -> case al_truthy(xct_cc_str_base_p(C1, V)) of
            true -> Ids = xct_base_ids(V),
            {values, Ms, _Mfx} = xct_rg_read_meta(C1, Ids),
            {values, Cs, _Cfx} = xct_rg_read_loop(C1, Ids, 16, nil, true),
            {values, case al_truthy(Ms) of
    true -> xct_viol(C1, (Where ++ ": secret string length passed to " ++ Name));
    false -> C1
end, Cs};
            false -> case (not al_truthy(PubProvOk)) of
                true -> {values, xct_viol(
    C1,
    (Where ++ ": unattributed or non-base " ++ Role ++ " string pointer passed to " ++ Name ++ " (fail closed)")
), true};
                false -> {values, AnyS, _Afx} = xct_rg_read_loop(C1, xct_base_ids(V), nil, nil, true),
                case al_truthy(AnyS) of
                    true ->
                        {values, xct_viol(
    C1,
    (Where ++ ": unattributed or non-base " ++ Role ++ " string pointer passed to " ++ Name ++ " (fail closed)")
), true};
                    false -> {values, C1, nil}
                end
            end
        end
    end.

%% CT summary for `bytes-chacha20-block(key, counter, nonce)` and `bytes-chacha20-xor(key, counter, nonce, data)`:
%% requires public proven string bases (`po == 2`), public lengths and counter; joins content taints into fresh `str`.
% -spec xct_rt_cc_stream(xai_cfg_map(), boolean(), string(), list(), string(), string()) -> any().
xct_rt_cc_stream(C, XorP, Name, Args, Site, Where) ->
    A0 = xct_arg(Args, 0),
    A1 = xct_arg(Args, 1),
    A2 = xct_arg(Args, 2),
    A3 = case al_truthy(XorP) of
        true -> xct_arg(Args, 3);
        false -> nil
    end,
    C1 = xct_need_pub(C, A1, ("counter passed to " ++ Name), Where),
    Ln = case al_truthy(XorP) of
        true -> xct_ln(A3);
        false -> al_put(#{}, 64, true)
    end,
    {values, C2, S0} = xct_cc_str_arg(C1, A0, "key", Name, Where),
    {values, C3, S2} = xct_cc_str_arg(C2, A2, "nonce", Name, Where),
    {values, C4, S3} = case al_truthy(XorP) of
        true -> xct_cc_str_arg(C3, A3, "data", Name, Where);
        false -> {values, C3, nil}
    end,
    {values, xct_rg_put(
    C4,
    Site,
    nil,
    case S0 of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case S2 of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> S3 end
    end,
    nil,
    "str"
), xct_with_ln(xct_ptr_av(Site, "str"), Ln)}.

%% Exact `--ct-rt` CT summary for `rt_aead_chacha20_{block,xor}_hw(ctx)` (40B/56B): verifies public attributed `ctx`,
%% `outp`, `kp`, `np`, `inp`, `l.alloca` span bounds (`ilen` upper bound for XOR), secret `block_hw` `ctr`, and ret 1.
% -spec xct_rt_zc_cc_hw(xai_cfg_map(), boolean(), string(), list(), string()) -> any().
xct_rt_zc_cc_hw(C, XorP, Name, Args, Where) ->
    Ctx = xct_arg(Args, 0),
    C1 = xct_need_pub(C, Ctx, ("ctx pointer passed to " ++ Name), Where),
    CtxOk = case (xct_po(Ctx) =:= 0) of true -> xct_zc_attr_ptr_p(Ctx); false -> nil end,
    CtxSz = case al_truthy(XorP) of
        true -> 56;
        false -> 40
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
    PubOffs = case al_truthy(XorP) of
        true -> [0, 8, 16, 24, 32, 40, 48];
        false -> [0, 8, 24, 32]
    end,
    case ((not al_truthy(CtxOk)) orelse (not (CtxAe =:= nil orelse CtxAe =:= []))) of
        true -> {values, C2, xct_sec()};
        false ->
            {values, C3, Wm, Ok} = xct_zc_ctx_check(C2, xct_base_ids(Ctx), PubOffs, Name, Where, #{}, true),
            Ctrv = case al_truthy(XorP) of
                true -> maps:get(16, Wm, nil);
                false -> xct_fld_load(C3, xct_base_ids(Ctx), 16, 8)
            end,
            CtrMiss = (Ctrv =:= nil orelse Ctrv =:= []),
            C3b = case al_truthy(CtrMiss) of
                true ->
                    xct_viol(
                        C3,
                        (Where ++ ": unverified or missing ctx[16] word passed to " ++ Name ++ " (fail closed)")
                    );
                false -> C3
            end,
            case ((not al_truthy(Ok)) orelse al_truthy(CtrMiss)) of
                true -> {values, C3b, xct_sec()};
                false ->
                    Kp = maps:get(0, Wm, nil),
                    Np = maps:get(8, Wm, nil),
                    Outp = maps:get(case al_truthy(XorP) of
    true -> 40;
    false -> 24
end, Wm, nil),
                    Ilen = case al_truthy(XorP) of
                        true -> maps:get(32, Wm, nil);
                        false -> xct_const(64)
                    end,
                    Inp = case al_truthy(XorP) of
                        true -> maps:get(24, Wm, nil);
                        false -> nil
                    end,
                    ZeroIn = case al_truthy(XorP) of
                        true ->
                            case al_truthy(xct_known_p(Ilen)) of true -> (xct_ko(Ilen) =:= 0); false -> nil end;
                        false -> nil
                    end,
                    InN = xct_zc_len_ub(Ilen, 1073741824),
                    DstOk = xct_zc_span_bound_p(Outp, InN),
                    SrcOk = case al_truthy(xct_zc_span_bound_p(Kp, 32)) of
                        true ->
                            case al_truthy(xct_zc_span_bound_p(Np, 12)) of
                                true ->
                                    case (not al_truthy(XorP)) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case ZeroIn of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    xct_zc_span_bound_p(Inp, InN)
                                            end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    DstAe = xct_zc_buf_alloca_err(C3b, Outp, InN, "out", Name),
                    SrcAe = case xct_zc_buf_alloca_err(C3b, Kp, 32, "key", Name) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xct_zc_buf_alloca_err(C3b, Np, 12, "nonce", Name) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case (al_truthy(XorP) andalso (not al_truthy(ZeroIn))) of
                                        true -> xct_zc_buf_alloca_err(C3b, Inp, InN, "in", Name);
                                        false -> nil
                                    end
                            end
                    end,
                    BufAe = case DstAe of AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5; _ -> SrcAe end,
                    C4a = case al_truthy(DstOk) of
                        true -> C3b;
                        false -> xct_viol(C3b, (Where ++ ": unattributed out pointer in ctx passed to " ++ Name ++ " (fail closed)"))
                    end,
                    C4b = case al_truthy(SrcOk) of
                        true -> C4a;
                        false ->
                            xct_viol(
                                C4a,
                                (Where ++ ": unattributed source pointer in ctx passed to " ++ Name ++ " (fail closed)")
                            )
                    end,
                    C4 = case (BufAe =:= nil orelse BufAe =:= []) of
                        true -> C4b;
                        false -> xct_viol(C4b, (Where ++ ": " ++ BufAe))
                    end,
                    InIds0 = (xct_base_ids(Kp) ++ case (al_truthy(XorP) andalso (not al_truthy(ZeroIn))) of
    true -> (xct_base_ids(Np) ++ xct_base_ids(Inp));
    false -> xct_base_ids(Np)
end),
                    InIds = case (al_truthy(SrcOk) andalso (SrcAe =:= nil orelse SrcAe =:= [])) of
                        true -> InIds0;
                        false -> al_cons("unk", xcb_alloca_all_ids(C4, InIds0))
                    end,
                    OutIds = case (not al_truthy(DstOk)) of
                        true -> al_cons("unk", xcb_alloca_all_ids(C4, xct_base_ids(Outp)));
                        false -> case (not (DstAe =:= nil orelse DstAe =:= [])) of
                            true -> xcb_alloca_all_ids(C4, xct_base_ids(Outp));
                            false -> xct_base_ids(Outp)
                        end
                    end,
                    {values, Cs, _Cfx} = xct_rg_read_loop(C4, InIds, nil, nil, true),
                    Ts = case Cs of AlOr_6 when AlOr_6 =/= nil, AlOr_6 =/= false -> AlOr_6; _ -> xct_s(Ctrv) end,
                    {values, xct_rg_write_loop(C4, OutIds, nil, Ts, nil), xct_const(1)}
            end
    end.

%% Exact argument count of any `rt_ffi_zc_*` boxed `!ffi` wrapper (1..12).
% local
% -spec xct_zc_ffi_arity(string()) -> integer().
xct_zc_ffi_arity(Name) ->
    case al_truthy(xav_str_ends_with_p(Name, "_wipe")) of
        true -> 1;
        false -> case al_truthy(xav_str_ends_with_p(Name, "_init")) of
            true -> 3;
            false -> case (Name =:= "rt_ffi_zc_sha256") of
                true -> 4;
                false -> case (Name =:= "rt_ffi_zc_chacha20_hp_mask") of
                    true -> 6;
                    false -> case (Name =:= "rt_ffi_zc_chacha20_block") of
                        true -> 7;
                        false -> case (Name =:= "rt_ffi_zc_chacha20_xor") of
                            true -> 9;
                            false -> case (al_truthy(xav_str_ends_with_p(Name, "_ctx_encrypt_block")) orelse
                                al_truthy(xav_str_ends_with_p(Name, "_ctx_hp_mask"))) of
                                true -> 5;
                                false -> case ((Name =:= "rt_ffi_zc_hmac_sha256") orelse
                                    (Name =:= "rt_ffi_zc_hmac_sha256_trunc") orelse
                                    (Name =:= "rt_ffi_zc_aes128_ecb_block") orelse
                                    (Name =:= "rt_ffi_zc_aes256_ecb_block") orelse
                                    (Name =:= "rt_ffi_zc_hkdf_sha256_extract") orelse
                                    (Name =:= "rt_ffi_zc_hkdf_sha256_expand")) of
                                    true -> 6;
                                    false -> case (Name =:= "rt_ffi_zc_hkdf_sha256_expand_label") of
                                        true -> 8;
                                        false -> case ((Name =:= "rt_ffi_zc_aes128_gcm_ctx_seal") orelse
                                            (Name =:= "rt_ffi_zc_aes128_gcm_ctx_open") orelse
                                            (Name =:= "rt_ffi_zc_aes128_gcm_ctx_open_noclobb") orelse
                                            (Name =:= "rt_ffi_zc_aes256_gcm_ctx_seal") orelse
                                            (Name =:= "rt_ffi_zc_aes256_gcm_ctx_open") orelse
                                            (Name =:= "rt_ffi_zc_aes256_gcm_ctx_open_noclobb")) of
                                            true -> 11;
                                            false -> 12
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

%% True when `kind` is one of the ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds dispatched by `xct-rt-apply-zc`.
% -spec xct_rt_zc_kind_p(string()) -> boolean().
xct_rt_zc_kind_p(Kind) ->
    ((Kind =:= "hw-probe") orelse
        (Kind =:= "zc-ecb-hw") orelse
        (Kind =:= "zc-gcm-hw") orelse
        (Kind =:= "zc-cc-hw") orelse
        (Kind =:= "zc-cc-blk-hw") orelse
        (Kind =:= "zc-cc-xor-hw") orelse
        (Kind =:= "zc-shani") orelse
        (Kind =:= "zc-ffi") orelse
        (Kind =:= "hkdf") orelse
        (Kind =:= "sslot-ecb") orelse
        (Kind =:= "sslot-ecb-word") orelse
        (Kind =:= "sslot-ecb-into")).

%% Dispatch ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds from `xct-rt-apply`: `(values c result handled-p)`.
% -spec xct_rt_apply_zc(xai_cfg_map(), string(), string(), list(), string(), string()) -> any().
xct_rt_apply_zc(C, Kind, Name, Args, Site, Where) ->
    case (Kind =:= "hw-probe") of
        true -> case (not al_truthy(maps:get("rt-mode", C, nil))) of
            true ->
                {values, xct_viol(
    C,
    (Where ++ ": privileged HW probe " ++ Name ++ " forbidden outside --ct-rt (fail closed)")
), xct_top(), nil};
            false -> {values, xct_need_pub(C, xct_arg(Args, 0), ("argument passed to " ++ Name), Where), xct_pub(), true}
        end;
        false -> case (Kind =:= "zc-ecb-hw") of
            true -> case (not al_truthy(maps:get("rt-mode", C, nil))) of
                true ->
                    {values, xct_viol(
    C,
    (Where ++ ": privileged HW crypto leaf " ++ Name ++ " forbidden outside --ct-rt (fail closed)")
), xct_sec(), nil};
                false ->
                    {values, C2, R} = xct_rt_zc_ecb_hw(C, Name, Args, Where),
                    {values, C2, R, true}
            end;
            false -> case ((Kind =:= "zc-gcm-hw") orelse (Kind =:= "zc-cc-hw")) of
                true -> case (not al_truthy(maps:get("rt-mode", C, nil))) of
                    true ->
                        {values, xct_viol(
    C,
    (Where ++ ": privileged HW crypto leaf " ++ Name ++ " forbidden outside --ct-rt (fail closed)")
), xct_sec(), nil};
                    false ->
                        {values, C2_1, R_1} = xct_rt_zc_aead_hw(C, (Kind =:= "zc-gcm-hw"), Name, Args, Where),
                        {values, C2_1, R_1, true}
                end;
                false -> case ((Kind =:= "zc-cc-blk-hw") orelse (Kind =:= "zc-cc-xor-hw")) of
                    true -> case (not al_truthy(maps:get("rt-mode", C, nil))) of
                        true ->
                            {values, xct_viol(
    C,
    (Where ++ ": privileged HW crypto leaf " ++ Name ++ " forbidden outside --ct-rt (fail closed)")
), xct_sec(), nil};
                        false ->
                            {values, C2_2, R_2} = xct_rt_zc_cc_hw(C, (Kind =:= "zc-cc-xor-hw"), Name, Args, Where),
                            {values, C2_2, R_2, true}
                    end;
                    false -> case (Kind =:= "zc-shani") of
                        true -> case (not al_truthy(maps:get("rt-mode", C, nil))) of
                            true ->
                                {values, xct_viol(
    C,
    (Where ++ ": privileged HW crypto leaf " ++ Name ++ " forbidden outside --ct-rt (fail closed)")
), xct_sec(), nil};
                            false ->
                                {values, C2_3, R_3} = xct_rt_zc_shani(C, Name, Args, Where),
                                {values, C2_3, R_3, true}
                        end;
                        false -> case (Kind =:= "zc-ffi") of
                            true -> {values, C2_4, R_4} = xct_rt_zc_ffi(C, Name, Args, Where),
                            {values, C2_4, R_4, true};
                            false -> case (Kind =:= "hkdf") of
                                true -> {values, C2_5, R_5} = xct_rt_hkdf(C, Name, Args, Site, Where),
                                {values, C2_5, R_5, true};
                                false -> case (Kind =:= "sslot-ecb") of
                                    true -> {values, C2_6, R_6} = xct_rt_sslot_ecb(C, Name, Args, Site, Where),
                                    {values, C2_6, R_6, true};
                                    false -> case (Kind =:= "sslot-ecb-word") of
                                        true -> {values, C2_7, R_7} = xct_rt_sslot_ecb_word(C, Name, Args, Where),
                                        {values, C2_7, R_7, true};
                                        false -> {values, C2_8, R_8} = xct_rt_sslot_ecb_into(C, Name, Args, Site, Where),
                                        {values, C2_8, R_8, true}
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Validate exact AIR-L operand count before Level A dispatches native HKDF, SecretSlot-ECB, or `rt_ffi_zc_*` summaries.
% -spec xct_rt_air_arity_err(string(), integer()) -> string() | nil.
xct_rt_air_arity_err(Name, Got) ->
    Want = case (Name =:= "rt_b_bytes_hkdf_sha256_expand") of
        true -> 3;
        false -> case (Name =:= "rt_b_bytes_hkdf_sha256_expand_label") of
            true -> 4;
            false -> case ((Name =:= "rt_b_secret_slot_aes128_ecb") orelse (Name =:= "rt_b_secret_slot_aes256_ecb")) of
                true -> 2;
                false -> case ((Name =:= "rt_b_secret_slot_aes128_ecb_into") orelse
                    (Name =:= "rt_fbip_secret_slot_aes128_ecb_into") orelse
                    (Name =:= "rt_b_secret_slot_aes256_ecb_into") orelse
                    (Name =:= "rt_fbip_secret_slot_aes256_ecb_into")) of
                    true -> 4;
                    false -> case (Name =:= "rt_b_secret_slot_aes128_hp_mask5") of
                        true -> 3;
                        false -> case al_truthy(xav_rt_ffi_zc_public_p(Name)) of
                            true -> xct_zc_ffi_arity(Name);
                            false -> -1
                        end
                    end
                end
            end
        end
    end,
    case ((Want >= 0) andalso (not (Got =:= Want))) of
        true -> ("arity mismatch for " ++ Name ++ " (expected " ++ al_str(Want) ++ ", got " ++ al_str(Got) ++ ", fail closed)");
        false -> nil
    end.

%% Exact CT summary for all 38 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
%% public, public context headers on context-consuming calls, and taints memory (`"tcb"` spared only when disjoint).
% -spec xct_rt_zc_ffi(xai_cfg_map(), string(), list(), string()) -> any().
xct_rt_zc_ffi(C, Name, Args, Where) ->
    N = xct_zc_ffi_arity(Name),
    EnoughP = (xav_list_len(Args) >= N),
    C1 = case (not al_truthy(EnoughP)) of
        true -> xct_viol(C, (Where ++ ": missing arguments to " ++ Name ++ " (fail closed)"));
        false -> xct_rt_zc_ffi_chk(C, Args, 0, N, Name, Where)
    end,
    HasTc = xcb_zc_ffi_out_has_tc_p(Name, Args),
    Disj = case al_truthy(EnoughP) of
        true ->
            case (not al_truthy(HasTc)) of true -> xcb_zc_ffi_disjoint_p(C1, Name, Args); false -> nil end;
        false -> nil
    end,
    KeepCtx = case al_truthy(EnoughP) of
        true -> xct_zc_ffi_keep_ctx_id(C1, Name, Args, Disj);
        false -> nil
    end,
    C2 = xct_zc_ffi_taint_mem(C1, Disj, KeepCtx),
    OpenP = case xav_str_ends_with_p(Name, "_open") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xav_str_ends_with_p(Name, "_open_noclobb")
    end,
    SecRet = case al_truthy(OpenP) of
        true ->
            (not al_truthy(xct_declass_p(C, maps:get("fn", C, nil))));
        false -> nil
    end,
    {values, C2, xct_fixnum_av(SecRet)}.

%% CT summary for pure native `bytes-hkdf-sha256-expand` (3 args) & `bytes-hkdf-sha256-expand-label` (4 args).
% -spec xct_rt_hkdf(xai_cfg_map(), string(), list(), string(), string()) -> any().
xct_rt_hkdf(C, Name, Args, Site, Where) ->
    LblP = (Name =:= "rt_b_bytes_hkdf_sha256_expand_label"),
    Want = case al_truthy(LblP) of
        true -> 4;
        false -> 3
    end,
    case (xav_list_len(Args) < Want) of
        true -> {values, xct_viol(C, (Where ++ ": missing arguments to " ++ Name ++ " (fail closed)")), xct_top()};
        false ->
            A0 = xct_arg(Args, 0),
            A1 = xct_arg(Args, 1),
            A2 = xct_arg(Args, 2),
            A3 = case al_truthy(LblP) of
                true -> xct_arg(Args, 3);
                false -> nil
            end,
            C1 = xct_need_pub(
                xct_need_pub(
                    xct_need_pub(C, A0, ("secret pointer passed to " ++ Name), Where),
                    A1,
                    ("info/label pointer passed to " ++ Name),
                    Where
                ),
                A2,
                (case al_truthy(LblP) of
                    true -> "context pointer";
                    false -> "output length"
                end ++ " passed to " ++ Name),
                Where
            ),
            C2 = case al_truthy(LblP) of
                true -> xct_need_pub(C1, A3, ("output length passed to " ++ Name), Where);
                false -> C1
            end,
            Ids0 = (xct_base_ids(A0) ++ xct_base_ids(A1)),
            Ids = case al_truthy(LblP) of
                true -> (Ids0 ++ xct_base_ids(A2));
                false -> Ids0
            end,
            Ol = case al_truthy(LblP) of
                true -> A3;
                false -> A2
            end,
            Ln = case (al_truthy(xct_known_p(Ol)) andalso
                ((xct_ko(Ol) band 7) =:= 0) andalso
                ((xct_ko(Ol) bsr 3) >= 0) andalso
                ((xct_ko(Ol) bsr 3) =< 8160)) of
                true -> al_put(#{}, (xct_ko(Ol) bsr 3), true);
                false -> nil
            end,
            {values, Ms, _Mfx} = xct_rg_read_meta(C2, Ids),
            {values, Cs, _Cfx} = xct_rg_read_loop(C2, Ids, 16, nil, true),
            {values, xct_rg_put(
    case al_truthy(Ms) of
        true -> xct_viol(C2, (Where ++ ": secret string length passed to " ++ Name));
        false -> C2
    end,
    Site,
    nil,
    Cs,
    nil,
    "str"
), xct_with_ln(xct_ptr_av(Site, "str"), Ln)}
    end.

%% CT summary for `secret-slot-aes{128,256}-ecb` (2 args: handle, blk16 -> 16B secret str).
% -spec xct_rt_sslot_ecb(xai_cfg_map(), string(), list(), string(), string()) -> any().
xct_rt_sslot_ecb(C, Name, Args, Site, Where) ->
    case (xav_list_len(Args) < 2) of
        true -> {values, xct_viol(C, (Where ++ ": missing arguments to " ++ Name ++ " (fail closed)")), xct_top()};
        false ->
            A0 = xct_arg(Args, 0),
            A1 = xct_arg(Args, 1),
            C1 = xct_need_pub(
                xct_need_pub(C, A0, ("handle passed to " ++ Name), Where),
                A1,
                ("block pointer passed to " ++ Name),
                Where
            ),
            {values, Ms, _Mfx} = xct_rg_read_meta(C1, xct_base_ids(A1)),
            C2 = case al_truthy(Ms) of
                true -> xct_viol(C1, (Where ++ ": secret block length passed to " ++ Name));
                false -> C1
            end,
            {values, xct_rg_put(C2, Site, nil, true, nil, "str"), xct_with_ln(xct_ptr_av(Site, "str"), al_put(#{}, 16, true))}
    end.

%% CT summary for `secret-slot-aes{128,256}-ecb-into` (4 args: dst, handle, src, out-len -> u8-vec).
%% Preserves the packed-vector `"i64vec"` layout (public length metadata, secret bytes) and destination aliases on FBIP.
% -spec xct_rt_sslot_ecb_into(xai_cfg_map(), string(), list(), string(), string()) -> any().
xct_rt_sslot_ecb_into(C, Name, Args, Site, Where) ->
    case (xav_list_len(Args) < 4) of
        true -> {values, xct_viol(C, (Where ++ ": missing arguments to " ++ Name ++ " (fail closed)")), xct_top()};
        false ->
            A0 = xct_arg(Args, 0),
            A1 = xct_arg(Args, 1),
            A2 = xct_arg(Args, 2),
            A3 = xct_arg(Args, 3),
            C1 = xct_need_pub(
                xct_need_pub(
                    xct_need_pub(
                        xct_need_pub(C, A0, ("dst pointer passed to " ++ Name), Where),
                        A1,
                        ("handle passed to " ++ Name),
                        Where
                    ),
                    A2,
                    ("src pointer passed to " ++ Name),
                    Where
                ),
                A3,
                ("out-len passed to " ++ Name),
                Where
            ),
            Dids = xct_base_ids(A0),
            Ids = (Dids ++ xct_base_ids(A2)),
            Fb = xav_str_starts_with_p(Name, "rt_fbip_"),
            C2 = case al_truthy(xct_rg_meta_sec_p(C1, Ids, nil)) of
                true -> xct_viol(C1, (Where ++ ": secret length passed to " ++ Name));
                false -> C1
            end,
            C3 = case al_truthy(Fb) of
                true -> xct_rg_write_loop(C2, Dids, 16, true, nil);
                false -> C2
            end,
            C4 = xct_rg_put(C3, Site, nil, true, nil, "i64vec"),
            Rs = case al_truthy(Fb) of
                true -> xct_rs_union(al_put(#{}, Site, true), xct_mem_rs(A0));
                false -> al_put(#{}, Site, true)
            end,
            {values, C4, xct_with_ln(xct_with_rs(xct_ptr_av(Site, "i64vec"), Rs, nil), xct_ln(A0))}
    end.

%% CT summary for `secret-slot-aes128-hp-mask5` (3 args: handle, src, off -> guaranteed non-allocating 40-bit fixnum).
%% Fails closed on any other name (e.g. `rt_b_secret_slot_aes128_ecb_u64` which boxes BigInts on secret top 4 bits).
% -spec xct_rt_sslot_ecb_word(xai_cfg_map(), string(), list(), string()) -> any().
xct_rt_sslot_ecb_word(C, Name, Args, Where) ->
    case (not (Name =:= "rt_b_secret_slot_aes128_hp_mask5")) of
        true -> {values, xct_viol(
    C,
    (Where ++ ": " ++ Name ++ " is not constant-time (secret-dependent boxing, fail closed)")
), xct_top()};
        false -> case (xav_list_len(Args) < 3) of
            true -> {values, xct_viol(C, (Where ++ ": missing arguments to " ++ Name ++ " (fail closed)")), xct_top()};
            false -> A0 = xct_arg(Args, 0),
            A1 = xct_arg(Args, 1),
            A2 = xct_arg(Args, 2),
            C1 = xct_need_pub(
                xct_need_pub(
                    xct_need_pub(C, A0, ("handle passed to " ++ Name), Where),
                    A1,
                    ("src pointer passed to " ++ Name),
                    Where
                ),
                A2,
                ("offset passed to " ++ Name),
                Where
            ),
            C2 = case al_truthy(xct_rg_meta_sec_p(C1, xct_base_ids(A1), nil)) of
                true -> xct_viol(C1, (Where ++ ": secret length passed to " ++ Name));
                false -> C1
            end,
            {values, C2, xct_fixnum_av(true)}
        end
    end.

%% True when `rt_ffi_zc_*` wrapper `name` reads and branches on context header words `[0..24]` of argument #0 (`ctx`).
% local
% -spec xct_zc_ffi_ctx_read_p(string()) -> boolean().
xct_zc_ffi_ctx_read_p(Name) ->
    case xav_str_ends_with_p(Name, "_ctx_encrypt_block") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xav_str_ends_with_p(Name, "_ctx_hp_mask") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xav_str_ends_with_p(Name, "_ctx_seal") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xav_str_ends_with_p(Name, "_ctx_open") of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    xav_str_ends_with_p(Name, "_ctx_open_noclobb")
                            end
                    end
            end
    end.

%% True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position.
% local
% -spec xct_zc_ffi_ptr_pos_p(integer(), integer()) -> boolean().
xct_zc_ffi_ptr_pos_p(N, I) ->
    case ((N =:= 7) orelse (N =:= 9)) of
        true -> ((I =:= 0) orelse ((I >= 3) andalso ((I band 1) =:= 1)));
        false -> case ((N band 1) =:= 1) of
            true -> ((I =:= 0) orelse ((I band 1) =:= 1));
            false -> ((I band 1) =:= 0)
        end
    end.

%% Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no raw stack/TCB pointers,
%% no secret context header at arg #0 on context-consuming calls, and no secret heap targets outside rawbuf args.
% local
% -spec xct_rt_zc_ffi_chk(xai_cfg_map(), list(), integer(), integer(), string(), string()) -> xai_cfg_map().
xct_rt_zc_ffi_chk(C, Args, I, N, Name, Where) ->
    case (I >= N) of
        true -> C;
        false ->
            V = xct_arg(Args, I),
            C1 = xct_need_pub(C, V, ("argument #" ++ al_str(I) ++ " passed to " ++ Name), Where),
            CtxRd = case (I =:= 0) of true -> xct_zc_ffi_ctx_read_p(Name); false -> nil end,
            C2 = case (not al_null(xct_so(V))) of
                true -> xct_viol(
                    C1,
                    (Where ++ ": raw stack pointer argument #" ++ al_str(I) ++ " passed to " ++ Name ++ " (fail closed)")
                );
                false -> case al_truthy(xca_tc_p(V)) of
                    true -> xct_viol(
                        C1,
                        (Where ++ ": TCB pointer argument #" ++ al_str(I) ++ " passed to " ++ Name ++ " (fail closed)")
                    );
                    false -> case (al_truthy(CtxRd) andalso
                        al_truthy(xct_reach_secret_p(C1, V)) andalso
                        (not al_truthy(xct_zc_rawbuf_hdr_pub_p(C1, V)))) of
                        true -> xct_viol(
                            C1,
                            (Where ++ ": secret context header argument #0 passed to " ++ Name ++ " (fail closed)")
                        );
                        false -> case (al_truthy(xct_reach_secret_p(C1, V)) andalso
                            (not (al_truthy(xct_zc_ffi_ptr_pos_p(N, I)) andalso al_truthy(xct_zc_rawbuf_ptr_p(C1, V))))) of
                            true -> xct_viol(
                                C1,
                                (Where ++ ": argument #" ++ al_str(I) ++ " reaching secret heap data passed to " ++ Name ++ " (fail closed)")
                            );
                            false -> C1
                        end
                    end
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
            false -> case (Kind =:= "zc-ffi") of
                true -> Na = xct_zc_ffi_arity(Name),
                case (Na > Nreg) of
                    true -> al_wrap((Na - Nreg));
                    false -> 0
                end;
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
            Fname = maps:get(Lbl, maps:get("mnames", C, nil), nil),
            Afns = maps:get("afns", C, nil),
            Afn = case is_list(Fname) of
                true -> maps:get(Fname, Afns, nil);
                false -> nil
            end,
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

