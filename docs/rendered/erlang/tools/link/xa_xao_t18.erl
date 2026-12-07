% [Alien pure view (erlang) | 28 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xal_t18c_xao8_p/1, xal_t18c_xao8_sec_names/0, xal_t18c_obj_bexp/1, xal_t18c_obj_bchk/1, xal_t18c_bor_bin_ok_p/3, xal_t18c_bor_secs_ok/2, xal_t18c_sum_bor/1, xal_t18c_bor_key/1, xal_t18c_merge_bor_loop/4, xal_t18c_merge_bor/2, xal_t18c_del_bor/2, xal_t18c_bor_of/2, xal_t18c_bor_tok_p/1, xal_t18c_scan_bor_bit/5, xal_t18c_mod_bor/4, xal_t18c_comdat_bor_agree_p/3, xal_t18c_all_bexp/2, xal_t18c_chk_bchk/4, xal_t18c_rel_fns/4, xal_t18c_verify_bor_loop/2, xal_verify_borrow_links/1, xal_t18c_st_obj/4, xal_t18c_st_wire/1, xal_st_t18c_obj_checks/0, xal_t18c_st_p60_src/2, xal_st_t18c_sig_checks/0, xal_st_t18c_borrow_checks/0, xal_st_t18c_xif/1]).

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

