% [Alien pure view (erlang) | 83 fns, 0 structs | 9 effectful]
-module(alien_mod).
-export([xa_acr_mk_manifest/9, xa_acr_man_name/1, xa_acr_man_rt_forms/1, xa_acr_man_expected_sigs/1, xa_acr_man_bridge_map/1, xa_acr_man_extra_asm_ir/1, xa_acr_man_asm_roots/1, xa_acr_man_extra_data_ir/1, xa_acr_man_data_labels/1, xa_acr_man_reloc_targets/1, xa_acr_ok/1, xa_acr_err/1, xa_acr_ok_p/1, xa_acr_param_types/2, xa_acr_all_val_types_p/1, xa_acr_collect_entry_aliases/2, xa_acr_merge_map_keys/3, xa_acr_merge_map/2, xa_acr_collect_air_data_names/2, xa_acr_prepare_manifest/1, xa_acr_validate_manifest/1, xa_acr_index_expected_sigs/2, xa_acr_scan_asm_ir/3, xa_acr_val_aliases/6, xa_acr_val_rt_forms/11, xa_acr_check_all_sigs_matched/2, xa_acr_check_asm_no_stock_coll/3, xa_acr_join_asm_names/2, xa_acr_val_asm_roots/7, xa_acr_val_data_labels/6, xa_acr_check_no_undeclared_data_lbls/2, xa_acr_val_reloc_targets/3, xa_acr_check_ir_relocs/3, xa_acr_val_bridge_map/3, xa_acr_lfunc_name_set/2, xa_acr_build_bridge_ir/4, xa_acr_filter_bridged_lfuncs/3, xa_acr_index_asm_roots/2, xa_acr_check_asm_calls_m/3, xa_acr_check_asm_calls/2, xa_acr_scan_x64_asm_refs/2, xa_acr_scan_a64_asm_refs/2, xa_acr_shake_opt_bundle/6, xa_acr_p0_stub_ir/0, xa_acr_p0_data_ir/0, xa_acr_p0_rt_forms/0, xa_acr_p0_expected_sigs/0, xa_acr_p0_manifest/0, xa_acr_p0_user_forms/0, xa_acr_build_probe/0, xa_acr_expect_reject/2, xa_acr_selftest_manifest/0, xa_acr_selftest_asm_signature/0, xa_acr_rt_qos_flag_p/1, xa_acr_rt_qos_strip_flag/2, xa_acr_rt_qos_entry/1, xa_acr_rt_qos_env_knobs/0, xa_acr_rt_qos_syscall_nr/2, xa_acr_rt_qos_stamp_forms/1, xa_acr_compile_elf_rt_qos_packed/1, xa_acr_compile_elf_o2_rt_qos_packed/1, xa_acr_compile_elf_coop_rt_qos_packed/1, xa_acr_compile_a64_elf_rt_qos_packed/1, xa_acr_compile_a64_elf_o2_rt_qos_packed/1, xa_acr_compile_a64_elf_coop_rt_qos_packed/1, xa_acr_selftest_rt_qos/0]).

%% Construct a checked P0 optional runtime manifest record bundling trusted forms, signatures,
%% bridges, handwritten assembly stubs, static data IR, declared data labels, and relocations.
xa_acr_mk_manifest(Name, RtForms, ExpectedSigs, BridgeMap, ExtraAsmIr, AsmRoots, ExtraDataIr, DataLabels, RelocTargets) ->
    [
        Name,
        RtForms,
        ExpectedSigs,
        BridgeMap,
        ExtraAsmIr,
        AsmRoots,
        ExtraDataIr,
        DataLabels,
        RelocTargets
    ].

%% Return the manifest identifier string.
xa_acr_man_name(M) ->
    al_nth(0, M).

%% Return the manifest's trusted Alien-S v2 (data ...) and (routine ...) forms.
xa_acr_man_rt_forms(M) ->
    al_nth(1, M).

%% Return the manifest's exact-signature allowlist entries: ((name param-types ret-types) ...).
xa_acr_man_expected_sigs(M) ->
    al_nth(2, M).

%% Return the manifest's user-to-runtime bridge entries: ((user-fn rt-target arity) ...).
xa_acr_man_bridge_map(M) ->
    al_nth(3, M).

%% Return the manifest's forward x86-64 handwritten ASM IR list.
xa_acr_man_extra_asm_ir(M) ->
    al_nth(4, M).

%% Return the manifest's declared handwritten ASM root entries: ((label param-types ret-types) ...).
xa_acr_man_asm_roots(M) ->
    al_nth(5, M).

%% Return the manifest's forward x86-64 static .data IR list.
xa_acr_man_extra_data_ir(M) ->
    al_nth(6, M).

%% Return the manifest's declared static .data label list.
xa_acr_man_data_labels(M) ->
    al_nth(7, M).

%% Return the manifest's declared quad-label relocation target list.
xa_acr_man_reloc_targets(M) ->
    al_nth(8, M).

%% Return (cons t val) for an internal validation success result.
xa_acr_ok(V) ->
    al_cons(true, V).

%% Return (cons nil msg) for an internal fail-closed validation error.
xa_acr_err(Msg) ->
    al_cons(nil, Msg).

%% True iff a validation result succeeded.
xa_acr_ok_p(R) ->
    ((is_list(R) andalso R =/= []) andalso (not al_null(al_car(R)))).

%% Extract parameter type strings from parsed Alien-S v2 parameter descriptors ((nm ty nil) ...).
xa_acr_param_types(Params, Acc) ->
    case (Params =:= nil orelse Params =:= []) of
        true -> lists:reverse(Acc);
        false -> xa_acr_param_types(al_cdr(Params), al_cons(al_nth(1, al_car(Params)), Acc))
    end.

%% True iff every element of a type-name list equals "val".
xa_acr_all_val_types_p(Tys) ->
    case (Tys =:= nil orelse Tys =:= []) of
        true -> true;
        false -> case (not (al_car(Tys) =:= "val")) of
            true -> nil;
            false -> xa_acr_all_val_types_p(al_cdr(Tys))
        end
    end.

%% Collect (entry ...) alias strings from parsed Alien-S v2 routine attrs.
xa_acr_collect_entry_aliases(Attrs, Acc) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            A = al_car(Attrs),
            case ((is_list(A) andalso A =/= []) andalso (al_car(A) =:= "entry")) of
                true -> xa_acr_collect_entry_aliases(al_cdr(Attrs), xa_rev_prepend(al_cdr(A), Acc));
                false -> xa_acr_collect_entry_aliases(al_cdr(Attrs), Acc)
            end
    end.

%% Merge all key-value pairs from map src into map dst (tail-recursive over src keys).
xa_acr_merge_map_keys(Ks, Src, Dst) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Dst;
        false ->
            K = al_car(Ks),
            Hit = xa_sb_get(K, Src),
            xa_acr_merge_map_keys(
                al_cdr(Ks),
                Src,
                case (Hit =:= nil orelse Hit =:= []) of
                    true -> Dst;
                    false -> xa_sb_put(K, al_cdr(Hit), Dst)
                end
            )
    end.

%% Merge map src onto map dst, overwriting matching keys.
xa_acr_merge_map(Src, Dst) ->
    xa_acr_merge_map_keys(maps:keys(Src), Src, Dst).

%% Collect label names from stock AIR (data ...) records into a membership map.
xa_acr_collect_air_data_names(Items, Acc) ->
    case (Items =:= nil orelse Items =:= []) of
        true -> Acc;
        false -> xa_acr_collect_air_data_names(al_cdr(Items), xa_sb_put(al_nth(0, al_car(Items)), true, Acc))
    end.

%% Build the complete set of stock .data and AIR (data ...) labels to prevent collisions.
% local
xa_acr_stock_data_names_from(Items) ->
    xa_acr_collect_air_data_names(
        Items,
        xa_air_m4b_collect_data_lbls(xa_air_m4b_rt_data_opts(nil, nil), #{})
    ).

%% Index trusted stock symbols once and pass the same snapshot to validation and runtime lowering.
%% Returns (validation-result . stock-raw), so no caller can supply a competing stock symbol set.
xa_acr_prepare_manifest(Man) ->
    StockRaw = xa_air_rt_full_raw_and_lbl_map(),
    al_cons(xa_acr_validate_manifest_with_stock(Man, StockRaw), StockRaw).

%% Validate a standalone optional runtime manifest using the compiler's bundled stock runtime.
xa_acr_validate_manifest(Man) ->
    al_car(xa_acr_prepare_manifest(Man)).

%% Index expected signature allowlist ((name ptypes rtypes) ...) into a map; fail closed on duplicates.
xa_acr_index_expected_sigs(Xs, Seen) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> xa_acr_ok(Seen);
        false ->
            It = al_car(Xs),
            case (not ((is_list(It) andalso It =/= []) andalso
                al_truthy(xa_air_proper_list_p(It)) andalso
                (xa_list_len(It) == 3) andalso
                is_list(al_nth(0, It)))) of
                true -> xa_acr_err("acr-manifest: malformed expected-sigs entry");
                false ->
                    Nm = al_nth(0, It),
                    case (not al_null(xa_sb_get(Nm, Seen))) of
                        true -> xa_acr_err(("acr-manifest: duplicate expected signature for " ++ Nm));
                        false -> xa_acr_index_expected_sigs(al_cdr(Xs), xa_sb_put(Nm, al_cons(al_nth(1, It), al_nth(2, It)), Seen))
                    end
            end
    end.

%% Scan normalized x86-64 IR instructions for (label name) [opcode 0] and (quad-label name) [opcode 47].
%% Returns (cons label-map reloc-list) or (xa-acr-err ...) on duplicate label definitions.
xa_acr_scan_asm_ir(Insts, Lbls, Relocs) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> xa_acr_ok(al_cons(Lbls, lists:reverse(Relocs)));
        false ->
            Ins = al_car(Insts),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            case (is_number(Op) andalso (Op == 0)) of
                true -> Nm = al_nth(1, Ins),
                case (not is_list(Nm)) of
                    true -> xa_acr_err("acr-manifest: non-string label in IR");
                    false -> case (not al_null(xa_sb_get(Nm, Lbls))) of
                        true -> xa_acr_err(("acr-manifest: duplicate IR label " ++ Nm));
                        false -> xa_acr_scan_asm_ir(al_cdr(Insts), xa_sb_put(Nm, true, Lbls), Relocs)
                    end
                end;
                false -> case (is_number(Op) andalso (Op == 47)) of
                    true -> Tgt = al_nth(1, Ins),
                    case (not is_list(Tgt)) of
                        true -> xa_acr_err("acr-manifest: non-string quad-label target in IR");
                        false -> xa_acr_scan_asm_ir(al_cdr(Insts), Lbls, al_cons(Tgt, Relocs))
                    end;
                    false -> xa_acr_scan_asm_ir(al_cdr(Insts), Lbls, Relocs)
                end
            end
    end.

%% Register and validate (entry ...) aliases for one optional routine against stock and seen sets.
xa_acr_val_aliases(Aliases, Arity, StockRt, StockData, OptLbls, SeenSyms) ->
    case (Aliases =:= nil orelse Aliases =:= []) of
        true -> xa_acr_ok(al_cons(OptLbls, SeenSyms));
        false ->
            Al = al_car(Aliases),
            case (not is_list(Al)) of
                true -> xa_acr_err("acr-manifest: non-string entry alias");
                false -> case (not al_null(xa_sb_get(Al, StockRt))) of
                    true -> xa_acr_err(("acr-manifest: entry alias collides with stock routine " ++ Al));
                    false -> case (not al_null(xa_sb_get(Al, StockData))) of
                        true -> xa_acr_err(("acr-manifest: entry alias collides with stock data " ++ Al));
                        false -> case (not al_null(xa_sb_get(Al, SeenSyms))) of
                            true -> xa_acr_err(("acr-manifest: duplicate symbol/alias " ++ Al));
                            false -> xa_acr_val_aliases(
                                al_cdr(Aliases),
                                Arity,
                                StockRt,
                                StockData,
                                xa_sb_put(Al, [Al, nil, Arity], OptLbls),
                                xa_sb_put(Al, true, SeenSyms)
                            )
                        end
                    end
                end
            end
    end.

%% Validate trusted Alien-S v2 (data ...) and (routine ...) forms against stock symbols and expected-sigs.
xa_acr_val_rt_forms(Forms, ExpSigs, StockRt, StockData, DataRev, RformsRev, OptSigs, OptLbls, SeenSyms, MatchedSigs, RtPtypes) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true ->
            xa_acr_ok(
                [
                    lists:reverse(DataRev),
                    lists:reverse(RformsRev),
                    OptSigs,
                    OptLbls,
                    SeenSyms,
                    MatchedSigs,
                    RtPtypes
                ]
            );
        false ->
            F = al_car(Forms),
            case (not ((is_list(F) andalso F =/= []) andalso al_truthy(xa_air_proper_list_p(F)))) of
                true -> xa_acr_err("acr-manifest: malformed form in rt-forms");
                false ->
                    Kw = xa_air_rt_kw_str(al_car(F)),
                    case (Kw =:= "data") of
                        true -> Dr = xa_air_parse_data(F),
                        case al_truthy(xa_air_err_p(Dr)) of
                            true -> xa_acr_err(("acr-manifest: invalid data form: " ++ al_cdr(Dr)));
                            false ->
                                Drec = al_cdr(Dr),
                                Dnm = al_nth(0, Drec),
                                case (not al_null(xa_sb_get(Dnm, StockRt))) of
                                    true -> xa_acr_err(("acr-manifest: AIR data collides with stock routine " ++ Dnm));
                                    false -> case (not al_null(xa_sb_get(Dnm, StockData))) of
                                        true -> xa_acr_err(("acr-manifest: AIR data collides with stock data " ++ Dnm));
                                        false -> case (not al_null(xa_sb_get(Dnm, SeenSyms))) of
                                            true -> xa_acr_err(("acr-manifest: duplicate AIR data symbol " ++ Dnm));
                                            false -> xa_acr_val_rt_forms(
                                                al_cdr(Forms),
                                                ExpSigs,
                                                StockRt,
                                                StockData,
                                                al_cons(Drec, DataRev),
                                                RformsRev,
                                                OptSigs,
                                                OptLbls,
                                                xa_sb_put(Dnm, true, SeenSyms),
                                                MatchedSigs,
                                                RtPtypes
                                            )
                                        end
                                    end
                                end
                        end;
                        false -> case (Kw =:= "routine") of
                            true -> Hdr = xa_air_rt_parse_routine_hdr(F),
                            Nm = al_nth(0, Hdr),
                            Params = al_nth(1, Hdr),
                            Rets = al_nth(2, Hdr),
                            Attrs = al_nth(3, Hdr),
                            Ptypes = xa_acr_param_types(Params, nil),
                            Arity = xa_list_len(Ptypes),
                            Aliases = xa_acr_collect_entry_aliases(Attrs, nil),
                            Ehit = xa_sb_get(Nm, ExpSigs),
                            case (not al_null(xa_sb_get(Nm, StockRt))) of
                                true -> xa_acr_err(("acr-manifest: routine overrides stock symbol " ++ Nm));
                                false -> case (not al_null(xa_sb_get(Nm, StockData))) of
                                    true -> xa_acr_err(("acr-manifest: routine collides with stock data " ++ Nm));
                                    false -> case (not al_null(xa_sb_get(Nm, SeenSyms))) of
                                        true -> xa_acr_err(("acr-manifest: duplicate routine " ++ Nm));
                                        false -> case (Ehit =:= nil orelse Ehit =:= []) of
                                            true -> xa_acr_err(("acr-manifest: routine not in signature allowlist: " ++ Nm));
                                            false -> case ((not (Ptypes =:= al_car(al_cdr(Ehit)))) orelse (not (Rets =:= al_cdr(al_cdr(Ehit))))) of
                                                true -> xa_acr_err(("acr-manifest: signature mismatch for routine " ++ Nm));
                                                false -> OptLbls1 = xa_sb_put(Nm, [Nm, nil, Arity], OptLbls),
                                                Seen1 = xa_sb_put(Nm, true, SeenSyms),
                                                Ar = xa_acr_val_aliases(Aliases, Arity, StockRt, StockData, OptLbls1, Seen1),
                                                case (not al_truthy(xa_acr_ok_p(Ar))) of
                                                    true -> Ar;
                                                    false ->
                                                        xa_acr_val_rt_forms(
                                                            al_cdr(Forms),
                                                            ExpSigs,
                                                            StockRt,
                                                            StockData,
                                                            DataRev,
                                                            al_cons(F, RformsRev),
                                                            xa_sb_put(Nm, Rets, OptSigs),
                                                            al_car(al_cdr(Ar)),
                                                            al_cdr(al_cdr(Ar)),
                                                            xa_sb_put(Nm, true, MatchedSigs),
                                                            xa_sb_put(Nm, al_cons(Ptypes, Rets), RtPtypes)
                                                        )
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> xa_acr_err(("acr-manifest: unsupported form kind in rt-forms: " ++ Kw))
                        end
                    end
            end
    end.

%% Ensure every allowlisted entry in expected-sigs corresponded to an actual routine in rt-forms.
xa_acr_check_all_sigs_matched(Ks, Matched) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xa_acr_ok(true);
        false -> case al_null(xa_sb_get(al_car(Ks), Matched)) of
            true -> xa_acr_err(("acr-manifest: expected-sigs routine missing from rt-forms: " ++ al_car(Ks)));
            false -> xa_acr_check_all_sigs_matched(al_cdr(Ks), Matched)
        end
    end.

%% Ensure no label defined in extra-asm-ir collides with any stock runtime or stock data symbol.
xa_acr_check_asm_no_stock_coll(Ks, StockRt, StockData) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xa_acr_ok(true);
        false -> case ((al_car(Ks) =:= "_start") orelse (al_car(Ks) =:= "xa_bss_base")) of
            true -> xa_acr_err(("acr-manifest: reserved ELF label " ++ al_car(Ks)));
            false -> case (not al_null(xa_sb_get(al_car(Ks), StockRt))) of
                true -> xa_acr_err(("acr-manifest: extra-asm-ir label collides with stock routine " ++ al_car(Ks)));
                false -> case (not al_null(xa_sb_get(al_car(Ks), StockData))) of
                    true -> xa_acr_err(("acr-manifest: extra-asm-ir label collides with stock data " ++ al_car(Ks)));
                    false -> xa_acr_check_asm_no_stock_coll(al_cdr(Ks), StockRt, StockData)
                end
            end
        end
    end.

%% Add every assembler definition to the combined text/data namespace, not only callable roots.
xa_acr_join_asm_names(Ks, Seen) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xa_acr_ok(Seen);
        false -> case (not al_null(xa_sb_get(al_car(Ks), Seen))) of
            true -> xa_acr_err(("acr-manifest: duplicate text/data label " ++ al_car(Ks)));
            false -> xa_acr_join_asm_names(al_cdr(Ks), xa_sb_put(al_car(Ks), true, Seen))
        end
    end.

%% Validate declared handwritten ASM roots against normalized extra-asm-ir labels and stock symbols.
xa_acr_val_asm_roots(Roots, AsmLbls, StockRt, StockData, OptSigs, OptLbls, SeenSyms) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> xa_acr_ok([OptSigs, OptLbls, SeenSyms]);
        false ->
            It = al_car(Roots),
            case (not ((is_list(It) andalso It =/= []) andalso
                al_truthy(xa_air_proper_list_p(It)) andalso
                (xa_list_len(It) == 3) andalso
                is_list(al_nth(0, It)) andalso
                al_truthy(xa_air_proper_list_p(al_nth(1, It))) andalso
                al_truthy(xa_air_proper_list_p(al_nth(2, It))))) of
                true -> xa_acr_err("acr-manifest: malformed asm-roots entry");
                false ->
                    Nm = al_nth(0, It),
                    Arity = xa_list_len(al_nth(1, It)),
                    Rets = al_nth(2, It),
                    case (not al_null(xa_sb_get(Nm, StockRt))) of
                        true -> xa_acr_err(("acr-manifest: asm root collides with stock routine " ++ Nm));
                        false -> case (not al_null(xa_sb_get(Nm, StockData))) of
                            true -> xa_acr_err(("acr-manifest: asm root collides with stock data " ++ Nm));
                            false -> case (not al_null(xa_sb_get(Nm, SeenSyms))) of
                                true -> xa_acr_err(("acr-manifest: duplicate asm root " ++ Nm));
                                false -> case al_null(xa_sb_get(Nm, AsmLbls)) of
                                    true -> xa_acr_err(("acr-manifest: asm root not defined in extra-asm-ir: " ++ Nm));
                                    false -> xa_acr_val_asm_roots(
                                        al_cdr(Roots),
                                        AsmLbls,
                                        StockRt,
                                        StockData,
                                        xa_sb_put(Nm, Rets, OptSigs),
                                        xa_sb_put(Nm, [Nm, nil, Arity], OptLbls),
                                        xa_sb_put(Nm, true, SeenSyms)
                                    )
                                end
                            end
                        end
                    end
            end
    end.

%% Validate declared static .data labels against extra-data-ir definitions and stock symbols.
xa_acr_val_data_labels(Dlbls, IrLbls, StockRt, StockData, SeenSyms, DeclMap) ->
    case (Dlbls =:= nil orelse Dlbls =:= []) of
        true -> xa_acr_ok(al_cons(SeenSyms, DeclMap));
        false ->
            Nm = al_car(Dlbls),
            case (not is_list(Nm)) of
                true -> xa_acr_err("acr-manifest: non-string entry in data-labels");
                false -> case ((Nm =:= "_start") orelse (Nm =:= "xa_bss_base")) of
                    true -> xa_acr_err(("acr-manifest: reserved ELF label " ++ Nm));
                    false -> case (not al_null(xa_sb_get(Nm, StockRt))) of
                        true -> xa_acr_err(("acr-manifest: data label collides with stock routine " ++ Nm));
                        false -> case (not al_null(xa_sb_get(Nm, StockData))) of
                            true -> xa_acr_err(("acr-manifest: data label collides with stock data " ++ Nm));
                            false -> case (not al_null(xa_sb_get(Nm, SeenSyms))) of
                                true -> xa_acr_err(("acr-manifest: duplicate data label " ++ Nm));
                                false -> case al_null(xa_sb_get(Nm, IrLbls)) of
                                    true -> xa_acr_err(("acr-manifest: declared data label missing from extra-data-ir: " ++ Nm));
                                    false -> xa_acr_val_data_labels(
                                        al_cdr(Dlbls),
                                        IrLbls,
                                        StockRt,
                                        StockData,
                                        xa_sb_put(Nm, true, SeenSyms),
                                        xa_sb_put(Nm, true, DeclMap)
                                    )
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Ensure every (label ...) emitted in extra-data-ir is explicitly listed in data-labels.
xa_acr_check_no_undeclared_data_lbls(Ks, DeclMap) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> xa_acr_ok(true);
        false -> case al_null(xa_sb_get(al_car(Ks), DeclMap)) of
            true -> xa_acr_err(("acr-manifest: undeclared label in extra-data-ir: " ++ al_car(Ks)));
            false -> xa_acr_check_no_undeclared_data_lbls(al_cdr(Ks), DeclMap)
        end
    end.

%% Build a membership map of declared relocation targets and verify each resolves to a known optional symbol.
xa_acr_val_reloc_targets(Targets, KnownSyms, Acc) ->
    case (Targets =:= nil orelse Targets =:= []) of
        true -> xa_acr_ok(Acc);
        false ->
            Tgt = al_car(Targets),
            case (not is_list(Tgt)) of
                true -> xa_acr_err("acr-manifest: non-string relocation target");
                false -> case al_null(xa_sb_get(Tgt, KnownSyms)) of
                    true -> xa_acr_err(("acr-manifest: unresolved relocation target " ++ Tgt));
                    false -> xa_acr_val_reloc_targets(al_cdr(Targets), KnownSyms, xa_sb_put(Tgt, true, Acc))
                end
            end
    end.

%% Ensure every (quad-label ...) found in extra-data-ir is declared in reloc-targets and resolves.
xa_acr_check_ir_relocs(IrRelocs, DeclRelocs, KnownSyms) ->
    case (IrRelocs =:= nil orelse IrRelocs =:= []) of
        true -> xa_acr_ok(true);
        false ->
            Tgt = al_car(IrRelocs),
            case al_null(xa_sb_get(Tgt, DeclRelocs)) of
                true -> xa_acr_err(("acr-manifest: undeclared quad-label relocation in extra-data-ir: " ++ Tgt));
                false -> case al_null(xa_sb_get(Tgt, KnownSyms)) of
                    true -> xa_acr_err(("acr-manifest: unresolved quad-label target in extra-data-ir: " ++ Tgt));
                    false -> xa_acr_check_ir_relocs(al_cdr(IrRelocs), DeclRelocs, KnownSyms)
                end
            end
    end.

%% Validate bridge-map entries ((user-fn rt-target arity) ...) against optional routines only.
xa_acr_val_bridge_map(Bmap, RtPtypes, SeenUsers) ->
    case (Bmap =:= nil orelse Bmap =:= []) of
        true -> xa_acr_ok(SeenUsers);
        false ->
            It = al_car(Bmap),
            case (not ((is_list(It) andalso It =/= []) andalso
                al_truthy(xa_air_proper_list_p(It)) andalso
                (xa_list_len(It) == 3) andalso
                is_list(al_nth(0, It)) andalso
                is_list(al_nth(1, It)) andalso
                is_number(al_nth(2, It)))) of
                true -> xa_acr_err("acr-manifest: malformed bridge-map entry");
                false ->
                    Ufn = al_nth(0, It),
                    Rtgt = al_nth(1, It),
                    Arity = al_nth(2, It),
                    Rhit = xa_sb_get(Rtgt, RtPtypes),
                    case (not al_null(xa_sb_get(Ufn, SeenUsers))) of
                        true -> xa_acr_err(("acr-manifest: duplicate bridge user function " ++ Ufn));
                        false -> case (Rhit =:= nil orelse Rhit =:= []) of
                            true -> xa_acr_err(("acr-manifest: bridge target is not an optional routine: " ++ Rtgt));
                            false -> case (not (xa_list_len(al_car(al_cdr(Rhit))) == Arity)) of
                                true -> xa_acr_err(("acr-manifest: bridge arity mismatch for " ++ Ufn));
                                false -> case (not al_truthy(xa_acr_all_val_types_p(al_car(al_cdr(Rhit))))) of
                                    true -> xa_acr_err(("acr-manifest: bridge target must take val parameters: " ++ Rtgt));
                                    false -> case (not (al_cdr(al_cdr(Rhit)) =:= ["val"])) of
                                        true -> xa_acr_err(("acr-manifest: bridge target must return (val): " ++ Rtgt));
                                        false -> xa_acr_val_bridge_map(al_cdr(Bmap), RtPtypes, xa_sb_put(Ufn, It, SeenUsers))
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Validate against stock labels and data indexed from the compiler's own bundled runtime.
% local
xa_acr_validate_manifest_with_stock(Man, StockRaw) ->
    case (not ((is_list(Man) andalso Man =/= []) andalso
        al_truthy(xa_air_proper_list_p(Man)) andalso
        (xa_list_len(Man) == 9) andalso
        is_list(xa_acr_man_name(Man)))) of
        true -> xa_acr_err("acr-manifest: malformed manifest record");
        false ->
            Esr = xa_acr_index_expected_sigs(xa_acr_man_expected_sigs(Man), #{}),
            case (not al_truthy(xa_acr_ok_p(Esr))) of
                true -> Esr;
                false ->
                    ExpSigs = al_cdr(Esr),
                    StockRt = xa_sb_put("_start", true, xa_sb_put("xa_bss_base", true, al_nth(3, StockRaw))),
                    StockData = xa_acr_stock_data_names_from(al_nth(0, StockRaw)),
                    Rtr = xa_acr_val_rt_forms(
                        xa_acr_man_rt_forms(Man),
                        ExpSigs,
                        StockRt,
                        StockData,
                        nil,
                        nil,
                        #{},
                        #{},
                        #{},
                        #{},
                        #{}
                    ),
                    case (not al_truthy(xa_acr_ok_p(Rtr))) of
                        true -> Rtr;
                        false ->
                            Rtv = al_cdr(Rtr),
                            OptData = al_nth(0, Rtv),
                            OptRforms = al_nth(1, Rtv),
                            OptSigs0 = al_nth(2, Rtv),
                            OptLbls0 = al_nth(3, Rtv),
                            Seen0 = al_nth(4, Rtv),
                            MatchedSigs = al_nth(5, Rtv),
                            RtPtypes = al_nth(6, Rtv),
                            Msr = xa_acr_check_all_sigs_matched(maps:keys(ExpSigs), MatchedSigs),
                            case (not al_truthy(xa_acr_ok_p(Msr))) of
                                true -> Msr;
                                false ->
                                    AsmNorm = xa_norm_insts(xa_acr_man_extra_asm_ir(Man)),
                                    Asr = xa_acr_scan_asm_ir(AsmNorm, #{}, nil),
                                    case (not al_truthy(xa_acr_ok_p(Asr))) of
                                        true -> Asr;
                                        false ->
                                            AsmLbls = al_car(al_cdr(Asr)),
                                            AsmNames = maps:keys(AsmLbls),
                                            Acr = xa_acr_check_asm_no_stock_coll(AsmNames, StockRt, StockData),
                                            Asj = xa_acr_join_asm_names(AsmNames, Seen0),
                                            case (not (al_truthy(xa_acr_ok_p(Acr)) andalso
                                                al_truthy(xa_acr_ok_p(Asj)) andalso
                                                al_null(al_cdr(al_cdr(Asr))))) of
                                                true ->
                                                    case (not al_truthy(xa_acr_ok_p(Acr))) of
                                                        true -> Acr;
                                                        false -> case (not al_truthy(xa_acr_ok_p(Asj))) of
                                                            true -> Asj;
                                                            false -> xa_acr_err("acr-manifest: quad-label outside data")
                                                        end
                                                    end;
                                                false ->
                                                    Arr = xa_acr_val_asm_roots(
                                                        xa_acr_man_asm_roots(Man),
                                                        AsmLbls,
                                                        StockRt,
                                                        StockData,
                                                        OptSigs0,
                                                        OptLbls0,
                                                        Seen0
                                                    ),
                                                    case (not al_truthy(xa_acr_ok_p(Arr))) of
                                                        true -> Arr;
                                                        false ->
                                                            Arv = al_cdr(Arr),
                                                            OptSigs = al_nth(0, Arv),
                                                            OptLbls = al_nth(1, Arv),
                                                            Seen1 = al_cdr(Asj),
                                                            DataNorm = xa_norm_insts(xa_acr_man_extra_data_ir(Man)),
                                                            Dsr = xa_acr_scan_asm_ir(DataNorm, #{}, nil),
                                                            case (not al_truthy(xa_acr_ok_p(Dsr))) of
                                                                true -> Dsr;
                                                                false ->
                                                                    IrDlbls = al_car(al_cdr(Dsr)),
                                                                    IrRelocs = al_cdr(al_cdr(Dsr)),
                                                                    Dlr = xa_acr_val_data_labels(xa_acr_man_data_labels(Man), IrDlbls, StockRt, StockData, Seen1, #{}),
                                                                    case (not al_truthy(xa_acr_ok_p(Dlr))) of
                                                                        true -> Dlr;
                                                                        false ->
                                                                            Seen2 = al_car(al_cdr(Dlr)),
                                                                            DeclDlbls = al_cdr(al_cdr(Dlr)),
                                                                            Udr = xa_acr_check_no_undeclared_data_lbls(maps:keys(IrDlbls), DeclDlbls),
                                                                            case (not al_truthy(xa_acr_ok_p(Udr))) of
                                                                                true -> Udr;
                                                                                false ->
                                                                                    Rtr2 = xa_acr_val_reloc_targets(xa_acr_man_reloc_targets(Man), Seen2, #{}),
                                                                                    case (not al_truthy(xa_acr_ok_p(Rtr2))) of
                                                                                        true -> Rtr2;
                                                                                        false ->
                                                                                            Irr = xa_acr_check_ir_relocs(IrRelocs, al_cdr(Rtr2), Seen2),
                                                                                            case (not al_truthy(xa_acr_ok_p(Irr))) of
                                                                                                true -> Irr;
                                                                                                false ->
                                                                                                    Bmr = xa_acr_val_bridge_map(xa_acr_man_bridge_map(Man), RtPtypes, #{}),
                                                                                                    case (not al_truthy(xa_acr_ok_p(Bmr))) of
                                                                                                        true -> Bmr;
                                                                                                        false -> xa_acr_ok([OptData, OptRforms, OptSigs, OptLbls, AsmNorm, DataNorm, al_cdr(Bmr)])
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

%% Build a membership set of AIR-L function names present in Stage 1 lfuncs.
xa_acr_lfunc_name_set(Lfuncs, Acc) ->
    case (Lfuncs =:= nil orelse Lfuncs =:= []) of
        true -> Acc;
        false -> xa_acr_lfunc_name_set(al_cdr(Lfuncs), xa_sb_put(xa_air_fn_name(al_car(Lfuncs)), true, Acc))
    end.

%% Verify every manifest bridge exists in Stage 1 fn-lbl-map and lfuncs with exact matching arity,
%% returning forward x86-64 tail-jump trampoline IR ((label flbl) (jmp rt-target) ...).
xa_acr_build_bridge_ir(Bmap, FnLblMap, LfuncSet, Acc) ->
    case (Bmap =:= nil orelse Bmap =:= []) of
        true -> xa_acr_ok(lists:reverse(Acc));
        false ->
            It = al_car(Bmap),
            Ufn = al_nth(0, It),
            Rtgt = al_nth(1, It),
            Arity = al_nth(2, It),
            Fhit = xa_sb_get(Ufn, FnLblMap),
            case (Fhit =:= nil orelse Fhit =:= []) of
                true -> xa_acr_err(("acr-adapter: bridged user function missing from Stage 1 fn-lbl-map: " ++ Ufn));
                false -> case al_null(xa_sb_get(Ufn, LfuncSet)) of
                    true -> xa_acr_err(("acr-adapter: bridged user function missing from Stage 1 lfuncs (check inlining): " ++ Ufn));
                    false -> case (not (al_nth(2, al_cdr(Fhit)) == Arity)) of
                        true -> xa_acr_err(("acr-adapter: Stage 1 arity mismatch for bridged user function " ++ Ufn));
                        false -> Flbl = al_nth(0, al_cdr(Fhit)),
                        xa_acr_build_bridge_ir(al_cdr(Bmap), FnLblMap, LfuncSet, xa_asm(Acc, label(Flbl), jmp(Rtgt)))
                    end
                end
            end
    end.

%% Remove bridged placeholder functions from Stage 1 lfuncs so their stub bodies are never emitted.
xa_acr_filter_bridged_lfuncs(Lfuncs, BridgeMapByUser, Acc) ->
    case (Lfuncs =:= nil orelse Lfuncs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Fn = al_car(Lfuncs),
            Nm = xa_air_fn_name(Fn),
            xa_acr_filter_bridged_lfuncs(
                al_cdr(Lfuncs),
                BridgeMapByUser,
                case (not al_null(xa_sb_get(Nm, BridgeMapByUser))) of
                    true -> Acc;
                    false -> al_cons(Fn, Acc)
                end
            )
    end.

%% Index handwritten ASM root signatures into a map (name -> root-entry) for O(1) call-site lookup.
xa_acr_index_asm_roots(Roots, Acc) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> Acc;
        false -> xa_acr_index_asm_roots(al_cdr(Roots), xa_sb_put(al_car(al_car(Roots)), al_car(Roots), Acc))
    end.

%% Check explicit native ABI argument types, including the exact count.
% local
xa_acr_asm_args_match(Args, Types, Table) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> (Types =:= nil orelse Types =:= []);
        false -> case (Types =:= nil orelse Types =:= []) of
            true -> nil;
            false -> case (xa_air_v_op_type(al_car(Args), Table) =:= al_car(Types)) of
                true -> xa_acr_asm_args_match(al_cdr(Args), al_cdr(Types), Table);
                false -> nil
            end
        end
    end.

%% AIR's built-in verifier does not enforce handwritten call.rt signatures.
% local
xa_acr_asm_signature_ok(Args, Rets, Table, RootsM) ->
    Root = xa_sb_get_val(xa_air_v_callee_name(Args), RootsM),
    case (Root =:= nil orelse Root =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_nth(2, Root) =:= Rets) of
                true ->
                    xa_acr_asm_args_match(al_cdr(Args), al_nth(1, Root), Table);
                false -> nil
            end
    end.

%% Walk all instructions in one AIR-L block and fail closed on any ASM root signature mismatch.
% local
xa_acr_check_asm_insts(Is, I, N, Table, RootsM, Pfx) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = xa_air_v_inst_at(Is, I),
            Op = xa_air_inst_op(Ins),
            case (al_truthy(xa_air_v_any_call_op_p(Op)) andalso
                (not al_truthy(xa_acr_asm_signature_ok(
                    xa_air_inst_args(Ins),
                    xa_acr_param_types(xa_air_inst_dsts(Ins), nil),
                    Table,
                    RootsM
                )))) of
                true -> error((Pfx ++ (": ASM call signature mismatch: " ++ xa_air_v_callee_name(xa_air_inst_args(Ins)))));
                false -> xa_acr_check_asm_insts(Is, al_wrap((I + 1)), N, Table, RootsM, Pfx)
            end
    end.

%% Tail calls use the enclosing ABI return type instead of lowered destinations.
% local
xa_acr_check_asm_blocks(Bs, I, N, Table, Rets, RootsM, Pfx) ->
    case (I >= N) of
        true -> true;
        false ->
            B = xa_air_v_blk_at(Bs, I),
            Is = xa_air_blk_insts(B),
            Term = xa_air_blk_term(B),
            Op = xa_air_term_op(Term),
            xa_acr_check_asm_insts(Is, 0, xa_air_v_ninsts(Is), Table, RootsM, Pfx),
            case (((Op =:= "tailcall.rt") orelse (Op =:= "tailcall") orelse (Op =:= "tailcall.u")) andalso
                (not al_truthy(xa_acr_asm_signature_ok(xa_air_term_args(Term), Rets, Table, RootsM)))) of
                true -> error((Pfx ++ (": ASM tailcall signature mismatch: " ++ xa_air_v_callee_name(xa_air_term_args(Term)))));
                false -> xa_acr_check_asm_blocks(Bs, al_wrap((I + 1)), N, Table, Rets, RootsM, Pfx)
            end
    end.

%% Walk every lowered optional routine against the indexed handwritten ASM root map with error prefix pfx.
xa_acr_check_asm_calls_m(Fs, RootsM, Pfx) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> true;
        false ->
            F = al_car(Fs),
            Bs = xa_air_fn_blocks(F),
            xa_acr_check_asm_blocks(
                Bs,
                0,
                xa_air_v_nblks(Bs),
                xa_air_fn_valtbl(F),
                xa_air_fn_rets(F),
                RootsM,
                Pfx
            ),
            xa_acr_check_asm_calls_m(al_cdr(Fs), RootsM, Pfx)
    end.

%% Check all handwritten call boundaries before emitting native code.
xa_acr_check_asm_calls(Fs, Roots) ->
    xa_acr_check_asm_calls_m(Fs, xa_acr_index_asm_roots(Roots, #{}), "acr-adapter").

%% Match one normalized 6-instruction xa-rt-data-bclo record at the head of xs; returns (list clbl flbl tail) or nil.
% local
xa_acr_data_bclo_at_p(Xs) ->
    case ((Xs =:= nil orelse Xs =:= []) orelse al_null(al_cdr(Xs)) orelse al_null(al_cdr(al_cdr(Xs)))) of
        true -> nil;
        false ->
            I0 = al_car(Xs),
            Xs1 = al_cdr(Xs),
            I1 = al_car(Xs1),
            Xs2 = al_cdr(Xs1),
            I2 = al_car(Xs2),
            Xs3 = al_cdr(Xs2),
            case ((is_list(I0) andalso I0 =/= []) andalso
                (al_car(I0) =:= 0) andalso
                is_list(al_nth(1, I0)) andalso
                (is_list(I1) andalso I1 =/= []) andalso
                (al_car(I1) =:= 46) andalso
                (al_nth(1, I1) =:= 10272) andalso
                (is_list(I2) andalso I2 =/= []) andalso
                (al_car(I2) =:= 47) andalso
                is_list(al_nth(1, I2)) andalso
                (is_list(Xs3) andalso Xs3 =/= []) andalso
                al_pairp(al_cdr(Xs3)) andalso
                al_pairp(al_cdr(al_cdr(Xs3)))) of
                true ->
                    I3 = al_car(Xs3),
                    Xs4 = al_cdr(Xs3),
                    I4 = al_car(Xs4),
                    Xs5 = al_cdr(Xs4),
                    I5 = al_car(Xs5),
                    case ((is_list(I3) andalso I3 =/= []) andalso
                        (al_car(I3) =:= 46) andalso
                        (is_list(I4) andalso I4 =/= []) andalso
                        (al_car(I4) =:= 46) andalso
                        (al_nth(1, I4) =:= 0) andalso
                        (is_list(I5) andalso I5 =/= []) andalso
                        (al_car(I5) =:= 46) andalso
                        (al_nth(1, I5) =:= 7)) of
                        true -> [al_nth(1, I0), al_nth(1, I2), al_cdr(Xs5)];
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Scan normalized static .data IR into (cons bclo-target-map non-bclo-relocs) for optional runtime shaking.
% local
xa_acr_scan_data_bclos(Xs, BcloM, ExtraRelocs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> al_cons(BcloM, ExtraRelocs);
        false ->
            Hit = xa_acr_data_bclo_at_p(Xs),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true ->
                    xa_acr_scan_data_bclos(
                        al_nth(2, Hit),
                        xa_sb_put(al_nth(0, Hit), al_nth(1, Hit), BcloM),
                        ExtraRelocs
                    );
                false ->
                    Ins = al_car(Xs),
                    xa_acr_scan_data_bclos(
                        al_cdr(Xs),
                        BcloM,
                        case ((is_list(Ins) andalso Ins =/= []) andalso (al_car(Ins) =:= 47) andalso is_list(al_nth(1, Ins))) of
                            true -> al_cons(al_nth(1, Ins), ExtraRelocs);
                            false -> ExtraRelocs
                        end
                    )
            end
    end.

%% Keep all non-bclo static .data items and only bclo records whose target routine survived tree-shaking.
% local
xa_acr_shake_data_norm(Xs, Visited, AliasM0, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Hit = xa_acr_data_bclo_at_p(Xs),
            case (not (Hit =:= nil orelse Hit =:= [])) of
                true ->
                    Flbl = al_nth(1, Hit),
                    Canon = xa_sb_get_val(Flbl, AliasM0),
                    Keep = case (Canon =:= nil orelse Canon =:= []) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            xa_sb_has_p(Canon, Visited)
                    end,
                    case al_truthy(Keep) of
                        true ->
                            Xs1 = al_cdr(Xs),
                            Xs2 = al_cdr(Xs1),
                            Xs3 = al_cdr(Xs2),
                            Xs4 = al_cdr(Xs3),
                            Xs5 = al_cdr(Xs4),
                            xa_acr_shake_data_norm(
                                al_nth(2, Hit),
                                Visited,
                                AliasM0,
                                [al_car(Xs5) | [al_car(Xs4) | [al_car(Xs3) | [al_car(Xs2) | [al_car(Xs1) | al_cons(al_car(Xs), Acc)]]]]]
                            );
                        false -> xa_acr_shake_data_norm(al_nth(2, Hit), Visited, AliasM0, Acc)
                    end;
                false -> xa_acr_shake_data_norm(al_cdr(Xs), Visited, AliasM0, al_cons(al_car(Xs), Acc))
            end
    end.

%% Map each bclo label clbl in bclo-m to the canonical optional routine name of its target flbl.
% local
xa_acr_add_bclo_aliases(Ks, BcloM, AliasM0, AliasM) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> AliasM;
        false ->
            Clbl = al_car(Ks),
            Flbl = xa_sb_get_val(Clbl, BcloM),
            Canon = case is_list(Flbl) of
                true -> xa_sb_get_val(Flbl, AliasM0);
                false -> nil
            end,
            xa_acr_add_bclo_aliases(
                al_cdr(Ks),
                BcloM,
                AliasM0,
                case (Canon =:= nil orelse Canon =:= []) of
                    true -> AliasM;
                    false -> xa_sb_put(Clbl, Canon, AliasM)
                end
            )
    end.

%% Map every fn-lbl-map key (e.g. __acr_b_*) whose target routine is in alias-m0 to that canonical routine name.
% local
xa_acr_add_fnlbl_aliases(Ks, FnLblMap, AliasM0, AliasM) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> AliasM;
        false ->
            K = al_car(Ks),
            Ent = xa_sb_get_val(K, FnLblMap),
            Rtgt = case (is_list(Ent) andalso Ent =/= []) of
                true -> al_nth(0, Ent);
                false -> nil
            end,
            Canon = case is_list(Rtgt) of
                true -> xa_sb_get_val(Rtgt, AliasM0);
                false -> nil
            end,
            xa_acr_add_fnlbl_aliases(
                al_cdr(Ks),
                FnLblMap,
                AliasM0,
                case (Canon =:= nil orelse Canon =:= []) of
                    true -> AliasM;
                    false -> xa_sb_put(K, Canon, AliasM)
                end
            )
    end.

%% Collect all string label references from normalized x86-64 handwritten ASM IR (jcc, jmp, call, rip-rel, quad-label).
xa_acr_scan_x64_asm_refs(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> -1
            end,
            case ((Op =:= 5) orelse (Op =:= 15) orelse (Op =:= 16)) of
                true -> T2 = al_nth(2, Ins),
                xa_acr_scan_x64_asm_refs(
                    al_cdr(Insts),
                    case is_list(T2) of
                        true -> al_cons(T2, Acc);
                        false -> Acc
                    end
                );
                false -> case ((Op =:= 7) orelse (Op =:= 9) orelse (Op =:= 17) orelse (Op =:= 47)) of
                    true -> T1 = al_nth(1, Ins),
                    xa_acr_scan_x64_asm_refs(
                        al_cdr(Insts),
                        case is_list(T1) of
                            true -> al_cons(T1, Acc);
                            false -> Acc
                        end
                    );
                    false -> xa_acr_scan_x64_asm_refs(al_cdr(Insts), Acc)
                end
            end
    end.

%% Collect all string label references from AArch64 handwritten ASM IR (branches, calls, adr, reloc words).
xa_acr_scan_a64_asm_refs(Insts, Acc) ->
    case (Insts =:= nil orelse Insts =:= []) of
        true -> Acc;
        false ->
            Ins = al_car(Insts),
            Op = case (is_list(Ins) andalso Ins =/= []) of
                true -> al_car(Ins);
                false -> nil
            end,
            case ((Op =:= b) orelse
                (Op =:= 'b-far') orelse
                (Op =:= bl) orelse
                (Op =:= 'u64-lbl') orelse
                (Op =:= addr)) of
                true -> T1 = al_nth(1, Ins),
                xa_acr_scan_a64_asm_refs(
                    al_cdr(Insts),
                    case is_list(T1) of
                        true -> al_cons(T1, Acc);
                        false -> Acc
                    end
                );
                false -> case ((Op =:= bcond) orelse
                    (Op =:= 'bcond-far') orelse
                    (Op =:= cbz) orelse
                    (Op =:= cbnz) orelse
                    (Op =:= 'cbz-far') orelse
                    (Op =:= 'cbnz-far') orelse
                    (Op =:= 'adr-lbl') orelse
                    (Op =:= 'adr-lbl-add') orelse
                    (Op =:= 'adr-ldr-x')) of
                    true -> T2 = al_nth(2, Ins),
                    xa_acr_scan_a64_asm_refs(
                        al_cdr(Insts),
                        case is_list(T2) of
                            true -> al_cons(T2, Acc);
                            false -> Acc
                        end
                    );
                    false -> case ((Op =:= tbz) orelse
                        (Op =:= tbnz) orelse
                        (Op =:= 'tbz-far') orelse
                        (Op =:= 'tbnz-far') orelse
                        (Op =:= 'adr-str-x')) of
                        true -> T3 = al_nth(3, Ins),
                        xa_acr_scan_a64_asm_refs(
                            al_cdr(Insts),
                            case is_list(T3) of
                                true -> al_cons(T3, Acc);
                                false -> Acc
                            end
                        );
                        false -> xa_acr_scan_a64_asm_refs(al_cdr(Insts), Acc)
                    end
                end
            end
    end.

%% Pre-shake optional ACR Alien-S v2 routine forms and static .data bclo records before lowering.
%% Returns (list kept-rforms kept-data-norm visited) containing every routine reachable from user code,
%% bclo refs, handwritten ASM stubs, and non-bclo static .data relocations.
xa_acr_shake_opt_bundle(OptRforms, DataNorm, AsmRefs, UserRefs, FnLblMap, Target) ->
    Ds = xa_acr_scan_data_bclos(DataNorm, #{}, nil),
    BcloM = al_car(Ds),
    ExtraRelocs = al_cdr(Ds),
    Maps = xa_air_rt_raw_build_maps_and_lbls(OptRforms, #{}, #{}, #{}, nil, #{}),
    BodyM = al_nth(0, Maps),
    AliasM0 = al_nth(1, Maps),
    AliasM1 = xa_acr_add_bclo_aliases(maps:keys(BcloM), BcloM, AliasM0, AliasM0),
    AliasM = xa_acr_add_fnlbl_aliases(maps:keys(FnLblMap), FnLblMap, AliasM0, AliasM1),
    Wl0 = xa_rev_prepend(AsmRefs, xa_rev_prepend(ExtraRelocs, UserRefs)),
    Visited = xa_air_rt_raw_worklist(Wl0, #{}, AliasM, BodyM, Target, #{}),
    KeptRforms = xa_air_rt_raw_filter_forms(OptRforms, Visited, nil),
    KeptData = xa_acr_shake_data_norm(DataNorm, Visited, AliasM0, nil),
    [KeptRforms, KeptData, Visited].

%% Compile user-forms with a validated optional manifest via sequential M4b Stage 1, untouched stock Stage 2,
%% live-lowered optional routines (zero x64 template lookup), Stage 3 user emission, and extended .data ELF finish.
% local
% !caps: (!jit !io !try)
xa_acr_compile_bundle(UserForms, Man) ->
    Vr = xa_acr_validate_manifest(Man),
    case (not al_truthy(xa_acr_ok_p(Vr))) of
        true -> error(al_cdr(Vr));
        false ->
            Vv = al_cdr(Vr),
            OptData = al_nth(0, Vv),
            OptRforms = al_nth(1, Vv),
            OptSigs = al_nth(2, Vv),
            OptLbls = al_nth(3, Vv),
            AsmNorm = al_nth(4, Vv),
            DataNorm = al_nth(5, Vv),
            BridgeByUser = al_nth(6, Vv),
            S1 = xa_air_m4b_stage1_user(UserForms, "all", true, true, nil),
            TopFn = al_nth(0, S1),
            FnLblMap = al_nth(1, S1),
            Cmod0b = al_nth(2, S1),
            DataMap = al_nth(3, S1),
            Lmod = al_nth(4, S1),
            UsesJitP = al_nth(5, S1),
            BcloRefs0 = al_nth(6, S1),
            case al_truthy(UsesJitP) of
                true -> error("acr-adapter: P0 prototype rejects JIT-host compilation");
                false ->
                    Lfuncs0 = xa_air_mod_funcs(Lmod),
                    LfSet = xa_acr_lfunc_name_set(Lfuncs0, #{}),
                    Br = xa_acr_build_bridge_ir(xa_acr_man_bridge_map(Man), FnLblMap, LfSet, nil),
                    case (not al_truthy(xa_acr_ok_p(Br))) of
                        true -> error(al_cdr(Br));
                        false ->
                            BridgeIr = al_cdr(Br),
                            UserLfuncs = xa_acr_filter_bridged_lfuncs(Lfuncs0, BridgeByUser, nil),
                            LmodStock = xa_air_mk_mod(xa_air_mod_name(Lmod), xa_air_mod_data(Lmod), UserLfuncs, xa_air_mod_attrs(Lmod)),
                            S2 = xa_air_m4b_stage2_rt_opts(LmodStock, Cmod0b, nil, BcloRefs0, nil),
                            Cmod0d = al_nth(0, S2),
                            Sst2 = al_nth(1, S2),
                            BcloRefs = al_nth(2, S2),
                            MergedSigs = xa_acr_merge_map(OptSigs, xa_air_rt_default_sigs()),
                            MergedLbls = xa_acr_merge_map(OptLbls, xa_air_rt_full_fn_lbl_map()),
                            OptFns0 = xa_air_rt_lower_routines(OptRforms, "x86-64", MergedSigs),
                            OptFns = xa_air_l_fix_effects_opts(OptFns0, true),
                            AsmOk = xa_acr_check_asm_calls(OptFns, xa_acr_man_asm_roots(Man)),
                            OptLmod = xa_air_mk_mod(xa_acr_man_name(Man), OptData, OptFns, ["privileged"]),
                            Ver = xa_air_verify_mod_opts(OptLmod, true),
                            case al_null(al_nth(0, Ver)) of
                                true -> error(("acr-adapter: optional AIR verification failed: " ++ xa_be_x64_join_errs(al_nth(1, Ver))));
                                false ->
                                    OptDm = xa_be_x64_build_data_map_loop(OptData, #{}),
                                    Opr = xa_air_compile_fns_loop(OptFns, MergedLbls, OptDm, Cmod0d, nil, Sst2),
                                    CmodOpt = al_car(Opr),
                                    SstOpt0 = al_cdr(Opr),
                                    SstOpt1 = case (AsmNorm =:= nil orelse AsmNorm =:= []) of
                                        true -> SstOpt0;
                                        false -> xa_stream_add_ir(AsmNorm, 4194304, SstOpt0)
                                    end,
                                    SstOpt = case (BridgeIr =:= nil orelse BridgeIr =:= []) of
                                        true -> SstOpt1;
                                        false -> xa_stream_add_ir(BridgeIr, 4194304, SstOpt1)
                                    end,
                                    Ipr = xa_air_m4b_stage3_compile(UserLfuncs, FnLblMap, DataMap, CmodOpt, TopFn, SstOpt),
                                    Modf = al_car(Ipr),
                                    Sstf = al_cdr(Ipr),
                                    BcloRefsF = xa_air_m4b_merge_bclos(BcloRefs, xa_air_rt_collect_bclo_refs(nil, Modf)),
                                    Rtdata0 = xa_air_m4b_rt_data_opts(BcloRefsF, nil),
                                    Rtdata = case (DataNorm =:= nil orelse DataNorm =:= []) of
                                        true -> Rtdata0;
                                        false -> xa_append_fast(Rtdata0, al_cons([xa_op_id("align8")], DataNorm))
                                    end,
                                    Udata = xa_build_user_data(Modf),
                                    xa_stream_finish_elf_opts(Sstf, Rtdata, Udata, 0, nil)
                            end
                    end
            end
    end.

%% Handwritten x86-64 leaf stub rt_acr_probe_stub(a: i64 in rdi, b: i64 in rsi) -> (a * 3) + b + 7.
xa_acr_p0_stub_ir() ->
    lists:reverse(xa_asm(
    nil,
    label("rt_acr_probe_stub"),
    mov_rr(0, 7),
    add_rr(0, 7),
    add_rr(0, 7),
    add_rr(0, 6),
    add_ri(0, 7),
    ret()
)).

%% Private P0 static .data IR with scalar word, mutable state, data-to-data relocs, and data-to-code reloc.
xa_acr_p0_data_ir() ->
    lists:reverse(xa_asm(
    nil,
    align8(),
    label("acr_probe_magic"),
    quad_data(322420463),
    label("acr_probe_state"),
    quad_data(100),
    label("acr_probe_table"),
    quad_label("acr_probe_magic"),
    quad_label("acr_probe_state"),
    quad_label("rt_acr_probe_stub")
)).

%% Trusted bundled Alien-S v2 P0 fixture forms proving live lowering, AIR data, static relocs, and ASM dispatch.
xa_acr_p0_rt_forms() ->
    [
        [data, "acr_d_probe_bytes", "raw", [66, 69, 65, 77, 48]],
        [
            routine,
            "rt_acr_probe_helper",
            [[x, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [
                'let*',
                [
                    [tbl, i64, ['sym-addr', "acr_probe_table"]],
                    [magic_p, i64, [load, i64, ['i64->ptr', tbl], 0]],
                    [state_p, i64, [load, i64, ['i64->ptr', tbl], 8]],
                    [stub_p, i64, [load, i64, ['i64->ptr', tbl], 16]],
                    [stub_sym, i64, ['sym-addr', "rt_acr_probe_stub"]],
                    [magic, i64, [load, i64, ['i64->ptr', magic_p], 0]],
                    [old_s, i64, [load, i64, ['i64->ptr', state_p], 0]],
                    [bp, i64, ['val->i64', [data, "acr_d_probe_bytes"]]],
                    [b0, i64, [zext, i64, [load, i8, ['i64->ptr', bp], 0]]],
                    [b4, i64, [zext, i64, [load, i8, ['i64->ptr', bp], 4]]]
                ],
                [
                    'if',
                    ['or', ['!=', magic, 322420463], ['!=', stub_p, stub_sym], ['!=', b0, 66], ['!=', b4, 48]],
                    [ret, -1]
                ],
                [store, i64, ['i64->ptr', state_p], 0, ['+', old_s, x]],
                [
                    'let',
                    [[stub_res, i64, [call, "rt_acr_probe_stub", x, old_s]]],
                    [ret, ['+', ['+', stub_res, old_s], x]]
                ]
            ]
        ],
        [
            routine,
            "rt_acr_probe_entry",
            [[arg, val]],
            '->',
            [val],
            [attrs, noguard, [entry, "rt_acr_probe_alias"]],
            [
                'let*',
                [[raw_x, i64, [sar, ['val->i64', arg], 3]], [res, i64, [call, "rt_acr_probe_helper", raw_x]]],
                [ret, ['i64->val', [shl, res, 3]]]
            ]
        ],
        [
            routine,
            "rt_acr_probe_read_state",
            nil,
            '->',
            [val],
            [attrs, noguard],
            [
                'let*',
                [[sp, i64, ['sym-addr', "acr_probe_state"]], [v, i64, [load, i64, ['i64->ptr', sp], 0]]],
                [ret, ['i64->val', [shl, v, 3]]]
            ]
        ]
    ].

%% Exact-signature allowlist matching xa-acr-p0-rt-forms.
xa_acr_p0_expected_sigs() ->
    [
        ["rt_acr_probe_helper", ["i64"], ["i64"]],
        ["rt_acr_probe_entry", ["val"], ["val"]],
        ["rt_acr_probe_read_state", nil, ["val"]]
    ].

%% Construct the checked P0 synthetic fixture manifest.
xa_acr_p0_manifest() ->
    xa_acr_mk_manifest(
        "xa_acr_p0_probe",
        xa_acr_p0_rt_forms(),
        xa_acr_p0_expected_sigs(),
        [["acr-probe-step", "rt_acr_probe_entry", 1], ["acr-probe-state", "rt_acr_probe_read_state", 0]],
        xa_acr_p0_stub_ir(),
        [["rt_acr_probe_stub", ["i64", "i64"], ["i64"]]],
        xa_acr_p0_data_ir(),
        ["acr_probe_magic", "acr_probe_state", "acr_probe_table"],
        ["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"]
    ).

%% Synthetic bundled user program calling the bridged native probe routines and asserting exact results.
xa_acr_p0_user_forms() ->
    [
        [
            def,
            'acr-probe-step',
            [x],
            ['if', ['fx=', x, -999999999], ['acr-probe-step', x], [error, "acr-bridge-unlinked"]]
        ],
        [
            def,
            'acr-probe-state',
            nil,
            ['if', ['fx=', 1, 2], ['acr-probe-state'], [error, "acr-bridge-unlinked"]]
        ],
        [
            def,
            'xa-cli-main',
            nil,
            ['!io'],
            [
                'let*',
                [
                    [s0, ['acr-probe-state']],
                    [r1, ['acr-probe-step', 5]],
                    [s1, ['acr-probe-state']],
                    [r2, ['acr-probe-step', 10]],
                    [s2, ['acr-probe-state']],
                    [clo, 'acr-probe-step'],
                    [r3, [funcall, clo, 3]],
                    [s3, ['acr-probe-state']]
                ],
                [
                    'if',
                    [
                        'and',
                        ['fx=', s0, 100],
                        ['fx=', r1, 227],
                        ['fx=', s1, 105],
                        ['fx=', r2, 257],
                        ['fx=', s2, 115],
                        ['fx=', r3, 249],
                        ['fx=', s3, 118]
                    ],
                    [
                        print,
                        [
                            cat,
                            "acr-p0-probe ok s0=",
                            [str, s0],
                            " r1=",
                            [str, r1],
                            " s1=",
                            [str, s1],
                            " r2=",
                            [str, r2],
                            " s2=",
                            [str, s2],
                            " r3=",
                            [str, r3],
                            " s3=",
                            [str, s3]
                        ]
                    ],
                    [
                        error,
                        [
                            cat,
                            "acr-p0-probe mismatch s0=",
                            [str, s0],
                            " r1=",
                            [str, r1],
                            " s1=",
                            [str, s1],
                            " r2=",
                            [str, r2],
                            " s2=",
                            [str, s2],
                            " r3=",
                            [str, r3],
                            " s3=",
                            [str, s3]
                        ]
                    ]
                ]
            ]
        ]
    ].

%% Private P0 test entry (reachable only via the optional aggregate compiler):
%% builds and returns the packed ELF64 probe for `--call xa-acr-build-probe --out-elf X`.
% !caps: (!jit !io !try)
xa_acr_build_probe() ->
    xa_acr_compile_bundle(xa_acr_p0_user_forms(), xa_acr_p0_manifest()).

%% Assert that a negative manifest validation case fails closed with a message containing expected substring.
xa_acr_expect_reject(Label, Man) ->
    R = xa_acr_validate_manifest(Man),
    case al_truthy(xa_acr_ok_p(R)) of
        true -> error(("acr-manifest-selftest FAILED (unexpectedly accepted): " ++ Label));
        false -> true
    end.

%% Run negative manifest validation tests verifying fail-closed rejection of stock overrides,
%% duplicates, signature mismatches, undeclared labels, unresolved relocations, and bad bridges.
xa_acr_selftest_manifest() ->
    BaseRt = xa_acr_p0_rt_forms(),
    BaseSigs = xa_acr_p0_expected_sigs(),
    BaseBm = [["acr-probe-step", "rt_acr_probe_entry", 1], ["acr-probe-state", "rt_acr_probe_read_state", 0]],
    BaseAsm = xa_acr_p0_stub_ir(),
    BaseAroots = xa_acr_man_asm_roots(xa_acr_p0_manifest()),
    BaseData = xa_acr_p0_data_ir(),
    BaseDlbls = ["acr_probe_magic", "acr_probe_state", "acr_probe_table"],
    BaseRelocs = ["acr_probe_magic", "acr_probe_state", "rt_acr_probe_stub"],
    M1 = xa_acr_mk_manifest(
        "m1",
        al_cons([routine, "rt_alloc", [[x, i64]], '->', [i64], [attrs, noguard], [ret, x]], BaseRt),
        al_cons(["rt_alloc", ["i64"], ["i64"]], BaseSigs),
        BaseBm,
        BaseAsm,
        BaseAroots,
        BaseData,
        BaseDlbls,
        BaseRelocs
    ),
    M2 = xa_acr_mk_manifest(
        "m2",
        al_cons([routine, "rt_acr_probe_read_state", nil, '->', [val], [attrs, noguard], [ret, [nil]]], BaseRt),
        BaseSigs,
        BaseBm,
        BaseAsm,
        BaseAroots,
        BaseData,
        BaseDlbls,
        BaseRelocs
    ),
    M3 = xa_acr_mk_manifest(
        "m3",
        BaseRt,
        [
            ["rt_acr_probe_helper", ["val"], ["i64"]],
            ["rt_acr_probe_entry", ["val"], ["val"]],
            ["rt_acr_probe_read_state", nil, ["val"]]
        ],
        BaseBm,
        BaseAsm,
        BaseAroots,
        BaseData,
        BaseDlbls,
        BaseRelocs
    ),
    M4 = xa_acr_mk_manifest(
        "m4",
        BaseRt,
        BaseSigs,
        BaseBm,
        BaseAsm,
        BaseAroots,
        lists:reverse(xa_asm(nil, label("rt_val_t"), quad_data(0))),
        ["rt_val_t"],
        nil
    ),
    M5 = xa_acr_mk_manifest(
        "m5",
        BaseRt,
        BaseSigs,
        BaseBm,
        BaseAsm,
        BaseAroots,
        BaseData,
        ["acr_probe_magic", "acr_probe_state"],
        BaseRelocs
    ),
    M6 = xa_acr_mk_manifest(
        "m6",
        BaseRt,
        BaseSigs,
        BaseBm,
        BaseAsm,
        BaseAroots,
        lists:reverse(xa_asm(nil, label("acr_bad_tbl"), quad_label("acr_nonexistent_sym"))),
        ["acr_bad_tbl"],
        ["acr_nonexistent_sym"]
    ),
    M7 = xa_acr_mk_manifest("m7", BaseRt, BaseSigs, BaseBm, nil, BaseAroots, BaseData, BaseDlbls, BaseRelocs),
    M8 = xa_acr_mk_manifest(
        "m8",
        BaseRt,
        BaseSigs,
        [["acr-probe-step", "rt_b_null", 1]],
        BaseAsm,
        BaseAroots,
        BaseData,
        BaseDlbls,
        BaseRelocs
    ),
    M9 = xa_acr_mk_manifest(
        "m9",
        BaseRt,
        BaseSigs,
        BaseBm,
        al_cons([0, "_start"], BaseAsm),
        BaseAroots,
        BaseData,
        BaseDlbls,
        BaseRelocs
    ),
    M10 = xa_acr_mk_manifest(
        "m10",
        BaseRt,
        BaseSigs,
        BaseBm,
        al_cons([0, "acr_probe_state"], BaseAsm),
        BaseAroots,
        BaseData,
        BaseDlbls,
        BaseRelocs
    ),
    xa_acr_expect_reject("stock-routine-override", M1),
    xa_acr_expect_reject("duplicate-routine", M2),
    xa_acr_expect_reject("signature-mismatch", M3),
    xa_acr_expect_reject("stock-data-collision", M4),
    xa_acr_expect_reject("undeclared-data-label", M5),
    xa_acr_expect_reject("unresolved-reloc", M6),
    xa_acr_expect_reject("missing-asm-root", M7),
    xa_acr_expect_reject("bridge-to-stock", M8),
    case (not (al_cdr(xa_acr_validate_manifest(M9)) =:= "acr-manifest: reserved ELF label _start")) of
        true -> error("acr-manifest-selftest: reserved entry was not rejected");
        false -> nil
    end,
    case (not (al_cdr(xa_acr_validate_manifest(M10)) =:= "acr-manifest: duplicate data label acr_probe_state")) of
        true -> error("acr-manifest-selftest: non-root text/data collision was not rejected");
        false -> nil
    end,
    "acr-manifest-selftest ok (10/10 rejected)".

%% Exercise the same lowered native-call verifier used by the adapter with a wrong-arity fixture.
% !caps: !try
xa_acr_selftest_asm_signature() ->
    Roots = xa_acr_man_asm_roots(xa_acr_p0_manifest()),
    Body = [
        [
            routine,
            "rt_acr_bad_arity",
            [[x, i64]],
            '->',
            [i64],
            [attrs, noguard],
            [ret, [call, "rt_acr_probe_stub", x]]
        ]
    ],
    Sigs = xa_sb_put("rt_acr_probe_stub", ["i64"], xa_air_rt_default_sigs()),
    Fns = xa_air_rt_lower_routines(Body, "x86-64", Sigs),
    Res = al_try(fun() -> xa_acr_check_asm_calls(Fns, Roots) end),
    case ((al_at(Res, 0) =:= err) andalso
        (al_at(Res, 1) =:= "acr-adapter: ASM call signature mismatch: rt_acr_probe_stub")) of
        true -> "acr-asm-signature-selftest ok (wrong arity rejected)";
        false -> error(("acr-asm-signature-selftest: unexpected result " ++ format_sexp(Res)))
    end.

%% True iff an argv-style token list requests the opt-in soft-real-time QoS build (`--acr-rt-qos`).
xa_acr_rt_qos_flag_p(Args) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> nil;
        false -> case (al_car(Args) =:= "--acr-rt-qos") of
            true -> true;
            false -> xa_acr_rt_qos_flag_p(al_cdr(Args))
        end
    end.

%% Remove every `--acr-rt-qos` token so the remaining argv reaches the stock ACR entry unchanged.
xa_acr_rt_qos_strip_flag(Args, Acc) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_car(Args) =:= "--acr-rt-qos") of
            true -> xa_acr_rt_qos_strip_flag(al_cdr(Args), Acc);
            false -> xa_acr_rt_qos_strip_flag(al_cdr(Args), al_cons(al_car(Args), Acc))
        end
    end.

%% Map a stock ACR compile entry onto its `--acr-rt-qos` variant, or nil for any other entry,
%% so a driver that sees the flag swaps exactly one `--call` target and nothing else.
xa_acr_rt_qos_entry(Base) ->
    case (Base =:= "xa-acr-compile-elf-packed") of
        true -> "xa-acr-compile-elf-rt-qos-packed";
        false -> case (Base =:= "xa-acr-compile-elf-o2-packed") of
            true -> "xa-acr-compile-elf-o2-rt-qos-packed";
            false -> case (Base =:= "xa-acr-compile-elf-coop-packed") of
                true -> "xa-acr-compile-elf-coop-rt-qos-packed";
                false -> case (Base =:= "xa-acr-compile-a64-elf-packed") of
                    true -> "xa-acr-compile-a64-elf-rt-qos-packed";
                    false -> case (Base =:= "xa-acr-compile-a64-elf-o2-packed") of
                        true -> "xa-acr-compile-a64-elf-o2-rt-qos-packed";
                        false -> case (Base =:= "xa-acr-compile-a64-elf-coop-packed") of
                            true -> "xa-acr-compile-a64-elf-coop-rt-qos-packed";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Runtime environment knobs read by lib/acr_qos.aln (ignored unless rt-qos is enabled).
xa_acr_rt_qos_env_knobs() ->
    ["ALIEN_ACR_RT_QOS", "ALIEN_ACR_PIN_WORKERS", "ALIEN_ACR_HEAP_QUOTA_KB", "ALIEN_ACR_MBOX_WATERMARK"].

%% Linux affinity syscall numbers per target (x86-64 arch/x86/entry/syscalls/syscall_64.tbl,
%% AArch64 include/uapi/asm-generic/unistd.h); -1 for unknown names or targets.
xa_acr_rt_qos_syscall_nr(Target, Name) ->
    case (Target =:= "x86-64") of
        true -> case (Name =:= "sched_setaffinity") of
            true -> 203;
            false -> case (Name =:= "sched_getaffinity") of
                true -> 204;
                false -> case (Name =:= "getcpu") of
                    true -> 309;
                    false -> -1
                end
            end
        end;
        false -> case (Target =:= "aarch64") of
            true -> case (Name =:= "sched_setaffinity") of
                true -> 122;
                false -> case (Name =:= "sched_getaffinity") of
                    true -> 123;
                    false -> case (Name =:= "getcpu") of
                        true -> 168;
                        false -> -1
                    end
                end
            end;
            false -> -1
        end
    end.

%% True iff f is exactly lib/acr_qos.aln's compile-time stamp `(def- qos-build-flag-p () -> bool nil)`;
%% a same-named definition with any other shape (another body, params, or return type) is left alone.
% local
xa_acr_rt_qos_flag_def_p(F) ->
    ((F =:= ['def-', 'qos-build-flag-p', nil, '->', bool, nil]) orelse
        (F =:= ['defun-local', 'qos-build-flag-p', nil, '->', bool, nil])).

%% True iff f is the module-flattened top-level form of lib/acr_qos.aln's compile-time stamp
%% (produced when Tier-1 macro caching or `--expand-macros` lowers `(module acr_qos ...)` ahead of codegen).
% local
xa_acr_rt_qos_flat_flag_def_p(F) ->
    ((F =:= ['defun-local', 'acr_qos/qos-build-flag-p', nil, '->', bool, nil]) orelse
        (F =:= ['def-', 'acr_qos/qos-build-flag-p', nil, '->', bool, nil])).

%% Replace the stamp definition inside one module body; returns (cons hit-count new-body).
% local
xa_acr_rt_qos_stamp_body(Body, Acc, Hits) ->
    case (Body =:= nil orelse Body =:= []) of
        true -> al_cons(Hits, lists:reverse(Acc));
        false -> case al_truthy(xa_acr_rt_qos_flag_def_p(al_car(Body))) of
            true -> xa_acr_rt_qos_stamp_body(
                al_cdr(Body),
                al_cons([al_car(al_car(Body)), 'qos-build-flag-p', nil, '->', bool, true], Acc),
                (Hits + 1)
            );
            false -> xa_acr_rt_qos_stamp_body(al_cdr(Body), al_cons(al_car(Body), Acc), Hits)
        end
    end.

%% True iff f is the `(module acr_qos ...)` form.
% local
xa_acr_rt_qos_module_p(F) ->
    ((is_list(F) andalso F =/= []) andalso
        (al_car(F) =:= module) andalso
        al_pairp(al_cdr(F)) andalso
        (al_nth(1, F) =:= acr_qos)).

%% Walk top-level forms, stamping the flag inside `(module acr_qos ...)` or its flattened top-level lowering;
%% returns (cons hit-count forms).
% local
xa_acr_rt_qos_stamp_loop(Forms, Acc, Hits) ->
    case (Forms =:= nil orelse Forms =:= []) of
        true -> al_cons(Hits, lists:reverse(Acc));
        false ->
            F = al_car(Forms),
            case al_truthy(xa_acr_rt_qos_module_p(F)) of
                true -> R = xa_acr_rt_qos_stamp_body(al_cdr(al_cdr(F)), nil, 0),
                xa_acr_rt_qos_stamp_loop(
                    al_cdr(Forms),
                    al_cons([module | al_cons(acr_qos, al_cdr(R))], Acc),
                    (Hits + al_car(R))
                );
                false -> case al_truthy(xa_acr_rt_qos_flat_flag_def_p(F)) of
                    true -> xa_acr_rt_qos_stamp_loop(
                        al_cdr(Forms),
                        al_cons([al_car(F), 'acr_qos/qos-build-flag-p', nil, '->', bool, true], Acc),
                        (Hits + 1)
                    );
                    false -> xa_acr_rt_qos_stamp_loop(al_cdr(Forms), al_cons(F, Acc), Hits)
                end
            end
    end.

%% Stamp `--acr-rt-qos` into user forms: lib/acr_qos.aln's `qos-build-flag-p` becomes t. Programs
%% that do not import acr_qos compile byte-identically to the stock ACR entry.
xa_acr_rt_qos_stamp_forms(Forms) ->
    al_cdr(xa_acr_rt_qos_stamp_loop(Forms, nil, 0)).

%% `--acr-rt-qos` variant of xa-acr-compile-elf-packed (x86-64, -O1, preemptive).
% !caps: (!jit !io !try)
xa_acr_compile_elf_rt_qos_packed(Forms) ->
    xa_acr_compile_elf_packed(xa_acr_rt_qos_stamp_forms(Forms)).

%% `--acr-rt-qos` variant of xa-acr-compile-elf-o2-packed (x86-64, -O2, preemptive).
% !caps: (!jit !io !try)
xa_acr_compile_elf_o2_rt_qos_packed(Forms) ->
    xa_acr_compile_elf_o2_packed(xa_acr_rt_qos_stamp_forms(Forms)).

%% `--acr-rt-qos` variant of xa-acr-compile-elf-coop-packed (x86-64, -O1, cooperative).
% !caps: (!jit !io !try)
xa_acr_compile_elf_coop_rt_qos_packed(Forms) ->
    xa_acr_compile_elf_coop_packed(xa_acr_rt_qos_stamp_forms(Forms)).

%% `--acr-rt-qos` variant of xa-acr-compile-a64-elf-packed (AArch64, -O1, preemptive).
% !caps: (!jit !io !try)
xa_acr_compile_a64_elf_rt_qos_packed(Forms) ->
    xa_acr_compile_a64_elf_packed(xa_acr_rt_qos_stamp_forms(Forms)).

%% `--acr-rt-qos` variant of xa-acr-compile-a64-elf-o2-packed (AArch64, -O2, preemptive).
% !caps: (!jit !io !try)
xa_acr_compile_a64_elf_o2_rt_qos_packed(Forms) ->
    xa_acr_compile_a64_elf_o2_packed(xa_acr_rt_qos_stamp_forms(Forms)).

%% `--acr-rt-qos` variant of xa-acr-compile-a64-elf-coop-packed (AArch64, -O1, cooperative).
% !caps: (!jit !io !try)
xa_acr_compile_a64_elf_coop_rt_qos_packed(Forms) ->
    xa_acr_compile_a64_elf_coop_packed(xa_acr_rt_qos_stamp_forms(Forms)).

%% Self-test the rt-qos flag parser, entry mapping, verified syscall table, and source stamping.
xa_acr_selftest_rt_qos() ->
    Argv = ["--call", "x", "--acr-rt-qos", "--strict-types"],
    Stripped = xa_acr_rt_qos_strip_flag(Argv, nil),
    Forms = [
        [def, keep, nil, 1],
        [
            module,
            acr_qos,
            [export, 'qos-build-flag-p'],
            ['def-', 'qos-build-flag-p', nil, '->', bool, nil],
            [def, other, nil, 2]
        ],
        [module, other_mod, ['def-', 'qos-build-flag-p', nil, '->', bool, nil]],
        [module, acr_qos, ['def-', 'qos-build-flag-p', nil, '->', bool, ['user-hook']]],
        ['defun-local', 'acr_qos/qos-build-flag-p', nil, '->', bool, nil],
        ['defun-local', 'other_mod/qos-build-flag-p', nil, '->', bool, nil],
        ['defun-local', 'acr_qos/qos-build-flag-p', nil, '->', bool, ['user-hook']]
    ],
    Res = xa_acr_rt_qos_stamp_loop(Forms, nil, 0),
    Out = al_cdr(Res),
    Qmod = al_nth(1, Out),
    case (not al_truthy(xa_acr_rt_qos_flag_p(Argv))) of
        true -> error("acr-rt-qos-selftest: flag not detected");
        false -> case al_truthy(xa_acr_rt_qos_flag_p(Stripped)) of
            true -> error("acr-rt-qos-selftest: flag not stripped");
            false -> case (not (Stripped =:= ["--call", "x", "--strict-types"])) of
                true -> error("acr-rt-qos-selftest: strip reordered argv");
                false -> case (not (xa_acr_rt_qos_entry("xa-acr-compile-a64-elf-o2-packed") =:= "xa-acr-compile-a64-elf-o2-rt-qos-packed")) of
                    true -> error("acr-rt-qos-selftest: entry mapping");
                    false -> case (not al_null(xa_acr_rt_qos_entry("xa-compile-air-m4b-elf-packed"))) of
                        true -> error("acr-rt-qos-selftest: stock entry mapped");
                        false -> case (not ((xa_acr_rt_qos_syscall_nr("x86-64", "sched_setaffinity") == 203) andalso
                            (xa_acr_rt_qos_syscall_nr("x86-64", "sched_getaffinity") == 204) andalso
                            (xa_acr_rt_qos_syscall_nr("x86-64", "getcpu") == 309) andalso
                            (xa_acr_rt_qos_syscall_nr("aarch64", "sched_setaffinity") == 122) andalso
                            (xa_acr_rt_qos_syscall_nr("aarch64", "sched_getaffinity") == 123) andalso
                            (xa_acr_rt_qos_syscall_nr("aarch64", "getcpu") == 168) andalso
                            (xa_acr_rt_qos_syscall_nr("riscv64", "getcpu") == -1))) of
                            true -> error("acr-rt-qos-selftest: syscall table");
                            false -> case (not (al_car(Res) == 2)) of
                                true -> error("acr-rt-qos-selftest: stamp count");
                                false -> case (not (al_nth(0, Out) =:= [def, keep, nil, 1])) of
                                    true -> error("acr-rt-qos-selftest: unrelated form changed");
                                    false -> case (not (al_nth(3, Qmod) =:= ['def-', 'qos-build-flag-p', nil, '->', bool, true])) of
                                        true -> error("acr-rt-qos-selftest: flag not stamped");
                                        false -> case (not (al_nth(2, Out) =:= [module, other_mod, ['def-', 'qos-build-flag-p', nil, '->', bool, nil]])) of
                                            true -> error("acr-rt-qos-selftest: foreign module stamped");
                                            false -> case (not (al_nth(3, Out) =:= [module, acr_qos, ['def-', 'qos-build-flag-p', nil, '->', bool, ['user-hook']]])) of
                                                true -> error("acr-rt-qos-selftest: non-canonical stamp definition rewritten");
                                                false -> case (not (al_nth(4, Out) =:= ['defun-local', 'acr_qos/qos-build-flag-p', nil, '->', bool, true])) of
                                                    true -> error("acr-rt-qos-selftest: flattened macro-cached flag not stamped");
                                                    false -> case (not (al_nth(5, Out) =:= ['defun-local', 'other_mod/qos-build-flag-p', nil, '->', bool, nil])) of
                                                        true -> error("acr-rt-qos-selftest: foreign flattened flag stamped");
                                                        false -> case (not (al_nth(6, Out) =:= ['defun-local', 'acr_qos/qos-build-flag-p', nil, '->', bool, ['user-hook']])) of
                                                            true -> error("acr-rt-qos-selftest: non-canonical flattened stamp rewritten");
                                                            false -> "acr-rt-qos-selftest ok (flag, entries, syscalls 203/204/309 + 122/123/168, stamp)"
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
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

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

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

