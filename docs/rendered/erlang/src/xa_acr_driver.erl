% [Alien pure view (erlang) | 132 fns, 0 structs | 30 effectful]
-module(alien_mod).
-export([xa_acr_mk_manifest/9, xa_acr_man_name/1, xa_acr_man_rt_forms/1, xa_acr_man_expected_sigs/1, xa_acr_man_bridge_map/1, xa_acr_man_extra_asm_ir/1, xa_acr_man_asm_roots/1, xa_acr_man_extra_data_ir/1, xa_acr_man_data_labels/1, xa_acr_man_reloc_targets/1, xa_acr_ok/1, xa_acr_err/1, xa_acr_ok_p/1, xa_acr_param_types/2, xa_acr_all_val_types_p/1, xa_acr_collect_entry_aliases/2, xa_acr_merge_map_keys/3, xa_acr_merge_map/2, xa_acr_collect_air_data_names/2, xa_acr_prepare_manifest/1, xa_acr_validate_manifest/1, xa_acr_index_expected_sigs/2, xa_acr_scan_asm_ir/3, xa_acr_val_aliases/6, xa_acr_val_rt_forms/11, xa_acr_check_all_sigs_matched/2, xa_acr_check_asm_no_stock_coll/3, xa_acr_join_asm_names/2, xa_acr_val_asm_roots/7, xa_acr_val_data_labels/6, xa_acr_check_no_undeclared_data_lbls/2, xa_acr_val_reloc_targets/3, xa_acr_check_ir_relocs/3, xa_acr_val_bridge_map/3, xa_acr_lfunc_name_set/2, xa_acr_build_bridge_ir/4, xa_acr_filter_bridged_lfuncs/3, xa_acr_index_asm_roots/2, xa_acr_check_asm_calls_m/3, xa_acr_check_asm_calls/2, xa_acr_scan_x64_asm_refs/2, xa_acr_scan_a64_asm_refs/2, xa_acr_refs_has_p/2, xa_acr_drop_stash_refs/2, xa_acr_add_stash_opt_refs/2, xa_acr_shake_asm/3, xa_acr_shake_opt_bundle/6, xa_acr_p0_stub_ir/0, xa_acr_p0_data_ir/0, xa_acr_p0_rt_forms/0, xa_acr_p0_expected_sigs/0, xa_acr_p0_manifest/0, xa_acr_p0_user_forms/0, xa_acr_build_probe/0, xa_acr_expect_reject/2, xa_acr_selftest_manifest/0, xa_acr_selftest_asm_signature/0, xa_acr_rt_qos_flag_p/1, xa_acr_rt_qos_strip_flag/2, xa_acr_rt_qos_entry/1, xa_acr_rt_qos_env_knobs/0, xa_acr_rt_qos_syscall_nr/2, xa_acr_rt_qos_stamp_forms/1, xa_acr_compile_elf_rt_qos_packed/1, xa_acr_compile_elf_o2_rt_qos_packed/1, xa_acr_compile_elf_coop_rt_qos_packed/1, xa_acr_compile_a64_elf_rt_qos_packed/1, xa_acr_compile_a64_elf_o2_rt_qos_packed/1, xa_acr_compile_a64_elf_coop_rt_qos_packed/1, xa_acr_selftest_rt_qos/0, xa_acr_selftest_pass/0]).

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

%% Preserve the original ISA/PAL impl chain, adding only the disabled ACR feature arms.
%% stash-mode: 'open (object/--lib), 'none (closed binary with no recv-match), or 'tracked (closed binary with recv-match).
% local
xa_acr_feature_target(Target, NodeP, ReactorP, StashMode) ->
    case (al_truthy(NodeP) andalso al_truthy(ReactorP) andalso (StashMode =:= tracked)) of
        true -> Target;
        false ->
            Td = case is_list(Target) of
                true -> xa_tgt_lookup(Target);
                false -> Target
            end,
            Chain = xa_air_rt_target_chain(Target),
            R0 = case (StashMode =:= none) of
                true -> al_cons("acr-no-recv-stash", Chain);
                false -> case (StashMode =:= open) of
                    true -> al_cons("acr-open-stash", Chain);
                    false -> Chain
                end
            end,
            R = case al_truthy(ReactorP) of
                true -> R0;
                false -> al_cons("acr-no-reactor", R0)
            end,
            [
                al_nth(0, Td),
                al_nth(1, Td),
                al_nth(2, Td),
                al_nth(3, Td),
                al_nth(4, Td),
                al_nth(5, Td),
                al_nth(6, Td),
                case al_truthy(NodeP) of
                    true -> R;
                    false -> al_cons("acr-no-node", R)
                end
            ]
    end.

%% Detect any visited routine from the reactor manifest, including UDP, Unix, signals and probe hooks.
% local
xa_acr_reached_reactor_p(Sigs, Visited) ->
    case (is_list(Sigs) andalso Sigs =/= []) of
        true ->
            case xa_sb_has_p(al_car(al_car(Sigs)), Visited) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_acr_reached_reactor_p(al_cdr(Sigs), Visited)
            end;
        false -> nil
    end.

%% Stock node builtin labels may also be roots (e.g. address-taken aliases).
% local
xa_acr_stock_node_ref_p(Refs) ->
    case (is_list(Refs) andalso Refs =/= []) of
        true ->
            case (al_car(Refs) =:= "rt_b_node_listen") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_car(Refs) =:= "rt_b_node_connect") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (al_car(Refs) =:= "rt_clo_node_listen") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    case (al_car(Refs) =:= "rt_clo_node_connect") of
                                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                        _ ->
                                            xa_acr_stock_node_ref_p(al_cdr(Refs))
                                    end
                            end
                    end
            end;
        false -> nil
    end.

%% Return true iff refs contains string name nm.
xa_acr_refs_has_p(Nm, Refs) ->
    case (is_list(Refs) andalso Refs =/= []) of
        true ->
            case (al_car(Refs) =:= Nm) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    xa_acr_refs_has_p(Nm, al_cdr(Refs))
            end;
        false -> nil
    end.

%% Remove stock rt_b_recv_stash_{put,take} from refs when a closed ACR executable links its own TC+122968 wrappers.
xa_acr_drop_stash_refs(Refs, Acc) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            X = al_car(Refs),
            xa_acr_drop_stash_refs(
                al_cdr(Refs),
                case ((X =:= "rt_b_recv_stash_put") orelse (X =:= "rt_b_recv_stash_take")) of
                    true -> Acc;
                    false -> al_cons(X, Acc)
                end
            )
    end.

%% Add rt_acr_recv_stash_{put,take} to optional roots whenever user code references stock rt_b_recv_stash_{put,take}.
xa_acr_add_stash_opt_refs(URefs, OptRefs) ->
    R1 = case al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_put", URefs)) of
        true -> al_cons("rt_acr_recv_stash_put", OptRefs);
        false -> OptRefs
    end,
    case al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_take", URefs)) of
        true -> al_cons("rt_acr_recv_stash_take", R1);
        false -> R1
    end.

%% Recognize any node routine or remote registration endpoint, even without a node builtin root.
% local
xa_acr_reached_node_p(Names) ->
    case (is_list(Names) andalso Names =/= []) of
        true ->
            case xa_acr_p_starts_with_p(al_car(Names), "rt_acr_node_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (al_car(Names) =:= "rt_acr_rmon_add") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (al_car(Names) =:= "rt_acr_rwatch_attach") of
                                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                _ ->
                                    xa_acr_reached_node_p(al_cdr(Names))
                            end
                    end
            end;
        false -> nil
    end.

%% Probe the closed call graph without passive scheduler/actor hooks. Re-enable features reached by any
%% independent root, then rescan for their newly exposed dependencies. Each feature can only be added.
% local
xa_acr_feature_reach(Roots, Aliases, Bodies, Target, NodeP, ReactorP, StashMode) ->
    Td = xa_acr_feature_target(Target, NodeP, ReactorP, StashMode),
    Seen = xa_air_rt_raw_worklist(Roots, #{}, Aliases, Bodies, Td, #{}),
    Node1 = case NodeP of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_acr_reached_node_p(maps:keys(Seen))
    end,
    Reactor1 = case ReactorP of
        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
        _ ->
            case Node1 of
                AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                _ ->
                    xa_acr_reached_reactor_p(xa_acr_reactor_expected_sigs(), Seen)
            end
    end,
    case ((Node1 =:= NodeP) andalso (Reactor1 =:= ReactorP)) of
        true -> al_cons(Seen, Td);
        false -> xa_acr_feature_reach(Roots, Aliases, Bodies, Target, Node1, Reactor1, StashMode)
    end.

%% Index reactor syscall stubs as graph leaves, so unused assembly does not escape AIR pruning.
% local
xa_acr_reactor_asm_leaves(Roots, M) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> M;
        false ->
            Nm = al_car(al_car(Roots)),
            xa_acr_reactor_asm_leaves(al_cdr(Roots), xa_sb_put(Nm, Nm, M))
    end.

%% Add the optional reactor syscall labels to the assembly leaf map.
% local
xa_acr_optional_asm_leaves(M) ->
    xa_acr_reactor_asm_leaves(xa_acr_reactor_asm_roots(true), M).

%% Omit unreferenced syscall stub bodies. The x86-64 sigreturn failure label is local to its stub.
% local
xa_acr_prune_asm_leaves(Ir, LblOp, Leaves, Visited, Keep, Acc) ->
    case (Ir =:= nil orelse Ir =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_car(Ir),
            Label = case (al_car(Ins) =:= LblOp) of
                true -> al_nth(1, Ins);
                false -> nil
            end,
            Keep1 = case ((Label =:= nil orelse Label =:= []) orelse (Label =:= "rt_acr_signal_return_failed")) of
                true -> Keep;
                false -> case al_truthy(xa_sb_has_p(Label, Leaves)) of
                    true -> xa_sb_has_p(Label, Visited);
                    false -> true
                end
            end,
            xa_acr_prune_asm_leaves(
                al_cdr(Ir),
                LblOp,
                Leaves,
                Visited,
                Keep1,
                case al_truthy(Keep1) of
                    true -> al_cons(Ins, Acc);
                    false -> Acc
                end
            )
    end.

%% Closed ELF images retain only reachable optional syscall stubs.
xa_acr_shake_asm(Ir, LblOp, Shaken) ->
    xa_acr_prune_asm_leaves(Ir, LblOp, xa_acr_optional_asm_leaves(#{}), al_nth(2, Shaken), true, nil).

%% Pre-shake optional ACR routines and builtin closure records from lowered AIR, ASM and relocations.
%% Return (kept-rforms kept-data-norm visited optional-target); stock lowering keeps its original target.
xa_acr_shake_opt_bundle(OptRforms, DataNorm, AsmRefs, UserRefs, FnLblMap, Target) ->
    Ds = xa_acr_scan_data_bclos(DataNorm, #{}, nil),
    BcloM = al_car(Ds),
    ExtraRelocs = al_cdr(Ds),
    Maps = xa_air_rt_raw_build_maps_and_lbls(OptRforms, #{}, #{}, #{}, nil, #{}),
    BodyM = al_nth(0, Maps),
    AliasM0 = al_nth(1, Maps),
    AliasM1 = xa_acr_add_bclo_aliases(maps:keys(BcloM), BcloM, AliasM0, AliasM0),
    AliasM = xa_acr_optional_asm_leaves(xa_acr_add_fnlbl_aliases(maps:keys(FnLblMap), FnLblMap, AliasM0, AliasM1)),
    Wl0 = xa_rev_prepend(AsmRefs, xa_rev_prepend(ExtraRelocs, UserRefs)),
    NodeP = case (is_list(Target) andalso Target =/= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_acr_stock_node_ref_p(Wl0)
    end,
    StashMode = case (is_list(Target) andalso Target =/= []) of
        true -> open;
        false -> case (al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_put", Wl0)) orelse
            al_truthy(xa_acr_refs_has_p("rt_b_recv_stash_take", Wl0))) of
            true -> tracked;
            false -> none
        end
    end,
    Reach = xa_acr_feature_reach(Wl0, AliasM, BodyM, Target, NodeP, NodeP, StashMode),
    Visited = al_car(Reach),
    KeptRforms = xa_air_rt_raw_filter_forms(OptRforms, Visited, nil),
    KeptData = xa_acr_shake_data_norm(DataNorm, Visited, AliasM0, nil),
    [KeptRforms, KeptData, Visited, al_cdr(Reach)].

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

%% Register the 7 __acr_b_* actor closure labels in fn-lbl-map for backend compile-fn selftests.
% local
xa_acr_st_add_acr_bclos(Fm) ->
    _Th1 = Fm,
    _Th2 = xa_sb_put("__acr_b_self", ["rt_acr_self", "rt_acr_clo_self", 0], _Th1),
    _Th3 = xa_sb_put("__acr_b_spawn", ["rt_acr_spawn", "rt_acr_clo_spawn", 2], _Th2),
    _Th4 = xa_sb_put("__acr_b_send", ["rt_acr_send", "rt_acr_clo_send", 2], _Th3),
    _Th5 = xa_sb_put("__acr_b_recv", ["rt_acr_recv", "rt_acr_clo_recv", 0], _Th4),
    _Th6 = xa_sb_put("__acr_b_recv_timeout", ["rt_acr_recv_timeout", "rt_acr_clo_recv_timeout", 1], _Th5),
    _Th7 = xa_sb_put("__acr_b_recv_mbox_raw", ["rt_acr_recv_mbox_raw", "rt_acr_clo_recv_mbox_raw", 1], _Th6),
    _Th8 = xa_sb_put("__acr_b_monitor", ["rt_acr_monitor", "rt_acr_clo_monitor", 1], _Th7),
    _Th9 = xa_sb_put("__acr_b_future", ["rt_acr_future", "rt_acr_clo_future", 1], _Th8),
    _Th10 = xa_sb_put("__acr_b_force", ["rt_acr_force", "rt_acr_clo_force", 1], _Th9),
    _Th11 = xa_sb_put("__acr_b_pmap", ["rt_acr_pmap", "rt_acr_clo_pmap", 2], _Th10),
    _Th12 = xa_sb_put("__acr_b_pmap_vec", ["rt_acr_pmap_vec", "rt_acr_clo_pmap_vec", 2], _Th11),
    _Th13 = xa_sb_put("__acr_b_pfold", ["rt_acr_pfold", "rt_acr_clo_pfold", 4], _Th12),
    _Th14 = xa_sb_put("__acr_b_par_run", ["rt_acr_par_run", "rt_acr_clo_par_run", 1], _Th13),
    _Th15 = xa_sb_put("__acr_b_node_listen", ["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], _Th14),
    xa_sb_put("__acr_b_node_connect", ["rt_acr_node_connect", "rt_acr_clo_node_connect", 3], _Th15).

%% Run Stage 1 + xa-acr-audit-and-rewrite-mod on forms and assert that acr-pass fails closed.
% local
% !caps: (!jit !io !try)
xa_acr_st_expect_audit_err(Label, Forms) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    R = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, S1), al_nth(2, S1), al_nth(6, S1), true) end),
    case ((al_at(R, 0) =:= err) andalso al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-pass:"))) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-pass reject for " ++ (Label ++ ("): " ++ format_sexp(R)))))
    end.

%% Assert that xa-try result r is an acr-pass error whose message contains needle, so each hook-stub case is
%% rejected for its own reason rather than by an earlier, unrelated check.
% local
xa_acr_st_expect_msg(Label, R, Needle) ->
    case ((al_at(R, 0) =:= err) andalso
        al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-pass:")) andalso
        (string_find(al_at(R, 1), Needle, 0) >= 0)) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-pass reject containing \"" ++ Needle ++ "\" for " ++ Label ++ "): " ++ format_sexp(R)))
    end.

%% Run Stage 1 (o2-p selects -O2) + xa-acr-audit-and-rewrite-mod on forms and assert an acr-pass reject naming
%% needle.
% local
% !caps: (!jit !io !try)
xa_acr_st_expect_audit_msg(Label, Forms, O2P, Needle) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, O2P),
    R = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, S1), al_nth(2, S1), al_nth(6, S1), true) end),
    xa_acr_st_expect_msg(Label, R, Needle).

%% Append a synthetic one-block caller fname (val parameter p, return list rets, instructions insts, terminator
%% term) to the Stage 1 module of forms and assert that acr-pass rejects its hook call site naming needle.
% local
% !caps: (!jit !io !try)
xa_acr_st_expect_site_msg(Label, Forms, Fname, Rets, Insts, Term, Needle) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    Lmod = al_nth(4, S1),
    BadFn = xa_air_opt_rebuild_fn(
        xa_air_mk_fn(Fname, [["p", "val", nil]], Rets, 0, 0, nil, nil, nil, nil, nil),
        xa_air_list_to_vec([xa_air_mk_blk(0, "entry", [["p", "val", nil]], xa_air_list_to_vec(Insts), Term, nil)])
    ),
    Mut = xa_air_mk_mod(
        xa_air_mod_name(Lmod),
        xa_air_mod_data(Lmod),
        al_cons(BadFn, xa_air_mod_funcs(Lmod)),
        xa_air_mod_attrs(Lmod)
    ),
    R = al_try(fun() -> xa_acr_audit_and_rewrite_mod(Mut, al_nth(2, S1), al_nth(6, S1), true) end),
    xa_acr_st_expect_msg(Label, R, Needle).

%% Return t iff attribute list attrs carries (cap c), or (caps c) when c is a capability bitmask.
% local
xa_acr_st_attrs_cap_p(Attrs, C) ->
    case (Attrs =:= nil orelse Attrs =:= []) of
        true -> nil;
        false -> case (is_list(C) andalso
            al_pairp(al_car(Attrs)) andalso
            (al_str(al_car(al_car(Attrs))) =:= "cap") andalso
            al_pairp(al_cdr(al_car(Attrs))) andalso
            (al_str(al_nth(1, al_car(Attrs))) =:= C)) of
            true -> true;
            false -> case (is_number(C) andalso
                al_pairp(al_car(Attrs)) andalso
                (al_str(al_car(al_car(Attrs))) =:= "caps") andalso
                al_pairp(al_cdr(al_car(Attrs))) andalso
                (al_nth(1, al_car(Attrs)) =:= C)) of
                true -> true;
                false -> xa_acr_st_attrs_cap_p(al_cdr(Attrs), C)
            end
        end
    end.

%% Count call.rt instructions to rt-name in insts[i..n) that lack (cap c), plus those that carry it, as
%% (cons missing present).
% local
xa_acr_st_cap_insts(Insts, I, N, RtName, C, Miss, Pres) ->
    case (I >= N) of
        true -> al_cons(Miss, Pres);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            case ((al_str(xa_air_inst_op(Ins)) =:= "call.rt") andalso
                (xa_air_v_callee_name(xa_air_inst_args(Ins)) =:= RtName)) of
                true ->
                    case al_truthy(xa_acr_st_attrs_cap_p(xa_air_inst_attrs(Ins), C)) of
                        true -> xa_acr_st_cap_insts(Insts, al_wrap((I + 1)), N, RtName, C, Miss, al_wrap((Pres + 1)));
                        false -> xa_acr_st_cap_insts(Insts, al_wrap((I + 1)), N, RtName, C, al_wrap((Miss + 1)), Pres)
                    end;
                false -> xa_acr_st_cap_insts(Insts, al_wrap((I + 1)), N, RtName, C, Miss, Pres)
            end
    end.

%% Count rewritten hook call.rt/tailcall.rt sites to rt-name across blocks[b..nb) as (cons missing-cap present).
% local
xa_acr_st_cap_blks(Blks, B, Nb, RtName, C, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Blk = xa_air_v_blk_at(Blks, B),
            Insts = xa_air_blk_insts(Blk),
            R = xa_acr_st_cap_insts(Insts, 0, xa_air_v_ninsts(Insts), RtName, C, al_car(Acc), al_cdr(Acc)),
            Tm = xa_air_blk_term(Blk),
            TailP = ((not (Tm =:= nil orelse Tm =:= [])) andalso
                (al_str(xa_air_term_op(Tm)) =:= "tailcall.rt") andalso
                (xa_air_v_callee_name(xa_air_term_args(Tm)) =:= RtName)),
            R2 = case (not al_truthy(TailP)) of
                true -> R;
                false -> case al_truthy(xa_acr_st_attrs_cap_p(xa_air_term_attrs(Tm), C)) of
                    true -> al_cons(al_car(R), al_wrap((al_cdr(R) + 1)));
                    false -> al_cons(al_wrap((al_car(R) + 1)), al_cdr(R))
                end
            end,
            xa_acr_st_cap_blks(Blks, al_wrap((B + 1)), Nb, RtName, C, R2)
    end.

%% Assert that every rewritten site of rt-name across fns carries (cap c) and that at least one site exists.
% local
xa_acr_st_assert_hook_cap(Fns, RtName, C, Acc) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true ->
            case ((al_car(Acc) =:= 0) andalso (al_cdr(Acc) > 0)) of
                true -> true;
                false -> error(("acr-pass-selftest FAILED: hook sites of " ++ RtName ++ " missing (cap " ++ al_str(C) ++ "): " ++ format_sexp(Acc)))
            end;
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            xa_acr_st_assert_hook_cap(
                al_cdr(Fns),
                RtName,
                C,
                xa_acr_st_cap_blks(Blks, 0, xa_air_v_nblks(Blks), RtName, C, Acc)
            )
    end.

%% Run xa-acr-verify-post-ra-cfg-norm with explicit TC-addressing mode r15-p and assert acr-cfg fails closed.
% local
% !caps: !try
xa_acr_st_expect_cfg_err_mode(Label, FnName, Ir, R15P) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_norm(FnName, xa_norm_insts(Ir), nil, R15P) end),
    case ((al_at(R, 0) =:= err) andalso al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:"))) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject for " ++ (Label ++ ("): " ++ format_sexp(R)))))
    end.

%% Run xa-acr-verify-post-ra-cfg on a mutant IR list and assert that acr-cfg fails closed.
% local
% !caps: !try
xa_acr_st_expect_cfg_err(Label, FnName, Ir) ->
    xa_acr_st_expect_cfg_err_jt(Label, FnName, Ir, nil).

%% Run xa-acr-verify-post-ra-cfg-opts with jump-table map jm on a mutant IR list and assert that acr-cfg fails closed.
% local
% !caps: !try
xa_acr_st_expect_cfg_err_jt(Label, FnName, Ir, Jm) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_opts(FnName, Ir, Jm) end),
    case ((al_at(R, 0) =:= err) andalso al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:"))) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject for " ++ (Label ++ ("): " ++ format_sexp(R)))))
    end.

%% Collect call.rt/tailcall.rt and h.clo.new target names across one block's instructions.
% local
xa_acr_st_scan_insts(Insts, I, N, RtM, CloM) ->
    case (I >= N) of
        true -> al_cons(RtM, CloM);
        false ->
            Ins = xa_air_v_inst_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Tgt = xa_air_v_callee_name(xa_air_inst_args(Ins)),
            case (Op =:= "call.rt") of
                true -> xa_acr_st_scan_insts(Insts, al_wrap((I + 1)), N, xa_sb_put(Tgt, true, RtM), CloM);
                false -> case (Op =:= "h.clo.new") of
                    true -> xa_acr_st_scan_insts(Insts, al_wrap((I + 1)), N, RtM, xa_sb_put(Tgt, true, CloM));
                    false -> xa_acr_st_scan_insts(Insts, al_wrap((I + 1)), N, RtM, CloM)
                end
            end
    end.

%% Collect call.rt/tailcall.rt and h.clo.new target names across all blocks of a function.
% local
xa_acr_st_scan_blks(Blks, I, Nb, RtM, CloM) ->
    case (I >= Nb) of
        true -> al_cons(RtM, CloM);
        false ->
            Blk = xa_air_v_blk_at(Blks, I),
            Insts = xa_air_blk_insts(Blk),
            R0 = xa_acr_st_scan_insts(Insts, 0, xa_air_v_ninsts(Insts), RtM, CloM),
            Tm = xa_air_blk_term(Blk),
            Rt1 = case ((not (Tm =:= nil orelse Tm =:= [])) andalso (al_str(xa_air_term_op(Tm)) =:= "tailcall.rt")) of
                true -> xa_sb_put(xa_air_v_callee_name(xa_air_term_args(Tm)), true, al_car(R0));
                false -> al_car(R0)
            end,
            xa_acr_st_scan_blks(Blks, al_wrap((I + 1)), Nb, Rt1, al_cdr(R0))
    end.

%% Collect all call.rt/tailcall.rt and h.clo.new target names across an AIR-L module.
% local
xa_acr_st_scan_mod(Fns, RtM, CloM) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(RtM, CloM);
        false ->
            Blks = xa_air_fn_blocks(al_car(Fns)),
            R = xa_acr_st_scan_blks(Blks, 0, xa_air_v_nblks(Blks), RtM, CloM),
            xa_acr_st_scan_mod(al_cdr(Fns), al_car(R), al_cdr(R))
    end.

%% Compile every AIR-L function via xa-be-x64-compile-fn, apply the production peephole (xa-peephole-o2 when o2-p,
%% else the module's tier) and verify its post-RA machine CFG with its exact jump tables, as
%% xa-acr-c-compile-user-fns does.
% local
xa_acr_st_compile_and_verify(Fns, FnLblMap, DataMap, Cmod, O2P, Cnt, MaxNp) ->
    case (Fns =:= nil orelse Fns =:= []) of
        true -> al_cons(Cnt, MaxNp);
        false ->
            Fn = al_car(Fns),
            Fname = xa_air_fn_name(Fn),
            OldData = xa_cmod_xcmdata(Cmod),
            Cr = xa_be_x64_compile_fn(Fn, FnLblMap, DataMap, Cmod, nil),
            case al_truthy(xa_air_err_p(Cr)) of
                true -> error(xa_cat4("acr-pass-selftest: x64 compile failed for ", Fname, ": ", al_cdr(Cr)));
                false ->
                    Ir0 = al_nth(0, al_cdr(Cr)),
                    Ncmod = al_nth(1, al_cdr(Cr)),
                    Ir = case al_truthy(O2P) of
                        true -> xa_peephole_o2(Ir0);
                        false -> xa_peephole_for_mod(Ir0, Ncmod)
                    end,
                    JtblMap = xa_acr_extract_jtbls(xa_cmod_xcmdata(Ncmod), OldData, nil, #{}),
                    Vr = xa_acr_verify_post_ra_cfg_opts(Fname, Ir, JtblMap),
                    case (al_null(al_car(Vr)) orelse (al_cdr(Vr) =< 0)) of
                        true -> error(("acr-pass-selftest: bad CFG verifier result for " ++ Fname));
                        false ->
                            xa_acr_st_compile_and_verify(
                                al_cdr(Fns),
                                FnLblMap,
                                DataMap,
                                Ncmod,
                                O2P,
                                al_wrap((Cnt + 1)),
                                case (al_cdr(Vr) > MaxNp) of
                                    true -> al_cdr(Vr);
                                    false -> MaxNp
                                end
                            )
                    end
            end
    end.

%% Assert that condition cond-p holds, otherwise abort selftest with msg.
% local
xa_acr_st_assert(CondP, Msg) ->
    case al_truthy(CondP) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED: " ++ Msg))
    end.

%% Cons n trivial filler definitions (st-fill-<i>) onto acc, so a selftest module reaches the parallel size of the
%% fused front half.
% local
xa_acr_st_fill_forms(I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false ->
            xa_acr_st_fill_forms(
                al_wrap((I + 1)),
                N,
                al_cons([def, al_sym(("st-fill-" ++ al_str(I))), [x], ['fx+', x, I]], Acc)
            )
    end.

%% Prepare forms as xa-acr-front does, then run the fused fast path (fast-p) or the canonical front half on them.
% local
% !caps: (!jit !io !try)
xa_acr_st_front_run(Forms, O2P, FastP) ->
    Cmod0 = xa_air_prep_cmod_opts(Forms, "all", true, nil, true, O2P, nil, nil, true),
    TopFn = xa_air_pick_top_fn(xa_cmod_xcmfuns(Cmod0), 0),
    Lm = xa_air_build_fn_lbl_map(Cmod0, TopFn),
    case al_truthy(FastP) of
        true -> xa_acr_fr_fast(Cmod0, TopFn, Lm, true, "acr-st: jit");
        false -> xa_acr_fr_seq(Cmod0, TopFn, Lm, true, true, "acr-st: jit")
    end.

%% Assert that the fused fast path returns exactly the canonical front half (-O1 and -O2) on a parallel-size module
%% with a hook stub, and that a malformed stub there fails the fast path and draws the canonical rejection.
% local
% !caps: (!jit !io !try)
xa_acr_st_front_fast_path() ->
    Good = xa_acr_st_fill_forms(
        0,
        180,
        [
            [def, '__acr_rt_link', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
            [def, 'do-link', [p], ['!actors'], ['__acr_rt_link', p]]
        ]
    ),
    Bad = xa_acr_st_fill_forms(
        0,
        180,
        [[def, '__acr_rt_link', [p], [eq, p, p]], [def, 'do-link', [p], ['!actors'], ['__acr_rt_link', p]]]
    ),
    FastBad = al_try(fun() -> xa_acr_st_front_run(Bad, nil, true) end),
    FrontBad = al_try(fun() -> xa_acr_front(Bad, nil, true, "acr-st: jit") end),
    xa_acr_st_assert(
        (xa_acr_st_front_run(Good, nil, true) =:= xa_acr_st_front_run(Good, nil, nil)),
        "fused front half differs from the canonical front half (-O1)"
    ),
    xa_acr_st_assert(
        (xa_acr_st_front_run(Good, true, true) =:= xa_acr_st_front_run(Good, true, nil)),
        "fused front half differs from the canonical front half (-O2)"
    ),
    xa_acr_st_assert((al_at(FastBad, 0) =:= err), "fused front half accepted a malformed hook stub"),
    xa_acr_st_expect_msg("front-fast-path-bad-stub", FrontBad, "must declare !actors").

%% Check that no stock actor rt_clo_* label remains in bclo-refs.
% local
xa_acr_st_no_stock_actor_bclos(Refs) ->
    case (Refs =:= nil orelse Refs =:= []) of
        true -> true;
        false -> case al_truthy(xa_acr_p_actor_stock_clo_p(al_car(Refs))) of
            true -> nil;
            false -> xa_acr_st_no_stock_actor_bclos(al_cdr(Refs))
        end
    end.

%% Reject malformed Wave 6.5 hooks before their calls become privileged runtime calls.
% local
% !caps: (!jit !io !try)
xa_acr_st_endpoint_signal_hooks() ->
    xa_acr_st_expect_audit_msg(
        "signal-arm-no-io",
        [[def, '__acr_rt_signal_arm', nil, nil], [def, f, nil, ['__acr_rt_signal_arm']]],
        nil,
        "must declare !io"
    ),
    xa_acr_st_expect_audit_msg(
        "signal-wait-no-timeout-argument",
        [
            [def, '__acr_rt_signal_wait', nil, '!io', ['let', [['_t', ['sys-time-ns']]], nil]],
            [def, f, nil, '!io', ['__acr_rt_signal_wait']]
        ],
        nil,
        "takes 0 parameter(s), expected 1"
    ),
    xa_acr_st_expect_audit_msg(
        "peer-address-first-class-stub",
        [
            [
                def,
                '__acr_rt_tcp_peer_addr',
                [fd],
                '!io',
                ['let', [['_t', ['sys-time-ns']]], ['if', [eq, fd, 0], nil, ""]]
            ],
            [def, f, nil, ['!io', '!dyn'], ['let', [[g, '__acr_rt_tcp_peer_addr']], [funcall, g, 0]]]
        ],
        nil,
        "first-class value"
    ).

%% Check feature gating, hook rewrites and forbidden runtime references in audit order.
% local
% !caps: (!jit !io !try)
xa_acr_st_audit_cases() ->
    xa_acr_st_expect_audit_err("mmap-file", [[def, f, nil, ['!fs-ro'], ['mmap-file', "/tmp/x"]]]),
    xa_acr_st_expect_audit_err(
        "xa-jit-call",
        [
            [
                def,
                f,
                nil,
                ['!jit', '!io', '!try'],
                ['xa-jit-call', [quote, [[def, g, nil, 1]]], [quote, g], nil]
            ]
        ]
    ),
    xa_acr_st_expect_audit_err(
        "hclo-mmap-file",
        [[def, f, nil, ['!fs-ro', '!dyn'], ['let', [[g, 'mmap-file']], g]]]
    ),
    xa_acr_st_endpoint_signal_hooks(),
    begin
        NlForms = [[def, f, nil, ['!net', '!actors'], ['node-listen', 1, 9000]]],
        NlS1 = xa_air_m4b_stage1_user(NlForms, "all", true, nil, nil),
        NlR = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, NlS1), al_nth(2, NlS1), al_nth(6, NlS1), true) end),
        xa_acr_st_assert((al_at(NlR, 0) =:= ok), "node-listen should be accepted by acr-pass now")
    end,
    xa_acr_st_expect_audit_msg(
        "hook-stub-no-cap",
        [[def, '__acr_rt_link', [p], [eq, p, p]], [def, f, [p], ['__acr_rt_link', p]]],
        nil,
        "must declare !actors"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-first-class",
        [
            [def, '__acr_rt_trap_exit', [flag], ['!actors'], ['let', [[s, [self]]], ['if', flag, true, nil]]],
            [def, f, nil, ['!actors', '!dyn'], ['let', [[g, '__acr_rt_trap_exit']], [funcall, g, true]]]
        ],
        nil,
        "first-class value"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-wrong-arity",
        [
            [def, '__acr_rt_exit_signal', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
            [def, f, [p], ['!actors'], ['__acr_rt_exit_signal', p]]
        ],
        nil,
        "takes 1 parameter(s), expected 2"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-extra-arity",
        [
            [
                def,
                '__acr_rt_tcp_close',
                [fd, x],
                '!io',
                ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, [eq, fd, x]]]
            ],
            [def, f, [fd], '!io', ['__acr_rt_tcp_close', fd, fd]]
        ],
        nil,
        "takes 2 parameter(s), expected 1"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-f64-o1",
        [
            [
                'def-',
                '__acr_rt_trap_exit',
                [[x, f64]],
                '->',
                f64,
                ['!actors'],
                ['let', [[s, [self]]], ['+', x, 1.0]]
            ],
            [def, f, nil, ['!actors'], [list, "got", ['__acr_rt_trap_exit', 3.14]]]
        ],
        nil,
        "hook stub __acr_rt_trap_exit"
    ),
    xa_acr_st_expect_audit_msg(
        "hook-stub-f64-o2",
        [
            [
                'def-',
                '__acr_rt_trap_exit',
                [[x, f64]],
                '->',
                f64,
                ['!actors'],
                ['let', [[s, [self]]], ['+', x, 1.0]]
            ],
            [def, f, nil, ['!actors'], [list, "got", ['__acr_rt_trap_exit', 3.14]]]
        ],
        true,
        "hook stub __acr_rt_trap_exit"
    ),
    begin
        LinkForms = [
            [def, '__acr_rt_link', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
            [def, 'do-link', [p], ['!actors'], ['__acr_rt_link', p]]
        ],
        xa_acr_st_expect_site_msg(
            "hook-site-tailcall-arity",
            LinkForms,
            "bad_site_arity",
            ["val"],
            nil,
            xa_air_mk_term("tailcall", [['imm-sym', "__acr_rt_link"], [var, "p"], [var, "p"]], nil, nil),
            "called with 2 argument(s)"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-call-arity",
            LinkForms,
            "bad_site_call0",
            ["val"],
            [xa_air_mk_inst([["r", "val"]], "call", [['imm-sym', "__acr_rt_link"]], nil, nil, nil)],
            xa_air_mk_term("ret", [[var, "r"]], nil, nil),
            "called with 0 argument(s)"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-raw-i64-arg",
            LinkForms,
            "bad_site_i64",
            ["val"],
            nil,
            xa_air_mk_term("tailcall.u", [['imm-sym', "__acr_rt_link"], ['imm-i', 5]], nil, nil),
            "non-val argument"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-f64-dst",
            LinkForms,
            "bad_site_f64",
            ["val"],
            [xa_air_mk_inst([["r", "f64"]], "call.u", [['imm-sym', "__acr_rt_link"], [var, "p"]], nil, nil, nil)],
            xa_air_mk_term("ret", [[var, "p"]], nil, nil),
            "result is not a single val"
        ),
        xa_acr_st_expect_site_msg(
            "hook-site-f64-tail",
            LinkForms,
            "bad_site_f64_tail",
            ["f64"],
            nil,
            xa_air_mk_term("tailcall", [['imm-sym', "__acr_rt_link"], [var, "p"]], nil, nil),
            "result is not a single val"
        )
    end,
    begin
        SH = xa_air_m4b_stage1_user(
            [
                [
                    def,
                    evil__acr_rt_exit_signal,
                    [p, r],
                    '!io',
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], r, p]]
                ],
                [def, 'pure-kill', [p], '!io', [evil__acr_rt_exit_signal, p, [quote, kill]]],
                [
                    def,
                    '__acr_rt_epoll_wait_fd',
                    [fd, ev, tmo],
                    '!io',
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, fd]]
                ],
                [def, 'raw-wait', [fd], '!io', ['__acr_rt_epoll_wait_fd', fd, 1, 0]],
                [def, '__acr_rt_unlink', [p], ['!actors'], ['let', [[s, [self]]], [eq, p, s]]],
                [def, 'do-unlink', [p], ['!actors'], ['__acr_rt_unlink', p]]
            ],
            "all",
            true,
            nil,
            nil
        ),
        HR = xa_acr_audit_and_rewrite_mod(al_nth(4, SH), al_nth(2, SH), al_nth(6, SH), nil),
        HFns = xa_air_mod_funcs(al_nth(0, HR)),
        HRt = al_car(xa_acr_st_scan_mod(HFns, #{}, #{})),
        SA = xa_air_m4b_stage1_user(
            [
                [
                    def,
                    '__acr_rt_exit_signal',
                    [p, r],
                    ['!actors'],
                    ['let', [[s, [self]]], ['if', [eq, p, s], r, true]]
                ],
                [
                    def,
                    'do-exit',
                    [p, r],
                    ['!actors'],
                    ['let', [[x, ['__acr_rt_exit_signal', p, r]]], ['if', x, 1, 0]]
                ],
                [
                    def,
                    '__acr_rt_udp_send_to',
                    [fd, host, port, data, tmo],
                    '!io',
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, [list, fd, host, port, data, tmo]]]
                ],
                [def, 'do-udp', [fd], '!io', ['__acr_rt_udp_send_to', fd, "127.0.0.1", 9, "x", 0]]
            ],
            "all",
            true,
            nil,
            true
        ),
        AR = xa_acr_audit_and_rewrite_mod(al_nth(4, SA), al_nth(2, SA), al_nth(6, SA), true),
        AFns = xa_air_mod_funcs(al_nth(0, AR)),
        ARt = al_car(xa_acr_st_scan_mod(AFns, #{}, #{})),
        xa_acr_st_assert(
            (not al_truthy(xa_sb_has_p("rt_acr_exit_signal", HRt))),
            "suffix-named function rewritten to a hook"
        ),
        xa_acr_st_assert(
            (not al_truthy(xa_sb_has_p("rt_acr_epoll_wait_fd", HRt))),
            "raw-i64 epoll name rewritten to a hook"
        ),
        xa_acr_st_assert(xa_sb_has_p("rt_acr_unlink", HRt), "missing rt_acr_unlink hook rewrite"),
        xa_acr_st_assert(
            xa_sb_has_p("rt_acr_exit_signal", ARt),
            "missing rt_acr_exit_signal hook rewrite (-O2)"
        ),
        xa_acr_st_assert(
            xa_sb_has_p("rt_acr_udp_send_to", ARt),
            "missing rt_acr_udp_send_to hook rewrite (-O2)"
        ),
        xa_acr_st_assert_hook_cap(HFns, "rt_acr_unlink", "actors", al_cons(0, 0)),
        xa_acr_st_assert_hook_cap(AFns, "rt_acr_exit_signal", "actors", al_cons(0, 0)),
        xa_acr_st_assert_hook_cap(AFns, "rt_acr_udp_send_to", "io", al_cons(0, 0))
    end,
    xa_acr_st_expect_audit_msg(
        "hook-stub-sendfile-io-only",
        [
            [
                def,
                '__acr_rt_tcp_sendfile',
                [fd, spec, tmo],
                '!io',
                ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, fd]]
            ],
            [def, f, [fd], '!io', ['__acr_rt_tcp_sendfile', fd, "x", 0]]
        ],
        nil,
        "must declare !io !fs-ro"
    ),
    begin
        SF = xa_air_m4b_stage1_user(
            [
                [
                    def,
                    '__acr_rt_tcp_sendfile',
                    [fd, spec, tmo],
                    ['!io', '!fs-ro'],
                    ['let', [['_t', ['sys-time-ns']]], ['if', ['fx=', '_t', 0], nil, fd]]
                ],
                [def, 'do-sendfile', [fd], ['!io', '!fs-ro'], ['__acr_rt_tcp_sendfile', fd, "x", 0]]
            ],
            "all",
            true,
            nil,
            nil
        ),
        FR = xa_acr_audit_and_rewrite_mod(al_nth(4, SF), al_nth(2, SF), al_nth(6, SF), true),
        FFns = xa_air_mod_funcs(al_nth(0, FR)),
        xa_acr_st_assert_hook_cap(FFns, "rt_acr_tcp_sendfile", 3, al_cons(0, 0))
    end,
    SOk = xa_air_m4b_stage1_user([[def, id, [x], x]], "all", true, nil, nil),
    RBclo = al_try(fun() -> xa_acr_audit_and_rewrite_mod(al_nth(4, SOk), al_nth(2, SOk), ["rt_clo_mmap_file"], true) end),
    BadLmod = xa_air_mk_mod(
        "m",
        [["d0", "sym", "rt_b_mmap_file"]],
        xa_air_mod_funcs(al_nth(4, SOk)),
        xa_air_mod_attrs(al_nth(4, SOk))
    ),
    RData = al_try(fun() -> xa_acr_audit_and_rewrite_mod(BadLmod, al_nth(2, SOk), nil, true) end),
    xa_acr_st_assert((al_at(RBclo, 0) =:= err), "bclo-refs0 rt_clo_mmap_file not rejected"),
    xa_acr_st_assert((al_at(RData, 0) =:= err), "lmod-data rt_b_mmap_file not rejected").

%% Exercise rewriting, poll insertion and compilation at both optimization levels; retain O1 stats.
% local
% !caps: (!jit !io !try)
xa_acr_st_rewrite_program() ->
    Forms = [
        [
            def,
            'spin-sum',
            [n, acc],
            ['if', ['fx<=', n, 0], acc, ['spin-sum', ['fx-', n, 1], ['fx+', acc, n]]]
        ],
        [
            def,
            'nested-loop',
            [i, j, acc],
            [
                'if',
                ['fx<=', i, 0],
                acc,
                [
                    'if',
                    ['fx<=', j, 0],
                    ['nested-loop', ['fx-', i, 1], 5, acc],
                    ['nested-loop', i, ['fx-', j, 1], ['fx+', acc, ['fx+', i, j]]]
                ]
            ]
        ],
        [
            def,
            'two-switches',
            [x, y],
            [
                'let',
                [
                    [a, ['case', x, [0, 10], [1, 20], [2, 30], [3, 40], [4, 50], [5, 60], ['else', 99]]],
                    [b, ['case', y, [0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 6], ['else', 7]]]
                ],
                ['fx+', a, b]
            ]
        ],
        [
            def,
            'mixed-switch',
            [x, y],
            [
                'let',
                [
                    [
                        r,
                        [
                            'case',
                            x,
                            [0, ['fx+', y, 1]],
                            [1, y],
                            [2, ['fx*', y, 2]],
                            [3, 7],
                            [4, y],
                            [5, ['fx-', y, 3]],
                            ['else', 0]
                        ]
                    ]
                ],
                ['fx+', r, 1]
            ]
        ],
        [def, 'make-adder', [k], [lambda, [x], ['fx+', x, k]]],
        [def, ping, [n], ['if', ['fx<=', n, 0], 0, [pong, ['fx-', n, 1]]]],
        [def, pong, [n], ['if', ['fx<=', n, 0], 1, [ping, ['fx-', n, 1]]]],
        [
            def,
            'try-demo',
            [x],
            ['!try'],
            ['xa-try', [lambda, nil, ['if', ['fx=', x, 0], [error, "boom"], ['fx+', x, 1]]]]
        ],
        [
            def,
            'par-demo',
            [xs, v],
            ['!actors', '!dyn'],
            [
                'let*',
                [
                    [f, [future, ['+', 1, 2]]],
                    [fv, [force, f]],
                    [pl, ['par-let', [[a, ['+', 10, 20]], [b, ['+', 30, 40]]], ['+', a, b]]],
                    [m1, [pmap, [lambda, [x], ['+', x, 1]], xs]],
                    [m2, ['pmap-vec', [lambda, [x], ['+', x, 1]], v]],
                    [pf, [pfold, [lambda, [x], x], [lambda, [a, b], ['+', a, b]], 0, xs]],
                    [pclos, [list, force]]
                ],
                [list, fv, pl, m1, m2, pf, pclos]
            ]
        ],
        [
            def,
            'actor-demo',
            [target],
            ['!actors', '!dyn'],
            [
                'let*',
                [
                    [me, [self]],
                    [child, [spawn, [lambda, [a, b], ['fx+', a, b]], [list, 1, 2]]],
                    [mon, [monitor, child]],
                    [t1, ['recv-timeout', 10]],
                    [m1, [recv]],
                    [m2, ['recv-match', [[list, [quote, ok], v], v], ['after', 5, [quote, to]]]],
                    [clos, [list, self, spawn, send, recv, 'recv-timeout', monitor, car]]
                ],
                ['if', [null, target], [list, me, child, mon, t1, m1, m2, clos], [send, target, m2]]
            ]
        ]
    ],
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    FnLblMap = xa_acr_st_add_acr_bclos(al_nth(1, S1)),
    Cmod0b = al_nth(2, S1),
    DataMap = al_nth(3, S1),
    Lmod0 = al_nth(4, S1),
    Bclo0 = al_nth(6, S1),
    CoopR = xa_acr_audit_and_rewrite_mod(Lmod0, Cmod0b, Bclo0, nil),
    CoopStats = al_nth(2, CoopR),
    PreR = xa_acr_audit_and_rewrite_mod(Lmod0, Cmod0b, Bclo0, true),
    LmodNew = al_nth(0, PreR),
    BcloNew = al_nth(1, PreR),
    Stats = al_nth(2, PreR),
    Scan = xa_acr_st_scan_mod(xa_air_mod_funcs(LmodNew), #{}, #{}),
    RtSeen = al_car(Scan),
    CloSeen = al_cdr(Scan),
    xa_acr_st_assert((al_nth(2, CoopStats) =:= 0), "coop mode should insert 0 polls"),
    xa_acr_st_assert((al_nth(1, CoopStats) > 0), "coop mode should rewrite actor ops"),
    xa_acr_st_assert((al_nth(0, Stats) > 0), "expected non-zero function count"),
    xa_acr_st_assert((al_nth(1, Stats) >= 12), "expected actor call + closure rewrites"),
    xa_acr_st_assert((al_nth(2, Stats) > 0), "expected preemption polls inserted"),
    xa_acr_st_assert(
        xa_acr_st_no_stock_actor_bclos(BcloNew),
        "stock actor rt_clo_* leaked into bclo-refs-new"
    ),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_self", RtSeen))), "rt_b_self not rewritten"),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_spawn", RtSeen))), "rt_b_spawn not rewritten"),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_send", RtSeen))), "rt_b_send not rewritten"),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_recv", RtSeen))), "rt_b_recv not rewritten"),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("rt_b_recv_timeout", RtSeen))),
        "rt_b_recv_timeout not rewritten"
    ),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("rt_b_recv_mbox_raw", RtSeen))),
        "rt_b_recv_mbox_raw not rewritten"
    ),
    xa_acr_st_assert((not al_truthy(xa_sb_has_p("rt_b_monitor", RtSeen))), "rt_b_monitor not rewritten"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_self", RtSeen), "missing rt_acr_self"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_spawn", RtSeen), "missing rt_acr_spawn"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_send", RtSeen), "missing rt_acr_send"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv", RtSeen), "missing rt_acr_recv"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_timeout", RtSeen), "missing rt_acr_recv_timeout"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_recv_mbox_raw", RtSeen), "missing rt_acr_recv_mbox_raw"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_monitor", RtSeen), "missing rt_acr_monitor"),
    xa_acr_st_assert(xa_sb_has_p("rt_acr_poll", RtSeen), "missing rt_acr_poll"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_self", CloSeen), "missing __acr_b_self"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_spawn", CloSeen), "missing __acr_b_spawn"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_send", CloSeen), "missing __acr_b_send"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv", CloSeen), "missing __acr_b_recv"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_recv_timeout", CloSeen), "missing __acr_b_recv_timeout"),
    xa_acr_st_assert(xa_sb_has_p("__acr_b_monitor", CloSeen), "missing __acr_b_monitor"),
    Cv = xa_acr_st_compile_and_verify(xa_air_mod_funcs(LmodNew), FnLblMap, DataMap, Cmod0b, nil, 0, 0),
    S1O2 = xa_air_m4b_stage1_user(Forms, "all", true, nil, true),
    PreO2 = xa_acr_audit_and_rewrite_mod(al_nth(4, S1O2), al_nth(2, S1O2), al_nth(6, S1O2), true),
    CvO2 = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, PreO2)),
        xa_acr_st_add_acr_bclos(al_nth(1, S1O2)),
        al_nth(3, S1O2),
        al_nth(2, S1O2),
        true,
        0,
        0
    ),
    DtS1 = xa_air_m4b_stage1_user(
        [
            [def, g, [b, x, n], [list, b, x, n]],
            ['def-', f, [[b, str], [m, map]], [g, b, [get, m, 51], 3]],
            [def, 'use-f', [b, m], [f, b, m]]
        ],
        "all",
        true,
        true,
        true
    ),
    DtPre = xa_acr_audit_and_rewrite_mod(al_nth(4, DtS1), al_nth(2, DtS1), al_nth(6, DtS1), true),
    DtCv = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, DtPre)),
        xa_acr_st_add_acr_bclos(al_nth(1, DtS1)),
        al_nth(3, DtS1),
        al_nth(2, DtS1),
        true,
        0,
        0
    ),
    xa_acr_st_assert((al_car(CvO2) > 0), "-O2 compile-and-verify returned 0 funcs"),
    xa_acr_st_assert((al_car(DtCv) > 0), "-O2 dead-trampoline program returned 0 funcs"),
    al_cons(Cv, Stats).

%% Check cycle-header safety, exact path lengths and post-RA CFG acceptance and rejection.
% local
% !caps: !try
xa_acr_st_cfg_cases() ->
    begin
        PtrFn = xa_air_opt_rebuild_fn(
            xa_air_mk_fn("ptr_hdr_bad", [["p", "ptr", nil]], ["val"], 0, 0, nil, nil, nil, nil, nil),
            xa_air_list_to_vec(
                [
                    xa_air_mk_blk(
                        0,
                        "entry",
                        [["p", "ptr", nil]],
                        al_vec([]),
                        xa_air_mk_term("jump", [['blk-ref', "hdr", [[var, "p"]]]], nil, nil),
                        nil
                    ),
                    xa_air_mk_blk(
                        1,
                        "hdr",
                        [["q", "ptr", nil]],
                        al_vec([]),
                        xa_air_mk_term("jump", [['blk-ref', "hdr", [[var, "q"]]]], nil, nil),
                        nil
                    )
                ]
            )
        ),
        PtrMod = xa_air_mk_mod("ptr_bad", nil, [PtrFn], nil),
        PtrR = al_try(fun() -> xa_acr_audit_and_rewrite_mod(PtrMod, nil, nil, true) end),
        xa_acr_st_assert((al_at(PtrR, 0) =:= err), "cycle header with raw ptr param was not rejected")
    end,
    xa_acr_st_assert(
        (xa_acr_cfg_all_paths(
            0,
            5,
            nil,
            0,
            al_vec([1, 2, 4, 3, 7]),
            al_vec([[1, 2], [3], [3], nil, nil]),
            "decimal_diamond",
            "acr-cfg: poll-free cycle detected in "
        ) =:= 8),
        "longest post-RA path did not include the longer arm and shared join"
    ),
    xa_acr_st_expect_cfg_err(
        "poll-free-loop-after-entry",
        "mut_loop",
        [
            [0, "xfn_mut_loop"],
            [18, 5],
            [9, "rt_acr_poll"],
            [0, ".Lhdr"],
            [12, 7, 8],
            [10, 7, 0],
            [5, "ne", ".Lhdr"],
            [19, 5],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "poll-free-entry-loop",
        "mut_entry_loop",
        [[0, "xfn_mut_el"], [12, 7, 8], [5, "ne", "xfn_mut_el"], [21]]
    ),
    xa_acr_st_expect_cfg_err(
        "unpolled-ext-tail-jmp",
        "mut_tail",
        [[0, "xfn_mut_tail"], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "unpolled-indirect-jmp-r",
        "mut_ind",
        [[0, "xfn_mut_ind"], [2, 11, 10, 4], [60, 11]]
    ),
    xa_acr_st_expect_cfg_err(
        "spoofed-jtbl-clobbered-reg",
        "mut_spoof",
        [[0, "xfn_mut_spoof"], [15, 11, "xjtbl_0"], [2, 11, 10, 4], [60, 11], [0, "xjta_0"], [21]]
    ),
    xa_acr_st_expect_cfg_err(
        "backedge-lands-after-poll",
        "mut_after_poll",
        [[0, "xfn_mut_ap"], [9, "rt_acr_poll"], [0, ".Lafter"], [11, 7, 8], [7, ".Lafter"]]
    ),
    xa_acr_st_expect_cfg_err(
        "address-taken-pad-ext-tail-jmp",
        "mut_pad",
        [[0, "xfn_mut_pad"], [15, 0, 90000002], [9, "rt_acr_poll"], [21], [0, 90000002], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "shield-bypass-dead-edge-into-pad",
        "shield_bypass",
        [
            [0, "xfn_shield"],
            [15, 0, 90000002],
            [9, "rt_acr_poll"],
            [21],
            [0, 90000001],
            [7, 90000002],
            [0, 90000002],
            [7, "xfn_other"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "polled-edge-into-pad",
        "mut_polled_pad",
        [
            [0, "xfn_mut_pp"],
            [15, 0, 90000002],
            [9, "rt_acr_poll"],
            [7, 90000002],
            [0, 90000002],
            [7, "xfn_other"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "rip-load-addr-taken-pad",
        "mut_rip_pad",
        [[0, "xfn_mut_rp"], [16, 1, 90000002], [9, "rt_acr_poll"], [0, 90000002], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "local-call-target-entry",
        "mut_lcall",
        [[0, "xfn_mut_lc"], [9, "rt_acr_poll"], [9, 90000002], [21], [0, 90000002], [7, "xfn_other"]]
    ),
    xa_acr_st_expect_cfg_err(
        "global-entry-after-poll",
        "mut_global",
        [[0, "xfn_mut_ge"], [9, "rt_acr_poll"], [0, "xfn_mut_ge_alt"], [7, "xfn_other"]]
    ),
    begin
        DeadR = xa_acr_verify_post_ra_cfg(
            "dead_tramp",
            [
                [0, "xfn_dead_tramp"],
                [9, "rt_acr_poll"],
                [10, 1, 7],
                [5, "ne", 90000040],
                [7, 90000042],
                [0, 90000039],
                [7, 90000040],
                [0, 90000042],
                [7, "xfn_other"],
                [0, 90000040],
                [9, "rt_b_map_get_raw"],
                [7, 90000042]
            ]
        ),
        ImmR = xa_acr_verify_post_ra_cfg(
            "dead_tramp_imm",
            [
                [0, "xfn_dead_imm"],
                [9, "rt_acr_poll"],
                [4, 1, 90000042],
                [10, 1, 90000039],
                [5, "ne", 90000040],
                [7, 90000042],
                [0, 90000039],
                [7, 90000040],
                [0, 90000042],
                [7, "xfn_other"],
                [0, 90000040],
                [9, "rt_b_map_get_raw"],
                [7, 90000042]
            ]
        ),
        xa_acr_st_assert(
            (al_car(DeadR) =:= true),
            "dead -O2 trampoline label wrongly treated as an entry root"
        ),
        xa_acr_st_assert((al_car(ImmR) =:= true), "numeric immediate wrongly treated as a label reference")
    end,
    JtIr = [
        [0, "xfn_jt"],
        [9, "rt_acr_poll"],
        [10, 0, 0],
        [5, "e", "xjta_b_1"],
        [0, ".Ldisp"],
        [15, 11, "xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "xjta_b_2"],
        [21],
        [4, 0, 1],
        [21],
        [0, "xjta_b_1"],
        [7, ".Ldisp"]
    ],
    JtOkIr = [
        [0, "xfn_jt_ok"],
        [9, "rt_acr_poll"],
        [15, 11, "xjtbl_8"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "xjta_b_3"],
        [21],
        [4, 0, 1],
        [21],
        [0, "xjta_b_4"],
        [4, 0, 2],
        [21]
    ],
    JtOk = xa_acr_verify_post_ra_cfg_opts("jt_ok", JtOkIr, xa_sb_put("xjtbl_8", ["xjta_b_3", "xjta_b_4"], #{})),
    xa_acr_st_expect_cfg_err_jt(
        "jtbl-exact-target-poll-free-cycle",
        "jt_cycle",
        JtIr,
        xa_sb_put("xjtbl_7", ["xjta_b_2", "xjta_b_1"], #{})
    ),
    xa_acr_st_expect_cfg_err_jt(
        "jtbl-nonlocal-target",
        "jt_ext",
        JtOkIr,
        xa_sb_put("xjtbl_8", ["xjta_b_3", "xfn_other"], #{})
    ),
    xa_acr_st_expect_cfg_err_jt(
        "jtbl-missing-table",
        "jt_missing",
        JtOkIr,
        xa_sb_put("xjtbl_9", ["xjta_b_3"], #{})
    ),
    xa_acr_st_assert((al_car(JtOk) =:= true), "exact jump-table wiring rejected a valid dispatch").

%% In the load-to-jump window, only the whitelisted non-clobbering moves preserve the exact table edge.
% local
% !caps: !try
xa_acr_st_jtbl_move_cases() ->
    Prefix = [[0, "xfn_jt_move"], [9, "rt_acr_poll"], [15, 11, "xjtbl_8"], [44, 11, 11, 0]],
    Suffix = [[60, 11], [0, "xjta_b_3"], [21]],
    Tables = xa_sb_put("xjtbl_8", ["xjta_b_3"], #{}),
    Valid = xa_append_fast(Prefix, [[1, 0, 3] | [[1, 1, 11] | al_cons([2, 10, 5, -16], Suffix)]]),
    Clobber = xa_append_fast(Prefix, [[1, 0, 3] | al_cons([1, 11, 3], Suffix)]),
    ClobberMem = xa_append_fast(Prefix, al_cons([2, 11, 5, -16], Suffix)),
    NonFrame = xa_append_fast(Prefix, al_cons([2, 0, 11, 0], Suffix)),
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jt_move", Valid, Tables)),
        "unrelated moves invalidated a loaded jump table"
    ),
    xa_acr_st_expect_cfg_err_jt("jtbl-loaded-target-clobbered", "jt_move", Clobber, Tables),
    xa_acr_st_expect_cfg_err_jt("jtbl-restore-clobbers-target", "jt_move", ClobberMem, Tables),
    xa_acr_st_expect_cfg_err_jt("jtbl-non-frame-load", "jt_move", NonFrame, Tables).

%% Jump-table dispatch fixture with the instructions `mid` between its table load and `jmp r11` (two copy-free targets
%% listed in table xjtbl_jr, plus the bounds-check default).
% local
xa_acr_st_jr_ir(Mid) ->
    xa_append_fast(
        [
            [0, "xfn_jr"],
            [9, "rt_acr_poll"],
            [1, 0, 3],
            [10, 0, 2],
            [5, "ae", ".Ljr_def"],
            [15, 11, "xjtbl_jr"],
            [44, 11, 11, 0]
        ],
        xa_append_fast(
            Mid,
            [
                [60, 11],
                [0, "xjta_b_jr0"],
                [4, 0, 1],
                [21],
                [0, "xjta_b_jr1"],
                [4, 0, 2],
                [21],
                [0, ".Ljr_def"],
                [4, 0, 3],
                [21]
            ]
        )
    ).

%% Poll-free cycle fixture: target xjta_b_jr1 of the xjtbl_jr dispatch, with the instructions `mid` between its table
%% load and `jmp r11`, jumps straight back to the dispatch.
% local
xa_acr_st_jr_cycle_ir(Mid) ->
    xa_append_fast(
        [[0, "xfn_jrc"], [9, "rt_acr_poll"], [0, ".Ljr_disp"], [15, 11, "xjtbl_jr"], [44, 11, 11, 0]],
        xa_append_fast(Mid, [[60, 11], [0, "xjta_b_jr0"], [21], [0, "xjta_b_jr1"], [7, ".Ljr_disp"]])
    ).

%% Run the x86-64 verifier on IR with jump-table map jm and assert an acr-cfg reject naming needle.
% local
% !caps: !try
xa_acr_st_expect_cfg_msg(Label, Ir, Jm, Needle) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_opts(Label, Ir, Jm) end),
    case ((al_at(R, 0) =:= err) andalso
        al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:")) andalso
        (string_find(al_at(R, 1), Needle, 0) >= 0)) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" ++ Needle ++ "\" for " ++ Label ++ "): " ++ format_sexp(R)))
    end.

%% Compile forms through Stage 1, the ACR rewrite, the x86-64 backend and the production peephole at -O1 and -O2,
%% verifying each function's post-RA CFG with its exact jump tables (an unclaimed target aborts the selftest).
% local
% !caps: (!jit !io !try)
xa_acr_st_jt_pipeline(Label, Forms) ->
    S1 = xa_air_m4b_stage1_user(Forms, "all", true, nil, nil),
    R1 = xa_acr_audit_and_rewrite_mod(al_nth(4, S1), al_nth(2, S1), al_nth(6, S1), true),
    Cv1 = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, R1)),
        xa_acr_st_add_acr_bclos(al_nth(1, S1)),
        al_nth(3, S1),
        al_nth(2, S1),
        nil,
        0,
        0
    ),
    S2 = xa_air_m4b_stage1_user(Forms, "all", true, nil, true),
    R2 = xa_acr_audit_and_rewrite_mod(al_nth(4, S2), al_nth(2, S2), al_nth(6, S2), true),
    Cv2 = xa_acr_st_compile_and_verify(
        xa_air_mod_funcs(al_nth(0, R2)),
        xa_acr_st_add_acr_bclos(al_nth(1, S2)),
        al_nth(3, S2),
        al_nth(2, S2),
        true,
        0,
        0
    ),
    xa_acr_st_assert(((al_car(Cv1) > 0) andalso (al_car(Cv2) > 0)), (Label ++ " compiled 0 funcs")).

%% Source of `name`, a dense switch on code (keys 20..29, default arm dflt) that runs only when p0 equals k: the
%% backend then knows the value its saved temp is restored to before `jmp r11` and constant forwarding rewrites
%% that restore into `mov reg, imm`, or `xor reg, reg` for 0.
% local
xa_acr_st_jt_const_sw(Name, K, Dflt) ->
    [
        def,
        Name,
        [[p0, i64], [code, i64]],
        '->',
        str,
        [
            'if',
            ['fx=', p0, K],
            [
                'case',
                code,
                [20, "a"],
                [21, "b"],
                [22, "c"],
                [23, "d"],
                [24, "e"],
                [25, "f"],
                [26, "g"],
                [27, "h"],
                [28, "i"],
                [29, "j"],
                ['else', Dflt]
            ],
            [str, p0]
        ]
    ].

%% Constant-forwarded temp restores keep the dispatch: `mov reg, imm` and a self-zeroing xor32/xor64 verify, a
%% poll-free cycle through either stays caught through the exact table edges, and the same forms writing r11 and a
%% non-self xor32 fail closed. The switches whose restore the production peephole forwards from p0 = 999, 0, -42 and
%% 268435455 (the largest fixnum whose tagged value fits an i32), and with p0 absent from the arms, verify.
% local
% !caps: (!jit !io !try)
xa_acr_st_jt_const_restore_cases(Jm) ->
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jr_mov_imm", xa_acr_st_jr_ir([[4, 0, 42]]), Jm)),
        "a mov reg, imm temp restore dropped the jump-table dispatch"
    ),
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jr_xor32_self", xa_acr_st_jr_ir([[163, 0, 0]]), Jm)),
        "a self-zeroing xor32 temp restore dropped the jump-table dispatch"
    ),
    xa_acr_st_assert(
        al_car(xa_acr_verify_post_ra_cfg_opts("jr_xor64_self", xa_acr_st_jr_ir([[27, 0, 0]]), Jm)),
        "a self-zeroing xor64 temp restore dropped the jump-table dispatch"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_cycle_mov_imm",
        xa_acr_st_jr_cycle_ir([[4, 0, 42]]),
        Jm,
        "poll-free cycle"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_cycle_xor32",
        xa_acr_st_jr_cycle_ir([[163, 0, 0]]),
        Jm,
        "poll-free cycle"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_mov_imm_r11",
        xa_acr_st_jr_ir([[4, 11, 42]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_xor32_r11",
        xa_acr_st_jr_ir([[163, 11, 11]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_xor64_r11",
        xa_acr_st_jr_ir([[27, 11, 11]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_xor32_mix",
        xa_acr_st_jr_ir([[163, 0, 3]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_jt_pipeline(
        "constant-forwarded restore program",
        [
            xa_acr_st_jt_const_sw('jr-b2', 999, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-zero', 0, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-neg', -42, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-i32', 268435455, [cat, [str, p0], [str, code]]),
            xa_acr_st_jt_const_sw('jr-b2-min', 999, [str, code])
        ]
    ).

%% Complements xa-acr-st-jtbl-move-cases: a poll-free cycle through a target of a dispatch whose temp restore was
%% forwarded into a copy is still caught (its edges stay the exact table), any other instruction in the load-to-jump
%% window (an ALU op, a lea, a store, a call) drops the dispatch, constant-forwarded restores keep it
%% (xa-acr-st-jt-const-restore-cases), and the nested switches of cron err-text, whose restore slot forwarding
%% rewrites into a copy (as in protobuf dec-scalar and dwarf_line exec-ext), verify.
% local
% !caps: (!jit !io !try)
xa_acr_st_jt_restore_cases() ->
    Jm = xa_sb_put("xjtbl_jr", ["xjta_b_jr0", "xjta_b_jr1"], #{}),
    xa_acr_st_expect_cfg_msg("jr_cycle", xa_acr_st_jr_cycle_ir([[1, 0, 3]]), Jm, "poll-free cycle"),
    xa_acr_st_expect_cfg_msg(
        "jr_xor_mix",
        xa_acr_st_jr_ir([[27, 0, 3]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_lea",
        xa_acr_st_jr_ir([[14, 0, 3, 8]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_store",
        xa_acr_st_jr_ir([[3, 5, -16, 0]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_msg(
        "jr_call",
        xa_acr_st_jr_ir([[9, "rt_b_cons"]]),
        Jm,
        "unclaimed jump-table target"
    ),
    xa_acr_st_jt_const_restore_cases(Jm),
    xa_acr_st_jt_pipeline(
        "nested switch program",
        [
            [
                'def-',
                'nest-sw',
                [[code, i64]],
                '->',
                str,
                [
                    'case',
                    code,
                    [20, "unknown rule part"],
                    [21, "duplicate rule part"],
                    [22, "malformed rule part"],
                    [23, "unsupported rule part"],
                    [24, "FREQ is required"],
                    [25, "COUNT and UNTIL are mutually exclusive"],
                    [26, "BYDAY ordinals need FREQ=MONTHLY or YEARLY"],
                    [27, "BYMONTHDAY is not allowed with FREQ=WEEKLY"],
                    [28, "BYSETPOS needs another BYxxx part"],
                    [29, "BYDAY ordinal outside -5..5 for a monthly scope"],
                    [
                        'else',
                        [
                            cat,
                            "invalid value for ",
                            [
                                'case',
                                code,
                                [0, "FREQ"],
                                [1, "INTERVAL (1..10000)"],
                                [2, "COUNT (1..100000)"],
                                [3, "UNTIL (YYYYMMDDTHHMMSSZ)"],
                                [4, "WKST"],
                                [5, "BYMONTH"],
                                [6, "BYMONTHDAY"],
                                [7, "BYDAY"],
                                [8, "BYHOUR"],
                                [9, "BYMINUTE"],
                                [10, "BYSECOND"],
                                ['else', "BYSETPOS"]
                            ]
                        ]
                    ]
                ]
            ],
            [def, 'use-nest-sw', [c], ['nest-sw', c]]
        ]
    ).

%% Verify inline 2-instruction x86-64 preemption fast-path acceptance (GS + tc-r15) and fail-closed mutation rejection.
% local
% !caps: !try
xa_acr_st_inline_poll_cases() ->
    GsB = xa_acr_inline_dec_bytes_gs(),
    R15B = xa_acr_inline_dec_bytes_r15(),
    BadOffB = bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122888), bytes_byte(1)]),
    BadImmB = bytes_concat([bytes_u32(746801253), bytes_byte(37), bytes_u32(122880), bytes_byte(0)]),
    LoopSrc = [
        [0, "xfn_ip_ok"],
        [9, "rt_acr_poll"],
        [0, ".Lhdr"],
        [9, "rt_acr_poll"],
        [12, 7, 8],
        [10, 7, 0],
        [5, "ne", ".Lhdr"],
        [21]
    ],
    GsIr = xa_acr_inline_poll_x64(LoopSrc, "ip_ok", nil),
    R15Ir = xa_acr_inline_poll_x64(LoopSrc, "ip_ok_r15", true),
    GsV = xa_acr_verify_post_ra_cfg_norm("ip_ok", GsIr, nil, nil),
    R15V = xa_acr_verify_post_ra_cfg_norm("ip_ok_r15", R15Ir, nil, true),
    xa_acr_st_assert((al_car(GsV) =:= true), "valid GS inline poll loop rejected"),
    xa_acr_st_assert((al_car(R15V) =:= true), "valid tc-r15 inline poll loop rejected"),
    xa_acr_st_expect_cfg_err_mode("inline-r15-loop-in-gs-mode", "ip_r15_gs", R15Ir, nil),
    xa_acr_st_expect_cfg_err_mode("inline-gs-loop-in-r15-mode", "ip_gs_r15", GsIr, true),
    xa_acr_st_expect_cfg_err_mode(
        "inline-r15-tail-in-gs-mode",
        "ip_r15_t_gs",
        [
            [0, "xfn_ip_rg"],
            [48, R15B],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ],
        nil
    ),
    xa_acr_st_expect_cfg_err_mode(
        "inline-gs-tail-in-r15-mode",
        "ip_gs_t_r15",
        [
            [0, "xfn_ip_gr"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ],
        true
    ),
    xa_acr_st_expect_cfg_err(
        "inline-missing-dec",
        "ip_no_dec",
        [
            [0, "xfn_ip_nd"],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-off",
        "ip_bad_off",
        [
            [0, "xfn_ip_bo"],
            [48, BadOffB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-imm",
        "ip_bad_imm",
        [
            [0, "xfn_ip_bi"],
            [48, BadImmB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-cc",
        "ip_bad_cc",
        [
            [0, "xfn_ip_cc"],
            [48, GsB],
            [5, "l", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-callee",
        "ip_bad_callee",
        [
            [0, "xfn_ip_cal"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_self"],
            [7, ".Lacr_pr_0"]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-missing-resume-jmp",
        "ip_no_jmp",
        [
            [0, "xfn_ip_nj"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-wrong-resume-target",
        "ip_bad_res",
        [
            [0, "xfn_ip_br"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_other"],
            [0, ".Lacr_other"],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-dup-cold-lbl",
        "ip_dup_cold",
        [
            [0, "xfn_ip_dc"],
            [48, GsB],
            [5, "le", ".Lacr_p_0"],
            [0, ".Lacr_pr_0"],
            [7, "xfn_other"],
            [0, ".Lacr_p_0"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_0"],
            [0, ".Lacr_p_0"],
            [21]
        ]
    ),
    xa_acr_st_expect_cfg_err(
        "inline-loop-bad-cc",
        "ip_loop_cc",
        [
            [0, "xfn_ip_lc"],
            [9, "rt_acr_poll"],
            [0, ".Lhdr"],
            [48, GsB],
            [5, "l", ".Lacr_p_1"],
            [0, ".Lacr_pr_1"],
            [12, 7, 8],
            [5, "ne", ".Lhdr"],
            [21],
            [0, ".Lacr_p_1"],
            [9, "rt_acr_poll_slow"],
            [7, ".Lacr_pr_1"]
        ]
    ).

%% Run the prefixed x86-64 verifier on IR with jump-table map jm and unit prefix pfx, asserting an acr-cfg reject.
% local
% !caps: !try
xa_acr_st_expect_cfg_pfx_msg(Label, Ir, Jm, Pfx, Needle) ->
    R = al_try(fun() -> xa_acr_verify_post_ra_cfg_norm_pfx(Label, Ir, Jm, nil, Pfx) end),
    case ((al_at(R, 0) =:= err) andalso
        al_truthy(xa_acr_p_starts_with_p(al_at(R, 1), "acr-cfg:")) andalso
        (string_find(al_at(R, 1), Needle, 0) >= 0)) of
        true -> true;
        false -> error(("acr-pass-selftest FAILED (expected acr-cfg reject containing \"" ++ Needle ++ "\" for " ++ Label ++ "): " ++ format_sexp(R)))
    end.

%% Verify exact unit-prefix anchoring in xa-acr-extract-jtbls-pfx and xa-acr-verify-post-ra-cfg-norm-pfx: accept the
%% unit's own prefixed switch tables and reject unprefixed, foreign-unit, collision-prefix and unclaimed targets, and
%% treat whole-program-style unprefixed xjta_/xjtd_ labels inside an XAO unit as entry roots.
% local
% !caps: !try
xa_acr_st_jtbl_pfx_cases() ->
    Pfx = "o16070c67_",
    Data = [
        [47, "o16070c67_xjta_b_1"],
        [0, "o16070c67_xjtbl_1"],
        [47, "xjta_b_2"],
        [0, "xjtbl_2"],
        [47, "o99999999_xjta_b_3"],
        [0, "o99999999_xjtbl_3"],
        [47, "o16070c67_3_xjta_b_4"],
        [0, "o16070c67_3_xjtbl_4"]
    ],
    Ext = xa_acr_extract_jtbls_pfx(Data, nil, nil, #{}, (Pfx ++ "xjtbl_")),
    OkIr = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"],
        [0, "o16070c67_xjta_b_2"],
        [21]
    ],
    OkJm = xa_sb_put("o16070c67_xjtbl_7", ["o16070c67_xjta_b_1", "o16070c67_xjta_b_2"], #{}),
    T03Ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"]
    ],
    T03Jm = xa_sb_put("xjtbl_7", ["o16070c67_xjta_b_1"], #{}),
    T04Ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o99999999_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"]
    ],
    T04Jm = xa_sb_put("o99999999_xjtbl_7", ["o16070c67_xjta_b_1"], #{}),
    T06Ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "o16070c67_xjta_b_2"],
        [7, "o16070c67_xfn:m/b"]
    ],
    T06Jm = xa_sb_put("o16070c67_xjtbl_7", ["o16070c67_xjta_b_1"], #{}),
    T23Ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_3_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_3_xjta_b_1"],
        [7, "o16070c67_xfn:m/b"],
        [0, "o16070c67_3_xjta_b_2"],
        [21]
    ],
    T23Jm = xa_sb_put("o16070c67_3_xjtbl_7", ["o16070c67_3_xjta_b_1", "o16070c67_3_xjta_b_2"], #{}),
    T24Ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "o16070c67_xjtd_b_9"],
        [7, "o16070c67_xfn:m/b"]
    ],
    T31Ir = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "xjta_b_5"],
        [7, "o16070c67_xfn:m/b"]
    ],
    T31dIr = [
        [0, "xfn:m/sw"],
        [9, "rt_acr_poll"],
        [15, 11, "o16070c67_xjtbl_7"],
        [44, 11, 11, 0],
        [60, 11],
        [0, "o16070c67_xjta_b_1"],
        [21],
        [0, "xjtd_b_9"],
        [7, "o16070c67_xfn:m/b"]
    ],
    xa_acr_st_assert(
        (xa_sb_get_val("o16070c67_xjtbl_1", Ext) =:= ["o16070c67_xjta_b_1"]),
        "extract-jtbls-pfx dropped own prefixed table"
    ),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("xjtbl_2", Ext))),
        "extract-jtbls-pfx accepted unprefixed table"
    ),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("o99999999_xjtbl_3", Ext))),
        "extract-jtbls-pfx accepted foreign-unit table"
    ),
    xa_acr_st_assert(
        (not al_truthy(xa_sb_has_p("o16070c67_3_xjtbl_4", Ext))),
        "extract-jtbls-pfx accepted collision-prefix table"
    ),
    xa_acr_st_assert(
        (al_car(xa_acr_verify_post_ra_cfg_norm_pfx("pfx_ok", OkIr, OkJm, nil, Pfx)) =:= true),
        "prefixed jump-table verifier rejected valid XAO switch arm tail-call"
    ),
    xa_acr_st_expect_cfg_pfx_msg("pfx_wp_reject", OkIr, OkJm, "", "unpolled external tail-jump"),
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_tbl", T03Ir, T03Jm, Pfx, "unclaimed jump-table target"),
    xa_acr_st_expect_cfg_pfx_msg("pfx_foreign_tbl", T04Ir, T04Jm, Pfx, "unclaimed jump-table target"),
    xa_acr_st_expect_cfg_pfx_msg("pfx_orphan_arm", T06Ir, T06Jm, Pfx, "unclaimed jump-table target"),
    xa_acr_st_expect_cfg_pfx_msg("pfx_collide_unit", T23Ir, T23Jm, Pfx, "unpolled external tail-jump"),
    xa_acr_st_expect_cfg_pfx_msg(
        "pfx_unclaimed_default",
        T24Ir,
        T06Jm,
        Pfx,
        "unclaimed jump-table target"
    ),
    xa_acr_st_expect_cfg_pfx_msg("pfx_unprefixed_arm", T31Ir, T06Jm, Pfx, "unpolled external tail-jump"),
    xa_acr_st_expect_cfg_pfx_msg(
        "pfx_unprefixed_default",
        T31dIr,
        T06Jm,
        Pfx,
        "unpolled external tail-jump"
    ).

%% Check audit, actor rewrites, polls and post-RA CFG safety in pipeline order.
% !caps: (!jit !io !try)
xa_acr_selftest_pass() ->
    xa_acr_st_audit_cases(),
    R = xa_acr_st_rewrite_program(),
    Cv = al_car(R),
    Stats = al_cdr(R),
    xa_acr_st_cfg_cases(),
    xa_acr_st_jtbl_move_cases(),
    xa_acr_st_jt_restore_cases(),
    xa_acr_st_jtbl_pfx_cases(),
    xa_acr_st_inline_poll_cases(),
    xa_acr_st_front_fast_path(),
    ("acr-pass-selftest ok: funcs=" ++ al_str(al_car(Cv)) ++ " rewrites=" ++ al_str(al_nth(1, Stats)) ++ " polls=" ++ al_str(al_nth(2, Stats)) ++ " max_nonpoll=" ++ al_str(al_cdr(Cv))).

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_try(Thunk) ->
    try {al_vec, [ok, Thunk()]}
    catch _:Reason -> {al_vec, [err, Reason]}
    end.

al_pairp([_ | _]) -> true;
al_pairp(_) -> false.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

