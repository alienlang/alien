% [Alien pure view (erlang) | 71 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xal_t18c_xao8_p/1, xal_t18c_xao8_sec_names/0, xal_t18c_obj_bexp/1, xal_t18c_obj_bchk/1, xal_t18c_bor_bin_ok_p/3, xal_t18c_bor_secs_ok/2, xal_t18c_sum_bor/1, xal_t18c_bor_key/1, xal_t18c_merge_bor_loop/4, xal_t18c_merge_bor/2, xal_t18c_del_bor/2, xal_t18c_bor_of/2, xal_t18c_bor_tok_p/1, xal_t18c_scan_bor_bit/5, xal_t18c_mod_bor/4, xal_t18c_comdat_bor_agree_p/3, xal_t18c_all_bexp/2, xal_t18c_chk_bchk/4, xal_t18c_rel_fns/4, xal_t18c_verify_bor_loop/2, xal_verify_borrow_links/1, xal_t18c_st_obj/4, xal_t18c_st_wire/1, xal_st_t18c_obj_checks/0, xal_t18c_st_p60_src/2, xal_st_t18c_sig_checks/0, xal_st_t18c_borrow_checks/0, xal_st_t18c_xif/1, xal_t18_feat_marker_p/1, xal_t18_cap_base_p/1, xal_t18_fbip_base_p/1, xal_t18_cap_str_p/1, xal_t18_eff_var_str_p/1, xal_t18_eff_vars_p/1, xal_t18_variance_p/1, xal_t18_variances_p/1, xal_t18_str_lt_at/5, xal_t18_str_lt_p/2, xal_t18_eff_kw_p/1, xal_t18_trait_eff_p/1, xal_t18_method_eff_ok_p/2, xal_t18_method_effs_p/2, xal_t18_ivar_entry_p/1, xal_t18_eff_norm_list_p/3, xal_t18_eff_arg_p/2, xal_t18_eff_args_p/2, xal_t18_collect_det/3, xal_t18_cons_effs_p/3, xal_t18_cons_args_p/5, xal_t18_cons_list_p/4, xal_t18_all_det_p/2, xal_t18_impl_eff_p/2, xal_t18_meta_needs_marker_p/1, xal_t18_metas_need_marker_p/1, xal_t18_iface_meta_ok_p/1, xal_t18_eff_list_sym_p/1, xal_t18_hdr_eff_list_p/1, xal_t18_hdr_entry_args_p/1, xal_t18_dyn_head_p/1, xal_t18_trait_sym_p/1, xal_t18_dyn_eff_sym_p/2, xal_t18_dyn_eff_list_p/2, xal_t18_dyn_eff_arg_p/1, xal_t18_dyn_assoc_p/1, xal_t18_dyn_items_p/3, xal_t18_dyn_type_p/1, xal_t18_dyn_push_items/2, xal_t18_dyn_push_types/2, xal_t18_st_meta/0, xal_t18_st_iface/0, xal_run_self_test_t18/0]).

%% True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header).
% -spec xal_t18c_xao8_p(string()) -> boolean().
xal_t18c_xao8_p(Raw) ->
    case (al_len(Raw) >= 100) of true -> string_eq_at(Raw, 0, "XAO8"); false -> nil end.

%% XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections.
% -spec xal_t18c_xao8_sec_names() -> list(string()).
xal_t18c_xao8_sec_names() ->
    [
        "obj_id",
        "init_sym",
        "text",
        "gdata",
        "mdata",
        "cdata",
        "text_defs",
        "gdata_defs",
        "mdata_defs",
        "cdata_defs",
        "text_rel32",
        "cdata_rel64",
        "rel_syms",
        "exports",
        "xclo_defs",
        "uexp",
        "uchk",
        "cexp",
        "cchk",
        "btbl",
        "bexp",
        "bchk"
    ].

%% Packed `UNIQ_BORROW` map of a decoded object (slot 25), empty for an XAO7 object or an older vector.
% -spec xal_t18c_obj_bexp(list()) -> string().
xal_t18c_obj_bexp(Obj) ->
    case (al_len(Obj) > 25) of
        true -> al_at(Obj, 25);
        false -> ""
    end.

%% Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector.
% -spec xal_t18c_obj_bchk(list()) -> string().
xal_t18c_obj_bchk(Obj) ->
    case (al_len(Obj) > 26) of
        true -> al_at(Obj, 26);
        false -> ""
    end.

%% True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits.
% -spec xal_t18c_bor_bin_ok_p(string(), integer(), integer()) -> boolean().
xal_t18c_bor_bin_ok_p(Bin, Pos, End) ->
    case (Pos >= End) of
        true -> (Pos =:= End);
        false -> case (al_wrap((Pos + 4)) > End) of
            true -> nil;
            false -> Slen = bytes_u32_at(Bin, Pos),
            case ((Slen > 268435456) orelse (Slen > al_wrap((End - al_wrap((Pos + 4)))))) of
                true -> nil;
                false ->
                    Vpos = al_wrap((al_wrap((Pos + 4)) + Slen)),
                    Npos = al_wrap((Vpos + 8)),
                    case (Npos =< End) of
                        true ->
                            case (bytes_u32_at(Bin, al_wrap((Vpos + 4))) < 268435456) of
                                true ->
                                    xal_t18c_bor_bin_ok_p(Bin, Npos, End);
                                false -> nil
                            end;
                        false -> nil
                    end
            end
        end
    end.

%% Validates both XAO8 borrow sections given the section start offsets `pv` of the decoder.
% -spec xal_t18c_bor_secs_ok(string(), list()) -> boolean().
xal_t18c_bor_secs_ok(Raw, Pv) ->
    case al_truthy(xal_t18c_bor_bin_ok_p(Raw, al_at(Pv, 20), al_at(Pv, 21))) of
        true ->
            xal_t18c_bor_bin_ok_p(Raw, al_at(Pv, 21), al_at(Pv, 22));
        false -> nil
    end.

%% Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary.
% -spec xal_t18c_sum_bor(list()) -> string().
xal_t18c_sum_bor(Sum) ->
    case (al_len(Sum) > 11) of
        true -> al_at(Sum, 11);
        false -> ""
    end.

%% Reserved capability-map key carrying function `nm`'s borrow mask on the extern channel (no symbol starts with a
%% space, so the key never collides with a capability entry).
% -spec xal_t18c_bor_key(string()) -> string().
xal_t18c_bor_key(Nm) ->
    (" ?b " ++ Nm).

%% Folds one unit's packed borrow masks into the capability map under the reserved borrow keys.
% -spec xal_t18c_merge_bor_loop(string(), integer(), integer(), xal_intmap()) -> xal_intmap().
xal_t18c_merge_bor_loop(Bin, Pos, N, Cmap) ->
    case (Pos >= N) of
        true -> Cmap;
        false ->
            {values, Nm, P1} = xal_read_str_at(Bin, Pos),
            xal_t18c_merge_bor_loop(
                Bin,
                al_wrap((P1 + 8)),
                N,
                al_put(Cmap, xal_t18c_bor_key(Nm), xal_read_u64_at(Bin, P1))
            )
    end.

%% Folds a unit's packed borrow masks into the extern channel's capability map.
% -spec xal_t18c_merge_bor(string(), xal_intmap()) -> xal_intmap().
xal_t18c_merge_bor(Bin, Cmap) ->
    case (al_len(Bin) =:= 0) of
        true -> Cmap;
        false -> xal_t18c_merge_bor_loop(Bin, 0, al_len(Bin), Cmap)
    end.

%% Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion).
% -spec xal_t18c_del_bor(xal_intmap(), string()) -> xal_intmap().
xal_t18c_del_bor(Cmap, Nm) ->
    K = xal_t18c_bor_key(Nm),
    case maps:is_key(K, Cmap) of
        true -> maps:remove(K, Cmap);
        false -> Cmap
    end.

%% Borrow mask the extern channel publishes for `sym`, or 0.
% -spec xal_t18c_bor_of(xal_intmap(), string()) -> integer().
xal_t18c_bor_of(Cmap, Sym) ->
    B = al_map_get_or(Cmap, xal_t18c_bor_key(Sym), 0),
    case (B > 0) of
        true -> B;
        false -> 0
    end.

%% True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker.
% -spec xal_t18c_bor_tok_p(string()) -> boolean().
xal_t18c_bor_tok_p(Tok) ->
    ((Tok =:= "&vec") orelse
        (Tok =:= "&map") orelse
        (Tok =:= "&record") orelse
        (Tok =:= "&strbuf") orelse
        (Tok =:= "&i64-vec") orelse
        (Tok =:= "&f64-vec") orelse
        (Tok =:= "&f32-vec") orelse
        (Tok =:= "&i32-vec") orelse
        (Tok =:= "&u8-vec")).

%% Signature-scanner step for the current parameter list: sets bit `pc - 1` of the definition's borrow mask (scanner
%% state slot 14) for a bare borrow type `(x &strbuf)` (relative depth 3, second token) or a borrow application head
%% `(x (&vec T))` (relative depth 4), mirroring the `!` detection; returns the new slot-14 mask.
% -spec xal_t18c_scan_bor_bit(list(), integer(), integer(), boolean(), string()) -> integer().
xal_t18c_scan_bor_bit(Mst, Rdepth, Pc, IsSym, Tok) ->
    Bm0 = al_at(Mst, 14),
    K = al_wrap((Pc - 1)),
    Ptok = al_at(Mst, 8),
    Hit = case al_truthy(IsSym) of
        true ->
            case (K >= 0) of
                true ->
                    case (K < 60) of
                        true ->
                            case al_truthy(xal_t18c_bor_tok_p(Tok)) of
                                true ->
                                    (((Rdepth =:= 3) andalso (Ptok =:= 1)) orelse ((Rdepth =:= 4) andalso (Ptok =:= 2)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    case (al_truthy(Hit) andalso ((Bm0 band al_wrap((1 bsl (K band 63)))) =:= 0)) of
        true -> (Bm0 bor al_wrap((1 bsl (K band 63))));
        false -> Bm0
    end.

%% Adds the borrow masks of a closing `(module ...)` block's exported definitions (qualified `<mod>/<name>`) to the
%% unit's exported borrow map; `mdefs` holds `(vec kind name arity umask cmask bmask)` entries.
% -spec xal_t18c_mod_bor(string(), xal_strset(), list(), xal_intmap()) -> xal_intmap().
xal_t18c_mod_bor(CurMod, Mexp, Mdefs, Bmap) ->
    case (Mdefs =:= nil orelse Mdefs =:= []) of
        true -> Bmap;
        false ->
            Ent = al_car(Mdefs),
            Raw = al_at(Ent, 1),
            Bm = case (al_len(Ent) > 5) of
                true -> al_at(Ent, 5);
                false -> 0
            end,
            IsExp = (maps:is_key(Raw, Mexp) orelse maps:is_key("*", Mexp) orelse maps:is_key(":all", Mexp)),
            xal_t18c_mod_bor(
                CurMod,
                Mexp,
                al_cdr(Mdefs),
                case ((al_at(Ent, 0) =:= 1) andalso al_truthy(IsExp) andalso (Bm > 0)) of
                    true -> al_put(Bmap, (CurMod ++ "/" ++ Raw), Bm);
                    false -> Bmap
                end
            )
    end.

%% Two definers of one COMDAT symbol must publish the same borrow mask for its function `fn`.
% -spec xal_t18c_comdat_bor_agree_p(string(), list(), list()) -> boolean().
xal_t18c_comdat_bor_agree_p(Fn, A, B) ->
    (maps:get(Fn, xal_unpack_u64_map(xal_t18c_obj_bexp(A)), nil) =:= maps:get(Fn, xal_unpack_u64_map(xal_t18c_obj_bexp(B)), nil)).

%% Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`).
% -spec xal_t18c_all_bexp(list(xal_idxobjpair()), xal_intmap()) -> xal_intmap().
xal_t18c_all_bexp(Iobjs, Mp) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> Mp;
        false ->
            Be = xal_t18c_obj_bexp(al_cdr(al_car(Iobjs))),
            xal_t18c_all_bexp(
                al_cdr(Iobjs),
                case (al_len(Be) =:= 0) of
                    true -> Mp;
                    false -> xal_unpack_u64_map_loop(Be, 0, al_len(Be), Mp)
                end
            )
    end.

%% Checks one caller's checked borrow masks for the functions it calls directly (`refs`): every bit must be published by
%% the callee, else the caller lent a `!T` value to a parameter that may now consume or retain it. A checked name the
%% caller never calls (a constrained generic its own Pass B instantiated, an interface stub it only imported) owns no
%% cross-unit call to protect, exactly as `xal-check-obj-uniq-rels` only checks relocated callees.
% -spec xal_t18c_chk_bchk(list(string()), xal_intmap(), xal_intmap(), xal_intmap()) -> any().
xal_t18c_chk_bchk(Ks, Bchk, AllBexp, Refs) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false ->
            Fn = al_car(Ks),
            Want = maps:get(Fn, Bchk, nil),
            Have = al_map_get_or(AllBexp, Fn, 0),
            case ((Want > 0) andalso maps:is_key(Fn, Refs) andalso (not ((Want band Have) =:= Want))) of
                true -> ("Link error: cross-unit &borrow contract mismatch for " ++ Fn);
                false -> xal_t18c_chk_bchk(al_cdr(Ks), Bchk, AllBexp, Refs)
            end
    end.

%% Set of function names an object's external relocations call (`xfn:` / `xa_fn_` symbols, with and without a `$u`
%% unchecked-entry suffix), read from its packed rel-syms table.
% -spec xal_t18c_rel_fns(string(), integer(), integer(), xal_intmap()) -> xal_intmap().
xal_t18c_rel_fns(Rbin, Pos, N, Acc) ->
    case (Pos >= N) of
        true -> Acc;
        false ->
            {values, Sym, Npos} = xal_read_str_at(Rbin, Pos),
            Pr = xal_parse_rel_sym(Sym),
            xal_t18c_rel_fns(
                Rbin,
                Npos,
                N,
                case (al_truthy(Pr) andalso (al_at(Pr, 0) =:= fn)) of
                    true ->
                        A1 = al_put(Acc, al_at(Pr, 1), 1),
                        case al_truthy(al_at(Pr, 2)) of
                            true -> al_put(A1, al_at(Pr, 2), 1);
                            false -> A1
                        end;
                    false -> Acc
                end
            )
    end.

%% Verifies every object's `UNIQ_BORROW_CHECKED` map against the published borrow masks.
% -spec xal_t18c_verify_bor_loop(list(xal_idxobjpair()), xal_intmap()) -> any().
xal_t18c_verify_bor_loop(Iobjs, AllBexp) ->
    case (Iobjs =:= nil orelse Iobjs =:= []) of
        true -> nil;
        false ->
            Obj = al_cdr(al_car(Iobjs)),
            Bchk = xal_unpack_u64_map(xal_t18c_obj_bchk(Obj)),
            Err = case (al_len(Bchk) =:= 0) of
                true -> nil;
                false ->
                    xal_t18c_chk_bchk(
                        maps:keys(Bchk),
                        Bchk,
                        AllBexp,
                        xal_t18c_rel_fns(al_at(Obj, 13), 0, al_len(al_at(Obj, 13)), #{})
                    )
            end,
            case al_truthy(Err) of
                true -> Err;
                false -> xal_t18c_verify_bor_loop(al_cdr(Iobjs), AllBexp)
            end
    end.

%% Link-time borrow contract check, run next to `xal-verify-uniq-links`: iterates every caller's checked borrow map
%% unconditionally (also when no unit publishes any borrow mask). Returns an error string or nil.
% -spec xal_verify_borrow_links(list(xal_idxobjpair())) -> any().
xal_verify_borrow_links(Iobjs) ->
    xal_t18c_verify_bor_loop(Iobjs, xal_t18c_all_bexp(Iobjs, #{})).

%% XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
%% metadata `meta` lines before END.
% -spec xal_t18c_st_obj(string(), string(), string(), string()) -> string().
xal_t18c_st_obj(Id, Fn, Callee, Meta) ->
    bytes_concat(
        [
            "XAO1 ",
            Id,
            "\nINIT NONE\n",
            case (al_len(Callee) =:= 0) of
                true -> "TEXT_LEN 1\nTEXT_HEX c3\n";
                false -> "TEXT_LEN 5\nTEXT_HEX e800000000\n"
            end,
            "TEXT_DEF xfn:",
            Fn,
            " 0\n",
            case (al_len(Callee) =:= 0) of
                true -> "";
                false -> ("TEXT_REL32 1 xfn:" ++ Callee ++ "\n")
            end,
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \n",
            Meta,
            "END\n"
        ]
    ).

%% Parses and re-encodes a self-test object through the binary wire format: (vec obj wire-bytes) or an error string.
% -spec xal_t18c_st_wire(string()) -> any().
xal_t18c_st_wire(Text) ->
    {values, O, E} = xal_parse_xao1(Text),
    case al_truthy(E) of
        true -> ("Self-test failed: t18c XAO1 parse: " ++ E);
        false ->
            W = xal_encode_xao2(O),
            {values, O2, E2} = xal_decode_xao2(W),
            case al_truthy(E2) of
                true -> ("Self-test failed: t18c XAO decode: " ++ E2);
                false -> al_vec([O2, W])
            end
    end.

%% Wave-T18 borrow-mask linker checks over objects: XAO8 only with borrows, XAO7 decoding with empty borrow slots,
%% XAO1 round trip, the unconditional checked-map verification and the COMDAT borrow comparison. nil or an error.
% -spec xal_st_t18c_obj_checks() -> any().
xal_st_t18c_obj_checks() ->
    Rc = xal_t18c_st_wire(xal_t18c_st_obj("o_b1_", "rd", "", "UNIQ_BORROW rd 1\n")),
    Rn = xal_t18c_st_wire(xal_t18c_st_obj("o_b2_", "rd", "", "")),
    Rk = xal_t18c_st_wire(xal_t18c_st_obj("o_b3_", "main", "rd", "UNIQ_BORROW_CHECKED rd 1\n")),
    Rd1 = xal_t18c_st_wire(xal_t18c_st_obj("o_d1_", "__xat_f", "", "UNIQ_BORROW __xat_f 1\nCAP_EXPORT __xat_gid:__xat_f 7\n")),
    Rd2 = xal_t18c_st_wire(xal_t18c_st_obj("o_d2_", "__xat_f", "", "CAP_EXPORT __xat_gid:__xat_f 7\n")),
    case is_list(Rc) of
        true -> Rc;
        false -> case is_list(Rn) of
            true -> Rn;
            false -> case is_list(Rk) of
                true -> Rk;
                false -> case is_list(Rd1) of
                    true -> Rd1;
                    false -> case is_list(Rd2) of
                        true -> Rd2;
                        false -> case (not al_truthy(string_eq_at(al_at(Rc, 1), 0, "XAO8"))) of
                            true -> "Self-test failed: t18c borrowing object not encoded as XAO8";
                            false -> case (not al_truthy(string_eq_at(al_at(Rn, 1), 0, "XAO7"))) of
                                true -> "Self-test failed: t18c borrow-free object not encoded as XAO7";
                                false -> case (not ((xal_t18c_obj_bexp(al_at(Rn, 0)) =:= "") andalso (xal_t18c_obj_bchk(al_at(Rn, 0)) =:= ""))) of
                                    true -> "Self-test failed: t18c XAO7 object did not decode with empty borrow slots";
                                    false -> case (not (maps:get("rd", xal_unpack_u64_map(xal_t18c_obj_bexp(al_at(Rc, 0))), nil) =:= 1)) of
                                        true -> "Self-test failed: t18c XAO8 bexp slot lost";
                                        false -> case (string_find(xal_serialize_xao1(al_at(Rk, 0)), "UNIQ_BORROW_CHECKED rd 1\n", 0) < 0) of
                                            true -> "Self-test failed: t18c UNIQ_BORROW_CHECKED missing from XAO1 serialization";
                                            false -> case al_truthy(xal_verify_borrow_links(xal_idx_list([al_at(Rc, 0), al_at(Rk, 0)], 0, nil))) of
                                                true -> "Self-test failed: t18c valid borrow link rejected";
                                                false -> case (not (xal_verify_borrow_links(xal_idx_list([al_at(Rn, 0), al_at(Rk, 0)], 0, nil)) =:= "Link error: cross-unit &borrow contract mismatch for rd")) of
                                                    true -> "Self-test failed: t18c stale callee borrow mask not rejected (no unit exports any mask)";
                                                    false -> case al_null(xal_check_dup_syms(xal_idx_list([al_at(Rd1, 0), al_at(Rd2, 0)], 0, nil))) of
                                                        true -> "Self-test failed: t18c COMDAT duplicates with different borrow masks were folded";
                                                        false -> case al_truthy(xal_check_dup_syms(xal_idx_list([al_at(Rd1, 0), al_at(Rd1, 0)], 0, nil))) of
                                                            true -> "Self-test failed: t18c identical COMDAT borrow masks rejected";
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
                end
            end
        end
    end.

%% Source with a 61-parameter function whose only borrow is parameter 60 (never published).
% -spec xal_t18c_st_p60_src(integer(), string()) -> string().
xal_t18c_st_p60_src(I, Acc) ->
    case (I >= 60) of
        true -> ("(def wide (" ++ Acc ++ " (z &strbuf)) -> i64 0)\n");
        false -> xal_t18c_st_p60_src(al_wrap((I + 1)), (Acc ++ " (p" ++ al_str(I) ++ " i64)"))
    end.

%% Wave-T18 signature-scan and extern-channel checks: the scanner publishes borrow masks (summary slot 11, also in a
%% module), never one for a parameter at index 60, the warm XSG8 cache keeps slot 11, and the extern value carries
%% `(arity umask cmask . bmask)`.
% -spec xal_st_t18c_sig_checks() -> any().
xal_st_t18c_sig_checks() ->
    H = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef",
    Src = "(def rd ((a i64) (v (&vec i64)) (s &strbuf) (w !vec)) -> i64 (len v))\n(def plain ((xs &rest)) 0)\n",
    Sum = xal_scan_summary(Src, al_len(Src), 1, H),
    Bm = xal_unpack_u64_map(xal_t18c_sum_bor(Sum)),
    Um = xal_unpack_u64_map(al_at(Sum, 8)),
    Msrc = "(module mb (export rd) (def rd ((v (&map str i64))) -> i64 0) (def hid ((v &u8-vec)) -> i64 0))\n",
    Mbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(Msrc, al_len(Msrc), 1, H))),
    Wsrc = xal_t18c_st_p60_src(0, ""),
    Wbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(Wsrc, al_len(Wsrc), 1, H))),
    Blob = xal_enc_sig_entries(["u.aln"], al_put(#{}, "u.aln", Sum), [bytes_u32(1), "XSG8"]),
    Warm = maps:get("u.aln", xal_dec_sig_entries(Blob, 8, al_len(Blob), 1, #{}), nil),
    Cm = xal_t18c_merge_bor(xal_t18c_sum_bor(Sum), #{}),
    Ev = xal_ext_sig_val("rd", 4, Um, Cm),
    case (not (maps:get("rd", Bm, nil) =:= 6)) of
        true -> ("Self-test failed: t18c scanner borrow mask for rd: " ++ al_str(maps:get("rd", Bm, nil)));
        false -> case maps:is_key("plain", Bm) of
            true -> "Self-test failed: t18c scanner took &rest for a borrow";
            false -> case (not (maps:get("rd", Um, nil) =:= 8)) of
                true -> "Self-test failed: t18c scanner unique mask changed by borrows";
                false -> case (not ((maps:get("mb/rd", Mbm, nil) =:= 1) andalso (not maps:is_key("mb/hid", Mbm)))) of
                    true -> "Self-test failed: t18c module borrow masks";
                    false -> case maps:is_key("wide", Wbm) of
                        true -> "Self-test failed: t18c borrow at parameter index 60 was published";
                        false -> case (not (xal_t18c_sum_bor(Warm) =:= xal_t18c_sum_bor(Sum))) of
                            true -> "Self-test failed: t18c warm sig cache lost bor-bin";
                            false -> case (not (Ev =:= [4 | [8 | al_cons(0, 6)]])) of
                                true -> ("Self-test failed: t18c extern value " ++ al_str(Ev));
                                false -> case (not (xal_format_externs([al_cons("rd", Ev)]) =:= "((\"rd\" 4 8 0 . 6))\n")) of
                                    true -> ("Self-test failed: t18c extern format " ++ xal_format_externs([al_cons("rd", Ev)]));
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Every Wave-T18 borrow-mask linker self-test.
% -spec xal_st_t18c_borrow_checks() -> any().
xal_st_t18c_borrow_checks() ->
    case xal_st_t18c_obj_checks() of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xal_st_t18c_sig_checks()
    end.

%% Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
%% `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
%% the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
% !caps: (!io !fs !exec !actors !try)
% -spec xal_st_t18c_xif(string()) -> any().
xal_st_t18c_xif(Comp) ->
    case xal_st_xif_build(
        Comp,
        "cross-unit &borrow lend",
        [
            "(def rd ((v (&vec i64))) -> i64 (len v)) (def rd2 ((a i64) (s &strbuf)) -> i64 (fx+ a (strbuf-len s)))",
            "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd v)) ((w (!vec i64)) (vec-set v 0 40))\n                  ((s !strbuf) (strbuf-push-str! (strbuf-new 4) \"ab\")) (m (rd2 1 s))\n                  ((s2 !strbuf) (strbuf-push-str! s \"c\")))\n             (fx+ (fx+ n (at w 0)) (fx+ m (strbuf-len s2)))))"
        ],
        "49",
        nil
    ) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xal_st_xif_build(
                Comp,
                "cross-unit &borrow sibling update",
                [
                    "(def rd2 ((v (&vec i64)) (w (vec i64))) -> i64 (fx+ (len v) (len w)))",
                    "(def main () -> i64 (let (((v (!vec i64)) (vec 1 2))) (rd2 v (vec-set v 0 9))))"
                ],
                "cannot consume borrowed unique variable v in sibling argument",
                true
            ) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xal_st_xif_build(
                        Comp,
                        "cross-unit &borrow constrained generic",
                        [
                            "(trait (Tag a) (tag ((x a)) -> i64)) (impl (Tag i64) (def tag ((x i64)) -> i64 x))\n             (def (rd (a Tag)) ((x a) (v (&vec i64))) -> i64 (+ (tag x) (len v)))\n             (def u1-call () -> i64\n               (let* (((v (!vec i64)) (vec 1 2)) (n (rd 5 v)) ((v2 (!vec i64)) (vec-set v 0 10))) (+ n (at v2 0))))",
                            "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd 7 v)) ((v2 (!vec i64)) (vec-set v 0 20)))\n             (+ (u1-call) (+ n (at v2 0)))))"
                        ],
                        "47",
                        nil
                    ) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xal_st_xif_build(
                                Comp,
                                "cross-unit &borrow escape",
                                ["(def keep ((v (&vec i64))) -> (vec i64) v)", "(def main () -> i64 (len (keep (vec 1))))"],
                                "Borrow error: borrowed parameter v of keep cannot be returned",
                                true
                            )
                    end
            end
    end.

%% True for the exact XIF1 feature markers accepted by the Wave-T21 linker: t15, t18, and t21.
% -spec xal_t18_feat_marker_p(string()) -> boolean().
xal_t18_feat_marker_p(M) ->
    ((M =:= "(__xa_xif_feat \"t15\")") orelse
        (M =:= "(__xa_xif_feat \"t18\")") orelse
        (M =:= "(__xa_xif_feat \"t21\")")).

%% Whitelist of valid capability base names, mirroring `xa-cap-name-valid-p` in src/xa_comp_mac_struct.aln.
% -spec xal_t18_cap_base_p(string()) -> boolean().
xal_t18_cap_base_p(Low) ->
    ((Low =:= "io") orelse
        (Low =:= "fs-ro") orelse
        (Low =:= "fs-rw") orelse
        (Low =:= "fs") orelse
        (Low =:= "net") orelse
        (Low =:= "exec") orelse
        (Low =:= "actors") orelse
        (Low =:= "jit") orelse
        (Low =:= "try") orelse
        (Low =:= "dyn") orelse
        (Low =:= "ffi")).

%% FBIP-capable container base names, mirroring `xa-type-fbip-base-p` in src/xa_comp_mac.aln.
% -spec xal_t18_fbip_base_p(string()) -> boolean().
xal_t18_fbip_base_p(Low) ->
    ((Low =:= "strbuf") orelse
        (Low =:= "vec") orelse
        (Low =:= "map") orelse
        (Low =:= "i64-vec") orelse
        (Low =:= "f64-vec") orelse
        (Low =:= "f32-vec") orelse
        (Low =:= "i32-vec") orelse
        (Low =:= "u8-vec")).

%% True for a lowercase `"!cap"` capability string (excluding `!pure` and effect variables).
% -spec xal_t18_cap_str_p(any()) -> boolean().
xal_t18_cap_str_p(X) ->
    case is_list(X) of
        true ->
            case (al_len(X) >= 2) of
                true ->
                    case (al_at(X, 0) =:= 33) of
                        true ->
                            case (X =:= string:lowercase(X)) of
                                true ->
                                    xal_t18_cap_base_p(al_sub(X, 1, al_len(X)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True for a valid lowercase `"!e"` effect variable string (not pure, unique, a capability, or an FBIP base).
% -spec xal_t18_eff_var_str_p(any()) -> boolean().
xal_t18_eff_var_str_p(X) ->
    case is_list(X) of
        true ->
            case (al_len(X) >= 2) of
                true ->
                    case (al_at(X, 0) =:= 33) of
                        true ->
                            case (X =:= string:lowercase(X)) of
                                true ->
                                    case (string_find(X, "/", 0) < 0) of
                                        true ->
                                            case (string_find(X, " ", 0) < 0) of
                                                true ->
                                                    begin
                                                        Low = al_sub(X, 1, al_len(X)),
                                                        ((not (Low =:= "pure")) andalso
                                                            (not (Low =:= "unique")) andalso
                                                            (not al_truthy(xal_t18_cap_base_p(Low))) andalso
                                                            (not al_truthy(xal_t18_fbip_base_p(Low))))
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

%% True for a proper list of valid effect variable strings.
% -spec xal_t18_eff_vars_p(any()) -> boolean().
xal_t18_eff_vars_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_eff_var_str_p(al_car(Xs))) of
                true -> xal_t18_eff_vars_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% True for one valid effect-parameter variance string (`"co"`, `"contra"`, or `"inv"`).
% -spec xal_t18_variance_p(any()) -> boolean().
xal_t18_variance_p(X) ->
    (is_list(X) andalso ((X =:= "co") orelse (X =:= "contra") orelse (X =:= "inv"))).

%% True for a proper list of valid variance strings.
% -spec xal_t18_variances_p(any()) -> boolean().
xal_t18_variances_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_variance_p(al_car(Xs))) of
                true -> xal_t18_variances_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Byte-order strict less-than comparison helper on two strings starting at index `i`.
% -spec xal_t18_str_lt_at(string(), string(), integer(), integer(), integer()) -> boolean().
xal_t18_str_lt_at(A, B, I, Na, Nb) ->
    case ((I >= Na) andalso (I >= Nb)) of
        true -> nil;
        false -> case (I >= Na) of
            true -> true;
            false -> case (I >= Nb) of
                true -> nil;
                false -> case (al_at(A, I) < al_at(B, I)) of
                    true -> true;
                    false -> case (al_at(A, I) > al_at(B, I)) of
                        true -> nil;
                        false -> xal_t18_str_lt_at(A, B, al_wrap((I + 1)), Na, Nb)
                    end
                end
            end
        end
    end.

%% Strict byte-value ordering on strings for checking normal-form sorted, deduplicated effect lists.
% -spec xal_t18_str_lt_p(string(), string()) -> boolean().
xal_t18_str_lt_p(A, B) ->
    xal_t18_str_lt_at(A, B, 0, al_len(A), al_len(B)).

%% True for the `:eff` keyword symbol heading a Wave-T18 trait2 or impl2 effect slot.
% -spec xal_t18_eff_kw_p(any()) -> boolean().
xal_t18_eff_kw_p(X) ->
    (is_atom(X) andalso
        (not (X =:= nil orelse X =:= [])) andalso
        (string:lowercase(al_str(X)) =:= ":eff")).

%% Validates index 8 of `__xa_trait_meta2`: `(:eff ("!e" ...) ("co"|"contra"|"inv" ...))` with equal non-empty lengths.
% -spec xal_t18_trait_eff_p(any()) -> boolean().
xal_t18_trait_eff_p(Slot) ->
    case (is_list(Slot) andalso Slot =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(Slot)) of
                true ->
                    case (xal_list_len(Slot) =:= 3) of
                        true ->
                            case al_truthy(xal_t18_eff_kw_p(al_nth(0, Slot))) of
                                true ->
                                    case al_pairp(al_nth(1, Slot)) of
                                        true ->
                                            case al_truthy(xal_t18_eff_vars_p(al_nth(1, Slot))) of
                                                true ->
                                                    case al_truthy(xal_t15_distinct_p(al_nth(1, Slot), #{})) of
                                                        true ->
                                                            case al_truthy(xal_t18_variances_p(al_nth(2, Slot))) of
                                                                true ->
                                                                    (xal_list_len(al_nth(1, Slot)) =:= xal_list_len(al_nth(2, Slot)));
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

%% True when one method effect entry is `"!pure"`, a valid capability string, or a declared trait effect parameter.
% -spec xal_t18_method_eff_ok_p(any(), xal_strlist()) -> boolean().
xal_t18_method_eff_ok_p(E, Eparams) ->
    case is_list(E) of
        true ->
            case (E =:= "!pure") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case xal_t18_cap_str_p(E) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xal_t15_member_p(E, Eparams)
                    end
            end;
        false -> nil
    end.

%% Validates a `__xa_trait_meta2` method's effect list against the trait's declared effect parameters.
% -spec xal_t18_method_effs_p(any(), xal_strlist()) -> boolean().
xal_t18_method_effs_p(Es, Eparams) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case (not (is_list(Es) andalso Es =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_method_eff_ok_p(al_car(Es), Eparams)) of
                true -> xal_t18_method_effs_p(al_cdr(Es), Eparams);
                false -> nil
            end
        end
    end.

%% Validates one slot-4 variable entry of `__xa_impl_meta2`, rejecting `"!e"` effect params and `":where"` keywords.
% -spec xal_t18_ivar_entry_p(any()) -> boolean().
xal_t18_ivar_entry_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case (al_truthy(xal_t15_str_p(al_car(Xs))) andalso
                (not (al_at(al_car(Xs), 0) =:= 33)) andalso
                (not (al_at(al_car(Xs), 0) =:= 58))) of
                true -> xal_t18_ivar_entry_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Validates a normal-form effect list in `impl_meta2` index 6: strictly ascending valid capability or listed param strings, no `"!pure"`.
% -spec xal_t18_eff_norm_list_p(any(), xal_strlist(), string() | nil) -> boolean().
xal_t18_eff_norm_list_p(Xs, Eparams, Prev) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> S = al_car(Xs),
            case is_list(S) of
                true ->
                    case (al_truthy(xal_t18_cap_str_p(S)) orelse al_truthy(xal_t15_member_p(S, Eparams))) of
                        true ->
                            case ((Prev =:= nil orelse Prev =:= []) orelse al_truthy(xal_t18_str_lt_p(Prev, S))) of
                                true ->
                                    xal_t18_eff_norm_list_p(al_cdr(Xs), Eparams, S);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Validates one effect argument `E` in `impl_meta2` index 6: either a normal-form list or a bare listed `"!e"` string.
% -spec xal_t18_eff_arg_p(any(), xal_strlist()) -> boolean().
xal_t18_eff_arg_p(E, Eparams) ->
    case is_list(E) of
        true -> xal_t15_member_p(E, Eparams);
        false -> case (E =:= nil orelse E =:= []) of
            true -> true;
            false -> case ((is_list(E) andalso E =/= []) andalso al_truthy(xal_xif_proper_list_p(E))) of
                true -> xal_t18_eff_norm_list_p(E, Eparams, nil);
                false -> nil
            end
        end
    end.

%% Validates a proper list of effect arguments in `impl_meta2` index 6.
% -spec xal_t18_eff_args_p(any(), xal_strlist()) -> boolean().
xal_t18_eff_args_p(Es, Eparams) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> true;
        false -> case (not (is_list(Es) andalso Es =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_eff_arg_p(al_car(Es), Eparams)) of
                true -> xal_t18_eff_args_p(al_cdr(Es), Eparams);
                false -> nil
            end
        end
    end.

%% Records any listed effect parameters appearing in a validated effect argument `e` into `det`.
% -spec xal_t18_collect_det(any(), xal_strlist(), xal_strset()) -> xal_strset().
xal_t18_collect_det(E, Eparams, Det) ->
    case (E =:= nil orelse E =:= []) of
        true -> Det;
        false -> case is_list(E) of
            true -> case al_truthy(xal_t15_member_p(E, Eparams)) of
                true -> al_put(Det, E, true);
                false -> Det
            end;
            false -> case (is_list(E) andalso E =/= []) of
                true -> D1 = case (is_list(al_car(E)) andalso al_truthy(xal_t15_member_p(al_car(E), Eparams))) of
                    true -> al_put(Det, al_car(E), true);
                    false -> Det
                end,
                xal_t18_collect_det(al_cdr(E), Eparams, D1);
                false -> Det
            end
        end
    end.

%% Validates the effect-argument tail of one `:where` constraint in `impl_meta2` index 6 and tracks determined params.
% -spec xal_t18_cons_effs_p(any(), xal_strlist(), xal_strset()) -> any().
xal_t18_cons_effs_p(Es, Eparams, Det) ->
    case (Es =:= nil orelse Es =:= []) of
        true -> al_cons(true, Det);
        false -> case (not (is_list(Es) andalso Es =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_eff_arg_p(al_car(Es), Eparams)) of
                true -> xal_t18_cons_effs_p(al_cdr(Es), Eparams, xal_t18_collect_det(al_car(Es), Eparams, Det));
                false -> nil
            end
        end
    end.

%% Validates the type-argument prefix and effect-argument tail of one `:where` constraint in `impl_meta2` index 6.
% -spec xal_t18_cons_args_p(any(), xal_strlist(), xal_strlist(), integer(), xal_strset()) -> any().
xal_t18_cons_args_p(Args, Ivars, Eparams, Ntys, Det) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> case (Ntys > 0) of
            true -> al_cons(true, Det);
            false -> nil
        end;
        false -> case (not (is_list(Args) andalso Args =/= [])) of
            true -> nil;
            false -> case (is_list(al_car(Args)) andalso
                (al_len(al_car(Args)) > 0) andalso
                (not (al_at(al_car(Args), 0) =:= 33))) of
                true -> case ((al_car(Args) =:= string:lowercase(al_car(Args))) andalso
                    (al_truthy(xal_t15_member_p(al_car(Args), Ivars)) orelse (al_at(al_car(Args), 0) =:= 40))) of
                    true -> xal_t18_cons_args_p(al_cdr(Args), Ivars, Eparams, al_wrap((Ntys + 1)), Det);
                    false -> nil
                end;
                false -> case (Ntys > 0) of
                    true -> xal_t18_cons_effs_p(Args, Eparams, Det);
                    false -> nil
                end
            end
        end
    end.

%% Validates all `:where` constraints in `impl_meta2` index 6, returning `(cons t det-set)` or nil.
% -spec xal_t18_cons_list_p(any(), xal_strlist(), xal_strlist(), xal_strset()) -> any().
xal_t18_cons_list_p(Cs, Ivars, Eparams, Det) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> al_cons(true, Det);
        false -> case (not (is_list(Cs) andalso Cs =/= [])) of
            true -> nil;
            false -> C = al_car(Cs),
            case ((is_list(C) andalso C =/= []) andalso
                al_truthy(xal_xif_proper_list_p(C)) andalso
                al_truthy(xal_t15_name_p(al_car(C))) andalso
                al_pairp(al_cdr(C))) of
                true ->
                    R = xal_t18_cons_args_p(al_cdr(C), Ivars, Eparams, 0, Det),
                    case (R =:= nil orelse R =:= []) of
                        true -> nil;
                        false -> xal_t18_cons_list_p(al_cdr(Cs), Ivars, Eparams, al_cdr(R))
                    end;
                false -> nil
            end
        end
    end.

%% Checks the determination rule: every listed effect parameter appears in `det`.
% -spec xal_t18_all_det_p(xal_strlist(), xal_strset()) -> boolean().
xal_t18_all_det_p(Eparams, Det) ->
    case (Eparams =:= nil orelse Eparams =:= []) of
        true -> true;
        false -> case maps:is_key(al_car(Eparams), Det) of
            true -> xal_t18_all_det_p(al_cdr(Eparams), Det);
            false -> nil
        end
    end.

%% Validates index 6 of `__xa_impl_meta2`: `(:eff ("!e" ...) (E1 ...) (("<trait>" "<tyarg>" ... E ...) ...))`.
% -spec xal_t18_impl_eff_p(any(), xal_strlist()) -> boolean().
xal_t18_impl_eff_p(Slot, Ivars) ->
    case (is_list(Slot) andalso Slot =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(Slot)) of
                true ->
                    case (xal_list_len(Slot) =:= 4) of
                        true ->
                            case al_truthy(xal_t18_eff_kw_p(al_nth(0, Slot))) of
                                true ->
                                    case al_truthy(xal_t18_eff_vars_p(al_nth(1, Slot))) of
                                        true ->
                                            case al_truthy(xal_t15_distinct_p(al_nth(1, Slot), #{})) of
                                                true ->
                                                    case (al_pairp(al_nth(1, Slot)) orelse al_pairp(al_nth(2, Slot))) of
                                                        true ->
                                                            case al_truthy(xal_t18_eff_args_p(al_nth(2, Slot), al_nth(1, Slot))) of
                                                                true ->
                                                                    begin
                                                                        R = xal_t18_cons_list_p(al_nth(3, Slot), Ivars, al_nth(1, Slot), #{}),
                                                                        case (not (R =:= nil orelse R =:= [])) of
                                                                            true ->
                                                                                xal_t18_all_det_p(al_nth(1, Slot), al_cdr(R));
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
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True when a parsed XIF1 metadata text is a 9-element `__xa_trait_meta2` or 7-element `__xa_impl_meta2`.
% -spec xal_t18_meta_needs_marker_p(string()) -> boolean().
xal_t18_meta_needs_marker_p(M) ->
    H = xal_t15_meta_head(M),
    case (not ((H =:= "__xa_trait_meta2") orelse (H =:= "__xa_impl_meta2"))) of
        true -> nil;
        false ->
            R = al_try_parse_lisp(M),
            case (not ((al_at(R, 0) =:= ok) andalso al_pairp(al_at(R, 1)) andalso al_pairp(al_car(al_at(R, 1))))) of
                true -> nil;
                false ->
                    N = xal_list_len(al_car(al_at(R, 1))),
                    (((H =:= "__xa_trait_meta2") andalso (N =:= 9)) orelse
                        ((H =:= "__xa_impl_meta2") andalso (N =:= 7)))
            end
    end.

%% Scans one interface's metadata list to verify whether any record requires the `t18` feature marker.
% -spec xal_t18_metas_need_marker_p(xal_strlist()) -> boolean().
xal_t18_metas_need_marker_p(Ms) ->
    case (Ms =:= nil orelse Ms =:= []) of
        true -> nil;
        false -> case al_truthy(xal_t18_meta_needs_marker_p(al_car(Ms))) of
            true -> true;
            false -> xal_t18_metas_need_marker_p(al_cdr(Ms))
        end
    end.

%% Interface-level gate: 9-element `trait2` and 7-element `impl2` records are accepted only with `(__xa_xif_feat "t18")`.
% -spec xal_t18_iface_meta_ok_p(xal_strlist()) -> boolean().
xal_t18_iface_meta_ok_p(Metas) ->
    case al_truthy(xal_t15_member_p("(__xa_xif_feat \"t18\")", Metas)) of
        true -> true;
        false -> (not al_truthy(xal_t18_metas_need_marker_p(Metas)))
    end.

%% True for a `!`-prefixed effect symbol allowed inside a list effect argument (valid cap or effect var, not `!pure`).
% -spec xal_t18_eff_list_sym_p(any()) -> boolean().
xal_t18_eff_list_sym_p(X) ->
    case is_atom(X) of
        true ->
            case (not (X =:= nil orelse X =:= [])) of
                true ->
                    begin
                        Raw = al_str(X),
                        case (al_len(Raw) >= 2) of
                            true ->
                                case (al_at(Raw, 0) =:= 33) of
                                    true ->
                                        case (string_find(Raw, "/", 0) < 0) of
                                            true ->
                                                begin
                                                    Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                                                    ((not (Low =:= "pure")) andalso
                                                        (not (Low =:= "unique")) andalso
                                                        (not al_truthy(xal_t18_fbip_base_p(Low))))
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True for a non-empty proper list of effect symbols such as `(!io !fs)` in a stub constraint header.
% -spec xal_t18_hdr_eff_list_p(any()) -> boolean().
xal_t18_hdr_eff_list_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_eff_list_sym_p(al_car(Xs))) of
                true -> xal_t18_hdr_eff_list_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% Validates arguments of a parenthesized generic header entry, allowing list effect args like `(!io !fs)`.
% -spec xal_t18_hdr_entry_args_p(any()) -> boolean().
xal_t18_hdr_entry_args_p(Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case ((is_atom(al_car(Xs)) andalso (not al_null(al_car(Xs)))) orelse
                (al_pairp(al_car(Xs)) andalso
                    al_truthy(xal_xif_proper_list_p(al_car(Xs))) andalso
                    al_truthy(xal_t18_hdr_eff_list_p(al_car(Xs))))) of
                true -> xal_t18_hdr_entry_args_p(al_cdr(Xs));
                false -> nil
            end
        end
    end.

%% True for the `dyn` type head symbol in an XIF1 signature stub.
% -spec xal_t18_dyn_head_p(any()) -> boolean().
xal_t18_dyn_head_p(H) ->
    (is_atom(H) andalso
        (not (H =:= nil orelse H =:= [])) andalso
        (string:lowercase(al_str(H)) =:= "dyn")).

%% True for a plain trait or associated-type name symbol (non-nil, not `t`, no leading `:`, `!`, or space).
% -spec xal_t18_trait_sym_p(any()) -> boolean().
xal_t18_trait_sym_p(X) ->
    case is_atom(X) of
        true ->
            case (not (X =:= nil orelse X =:= [])) of
                true ->
                    case (not (X =:= true)) of
                        true ->
                            begin
                                S = al_str(X),
                                ((al_len(S) > 0) andalso
                                    (not (al_at(S, 0) =:= 58)) andalso
                                    (not (al_at(S, 0) =:= 33)) andalso
                                    (not (al_at(S, 0) =:= 32)))
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True for one effect symbol inside `(dyn ...)`, rejecting `!dyn`, `!unique`, FBIP bases, and `!pure` in lists.
% -spec xal_t18_dyn_eff_sym_p(any(), boolean()) -> boolean().
xal_t18_dyn_eff_sym_p(X, AllowPure) ->
    case is_atom(X) of
        true ->
            case (not (X =:= nil orelse X =:= [])) of
                true ->
                    begin
                        Raw = al_str(X),
                        case (al_len(Raw) >= 2) of
                            true ->
                                case (al_at(Raw, 0) =:= 33) of
                                    true ->
                                        case (string_find(Raw, "/", 0) < 0) of
                                            true ->
                                                begin
                                                    Low = string:lowercase(al_sub(Raw, 1, al_len(Raw))),
                                                    case (Low =:= "pure") of
                                                        true -> AllowPure;
                                                        false -> case ((Low =:= "dyn") orelse (Low =:= "unique") orelse al_truthy(xal_t18_fbip_base_p(Low))) of
                                                            true -> nil;
                                                            false -> true
                                                        end
                                                    end
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% True for a non-empty proper list of distinct valid `dyn` effect symbols (e.g. `(!fs)` or `(!fs !io)`).
% -spec xal_t18_dyn_eff_list_p(any(), xal_strset()) -> boolean().
xal_t18_dyn_eff_list_p(Xs, Seen) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_dyn_eff_sym_p(al_car(Xs), nil)) of
                true -> K = string:lowercase(al_str(al_car(Xs))),
                case maps:is_key(K, Seen) of
                    true -> nil;
                    false -> xal_t18_dyn_eff_list_p(al_cdr(Xs), al_put(Seen, K, true))
                end;
                false -> nil
            end
        end
    end.

%% True for one effect argument in a `(dyn (<trait> <E> ...))` type: `!pure`, `!cap`/`!e`, or `(!c ...)`.
% -spec xal_t18_dyn_eff_arg_p(any()) -> boolean().
xal_t18_dyn_eff_arg_p(X) ->
    case xal_t18_dyn_eff_sym_p(X, true) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (is_list(X) andalso X =/= []) of
                true ->
                    case al_truthy(xal_xif_proper_list_p(X)) of
                        true ->
                            xal_t18_dyn_eff_list_p(X, #{});
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True for an associated-type binding `(= (<Assoc>) T)` inside a `(dyn ...)` spec.
% -spec xal_t18_dyn_assoc_p(any()) -> boolean().
xal_t18_dyn_assoc_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(X)) of
                true ->
                    case (xal_list_len(X) =:= 3) of
                        true ->
                            case is_atom(al_nth(0, X)) of
                                true ->
                                    case (not al_null(al_nth(0, X))) of
                                        true ->
                                            case (al_str(al_nth(0, X)) =:= "=") of
                                                true ->
                                                    case al_pairp(al_nth(1, X)) of
                                                        true ->
                                                            case al_truthy(xal_xif_proper_list_p(al_nth(1, X))) of
                                                                true ->
                                                                    case (xal_list_len(al_nth(1, X)) =:= 1) of
                                                                        true ->
                                                                            case al_truthy(xal_t18_trait_sym_p(al_car(al_nth(1, X)))) of
                                                                                true ->
                                                                                    (not al_null(al_nth(2, X)));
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

%% Validates the tail `<E> ... (= (<A>) T) ...` of a `(dyn (<trait> ...))` type with no duplicate associated types.
% -spec xal_t18_dyn_items_p(any(), boolean(), xal_strset()) -> boolean().
xal_t18_dyn_items_p(Xs, InAssocs, Seen) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (not (is_list(Xs) andalso Xs =/= [])) of
            true -> nil;
            false -> case al_truthy(xal_t18_dyn_assoc_p(al_car(Xs))) of
                true -> K = string:lowercase(al_str(al_car(al_nth(1, al_car(Xs))))),
                case maps:is_key(K, Seen) of
                    true -> nil;
                    false -> xal_t18_dyn_items_p(al_cdr(Xs), true, al_put(Seen, K, true))
                end;
                false -> case ((not al_truthy(InAssocs)) andalso al_truthy(xal_t18_dyn_eff_arg_p(al_car(Xs)))) of
                    true -> xal_t18_dyn_items_p(al_cdr(Xs), nil, Seen);
                    false -> nil
                end
            end
        end
    end.

%% Validates a `(dyn <trait>)` or `(dyn (<trait> <E> ... (= (<A>) T) ...))` type in an XIF1 signature stub.
% -spec xal_t18_dyn_type_p(any()) -> boolean().
xal_t18_dyn_type_p(X) ->
    case (is_list(X) andalso X =/= []) of
        true ->
            case al_truthy(xal_xif_proper_list_p(X)) of
                true ->
                    case (xal_list_len(X) =:= 2) of
                        true ->
                            case al_truthy(xal_t18_dyn_head_p(al_car(X))) of
                                true ->
                                    begin
                                        Spec = al_nth(1, X),
                                        case xal_t18_trait_sym_p(Spec) of
                                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                            _ ->
                                                case (is_list(Spec) andalso Spec =/= []) of
                                                    true ->
                                                        case al_truthy(xal_xif_proper_list_p(Spec)) of
                                                            true ->
                                                                case al_truthy(xal_t18_trait_sym_p(al_car(Spec))) of
                                                                    true ->
                                                                        xal_t18_dyn_items_p(al_cdr(Spec), nil, #{});
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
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
        false -> nil
    end.

%% Pushes every associated-type RHS inside a validated `(dyn ...)` form onto `rem` for nested type checking.
xal_t18_dyn_push_items(Xs, Rem) ->
    case (not (is_list(Xs) andalso Xs =/= [])) of
        true -> Rem;
        false -> case al_truthy(xal_t18_dyn_assoc_p(al_car(Xs))) of
            true -> xal_t18_dyn_push_items(al_cdr(Xs), al_cons(al_nth(2, al_car(Xs)), Rem));
            false -> xal_t18_dyn_push_items(al_cdr(Xs), Rem)
        end
    end.

%% Collects nested type expressions from a validated `(dyn ...)` type onto `rem`.
xal_t18_dyn_push_types(X, Rem) ->
    Spec = al_nth(1, X),
    case (is_list(Spec) andalso Spec =/= []) of
        true -> xal_t18_dyn_push_items(al_cdr(Spec), Rem);
        false -> Rem
    end.

%% Positive and negative checks for Wave-T18 Pillar B feature markers, 9-element trait2, and 7-element impl2 records.
% -spec xal_t18_st_meta() -> string() | nil.
xal_t18_st_meta() ->
    Tr8c = "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s) (\"m\" str)) i64 (\"!io\") nil)) nil nil nil)",
    Tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
    Im6 = "(__xa_impl_meta2 \"store\" (\"mem\") ((\"store-get\" \"__xat_impl_store_mem_storez2dget\")) nil nil)",
    Im7c = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))",
    Im7p = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
    Im7b = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") (\"!e\") ((\"store\" \"s\" \"!e\"))))",
    Im7m = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\" \"!io\")) ((\"store\" \"s\" (\"!e\")))))",
    Tgen = "(__xa_tgen_meta \"lookup\" t (defun (lookup a !e :where (store a !e)) ((st a) (k str)) -> str !e (let ((v (store-get st k))) (if v v \"\"))) nil (\"store-get\"))",
    Bad = [
        "(__xa_xif_feat \"t99\")",
        "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s)) i64 (\"!x\") nil)) nil nil nil)",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"bogus\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\" \"!e\") (\"co\" \"inv\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!x\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!io\") (\"co\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!vec\") (\"co\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff () ()))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\" \"inv\")))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) nil))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"show\" \"s\"))))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\"!e\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\":where\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!io\" \"!fs\")) nil))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!fs\" \"!fs\")) nil))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!pure\")) nil))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!x\")) nil))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"z\" (\"!e\")))))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil nil nil))"
    ],
    case (not (al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t15\")")) andalso
        al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t18\")")) andalso
        al_null(xal_xif_meta_dup_key("(__xa_xif_feat \"t18\")")))) of
        true -> "Self-test failed: Wave-T18 feature marker validation or dup key";
        false -> case (not (al_truthy(xal_xif_valid_meta_p(Tr8c)) andalso
            al_truthy(xal_xif_valid_meta_p(Tr9)) andalso
            al_truthy(xal_xif_valid_meta_p(Im6)) andalso
            al_truthy(xal_xif_valid_meta_p(Im7c)) andalso
            al_truthy(xal_xif_valid_meta_p(Im7p)) andalso
            al_truthy(xal_xif_valid_meta_p(Im7b)) andalso
            al_truthy(xal_xif_valid_meta_p(Im7m)) andalso
            al_truthy(xal_xif_valid_meta_p(Tgen)))) of
            true -> "Self-test failed: Wave-T18 rejected a well-formed trait2/impl2/tgen record";
            false -> case al_truthy(xal_st_any_valid_meta_p(Bad)) of
                true -> "Self-test failed: Wave-T18 accepted a malformed meta2 or feature record";
                false -> case (not (xal_xif_trait_methods_of([Tr9], nil) =:= [al_cons("store-get", "store")])) of
                    true -> "Self-test failed: 9-element trait2 members were not collected";
                    false -> nil
                end
            end
        end
    end.

%% Interface-level marker gating, overlap invariance over index 6, `:where` list effect args, and `(dyn ...)` stubs.
% -spec xal_t18_st_iface() -> string() | nil.
xal_t18_st_iface() ->
    Tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
    Im6 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil)",
    Im7 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))",
    XifOk = bytes_concat(
        [
            "XIF1\nM (__xa_xif_feat \"t15\")\nM (__xa_xif_feat \"t18\")\nM ",
            Tr9,
            "\nM ",
            Im7,
            "\nS lookup 2 (def (lookup a !e) ((st a) (k str)) -> str !e nil)\n"
        ]
    ),
    XifNoT18Tr = bytes_concat(["XIF1\nM (__xa_xif_feat \"t15\")\nM ", Tr9, "\n"]),
    XifNoT18Im = bytes_concat(["XIF1\nM (__xa_xif_feat \"t15\")\nM ", Im7, "\n"]),
    Imap = al_put(al_put(#{}, 0, al_vec([nil, [Im6]])), 1, al_vec([nil, [Im7]])),
    Paths = ["u1.xao", "u2.xao"],
    case al_truthy(xal_err_of(xal_xif_parse(XifOk))) of
        true -> "Self-test failed: XIF1 rejected a valid Wave-T18 interface with t18 marker";
        false -> case (not (al_truthy(xal_err_of(xal_xif_parse(XifNoT18Tr))) andalso
            al_truthy(xal_err_of(xal_xif_parse(XifNoT18Im))))) of
            true -> "Self-test failed: XIF1 accepted a 9-element trait2 or 7-element impl2 without the t18 marker";
            false -> case (not al_truthy(xal_st_has_p(xal_t15_overlap_check(0, 2, Imap, Paths, nil), "overlapping impls of trait store"))) of
                true -> "Self-test failed: overlap pass failed to detect overlap between 6-element and 7-element impl2";
                false -> case (not (al_truthy(xal_xif_valid_stub_p(
                        "lookup",
                        "(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e nil)"
                    )) andalso
                    al_truthy(xal_xif_valid_stub_p(
                        "lookup",
                        "(def (lookup a :where (Store a (!io !fs))) ((st a) (k str)) -> str (!io !fs) nil)"
                    )) andalso
                    al_truthy(xal_xif_hdr_tparam_p(al_car(al_at(al_try_parse_lisp("(Store a (!io !fs))"), 1)))))) of
                    true -> "Self-test failed: XIF1 rejected :where effect args in generic stub header";
                    false -> case (not (al_truthy(xal_xif_valid_stub_p(
                            "total",
                            "(def total ((xs (list (dyn (source (!fs))))) (k str)) -> i64 !fs nil)"
                        )) andalso
                        al_truthy(xal_xif_valid_stub_p("mk", "(def mk () -> (dyn (source !pure)) nil)")) andalso
                        al_truthy(xal_xif_valid_stub_p(
                            "it",
                            "(def (it !e) ((x (dyn (m/iter !e (= (item) (record (:k i64))))))) -> i64 !e nil)"
                        )) andalso
                        al_truthy(xal_xif_valid_stub_p("bare", "(def bare ((x (dyn show))) -> str nil)")) andalso
                        al_truthy(xal_xif_valid_stub_p("param-dyn", "(def param-dyn ((dyn i64)) -> i64 nil)")))) of
                        true -> "Self-test failed: XIF1 rejected a valid (dyn ...) type in a signature stub";
                        false -> case (al_truthy(xal_xif_valid_stub_p("bad1", "(def bad1 ((x (dyn))) -> i64 nil)")) orelse
                            al_truthy(xal_xif_valid_stub_p("bad2", "(def bad2 ((x (dyn (source !dyn)))) -> i64 nil)")) orelse
                            al_truthy(xal_xif_valid_stub_p("bad3", "(def bad3 ((x (dyn (source (!pure))))) -> i64 nil)")) orelse
                            al_truthy(xal_xif_valid_stub_p("bad4", "(def bad4 ((x (dyn (source (= (item) i64) !fs)))) -> i64 nil)")) orelse
                            al_truthy(xal_xif_valid_stub_p(
                                "bad5",
                                "(def bad5 ((x (dyn (source (= (item) i64) (= (item) str))))) -> i64 nil)"
                            )) orelse
                            al_truthy(xal_xif_valid_stub_p("bad6", "(def bad6 ((x (dyn (source (= (item) (record (:k))))))) -> i64 nil)"))) of
                            true -> "Self-test failed: XIF1 accepted a malformed (dyn ...) type in a signature stub";
                            false -> nil
                        end
                    end
                end
            end
        end
    end.

%% Runs all Wave-T18 Pillar B linker self-tests, returning the first failure message or nil.
% -spec xal_run_self_test_t18() -> string() | nil.
xal_run_self_test_t18() ->
    case xal_t18_st_meta() of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xal_t18_st_iface()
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

al_try_parse_lisp(S) when is_list(S) -> alien_rt:try_parse_lisp(S);
al_try_parse_lisp(_) -> erlang:error(badarg).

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

