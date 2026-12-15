% [Alien pure view (erlang) | 194 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([make_xa_cmod/27, xa_cmod_with_v/2, xa_cmod_xcmcode/1, xa_cmod_xcmcold/1, xa_cmod_xcmid/1, xa_cmod_xcmfuns/1, xa_cmod_xcmfunord/1, xa_cmod_xcmglobs/1, xa_cmod_xcmglobord/1, xa_cmod_xcmtops/1, xa_cmod_xcmlams/1, xa_cmod_xcmsyms/1, xa_cmod_xcmsymord/1, xa_cmod_xcmstrs/1, xa_cmod_xcmstrord/1, xa_cmod_xcmbigs/1, xa_cmod_xcmbigord/1, xa_cmod_xcmquos/1, xa_cmod_xcmdata/1, xa_cmod_xcminline/1, xa_cmod_xcmlocals/1, xa_cmod_xcmexports/1, xa_cmod_xcmfixparams/1, xa_cmod_xcmprof/1, xa_cmod_xcmobjpfx/1, xa_cmod_xcmpure/1, xa_cmod_xcmo2/1, xa_cmod_o2_p/1, xa_cmod_opt_size_p/1, xa_cmod_lintbl/1, xa_cmod_typtbl/1, xa_cmod_cflags/1, xa_cmod_contracts_p/1, xa_cmod_caps/1, xa_cmod_sandbox_p/1, xa_cmod_trace_fn/1, xa_trace_std_helper_p/1, xa_trace_matches_p/2, xa_nth_safe/2, xa_check_strict_notc_conflict/1, xa_cmod_retguard/1, xa_cmod_extra/1, xa_cmod_set_o2/2, xa_cmod_set_lintbl/2, xa_cmod_set_typtbl/2, xa_cmod_set_cflags/2, xa_cmod_set_extra/2, xa_cmod_utbl/1, xa_cmod_set_utbl/2, xa_cmod_fncaps/1, xa_cmod_set_fncaps/2, xa_cmod_ffi/1, xa_cmod_set_ffi/2, make_xa_fnctx/14, xa_fnctx_xfcfn/1, xa_fnctx_xfcbodylbl/1, xa_fnctx_xfcenv/1, xa_fnctx_xfcparlocs/1, xa_fnctx_xfcslot/1, xa_fnctx_xfcmaxslot/1, xa_fnctx_xfcboxed/1, xa_fnctx_xfccapt/1, xa_fnctx_xfcparams/1, xa_fnctx_xfcmut/1, xa_fnctx_xfcleaf/1, xa_fnctx_xfcfreeregs/1, xa_fnctx_xfcinlinedepth/1, xa_fnctx_xfcfix/1, xa_upd_assoc_get/2, xa_upd_parse_kvs/3, xa_upd_build_args/4, xa_cmod_fields_alist/0, xa_fnctx_fields_alist/0, xa_cmod_new/0, xa_cmod_next_id/1, xa_cmod_label/2, xa_cmod_emit/2, xa_cmod_emit_data/2, xa_cmod_intern_sym/2, xa_cmod_intern_str/2, xa_cmod_intern_big/2, xa_cmod_add_quote/2, xa_fixnum_fits/1, xa_kv_code/2, xa_builtin_info_a/1, xa_builtin_info_b/1, xa_builtin_info_c/1, xa_builtin_info_e/1, xa_builtin_info_fx/1, xa_builtin_info_f64/1, xa_builtin_info_f32/1, xa_builtin_info_ffi/1, xa_builtin_info_f/1, xa_builtin_info_fd/1, xa_builtin_info_m/1, xa_builtin_info_n/1, xa_builtin_info_p/1, xa_builtin_info_r/1, xa_builtin_info_st/1, xa_builtin_info_sy/1, xa_builtin_info_sl/1, xa_builtin_info_s/1, xa_builtin_info_v/1, xa_builtin_info_i32/1, xa_builtin_info_i/1, xa_builtin_info_u8/1, xa_builtin_info_u/1, xa_builtin_info_under/1, xa_builtin_info/1, xa_builtin_arity_range/2, xa_arity_error/3, xa_arity_check/3, xa_type_fbip_base_p/1, xa_type_is_unique_p/1, xa_type_unique_base/1, xa_builtin_type_ctor_p/1, xa_numeric_type_name_p/1, xa_builtin_type_name_p/1, xa_num_prim_name_p/1, xa_prim_type_name_p/1, xa_tdecl_any_p/2, xa_prim_type_name_in_p/3, xa_split_mod_prefix_loop/3, xa_split_mod_prefix/1, xa_str_list_to_avl/2, xa_parse_tparams_ord_loop/5, xa_hdr_effparams_only/2, xa_decl_name_bad_p/1, xa_parse_type_hdr/2, xa_tr_cnames_ok_p/1, xa_tr_hdr_param_sym/2, xa_hdr_kw_class/1, xa_parse_fn_tparams_loop/6, xa_parse_fn_hdr/2, xa_fn_eff_list_syntax_p/1, xa_eff_token_name/1, xa_fn_eff_syntax_p/1, xa_parse_fn_type_eff_list/6, xa_parse_fn_type_eff/3, xa_mac_assoc_arity/3, xa_lookup_tdecl_info/3, xa_or_nonnil_args/2, xa_or_nil_members_as_type/2, xa_all_tparams_has_p/3, xa_tparam_shadowed_p/3, xa_all_tparams_type_p/3, xa_ret_mentions_result_loop/1, xa_ret_mentions_result_p/1, xa_eff_list_targ_p/1, xa_is_type_expr_loop/6, xa_norm_type_validate_loop/5, xa_norm_type_validate_core/7, xa_norm_type_validate_app/9, xa_norm_type_validate_rec/9, xa_norm_type_val_in/5, xa_norm_opt_type_in/5, xa_norm_or_desc_p/1, xa_norm_or_trivial_p/1, xa_norm_or_add/2, xa_norm_or_add_list/2, xa_norm_or_fin/2, xa_norm_or_members/6, xa_norm_or_type_in/5, xa_norm_own_tparam_p/2, xa_norm_type_in/5, xa_norm_sym_type/1, xa_typ_name/1, xa_typ_desc_name/1, xa_typ_name_join/2, xa_typ_is_struct_p/1, xa_typ_is_opt_p/1, xa_typ_opt_inner/1, xa_typ_is_tup_p/1, xa_typ_num_widen_ok_p/2, xa_typ_compat_core_p/2, xa_typ_compat_p/2, xa_typ_struct_rec/2, xa_typ_data_rec/2, xa_typ_struct_nf/2, xa_typ_all_f64_fields_loop/2, xa_typ_all_f64_fields_p/1, xa_typ_stypes_generic_p/2, xa_typ_struct_generic_p/2, xa_typ_struct_all_f64_p/2, xa_typ_all_i64_fields_loop/2, xa_typ_all_i64_fields_p/1, xa_typ_struct_all_i64_p/2, xa_typ_builtin_ret_fix/2, xa_typ_builtin_ret_bool/2, xa_typ_builtin_ret_str/2, xa_typ_builtin_ret/2]).
-export_type([xa_comp_ana_str_list/0, xa_comp_ana_str_pair/0, xa_comp_ana_pair_list/2]).

%% List of strings used in compiler-analysis symbol and binding passes.
-type xa_comp_ana_str_list() :: list(string()).

%% Pair of strings used in compiler-analysis rename and alias maps.
-type xa_comp_ana_str_pair() :: {string(), string()}.

%% Generic list of `(a . b)` pairs for compiler-analysis association tables.
-type xa_comp_ana_pair_list(A, B) :: list({A, B}).

%% Constructs the 27-field compiler module state (hot/cold code streams, label counter, and 24-slot metadata vector).
make_xa_cmod(Xcmcode, Xcmcold, Xcmid, Xcmfuns, Xcmfunord, Xcmglobs, Xcmglobord, Xcmtops, Xcmlams, Xcmsyms, Xcmsymord, Xcmstrs, Xcmstrord, Xcmbigs, Xcmbigord, Xcmquos, Xcmdata, Xcminline, Xcmlocals, Xcmexports, Xcmfixparams, Xcmprof, Xcmobjpfx, Xcmpure, Xcmo2, Xcmqlbls, Xcmdbg) ->
    [Xcmcode | [Xcmcold | al_cons(Xcmid, al_vec([
    Xcmfuns,
    Xcmfunord,
    Xcmglobs,
    Xcmglobord,
    Xcmtops,
    Xcmlams,
    Xcmsyms,
    Xcmsymord,
    Xcmstrs,
    Xcmstrord,
    Xcmbigs,
    Xcmbigord,
    Xcmquos,
    Xcmdata,
    Xcminline,
    Xcmlocals,
    Xcmexports,
    Xcmfixparams,
    Xcmprof,
    Xcmobjpfx,
    Xcmpure,
    Xcmo2,
    Xcmqlbls,
    Xcmdbg
]))]].

%% Functionally replaces the 24-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter.
xa_cmod_with_v(Mod, Nv) ->
    R1 = al_cdr(Mod),
    R2 = al_cdr(R1),
    [al_car(Mod) | [al_car(R1) | al_cons(al_car(R2), Nv)]].

%% Returns the module's hot IR instruction stream (stored in reverse emission order).
xa_cmod_xcmcode(Item) ->
    al_car(Item).

%% Returns the module's cold IR instruction stream for slow paths and runtime error traps.
xa_cmod_xcmcold(Item) ->
    al_car(al_cdr(Item)).

%% Returns the module's next monotonic numeric id for labels, symbols, strings, and quoted data.
xa_cmod_xcmid(Item) ->
    al_car(al_cdr(al_cdr(Item))).

%% Returns the module's compiled function table mapping function names to metadata.
xa_cmod_xcmfuns(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 0).

%% Returns the deterministic emission order list of compiled functions in the module.
xa_cmod_xcmfunord(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 1).

%% Returns the module's global variable table.
xa_cmod_xcmglobs(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 2).

%% Returns the deterministic declaration order list of module globals.
xa_cmod_xcmglobord(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 3).

%% Returns the list of top-level initialization expressions to emit into the module entry point.
xa_cmod_xcmtops(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 4).

%% Returns the table of closure-lifted anonymous lambda definitions in the module.
xa_cmod_xcmlams(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 5).

%% Returns the interned symbol lookup map (lowercased name -> numeric symbol id).
xa_cmod_xcmsyms(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 6).

%% Returns the deterministic registration order of interned symbols for static data emission.
xa_cmod_xcmsymord(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 7).

%% Returns the interned string literal map (string -> numeric string id).
xa_cmod_xcmstrs(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 8).

%% Returns the deterministic registration order of interned string literals.
xa_cmod_xcmstrord(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 9).

%% Returns the interned bigint literal map (decimal string -> numeric bigint id).
xa_cmod_xcmbigs(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 10).

%% Returns the deterministic registration order of interned bigint literals.
xa_cmod_xcmbigord(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 11).

%% Returns the list of registered quoted-datum constants awaiting static/init construction.
xa_cmod_xcmquos(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 12).

%% Returns the module's static data segment entries.
xa_cmod_xcmdata(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 13).

%% Returns the inline-candidate table populated for direct function inlining.
xa_cmod_xcminline(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 14).

%% Returns the set of module-local (`defun-local`/`def-`) function names.
xa_cmod_xcmlocals(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 15).

%% Returns the module's explicit export list for cross-module visibility and tree shaking.
xa_cmod_xcmexports(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 16).

%% Returns the fixnum-parameter analysis table recording parameters proven to hold tagged fixnums.
xa_cmod_xcmfixparams(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 17).

%% Returns whether compiler profiling instrumentation is enabled for the module.
xa_cmod_xcmprof(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 18).

%% Returns the symbol/label prefix used when compiling separate `.xao` object files.
xa_cmod_xcmobjpfx(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 19).

%% Returns whether `--pure` immutability semantics are enforced on the module.
xa_cmod_xcmpure(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 20).

%% Returns the `-O2` flag or extended analysis tuple `(o2-p lintbl typtbl cflags retguard extra)`.
xa_cmod_xcmo2(Item) ->
    al_at(al_cdr(al_cdr(al_cdr(Item))), 21).

%% Reports whether `-O2` optimization mode is enabled, handling both bare boolean, `'size` (`-Os`), and tuple `xcmo2` forms.
xa_cmod_o2_p(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    case (is_list(O2) andalso O2 =/= []) of
        true -> al_car(O2);
        false -> (not (O2 =:= nil orelse O2 =:= []))
    end.

%% Reports whether `-Os` size-aware optimization mode (`'size`) is enabled on `mod`.
xa_cmod_opt_size_p(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    (case (is_list(O2) andalso O2 =/= []) of
    true -> al_car(O2);
    false -> O2
end =:= size).

%% Extracts the FBIP linear-ownership table from slot 1 of the module's `xcmo2` tuple.
xa_cmod_lintbl(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    case (is_list(O2) andalso O2 =/= []) of
        true ->
            R1 = al_cdr(O2),
            case (is_list(R1) andalso R1 =/= []) of
                true -> al_car(R1);
                false -> R1
            end;
        false -> nil
    end.

%% Extracts the gradual type-checker table `(fntypes . stypes)` from slot 2 of `xcmo2`.
xa_cmod_typtbl(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    case ((is_list(O2) andalso O2 =/= []) andalso
        al_pairp(al_cdr(O2)) andalso
        al_pairp(al_cdr(al_cdr(O2)))) of
        true -> al_nth(2, O2);
        false -> nil
    end.

%% Extracts the compiler-flags tuple `(contracts caps sandbox trace-fn)` from slot 3 of `xcmo2`.
xa_cmod_cflags(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    case ((is_list(O2) andalso O2 =/= []) andalso
        al_pairp(al_cdr(O2)) andalso
        al_pairp(al_cdr(al_cdr(O2))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(O2))))) of
        true -> al_nth(3, O2);
        false -> nil
    end.

%% Reports whether runtime `requires`/`ensures`/`decreases` contract checking is active.
xa_cmod_contracts_p(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    case (is_list(Cf) andalso Cf =/= []) of
        true -> (not al_null(al_car(Cf)));
        false -> nil
    end.

%% Extracts the static `--caps` capability allowlist from the module's compiler flags.
xa_cmod_caps(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    case ((is_list(Cf) andalso Cf =/= []) andalso al_pairp(al_cdr(Cf))) of
        true -> al_nth(1, Cf);
        false -> nil
    end.

%% Reports whether sandbox compilation mode is enabled (disallowing JIT and capability escapes).
xa_cmod_sandbox_p(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    case ((is_list(Cf) andalso Cf =/= []) andalso
        al_pairp(al_cdr(Cf)) andalso
        al_pairp(al_cdr(al_cdr(Cf)))) of
        true -> (not al_null(al_nth(2, Cf)));
        false -> nil
    end.

%% Extracts the optional `--trace` target function pattern from the module's compiler flags.
xa_cmod_trace_fn(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    case ((is_list(Cf) andalso Cf =/= []) andalso
        al_pairp(al_cdr(Cf)) andalso
        al_pairp(al_cdr(al_cdr(Cf))) andalso
        al_pairp(al_cdr(al_cdr(al_cdr(Cf))))) of
        true -> al_nth(3, Cf);
        false -> nil
    end.

%% Returns t when `fname` is an internal embedded stdlib helper excluded from `--trace "*"` (preventing recursive
%% tracing when the tracer calls `xa-std-json-str` -> `xa-json-*` escapers, or traced key sorts reach `xa-u32-cmp`).
% -spec xa_trace_std_helper_p(string()) -> boolean().
xa_trace_std_helper_p(Fname) ->
    N = al_len(Fname),
    (((N >= 7) andalso (al_sub(Fname, 0, 7) =:= "xa-std-")) orelse
        ((N >= 8) andalso (al_sub(Fname, 0, 8) =:= "xa-json-")) orelse
        ((N >= 7) andalso (al_sub(Fname, 0, 7) =:= "xa-u32-")) orelse
        ((N >= 8) andalso (al_sub(Fname, 0, 8) =:= "xa-kcmp-")) orelse
        ((N >= 8) andalso (al_sub(Fname, 0, 8) =:= "xa-pvec-"))).

%% Tests whether a function name matches the `--trace` filter; wildcard `*` excludes internal stdlib helpers.
% -spec xa_trace_matches_p(any(), string()) -> boolean().
xa_trace_matches_p(Tfn, Fname) ->
    case ((Tfn =:= nil orelse Tfn =:= []) orelse (al_len(Tfn) =:= 0) orelse (al_len(Fname) =:= 0)) of
        true -> nil;
        false -> case (Tfn =:= "*") of
            true -> (not al_truthy(xa_trace_std_helper_p(Fname)));
            false -> (Tfn =:= Fname)
        end
    end.

%% Bounds-safe list indexing helper for reading optional trailing slots of versioned metadata tuples.
% -spec xa_nth_safe(integer(), any()) -> any().
xa_nth_safe(N, Xs) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> nil;
        false -> case (N =:= 0) of
            true -> al_car(Xs);
            false -> case (not al_pairp(al_cdr(Xs))) of
                true -> nil;
                false -> case (N =:= 1) of
                    true -> al_car(al_cdr(Xs));
                    false -> xa_nth_safe(al_wrap((N - 2)), al_cdr(al_cdr(Xs)))
                end
            end
        end
    end.

%% Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set.
xa_check_strict_notc_conflict(Mod) ->
    Cf = xa_cmod_cflags(Mod),
    case ((not al_null(xa_nth_safe(6, Cf))) andalso (not al_null(xa_nth_safe(8, Cf)))) of
        true -> error("CLI error: --strict-types cannot be combined with --no-typecheck");
        false -> true
    end.

%% Extracts the return-guard analysis table from slot 4 of the module's `xcmo2` tuple.
xa_cmod_retguard(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    case (is_list(O2) andalso O2 =/= []) of
        true -> xa_nth_safe(4, O2);
        false -> nil
    end.

%% Extracts the extended analysis pair `(utbl fncaps)` from slot 5 of `xcmo2`.
xa_cmod_extra(Mod) ->
    O2 = xa_cmod_xcmo2(Mod),
    case (is_list(O2) andalso O2 =/= []) of
        true -> xa_nth_safe(5, O2);
        false -> nil
    end.

%% Functionally replaces slot 21 (`xcmo2`) inside the module's metadata vector.
xa_cmod_set_o2(Mod, O2val) ->
    xa_cmod_with_v(Mod, al_put(al_cdr(al_cdr(al_cdr(Mod))), 21, O2val)).

%% Updates the FBIP linear-ownership table inside `xcmo2` while preserving all sibling slots.
xa_cmod_set_lintbl(Mod, Lintbl) ->
    xa_cmod_set_o2(
        Mod,
        [
            xa_cmod_o2_p(Mod),
            Lintbl,
            xa_cmod_typtbl(Mod),
            xa_cmod_cflags(Mod),
            xa_cmod_retguard(Mod),
            xa_cmod_extra(Mod)
        ]
    ).

%% Updates the gradual type table inside `xcmo2` while preserving all sibling slots.
xa_cmod_set_typtbl(Mod, Typtbl) ->
    xa_cmod_set_o2(
        Mod,
        [
            xa_cmod_o2_p(Mod),
            xa_cmod_lintbl(Mod),
            Typtbl,
            xa_cmod_cflags(Mod),
            xa_cmod_retguard(Mod),
            xa_cmod_extra(Mod)
        ]
    ).

%% Updates the compiler-flags tuple inside `xcmo2` while preserving all sibling slots.
xa_cmod_set_cflags(Mod, Cflags) ->
    xa_cmod_set_o2(
        Mod,
        [
            xa_cmod_o2_p(Mod),
            xa_cmod_lintbl(Mod),
            xa_cmod_typtbl(Mod),
            Cflags,
            xa_cmod_retguard(Mod),
            xa_cmod_extra(Mod)
        ]
    ).

%% Updates the extended analysis tuple `(utbl fncaps)` in slot 5 of `xcmo2`.
xa_cmod_set_extra(Mod, Extra) ->
    xa_cmod_set_o2(
        Mod,
        [
            xa_cmod_o2_p(Mod),
            xa_cmod_lintbl(Mod),
            xa_cmod_typtbl(Mod),
            xa_cmod_cflags(Mod),
            xa_cmod_retguard(Mod),
            Extra
        ]
    ).

%% Extracts the affine/linear uniqueness (`!T`) ownership table from the module's extra payload.
xa_cmod_utbl(Mod) ->
    Ex = xa_cmod_extra(Mod),
    case (is_list(Ex) andalso Ex =/= []) of
        true -> al_car(Ex);
        false -> nil
    end.

%% Updates the uniqueness-ownership table in the module's extra payload while keeping `fncaps` and `ffi`.
xa_cmod_set_utbl(Mod, Utbl) ->
    xa_cmod_set_extra(Mod, [Utbl, xa_cmod_fncaps(Mod), xa_cmod_ffi(Mod)]).

%% Extracts the per-function capability table from slot 1 of the module's extra payload.
xa_cmod_fncaps(Mod) ->
    Ex = xa_cmod_extra(Mod),
    case ((is_list(Ex) andalso Ex =/= []) andalso al_pairp(al_cdr(Ex))) of
        true -> al_car(al_cdr(Ex));
        false -> nil
    end.

%% Updates the per-function capability table in the module's extra payload while keeping `utbl` and `ffi`.
xa_cmod_set_fncaps(Mod, Fncaps) ->
    xa_cmod_set_extra(Mod, [xa_cmod_utbl(Mod), Fncaps, xa_cmod_ffi(Mod)]).

%% Extracts the FFI declarations pair `(externs . exports)` from slot 2 of the module's extra payload.
xa_cmod_ffi(Mod) ->
    Ex = xa_cmod_extra(Mod),
    case ((is_list(Ex) andalso Ex =/= []) andalso
        al_pairp(al_cdr(Ex)) andalso
        al_pairp(al_cdr(al_cdr(Ex)))) of
        true -> al_car(al_cdr(al_cdr(Ex)));
        false -> nil
    end.

%% Updates the FFI declarations pair `(externs . exports)` in the module's extra payload while keeping `utbl` and `fncaps`.
xa_cmod_set_ffi(Mod, Ffi) ->
    xa_cmod_set_extra(Mod, [xa_cmod_utbl(Mod), xa_cmod_fncaps(Mod), Ffi]).

%% Constructs the 14-slot per-function codegen context tracking stack layout, lexical env, TCO/leaf state, and regs.
make_xa_fnctx(Xfcfn, Xfcbodylbl, Xfcenv, Xfcparlocs, Xfcslot, Xfcmaxslot, Xfcboxed, Xfccapt, Xfcparams, Xfcmut, Xfcleaf, Xfcfreeregs, Xfcinlinedepth, Xfcfix) ->
    al_vec([
        Xfcfn,
        Xfcbodylbl,
        Xfcenv,
        Xfcparlocs,
        Xfcslot,
        Xfcmaxslot,
        Xfcboxed,
        Xfccapt,
        Xfcparams,
        Xfcmut,
        Xfcleaf,
        Xfcfreeregs,
        Xfcinlinedepth,
        Xfcfix
    ]).

%% Returns the name of the function currently being compiled.
xa_fnctx_xfcfn(Item) ->
    al_at(Item, 0).

%% Returns the loop-entry label used by self-tail-call optimization (self-TCO).
xa_fnctx_xfcbodylbl(Item) ->
    al_at(Item, 1).

%% Returns the lexical variable-to-location environment for the current function.
xa_fnctx_xfcenv(Item) ->
    al_at(Item, 2).

%% Returns the ordered parameter storage locations used to reload arguments on self-TCO jumps.
xa_fnctx_xfcparlocs(Item) ->
    al_at(Item, 3).

%% Returns the next available stack-frame spill slot index.
xa_fnctx_xfcslot(Item) ->
    al_at(Item, 4).

%% Returns the high-water mark of stack slots allocated in the current function frame.
xa_fnctx_xfcmaxslot(Item) ->
    al_at(Item, 5).

%% Returns the set of mutable captured variables allocated in heap boxes.
xa_fnctx_xfcboxed(Item) ->
    al_at(Item, 6).

%% Returns the closure capture list for the current lambda or function.
xa_fnctx_xfccapt(Item) ->
    al_at(Item, 7).

%% Returns the current function's formal parameter list.
xa_fnctx_xfcparams(Item) ->
    al_at(Item, 8).

%% Returns the set of variables mutated via assignment inside the current function.
xa_fnctx_xfcmut(Item) ->
    al_at(Item, 9).

%% Returns whether the current function is a zero-call leaf eligible for frameless/fast codegen.
xa_fnctx_xfcleaf(Item) ->
    al_at(Item, 10).

%% Returns the list of currently unallocated callee-saved registers available for local bindings.
xa_fnctx_xfcfreeregs(Item) ->
    al_at(Item, 11).

%% Returns the current direct-inlining recursion depth to bound code growth.
xa_fnctx_xfcinlinedepth(Item) ->
    al_at(Item, 12).

%% Returns the set of variables statically known to hold tagged fixnums in the current function.
xa_fnctx_xfcfix(Item) ->
    al_at(Item, 13).

%% Linear string-key alist lookup used by the `xa-cmod-upd` and `xa-fnctx-upd` record-update macros.
xa_upd_assoc_get(K, Al) ->
    case (Al =:= nil orelse Al =:= []) of
        true -> nil;
        false -> case (K =:= al_car(al_car(Al))) of
            true -> al_car(Al);
            false -> xa_upd_assoc_get(K, al_cdr(Al))
        end
    end.

%% Validates keyword/value pairs for record-update macros, rejecting odd counts, unknown fields, and duplicates.
xa_upd_parse_kvs(Kvs, Fields, Seen) ->
    case (Kvs =:= nil orelse Kvs =:= []) of
        true -> Seen;
        false -> case al_null(al_pairp(al_cdr(Kvs))) of
            true -> error("xa-upd: odd number of keyword/value arguments");
            false -> case al_null(is_atom(al_car(Kvs))) of
                true -> error("xa-upd: expected keyword symbol");
                false -> Kn = string:lowercase(al_str(al_car(Kvs))),
                case al_null(xa_upd_assoc_get(Kn, Fields)) of
                    true -> error(("xa-upd: unknown field " ++ Kn));
                    false -> case (not al_null(xa_upd_assoc_get(Kn, Seen))) of
                        true -> error(("xa-upd: duplicate field " ++ Kn));
                        false -> xa_upd_parse_kvs(al_cdr(al_cdr(Kvs)), Fields, al_cons(al_cons(Kn, al_car(al_cdr(Kvs))), Seen))
                    end
                end
            end
        end
    end.

%% Builds the positional constructor argument list for a record-update macro, keeping unchanged fields via getters.
xa_upd_build_args(Fields, Mvar, Kvmap, Acc) ->
    case (Fields =:= nil orelse Fields =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fields),
            Hit = xa_upd_assoc_get(al_car(F), Kvmap),
            Expr = case (Hit =:= nil orelse Hit =:= []) of
                true -> [al_cdr(F), Mvar];
                false -> al_cdr(Hit)
            end,
            xa_upd_build_args(al_cdr(Fields), Mvar, Kvmap, al_cons(Expr, Acc))
    end.

%% Canonical ordered keyword-to-accessor table for all 27 `xa-cmod` fields, driving `xa-cmod-upd`.
xa_cmod_fields_alist() ->
    [
        al_cons(":code", 'xa-cmod-xcmcode'),
        al_cons(":cold", 'xa-cmod-xcmcold'),
        al_cons(":id", 'xa-cmod-xcmid'),
        al_cons(":funs", 'xa-cmod-xcmfuns'),
        al_cons(":funord", 'xa-cmod-xcmfunord'),
        al_cons(":globs", 'xa-cmod-xcmglobs'),
        al_cons(":globord", 'xa-cmod-xcmglobord'),
        al_cons(":tops", 'xa-cmod-xcmtops'),
        al_cons(":lams", 'xa-cmod-xcmlams'),
        al_cons(":syms", 'xa-cmod-xcmsyms'),
        al_cons(":symord", 'xa-cmod-xcmsymord'),
        al_cons(":strs", 'xa-cmod-xcmstrs'),
        al_cons(":strord", 'xa-cmod-xcmstrord'),
        al_cons(":bigs", 'xa-cmod-xcmbigs'),
        al_cons(":bigord", 'xa-cmod-xcmbigord'),
        al_cons(":quos", 'xa-cmod-xcmquos'),
        al_cons(":data", 'xa-cmod-xcmdata'),
        al_cons(":inline", 'xa-cmod-xcminline'),
        al_cons(":locals", 'xa-cmod-xcmlocals'),
        al_cons(":exports", 'xa-cmod-xcmexports'),
        al_cons(":fixparams", 'xa-cmod-xcmfixparams'),
        al_cons(":prof", 'xa-cmod-xcmprof'),
        al_cons(":objpfx", 'xa-cmod-xcmobjpfx'),
        al_cons(":pure", 'xa-cmod-xcmpure'),
        al_cons(":o2", 'xa-cmod-xcmo2'),
        al_cons(":qlbls", 'xa-cmod-xcmqlbls'),
        al_cons(":dbg", 'xa-cmod-xcmdbg')
    ].

%% Canonical ordered keyword-to-accessor table for all 14 `xa-fnctx` fields, driving `xa-fnctx-upd`.
xa_fnctx_fields_alist() ->
    [
        al_cons(":fn", 'xa-fnctx-xfcfn'),
        al_cons(":bodylbl", 'xa-fnctx-xfcbodylbl'),
        al_cons(":env", 'xa-fnctx-xfcenv'),
        al_cons(":parlocs", 'xa-fnctx-xfcparlocs'),
        al_cons(":slot", 'xa-fnctx-xfcslot'),
        al_cons(":maxslot", 'xa-fnctx-xfcmaxslot'),
        al_cons(":boxed", 'xa-fnctx-xfcboxed'),
        al_cons(":capt", 'xa-fnctx-xfccapt'),
        al_cons(":params", 'xa-fnctx-xfcparams'),
        al_cons(":mut", 'xa-fnctx-xfcmut'),
        al_cons(":leaf", 'xa-fnctx-xfcleaf'),
        al_cons(":freeregs", 'xa-fnctx-xfcfreeregs'),
        al_cons(":inlinedepth", 'xa-fnctx-xfcinlinedepth'),
        al_cons(":fix", 'xa-fnctx-xfcfix')
    ].

%% Functional record-update macro for `xa-cmod`; binds non-symbol targets once to avoid duplicate evaluation.
% @macro
xa_cmod_upd(Mod, Kvs) ->
    Fields = xa_cmod_fields_alist(),
    Kvmap = xa_upd_parse_kvs(Kvs, Fields, nil),
    case is_atom(Mod) of
        true -> al_cons('make-xa-cmod', xa_upd_build_args(Fields, Mod, Kvmap, nil));
        false ->
            Mv = 'm#',
            ['let', [[Mv, Mod]], al_cons('make-xa-cmod', xa_upd_build_args(Fields, Mv, Kvmap, nil))]
    end.

%% Functional record-update macro for `xa-fnctx`; binds non-symbol targets once to avoid duplicate evaluation.
% @macro
xa_fnctx_upd(Ctx, Kvs) ->
    Fields = xa_fnctx_fields_alist(),
    Kvmap = xa_upd_parse_kvs(Kvs, Fields, nil),
    case is_atom(Ctx) of
        true -> al_cons('make-xa-fnctx', xa_upd_build_args(Fields, Ctx, Kvmap, nil));
        false ->
            Cv = 'c#',
            ['let', [[Cv, Ctx]], al_cons('make-xa-fnctx', xa_upd_build_args(Fields, Cv, Kvmap, nil))]
    end.

%% Expands a list of string keys into `(equal v ...)` test forms for `xa-str-in` and `xa-str-case`.
% local
xa_str_eq_list(V, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false -> case ((is_list(Ks) andalso Ks =/= []) andalso is_list(al_car(Ks))) of
            true -> xa_str_eq_list(V, al_cdr(Ks), al_cons([equal, V, al_car(Ks)], Acc));
            false -> error("xa-str-case: invalid key pattern")
        end
    end.

%% Lowers `xa-str-case` branches into `cond` clauses, validating string/list keys and requiring `else`/`t` last.
% local
xa_str_case_clauses(V, Cls, Acc) ->
    case (Cls =:= nil orelse Cls =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Cl = al_car(Cls),
            case (al_null((is_list(Cl) andalso Cl =/= [])) orelse al_null(al_cdr(Cl))) of
                true -> error("xa-str-case: malformed clause");
                false ->
                    Pat = al_car(Cl),
                    Body = al_cdr(Cl),
                    case (is_atom(Pat) andalso ((Pat =:= true) orelse (string:lowercase(al_str(Pat)) =:= "else"))) of
                        true -> case (not al_null(al_cdr(Cls))) of
                            true -> error("xa-str-case: else/t clause must be last");
                            false -> xa_str_case_clauses(V, al_cdr(Cls), al_cons(al_cons(true, Body), Acc))
                        end;
                        false -> case is_list(Pat) of
                            true -> xa_str_case_clauses(V, al_cdr(Cls), al_cons(al_cons([equal, V, Pat], Body), Acc));
                            false -> case ((is_list(Pat) andalso Pat =/= []) andalso al_null(al_cdr(Pat)) andalso is_list(al_car(Pat))) of
                                true -> xa_str_case_clauses(V, al_cdr(Cls), al_cons(al_cons([equal, V, al_car(Pat)], Body), Acc));
                                false -> case (is_list(Pat) andalso Pat =/= []) of
                                    true -> xa_str_case_clauses(
                                        V,
                                        al_cdr(Cls),
                                        al_cons(al_cons(al_cons('or', xa_str_eq_list(V, Pat, nil)), Body), Acc)
                                    );
                                    false -> error("xa-str-case: invalid key pattern")
                                end
                            end
                        end
                    end
            end
    end.

%% Stage-0 string membership macro expanding to `equal` tests while evaluating non-atomic scrutinees once.
% @macro
xa_str_in(V, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> case (is_atom(V) orelse is_list(V) orelse is_number(V)) of
            true -> nil;
            false -> [progn, V, nil]
        end;
        false -> case al_null(al_cdr(Ks)) of
            true -> [equal, V, al_car(Ks)];
            false -> case (is_atom(V) andalso (not (V =:= nil orelse V =:= [])) andalso (not (V =:= true))) of
                true -> al_cons('or', xa_str_eq_list(V, Ks, nil));
                false -> Sv = 'v#',
                ['let', [[Sv, V]], al_cons('or', xa_str_eq_list(Sv, Ks, nil))]
            end
        end
    end.

%% Stage-0 string dispatch macro expanding to `cond` over `equal` tests with single scrutinee evaluation.
% @macro
xa_str_case(V, Clauses) ->
    case (Clauses =:= nil orelse Clauses =:= []) of
        true ->
            case (is_atom(V) orelse is_list(V) orelse is_number(V)) of
                true -> nil;
                false -> [progn, V, nil]
            end;
        false ->
            case (is_atom(V) andalso (not (V =:= nil orelse V =:= [])) andalso (not (V =:= true))) of
                true -> al_cons('cond', xa_str_case_clauses(V, Clauses, nil));
                false ->
                    Sv = 'v#',
                    ['let', [[Sv, V]], al_cons('cond', xa_str_case_clauses(Sv, Clauses, nil))]
            end
    end.

%% Initializes a fresh empty `xa-cmod` with label counter 1, `--pure` enabled by default, and empty tables.
xa_cmod_new() ->
    make_xa_cmod(
        nil,
        nil,
        1,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        "",
        true,
        nil,
        nil,
        nil
    ).

%% Allocates the next monotonic integer id from `xa-cmod` in O(1) without copying the 23-slot metadata vector.
xa_cmod_next_id(Mod) ->
    R1 = al_cdr(Mod),
    R2 = al_cdr(R1),
    Nid = al_car(R2),
    _Th1 = al_cons(al_wrap((Nid + 1)), al_cdr(R2)),
    _Th2 = al_cons(al_car(R1), _Th1),
    _Th3 = al_cons(al_car(Mod), _Th2),
    al_cons(Nid, _Th3).

%% Allocates a fresh numeric code label id on the module.
xa_cmod_label(Pfx, Mod) ->
    xa_cmod_next_id(Mod).

%% Prepends one IR instruction to the module's hot code stream in O(1).
xa_cmod_emit(Ins, Mod) ->
    al_cons(al_cons(Ins, al_car(Mod)), al_cdr(Mod)).

%% Prepends one static data item to the module's data segment (metadata slot 13).
xa_cmod_emit_data(Ins, Mod) ->
    V = al_cdr(al_cdr(al_cdr(Mod))),
    xa_cmod_with_v(Mod, al_put(V, 13, al_cons(Ins, al_at(V, 13)))).

%% Case-insensitively interns a symbol in the module table, assigning a deterministic id and recording emission order.
xa_cmod_intern_sym(Sname, Mod) ->
    Low = string:lowercase(Sname),
    Hit = xa_sb_get_val(Low, xa_cmod_xcmsyms(Mod)),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, Mod);
        false ->
            Pair = xa_cmod_next_id(Mod),
            Sid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            V = al_cdr(al_cdr(al_cdr(Mod2))),
            Ntbl = xa_sb_put(Low, Sid, al_at(V, 6)),
            _Th1 = al_cons(al_cons(Sid, Low), al_at(V, 7)),
            _Th2 = al_put(al_put(V, 6, Ntbl), 7, _Th1),
            _Th3 = xa_cmod_with_v(Mod2, _Th2),
            al_cons(Sid, _Th3)
    end.

%% Interns a string literal in the module pool, deduplicating static data while preserving emission order.
xa_cmod_intern_str(Sval, Mod) ->
    Hit = xa_sb_get_val(Sval, xa_cmod_xcmstrs(Mod)),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, Mod);
        false ->
            Pair = xa_cmod_next_id(Mod),
            Sid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            V = al_cdr(al_cdr(al_cdr(Mod2))),
            Ntbl = xa_sb_put(Sval, Sid, al_at(V, 8)),
            _Th1 = al_cons(al_cons(Sid, Sval), al_at(V, 9)),
            _Th2 = al_put(al_put(V, 8, Ntbl), 9, _Th1),
            _Th3 = xa_cmod_with_v(Mod2, _Th2),
            al_cons(Sid, _Th3)
    end.

%% Interns a decimal bigint literal string in the module pool for static initialization.
xa_cmod_intern_big(Decstr, Mod) ->
    Hit = xa_sb_get_val(Decstr, xa_cmod_xcmbigs(Mod)),
    case (not (Hit =:= nil orelse Hit =:= [])) of
        true -> al_cons(Hit, Mod);
        false ->
            Pair = xa_cmod_next_id(Mod),
            Bid = al_car(Pair),
            Mod2 = al_cdr(Pair),
            V = al_cdr(al_cdr(al_cdr(Mod2))),
            Ntbl = xa_sb_put(Decstr, Bid, al_at(V, 10)),
            _Th1 = al_cons(al_cons(Bid, Decstr), al_at(V, 11)),
            _Th2 = al_put(al_put(V, 10, Ntbl), 11, _Th1),
            _Th3 = xa_cmod_with_v(Mod2, _Th2),
            al_cons(Bid, _Th3)
    end.

%% Registers a quoted datum in the module's quote table under a fresh id.
xa_cmod_add_quote(Qval, Mod) ->
    Pair = xa_cmod_next_id(Mod),
    Qid = al_car(Pair),
    Mod2 = al_cdr(Pair),
    V = al_cdr(al_cdr(al_cdr(Mod2))),
    Nq = al_cons(al_cons(Qid, Qval), al_at(V, 12)),
    al_cons(Qid, xa_cmod_with_v(Mod2, al_put(V, 12, Nq))).

%% Checks whether a non-f64 integer fits in Alien's 61-bit signed tagged fixnum range `[-2^60, 2^60 - 1]`.
xa_fixnum_fits(N) ->
    ((not is_float(N)) andalso (N >= -1152921504606846976) andalso (N =< 1152921504606846975)).

%% Builtin table partition (`a*`): maps name to `(arity direct-rt-label closure-rt-label)`.
%% Zero-allocation flat-table 1-byte value-code lookup returning the ASCII code right after ` k:`, or 0 if absent.
% -spec xa_kv_code(any(), any()) -> integer().
xa_kv_code(K, Tbl) ->
    case ((not is_list(K)) orelse
        (al_len(K) =:= 0) orelse
        (string_find(K, " ", 0) >= 0) orelse
        (string_find(K, ":", 0) >= 0)) of
        true -> 0;
        false ->
            P0 = xa_tbl_find(Tbl, K, al_len(K), 1),
            case (P0 < 0) of
                true -> 0;
                false -> al_at(Tbl, P0)
            end
    end.

%% Shared flat-table lookup for `xa-builtin-info-*`: entries are `name:arity`, `name:arity:stem`, or `name:arity:rt:clo`.
% local
xa_bi_tbl(Name, Tbl) ->
    case ((not is_list(Name)) orelse
        (al_len(Name) =:= 0) orelse
        (string_find(Name, " ", 0) >= 0) orelse
        (string_find(Name, ":", 0) >= 0)) of
        true -> nil;
        false ->
            P0 = xa_tbl_find(Tbl, Name, al_len(Name), 1),
            case (P0 < 0) of
                true -> nil;
                false ->
                    Sp = string_find(Tbl, " ", P0),
                    C1 = string_find(Tbl, ":", P0),
                    case ((C1 < 0) orelse (C1 > Sp)) of
                        true ->
                            Ar = xa_bi_parse_int(Tbl, P0, Sp, 0, 0),
                            St = xa_bi_stem_u(Name, 0, al_len(Name), nil),
                            [Ar, ("rt_b_" ++ St), ("rt_clo_" ++ St)];
                        false ->
                            Ar_1 = xa_bi_parse_int(Tbl, P0, C1, 0, 0),
                            P1 = al_wrap((C1 + 1)),
                            C2 = string_find(Tbl, ":", P1),
                            case ((C2 < 0) orelse (C2 > Sp)) of
                                true ->
                                    St_1 = al_sub(Tbl, P1, Sp),
                                    [Ar_1, ("rt_b_" ++ St_1), ("rt_clo_" ++ St_1)];
                                false -> [Ar_1, al_sub(Tbl, P1, C2), al_sub(Tbl, al_wrap((C2 + 1)), Sp)]
                            end
                    end
            end
    end.

xa_builtin_info_a(Name) ->
    case xa_bi_tbl(
        Name,
        " at:2 append:-1 append-file:2 assoc:2 apply:-1 adler32-update:4 adler32-combine:3 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`.
xa_builtin_info_b(Name) ->
    case xa_bi_tbl(
        Name,
        " byte:2:char_code_at bytes-byte:1 bytes-u32:1 bytes-u64:1 bytes-concat:1 bytes-patch-u32:3 bytes-write-file:3 bytes-u32-at:2 bytes-u64-at:2 bytes-skip-ws:2 bytes-scan-atom:2 bytes-find-byte:3 bytes-find-non-ascii:2 bytes-find-html-special:2 bytes-find-byte-in:4 bytes-find-json-special:3 bytes-skip-json-ws:3 bytes-span-eq:3:string_eq_at bytes-crc32c:3 bytes-to-i64-vec:3 bytes-to-f64-vec:3 bytes-to-i32-vec:3 bytes-to-f32-vec:3 bytes-from-tvec:3 bytes-i64-at:2 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`.
xa_builtin_info_c(Name) ->
    case xa_bi_tbl(
        Name,
        " cat:-1:string_append cons:2 car:1 cdr:1 cadr:1 cddr:1 caar:1 cdar:1 char-code:1 char-code-at:2 cli-args:0 crc32c-u8-vec:4 crc32c-str:4 crc32-ieee-u8-vec:4 crc32-ieee-str:4 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels.
xa_builtin_info_e(Name) ->
    xa_bi_tbl(
        Name,
        " eq:2 equal:2 elt:2 error:-1 ext-bytes-p:1:rt_ext_bytes_p:rt_clo_ext_bytes_p ext-bytes-from-str:1:rt_ext_bytes_from_str:rt_clo_ext_bytes_from_str ext-bytes-len:1:rt_ext_bytes_len:rt_clo_ext_bytes_len ext-bytes-u8-at:2:rt_ext_bytes_u8_at:rt_clo_ext_bytes_u8_at ext-bytes-u16-at:2:rt_ext_bytes_u16_at:rt_clo_ext_bytes_u16_at ext-bytes-u32-at:2:rt_ext_bytes_u32_at:rt_clo_ext_bytes_u32_at ext-bytes-i64-at:2:rt_ext_bytes_i64_at:rt_clo_ext_bytes_i64_at ext-bytes-u64-at:2:rt_ext_bytes_u64_at:rt_clo_ext_bytes_u64_at ext-bytes-slice:3:rt_ext_bytes_slice:rt_clo_ext_bytes_slice ext-bytes-to-str:3:rt_ext_bytes_to_str:rt_clo_ext_bytes_to_str ext-bytes-crc32c:4:rt_ext_bytes_crc32c:rt_clo_ext_bytes_crc32c ext-bytes-eq:2:rt_ext_bytes_eq:rt_clo_ext_bytes_eq ext-bytes-eq-str-at:3:rt_ext_bytes_eq_str_at:rt_clo_ext_bytes_eq_str_at ext-bytes-cmp-str-range:4:rt_ext_bytes_cmp_str_range:rt_clo_ext_bytes_cmp_str_range ext-bytes-f32-dot-at:4:rt_ext_bytes_f32_dot_at:rt_clo_ext_bytes_f32_dot_at ext-bytes-f32-l2-at:4:rt_ext_bytes_f32_l2_at:rt_clo_ext_bytes_f32_l2_at ext-bytes-f32-dot-batch:9 ext-bytes-f32-certify-slab:5 ext-bytes-f32-beam-search:4 "
    ).

%% Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops.
xa_builtin_info_fx(Name) ->
    case xa_bi_tbl(
        Name,
        " fx+:2:fx_add fx-:-1:rt_b_fx_sub_v:rt_clo_fx_sub fx*:2:fx_mul fx/:2:fx_div fxmod:2:fx_mod fx<:2:fx_lt fx>:2:fx_gt fx<=:2:fx_le fx>=:2:fx_ge fx=:2:fx_eq fxand:2 fxor:2 fxxor:2 fxshl:2 fxshr:2 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops.
xa_builtin_info_f64(Name) ->
    case xa_bi_tbl(
        Name,
        " f64-vec-from-list:1 f64-vec-len:1 f64-vec-ref:2 f64-vec-dot:2 f64-vec-add:2 f64-vec-mul:2 f64-vec-scale:2 f64-vec-sum:1 f64:1 f64->int:1 f64->str:1 f64p:1 f64+:2:f64_add f64-:2:f64_sub f64*:2:f64_mul f64/:2:f64_div f64sqrt:1:f64_sqrt f64-floor:1 f64-ceil:1 f64-trunc:1 f64-fma:3 f64<:2:f64_lt f64>:2:f64_gt f64=:2:f64_eq f64-vec-axpy:3 f64-vec-set:3 f64-vecp:1 f64-vec-filter-sel:5 f64-vec-scatter-add:5 f64-vec-mul-add1:3 f64-vec-scatter-add2:6 f64-vec-dot-sel:3 f64-vec-mask-filter:6 f64-vec-mask-dot:4 f64-beam-reset:4 f64-beam-merge:7 f64-beam-pop:2 f64-beam-sort:3 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`f32*`): binary32 arithmetic and unboxed vector operations.
xa_builtin_info_f32(Name) ->
    case xa_bi_tbl(
        Name,
        " f32-fma:3 f32-vec-make:2 f32-vec-from-list:1 f32-vecp:1 f32-vec-len:1 f32-vec-ref:2 f32-vec-set:3 f32-vec-dot:2 f32-vec-add:2 f32-vec-scale:2 f32-vec-sum:1 f32-vec-dot-batch:8 f32-vec-dot-rows:7 f32-vec-dot-at:5 f32-beam-step:10 f32-beam-search:10 f32-vec-rng-select:10 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives.
xa_builtin_info_ffi(Name) ->
    case ((not is_list(Name)) orelse
        (al_len(Name) < 5) orelse
        (not al_truthy(string_eq_at(Name, 0, "ffi-"))) orelse
        (string_find(Name, " ", 0) >= 0) orelse
        (string_find(Name, ":", 0) >= 0)) of
        true -> nil;
        false ->
            Tbl = " null-ptr:0 ptr-null?:1 ptr-add:2 read-bytes:2 read-bytes-into!:3 write-bytes:3 crc32c:2 xxh64:3 find-byte:4 read-str:2 read-cstr:2 read-i64:2 read-i64-fx:2 write-i64:3 read-i32:2 read-u32:2 write-i32:3 read-f64:2 write-f64:3 read-f32:2 write-f32:3 read-u32-be:2 write-u32-be:3 read-u64-be:2 write-u64-be:3 alloc-buf:1 free-buf:2 state-get:0 state-set:1 handle-new:1 handle-get:1 handle-set:2 handle-take:1 handle-put:2 handle-poison:1 handle-free:1 handle-valid-p:1 ext-bytes-wrap:1 secret-alloc:1 zeroize!:2 read-u8:2 write-u8:3 memcpy:3 find-json-special:3 skip-json-ws:3 memset:3 span-eq:3 copy-at:5 scan-copy-json-str:6 parse-i64-to:5 parse-f64-to:5 memeq:5 read-leb128-to:5 read-zigzag-to:5 read-zigzag-array:5 write-leb128:4 write-zigzag:4 write-i64-dec:4 write-zigzag-from:5 write-zigzag-array:5 read-f64-vec:2 read-f64-vec-into!:3 write-f64-vec:3 read-i64-vec:2 write-i64-vec:3 read-i32-vec:2 read-i32-vec-into!:3 write-i32-vec:3 f64-dot-ptr:3 f64-dot-norm-ptr:3 ",
            Pat = (" " ++ (al_sub(Name, 4, al_len(Name)) ++ ":")),
            Pos = string_find(Tbl, Pat, 0),
            case (Pos < 0) of
                true -> nil;
                false ->
                    Ar = al_wrap((al_at(Tbl, al_wrap((Pos + al_len(Pat)))) - 48)),
                    St = xa_bi_stem_u(Name, 4, al_len(Name), nil),
                    [Ar, ("rt_ffi_" ++ St), ("rt_clo_ffi_" ++ St)]
            end
    end.

%% Second-char dispatcher for `f*` builtins (`fx*`, `f64*`, `f32*`, `ffi-*`, function/future/format/force).
xa_builtin_info_f(Name) ->
    case (al_len(Name) < 2) of
        true -> nil;
        false ->
            case al_at(Name, 1) of
                102 -> xa_builtin_info_ffi(Name);
                120 -> xa_builtin_info_fx(Name);
                54 -> xa_builtin_info_f64(Name);
                51 -> xa_builtin_info_f32(Name);
                49 -> xa_word_builtin_info(Name);
                117 -> case (Name =:= "functionp") of
                    true -> [1, "rt_b_functionp", "rt_clo_functionp"];
                    false -> case (Name =:= "funcall") of
                        true -> [-1, "rt_b_funcall", "rt_clo_funcall"];
                        false -> case (Name =:= "futurep") of
                            true -> [1, "rt_b_futurep", "rt_clo_futurep"];
                            false -> nil
                        end
                    end
                end;
                100 -> xa_builtin_info_fd(Name);
                105 -> case (Name =:= "fixnump") of
                    true -> [1, "rt_b_fixnump", "rt_clo_fixnump"];
                    false -> nil
                end;
                111 -> case (Name =:= "format-sexp") of
                    true -> [1, "rt_b_format_sexp", "rt_clo_format_sexp"];
                    false -> case (Name =:= "format-program") of
                        true -> [1, "rt_b_format_program", "rt_clo_format_program"];
                        false -> case (Name =:= "force") of
                            true -> [1, "rt_b_force", "rt_clo_force"];
                            false -> nil
                        end
                    end
                end;
                _ -> nil
            end
    end.

%% Builtin table partition for `fd-*` file descriptor I/O builtins.
xa_builtin_info_fd(Name) ->
    xa_bi_tbl(
        Name,
        " fd-open:3 fd-close:1 fd-size:1 fd-pread:3 fd-pwrite:3 fd-write-append:2 fd-pread-u8:3 fd-pwrite-u8:5 fd-pwrite-u8-slice:5:rt_b_fd_pwrite_u8:rt_clo_fd_pwrite_u8_slice fd-fdatasync:1 fd-ftruncate:2 fd-fallocate:3 fd-fallocate-keep-size:3 fd-fsync-dir:1 fd-flock:2 fd-mmap-ro:3 fd-munmap:1 fd-mmap-len:1 fd-mmap-read-u8:3 fd-mmap-read-i64:2 fd-mmap-read-i64-vec:3 fd-mmap-read-f64-vec:3 fd-mmap-read-i32-vec:3 fd-mmap-read-f32-vec:3 "
    ).

%% Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops.
xa_builtin_info_m(Name) ->
    xa_bi_tbl(
        Name,
        " mod:2:rt_mod2:rt_clo_mod member:2 make-map:0 map:-1:rt_b_map_new:rt_clo_map make-pid:2 map-get:2 map-put:3 map-has:2 map-del:2 map-len:1 mut-bytes-p:1:rt_mut_bytes_p:rt_clo_mut_bytes_p mut-bytes-len:1:rt_mut_bytes_len:rt_clo_mut_bytes_len mut-bytes-u8-at:2:rt_mut_bytes_u8_at:rt_clo_mut_bytes_u8_at mut-bytes-u16-at:2:rt_mut_bytes_u16_at:rt_clo_mut_bytes_u16_at mut-bytes-u32-at:2:rt_mut_bytes_u32_at:rt_clo_mut_bytes_u32_at mut-bytes-i64-at:2:rt_mut_bytes_i64_at:rt_clo_mut_bytes_i64_at mut-bytes-set-u8!:3:rt_mut_bytes_set_u8:rt_clo_mut_bytes_set_u8 mut-bytes-set-u16!:3:rt_mut_bytes_set_u16:rt_clo_mut_bytes_set_u16 mut-bytes-set-u32!:3:rt_mut_bytes_set_u32:rt_clo_mut_bytes_set_u32 mut-bytes-set-i64!:3:rt_mut_bytes_set_i64:rt_clo_mut_bytes_set_i64 mut-bytes-fill!:4:rt_mut_bytes_fill:rt_clo_mut_bytes_fill mut-bytes-copy-from!:5:rt_mut_bytes_copy_from:rt_clo_mut_bytes_copy_from mut-bytes-swizzle4!:6:rt_mut_bytes_swizzle4:rt_clo_mut_bytes_swizzle4 mut-bytes-color-conv!:9:rt_mut_bytes_color_conv:rt_clo_mut_bytes_color_conv mut-bytes-png-unfilter-row!:9:rt_mut_bytes_png_unfilter:rt_clo_mut_bytes_png_unfilter mut-bytes-yuv420-to-rgba!:9:rt_mut_bytes_yuv420_to_rgba:rt_clo_mut_bytes_yuv420_to_rgba map-keys:1 mapp:1 map-from-pairs:1 map-merge:2 map-fold:3 monitor:1 mmap-file:1 "
    ).

%% Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops.
xa_builtin_info_n(Name) ->
    xa_bi_tbl(Name, " null:1 not:1 numberp:1 nth:2 number-to-string:1 node-listen:2 node-connect:3 ").

%% Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser.
xa_builtin_info_p(Name) ->
    xa_bi_tbl(
        Name,
        " put:3 pairp:1 print:-1 print-err:-1 pidp:1 pmap:2 pmap-vec:2 pfold:4 parse-lisp:1 proc-spawn:1 proc-write:2 proc-read-line:1 proc-wait:1 "
    ).

%% Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv.
xa_builtin_info_r(Name) ->
    xa_bi_tbl(Name, " reverse:1 read-file:1 read-line:0 recv:0 recv-timeout:1 ").

%% Builtin table partition (`st*`): string inspection, search, join, and conversion primitives.
xa_builtin_info_st(Name) ->
    case xa_bi_tbl(
        Name,
        " strbuf-new:1 strbufp:1 strbuf-len:1 strbuf-push-byte!:2 strbuf-push-str!:2 strbuf-push-slice!:4 strbuf-push-backref!:3 strbuf-push-i64!:2 strbuf-to-str:1 strbuf-clear!:1 str:1 stringp:1 string-length:1 string-ref:2 string-append:-1 string-downcase:1 string-to-symbol:1 string-to-number:1 string-eq-at:3 string-find:3 string-join:2 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls.
xa_builtin_info_sy(Name) ->
    xa_bi_tbl(
        Name,
        " sym:1 symbolp:1 symbol-to-string:1 sys-argv:0 sys-stat:1 sys-random-bytes:1 sys-lstat:1 sys-readlink:1 sys-getcwd:0 sys-mkdir:1 sys-rename:2 sys-unlink:1 sys-time-ns:0 sys-wall-seconds:0 sys-readdir:1 sys-exec:2 sys-fd-read-ptr:3 sys-fd-read-exact-ptr:3 sys-fd-write-ptr:3 sys-fd-read-bytes:2 sys-fd-write-bytes:4 "
    ).

%% Builtin table partition (`sl*`): zero-copy string slice primitives.
xa_builtin_info_sl(Name) ->
    xa_bi_tbl(
        Name,
        " slice:3 slicep:1 slice-len:1 slice-ref:2 slice-to-string:1 slice-to-symbol:1 slice-eq:2 "
    ).

%% Second-char dispatcher for `s*` builtins (`st*`, `sy*`, `sl*`, `sha256`, `shm-ring-*`, `sub`, `spawn`, `self`, `send`).
xa_builtin_info_s(Name) ->
    case (al_len(Name) < 2) of
        true -> nil;
        false ->
            case al_at(Name, 1) of
                116 -> xa_builtin_info_st(Name);
                104 -> case (Name =:= "sha256") of
                    true -> [1, "rt_b_sha256", "rt_clo_sha256"];
                    false -> case (Name =:= "shm-ring-attach") of
                        true -> [1, "rt_b_shm_ring_attach", "rt_clo_shm_ring_attach"];
                        false -> case (Name =:= "shm-ring-call") of
                            true -> [3, "rt_b_shm_ring_call", "rt_clo_shm_ring_call"];
                            false -> case (Name =:= "shm-ring-close") of
                                true -> [1, "rt_b_shm_ring_close", "rt_clo_shm_ring_close"];
                                false -> nil
                            end
                        end
                    end
                end;
                121 -> xa_builtin_info_sy(Name);
                108 -> xa_builtin_info_sl(Name);
                117 -> case ((Name =:= "substring") orelse (Name =:= "sub")) of
                    true -> [3, "rt_b_substring", "rt_clo_substring"];
                    false -> nil
                end;
                112 -> case (Name =:= "spawn") of
                    true -> [2, "rt_b_spawn", "rt_clo_spawn"];
                    false -> nil
                end;
                101 -> case (Name =:= "self") of
                    true -> [0, "rt_b_self", "rt_clo_self"];
                    false -> case (Name =:= "send") of
                        true -> [2, "rt_b_send", "rt_clo_send"];
                        false -> xa_word_builtin_info(Name)
                    end
                end;
                _ -> nil
            end
    end.

%% Builtin table partition (`v*`): boxed polymorphic vector primitives and family-polymorphic vector ops.
xa_builtin_info_v(Name) ->
    case xa_bi_tbl(
        Name,
        " vec:-1 vec-ref:2 vec-set:3 vec-len:1 vecp:1 vec-append:2:vecx_append vec-push:2:vecx_push vec-sub:3:vecx_sub vec-take:2:vecx_take vec-drop:2:vecx_drop vec-tail:1:vecx_tail "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions.
xa_builtin_info_i32(Name) ->
    xa_bi_tbl(
        Name,
        " i32-vec-make:2 i32-vec-from-list:1 i32-vecp:1 i32-vec-len:1 i32-vec-ref:2 i32-vec-set:3 i32-vec-add:2 i32-vec-dot:2 i32-vec-sum:1 i32-vec-filter-range:5 i32-vec-hist:4 i32-vec-pack-cond:7 i32-vec-filter-sel:4 i32-vec-mask-range:5 i32-vec-argon2-fill-block:7 i32-vec-vp8l-xform:6 i32-vec-jpeg-idct8x8:5 "
    ).

%% Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`.
xa_builtin_info_i(Name) ->
    case xa_bi_tbl(
        Name,
        " int:1 integerp:1:numberp i64-vec-make:2 i64-vec-from-list:1 i64-vec-len:1 i64-vec-ref:2 i64-vec-set:3 i64-vec-sum:1 i64-vecp:1 i64-vec-radix-part8:4 i64-vec-count-distinct-sel:2 i64-vec-hash-sum:4 i64-vec-ntt:4 i64-vec-pqmul:4 i64-vec-ecc:4 i64-vec-jpeg-fdct8x8:7 i64-popcnt:1 i64-ctz:1 i64-clz:1 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_builtin_info_i32(Name)
    end.

%% Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, byte and 2D rectangle
%% copies, find, sum, and the compact-code row scans.
xa_builtin_info_u8(Name) ->
    case xa_bi_tbl(
        Name,
        " u8-vec-make:2 u8-vec-from-list:1 u8-vecp:1 u8-vec-len:1 u8-vec-ref:2 u8-vec-set:3 u8-vec-copy-str:3 u8-vec-copy-str-2d:5 u8-vec-blit-2d:8 u8-vec-u16-at:2 u8-vec-u32-at:2 u8-vec-u56-at:2 u8-vec-set-u16:3 u8-vec-set-u32:3 u8-vec-set-u56:3 u8-vec-copy:5 u8-vec-fill:4 u8-vec-eq-range:5 u8-vec-byte-op:8 u8-vec-lut256:6 u8-vec-swizzle4:6 u8-vec-deinterleave:7 u8-vec-interleave:7 u8-vec-macc-u8:8 u8-vec-resample-h:8 u8-vec-resample-v16:8 u8-vec-png-unfilter-row:9 u8-vec-vp8-lpf:6 u8-vec-find:3 u8-vec-sum:1 u8-vec-hamming-rows:6 u8-vec-adc-rows:6 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_builtin_info(Name)
    end.

%% Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`.
xa_builtin_info_u(Name) ->
    case xa_bi_tbl(
        Name,
        " unix-listen:1 unix-accept:1 unix-connect:1 unix-read-line:1 unix-read-line-bounded:3 unix-write:2 unix-write-bounded:3 unix-close:1 uring-probe:0 uring-batch-pwrite-sync:4 uring-batch-pread-u8:3 uring-open:1 uring-close:1 uring-ring-pwrite-sync:5 uring-ring-pread-u8:4 "
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_builtin_info_u8(Name)
    end.

%% Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`.
xa_builtin_info_under(Name) ->
    xa_bi_tbl(
        Name,
        " __xa_recv_stash_take:0:recv_stash_take __xa_recv_stash_put:1:recv_stash_put __xa_recv_deadline:1:recv_deadline __xa_recv_mbox_raw:1:recv_mbox_raw __xa_par_run:1:par_run __xa_par_vec:-1:vec __xa_par_ref:2:vec_ref __xa_future:1:future "
    ).

%% First-character indexed lookup for the 142+ runtime builtins returning `(arity direct-label closure-label)` or nil.
xa_builtin_info(Name) ->
    case (al_len(Name) =:= 0) of
        true -> nil;
        false ->
            case al_at(Name, 0) of
                42 -> case (Name =:= "*") of
                    true -> [-1, "rt_b_mul", "rt_clo_mul"];
                    false -> nil
                end;
                43 -> case (Name =:= "+") of
                    true -> [-1, "rt_b_add", "rt_clo_add"];
                    false -> nil
                end;
                45 -> case (Name =:= "-") of
                    true -> [-1, "rt_b_sub", "rt_clo_sub"];
                    false -> nil
                end;
                47 -> case (Name =:= "/") of
                    true -> [2, "rt_div2", "rt_clo_div"];
                    false -> nil
                end;
                60 -> case (Name =:= "<") of
                    true -> [2, "rt_b_lt", "rt_clo_lt"];
                    false -> case (Name =:= "<=") of
                        true -> [2, "rt_b_le", "rt_clo_le"];
                        false -> nil
                    end
                end;
                61 -> case (Name =:= "=") of
                    true -> [2, "rt_b_num_eq", "rt_clo_num_eq"];
                    false -> nil
                end;
                62 -> case (Name =:= ">") of
                    true -> [2, "rt_b_gt", "rt_clo_gt"];
                    false -> case (Name =:= ">=") of
                        true -> [2, "rt_b_ge", "rt_clo_ge"];
                        false -> nil
                    end
                end;
                95 -> xa_builtin_info_under(Name);
                97 -> xa_builtin_info_a(Name);
                98 -> xa_builtin_info_b(Name);
                99 -> xa_builtin_info_c(Name);
                100 -> case (Name =:= "del") of
                    true -> [2, "rt_b_map_del", "rt_clo_map_del"];
                    false -> nil
                end;
                101 -> xa_builtin_info_e(Name);
                102 -> xa_builtin_info_f(Name);
                103 -> case (Name =:= "get") of
                    true -> [2, "rt_b_map_get", "rt_clo_map_get"];
                    false -> nil
                end;
                105 -> xa_builtin_info_i(Name);
                104 -> case (Name =:= "has") of
                    true -> [2, "rt_b_map_has", "rt_clo_map_has"];
                    false -> case (Name =:= "hmac-sha256") of
                        true -> [2, "rt_b_hmac_sha256", "rt_clo_hmac_sha256"];
                        false -> nil
                    end
                end;
                108 -> case (Name =:= "len") of
                    true -> [1, "rt_b_len", "rt_clo_len"];
                    false -> case (Name =:= "list") of
                        true -> [-1, "rt_b_list", "rt_clo_list"];
                        false -> case (Name =:= "length") of
                            true -> [1, "rt_b_length", "rt_clo_length"];
                            false -> nil
                        end
                    end
                end;
                109 -> xa_builtin_info_m(Name);
                110 -> xa_builtin_info_n(Name);
                112 -> xa_builtin_info_p(Name);
                114 -> xa_builtin_info_r(Name);
                115 -> xa_builtin_info_s(Name);
                117 -> xa_builtin_info_u(Name);
                118 -> xa_builtin_info_v(Name);
                119 -> case (Name =:= "write-file") of
                    true -> [2, "rt_b_write_file", "rt_clo_write_file"];
                    false -> case (Name =:= "write-stdout") of
                        true -> [1, "rt_b_write_stdout", "rt_clo_write_stdout"];
                        false -> nil
                    end
                end;
                120 -> case (Name =:= "xa-jit-call") of
                    true -> [3, "rt_b_xa_jit_call", "rt_clo_xa_jit_call"];
                    false -> case (Name =:= "xa-jit-sandbox") of
                        true -> [-1, "rt_b_xa_jit_sandbox", "rt_clo_xa_jit_sandbox"];
                        false -> case (Name =:= "xa-jit-sandbox-stats") of
                            true -> [-1, "rt_b_xa_jit_sandbox_stats", "rt_clo_xa_jit_sandbox_stats"];
                            false -> case (Name =:= "xa-jit-sandbox-isolated") of
                                true -> [-1, "rt_b_xa_jit_sandbox_isolated", "rt_clo_xa_jit_sandbox_isolated"];
                                false -> case (Name =:= "xa-write-elf-raw") of
                                    true -> [2, "rt_b_write_elf_raw", "rt_clo_write_elf_raw"];
                                    false -> case (Name =:= "xa-try") of
                                        true -> [1, "rt_b_xa_try", "rt_clo_xa_try"];
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end;
                _ -> nil
            end
    end.

%% Accepted argument-count range (min . max, max -1 = unbounded) of a builtin. Fixed-arity entries accept exactly
%% their table arity; the variadic (-1) entries are listed here from their runtime implementations.
xa_builtin_arity_range(Name, Arity) ->
    case (Arity >= 0) of
        true -> al_cons(Arity, Arity);
        false -> case (Name =:= "-") of
            true -> al_cons(1, -1);
            false -> case (Name =:= "apply") of
                true -> al_cons(2, -1);
                false -> case (Name =:= "funcall") of
                    true -> al_cons(1, -1);
                    false -> case (Name =:= "fx-") of
                        true -> al_cons(1, 2);
                        false -> case ((Name =:= "xa-jit-sandbox") orelse (Name =:= "xa-jit-sandbox-stats")) of
                            true -> al_cons(6, 6);
                            false -> case (Name =:= "xa-jit-sandbox-isolated") of
                                true -> al_cons(6, 7);
                                false -> al_cons(0, -1)
                            end
                        end
                    end
                end
            end
        end
    end.

%% Formats and raises a compile-time arity mismatch error from an `(min . max)` range and actual count.
xa_arity_error(Name, Rng, Argc) ->
    error(("Arity mismatch: " ++ (Name ++ (" expects " ++ (case (al_car(Rng) =:= al_cdr(Rng)) of
    true -> (al_str(al_car(Rng)) ++ case (al_car(Rng) =:= 1) of
    true -> " argument";
    false -> " arguments"
end);
    false -> case (al_cdr(Rng) < 0) of
        true -> ("at least " ++ (al_str(al_car(Rng)) ++ case (al_car(Rng) =:= 1) of
    true -> " argument";
    false -> " arguments"
end));
        false -> (al_str(al_car(Rng)) ++ (" to " ++ (al_str(al_cdr(Rng)) ++ " arguments")))
    end
end ++ (", got " ++ al_str(Argc))))))).

%% Verifies an argument count satisfies an `(min . max)` range (negative max = unbounded), failing on mismatch.
xa_arity_check(Name, Rng, Argc) ->
    case ((Argc >= al_car(Rng)) andalso ((al_cdr(Rng) < 0) orelse (Argc =< al_cdr(Rng)))) of
        true -> true;
        false -> xa_arity_error(Name, Rng, Argc)
    end.

%% Recognizes container base types eligible for `!T` affine uniqueness ownership and FBIP in-place updates.
xa_type_fbip_base_p(S) ->
    ((S =:= "strbuf") orelse
        (S =:= "vec") orelse
        (S =:= "map") orelse
        (S =:= "i64-vec") orelse
        (S =:= "f64-vec") orelse
        (S =:= "f32-vec") orelse
        (S =:= "i32-vec") orelse
        (S =:= "u8-vec")).

%% Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix.
xa_type_is_unique_p(Typ) ->
    case al_truthy(xa_nt_ntu_p(Typ)) of
        true -> true;
        false -> case (is_atom(Typ) orelse is_list(Typ)) of
            true -> S = case is_list(Typ) of
                true -> Typ;
                false -> al_str(Typ)
            end,
            ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33));
            false -> case ((is_list(Typ) andalso Typ =/= []) andalso is_atom(al_car(Typ))) of
                true -> S_1 = al_str(al_car(Typ)),
                ((al_len(S_1) > 0) andalso (al_at(S_1, 0) =:= 33));
                false -> nil
            end
        end
    end.

%% Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations.
xa_type_unique_base(Typ) ->
    case al_truthy(xa_nt_ntu_p(Typ)) of
        true -> xa_type_unique_base(al_nth(2, Typ));
        false -> case (is_atom(Typ) orelse is_list(Typ)) of
            true -> S = case is_list(Typ) of
                true -> Typ;
                false -> al_str(Typ)
            end,
            Base = case (al_len(S) > 1) of
                true -> string:lowercase(al_sub(S, 1, al_len(S)));
                false -> ""
            end,
            case al_truthy(xa_type_fbip_base_p(Base)) of
                true -> Base;
                false -> error("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
            end;
            false -> case ((is_list(Typ) andalso Typ =/= []) andalso is_atom(al_car(Typ))) of
                true -> case al_null(xa_asm_proper_list_p(Typ)) of
                    true -> error(("Type error: invalid unique parameterized type " ++ al_str(Typ)));
                    false ->
                        S_1 = al_str(al_car(Typ)),
                        Base_1 = case (al_len(S_1) > 1) of
                            true -> string:lowercase(al_sub(S_1, 1, al_len(S_1)));
                            false -> ""
                        end,
                        Argc = xa_list_len(al_cdr(Typ)),
                        case (Base_1 =:= "record") of
                            true -> "map";
                            false -> case (Base_1 =:= "vec") of
                                true -> case (Argc =:= 1) of
                                    true -> "vec";
                                    false -> case ((Argc =:= 2) andalso (not al_null(xa_vecn_parse(Typ)))) of
                                        true -> "vec";
                                        false -> error(("Type error: Type !vec expects 1 type argument, got " ++ al_str(Argc)))
                                    end
                                end;
                                false -> case (Base_1 =:= "map") of
                                    true -> case (Argc =:= 2) of
                                        true -> "map";
                                        false -> error(("Type error: Type !map expects 2 type arguments, got " ++ al_str(Argc)))
                                    end;
                                    false -> case (al_truthy(xa_vecn_packed_kind_p(Base_1)) andalso
                                        (Argc =:= 1) andalso
                                        (not al_null(xa_vecn_parse(Typ)))) of
                                        true -> Base_1;
                                        false -> error(("Uniqueness annotation ! parameterized form only supported on (!vec T), (!vec T N), (!map K V) and (!f64-vec N), got " ++ S_1))
                                    end
                                end
                            end
                        end
                end;
                false -> error("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
            end
        end
    end.

%% Recognizes built-in parameterized type constructors (`vec`, `list`, `pvec`, `map`, `pair`, `values`, `fn`, `struct`, `?`, `tuple`, `future`, `pid`, `or`).
xa_builtin_type_ctor_p(S) ->
    ((S =:= "vec") orelse
        (S =:= "list") orelse
        (S =:= "pvec") orelse
        (S =:= "map") orelse
        (S =:= "pair") orelse
        (S =:= "values") orelse
        (S =:= "fn") orelse
        (S =:= "struct") orelse
        (S =:= "?") orelse
        (S =:= "tuple") orelse
        (S =:= "future") orelse
        (S =:= "pid") orelse
        (S =:= "or")).

%% Recognizes the Wave-T11 numeric type names `num` / `number`. They are ordinary built-in types that any
%% declaration may still shadow (a pre-existing `(trait (Num a) ...)` or `(type num i64)` keeps working), so
%% they stay out of the reserved-name list and are recognized as atomic type arguments here instead.
xa_numeric_type_name_p(S) ->
    ((S =:= "num") orelse (S =:= "number")).

%% Recognizes reserved built-in type names so generic declarations reject them as type parameter names.
xa_builtin_type_name_p(S) ->
    xa_str_in(
        S,
        ["any", "t", "nil", "_", "i64", "int", "fixnum", "f64", "float", "bool", "boolean", "str", "string", "sym", "symbol", "slice", "strbuf", "ext-bytes", "mut-bytes", "f64-vec", "i64-vec", "f32-vec", "i32-vec", "u8-vec", "vec", "vector", "pvec", "map", "pid", "pair", "list", "fn", "function", "values", "struct", "data", "type", "module", "import", "?", "tuple", "future", "or", "record", "dyn"]
    ).

%% True for the two Wave-T11 numeric-tower spellings. They name the `num` primitive in every signature, but a
%% user program may still declare a `Num` struct, ADT, alias or trait that shadows them, so they are kept out
%% of `xa-builtin-type-name-p`, which is what guards declaration names.
xa_num_prim_name_p(S) ->
    ((S =:= "num") orelse (S =:= "number")).

%% True for every name a type annotation resolves to a primitive: the builtin type names plus `num` and
%% `number`. This is the predicate a type-parameter name is rejected against, so `(trait (Ord num) ...)`,
%% `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are refused exactly as `alien-eval` and
%% `alien-verify` refuse them.
xa_prim_type_name_p(S) ->
    case xa_builtin_type_name_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_num_prim_name_p(S)
    end.

%% True when the program declares a struct, ADT or type alias named `s`. The normalizer is handed two shapes
%% of declaration table: the `__typ_decl:` map macro expansion builds, and the `struct:` / `data:` /
%% ` ?typmeta:` keys of the struct-type table the later passes carry. Only `num` and `number` ever need this
%% question asked, so both shapes are consulted rather than threading a flag through every caller.
xa_tdecl_any_p(S, Stbl) ->
    ((not (Stbl =:= nil orelse Stbl =:= [])) andalso
        ((not al_null(xa_avl_get(("__typ_decl:" ++ S), Stbl))) orelse
            (not al_null(xa_sb_get_val((" ?typmeta:" ++ S), Stbl))) orelse
            (not al_null(xa_sb_has_p(("data:" ++ S), Stbl))) orelse
            (not al_null(xa_sb_has_p(("struct:" ++ S), Stbl))))).

%% True when `s` names a primitive *here*: as `xa-prim-type-name-p`, except that a `num` or `number` the
%% program declares a struct, ADT or alias for resolves to that declaration instead. Recognition sites ask
%% this one so a user `(struct Num (v i64))` shadows the primitive cleanly.
xa_prim_type_name_in_p(S, Stbl, Isstypes) ->
    case xa_builtin_type_name_p(S) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case al_truthy(xa_num_prim_name_p(S)) of
                true ->
                    (al_null(xa_lookup_tdecl_info(S, Stbl, Isstypes)) andalso al_null(xa_tdecl_any_p(S, Stbl)));
                false -> nil
            end
    end.

%% Tail-recursive scan locating the final `/` in a qualified name to separate module prefix from local name.
% -spec xa_split_mod_prefix_loop(string(), integer(), integer()) -> xa_comp_ana_str_pair().
xa_split_mod_prefix_loop(S, I, Last) ->
    case (I >= al_len(S)) of
        true ->
            case (Last < 0) of
                true -> al_cons("", S);
                false -> al_cons(al_sub(S, 0, (Last + 1)), al_sub(S, (Last + 1), al_len(S)))
            end;
        false ->
            xa_split_mod_prefix_loop(
                S,
                (I + 1),
                case (al_at(S, I) =:= 47) of
                    true -> I;
                    false -> Last
                end
            )
    end.

%% Splits a qualified name into `(mod-prefix-with-slash . base-name)` so generated helpers preserve module scope.
% -spec xa_split_mod_prefix(string()) -> xa_comp_ana_str_pair().
xa_split_mod_prefix(S) ->
    xa_split_mod_prefix_loop(S, 0, -1).

%% Builds an AVL membership set from a list of strings for O(log n) type-parameter and name lookups.
xa_str_list_to_avl(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_str_list_to_avl(al_cdr(Xs), xa_avl_put(al_car(Xs), true, Acc))
    end.

%% Validates the parameters of a `struct`/`data`/`type` header in declaration order, accepting generic type
%% parameters and `!e` effect parameters (kept with their `!` prefix) while rejecting `/`-qualified names,
%% builtin type names, concrete capabilities such as `!io` as binders, and duplicates in either namespace.
xa_parse_tparams_ord_loop(Ps, Nstr, SeenTp, SeenEff, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            case al_null(is_atom(P)) of
                true -> error(("Type error: invalid type parameter " ++ (al_str(P) ++ (" in " ++ Nstr))));
                false ->
                    Raw = al_str(P),
                    Low = string:lowercase(Raw),
                    case ((al_len(Raw) =:= 0) orelse (string_find(Raw, "/", 0) >= 0) orelse (al_at(Raw, 0) =:= 32)) of
                        true -> error(("Type error: invalid type parameter " ++ (Raw ++ (" in " ++ Nstr))));
                        false -> case (al_at(Raw, 0) =:= 58) of
                            true -> error(("Type error: keyword " ++ (Raw ++ " is not a type parameter")));
                            false -> case (al_at(Raw, 0) =:= 33) of
                                true -> Ename = case (al_len(Low) > 1) of
                                    true -> al_sub(Low, 1, al_len(Low));
                                    false -> ""
                                end,
                                case ((al_len(Ename) =:= 0) orelse
                                    (Ename =:= "pure") orelse
                                    (Ename =:= "unique") orelse
                                    al_truthy(xa_cap_name_valid_p(Ename)) orelse
                                    al_truthy(xa_type_fbip_base_p(Ename))) of
                                    true -> error(("Type error: invalid effect parameter " ++ (Raw ++ (" in " ++ Nstr))));
                                    false -> case (not al_null(xa_sb_has_p(Ename, SeenEff))) of
                                        true -> error(("Type error: duplicate effect parameter " ++ (Raw ++ (" in " ++ Nstr))));
                                        false -> xa_parse_tparams_ord_loop(
                                            al_cdr(Ps),
                                            Nstr,
                                            SeenTp,
                                            xa_avl_put(Ename, true, SeenEff),
                                            al_cons(Low, Acc)
                                        )
                                    end
                                end;
                                false -> case al_truthy(xa_prim_type_name_p(Low)) of
                                    true -> error(("Type error: invalid type parameter " ++ (Raw ++ (" in " ++ Nstr))));
                                    false -> case (not al_null(xa_sb_has_p(Low, SeenTp))) of
                                        true -> error(("Type error: duplicate type parameter " ++ (Low ++ (" in " ++ Nstr))));
                                        false -> xa_parse_tparams_ord_loop(
                                            al_cdr(Ps),
                                            Nstr,
                                            xa_avl_put(Low, true, SeenTp),
                                            SeenEff,
                                            al_cons(Low, Acc)
                                        )
                                    end
                                end
                            end
                        end
                    end
            end
    end.

%% Keeps only the effect parameters of an ordered header parameter list, without their `!` prefix.
xa_hdr_effparams_only(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false -> case (al_at(al_car(Ps), 0) =:= 33) of
            true -> xa_hdr_effparams_only(al_cdr(Ps), al_cons(al_sub(al_car(Ps), 1, al_len(al_car(Ps))), Acc));
            false -> xa_hdr_effparams_only(al_cdr(Ps), Acc)
        end
    end.

%% Wave-T15 hardening of a declared type, trait or associated type name: a keyword (`:foo`) or a name starting
%% with a space (spellable only as `| x|`) is rejected, so no declaration can collide with a keyword marker or with
%% the reserved space-led encodings of the checker.
xa_decl_name_bad_p(X) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (al_len(al_str(X)) > 0) andalso
        ((al_at(al_str(X), 0) =:= 58) orelse (al_at(al_str(X), 0) =:= 32))).

%% Parses a plain or generic `(Name T1 ... !e ...)` type header (a space-led name fails with the reserved-name
%% diagnostic of `xa-rec-chk-decl-name`, a keyword name as an invalid type name) into
%% `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
%% marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
xa_parse_type_hdr(Hdr, Errpfx) ->
    case al_truthy(xa_decl_name_bad_p(
        case (is_list(Hdr) andalso Hdr =/= []) of
            true -> al_car(Hdr);
            false -> Hdr
        end
    )) of
        true -> _Sp = xa_rec_chk_decl_name(
            al_str(case (is_list(Hdr) andalso Hdr =/= []) of
                true -> al_car(Hdr);
                false -> Hdr
            end)
        ),
        error(("Type error: invalid type name " ++ al_str(case (is_list(Hdr) andalso Hdr =/= []) of
    true -> al_car(Hdr);
    false -> Hdr
end)));
        false -> case is_atom(Hdr) of
            true -> [string:lowercase(al_str(Hdr)), 0, nil, nil];
            false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
                al_truthy(xa_asm_proper_list_p(Hdr)) andalso
                is_atom(al_car(Hdr))) of
                true -> Nstr = string:lowercase(al_str(al_car(Hdr))),
                case al_null(al_pairp(al_cdr(Hdr))) of
                    true -> error(("Type error: generic " ++ (Nstr ++ " expects at least 1 type parameter")));
                    false ->
                        Tps = xa_parse_tparams_ord_loop(al_cdr(Hdr), Nstr, nil, nil, nil),
                        [Nstr, xa_list_len(Tps), Tps, xa_hdr_effparams_only(Tps, nil)]
                end;
                false -> error((Errpfx ++ ": expected type name"))
            end
        end
    end.

%% Tests whether a `(a Trait1 Trait2)` constraint list names only plain trait symbols.
xa_tr_cnames_ok_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (is_atom(al_car(Xs)) andalso
                al_null(al_null(al_car(Xs))) andalso
                al_null(xa_sym_bang_p(al_car(Xs)))) of
                true -> xa_tr_cnames_ok_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Unwraps a trait-constrained header parameter `(a Ord)` to its bare type-parameter symbol so every
%% existing header consumer keeps seeing a plain parameter list; plain parameters pass through.
xa_tr_hdr_param_sym(P, Nstr) ->
    case al_null((is_list(P) andalso P =/= [])) of
        true -> P;
        false -> case (al_truthy(xa_asm_proper_list_p(P)) andalso
            is_atom(al_car(P)) andalso
            al_null(al_null(al_car(P))) andalso
            al_null(xa_sym_bang_p(al_car(P))) andalso
            al_pairp(al_cdr(P)) andalso
            al_truthy(xa_tr_cnames_ok_p(al_cdr(P)))) of
            true -> al_car(P);
            false -> error(("Type error: invalid type parameter " ++ (format_sexp(P) ++ (" in " ++ Nstr))))
        end
    end.

%% Wave-T15 keyword hardening of one header element: nil for an ordinary element, `'where` for the `:where` marker
%% that starts a non-empty constraint tail, and an error for an empty `:where` or any other keyword, which is never a
%% type parameter (zero uses in the repository).
xa_hdr_kw_class(Ps) ->
    P = al_car(Ps),
    case al_null((is_atom(P) andalso
        (not (P =:= nil orelse P =:= [])) andalso
        (al_len(al_str(P)) > 0) andalso
        (al_at(al_str(P), 0) =:= 58))) of
        true -> nil;
        false -> case al_null((string:lowercase(al_str(P)) =:= ":where")) of
            true -> error(("Type error: keyword " ++ (al_str(P) ++ " is not a type parameter")));
            false -> case al_null(al_pairp(al_cdr(Ps))) of
                true -> error("Type error: :where needs at least one constraint");
                false -> where
            end
        end
    end.

%% Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`.
%% A Wave-T15 `:where` tail ends the parameter list; its constraints are read by the trait passes.
xa_parse_fn_tparams_loop(Ps, Nstr, SeenTp, SeenEff, TpAcc, EffAcc) ->
    case ((Ps =:= nil orelse Ps =:= []) orelse
        ((is_list(Ps) andalso Ps =/= []) andalso al_truthy(xa_hdr_kw_class(Ps)))) of
        true -> [lists:reverse(TpAcc), lists:reverse(EffAcc)];
        false ->
            P = xa_tr_hdr_param_sym(al_car(Ps), Nstr),
            case al_null(is_atom(P)) of
                true -> error(("Type error: invalid type parameter " ++ (al_str(P) ++ (" in " ++ Nstr))));
                false ->
                    Raw = al_str(P),
                    Low = string:lowercase(Raw),
                    case ((al_len(Raw) =:= 0) orelse (string_find(Raw, "/", 0) >= 0) orelse (al_at(Raw, 0) =:= 32)) of
                        true -> error(("Type error: invalid type parameter " ++ (Raw ++ (" in " ++ Nstr))));
                        false -> case (al_at(Raw, 0) =:= 33) of
                            true -> Ename = case (al_len(Low) > 1) of
                                true -> al_sub(Low, 1, al_len(Low));
                                false -> ""
                            end,
                            case ((al_len(Ename) =:= 0) orelse
                                (Ename =:= "pure") orelse
                                (Ename =:= "unique") orelse
                                al_truthy(xa_cap_name_valid_p(Ename)) orelse
                                al_truthy(xa_type_fbip_base_p(Ename))) of
                                true -> error(("Type error: invalid effect parameter " ++ (Raw ++ (" in " ++ Nstr))));
                                false -> case (not al_null(xa_sb_has_p(Ename, SeenEff))) of
                                    true -> error(("Type error: duplicate effect parameter " ++ (Raw ++ (" in " ++ Nstr))));
                                    false -> xa_parse_fn_tparams_loop(
                                        al_cdr(Ps),
                                        Nstr,
                                        SeenTp,
                                        xa_avl_put(Ename, true, SeenEff),
                                        TpAcc,
                                        al_cons(Ename, EffAcc)
                                    )
                                end
                            end;
                            false -> case al_truthy(xa_prim_type_name_p(Low)) of
                                true -> error(("Type error: invalid type parameter " ++ (Raw ++ (" in " ++ Nstr))));
                                false -> case (not al_null(xa_sb_has_p(Low, SeenTp))) of
                                    true -> error(("Type error: duplicate type parameter " ++ (Low ++ (" in " ++ Nstr))));
                                    false -> xa_parse_fn_tparams_loop(
                                        al_cdr(Ps),
                                        Nstr,
                                        xa_avl_put(Low, true, SeenTp),
                                        SeenEff,
                                        al_cons(Low, TpAcc),
                                        EffAcc
                                    )
                                end
                            end
                        end
                    end
            end
    end.

%% Parses a plain or generic `(Name T1 ... !e ...)` function header into `(name ntparams tparams effparams)`.
xa_parse_fn_hdr(Hdr, Errpfx) ->
    case is_atom(Hdr) of
        true -> [string:lowercase(al_str(Hdr)), 0, nil, nil];
        false -> case ((is_list(Hdr) andalso Hdr =/= []) andalso
            al_truthy(xa_asm_proper_list_p(Hdr)) andalso
            is_atom(al_car(Hdr))) of
            true -> Nstr = string:lowercase(al_str(al_car(Hdr))),
            case al_null(al_pairp(al_cdr(Hdr))) of
                true -> error(("Type error: generic " ++ (Nstr ++ " expects at least 1 type parameter")));
                false ->
                    Res = xa_parse_fn_tparams_loop(al_cdr(Hdr), Nstr, nil, nil, nil, nil),
                    Tps = al_nth(0, Res),
                    Eps = al_nth(1, Res),
                    [Nstr, xa_list_len(Tps), Tps, Eps]
            end;
            false -> error((Errpfx ++ ": expected function name"))
        end
    end.

%% Checks whether every element of an effect-spec list `(!c1 !e1 ...)` is a syntactically valid capability or effect var.
xa_fn_eff_list_syntax_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case al_null((is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case is_atom(al_car(Xs)) of
                true -> Raw = al_str(al_car(Xs)),
                Low = case (al_len(Raw) > 1) of
                    true -> string:lowercase(al_sub(Raw, 1, al_len(Raw)));
                    false -> ""
                end,
                case ((al_len(Raw) > 1) andalso
                    (al_at(Raw, 0) =:= 33) andalso
                    (string_find(Raw, "/", 0) < 0) andalso
                    (not (Low =:= "pure")) andalso
                    (al_truthy(xa_cap_name_valid_p(Low)) orelse al_null(xa_type_fbip_base_p(Low)))) of
                    true -> xa_fn_eff_list_syntax_p(al_cdr(Xs));
                    false -> nil
                end;
                false -> nil
            end
        end
    end.

%% Classifies a bare `!x` symbol appearing in type position: `'cap` for a concrete capability or `!pure`,
%% the lowercase variable name for an effect variable, and `nil` for a uniqueness annotation (`!vec`,
%% `!map`, `!f64-vec`, ...) or anything that is not an effect token at all.
xa_eff_token_name(X) ->
    case al_null(is_atom(X)) of
        true -> nil;
        false ->
            Raw = al_str(X),
            case ((al_len(Raw) < 2) orelse
                al_null((al_at(Raw, 0) =:= 33)) orelse
                (string_find(Raw, "/", 0) >= 0)) of
                true -> nil;
                false ->
                    Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                    case (Low =:= "pure") of
                        true -> cap;
                        false -> case al_truthy(xa_cap_name_valid_p(Low)) of
                            true -> cap;
                            false -> case al_truthy(xa_type_fbip_base_p(Low)) of
                                true -> nil;
                                false -> Low
                            end
                        end
                    end
            end
    end.

%% Predicate testing syntactic validity of a `(fn (A ...) R eff)` effect argument (`()`, `!pure`, `!cap`, `!e`, or `(!c ...)`).
xa_fn_eff_syntax_p(Eff) ->
    case (Eff =:= nil orelse Eff =:= []) of
        true -> true;
        false -> case is_atom(Eff) of
            true -> Raw = al_str(Eff),
            Low = case (al_len(Raw) > 1) of
                true -> string:lowercase(al_sub(Raw, 1, al_len(Raw)));
                false -> ""
            end,
            case (al_len(Raw) > 1) of
                true ->
                    case (al_at(Raw, 0) =:= 33) of
                        true ->
                            case (string_find(Raw, "/", 0) < 0) of
                                true ->
                                    case (Low =:= "pure") of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            case xa_cap_name_valid_p(Low) of
                                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                                _ ->
                                                    al_null(xa_type_fbip_base_p(Low))
                                            end
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
            false -> case ((is_list(Eff) andalso Eff =/= []) andalso al_truthy(xa_asm_proper_list_p(Eff))) of
                true -> xa_fn_eff_list_syntax_p(Eff);
                false -> nil
            end
        end
    end.

%% Parses a non-empty list of `!cap`/`!e` items inside `(fn (A ...) R (!c ...))` into `("eff" mask evars)`.
xa_parse_fn_type_eff_list(Xs, Effset, CheckScope, Mask, Seen, Evs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> ["eff", Mask, lists:reverse(Evs)];
        false ->
            It = al_car(Xs),
            case al_null(is_atom(It)) of
                true -> error(("Type error: invalid fn effect specifier " ++ al_str(It)));
                false ->
                    Raw = al_str(It),
                    case ((al_len(Raw) < 2) orelse (not (al_at(Raw, 0) =:= 33)) orelse (string_find(Raw, "/", 0) >= 0)) of
                        true -> error(("Type error: invalid fn effect specifier " ++ Raw));
                        false ->
                            Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                            case (Low =:= "pure") of
                                true -> error("Type error: !pure cannot be combined inside an effect list");
                                false -> case al_truthy(xa_cap_name_valid_p(Low)) of
                                    true -> xa_parse_fn_type_eff_list(
                                        al_cdr(Xs),
                                        Effset,
                                        CheckScope,
                                        (Mask bor xa_cap_one_mask(Low)),
                                        Seen,
                                        Evs
                                    );
                                    false -> case al_truthy(xa_type_fbip_base_p(Low)) of
                                        true -> error(("Type error: invalid fn effect specifier " ++ Raw));
                                        false -> case (al_truthy(CheckScope) andalso
                                            ((Effset =:= nil orelse Effset =:= []) orelse al_null(xa_sb_has_p(Low, Effset)))) of
                                            true -> error(("Capability error: undeclared effect variable " ++ Raw));
                                            false -> case al_truthy(xa_sb_has_p(Low, Seen)) of
                                                true -> xa_parse_fn_type_eff_list(al_cdr(Xs), Effset, CheckScope, Mask, Seen, Evs);
                                                false -> xa_parse_fn_type_eff_list(
                                                    al_cdr(Xs),
                                                    Effset,
                                                    CheckScope,
                                                    Mask,
                                                    xa_avl_put(Low, true, Seen),
                                                    al_cons(Low, Evs)
                                                )
                                            end
                                        end
                                    end
                                end
                            end
                    end
            end
    end.

%% Parses and validates the optional 3rd effect argument of `(fn (A ...) R eff)` into `("eff" mask evars)`.
xa_parse_fn_type_eff(Eff, Effset, CheckScope) ->
    case (Eff =:= nil orelse Eff =:= []) of
        true -> ["eff", 0, nil];
        false -> case is_atom(Eff) of
            true -> Raw = al_str(Eff),
            case ((al_len(Raw) < 2) orelse (not (al_at(Raw, 0) =:= 33)) orelse (string_find(Raw, "/", 0) >= 0)) of
                true -> error(("Type error: invalid fn effect specifier " ++ Raw));
                false ->
                    Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                    case (Low =:= "pure") of
                        true -> ["eff", 0, nil];
                        false -> case al_truthy(xa_cap_name_valid_p(Low)) of
                            true -> ["eff", xa_cap_one_mask(Low), nil];
                            false -> case al_truthy(xa_type_fbip_base_p(Low)) of
                                true -> error(("Type error: invalid fn effect specifier " ++ Raw));
                                false -> case (al_truthy(CheckScope) andalso
                                    ((Effset =:= nil orelse Effset =:= []) orelse al_null(xa_sb_has_p(Low, Effset)))) of
                                    true -> error(("Capability error: undeclared effect variable " ++ Raw));
                                    false -> ["eff", 0, [Low]]
                                end
                            end
                        end
                    end
            end;
            false -> case ((is_list(Eff) andalso Eff =/= []) andalso al_truthy(xa_asm_proper_list_p(Eff))) of
                true -> xa_parse_fn_type_eff_list(Eff, Effset, CheckScope, 0, nil, nil);
                false -> error(("Type error: invalid fn effect specifier " ++ al_str(Eff)))
            end
        end
    end.

%% Trait arity of an associated type name `hs` in macro-expansion `stbl` (before Pass B), or nil.
%% Always nil when `isstypes` is true so post-Pass-B typechecking never defers unnormalized projections.
xa_mac_assoc_arity(Hs, Stbl, Isstypes) ->
    case (al_truthy(Isstypes) orelse (Stbl =:= nil orelse Stbl =:= [])) of
        true -> nil;
        false ->
            At = xa_avl_get("__assoc_types", Stbl),
            case (At =:= nil orelse At =:= []) of
                true -> nil;
                false ->
                    H = xa_avl_get(Hs, al_cdr(At)),
                    case (H =:= nil orelse H =:= []) of
                        true -> nil;
                        false -> al_cdr(H)
                    end
            end
    end.

%% Queries declared type existence and generic arity from either the typechecker's `stypes` or macro AVL table.
xa_lookup_tdecl_info(Nm, Stbl, Isstypes) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> case al_truthy(Isstypes) of
            true -> Tm = xa_sb_get_val((" ?typmeta:" ++ Nm), Stbl),
            case (not (Tm =:= nil orelse Tm =:= [])) of
                true -> [true, al_car(Tm)];
                false -> case al_truthy(xa_sb_has_p(("data:" ++ Nm), Stbl)) of
                    true -> [true, 0];
                    false -> case al_truthy(xa_sb_has_p(("struct:" ++ Nm), Stbl)) of
                        true -> [true, 0];
                        false -> nil
                    end
                end
            end;
            false -> Th = xa_avl_get(("__typ_decl:" ++ Nm), Stbl),
            case al_null((Th =:= nil orelse Th =:= [])) of
                true -> [true, al_nth(1, al_cdr(Th))];
                false -> nil
            end
        end
    end.

%% Non-nil members of a closed union's member list, in order. A `nil` member spells nullability, so
%% `(or nil T ...)` is exactly `(? (or T ...))`; only the other members are type arguments.
xa_or_nonnil_args(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_car(Xs)) of
            true -> xa_or_nonnil_args(al_cdr(Xs), Acc);
            false -> xa_or_nonnil_args(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Maps every `nil` member of a closed union's member list to the `"nil"` type the canonicalizer hoists into
%% the surrounding `(? ...)`, so a raw `(or nil T)` infers as `(? T)` instead of being poisoned to `any`.
xa_or_nil_members_as_type(Xs, Acc) ->
    case al_null((is_list(Xs) andalso Xs =/= [])) of
        true -> lists:reverse(Acc);
        false -> case al_null(al_car(Xs)) of
            true -> xa_or_nil_members_as_type(al_cdr(Xs), al_cons("nil", Acc));
            false -> xa_or_nil_members_as_type(al_cdr(Xs), al_cons(al_car(Xs), Acc))
        end
    end.

%% Checks whether a name appears in the module-wide set of declared generic type parameter names.
xa_all_tparams_has_p(Low, Stbl, Isstypes) ->
    case (Stbl =:= nil orelse Stbl =:= []) of
        true -> nil;
        false -> case al_truthy(Isstypes) of
            true -> Hit = xa_sb_get(" ?all_tparams", Stbl),
            case (Hit =:= nil orelse Hit =:= []) of
                true -> nil;
                false -> (not al_null(xa_sb_has_p(Low, al_cdr(Hit))))
            end;
            false -> Hit_1 = xa_avl_get("__all_tparams", Stbl),
            case (Hit_1 =:= nil orelse Hit_1 =:= []) of
                true -> nil;
                false -> (not al_null(xa_sb_has_p(Low, al_cdr(Hit_1))))
            end
        end
    end.

%% Tests whether a lowercase name is a struct, ADT or newtype the unit declares with no type parameters, so a bare
%% mention of it in a type position is that declared type.
xa_tparam_shadowed_p(Low, Stbl, Isstypes) ->
    Td = xa_lookup_tdecl_info(Low, Stbl, Isstypes),
    ((not (Td =:= nil orelse Td =:= [])) andalso (al_nth(1, Td) =:= 0)).

%% `xa-all-tparams-has-p` for a type-name position: a generic declaration's header parameter is implicitly in scope
%% outside its own header, but never over a declared nullary type of the same name (`(struct Foo ...)` next to
%% `(struct (Box foo) ...)` keeps `Foo` meaning the struct); callers consult the enclosing header's own scope first.
xa_all_tparams_type_p(Low, Stbl, Isstypes) ->
    case al_truthy(xa_all_tparams_has_p(Low, Stbl, Isstypes)) of
        true ->
            al_null(xa_tparam_shadowed_p(Low, Stbl, Isstypes));
        false -> nil
    end.

%% Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
xa_ret_mentions_result_loop(Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false ->
            Expr = al_car(Stk),
            Rem = al_cdr(Stk),
            case is_atom(Expr) of
                true -> case (string:lowercase(al_str(Expr)) =:= "result") of
                    true -> true;
                    false -> xa_ret_mentions_result_loop(Rem)
                end;
                false -> case (is_list(Expr) andalso Expr =/= []) of
                    true -> Hd = al_car(Expr),
                    case (is_atom(Hd) andalso
                        ((string:lowercase(al_str(Hd)) =:= "quote") orelse (al_str(Hd) =:= "__xa_vec_lit"))) of
                        true -> xa_ret_mentions_result_loop(Rem);
                        false -> xa_ret_mentions_result_loop([al_car(Expr) | al_cons(al_cdr(Expr), Rem)])
                    end;
                    false -> xa_ret_mentions_result_loop(Rem)
                end
            end
    end.

%% Detects whether a return-annotation subform mentions `result`, distinguishing refinement predicates from type args.
xa_ret_mentions_result_p(Expr) ->
    xa_ret_mentions_result_loop([Expr]).

%% Recognizes the list spelling of an effect type argument, `(!io !actors)`, so an effect-parameterized struct,
%% ADT or alias takes several effects where a bare `!io` token supplies one; `(!vec i64)` stays a uniqueness
%% annotation because its head is an FBIP base, not a capability or effect variable.
xa_eff_list_targ_p(Expr) ->
    case (is_list(Expr) andalso Expr =/= []) of
        true ->
            case al_truthy(xa_asm_proper_list_p(Expr)) of
                true ->
                    case is_atom(al_car(Expr)) of true -> xa_fn_eff_list_syntax_p(Expr); false -> nil end;
                false -> nil
            end;
        false -> nil
    end.

%% Explicit-stack predicate verifying syntactic well-formedness and arity of a gradual/generic type expression.
xa_is_type_expr_loop(Stk, Stbl, Isstypes, Tpset, AllowAlltp, Strict) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> true;
        false ->
            Expr = al_car(al_car(Stk)),
            Intarg = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case ((Intarg =:= nil orelse Intarg =:= []) andalso
                (al_truthy(xa_nt_ntu_p(Expr)) orelse al_truthy(xa_nt_marker_p(Expr)))) of
                true -> xa_is_type_expr_loop(al_cons([al_nth(1, Expr)], Rem), Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                false -> case ((Intarg =:= nil orelse Intarg =:= []) andalso al_truthy(xa_bor_type_p(Expr))) of
                    true -> xa_is_type_expr_loop(al_cons([xa_bor_erase(Expr)], Rem), Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                    false -> case is_atom(Expr) of
                        true -> S = string:lowercase(al_str(Expr)),
                        case ((al_len(S) > 1) andalso (al_at(S, 0) =:= 33)) of
                            true -> case (not al_null(xa_eff_token_name(Expr))) of
                                true -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                                false -> case ((Intarg =:= nil orelse Intarg =:= []) andalso
                                    al_truthy(xa_type_fbip_base_p(al_sub(S, 1, al_len(S))))) of
                                    true -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                                    false -> nil
                                end
                            end;
                            false -> case al_truthy(xa_prim_type_name_in_p(S, Stbl, Isstypes)) of
                                true -> case ((S =:= "values") orelse
                                    (S =:= "struct") orelse
                                    (S =:= "data") orelse
                                    (S =:= "type") orelse
                                    (S =:= "module") orelse
                                    (S =:= "import") orelse
                                    (S =:= "t") orelse
                                    (S =:= "nil") orelse
                                    (S =:= "_") orelse
                                    (S =:= "?") orelse
                                    (S =:= "or") orelse
                                    (S =:= "tuple")) of
                                    true -> nil;
                                    false -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict)
                                end;
                                false -> case ((not (Tpset =:= nil orelse Tpset =:= [])) andalso (not al_null(xa_sb_has_p(S, Tpset)))) of
                                    true -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                                    false -> case (al_truthy(AllowAlltp) andalso al_truthy(xa_all_tparams_type_p(S, Stbl, Isstypes))) of
                                        true -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                                        false -> Td = xa_lookup_tdecl_info(S, Stbl, Isstypes),
                                        case (Td =:= nil orelse Td =:= []) of
                                            true -> case (al_truthy(Strict) orelse al_truthy(Intarg)) of
                                                true -> nil;
                                                false -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict)
                                            end;
                                            false -> case (al_nth(1, Td) > 0) of
                                                true -> nil;
                                                false -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict)
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                        false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                            al_truthy(xa_asm_proper_list_p(Expr)) andalso
                            is_atom(al_car(Expr))) of
                            true -> S_1 = string:lowercase(al_str(al_car(Expr))),
                            Args = al_cdr(Expr),
                            Argc = xa_list_len(Args),
                            Td_1 = xa_lookup_tdecl_info(S_1, Stbl, Isstypes),
                            case al_truthy(xa_rec_type_p(Expr)) of
                                true -> case ((not (Intarg =:= nil orelse Intarg =:= [])) andalso al_truthy(xa_rec_unique_p(Expr))) of
                                    true -> nil;
                                    false ->
                                        xa_is_type_expr_loop(
                                            xa_air_opt_kd_add_ref_aliases(lists:reverse(xa_rec_raw_field_types(Expr)), true, Rem),
                                            Stbl,
                                            Isstypes,
                                            Tpset,
                                            AllowAlltp,
                                            Strict
                                        )
                                end;
                                false -> case al_truthy(xa_sym_type_quote_p(Expr)) of
                                    true -> case al_null(xa_sym_quote_expr_name(Expr)) of
                                        true -> nil;
                                        false -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict)
                                    end;
                                    false -> case ((not (Intarg =:= nil orelse Intarg =:= [])) andalso al_truthy(xa_eff_list_targ_p(Expr))) of
                                        true -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                                        false -> case ((not (Td_1 =:= nil orelse Td_1 =:= [])) andalso (al_nth(1, Td_1) > 0)) of
                                            true -> case (al_nth(1, Td_1) =:= Argc) of
                                                true ->
                                                    xa_is_type_expr_loop(
                                                        xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                        Stbl,
                                                        Isstypes,
                                                        Tpset,
                                                        AllowAlltp,
                                                        Strict
                                                    );
                                                false -> nil
                                            end;
                                            false -> case (not al_null(xa_vecn_parse(Expr))) of
                                                true -> Pr = xa_vecn_parse(Expr),
                                                case al_null(xa_vecn_len_arg_ok_p(al_nth(2, Pr), Stbl, Isstypes, Tpset, AllowAlltp)) of
                                                    true -> nil;
                                                    false -> case ((al_at(S_1, 0) =:= 33) andalso (not (Intarg =:= nil orelse Intarg =:= []))) of
                                                        true -> nil;
                                                        false -> case (al_nth(0, Pr) =:= "vec") of
                                                            true -> xa_is_type_expr_loop(
                                                                al_cons(al_cons(al_nth(1, Pr), true), Rem),
                                                                Stbl,
                                                                Isstypes,
                                                                Tpset,
                                                                AllowAlltp,
                                                                Strict
                                                            );
                                                            false -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict)
                                                        end
                                                    end
                                                end;
                                                false -> case (S_1 =:= "!vec") of
                                                    true -> case ((Intarg =:= nil orelse Intarg =:= []) andalso (Argc =:= 1)) of
                                                        true ->
                                                            xa_is_type_expr_loop(
                                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                Stbl,
                                                                Isstypes,
                                                                Tpset,
                                                                AllowAlltp,
                                                                Strict
                                                            );
                                                        false -> nil
                                                    end;
                                                    false -> case (S_1 =:= "!map") of
                                                        true -> case ((Intarg =:= nil orelse Intarg =:= []) andalso (Argc =:= 2)) of
                                                            true ->
                                                                xa_is_type_expr_loop(
                                                                    xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                    Stbl,
                                                                    Isstypes,
                                                                    Tpset,
                                                                    AllowAlltp,
                                                                    Strict
                                                                );
                                                            false -> nil
                                                        end;
                                                        false -> case al_truthy(xa_builtin_type_ctor_p(S_1)) of
                                                            true -> case (S_1 =:= "struct") of
                                                                true -> case ((Argc =:= 1) andalso is_atom(al_car(Args))) of
                                                                    true -> xa_is_type_expr_loop(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Strict);
                                                                    false -> nil
                                                                end;
                                                                false -> case ((S_1 =:= "vec") orelse
                                                                    (S_1 =:= "list") orelse
                                                                    (S_1 =:= "pvec") orelse
                                                                    (S_1 =:= "?") orelse
                                                                    (S_1 =:= "future") orelse
                                                                    (S_1 =:= "pid")) of
                                                                    true -> case (Argc =:= 1) of
                                                                        true ->
                                                                            xa_is_type_expr_loop(
                                                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                                Stbl,
                                                                                Isstypes,
                                                                                Tpset,
                                                                                AllowAlltp,
                                                                                Strict
                                                                            );
                                                                        false -> nil
                                                                    end;
                                                                    false -> case (S_1 =:= "or") of
                                                                        true -> Nn = xa_or_nonnil_args(Args, nil),
                                                                        case ((Argc >= 2) andalso (is_list(Nn) andalso Nn =/= [])) of
                                                                            true ->
                                                                                xa_is_type_expr_loop(
                                                                                    xa_air_opt_kd_add_ref_aliases(lists:reverse(Nn), true, Rem),
                                                                                    Stbl,
                                                                                    Isstypes,
                                                                                    Tpset,
                                                                                    AllowAlltp,
                                                                                    Strict
                                                                                );
                                                                            false -> nil
                                                                        end;
                                                                        false -> case ((S_1 =:= "map") orelse (S_1 =:= "pair")) of
                                                                            true -> case (Argc =:= 2) of
                                                                                true ->
                                                                                    xa_is_type_expr_loop(
                                                                                        xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                                        Stbl,
                                                                                        Isstypes,
                                                                                        Tpset,
                                                                                        AllowAlltp,
                                                                                        Strict
                                                                                    );
                                                                                false -> nil
                                                                            end;
                                                                            false -> case ((S_1 =:= "values") orelse (S_1 =:= "tuple")) of
                                                                                true -> case (Argc >= 1) of
                                                                                    true ->
                                                                                        xa_is_type_expr_loop(
                                                                                            xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                                            Stbl,
                                                                                            Isstypes,
                                                                                            Tpset,
                                                                                            AllowAlltp,
                                                                                            Strict
                                                                                        );
                                                                                    false -> nil
                                                                                end;
                                                                                false -> case (((Argc =:= 2) orelse ((Argc =:= 3) andalso al_truthy(xa_fn_eff_syntax_p(al_nth(2, Args))))) andalso
                                                                                    al_truthy(xa_asm_proper_list_p(al_car(Args)))) of
                                                                                    true -> xa_is_type_expr_loop(
                                                                                        xa_air_opt_kd_add_ref_aliases(
                                                                                            lists:reverse(al_car(Args)),
                                                                                            true,
                                                                                            al_cons(al_cons(al_nth(1, Args), true), Rem)
                                                                                        ),
                                                                                        Stbl,
                                                                                        Isstypes,
                                                                                        Tpset,
                                                                                        AllowAlltp,
                                                                                        Strict
                                                                                    );
                                                                                    false -> nil
                                                                                end
                                                                            end
                                                                        end
                                                                    end
                                                                end
                                                            end;
                                                            false -> case al_truthy(begin
                                                                Aar = xa_mac_assoc_arity(S_1, Stbl, Isstypes),
                                                                case al_truthy(Aar) of true -> (Aar =:= Argc); false -> nil end
                                                            end) of
                                                                true -> xa_is_type_expr_loop(
                                                                    xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                    Stbl,
                                                                    Isstypes,
                                                                    Tpset,
                                                                    AllowAlltp,
                                                                    Strict
                                                                );
                                                                false -> nil
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end;
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Validates a type expression, leaving a field provisional only in isolated XIF discovery.
xa_norm_type_validate_loop(Stk, Stbl, Isstypes, Tpset, AllowAlltp) ->
    xa_norm_type_validate_core(
        Stk,
        Stbl,
        Isstypes,
        Tpset,
        AllowAlltp,
        ((Isstypes =:= nil orelse Isstypes =:= []) andalso
            (not al_null(xa_avl_get("__xif_partial_fields", Stbl)))),
        nil
    ).

%% Explicit-stack validation; returns nil if a Phase-1 field refers to any unresolved external type argument. A nested
%% `(values ...)` is rejected except in a `(fn (A ...) R)` return slot (tagged `'fnret`); it is only a return type.
xa_norm_type_validate_core(Stk, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> (Pending =:= nil orelse Pending =:= []);
        false ->
            Expr = al_car(al_car(Stk)),
            Intarg = al_cdr(al_car(Stk)),
            Rem = al_cdr(Stk),
            case ((Expr =:= nil orelse Expr =:= []) orelse (Expr =:= 0) orelse (Expr =:= 1)) of
                true -> case al_truthy(Intarg) of
                    true -> error(("Type error: invalid type argument " ++ al_str(Expr)));
                    false -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                end;
                false -> case is_list(Expr) of
                    true -> case al_truthy(Intarg) of
                        true -> error(("Type error: invalid type argument " ++ Expr));
                        false -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                    end;
                    false -> case is_atom(Expr) of
                        true -> S = string:lowercase(al_str(Expr)),
                        case al_truthy(xa_bor_head_p(S)) of
                            true -> _Bb = case al_truthy(Intarg) of
                                true -> error(xa_bor_pos_msg());
                                false -> xa_bor_base(Expr)
                            end,
                            xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                            false -> case ((al_len(S) > 0) andalso (al_at(S, 0) =:= 33)) of
                                true -> case (not al_null(xa_eff_token_name(Expr))) of
                                    true -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                                    false -> case al_truthy(Intarg) of
                                        true -> error("Type error: uniqueness annotation ! is only allowed at top level");
                                        false -> _Ub = xa_type_unique_base(S),
                                        xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                                    end
                                end;
                                false -> case al_truthy(xa_prim_type_name_in_p(S, Stbl, Isstypes)) of
                                    true -> case (S =:= "?") of
                                        true -> error("Type error: Type ? expects 1 type argument, got 0");
                                        false -> case (S =:= "or") of
                                            true -> error("Type error: Type or expects at least 2 type arguments, got 0");
                                            false -> case (S =:= "tuple") of
                                                true -> error("Type error: tuple expects at least 1 type argument");
                                                false -> case ((Intarg =:= nil orelse Intarg =:= []) andalso (S =:= "values")) of
                                                    true -> error("Type error: invalid type expression values");
                                                    false -> case ((S =:= "values") orelse
                                                        (S =:= "struct") orelse
                                                        (S =:= "data") orelse
                                                        (S =:= "type") orelse
                                                        (S =:= "module") orelse
                                                        (S =:= "import") orelse
                                                        (S =:= "_")) of
                                                        true -> error((case al_truthy(Intarg) of
    true -> "Type error: invalid type argument ";
    false -> "Type error: invalid type "
end ++ S));
                                                        false -> case (al_truthy(Intarg) andalso ((S =:= "t") orelse (S =:= "nil"))) of
                                                            true -> error(("Type error: invalid type argument " ++ S));
                                                            false -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end;
                                    false -> case (((not (Tpset =:= nil orelse Tpset =:= [])) andalso (not al_null(xa_sb_has_p(S, Tpset)))) orelse
                                        (al_truthy(AllowAlltp) andalso al_truthy(xa_all_tparams_type_p(S, Stbl, Isstypes)))) of
                                        true -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                                        false -> Td = xa_lookup_tdecl_info(S, Stbl, Isstypes),
                                        case ((not (Td =:= nil orelse Td =:= [])) andalso (al_nth(1, Td) > 0)) of
                                            true -> error(("Type error: Type " ++ (S ++ (" expects " ++ (al_str(al_nth(1, Td)) ++ (case (al_nth(1, Td) =:= 1) of
    true -> " type argument";
    false -> " type arguments"
end ++ ", got 0"))))));
                                            false -> case ((Td =:= nil orelse Td =:= []) andalso
                                                al_truthy(Intarg) andalso
                                                al_truthy(xa_numeric_type_name_p(S))) of
                                                true -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                                                false -> case ((Td =:= nil orelse Td =:= []) andalso al_truthy(Intarg)) of
                                                    true -> case al_truthy(Partial) of
                                                        true -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, true);
                                                        false -> error(("Type error: unknown type argument " ++ S))
                                                    end;
                                                    false -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end;
                        false -> case ((is_list(Expr) andalso Expr =/= []) andalso
                            al_truthy(xa_asm_proper_list_p(Expr)) andalso
                            is_atom(al_car(Expr))) of
                            true -> xa_norm_type_validate_app(Expr, Intarg, Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                            false -> error(("Type error: invalid type expression " ++ al_str(Expr)))
                        end
                    end
                end
            end
    end.

%% Pair arm of `xa-norm-type-validate-core`: validates one parameterized application `(head args ...)` (records,
%% singleton quotes, length-indexed vectors, unique containers, declared generics and builtin constructors) and
%% continues the worklist. Split out so the core walker stays under the function size cap.
xa_norm_type_validate_app(Expr, Intarg, Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending) ->
    Hs = string:lowercase(al_str(al_car(Expr))),
    Args = al_cdr(Expr),
    Td = xa_lookup_tdecl_info(Hs, Stbl, Isstypes),
    Got = xa_list_len(Args),
    case (Hs =:= "__xa_ntbase") of
        true -> xa_norm_type_validate_core(
            al_cons([al_car(Args)], Rem),
            Stbl,
            Isstypes,
            Tpset,
            AllowAlltp,
            Partial,
            Pending
        );
        false -> case (al_truthy(Intarg) andalso al_truthy(xa_str_in(Hs, ["__xa_ntu", "__xa_ntb"]))) of
            true -> error(case (Hs =:= "__xa_ntb") of
    true -> xa_bor_pos_msg();
    false -> "Type error: uniqueness annotation ! is only allowed at top level"
end);
            false -> case al_truthy(xa_str_in(Hs, ["__xa_ntu", "__xa_ntb"])) of
                true -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                false -> case al_truthy(xa_bor_type_p(Expr)) of
                    true -> _Bb = case al_truthy(Intarg) of
                        true -> error(xa_bor_pos_msg());
                        false -> xa_bor_base(Expr)
                    end,
                    xa_norm_type_validate_core(
                        al_cons([xa_bor_erase(Expr)], Rem),
                        Stbl,
                        Isstypes,
                        Tpset,
                        AllowAlltp,
                        Partial,
                        Pending
                    );
                    false -> case al_truthy(xa_rec_type_p(Expr)) of
                        true -> xa_norm_type_validate_rec(Expr, Intarg, Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                        false -> case al_truthy(xa_sym_type_quote_p(Expr)) of
                            true -> _Qn = xa_sym_type_quote_name(Expr),
                            xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                            false -> case (not al_null(xa_vecn_parse(Expr))) of
                                true -> Pr = xa_vecn_parse(Expr),
                                _N = xa_vecn_norm_len(Pr, Expr, Stbl, Isstypes, Tpset, AllowAlltp),
                                case ((al_at(Hs, 0) =:= 33) andalso (not (Intarg =:= nil orelse Intarg =:= []))) of
                                    true -> error("Type error: uniqueness annotation ! is only allowed at top level");
                                    false -> case (al_nth(0, Pr) =:= "vec") of
                                        true -> xa_norm_type_validate_core(
                                            al_cons(al_cons(al_nth(1, Pr), true), Rem),
                                            Stbl,
                                            Isstypes,
                                            Tpset,
                                            AllowAlltp,
                                            Partial,
                                            Pending
                                        );
                                        false -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                                    end
                                end;
                                false -> case ((al_len(Hs) > 0) andalso (al_at(Hs, 0) =:= 33)) of
                                    true -> case ((not (Intarg =:= nil orelse Intarg =:= [])) andalso al_truthy(xa_eff_list_targ_p(Expr))) of
                                        true -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending);
                                        false -> case al_truthy(Intarg) of
                                            true -> error("Type error: uniqueness annotation ! is only allowed at top level");
                                            false -> _Ub = xa_type_unique_base(Expr),
                                            xa_norm_type_validate_core(
                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                Stbl,
                                                Isstypes,
                                                Tpset,
                                                AllowAlltp,
                                                Partial,
                                                Pending
                                            )
                                        end
                                    end;
                                    false -> case ((not (Td =:= nil orelse Td =:= [])) andalso (al_nth(1, Td) > 0)) of
                                        true -> Want = al_nth(1, Td),
                                        case (not (Want =:= Got)) of
                                            true ->
                                                error(("Type error: Type " ++ (Hs ++ (" expects " ++ (al_str(Want) ++ (case (Want =:= 1) of
    true -> " type argument, got ";
    false -> " type arguments, got "
end ++ al_str(Got)))))));
                                            false ->
                                                xa_norm_type_validate_core(
                                                    xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                    Stbl,
                                                    Isstypes,
                                                    Tpset,
                                                    AllowAlltp,
                                                    Partial,
                                                    Pending
                                                )
                                        end;
                                        false -> case al_truthy(xa_builtin_type_ctor_p(Hs)) of
                                            true -> case (Hs =:= "struct") of
                                                true -> case ((not (Got =:= 1)) orelse al_null(is_atom(al_car(Args)))) of
                                                    true -> error("Type error: invalid struct type specifier");
                                                    false -> xa_norm_type_validate_core(Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending)
                                                end;
                                                false -> case ((Hs =:= "vec") orelse
                                                    (Hs =:= "list") orelse
                                                    (Hs =:= "pvec") orelse
                                                    (Hs =:= "?") orelse
                                                    (Hs =:= "future") orelse
                                                    (Hs =:= "pid")) of
                                                    true -> case (not (Got =:= 1)) of
                                                        true -> error(("Type error: Type " ++ (Hs ++ (" expects 1 type argument, got " ++ al_str(Got)))));
                                                        false ->
                                                            xa_norm_type_validate_core(
                                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                Stbl,
                                                                Isstypes,
                                                                Tpset,
                                                                AllowAlltp,
                                                                Partial,
                                                                Pending
                                                            )
                                                    end;
                                                    false -> case (Hs =:= "or") of
                                                        true -> Nn = xa_or_nonnil_args(Args, nil),
                                                        case (Got < 2) of
                                                            true -> error(("Type error: Type or expects at least 2 type arguments, got " ++ al_str(Got)));
                                                            false -> case (Nn =:= nil orelse Nn =:= []) of
                                                                true -> error("Type error: union type or cannot contain only nil");
                                                                false -> xa_norm_type_validate_core(
                                                                    xa_air_opt_kd_add_ref_aliases(lists:reverse(Nn), true, Rem),
                                                                    Stbl,
                                                                    Isstypes,
                                                                    Tpset,
                                                                    AllowAlltp,
                                                                    Partial,
                                                                    Pending
                                                                )
                                                            end
                                                        end;
                                                        false -> case ((Hs =:= "map") orelse (Hs =:= "pair")) of
                                                            true -> case (not (Got =:= 2)) of
                                                                true -> error(("Type error: Type " ++ (Hs ++ (" expects 2 type arguments, got " ++ al_str(Got)))));
                                                                false ->
                                                                    xa_norm_type_validate_core(
                                                                        xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                        Stbl,
                                                                        Isstypes,
                                                                        Tpset,
                                                                        AllowAlltp,
                                                                        Partial,
                                                                        Pending
                                                                    )
                                                            end;
                                                            false -> case (Hs =:= "values") of
                                                                true -> case (Got < 1) of
                                                                    true -> error("Type error: Type values expects at least 1 type argument, got 0");
                                                                    false -> case (al_truthy(Intarg) andalso (not (Intarg =:= fnret))) of
                                                                        true -> error(("Type error: (values ...) is only allowed as a return type, got " ++ format_sexp(Expr)));
                                                                        false -> xa_norm_type_validate_core(
                                                                            xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                            Stbl,
                                                                            Isstypes,
                                                                            Tpset,
                                                                            AllowAlltp,
                                                                            Partial,
                                                                            Pending
                                                                        )
                                                                    end
                                                                end;
                                                                false -> case (Hs =:= "tuple") of
                                                                    true -> case (Got < 1) of
                                                                        true -> error("Type error: tuple expects at least 1 type argument");
                                                                        false ->
                                                                            xa_norm_type_validate_core(
                                                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                                Stbl,
                                                                                Isstypes,
                                                                                Tpset,
                                                                                AllowAlltp,
                                                                                Partial,
                                                                                Pending
                                                                            )
                                                                    end;
                                                                    false -> case (Hs =:= "fn") of
                                                                        true -> case (((not (Got =:= 2)) andalso (not (Got =:= 3))) orelse
                                                                            al_null(xa_asm_proper_list_p(al_car(Args)))) of
                                                                            true -> error("Type error: invalid fn type specifier");
                                                                            false ->
                                                                                _Eff = case (Got =:= 3) of
                                                                                    true -> xa_parse_fn_type_eff(al_nth(2, Args), nil, nil);
                                                                                    false -> nil
                                                                                end,
                                                                                xa_norm_type_validate_core(
                                                                                    xa_air_opt_kd_add_ref_aliases(
                                                                                        lists:reverse(al_car(Args)),
                                                                                        true,
                                                                                        al_cons(al_cons(al_nth(1, Args), fnret), Rem)
                                                                                    ),
                                                                                    Stbl,
                                                                                    Isstypes,
                                                                                    Tpset,
                                                                                    AllowAlltp,
                                                                                    Partial,
                                                                                    Pending
                                                                                )
                                                                        end;
                                                                        false -> error(("Type error: invalid type expression " ++ al_str(Expr)))
                                                                    end
                                                                end
                                                            end
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> case (Td =:= nil orelse Td =:= []) of
                                                true -> Aar = xa_mac_assoc_arity(Hs, Stbl, Isstypes),
                                                case (not (Aar =:= nil orelse Aar =:= [])) of
                                                    true -> case (not (Aar =:= Got)) of
                                                        true ->
                                                            error(("Type error: associated type " ++ (Hs ++ (" expects " ++ (al_str(Aar) ++ (case (Aar =:= 1) of
    true -> " type argument, got ";
    false -> " type arguments, got "
end ++ al_str(Got)))))));
                                                        false ->
                                                            xa_norm_type_validate_core(
                                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                Stbl,
                                                                Isstypes,
                                                                Tpset,
                                                                AllowAlltp,
                                                                Partial,
                                                                Pending
                                                            )
                                                    end;
                                                    false -> case al_truthy(xa_prim_type_name_p(Hs)) of
                                                        true -> error(("Type error: Type " ++ (Hs ++ (" expects 0 type arguments, got " ++ al_str(Got)))));
                                                        false -> case al_truthy(Partial) of
                                                            true -> xa_norm_type_validate_core(
                                                                xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                                Stbl,
                                                                Isstypes,
                                                                Tpset,
                                                                AllowAlltp,
                                                                Partial,
                                                                true
                                                            );
                                                            false -> error(("Type error: unknown parameterized type " ++ Hs))
                                                        end
                                                    end
                                                end;
                                                false -> Want_1 = al_nth(1, Td),
                                                case (not (Want_1 =:= Got)) of
                                                    true ->
                                                        error(("Type error: Type " ++ (Hs ++ (" expects " ++ (al_str(Want_1) ++ (case (Want_1 =:= 1) of
    true -> " type argument, got ";
    false -> " type arguments, got "
end ++ al_str(Got)))))));
                                                    false ->
                                                        xa_norm_type_validate_core(
                                                            xa_air_opt_kd_add_ref_aliases(lists:reverse(Args), true, Rem),
                                                            Stbl,
                                                            Isstypes,
                                                            Tpset,
                                                            AllowAlltp,
                                                            Partial,
                                                            Pending
                                                        )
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

%% Record arm of `xa-norm-type-validate-app`: parses the field grammar (keys, duplicates, `&open` placement),
%% rejects `!record` below the top level and an undeclared row variable, and queues every field type as a type
%% argument.
xa_norm_type_validate_rec(Expr, Intarg, Rem, Stbl, Isstypes, Tpset, AllowAlltp, Partial, Pending) ->
    Pr = xa_rec_parse(Expr),
    Rv = xa_rec_p_row(Pr),
    _L = xa_vlin_check_record_fields(xa_rec_raw_field_types(Expr)),
    case ((not (Intarg =:= nil orelse Intarg =:= [])) andalso al_truthy(xa_rec_unique_p(Expr))) of
        true -> error("Type error: uniqueness annotation ! is only allowed at top level");
        false -> case ((not (Rv =:= nil orelse Rv =:= [])) andalso
            (not (Stbl =:= nil orelse Stbl =:= [])) andalso
            al_null(case (not (Tpset =:= nil orelse Tpset =:= [])) of
                true ->
                    xa_sb_has_p(Rv, Tpset);
                false -> nil
            end) andalso
            al_null(case al_truthy(AllowAlltp) of true -> xa_all_tparams_has_p(Rv, Stbl, Isstypes); false -> nil end)) of
            true -> error(("Type error: row variable " ++ (Rv ++ " is not declared in the header")));
            false -> xa_norm_type_validate_core(
                xa_air_opt_kd_add_ref_aliases(lists:reverse(xa_rec_raw_field_types(Expr)), true, Rem),
                Stbl,
                Isstypes,
                Tpset,
                AllowAlltp,
                Partial,
                Pending
            )
        end
    end.

%% Validates a surface type expression against declared types and normalizes it to internal gradual-type form.
xa_norm_type_val_in(Typ, Stbl, Isstypes, Tpset, AllowAlltp) ->
    _V = xa_norm_type_validate_loop([[Typ]], Stbl, Isstypes, Tpset, AllowAlltp),
    xa_norm_type_in(Typ, Stbl, Isstypes, Tpset, AllowAlltp).

%% Peels one or more `(? ...)` nullable wrappers and normalizes the inner type to its runtime guard code.
xa_norm_opt_type_in(Inner, Stbl, Isstypes, Tpset, AllowAlltp) ->
    case ((is_list(Inner) andalso Inner =/= []) andalso
        is_atom(al_car(Inner)) andalso
        (string:lowercase(al_str(al_car(Inner))) =:= "?") andalso
        al_pairp(al_cdr(Inner))) of
        true -> xa_norm_opt_type_in(al_nth(1, Inner), Stbl, Isstypes, Tpset, AllowAlltp);
        false ->
            C = xa_norm_type_in(Inner, Stbl, Isstypes, Tpset, AllowAlltp),
            case ((C =:= 0) orelse (C =:= "bool") orelse (C =:= "list")) of
                true -> C;
                false -> case (C =:= 1) of
                    true -> "opt:i64";
                    false -> case (is_list(C) andalso (al_len(C) >= 4) andalso (al_sub(C, 0, 4) =:= "opt:")) of
                        true -> C;
                        false -> case is_list(C) of
                            true -> ("opt:" ++ C);
                            false -> case ((is_list(C) andalso C =/= []) andalso (al_car(C) =:= opt)) of
                                true -> C;
                                false -> case al_truthy(xa_norm_or_desc_p(C)) of
                                    true -> al_cons(opt, C);
                                    false -> 0
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`
%% (or the flow-narrowed `(or-inf m1 m2 ...)` variant the mono pass builds on false branches).
xa_norm_or_desc_p(C) ->
    ((is_list(C) andalso C =/= []) andalso ((al_car(C) =:= 'or') orelse (al_car(C) =:= 'or-inf'))).

%% Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
%% union containing it degrades to the unguarded `0` descriptor.
xa_norm_or_trivial_p(C) ->
    ((C =:= 0) orelse (C =:= "any") orelse (C =:= "bool")).

%% Prepends one normalized member to a union accumulator `(reversed-members . nullable-flag)`, flattening
%% nested `(or ...)` / `(opt ...)` descriptors, hoisting `"opt:<inner>"` nullability, and skipping duplicates.
xa_norm_or_add(C, Acc) ->
    case al_truthy(xa_norm_or_desc_p(C)) of
        true -> xa_norm_or_add_list(al_cdr(C), Acc);
        false -> case ((is_list(C) andalso C =/= []) andalso (al_car(C) =:= opt)) of
            true -> xa_norm_or_add(al_cdr(C), al_cons(al_car(Acc), true));
            false -> case (is_list(C) andalso al_truthy(xa_typ_is_opt_p(C))) of
                true -> xa_norm_or_add(xa_typ_opt_inner(C), al_cons(al_car(Acc), true));
                false -> case al_truthy(xa_air_h2l_bce_mem_p(C, al_car(Acc))) of
                    true -> Acc;
                    false -> al_cons(al_cons(C, al_car(Acc)), al_cdr(Acc))
                end
            end
        end
    end.

%% Folds a member list into a deduplicated union accumulator.
xa_norm_or_add_list(Ms, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> Acc;
        false -> xa_norm_or_add_list(al_cdr(Ms), xa_norm_or_add(al_car(Ms), Acc))
    end.

%% Finalizes normalized union members into a runtime descriptor, keeping the legacy `"opt:<inner>"` string
%% form for a single nullable member so existing guard emitters stay unchanged.
xa_norm_or_fin(Rs, Optp) ->
    case (Rs =:= nil orelse Rs =:= []) of
        true -> 0;
        false -> case (al_null(al_cdr(Rs)) andalso (Optp =:= nil orelse Optp =:= [])) of
            true -> al_car(Rs);
            false -> case al_null(al_cdr(Rs)) of
                true -> M = al_car(Rs),
                case (M =:= 1) of
                    true -> "opt:i64";
                    false -> case is_list(M) of
                        true -> ("opt:" ++ M);
                        false -> al_cons(opt, M)
                    end
                end;
                false -> case al_truthy(Optp) of
                    true -> [opt | al_cons('or', Rs)];
                    false -> al_cons('or', Rs)
                end
            end
        end
    end.

%% Normalizes `(or T1 T2 ...)` to its runtime descriptor: `0` when any member is trivial (`any`/`bool`),
%% otherwise the deduplicated, nullability-hoisted `(or ...)` / `(opt or ...)` descriptor (a `nil` member
%% only marks the union nullable).
xa_norm_or_members(Ms, Stbl, Isstypes, Tpset, AllowAlltp, Acc) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> xa_norm_or_fin(lists:reverse(al_car(Acc)), al_cdr(Acc));
        false -> case al_null(al_car(Ms)) of
            true -> xa_norm_or_members(al_cdr(Ms), Stbl, Isstypes, Tpset, AllowAlltp, al_cons(al_car(Acc), true));
            false -> C = xa_norm_type_in(al_car(Ms), Stbl, Isstypes, Tpset, AllowAlltp),
            case al_truthy(xa_norm_or_trivial_p(C)) of
                true -> 0;
                false -> xa_norm_or_members(al_cdr(Ms), Stbl, Isstypes, Tpset, AllowAlltp, xa_norm_or_add(C, Acc))
            end
        end
    end.

%% Normalizes a closed union type expression's member list to one runtime descriptor, rejecting a repeated
%% singleton symbol member first so an unreachable arm never reaches `case` exhaustiveness.
xa_norm_or_type_in(Ms, Stbl, Isstypes, Tpset, AllowAlltp) ->
    _D = xa_sym_chk_union_dups(Ms),
    xa_norm_or_members(Ms, Stbl, Isstypes, Tpset, AllowAlltp, [nil]).

%% Tests whether a raw type is a bare symbol naming one of the enclosing header's own type parameters, which a
%% same-named newtype must not capture inside that header's scope.
xa_norm_own_tparam_p(Typ, Tpset) ->
    (is_atom(Typ) andalso
        (not (Typ =:= nil orelse Typ =:= [])) andalso
        (not (Tpset =:= nil orelse Tpset =:= [])) andalso
        (not al_null(xa_sb_has_p(string:lowercase(al_str(Typ)), Tpset)))).

%% Normalizes a type annotation to internal representation (`0`=any, `1`=i64, or canonical string), erasing type vars.
xa_norm_type_in(Typ, Stbl, Isstypes, Tpset, AllowAlltp) ->
    Resolved = case (Stbl =:= nil orelse Stbl =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_norm_type_validate_loop([[Typ]], Stbl, Isstypes, Tpset, AllowAlltp)
    end,
    case ((Resolved =:= nil orelse Resolved =:= []) orelse (Typ =:= nil orelse Typ =:= [])) of
        true -> 0;
        false -> case ((Typ =:= 0) orelse (Typ =:= 1)) of
            true -> Typ;
            false -> case al_truthy(xa_nt_marker_p(Typ)) of
                true -> xa_norm_type_in(al_nth(1, Typ), Stbl, Isstypes, Tpset, AllowAlltp);
                false -> case (al_truthy(xa_nt_ntu_p(Typ)) orelse al_truthy(xa_nt_ntb_p(Typ))) of
                    true -> xa_norm_type_in(al_nth(1, Typ), Stbl, Isstypes, Tpset, AllowAlltp);
                    false -> case ((not al_null(xa_nt_code_of_raw(Typ, Stbl))) andalso al_null(xa_norm_own_tparam_p(Typ, Tpset))) of
                        true -> xa_nt_norm_code(Typ, Stbl);
                        false -> case al_truthy(xa_bor_type_p(Typ)) of
                            true -> xa_norm_type_in(xa_bor_erase(Typ), Stbl, Isstypes, Tpset, AllowAlltp);
                            false -> case (not al_null(xa_vecn_parse(Typ))) of
                                true -> Pr = xa_vecn_parse(Typ),
                                xa_vecn_desc(al_nth(0, Pr), xa_vecn_norm_len(Pr, Typ, Stbl, Isstypes, Tpset, AllowAlltp));
                                false -> case al_truthy(xa_rec_type_p(Typ)) of
                                    true -> _L = xa_vlin_check_record_fields(xa_rec_raw_field_types(Typ)),
                                    xa_rec_code(Typ, [Stbl, Isstypes, Tpset, AllowAlltp]);
                                    false -> case al_truthy(xa_type_is_unique_p(Typ)) of
                                        true -> xa_type_unique_base(Typ);
                                        false -> case is_list(Typ) of
                                            true -> case (Typ =:= "any") of
                                                true -> 0;
                                                false -> case ((Typ =:= "i64") orelse (Typ =:= "fixnum")) of
                                                    true -> 1;
                                                    false -> case (Typ =:= "int") of
                                                        true -> "int";
                                                        false -> case ((Typ =:= "num") orelse (Typ =:= "number")) of
                                                            true -> "num";
                                                            false -> Typ
                                                        end
                                                    end
                                                end
                                            end;
                                            false -> case is_atom(Typ) of
                                                true -> S = string:lowercase(al_str(Typ)),
                                                case (((not (Tpset =:= nil orelse Tpset =:= [])) andalso (not al_null(xa_sb_has_p(S, Tpset)))) orelse
                                                    (al_truthy(AllowAlltp) andalso al_truthy(xa_all_tparams_type_p(S, Stbl, Isstypes)))) of
                                                    true -> 0;
                                                    false -> case (al_truthy(xa_num_prim_name_p(S)) andalso
                                                        ((not al_null(xa_lookup_tdecl_info(S, Stbl, Isstypes))) orelse
                                                            al_truthy(xa_tdecl_any_p(S, Stbl)))) of
                                                        true -> ("struct:" ++ S);
                                                        false -> xa_norm_sym_type(S)
                                                    end
                                                end;
                                                false -> case ((is_list(Typ) andalso Typ =/= []) andalso is_atom(al_car(Typ))) of
                                                    true -> Hs = string:lowercase(al_str(al_car(Typ))),
                                                    Td = xa_lookup_tdecl_info(Hs, Stbl, Isstypes),
                                                    case al_truthy(xa_sym_type_quote_p(Typ)) of
                                                        true -> xa_sym_type_quote_norm(Typ);
                                                        false -> case ((not (Td =:= nil orelse Td =:= [])) andalso (al_nth(1, Td) > 0)) of
                                                            true -> ("struct:" ++ Hs);
                                                            false -> case (Hs =:= "vec") of
                                                                true -> "vec";
                                                                false -> case (Hs =:= "list") of
                                                                    true -> "list";
                                                                    false -> case (Hs =:= "pvec") of
                                                                        true -> "pvec";
                                                                        false -> case (Hs =:= "map") of
                                                                            true -> "map";
                                                                            false -> case (Hs =:= "pair") of
                                                                                true -> "pair";
                                                                                false -> case (Hs =:= "values") of
                                                                                    true -> 0;
                                                                                    false -> case (Hs =:= "fn") of
                                                                                        true -> "fn";
                                                                                        false -> case (Hs =:= "future") of
                                                                                            true -> "future";
                                                                                            false -> case (Hs =:= "pid") of
                                                                                                true -> "pid";
                                                                                                false -> case (Hs =:= "or") of
                                                                                                    true -> xa_norm_or_type_in(al_cdr(Typ), Stbl, Isstypes, Tpset, AllowAlltp);
                                                                                                    false -> case (Hs =:= "tuple") of
                                                                                                        true -> ("tup:" ++ al_str(xa_list_len(al_cdr(Typ))));
                                                                                                        false -> case (Hs =:= "?") of
                                                                                                            true -> xa_norm_opt_type_in(al_nth(1, Typ), Stbl, Isstypes, Tpset, AllowAlltp);
                                                                                                            false -> case ((Hs =:= "struct") andalso al_pairp(al_cdr(Typ)) andalso is_atom(al_nth(1, Typ))) of
                                                                                                                true -> ("struct:" ++ string:lowercase(al_str(al_nth(1, Typ))));
                                                                                                                false -> ("struct:" ++ Hs)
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
                                                        end
                                                    end;
                                                    false -> 0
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

%% Maps a lowercased atomic type symbol to `0` (`any`), `1` (`i64`), a primitive tag, or `"struct:<name>"`.
xa_norm_sym_type(S) ->
    case ((S =:= "any") orelse (S =:= "t") orelse (S =:= "nil")) of
        true -> 0;
        false -> case ((S =:= "i64") orelse (S =:= "fixnum")) of
            true -> 1;
            false -> case (S =:= "int") of
                true -> "int";
                false -> case ((S =:= "num") orelse (S =:= "number")) of
                    true -> "num";
                    false -> case ((S =:= "f64") orelse (S =:= "float")) of
                        true -> "f64";
                        false -> case ((S =:= "bool") orelse (S =:= "boolean")) of
                            true -> "bool";
                            false -> case ((S =:= "str") orelse (S =:= "string")) of
                                true -> "str";
                                false -> case ((S =:= "sym") orelse (S =:= "symbol")) of
                                    true -> "sym";
                                    false -> case (S =:= "slice") of
                                        true -> "slice";
                                        false -> case (S =:= "strbuf") of
                                            true -> "strbuf";
                                            false -> case (S =:= "ext-bytes") of
                                                true -> "ext-bytes";
                                                false -> case (S =:= "mut-bytes") of
                                                    true -> "mut-bytes";
                                                    false -> case ((S =:= "f64-vec") orelse
                                                        (S =:= "i64-vec") orelse
                                                        (S =:= "f32-vec") orelse
                                                        (S =:= "i32-vec") orelse
                                                        (S =:= "u8-vec")) of
                                                        true -> S;
                                                        false -> case ((S =:= "vec") orelse (S =:= "vector")) of
                                                            true -> "vec";
                                                            false -> case (S =:= "pvec") of
                                                                true -> "pvec";
                                                                false -> case (S =:= "map") of
                                                                    true -> "map";
                                                                    false -> case (S =:= "pid") of
                                                                        true -> "pid";
                                                                        false -> case (S =:= "pair") of
                                                                            true -> "pair";
                                                                            false -> case (S =:= "list") of
                                                                                true -> "list";
                                                                                false -> case ((S =:= "fn") orelse (S =:= "function")) of
                                                                                    true -> "fn";
                                                                                    false -> case (S =:= "future") of
                                                                                        true -> "future";
                                                                                        false -> ("struct:" ++ S)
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
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Formats an internal gradual-type tag (`0`, `1`, string, or `(or ...)` / `(opt ...)` descriptor) back into a displayable name for error messages.
xa_typ_name(Typ) ->
    case (Typ =:= 0) of
        true -> "any";
        false -> case (Typ =:= 1) of
            true -> "i64";
            false -> case (Typ =:= "i64b") of
                true -> "int";
                false -> case al_truthy(xa_nt_code_p(Typ)) of
                    true -> xa_nt_code_name(Typ);
                    false -> case is_list(Typ) of
                        true -> case al_truthy(xa_sym_lit_p(Typ)) of
                            true -> xa_sym_disp(Typ);
                            false -> Typ
                        end;
                        false -> case (is_list(Typ) andalso Typ =/= []) of
                            true -> xa_typ_desc_name(Typ);
                            false -> "any"
                        end
                    end
                end
            end
        end
    end.

%% Formats a compound runtime type descriptor (`(or m ...)`, `(or-inf m ...)`, `(opt . inner)`) for diagnostics.
xa_typ_desc_name(Typ) ->
    case ((al_car(Typ) =:= 'or') orelse (al_car(Typ) =:= 'or-inf')) of
        true -> ("(or" ++ (xa_typ_name_join(al_cdr(Typ), "") ++ ")"));
        false -> case (al_car(Typ) =:= opt) of
            true -> ("(? " ++ (xa_typ_name(al_cdr(Typ)) ++ ")"));
            false -> "any"
        end
    end.

%% Appends space-separated displayable names of every union member onto `acc`.
xa_typ_name_join(Xs, Acc) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> Acc;
        false -> xa_typ_name_join(al_cdr(Xs), (Acc ++ (" " ++ xa_typ_name(al_car(Xs)))))
    end.

%% Tests whether an internal gradual type represents a user-defined struct or ADT (`"struct:..."`).
xa_typ_is_struct_p(Tp) ->
    (is_list(Tp) andalso (al_len(Tp) >= 7) andalso (al_sub(Tp, 0, 7) =:= "struct:")).

%% Tests whether an internal gradual type represents a nullable wrapper (`"opt:..."`).
xa_typ_is_opt_p(Tp) ->
    (is_list(Tp) andalso (al_len(Tp) >= 4) andalso (al_sub(Tp, 0, 4) =:= "opt:")).

%% Unwraps an `"opt:..."` internal gradual type to its underlying non-nullable code (`"opt:i64"` -> `1`).
xa_typ_opt_inner(Tp) ->
    S = al_sub(Tp, 4, al_len(Tp)),
    case (S =:= "i64") of
        true -> 1;
        false -> S
    end.

%% Tests whether an internal gradual type represents a fixed-arity tuple (`"tup:..."`).
xa_typ_is_tup_p(Tp) ->
    (is_list(Tp) andalso (al_len(Tp) >= 4) andalso (al_sub(Tp, 0, 4) =:= "tup:")).

%% Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
%% hold one way only; signed 62..64-bit integer literals (`"i64b"`) widen to `i64`, `int`, and `num` (matching
%% the `allowbig` codegen path) without matching non-numeric types or nominal newtypes.
xa_typ_num_widen_ok_p(T1, T2) ->
    case (T2 =:= "num") of
        true -> ((T1 =:= 1) orelse
            (T1 =:= "i64b") orelse
            (T1 =:= "int") orelse
            (T1 =:= "f64") orelse
            (T1 =:= "num"));
        false -> case (T2 =:= "int") of
            true -> ((T1 =:= 1) orelse (T1 =:= "i64b") orelse (T1 =:= "int"));
            false -> case (T2 =:= 1) of
                true -> (T1 =:= "i64b");
                false -> nil
            end
        end
    end.

%% Gradual type compatibility predicate for non-optional base types: `any` matches all, structs/tuples match `vec`, and `list`/`pair` interoperate.
xa_typ_compat_core_p(T1, T2) ->
    case ((T1 =:= 0) orelse (T2 =:= 0)) of
        true -> true;
        false -> case (T1 =:= T2) of
            true -> true;
            false -> case al_truthy(xa_typ_num_widen_ok_p(T1, T2)) of
                true -> true;
                false -> case al_truthy(xa_sym_widen_ok_p(T1, T2)) of
                    true -> true;
                    false -> case (al_truthy(xa_typ_rec_code_p(T1)) orelse al_truthy(xa_typ_rec_code_p(T2))) of
                        true -> case al_truthy(xa_typ_map_like_p(T1)) of true -> xa_typ_map_like_p(T2); false -> nil end;
                        false -> case (al_truthy(xa_typ_is_vecn_p(T1)) orelse al_truthy(xa_typ_is_vecn_p(T2))) of
                            true -> xa_typ_vecn_compat_p(T1, T2);
                            false -> case (al_truthy(xa_typ_is_struct_p(T1)) andalso (T2 =:= "vec")) of
                                true -> true;
                                false -> case (al_truthy(xa_typ_is_tup_p(T1)) andalso (T2 =:= "vec")) of
                                    true -> true;
                                    false -> case ((T1 =:= "vec") andalso al_truthy(xa_typ_is_tup_p(T2))) of
                                        true -> true;
                                        false -> (((T1 =:= "list") andalso (T2 =:= "pair")) orelse ((T1 =:= "pair") andalso (T2 =:= "list")))
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Coarse gradual type compatibility predicate for the legacy mono pass: enforces `"nil"` vs non-nullable
%% types while unwrapping `opt:` so flow-sensitive narrowing is enforced by `xa-gtyp-check-mod-lim`. Closed-union
%% descriptors stay permissive here (one matching member suffices); `xa-gtyp-check-mod-lim` applies the precise rule.
xa_typ_compat_p(T1, T2) ->
    case ((T1 =:= 0) orelse (T2 =:= 0)) of
        true -> true;
        false -> case ((T1 =:= "nil") andalso al_truthy(xa_norm_or_desc_p(T2))) of
            true -> xa_typ_nil_ok_some_p(al_cdr(T2));
            false -> case al_truthy(xa_norm_or_desc_p(T2)) of
                true -> xa_typ_compat_into_some_p(al_cdr(T2), T1);
                false -> case al_truthy(xa_norm_or_desc_p(T1)) of
                    true -> xa_typ_compat_some_p(al_cdr(T1), T2);
                    false -> case ((is_list(T2) andalso T2 =/= []) andalso (al_car(T2) =:= opt)) of
                        true -> case (T1 =:= "nil") of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xa_typ_compat_p(T1, al_cdr(T2))
                        end;
                        false -> case ((is_list(T1) andalso T1 =/= []) andalso (al_car(T1) =:= opt)) of
                            true -> xa_typ_compat_p(al_cdr(T1), T2);
                            false -> case (T1 =:= "nil") of
                                true -> case (T2 =:= "nil") of
                                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                    _ ->
                                        case (T2 =:= "bool") of
                                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                            _ ->
                                                case (T2 =:= "list") of
                                                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                                    _ ->
                                                        xa_typ_is_opt_p(T2)
                                                end
                                        end
                                end;
                                false -> case (T2 =:= "nil") of
                                    true -> nil;
                                    false -> case (T1 =:= T2) of
                                        true -> true;
                                        false -> case (al_truthy(xa_typ_is_opt_p(T1)) orelse al_truthy(xa_typ_is_opt_p(T2))) of
                                            true -> xa_typ_compat_core_p(
                                                case al_truthy(xa_typ_is_opt_p(T1)) of
                                                    true -> xa_typ_opt_inner(T1);
                                                    false -> T1
                                                end,
                                                case al_truthy(xa_typ_is_opt_p(T2)) of
                                                    true -> xa_typ_opt_inner(T2);
                                                    false -> T2
                                                end
                                            );
                                            false -> xa_typ_compat_core_p(T1, T2)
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

%% Looks up a struct's `(field-count . field-types)` entry in `stypes`, adding `"struct:"` prefix if bare.
xa_typ_struct_rec(Sname, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false ->
            St = al_car(al_cdr(Tt)),
            case (St =:= nil orelse St =:= []) of
                true -> nil;
                false ->
                    Hit = xa_sb_get_val(Sname, St),
                    case (not (Hit =:= nil orelse Hit =:= [])) of
                        true -> Hit;
                        false -> case ((al_len(Sname) >= 7) andalso (al_sub(Sname, 0, 7) =:= "struct:")) of
                            true -> nil;
                            false -> xa_sb_get_val(("struct:" ++ string:lowercase(Sname)), St)
                        end
                    end
            end
    end.

%% Looks up an ADT's metadata entry in `stypes`, normalizing bare or `"struct:"` keys to `"data:<name>"`.
xa_typ_data_rec(Dname, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false ->
            St = al_car(al_cdr(Tt)),
            case (St =:= nil orelse St =:= []) of
                true -> nil;
                false ->
                    Low = string:lowercase(Dname),
                    Key = case ((al_len(Low) >= 5) andalso (al_sub(Low, 0, 5) =:= "data:")) of
                        true -> Low;
                        false -> case ((al_len(Low) >= 7) andalso (al_sub(Low, 0, 7) =:= "struct:")) of
                            true -> ("data:" ++ al_sub(Low, 7, al_len(Low)));
                            false -> ("data:" ++ Low)
                        end
                    end,
                    xa_sb_get_val(Key, St)
            end
    end.

%% Returns a struct's field count from `stypes`, or nil for unknown or negative-tagged ADT records.
xa_typ_struct_nf(Sname, Mod) ->
    Rec = xa_typ_struct_rec(Sname, Mod),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> case (al_car(Rec) < 0) of
            true -> nil;
            false -> al_car(Rec)
        end
    end.

%% Verifies a struct has 1–6 fields and all are `f64`, qualifying it for unboxed raw-f64 layout.
xa_typ_all_f64_fields_loop(Ftypes, Cnt) ->
    case (Ftypes =:= nil orelse Ftypes =:= []) of
        true -> ((Cnt > 0) andalso (Cnt =< 6));
        false -> case ((al_car(Ftypes) =:= "f64") orelse
            (al_truthy(xa_nt_code_p(al_car(Ftypes))) andalso (xa_nt_code_cls(al_car(Ftypes)) =:= "f"))) of
            true -> case (Cnt >= 6) of
                true -> nil;
                false -> xa_typ_all_f64_fields_loop(al_cdr(Ftypes), (Cnt + 1))
            end;
            false -> nil
        end
    end.

%% Tests whether a field-type list qualifies for unboxed raw-f64 struct representation (1–6 `f64` fields).
xa_typ_all_f64_fields_p(Ftypes) ->
    xa_typ_all_f64_fields_loop(Ftypes, 0).

%% Checks `" ?typmeta:"` in `stypes` to see if a struct/ADT is generic (generic types stay boxed).
xa_typ_stypes_generic_p(Sname, Stypes) ->
    case (al_null(is_list(Sname)) orelse (Stypes =:= nil orelse Stypes =:= [])) of
        true -> nil;
        false ->
            Base = case ((al_len(Sname) >= 7) andalso (al_sub(Sname, 0, 7) =:= "struct:")) of
                true -> al_sub(Sname, 7, al_len(Sname));
                false -> string:lowercase(Sname)
            end,
            Hit = xa_sb_get_val((" ?typmeta:" ++ Base), Stypes),
            ((not (Hit =:= nil orelse Hit =:= [])) andalso (al_car(Hit) > 0))
    end.

%% Reports whether a named struct/ADT in the module is parameterized, blocking raw unboxed struct lowering.
xa_typ_struct_generic_p(Sname, Mod) ->
    Tt = xa_cmod_typtbl(Mod),
    case (Tt =:= nil orelse Tt =:= []) of
        true -> nil;
        false -> xa_typ_stypes_generic_p(Sname, al_car(al_cdr(Tt)))
    end.

%% Reports whether a non-generic struct uses the unboxed raw-f64 struct representation.
xa_typ_struct_all_f64_p(St, Mod) ->
    case (al_null(is_list(St)) orelse al_truthy(xa_typ_struct_generic_p(St, Mod))) of
        true -> nil;
        false ->
            Rec = xa_typ_struct_rec(St, Mod),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> case (al_car(Rec) < 0) of
                    true -> nil;
                    false -> xa_typ_all_f64_fields_p(al_cdr(Rec))
                end
            end
    end.

%% Verifies a struct has 1–6 fields and all are `i64`, qualifying it for unboxed raw-i64 layout.
xa_typ_all_i64_fields_loop(Ftypes, Cnt) ->
    case (Ftypes =:= nil orelse Ftypes =:= []) of
        true -> ((Cnt > 0) andalso (Cnt =< 6));
        false -> case ((al_car(Ftypes) =:= 1) orelse
            (al_car(Ftypes) =:= "i64") orelse
            (al_truthy(xa_nt_code_p(al_car(Ftypes))) andalso (xa_nt_code_cls(al_car(Ftypes)) =:= "i"))) of
            true -> case (Cnt >= 6) of
                true -> nil;
                false -> xa_typ_all_i64_fields_loop(al_cdr(Ftypes), (Cnt + 1))
            end;
            false -> nil
        end
    end.

%% Tests whether a field-type list qualifies for unboxed raw-i64 struct representation (1–6 `i64` fields).
xa_typ_all_i64_fields_p(Ftypes) ->
    xa_typ_all_i64_fields_loop(Ftypes, 0).

%% Reports whether a non-generic struct uses the unboxed raw-i64 struct representation.
xa_typ_struct_all_i64_p(St, Mod) ->
    case (al_null(is_list(St)) orelse al_truthy(xa_typ_struct_generic_p(St, Mod))) of
        true -> nil;
        false ->
            Rec = xa_typ_struct_rec(St, Mod),
            case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> case (al_car(Rec) < 0) of
                    true -> nil;
                    false -> xa_typ_all_i64_fields_p(al_cdr(Rec))
                end
            end
    end.

%% Builtin gradual-type return table partition for tagged-fixnum (`1`) returning primitives by arity.
xa_typ_builtin_ret_fix(Hname, Argc) ->
    case (Argc =:= 0) of
        true -> case ((Hname =:= "ffi-null-ptr") orelse (Hname =:= "sys-wall-seconds")) of
            true -> 1;
            false -> 0
        end;
        false -> case (Argc =:= 1) of
            true -> case al_truthy(xa_str_in(
                Hname,
                ["fx-", "string-length", "char-code", "length", "vec-len", "len", "map-len", "pvec-len", "slice-len", "f64-vec-len", "i64-vec-len", "f32-vec-len", "i32-vec-len", "u8-vec-len", "u8-vec-sum", "strbuf-len", "ffi-alloc-buf", "ffi-secret-alloc", "ffi-handle-new", "ffi-handle-poison", "ffi-handle-free", "ffi-handle-valid-p", "ext-bytes-len", "mut-bytes-len", "i64-popcnt", "i64-ctz", "i64-clz"]
            )) of
                true -> 1;
                false -> 0
            end;
            false -> case (Argc =:= 2) of
                true -> case (al_truthy(xa_word_pure2_p(Hname)) orelse
                    al_truthy(xa_str_in(
                        Hname,
                        ["fx-", "fx+", "fx*", "fx/", "fxmod", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "char-code-at", "byte", "bytes-skip-ws", "bytes-scan-atom", "bytes-find-html-special", "slice-ref", "i32-vec-ref", "u8-vec-ref", "i64-vec-count-distinct-sel", "ffi-ptr-add", "ffi-read-i64", "ffi-read-i64-fx", "ffi-read-i32", "ffi-read-u32", "ffi-read-u32-be", "ffi-read-u8", "ffi-crc32c", "ffi-zeroize!", "ffi-handle-set", "ffi-handle-put", "ext-bytes-u8-at", "ext-bytes-u16-at", "ext-bytes-u32-at", "mut-bytes-u8-at", "mut-bytes-u16-at", "mut-bytes-u32-at"]
                    ))) of
                    true -> 1;
                    false -> 0
                end;
                false -> case (Argc =:= 3) of
                    true -> case al_truthy(xa_str_in(
                        Hname,
                        ["string-find", "bytes-find-byte", "bytes-crc32c", "u8-vec-find", "ffi-write-bytes", "adler32-combine", "bytes-find-json-special", "bytes-skip-json-ws", "ffi-find-json-special", "ffi-skip-json-ws", "sys-fd-read-ptr", "sys-fd-read-exact-ptr", "sys-fd-write-ptr", "ffi-memcpy", "ffi-memset", "ffi-write-f64-vec", "ffi-write-i64-vec", "ffi-write-i32-vec"]
                    )) of
                        true -> 1;
                        false -> 0
                    end;
                    false -> case (Argc =:= 4) of
                        true -> case al_truthy(xa_str_in(
                            Hname,
                            ["bytes-find-byte-in", "sys-fd-write-bytes", "crc32c-u8-vec", "crc32c-str", "crc32-ieee-u8-vec", "crc32-ieee-str", "adler32-update", "ffi-write-leb128", "ffi-write-zigzag", "ffi-write-i64-dec", "ffi-find-byte", "ext-bytes-crc32c", "ext-bytes-cmp-str-range"]
                        )) of
                            true -> 1;
                            false -> 0
                        end;
                        false -> case ((Argc =:= 5) andalso
                            al_truthy(xa_str_in(
                                Hname,
                                ["ffi-copy-at", "ffi-parse-i64-to", "ffi-parse-f64-to", "ffi-read-leb128-to", "ffi-read-zigzag-to", "ffi-read-zigzag-array", "ffi-write-zigzag-from", "ffi-write-zigzag-array"]
                            ))) of
                            true -> 1;
                            false -> case ((Argc =:= 6) andalso (Hname =:= "ffi-scan-copy-json-str")) of
                                true -> 1;
                                false -> 0
                            end
                        end
                    end
                end
            end
        end
    end.

%% Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity.
xa_typ_builtin_ret_bool(Hname, Argc) ->
    case ((Argc =:= 3) andalso
        al_truthy(xa_str_in(Hname, ["bytes-span-eq", "ffi-span-eq", "ext-bytes-eq-str-at"]))) of
        true -> "bool";
        false -> case ((Argc =:= 5) andalso al_truthy(xa_str_in(Hname, ["ffi-memeq", "ext-bytes-f32-certify-slab"]))) of
            true -> "bool";
            false -> case (Argc =:= 1) of
                true -> case al_truthy(xa_str_in(
                    Hname,
                    ["null", "not", "pairp", "numberp", "integerp", "fixnump", "stringp", "symbolp", "vecp", "pvecp", "mapp", "pidp", "slicep", "f64p", "i64-vecp", "f64-vecp", "f32-vecp", "i32-vecp", "u8-vecp", "strbufp", "ext-bytes-p", "mut-bytes-p", "functionp", "futurep", "unix-close", "ffi-ptr-null?", "shm-ring-close", "secret-slot-live-p"]
                )) of
                    true -> "bool";
                    false -> 0
                end;
                false -> case (Argc =:= 2) of
                    true -> case al_truthy(xa_str_in(
                        Hname,
                        ["eq", "equal", "map-has", "has", "slice-eq", "ext-bytes-eq", "unix-write", "fx<", "fx>", "fx<=", "fx>=", "fx=", "f64<", "f64>", "f64=", "<", ">", "<=", ">=", "="]
                    )) of
                        true -> "bool";
                        false -> 0
                    end;
                    false -> case ((Argc =:= 5) andalso (Hname =:= "u8-vec-eq-range")) of
                        true -> "bool";
                        false -> 0
                    end
                end
            end
        end
    end.

%% Builtin gradual-type return table partition for string (`"str"`) primitives by arity.
xa_typ_builtin_ret_str(Hname, Argc) ->
    case al_truthy(xa_str_in(Hname, ["string-append", "cat"])) of
        true -> "str";
        false -> case (Argc =:= 1) of
            true -> case al_truthy(xa_str_in(
                Hname,
                ["string-downcase", "number-to-string", "sha256", "symbol-to-string", "slice-to-string", "f64->str", "bytes-concat", "str", "mmap-file", "strbuf-to-str"]
            )) of
                true -> "str";
                false -> 0
            end;
            false -> case (Argc =:= 2) of
                true -> case al_truthy(xa_str_in(Hname, ["hmac-sha256", "string-ref", "ffi-read-str"])) of
                    true -> "str";
                    false -> 0
                end;
                false -> case (Argc =:= 3) of
                    true -> case al_truthy(xa_str_in(Hname, ["substring", "sub", "bytes-from-tvec", "ext-bytes-to-str"])) of
                        true -> "str";
                        false -> 0
                    end;
                    false -> 0
                end
            end
        end
    end.

%% Infers the gradual return type of a builtin call at a given arity across scalar, typed-vec, map, slice, and pid ops.
xa_typ_builtin_ret(Hname, Argc) ->
    Fx = xa_typ_builtin_ret_fix(Hname, Argc),
    case (not (Fx =:= 0)) of
        true -> Fx;
        false ->
            Bl = xa_typ_builtin_ret_bool(Hname, Argc),
            case (not (Bl =:= 0)) of
                true -> Bl;
                false ->
                    Sr = xa_typ_builtin_ret_str(Hname, Argc),
                    case (not (Sr =:= 0)) of
                        true -> Sr;
                        false -> case (((Argc =:= 2) andalso
                                al_truthy(xa_str_in(Hname, ["ffi-read-u64-be", "ext-bytes-i64-at", "ext-bytes-u64-at", "mut-bytes-i64-at"]))) orelse
                            ((Argc =:= 3) andalso (Hname =:= "ffi-xxh64"))) of
                            true -> "int";
                            false -> case (((Argc =:= 1) andalso al_truthy(xa_str_in(Hname, ["ext-bytes-from-str", "ffi-ext-bytes-wrap"]))) orelse
                                ((Argc =:= 3) andalso (Hname =:= "ext-bytes-slice"))) of
                                true -> "ext-bytes";
                                false -> case (((Argc =:= 3) andalso
                                        al_truthy(xa_str_in(
                                            Hname,
                                            ["mut-bytes-set-u8!", "mut-bytes-set-u16!", "mut-bytes-set-u32!", "mut-bytes-set-i64!"]
                                        ))) orelse
                                    ((Argc =:= 4) andalso (Hname =:= "mut-bytes-fill!")) orelse
                                    ((Argc =:= 5) andalso (Hname =:= "mut-bytes-copy-from!")) orelse
                                    ((Argc =:= 6) andalso (Hname =:= "mut-bytes-swizzle4!")) orelse
                                    ((Argc =:= 9) andalso
                                        al_truthy(xa_str_in(
                                            Hname,
                                            ["mut-bytes-color-conv!", "mut-bytes-png-unfilter-row!", "mut-bytes-yuv420-to-rgba!"]
                                        )))) of
                                    true -> "mut-bytes";
                                    false -> case (((Argc =:= 1) andalso al_truthy(xa_str_in(Hname, ["strbuf-new", "strbuf-clear!"]))) orelse
                                        al_truthy(xa_strbuf_update_p(Hname, Argc))) of
                                        true -> "strbuf";
                                        false -> case (((Argc =:= 1) andalso
                                                al_truthy(xa_str_in(
                                                    Hname,
                                                    ["f64", "f64sqrt", "f64-floor", "f64-ceil", "f64-trunc", "f64-vec-sum", "f32-vec-sum"]
                                                ))) orelse
                                            ((Argc =:= 2) andalso
                                                al_truthy(xa_str_in(
                                                    Hname,
                                                    ["f64+", "f64-", "f64*", "f64/", "f64-vec-ref", "f64-vec-dot", "f32-vec-ref", "f32-vec-dot", "ffi-read-f64", "ffi-read-f32"]
                                                ))) orelse
                                            ((Argc =:= 3) andalso al_truthy(xa_str_in(Hname, ["ffi-f64-dot-ptr", "f64-vec-dot-sel"]))) orelse
                                            ((Argc =:= 4) andalso
                                                al_truthy(xa_str_in(Hname, ["f64-vec-mask-dot", "ext-bytes-f32-dot-at", "ext-bytes-f32-l2-at"]))) orelse
                                            ((Argc =:= 5) andalso (Hname =:= "f32-vec-dot-at"))) of
                                            true -> "f64";
                                            false -> case (((Argc =:= 1) andalso (Hname =:= "f64-vec-from-list")) orelse
                                                ((Argc =:= 2) andalso
                                                    al_truthy(xa_str_in(Hname, ["f64-vec-add", "f64-vec-mul", "f64-vec-scale"]))) orelse
                                                ((Argc =:= 2) andalso (Hname =:= "ffi-read-f64-vec")) orelse
                                                ((Argc =:= 3) andalso
                                                    al_truthy(xa_str_in(
                                                        Hname,
                                                        ["f64-vec-axpy", "f64-vec-set", "f64-vec-mul-add1", "ffi-read-f64-vec-into!", "fd-mmap-read-f64-vec", "bytes-to-f64-vec"]
                                                    ))) orelse
                                                ((Argc =:= 5) andalso (Hname =:= "f64-vec-scatter-add")) orelse
                                                ((Argc =:= 8) andalso (Hname =:= "f32-vec-dot-batch")) orelse
                                                ((Argc =:= 9) andalso (Hname =:= "ext-bytes-f32-dot-batch")) orelse
                                                ((Argc =:= 7) andalso al_truthy(xa_str_in(Hname, ["f32-vec-dot-rows", "f64-beam-merge"]))) orelse
                                                ((Argc =:= 10) andalso al_truthy(xa_str_in(Hname, ["f32-beam-step", "f32-beam-search"]))) orelse
                                                ((Argc =:= 6) andalso al_truthy(xa_str_in(Hname, ["u8-vec-hamming-rows", "u8-vec-adc-rows"]))) orelse
                                                ((Argc =:= 4) andalso
                                                    al_truthy(xa_str_in(Hname, ["f64-beam-reset", "ext-bytes-f32-beam-search"]))) orelse
                                                ((Argc =:= 2) andalso (Hname =:= "f64-beam-pop")) orelse
                                                ((Argc =:= 3) andalso (Hname =:= "f64-beam-sort"))) of
                                                true -> "f64-vec";
                                                false -> case (((Argc =:= 1) andalso (Hname =:= "f32-vec-from-list")) orelse
                                                    ((Argc =:= 2) andalso
                                                        al_truthy(xa_str_in(Hname, ["f32-vec-make", "f32-vec-add", "f32-vec-scale"]))) orelse
                                                    ((Argc =:= 3) andalso
                                                        al_truthy(xa_str_in(Hname, ["f32-vec-set", "fd-mmap-read-f32-vec", "bytes-to-f32-vec"])))) of
                                                    true -> "f32-vec";
                                                    false -> case (((Argc =:= 2) andalso (Hname =:= "i64-vec-make")) orelse
                                                        ((Argc =:= 1) andalso (Hname =:= "i64-vec-from-list")) orelse
                                                        ((Argc =:= 2) andalso (Hname =:= "ffi-read-i64-vec")) orelse
                                                        ((Argc =:= 3) andalso
                                                            al_truthy(xa_str_in(Hname, ["i64-vec-set", "fd-mmap-read-i64-vec", "bytes-to-i64-vec"]))) orelse
                                                        ((Argc =:= 4) andalso
                                                            al_truthy(xa_str_in(Hname, ["i32-vec-hist", "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc"]))) orelse
                                                        ((Argc =:= 7) andalso (Hname =:= "i64-vec-jpeg-fdct8x8"))) of
                                                        true -> "i64-vec";
                                                        false -> case (((Argc =:= 1) andalso (Hname =:= "i32-vec-from-list")) orelse
                                                            ((Argc =:= 2) andalso
                                                                al_truthy(xa_str_in(Hname, ["i32-vec-make", "i32-vec-add", "ffi-read-i32-vec"]))) orelse
                                                            ((Argc =:= 3) andalso
                                                                al_truthy(xa_str_in(
                                                                    Hname,
                                                                    ["i32-vec-set", "ffi-read-i32-vec-into!", "fd-mmap-read-i32-vec", "bytes-to-i32-vec"]
                                                                ))) orelse
                                                            ((Argc =:= 4) andalso (Hname =:= "i32-vec-filter-sel")) orelse
                                                            ((Argc =:= 5) andalso
                                                                al_truthy(xa_str_in(Hname, ["i32-vec-filter-range", "f64-vec-filter-sel", "i32-vec-jpeg-idct8x8"]))) orelse
                                                            ((Argc =:= 6) andalso (Hname =:= "i32-vec-vp8l-xform")) orelse
                                                            ((Argc =:= 7) andalso
                                                                al_truthy(xa_str_in(Hname, ["i32-vec-pack-cond", "i32-vec-argon2-fill-block"]))) orelse
                                                            ((Argc =:= 8) andalso (Hname =:= "u8-vec-resample-h")) orelse
                                                            ((Argc =:= 10) andalso (Hname =:= "f32-vec-rng-select"))) of
                                                            true -> "i32-vec";
                                                            false -> case (((Argc =:= 1) andalso (Hname =:= "u8-vec-from-list")) orelse
                                                                ((Argc =:= 2) andalso
                                                                    al_truthy(xa_str_in(Hname, ["u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes"]))) orelse
                                                                ((Argc =:= 3) andalso
                                                                    al_truthy(xa_str_in(
                                                                        Hname,
                                                                        ["u8-vec-set", "u8-vec-set-u16", "u8-vec-set-u32", "u8-vec-set-u56", "ffi-read-bytes-into!", "fd-mmap-read-u8"]
                                                                    ))) orelse
                                                                ((Argc =:= 4) andalso (Hname =:= "u8-vec-fill")) orelse
                                                                ((Argc =:= 5) andalso
                                                                    al_truthy(xa_str_in(Hname, ["i32-vec-mask-range", "u8-vec-copy-str-2d", "u8-vec-copy"]))) orelse
                                                                ((Argc =:= 6) andalso
                                                                    al_truthy(xa_str_in(Hname, ["f64-vec-mask-filter", "u8-vec-lut256", "u8-vec-swizzle4", "u8-vec-vp8-lpf"]))) orelse
                                                                ((Argc =:= 7) andalso al_truthy(xa_str_in(Hname, ["u8-vec-deinterleave", "u8-vec-interleave"]))) orelse
                                                                ((Argc =:= 8) andalso
                                                                    al_truthy(xa_str_in(Hname, ["u8-vec-blit-2d", "u8-vec-byte-op", "u8-vec-macc-u8", "u8-vec-resample-v16"]))) orelse
                                                                ((Argc =:= 9) andalso (Hname =:= "u8-vec-png-unfilter-row"))) of
                                                                true -> "u8-vec";
                                                                false -> case ((Argc =:= 2) andalso (Hname =:= "ffi-read-cstr")) of
                                                                    true -> "opt:str";
                                                                    false -> case ((Argc =:= 1) andalso
                                                                        al_truthy(xa_str_in(Hname, ["string-to-symbol", "slice-to-symbol", "sym"]))) of
                                                                        true -> "sym";
                                                                        false -> case ((Argc =:= 3) andalso (Hname =:= "slice")) of
                                                                            true -> "slice";
                                                                            false -> case (((Argc =:= 0) andalso (Hname =:= "make-map")) orelse
                                                                                ((Argc =:= 1) andalso (Hname =:= "map-from-pairs")) orelse
                                                                                ((Argc =:= 2) andalso al_truthy(xa_str_in(Hname, ["map-del", "del", "map-merge"]))) orelse
                                                                                ((Argc =:= 3) andalso (Hname =:= "map-put"))) of
                                                                                true -> "map";
                                                                                false -> case (((Argc =:= 0) andalso (Hname =:= "pvec-empty")) orelse
                                                                                    ((Argc =:= 2) andalso (Hname =:= "pvec-push")) orelse
                                                                                    ((Argc =:= 3) andalso (Hname =:= "pvec-set"))) of
                                                                                    true -> "pvec";
                                                                                    false -> case (al_truthy(xa_str_in(
                                                                                            Hname,
                                                                                            ["vec", "__xa_par_vec", "xa-jit-sandbox", "xa-jit-sandbox-stats", "xa-jit-sandbox-isolated"]
                                                                                        )) orelse
                                                                                        ((Argc =:= 1) andalso (Hname =:= "try-parse-lisp")) orelse
                                                                                        ((Argc =:= 2) andalso (Hname =:= "pmap-vec")) orelse
                                                                                        ((Argc =:= 1) andalso (Hname =:= "__xa_par_run")) orelse
                                                                                        ((Argc =:= 3) andalso (Hname =:= "vec-set"))) of
                                                                                        true -> "vec";
                                                                                        false -> case (((Argc =:= 0) andalso (Hname =:= "self")) orelse
                                                                                            ((Argc =:= 2) andalso al_truthy(xa_str_in(Hname, ["spawn", "make-pid"])))) of
                                                                                            true -> "pid";
                                                                                            false -> xa_word_ret_type(Hname, Argc)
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

