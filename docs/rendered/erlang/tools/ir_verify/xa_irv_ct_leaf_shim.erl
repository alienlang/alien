% [Alien pure view (erlang) | 73 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xcl_shim_ops/0, xcl_shim_ops_map/0, xcl_cs_p/1, xcl_cs_id/1, xcl_verdict_p/1, xcl_tcb_hi_p/1, xcl_tcb_hi_with_off/1, xcl_tcb_hi_off/1, xcl_ea_tcb_off/1, xcl_a64_tc_slot_tcb/1, xcl_a64_tcb_to_slot/1, xcl_a64_fast_save_off_p/1, xcl_shim_cs_regs/2, xcl_shim_cs_init/2, xcl_shim_cs_check/3, xcl_shim_tc_helper_track/4, xcl_shim_p8_req_mask/1, xcl_shim_inval_sb_tok/3, xcl_shim_p8_buf_load_err/4, xcl_shim_p8_tcb360_store/4, xcl_shim_p8_buf_store/6, xcl_shim_p8_track/4, xcl_shim_has_call_kind_p/4, xcl_shim_policy_with/3, xcl_shim_policy/2, xcl_shim_known_names/1, xcl_global_p/1, xcl_global_ci/1, xcl_global_with_ci/1, xcl_addr_sym_map_sec/2, xcl_addr_sym_map/1, xcl_elf_text_relas/4, xcl_shim_check_relas/10, xcl_shim_nargs/1, xcl_shim_stack_arg_ok_p/4, xcl_shim_ext_branch_kind/3, xcl_shim_call_kind/3, xcl_int_in_p/2, xcl_shim_tc_reg_err/3, xcl_shim_tc_helper_err/2, xcl_shim_fallthrough_ok_p/1, xcl_shim_step_call/3, xcl_shim_prop_catch/4, xcl_shim_step_op/4, xcl_x86_gs_dec/7, xcl_x86_lock_dec/6]).

%% Table of all 38 zero-copy C-ABI crypto exports: (c-sym fast-rt alien-export nargs).
xcl_shim_ops() ->
    [
        ["alien_aes128_gcm_seal", "rt_zc_aes128_gcm_seal_ctx", "crypto_cabi/alien-aes128-gcm-seal", 12],
        ["alien_aes128_gcm_open", "rt_zc_aes128_gcm_open_ctx", "crypto_cabi/alien-aes128-gcm-open", 12],
        [
            "alien_aes128_gcm_open_noclobb",
            "rt_zc_aes128_gcm_open_noclobb_ctx",
            "crypto_cabi/alien-aes128-gcm-open-noclobb",
            12
        ],
        ["alien_aes256_gcm_seal", "rt_zc_aes256_gcm_seal_ctx", "crypto_cabi/alien-aes256-gcm-seal", 12],
        ["alien_aes256_gcm_open", "rt_zc_aes256_gcm_open_ctx", "crypto_cabi/alien-aes256-gcm-open", 12],
        [
            "alien_aes256_gcm_open_noclobb",
            "rt_zc_aes256_gcm_open_noclobb_ctx",
            "crypto_cabi/alien-aes256-gcm-open-noclobb",
            12
        ],
        [
            "alien_chacha20_poly1305_seal",
            "rt_zc_chacha20_poly1305_seal_ctx",
            "crypto_cabi/alien-chacha20-poly1305-seal",
            12
        ],
        [
            "alien_chacha20_poly1305_open",
            "rt_zc_chacha20_poly1305_open_ctx",
            "crypto_cabi/alien-chacha20-poly1305-open",
            12
        ],
        [
            "alien_chacha20_poly1305_open_noclobb",
            "rt_zc_chacha20_poly1305_open_noclobb_ctx",
            "crypto_cabi/alien-chacha20-poly1305-open-noclobb",
            12
        ],
        ["alien_sha256", "rt_zc_sha256_raw", "crypto_cabi/alien-sha256", 4],
        ["alien_hmac_sha256", "rt_zc_hmac_sha256_raw", "crypto_cabi/alien-hmac-sha256", 6],
        ["alien_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw", "crypto_cabi/alien-hmac-sha256-trunc", 6],
        ["alien_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw", "crypto_cabi/alien-aes128-ecb-block", 6],
        ["alien_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw", "crypto_cabi/alien-aes256-ecb-block", 6],
        ["alien_chacha20_block", "rt_zc_chacha20_block_raw", "crypto_cabi/alien-chacha20-block", 7],
        ["alien_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw", "crypto_cabi/alien-chacha20-hp-mask", 6],
        ["alien_chacha20_xor", "rt_zc_chacha20_xor_raw", "crypto_cabi/alien-chacha20-xor", 9],
        [
            "alien_aes128_ecb_ctx_init",
            "rt_zc_aes128_ecb_ctx_init",
            "crypto_cabi/alien-aes128-ecb-ctx-init",
            3
        ],
        [
            "alien_aes128_ecb_ctx_encrypt_block",
            "rt_zc_aes128_ecb_ctx_encrypt_block",
            "crypto_cabi/alien-aes128-ecb-ctx-encrypt-block",
            5
        ],
        [
            "alien_aes128_ecb_ctx_hp_mask",
            "rt_zc_aes128_ecb_ctx_hp_mask",
            "crypto_cabi/alien-aes128-ecb-ctx-hp-mask",
            5
        ],
        [
            "alien_aes128_ecb_ctx_wipe",
            "rt_zc_aes128_ecb_ctx_wipe",
            "crypto_cabi/alien-aes128-ecb-ctx-wipe",
            1
        ],
        [
            "alien_aes256_ecb_ctx_init",
            "rt_zc_aes256_ecb_ctx_init",
            "crypto_cabi/alien-aes256-ecb-ctx-init",
            3
        ],
        [
            "alien_aes256_ecb_ctx_encrypt_block",
            "rt_zc_aes256_ecb_ctx_encrypt_block",
            "crypto_cabi/alien-aes256-ecb-ctx-encrypt-block",
            5
        ],
        [
            "alien_aes256_ecb_ctx_hp_mask",
            "rt_zc_aes256_ecb_ctx_hp_mask",
            "crypto_cabi/alien-aes256-ecb-ctx-hp-mask",
            5
        ],
        [
            "alien_aes256_ecb_ctx_wipe",
            "rt_zc_aes256_ecb_ctx_wipe",
            "crypto_cabi/alien-aes256-ecb-ctx-wipe",
            1
        ],
        [
            "alien_aes128_gcm_ctx_init",
            "rt_zc_aes128_gcm_ctx_init",
            "crypto_cabi/alien-aes128-gcm-ctx-init",
            3
        ],
        [
            "alien_aes128_gcm_ctx_seal",
            "rt_zc_aes128_gcm_ctx_seal_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-seal",
            11
        ],
        [
            "alien_aes128_gcm_ctx_open",
            "rt_zc_aes128_gcm_ctx_open_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-open",
            11
        ],
        [
            "alien_aes128_gcm_ctx_open_noclobb",
            "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
            "crypto_cabi/alien-aes128-gcm-ctx-open-noclobb",
            11
        ],
        [
            "alien_aes128_gcm_ctx_wipe",
            "rt_zc_aes128_gcm_ctx_wipe",
            "crypto_cabi/alien-aes128-gcm-ctx-wipe",
            1
        ],
        [
            "alien_aes256_gcm_ctx_init",
            "rt_zc_aes256_gcm_ctx_init",
            "crypto_cabi/alien-aes256-gcm-ctx-init",
            3
        ],
        [
            "alien_aes256_gcm_ctx_seal",
            "rt_zc_aes256_gcm_ctx_seal_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-seal",
            11
        ],
        [
            "alien_aes256_gcm_ctx_open",
            "rt_zc_aes256_gcm_ctx_open_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-open",
            11
        ],
        [
            "alien_aes256_gcm_ctx_open_noclobb",
            "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
            "crypto_cabi/alien-aes256-gcm-ctx-open-noclobb",
            11
        ],
        [
            "alien_aes256_gcm_ctx_wipe",
            "rt_zc_aes256_gcm_ctx_wipe",
            "crypto_cabi/alien-aes256-gcm-ctx-wipe",
            1
        ],
        [
            "alien_hkdf_sha256_extract",
            "rt_zc_hkdf_sha256_extract_raw",
            "crypto_cabi/alien-hkdf-sha256-extract",
            6
        ],
        [
            "alien_hkdf_sha256_expand",
            "rt_zc_hkdf_sha256_expand_raw",
            "crypto_cabi/alien-hkdf-sha256-expand",
            6
        ],
        [
            "alien_hkdf_sha256_expand_label",
            "rt_zc_hkdf_sha256_expand_label_raw",
            "crypto_cabi/alien-hkdf-sha256-expand-label",
            8
        ]
    ].

%% Build single-source-of-truth HAMT map `base-c-sym -> op-row` directly from `xcl-shim-ops` (O(1) per lookup, zero duplication).
% -spec xcl_shim_ops_map() -> map().
xcl_shim_ops_map() ->
    xav_list_fold(fun(M, Row) -> al_put(M, al_car(Row), Row) end, #{}, xcl_shim_ops()).

%% Linear fallback lookup for an entry in `xcl-shim-ops` by base C symbol name.
% local
% -spec xcl_shim_op_find_in(any(), string()) -> any().
xcl_shim_op_find_in(Rows, Base) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> nil;
        false -> case (caar(Rows) =:= Base) of
            true -> al_car(Rows);
            false -> xcl_shim_op_find_in(al_cdr(Rows), Base)
        end
    end.

%% Resolve `base` against precomputed `xcl-shim-ops-map` `smap` (O(1)) or directly from `xcl-shim-ops` (single source of truth).
% local
% -spec xcl_shim_op_lookup(string(), any()) -> any().
xcl_shim_op_lookup(Base, Smap) ->
    case is_map(Smap) of
        true -> maps:get(Base, Smap, nil);
        false -> xcl_shim_op_find_in(xcl_shim_ops(), Base)
    end.

%% True when `v` is an incoming callee-saved register / link-register identity (`k == 7`, `v >= 23`).
% -spec xcl_cs_p(integer()) -> boolean().
xcl_cs_p(V) ->
    (((V band 7) =:= 7) andalso (V >= 23)).

%% Encode incoming identity for register key `r`.
% -spec xcl_cs_id(integer()) -> integer().
xcl_cs_id(R) ->
    al_wrap((23 + al_wrap((8 * R)))).

%% True when `v` is a verdict-tainted scalar (`22` raw or `30` tagged-fixnum).
% -spec xcl_verdict_p(integer()) -> boolean().
xcl_verdict_p(V) ->
    ((V =:= 22) orelse (V =:= 30)).

%% True when `v` is a `TCB_HI` pointer (plain `51` or offset-tagged `51 + 64*(off+1)`).
% -spec xcl_tcb_hi_p(integer()) -> boolean().
xcl_tcb_hi_p(V) ->
    ((V band 63) =:= 51).

%% Tag `TCB_HI` with exact byte offset `off >= 0`.
% -spec xcl_tcb_hi_with_off(integer()) -> integer().
xcl_tcb_hi_with_off(Off) ->
    al_wrap((51 + al_wrap((64 * al_wrap((Off + 1)))))).

%% Extract exact TCB base offset from `TCB_HI(off)`, or -1 if untagged.
% -spec xcl_tcb_hi_off(integer()) -> integer().
xcl_tcb_hi_off(V) ->
    case (al_truthy(xcl_tcb_hi_p(V)) andalso (V > 51)) of
        true -> al_wrap(((V bsr 6) - 1));
        false -> -1
    end.

%% Exact byte offset into TCB for effective address `ea` (`sub == 11` or offset-tagged `TCB_HI`), or -1.
% -spec xcl_ea_tcb_off(any()) -> integer().
xcl_ea_tcb_off(Ea) ->
    case ((Ea =:= nil orelse Ea =:= []) orelse (not (al_at(Ea, 0) =:= 2))) of
        true -> -1;
        false ->
            D = al_at(Ea, 1),
            Sub = al_at(Ea, 2),
            case (Sub =:= 11) of
                true -> D;
                false -> case al_truthy(xcl_tcb_hi_p(Sub)) of
                    true -> Bo = xcl_tcb_hi_off(Sub),
                    case (Bo >= 0) of
                        true -> al_wrap((Bo + D));
                        false -> -1
                    end;
                    false -> -1
                end
            end
    end.

%% Canonical 15-slot AArch64 `TC_SAVE_BUF` slot index (`0..14`, `buf_off = 8*slot`) -> exact TCB byte offset, or -1.
% -spec xcl_a64_tc_slot_tcb(integer()) -> integer().
xcl_a64_tc_slot_tcb(Slot) ->
    case Slot of
        0 -> 208;
        1 -> 63392;
        2 -> 320;
        3 -> 504;
        4 -> 344;
        5 -> 352;
        6 -> 360;
        7 -> 376;
        8 -> 384;
        9 -> 392;
        10 -> 65496;
        11 -> 200;
        12 -> 216;
        13 -> 224;
        14 -> 70064;
        _ -> -1
    end.

%% Inverse of `xcl-a64-tc-slot-tcb`: exact TCB byte offset -> canonical `TC_SAVE_BUF` slot index `0..14`, or -1.
% -spec xcl_a64_tcb_to_slot(integer()) -> integer().
xcl_a64_tcb_to_slot(TcbOff) ->
    case TcbOff of
        208 -> 0;
        63392 -> 1;
        320 -> 2;
        504 -> 3;
        344 -> 4;
        352 -> 5;
        360 -> 6;
        376 -> 7;
        384 -> 8;
        392 -> 9;
        65496 -> 10;
        200 -> 11;
        216 -> 12;
        224 -> 13;
        70064 -> 14;
        _ -> -1
    end.

%% True when `d` is one of the 5 fast-path `TC_SAVE_BUF` byte offsets written unconditionally by `__xa_a64_tramp_entry`.
% -spec xcl_a64_fast_save_off_p(integer()) -> boolean().
xcl_a64_fast_save_off_p(D) ->
    ((D =:= 16) orelse (D =:= 24) orelse (D =:= 80) orelse (D =:= 96) orelse (D =:= 128)).

%% Callee-saved register keys tracked for identity preservation on shim policy `pol` (excluding `x28=TCB` on `pk >= 7`,
%% `x29` caller FP on `pk == 8`, and `x19..x22` GC nil-cleared by `catch-f`/`catch-r`).
% -spec xcl_shim_cs_regs(string(), any()) -> any().
xcl_shim_cs_regs(Arch, Pol) ->
    Pk = al_at(Pol, 0),
    Sub = case (al_len(Pol) > 2) of
        true -> al_at(Pol, 2);
        false -> nil
    end,
    case (Pk < 4) of
        true -> nil;
        false -> case (Arch =:= "aarch64") of
            true -> case (Pk =:= 7) of
                true -> [19, 20, 21, 22, 23, 24, 25, 26, 27, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47];
                false -> case ((Pk =:= 8) andalso ((Sub =:= 'catch-f') orelse (Sub =:= 'catch-r'))) of
                    true -> [23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47];
                    false -> case (Pk =:= 8) of
                        true -> [19, 20, 21, 22, 23, 24, 25, 26, 27, 30, 40, 41, 42, 43, 44, 45, 46, 47];
                        false -> [19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 40, 41, 42, 43, 44, 45, 46, 47]
                    end
                end
            end;
            false -> [3, 5, 12, 13, 14, 15]
        end
    end.

%% Initial `(key . cs-id)` entry bindings for shim policy `pol`.
% -spec xcl_shim_cs_init(string(), any()) -> any().
xcl_shim_cs_init(Arch, Pol) ->
    xcl_mapl(fun(R) -> al_cons(R, xcl_cs_id(R)) end, xcl_shim_cs_regs(Arch, Pol)).

%% Verify every callee-saved register (and `x30`, plus special pointer identities `x28`/`x29`/`x9` on AArch64
%% `pk 7..8` helpers) still holds its exact incoming identity at exit.
% -spec xcl_shim_cs_check(any(), integer(), any()) -> any().
xcl_shim_cs_check(Cx, I, St) ->
    Pol = maps:get("pol", Cx, nil),
    Pk = al_at(Pol, 0),
    Bad = xcl_shim_cs_bad(St, xcl_shim_cs_regs(maps:get("arch", Cx, nil), Pol), nil),
    Cx1 = case (Bad =:= nil orelse Bad =:= []) of
        true -> Cx;
        false ->
            xcl_err_k(
                Cx,
                I,
                "cs-id",
                ("callee-saved/link register not preserved at shim exit: " ++ string_join(xcl_mapl(fun(K) -> xcl_kname(Cx, K) end, Bad), ","))
            )
    end,
    case ((Pk =:= 7) andalso ((not (xcl_rv(St, 28) =:= 11)) orelse (not (xcl_rv(St, 9) =:= 35)))) of
        true -> xcl_err_k(Cx1, I, "cs-sp", "special pointer register (x28/x9) not preserved at TC helper exit");
        false -> case ((Pk =:= 8) andalso ((not (xcl_rv(St, 28) =:= 11)) orelse (not (xcl_rv(St, 29) =:= 59)))) of
            true -> xcl_err_k(
                Cx1,
                I,
                "cs-sp",
                "special pointer register (x28/x29) not preserved at outlined helper exit"
            );
            false -> Cx1
        end
    end.

%% Accumulate register keys in `ks` whose value in `st` does not equal `xcl-cs-id(k)`.
% local
xcl_shim_cs_bad(St, Ks, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> lists:reverse(Acc);
        false -> case (xcl_rv(St, al_car(Ks)) =:= xcl_cs_id(al_car(Ks))) of
            true -> xcl_shim_cs_bad(St, al_cdr(Ks), Acc);
            false -> xcl_shim_cs_bad(St, al_cdr(Ks), al_cons(al_car(Ks), Acc))
        end
    end.

%% Track exact canonical 15-slot `(buf_off, tcb_off)` transfers in `pk == 7` (`__xa_a64_tramp_tc_{save,rest}`):
%% `st[88]` holds the exact loaded canonical slot index `0..14` in `x16`; `st[87]` sets bit `s` ONLY when `x16`
%% is stored to the matching destination offset (`xcl-a64-tc-slot-tcb(s)` / `8*s`). Swapping any two slots fails.
% -spec xcl_shim_tc_helper_track(any(), any(), any(), string()) -> any().
xcl_shim_tc_helper_track(StPre, StPost, Ins, Sym) ->
    Mem = al_at(Ins, 4),
    Dsts = al_at(Ins, 2),
    Zd = case al_null(al_at(Ins, 8)) of
        true -> nil;
        false -> al_at(Ins, 8)
    end,
    Srcs = al_at(Ins, 3),
    Ea = case (Mem =:= nil orelse Mem =:= []) of
        true -> nil;
        false -> xcl_ea(StPre, Mem)
    end,
    SaveP = (Sym =:= "__xa_a64_tramp_tc_save"),
    RestP = (Sym =:= "__xa_a64_tramp_tc_rest"),
    case ((not (Ea =:= nil orelse Ea =:= [])) andalso
        (al_at(Ea, 0) =:= 2) andalso
        (al_at(Mem, 4) =:= 1) andalso
        (al_at(Mem, 3) =:= 8) andalso
        (Dsts =:= [16])) of
        true -> Sub = al_at(Ea, 2),
        D = al_at(Ea, 1),
        case (al_truthy(SaveP) andalso ((Sub =:= 11) orelse al_truthy(xcl_tcb_hi_p(Sub)))) of
            true -> xcl_set(StPost, 88, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(Ea)));
            false -> case (al_truthy(RestP) andalso
                (Sub =:= 35) andalso
                (D >= 0) andalso
                (D < 120) andalso
                ((D band 7) =:= 0)) of
                true -> xcl_set(StPost, 88, (D bsr 3));
                false -> xcl_set(StPost, 88, -1)
            end
        end;
        false -> case ((not (Ea =:= nil orelse Ea =:= [])) andalso
            (al_at(Ea, 0) =:= 2) andalso
            (al_at(Mem, 4) =:= 2) andalso
            (al_at(Mem, 3) =:= 8) andalso
            (Srcs =:= [16])) of
            true -> Sub_1 = al_at(Ea, 2),
            D_1 = al_at(Ea, 1),
            Tag = xcl_rv(StPre, 88),
            case (al_truthy(SaveP) andalso
                (Sub_1 =:= 35) andalso
                (D_1 >= 0) andalso
                (D_1 < 120) andalso
                ((D_1 band 7) =:= 0) andalso
                (Tag =:= (D_1 bsr 3))) of
                true -> xcl_set(StPost, 87, (xcl_rv(StPost, 87) bor al_wrap((1 bsl (Tag band 63)))));
                false -> case (al_truthy(RestP) andalso
                    ((Sub_1 =:= 11) orelse al_truthy(xcl_tcb_hi_p(Sub_1))) andalso
                    (Tag >= 0) andalso
                    (Tag < 15) andalso
                    (xcl_ea_tcb_off(Ea) =:= xcl_a64_tc_slot_tcb(Tag))) of
                    true -> xcl_set(StPost, 87, (xcl_rv(StPost, 87) bor al_wrap((1 bsl (Tag band 63)))));
                    false -> StPost
                end
            end;
            false -> case (al_truthy(xcl_int_in_p(16, Dsts)) orelse al_truthy(xcl_int_in_p(16, Zd))) of
                true -> xcl_set(StPost, 88, -1);
                false -> StPost
            end
        end
    end.

%% Required `st[87]` progress bitmask at `ret` for each AArch64 `pk == 8` outlined trampoline helper subkind.
%% Bits 0..14: exact TC slot transfers; 16: x9[128]; 17: TCB[70040]; 18: TCB[344/70016]; 19: TCB[352/70024];
%% 20: TCB[360/70048]; 21: TCB[208]; 22: restore-complete; 23: entry-save-complete; 24..26: err/arena/unw cleanup.
% -spec xcl_shim_p8_req_mask(any()) -> integer().
xcl_shim_p8_req_mask(Sub) ->
    case (Sub =:= entry) of
        true -> 12522508;
        false -> case (Sub =:= exit) of
            true -> 5111808;
            false -> case (Sub =:= 'catch-f') of
                true -> 120460300;
                false -> case (Sub =:= 'catch-r') of
                    true -> 123600896;
                    false -> -1
                end
            end
        end
    end.

%% Clear bitmask `bits` from `m`.
% local
% -spec xcl_bit_clr(integer(), integer()) -> integer().
xcl_bit_clr(M, Bits) ->
    (M band (-1 bxor Bits)).

%% Invalidate the active `'tramp-entry` save-buffer token in cell `-3` if `[lo, end)` overlaps `[blo, blo+120)` or `[blo+128, blo+136)`.
% -spec xcl_shim_inval_sb_tok(any(), integer(), integer()) -> any().
xcl_shim_inval_sb_tok(St, Lo, End) ->
    Bv3 = al_map_get_or(al_at(St, 1), -3, -1),
    Hit = case (xcl_k(Bv3) =:= 5) of
        true ->
            begin
                Blo = xcl_splo(Bv3),
                (((Lo < al_wrap((Blo + 120))) andalso (End > Blo)) orelse
                    ((Lo < al_wrap((Blo + 136))) andalso (End > al_wrap((Blo + 128)))))
            end;
        false -> nil
    end,
    case al_truthy(Hit) of
        true -> al_vec([al_at(St, 0), maps:remove(-3, al_at(St, 1))]);
        false -> St
    end.

%% Validate a load of width `w` at byte offset `d` from `TC_SAVE_BUF (35)` under `pol`, returning an error string or nil.
% -spec xcl_shim_p8_buf_load_err(any(), any(), integer(), integer()) -> any().
xcl_shim_p8_buf_load_err(St, Pol, D, W) ->
    Pk = case (Pol =:= nil orelse Pol =:= []) of
        true -> 0;
        false -> al_at(Pol, 0)
    end,
    Sub = case ((not (Pol =:= nil orelse Pol =:= [])) andalso (al_len(Pol) > 2)) of
        true -> al_at(Pol, 2);
        false -> nil
    end,
    case (Pk =:= 7) of
        true -> case ((D >= 0) andalso (al_wrap((D + W)) =< 120)) of
            true -> nil;
            false -> "TC save buffer load outside valid range"
        end;
        false -> case (not (Pk =:= 8)) of
            true -> "TC save buffer load outside valid range";
            false -> case (Sub =:= entry) of
                true -> "TC save buffer load forbidden in outlined entry helper";
                false -> case (not (((D >= 0) andalso (al_wrap((D + W)) =< 120)) orelse
                    ((D >= 128) andalso (al_wrap((D + W)) =< 136)))) of
                    true -> "TC save buffer load outside valid range";
                    false -> case ((Sub =:= 'catch-f') orelse ((Sub =:= exit) andalso (not (xcl_rv(St, 85) =:= 1)))) of
                        true -> FastOk = case case (W =:= 8) of true -> xcl_a64_fast_save_off_p(D); false -> nil end of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (W =:= 16) of
                                    true ->
                                        case al_truthy(xcl_a64_fast_save_off_p(D)) of
                                            true ->
                                                xcl_a64_fast_save_off_p(al_wrap((D + 8)));
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end,
                        case al_truthy(FastOk) of
                            true -> nil;
                            false -> case (Sub =:= exit) of
                                true -> "non-fast-slot TC save buffer load without proven buf[128] != 0";
                                false -> "TC save buffer load outside fast-path slots in catch_f"
                            end
                        end;
                        false -> nil
                    end
                end
            end
        end
    end.

%% Validate a `pk == 8` `'entry` store overlapping `[TCB+360..368)` (`TCB_TRAP_IP`): requires exact 8B `x11` (`catch_f`)
%% when `buf[128] == 0` (after 4 fast slots) and exact 8B `x12` (`catch_r`) when `buf[128] != 0` (after all 15 slots).
% -spec xcl_shim_p8_tcb360_store(any(), integer(), integer(), integer()) -> any().
xcl_shim_p8_tcb360_store(St, D, W, V) ->
    Fl = xcl_rv(St, 85),
    M = xcl_rv(St, 87),
    case (not ((D =:= 360) andalso (W =:= 8))) of
        true -> al_cons(St, "partial or misaligned store to TCB trap IP [TCB+360]");
        false -> case (Fl =:= 3) of
            true -> case (not (V =:= 155)) of
                true -> al_cons(St, "outlined entry fast path (buf[128]==0) must store incoming x11 (catch_f) to TCB[360]");
                false -> case (not ((M band 5132) =:= 5132)) of
                    true -> al_cons(St, "outlined entry fast path must save all 4 fast TC slots before storing x11 (catch_f) to TCB[360]");
                    false -> [xcl_set(St, 87, (M bor 1048576))]
                end
            end;
            false -> case (Fl =:= 1) of
                true -> case (not (V =:= 219)) of
                    true -> al_cons(St, "outlined entry reentrant path (buf[128]!=0) must store incoming x12 (catch_r) to TCB[360]");
                    false -> case (not ((M band 32767) =:= 32767)) of
                        true -> al_cons(St, "outlined entry reentrant path must save all 15 TC slots before storing x12 (catch_r) to TCB[360]");
                        false -> [xcl_set(St, 87, (M bor 1048576))]
                    end
                end;
                false -> al_cons(St, "outlined entry must write buf[128] (0 or !=0) before storing catch handler to TCB[360]")
            end
        end
    end.

%% Validate a `pk == 8` store to `TC_SAVE_BUF (35)`: allowed only in `'entry`, tracking exact `buf[128]` (`st[85]`)
%% and clearing overwritten slot bits (so only matching `xcl-shim-p8-track` TCB->buf transfers re-set them).
% -spec xcl_shim_p8_buf_store(any(), integer(), integer(), integer(), boolean(), any()) -> any().
xcl_shim_p8_buf_store(St, D, W, V, PubSc, Sub) ->
    M0 = xcl_rv(St, 87),
    Fl = xcl_rv(St, 85),
    case (not (Sub =:= entry)) of
        true -> al_cons(St, "TC save buffer store forbidden outside outlined entry helper");
        false -> case ((D =:= 128) andalso (W =:= 8)) of
            true -> case (V =:= xcl_pv(0)) of
                true -> [xcl_set(xcl_set(St, 85, 3), 87, (xcl_bit_clr(M0, 1048576) bor 8454144))];
                false -> case ((V =:= 6) orelse (V =:= 14)) of
                    true -> M1 = (xcl_bit_clr(M0, 9437184) bor 65536),
                    M2 = case ((M1 band 32767) =:= 32767) of
                        true -> (M1 bor 8388608);
                        false -> M1
                    end,
                    [xcl_set(xcl_set(St, 85, 1), 87, M2)];
                    false -> al_cons(xcl_set(xcl_set(St, 85, 2), 87, xcl_bit_clr(M0, 9502720)), "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag")
                end
            end;
            false -> case ((D < 136) andalso (al_wrap((D + W)) > 128)) of
                true -> al_cons(St, "outlined entry buf[128] store must be an 8-byte exact 0 or nonzero flag");
                false -> case (not ((D >= 0) andalso (al_wrap((D + W)) =< 120))) of
                    true -> al_cons(St, "TC save buffer store outside valid range");
                    false -> case (not (((D =:= 0) andalso ((V =:= 19) orelse al_truthy(PubSc))) orelse
                        ((D =:= 48) andalso (al_truthy(xcl_global_p(V)) orelse al_truthy(PubSc))) orelse
                        al_truthy(PubSc))) of
                        true -> al_cons(St, "invalid value stored to TC save buffer");
                        false -> S0 = (D bsr 3),
                        S1 = (al_wrap((D + al_wrap((W - 1)))) bsr 3),
                        Smask = al_wrap((al_wrap((1 bsl (al_wrap((S1 + 1)) band 63))) - al_wrap((1 bsl (S0 band 63))))),
                        Clr = case (Fl =:= 1) of
                            true -> (Smask bor 9437184);
                            false -> Smask
                        end,
                        [xcl_set(St, 87, xcl_bit_clr(M0, Clr))]
                    end
                end
            end
        end
    end.

%% Map an exact TCB control-store offset to its `pk == 8` progress bit for helper subkind `sub`, or 0.
% local
% -spec xcl_shim_p8_tcb_bit(any(), integer()) -> integer().
xcl_shim_p8_tcb_bit(Sub, To) ->
    case (To =:= 70040) of
        true -> 131072;
        false -> case (To =:= 208) of
            true -> case (Sub =:= 'catch-r') of
                true -> 0;
                false -> 2097152
            end;
            false -> case (Sub =:= entry) of
                true -> case (To =:= 344) of
                    true -> 262144;
                    false -> case (To =:= 352) of
                        true -> 524288;
                        false -> 0
                    end
                end;
                false -> case (To =:= 70016) of
                    true -> 262144;
                    false -> case (To =:= 70024) of
                        true -> 524288;
                        false -> case ((Sub =:= 'catch-r') andalso (To =:= 70048)) of
                            true -> 1048576;
                            false -> 0
                        end
                    end
                end
            end
        end
    end.

%% Track exact `TC_SAVE_BUF` slot transfers and TCB control stores in `pk == 8` (`__xa_a64_tramp_{entry,exit,catch_*}`).
xcl_shim_p8_track(StPre, StPost, Ins, Sub) ->
    Mem = al_at(Ins, 4),
    Dsts = al_at(Ins, 2),
    Zd = case al_null(al_at(Ins, 8)) of
        true -> nil;
        false -> al_at(Ins, 8)
    end,
    Srcs = al_at(Ins, 3),
    Ea = case (Mem =:= nil orelse Mem =:= []) of
        true -> nil;
        false -> xcl_ea(StPre, Mem)
    end,
    EntP = (Sub =:= entry),
    RstP = ((Sub =:= exit) orelse (Sub =:= 'catch-f')),
    case ((not (Ea =:= nil orelse Ea =:= [])) andalso
        (al_at(Ea, 0) =:= 2) andalso
        (al_at(Mem, 4) =:= 1) andalso
        (al_at(Mem, 3) =:= 8) andalso
        (Dsts =:= [16])) of
        true -> S = al_at(Ea, 2),
        D = al_at(Ea, 1),
        case (al_truthy(EntP) andalso ((S =:= 11) orelse al_truthy(xcl_tcb_hi_p(S)))) of
            true -> xcl_set(StPost, 88, xcl_a64_tcb_to_slot(xcl_ea_tcb_off(Ea)));
            false -> case (al_truthy(RstP) andalso
                (S =:= 35) andalso
                (D >= 0) andalso
                (D < 120) andalso
                ((D band 7) =:= 0)) of
                true -> xcl_set(StPost, 88, (D bsr 3));
                false -> xcl_set(StPost, 88, -1)
            end
        end;
        false -> case ((not (Ea =:= nil orelse Ea =:= [])) andalso
            (al_at(Ea, 0) =:= 2) andalso
            (al_at(Mem, 4) =:= 2) andalso
            (al_at(Mem, 3) =:= 8)) of
            true -> S_1 = al_at(Ea, 2),
            D_1 = al_at(Ea, 1),
            Tag = xcl_rv(StPre, 88),
            M0 = xcl_rv(StPost, 87),
            case (al_truthy(EntP) andalso
                (S_1 =:= 35) andalso
                (D_1 >= 0) andalso
                (D_1 < 120) andalso
                ((D_1 band 7) =:= 0) andalso
                (Srcs =:= [16]) andalso
                (Tag =:= (D_1 bsr 3))) of
                true -> M1 = (M0 bor al_wrap((1 bsl (Tag band 63)))),
                xcl_set(
                    StPost,
                    87,
                    case ((M1 band 32767) =:= 32767) of
                        true -> (M1 bor 8388608);
                        false -> M1
                    end
                );
                false -> case ((S_1 =:= 11) orelse al_truthy(xcl_tcb_hi_p(S_1))) of
                    true -> To = xcl_ea_tcb_off(Ea),
                    Cb = xcl_shim_p8_tcb_bit(Sub, To),
                    Sb = case (al_truthy(RstP) andalso
                        (Srcs =:= [16]) andalso
                        (Tag >= 0) andalso
                        (Tag < 15) andalso
                        (To =:= xcl_a64_tc_slot_tcb(Tag))) of
                        true -> al_wrap((1 bsl (Tag band 63)));
                        false -> 0
                    end,
                    M1_1 = (M0 bor (Cb bor Sb)),
                    M2 = case ((Sub =:= exit) andalso (xcl_rv(StPre, 85) =:= 3) andalso ((M1_1 band 2102284) =:= 2102284)) of
                        true -> (M1_1 bor 4194304);
                        false -> M1_1
                    end,
                    case (M2 =:= M0) of
                        true -> StPost;
                        false -> xcl_set(StPost, 87, M2)
                    end;
                    false -> StPost
                end
            end;
            false -> case (al_truthy(xcl_int_in_p(16, Dsts)) orelse al_truthy(xcl_int_in_p(16, Zd))) of
                true -> xcl_set(StPost, 88, -1);
                false -> StPost
            end
        end
    end.

%% True when decoded instruction map `im[0..n)` contains an allowlisted call with tag `want-ck`.
% -spec xcl_shim_has_call_kind_p(any(), integer(), integer(), any()) -> boolean().
xcl_shim_has_call_kind_p(Im, I, N, WantCk) ->
    case (I >= N) of
        true -> nil;
        false -> case al_truthy(begin
            Ins = maps:get(I, Im, nil),
            ((not (Ins =:= nil orelse Ins =:= [])) andalso
                (al_at(Ins, 1) =:= 18) andalso
                (al_at(Ins, 10) =:= WantCk))
        end) of
            true -> true;
            false -> xcl_shim_has_call_kind_p(Im, al_wrap((I + 1)), N, WantCk)
        end
    end.

%% Resolve shim policy (vec pk 0 op-row) using optional precomputed `smap` (`xcl-shim-ops-map`), or nil.
% -spec xcl_shim_policy_with(string(), string(), any()) -> any().
xcl_shim_policy_with(Arch, Name, Smap) ->
    case ((Arch =:= "aarch64") andalso
        ((Name =:= "__xa_a64_tramp_tc_save") orelse (Name =:= "__xa_a64_tramp_tc_rest"))) of
        true -> al_vec([7, 0, nil]);
        false -> case ((Arch =:= "aarch64") andalso (Name =:= "__xa_a64_tramp_entry")) of
            true -> al_vec([8, 0, entry]);
            false -> case ((Arch =:= "aarch64") andalso (Name =:= "__xa_a64_tramp_exit")) of
                true -> al_vec([8, 0, exit]);
                false -> case ((Arch =:= "aarch64") andalso (Name =:= "__xa_a64_tramp_catch_f")) of
                    true -> al_vec([8, 0, 'catch-f']);
                    false -> case ((Arch =:= "aarch64") andalso (Name =:= "__xa_a64_tramp_catch_r")) of
                        true -> al_vec([8, 0, 'catch-r']);
                        false -> case ((al_len(Name) > 11) andalso (al_sub(Name, 0, 11) =:= "xa_lf_fast_")) of
                            true -> Row = xcl_shim_op_lookup(al_sub(Name, 11, al_len(Name)), Smap),
                            case (Row =:= nil orelse Row =:= []) of
                                true -> nil;
                                false -> al_vec([5, 0, Row])
                            end;
                            false -> case ((al_len(Name) > 11) andalso (al_sub(Name, 0, 11) =:= "xa_lf_slow_")) of
                                true -> Row_1 = xcl_shim_op_lookup(al_sub(Name, 11, al_len(Name)), Smap),
                                case (Row_1 =:= nil orelse Row_1 =:= []) of
                                    true -> nil;
                                    false -> al_vec([6, 0, Row_1])
                                end;
                                false -> Row_2 = xcl_shim_op_lookup(Name, Smap),
                                case (Row_2 =:= nil orelse Row_2 =:= []) of
                                    true -> nil;
                                    false -> al_vec([4, 0, Row_2])
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Resolve shim policy (vec pk 0 op-row) for a C-ABI shim or AArch64 TC/outlined trampoline helper, or nil.
% -spec xcl_shim_policy(string(), string()) -> any().
xcl_shim_policy(Arch, Name) ->
    xcl_shim_policy_with(Arch, Name, nil).

%% List of all C-ABI shim symbol names (plus AArch64 TC and outlined trampoline helpers) for default `--ct-leaf` discovery.
% -spec xcl_shim_known_names(string()) -> any().
xcl_shim_known_names(Arch) ->
    xcl_shim_known_loop(
        xcl_shim_ops(),
        case (Arch =:= "aarch64") of
            true ->
                [
                    "__xa_a64_tramp_entry",
                    "__xa_a64_tramp_exit",
                    "__xa_a64_tramp_catch_f",
                    "__xa_a64_tramp_catch_r",
                    "__xa_a64_tramp_tc_save",
                    "__xa_a64_tramp_tc_rest"
                ];
            false -> nil
        end
    ).

%% Accumulate `(base xa_lf_fast_<base> xa_lf_slow_<base>)` for every row of `xcl-shim-ops`.
% local
xcl_shim_known_loop(Rows, Acc) ->
    case (Rows =:= nil orelse Rows =:= []) of
        true -> Acc;
        false ->
            B = caar(Rows),
            xcl_shim_known_loop(al_cdr(Rows), [B | [("xa_lf_fast_" ++ B) | al_cons(("xa_lf_slow_" ++ B), Acc)]])
    end.

%% True when `v` is a `GLOBAL` pointer (plain `27` or catch-tagged `27 + 64*(ci+1)`).
% -spec xcl_global_p(integer()) -> boolean().
xcl_global_p(V) ->
    ((V band 63) =:= 27).

%% Extract catch-handler instruction index from a catch-tagged `GLOBAL(ci)`, or -1 if untagged.
% -spec xcl_global_ci(integer()) -> integer().
xcl_global_ci(V) ->
    case (al_truthy(xcl_global_p(V)) andalso (V > 27)) of
        true -> al_wrap(((V bsr 6) - 1));
        false -> -1
    end.

%% Tag `GLOBAL` with catch-handler instruction index `ci` (`ci >= 0`).
% -spec xcl_global_with_ci(integer()) -> integer().
xcl_global_with_ci(Ci) ->
    al_wrap((27 + al_wrap((64 * al_wrap((Ci + 1)))))).

%% Build a section-scoped reverse map `(addr -> sym-name | 'dup)` over executable symbols in section `want-shndx`
%% (or all executable sections when `want-shndx < 0` on linked ELFs). Collisions record `'dup` fail-closed.
% -spec xcl_addr_sym_map_sec(any(), integer()) -> any().
xcl_addr_sym_map_sec(Syms, WantShndx) ->
    al_map_fold(fun(Acc, Nm, E) -> case ((is_tuple(E) andalso element(1, E) =:= al_vec) andalso
        ((WantShndx < 0) orelse ((al_len(E) > 3) andalso (al_at(E, 3) =:= WantShndx)))) of
        true ->
            A = al_at(E, 1),
            Prev = maps:get(A, Acc, nil),
            Nv = case (Prev =:= nil orelse Prev =:= []) of
                true -> Nm;
                false -> case (Prev =:= Nm) of
                    true -> Nm;
                    false -> dup
                end
            end,
            al_put(Acc, A, Nv);
        false -> Acc
    end end, #{}, Syms).

%% Backwards-compatible wrapper over `xcl-addr-sym-map-sec` without section filtering.
xcl_addr_sym_map(Syms) ->
    xcl_addr_sym_map_sec(Syms, -1).

%% Find section index matching `name` in ELF section header string table with strict bounds checking, or -1.
% local
% -spec xcl_find_sec_named(string(), integer(), integer(), integer(), integer(), string()) -> integer().
xcl_find_sec_named(S, Shoff, Shnum, ShstrOff, I, Name) ->
    case (I >= Shnum) of
        true -> -1;
        false ->
            Noff = bytes_u32_at(S, al_wrap((Shoff + al_wrap((I * 64))))),
            P = al_wrap((ShstrOff + Noff)),
            case ((Noff >= 0) andalso (P < al_len(S)) andalso (xcl_cstr(S, P) =:= Name)) of
                true -> I;
                false -> xcl_find_sec_named(S, Shoff, Shnum, ShstrOff, al_wrap((I + 1)), Name)
            end
    end.

%% Collect ALL `SHT_RELA` (and fail-closed `SHT_REL`) sections by their `sh_info` target section index, resolving
%% each `SHT_RELA` section via its own validated `sh_link` `SHT_SYMTAB` and validating all `sh_entsize == 24` fields.
%% Returns `(vec etype sec-map)` where `sec-map[shndx]` is the relocation list, `'bad`, or `'rel-bad`.
% -spec xcl_elf_text_relas(string(), integer(), integer(), integer()) -> any().
xcl_elf_text_relas(S, Shoff, Shnum, Etype) ->
    SymIdx = xcl_find_symtab(S, Shoff, 0, Shnum),
    case (SymIdx < 0) of
        true -> al_vec([Etype, #{}]);
        false ->
            Ssh = xcl_shdr(S, Shoff, SymIdx),
            Soff = al_at(Ssh, 3),
            Ssz = al_at(Ssh, 4),
            Sent = al_at(Ssh, 7),
            case ((Soff < 0) orelse
                (Ssz < 0) orelse
                (not (Sent =:= 24)) orelse
                (not (al_mod(Ssz, 24) =:= 0)) orelse
                (al_wrap((Soff + Ssz)) > al_len(S))) of
                true -> al_vec([Etype, bad]);
                false -> al_vec([Etype, xcl_elf_sec_relas_loop(S, Shoff, Shnum, SymIdx, 0, #{})])
            end
    end.

%% Walk all section headers 0..shnum-1, indexing every `SHT_RELA (4)` / `SHT_REL (9)` section by `sh_info` and
%% validating each `SHT_RELA`'s own `sh_link` symbol table and `sh_entsize == 24`.
% local
% -spec xcl_elf_sec_relas_loop(string(), integer(), integer(), integer(), integer(), any()) -> any().
xcl_elf_sec_relas_loop(S, Shoff, Shnum, SymIdx, I, Acc) ->
    case (I >= Shnum) of
        true -> Acc;
        false ->
            Sh = xcl_shdr(S, Shoff, I),
            Sty = al_at(Sh, 0),
            Roff = al_at(Sh, 3),
            Rsz = al_at(Sh, 4),
            Lk = al_at(Sh, 5),
            Info = al_at(Sh, 6),
            Rent = al_at(Sh, 7),
            case (Sty =:= 9) of
                true -> xcl_elf_sec_relas_loop(S, Shoff, Shnum, SymIdx, al_wrap((I + 1)), al_put(Acc, Info, 'rel-bad'));
                false -> case (Sty =:= 4) of
                    true -> Prev = maps:get(Info, Acc, nil),
                    LkOk = ((Lk >= 0) andalso (Lk < Shnum) andalso (Lk =:= SymIdx)),
                    Lsh = case al_truthy(LkOk) of
                        true -> xcl_shdr(S, Shoff, Lk);
                        false -> nil
                    end,
                    LOk = case al_truthy(LkOk) of
                        true ->
                            ((al_at(Lsh, 0) =:= 2) andalso
                                (al_at(Lsh, 7) =:= 24) andalso
                                (al_at(Lsh, 3) >= 0) andalso
                                (al_at(Lsh, 4) >= 0) andalso
                                (al_mod(al_at(Lsh, 4), 24) =:= 0) andalso
                                (al_wrap((al_at(Lsh, 3) + al_at(Lsh, 4))) =< al_len(S)));
                        false -> nil
                    end,
                    ROk = ((Rent =:= 24) andalso
                        (Roff >= 0) andalso
                        (Rsz >= 0) andalso
                        (al_mod(Rsz, 24) =:= 0) andalso
                        (al_wrap((Roff + Rsz)) =< al_len(S))),
                    case ((Prev =:= bad) orelse
                        (Prev =:= 'rel-bad') orelse
                        (not al_truthy(LOk)) orelse
                        (not al_truthy(ROk))) of
                        true -> xcl_elf_sec_relas_loop(S, Shoff, Shnum, SymIdx, al_wrap((I + 1)), al_put(Acc, Info, bad));
                        false ->
                            Rs = xcl_elf_rela_loop(
                                S,
                                Roff,
                                al_wrap(al_div(Rsz, 24)),
                                al_at(Lsh, 3),
                                al_wrap(al_div(al_at(Lsh, 4), 24)),
                                0,
                                nil
                            ),
                            xcl_elf_sec_relas_loop(
                                S,
                                Shoff,
                                Shnum,
                                SymIdx,
                                al_wrap((I + 1)),
                                al_put(Acc, Info, case (Prev =:= nil orelse Prev =:= []) of
                                    true -> Rs;
                                    false -> xav_append_fast(Prev, Rs)
                                end)
                            )
                    end;
                    false -> xcl_elf_sec_relas_loop(S, Shoff, Shnum, SymIdx, al_wrap((I + 1)), Acc)
                end
            end
    end.

%% Scan every `.rela.text` entry safely using `bytes-u32-at` (`r_type`, `r_sym`) and signed `bytes-i64-at` (`r_addend`).
% local
% -spec xcl_elf_rela_loop(string(), integer(), integer(), integer(), integer(), integer(), any()) -> any().
xcl_elf_rela_loop(S, Roff, Rn, Soff, Sn, I, Acc) ->
    case (I >= Rn) of
        true -> lists:reverse(Acc);
        false ->
            E = al_wrap((Roff + al_wrap((I * 24)))),
            Off = bytes_u64_at(S, E),
            Rt = bytes_u32_at(S, al_wrap((E + 8))),
            Si = bytes_u32_at(S, al_wrap((E + 12))),
            Addend = bytes_i64_at(S, al_wrap((E + 16))),
            case (not (al_truthy(fixnump(Off)) andalso
                al_truthy(fixnump(Addend)) andalso
                (Off >= 0) andalso
                (Si >= 0) andalso
                (Si < Sn))) of
                true ->
                    xcl_elf_rela_loop(
                        S,
                        Roff,
                        Rn,
                        Soff,
                        Sn,
                        al_wrap((I + 1)),
                        al_cons(al_vec([-1, Rt, -1, -1, 0, 0]), Acc)
                    );
                false ->
                    Se = al_wrap((Soff + al_wrap((Si * 24)))),
                    StType = (al_at(S, al_wrap((Se + 4))) band 15),
                    StShndx = bytes_u16_at(S, al_wrap((Se + 6))),
                    StVal = bytes_u64_at(S, al_wrap((Se + 8))),
                    case (not al_truthy(fixnump(StVal))) of
                        true ->
                            xcl_elf_rela_loop(
                                S,
                                Roff,
                                Rn,
                                Soff,
                                Sn,
                                al_wrap((I + 1)),
                                al_cons(al_vec([Off, Rt, -1, -1, 0, 0]), Acc)
                            );
                        false ->
                            xcl_elf_rela_loop(
                                S,
                                Roff,
                                Rn,
                                Soff,
                                Sn,
                                al_wrap((I + 1)),
                                al_cons(al_vec([Off, Rt, StType, StShndx, StVal, Addend]), Acc)
                            )
                    end
            end
    end.

%% Binary search `im[lo..hi]` (strictly sorted by byte offset `ins[11]`) for instruction containing `rel-off`, or -1.
% local
% -spec xcl_find_ins_bsearch(any(), integer(), integer(), integer()) -> integer().
xcl_find_ins_bsearch(Im, Lo, Hi, RelOff) ->
    case (Lo > Hi) of
        true -> -1;
        false ->
            Mid = (al_wrap((Lo + Hi)) bsr 1),
            Ins = maps:get(Mid, Im, nil),
            Ioff = al_at(Ins, 11),
            Ilen = al_at(Ins, 0),
            case (RelOff < Ioff) of
                true -> xcl_find_ins_bsearch(Im, Lo, al_wrap((Mid - 1)), RelOff);
                false -> case (RelOff >= al_wrap((Ioff + Ilen))) of
                    true -> xcl_find_ins_bsearch(Im, al_wrap((Mid + 1)), Hi, RelOff);
                    false -> Mid
                end
            end
    end.

%% Find the instruction index containing byte offset `rel-off` (`0 <= rel-off < size`) in O(1) exact / O(log N) interior, or -1.
% local
% -spec xcl_find_ins_at_off(any(), any(), integer(), integer()) -> integer().
xcl_find_ins_at_off(Im, Om, N, RelOff) ->
    Exact = maps:get(RelOff, Om, nil),
    case al_truthy(fixnump(Exact)) of
        true -> Exact;
        false -> xcl_find_ins_bsearch(Im, 0, al_wrap((N - 1)), RelOff)
    end.

%% Validate EVERY `SHT_RELA` relocation targeting `sym-shndx` overlapping `[addr, addr + size)` in an `ET_REL` object
%% (fail closed on any branch/call relocation, `SHT_REL`, symbol-targeted relocation, or unexpected type) and extract
%% intra-function catch leaders for slow shims (`pk == 6`). Returns `(vec catch-map catch-leaders errs)`.
% -spec xcl_shim_check_relas(any(), integer(), any(), any(), integer(), integer(), integer(), string(), integer(), any()) -> any().
xcl_shim_check_relas(RelInfo, SymShndx, Im, Om, N, Addr, Size, Arch, Pk, Asym) ->
    case ((RelInfo =:= nil orelse RelInfo =:= []) orelse
        (not (is_tuple(RelInfo) andalso element(1, RelInfo) =:= al_vec))) of
        true -> al_vec([#{}, nil, nil]);
        false ->
            Etype = al_at(RelInfo, 0),
            SecMap = al_at(RelInfo, 1),
            case (not (Etype =:= 1)) of
                true -> al_vec([#{}, nil, nil]);
                false -> case (SecMap =:= bad) of
                    true -> al_vec([#{}, nil, [": corrupt relocation/symtab section in ET_REL object"]]);
                    false -> case (SymShndx < 0) of
                        true -> al_vec([#{}, nil, nil]);
                        false -> Relas = maps:get(SymShndx, SecMap, nil),
                        case (Relas =:= bad) of
                            true -> al_vec([#{}, nil, [": corrupt SHT_RELA section in ET_REL object"]]);
                            false -> case (Relas =:= 'rel-bad') of
                                true -> al_vec([#{}, nil, [": unsupported SHT_REL section targeting shim section (fail closed)"]]);
                                false -> xcl_shim_rela_loop(
                                    Relas,
                                    SymShndx,
                                    Im,
                                    Om,
                                    N,
                                    Addr,
                                    al_wrap((Addr + Size)),
                                    Arch,
                                    Pk,
                                    Asym,
                                    #{},
                                    #{},
                                    nil,
                                    nil
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Conservative byte width patched by ELF64 relocation type `rt` on `arch` (used for boundary-overlap detection).
% local
% -spec xcl_rela_patch_width(string(), integer()) -> integer().
xcl_rela_patch_width(Arch, Rt) ->
    case (Rt =:= 0) of
        true -> 0;
        false -> case (Arch =:= "aarch64") of
            true -> case ((Rt =:= 258) orelse (Rt =:= 262) orelse ((Rt >= 273) andalso (Rt =< 313))) of
                true -> 4;
                false -> 8
            end;
            false -> case ((Rt =:= 14) orelse (Rt =:= 15)) of
                true -> 1;
                false -> case ((Rt =:= 12) orelse (Rt =:= 13)) of
                    true -> 2;
                    false -> case ((Rt =:= 2) orelse
                        (Rt =:= 3) orelse
                        (Rt =:= 4) orelse
                        (Rt =:= 9) orelse
                        (Rt =:= 10) orelse
                        (Rt =:= 11) orelse
                        (Rt =:= 41) orelse
                        (Rt =:= 42)) of
                        true -> 4;
                        false -> 8
                    end
                end
            end
        end
    end.

%% True when relocation `(rt, st-ty, st-sh)` at symbol-relative offset `rel-off` patches the exact allowed operand field
%% of decoded instruction `ins` (`ioff..ioff+ilen`) without straddling instructions or touching opcodes.
% local
% -spec xcl_shim_rela_field_ok_p(boolean(), integer(), integer(), integer(), integer(), integer(), integer(), any()) -> boolean().
xcl_shim_rela_field_ok_p(A64, Rt, StTy, StSh, TextIdx, RelOff, Pwid, Ins) ->
    case ((Ins =:= nil orelse Ins =:= []) orelse (not (StTy =:= 3))) of
        true -> nil;
        false ->
            Op = al_at(Ins, 1),
            Mem = al_at(Ins, 4),
            Txt = al_at(Ins, 6),
            Ioff = al_at(Ins, 11),
            Ilen = al_at(Ins, 0),
            case (RelOff >= Ioff) of
                true ->
                    case (al_wrap((RelOff + Pwid)) =< al_wrap((Ioff + Ilen))) of
                        true ->
                            case al_truthy(A64) of
                                true ->
                                    ((RelOff =:= Ioff) andalso
                                        (Ilen =:= 4) andalso
                                        (((Rt =:= 275) andalso (Op =:= 12) andalso (Txt =:= "adrp")) orelse
                                            ((Rt =:= 277) andalso (Op =:= 11) andalso (Txt =:= "add"))));
                                false ->
                                    ((Rt =:= 2) andalso
                                        (Pwid =:= 4) andalso
                                        (RelOff =:= al_wrap((al_wrap((Ioff + Ilen)) - 4))) andalso
                                        (not (Mem =:= nil orelse Mem =:= [])) andalso
                                        (al_at(Mem, 0) =:= -2) andalso
                                        ((Op =:= 12) orelse (Op =:= 1) orelse ((Op =:= 0) andalso (Txt =:= "mov"))) andalso
                                        ((not (StSh =:= TextIdx)) orelse (Op =:= 12)))
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Fold `SHT_RELA` records whose patch span `[roff, roff+pwid)` overlaps `[addr, end)`, validating each relocation.
% local
% -spec xcl_shim_rela_loop(any(), integer(), any(), any(), integer(), integer(), integer(), string(), integer(), any(), any(), any(), any(), any()) -> any().
xcl_shim_rela_loop(Relas, TextIdx, Im, Om, N, Addr, End, Arch, Pk, Asym, Cm, Lset, Leaders, Errs) ->
    case (Relas =:= nil orelse Relas =:= []) of
        true -> al_vec([Cm, Leaders, lists:reverse(Errs)]);
        false ->
            R = al_car(Relas),
            Roff = al_at(R, 0),
            Rt = al_at(R, 1),
            StTy = al_at(R, 2),
            StSh = al_at(R, 3),
            StVal = al_at(R, 4),
            Addend = al_at(R, 5),
            Pwid = xcl_rela_patch_width(Arch, Rt),
            Rend = case (Roff < 0) of
                true -> -1;
                false -> al_wrap((Roff + Pwid))
            end,
            case (Roff < 0) of
                true -> xcl_shim_rela_loop(
                    al_cdr(Relas),
                    TextIdx,
                    Im,
                    Om,
                    N,
                    Addr,
                    End,
                    Arch,
                    Pk,
                    Asym,
                    Cm,
                    Lset,
                    Leaders,
                    al_cons(": malformed SHT_RELA entry (out-of-range offset/sym/addend)", Errs)
                );
                false -> case ((Pwid =< 0) orelse (Roff >= End) orelse (Rend =< Addr)) of
                    true -> xcl_shim_rela_loop(
                        al_cdr(Relas),
                        TextIdx,
                        Im,
                        Om,
                        N,
                        Addr,
                        End,
                        Arch,
                        Pk,
                        Asym,
                        Cm,
                        Lset,
                        Leaders,
                        Errs
                    );
                    false -> case ((Roff < Addr) orelse (Rend > End)) of
                        true -> xcl_shim_rela_loop(
                            al_cdr(Relas),
                            TextIdx,
                            Im,
                            Om,
                            N,
                            Addr,
                            End,
                            Arch,
                            Pk,
                            Asym,
                            Cm,
                            Lset,
                            Leaders,
                            al_cons((": SHT_RELA patch span [0x" ++ xcl_hex(Roff) ++ "..0x" ++ xcl_hex(Rend) ++ ") partially overlaps audited symbol boundary"), Errs)
                        );
                        false -> RelOff = al_wrap((Roff - Addr)),
                        Ii = xcl_find_ins_at_off(Im, Om, N, RelOff),
                        Ins = case (Ii >= 0) of
                            true -> maps:get(Ii, Im, nil);
                            false -> nil
                        end,
                        Op = case (Ins =:= nil orelse Ins =:= []) of
                            true -> -1;
                            false -> al_at(Ins, 1)
                        end,
                        A64 = (Arch =:= "aarch64"),
                        KindOk = xcl_shim_rela_field_ok_p(A64, Rt, StTy, StSh, TextIdx, RelOff, Pwid, Ins),
                        case (not al_truthy(KindOk)) of
                            true -> xcl_shim_rela_loop(
                                al_cdr(Relas),
                                TextIdx,
                                Im,
                                Om,
                                N,
                                Addr,
                                End,
                                Arch,
                                Pk,
                                Asym,
                                Cm,
                                Lset,
                                Leaders,
                                al_cons(("+0x" ++ xcl_hex(RelOff) ++ ": forbidden or unmodeled SHT_RELA relocation (type " ++ al_str(Rt) ++ ", sym-type " ++ al_str(StTy) ++ ") on op " ++ al_str(Op)), Errs)
                            );
                            false -> case (StSh =:= TextIdx) of
                                true -> Tgt = case al_truthy(A64) of
                                    true -> al_wrap((StVal + Addend));
                                    false -> al_wrap((al_wrap((StVal + Addend)) + 4))
                                end,
                                Tnm = case (Asym =:= nil orelse Asym =:= []) of
                                    true -> nil;
                                    false -> maps:get(Tgt, Asym, nil)
                                end,
                                InFn = ((Tgt > Addr) andalso (Tgt < End)),
                                Ti = case al_truthy(InFn) of
                                    true -> maps:get(al_wrap((Tgt - Addr)), Om, nil);
                                    false -> nil
                                end,
                                case (not ((Pk =:= 6) orelse (Pk =:= 8))) of
                                    true -> xcl_shim_rela_loop(
                                        al_cdr(Relas),
                                        TextIdx,
                                        Im,
                                        Om,
                                        N,
                                        Addr,
                                        End,
                                        Arch,
                                        Pk,
                                        Asym,
                                        Cm,
                                        Lset,
                                        Leaders,
                                        al_cons(("+0x" ++ xcl_hex(RelOff) ++ ": .text relocation forbidden outside slow shim"), Errs)
                                    );
                                    false -> case (al_truthy(InFn) andalso (not (Ti =:= nil orelse Ti =:= []))) of
                                        true -> SeenP = maps:is_key(Ti, Lset),
                                        xcl_shim_rela_loop(
                                            al_cdr(Relas),
                                            TextIdx,
                                            Im,
                                            Om,
                                            N,
                                            Addr,
                                            End,
                                            Arch,
                                            Pk,
                                            Asym,
                                            al_put(Cm, Ii, Ti),
                                            case al_truthy(SeenP) of
                                                true -> Lset;
                                                false -> al_put(Lset, Ti, true)
                                            end,
                                            case al_truthy(SeenP) of
                                                true -> Leaders;
                                                false -> al_cons(Ti, Leaders)
                                            end,
                                            Errs
                                        );
                                        false -> case (Tnm =:= "rt_bad_ret") of
                                            true -> xcl_shim_rela_loop(
                                                al_cdr(Relas),
                                                TextIdx,
                                                Im,
                                                Om,
                                                N,
                                                Addr,
                                                End,
                                                Arch,
                                                Pk,
                                                Asym,
                                                Cm,
                                                Lset,
                                                Leaders,
                                                Errs
                                            );
                                            false -> xcl_shim_rela_loop(
                                                al_cdr(Relas),
                                                TextIdx,
                                                Im,
                                                Om,
                                                N,
                                                Addr,
                                                End,
                                                Arch,
                                                Pk,
                                                Asym,
                                                Cm,
                                                Lset,
                                                Leaders,
                                                al_cons(("+0x" ++ xcl_hex(RelOff) ++ ": unallowlisted .text relocation target 0x" ++ xcl_hex(Tgt)), Errs)
                                            )
                                        end
                                    end
                                end;
                                false -> xcl_shim_rela_loop(
                                    al_cdr(Relas),
                                    TextIdx,
                                    Im,
                                    Om,
                                    N,
                                    Addr,
                                    End,
                                    Arch,
                                    Pk,
                                    Asym,
                                    Cm,
                                    Lset,
                                    Leaders,
                                    Errs
                                )
                            end
                        end
                    end
                end
            end
    end.

%% Arity (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}) of a fast or slow C-ABI crypto shim policy `pol`, or 0.
% -spec xcl_shim_nargs(any()) -> integer().
xcl_shim_nargs(Pol) ->
    Pk = al_at(Pol, 0),
    case (((Pk =:= 5) orelse (Pk =:= 6)) andalso (al_len(Pol) > 2) andalso (not al_null(al_at(Pol, 2)))) of
        true -> al_nth(3, al_at(Pol, 2));
        false -> 0
    end.

%% True when an incoming stack-arg read over `[lo, end)` is inside the exact caller stack-arg window for `pol`.
% -spec xcl_shim_stack_arg_ok_p(string(), any(), integer(), integer()) -> boolean().
xcl_shim_stack_arg_ok_p(Arch, Pol, Lo, End) ->
    Na = xcl_shim_nargs(Pol),
    case (Arch =:= "aarch64") of
        true -> ((Na > 8) andalso
            (Lo >= 0) andalso
            (End =< al_wrap((8 * al_wrap((Na - 8))))) andalso
            ((Lo band 7) =:= 0) andalso
            ((al_wrap((End - Lo)) =:= 8) orelse (al_wrap((End - Lo)) =:= 16)));
        false -> ((Na > 6) andalso
            (Lo >= 8) andalso
            (End =< al_wrap((8 + al_wrap((8 * al_wrap((Na - 6))))))) andalso
            ((Lo band 7) =:= 0) andalso
            (al_wrap((End - Lo)) =:= 8))
    end.

%% Check whether an external branch (`op` in 3..5) to symbol `tnm` is exact-allowlisted for `pol`.
%% Returns -2 (allowed external transfer checking balanced sp + zero secrets), -3 (noreturn trap), or -1 (reject).
% -spec xcl_shim_ext_branch_kind(any(), integer(), any()) -> integer().
xcl_shim_ext_branch_kind(Pol, Op, Tnm) ->
    Pk = al_at(Pol, 0),
    Row = case (al_len(Pol) > 2) of
        true -> al_at(Pol, 2);
        false -> nil
    end,
    case ((Tnm =:= nil orelse Tnm =:= []) orelse (not is_list(Tnm)) orelse (Pk < 4)) of
        true -> -1;
        false -> case ((Pk =:= 4) andalso
            ((Op =:= 3) orelse (Op =:= 4)) andalso
            (not (Row =:= nil orelse Row =:= [])) andalso
            (Tnm =:= ("xa_lf_slow_" ++ al_nth(0, Row)))) of
            true -> -2;
            false -> case ((Pk =:= 5) andalso
                (Op =:= 5) andalso
                (not (Row =:= nil orelse Row =:= [])) andalso
                (al_nth(3, Row) =< 6) andalso
                (Tnm =:= al_nth(1, Row))) of
                true -> -2;
                false -> case (((Pk =:= 6) orelse (Pk =:= 8)) andalso (Tnm =:= "rt_err_catch_depth")) of
                    true -> -3;
                    false -> -1
                end
            end
        end
    end.

%% Check whether a direct `call`/`bl` to symbol `tnm` is exact-allowlisted for `pol`, returning its summary tag or nil.
%% Distinguishes AEAD `*_open` exports (`'export-open`), integer unboxing (`'ffi-unbox`), and AArch64 outlined helpers.
% -spec xcl_shim_call_kind(string(), any(), any()) -> any().
xcl_shim_call_kind(Arch, Pol, Tnm) ->
    Pk = al_at(Pol, 0),
    Row = case (al_len(Pol) > 2) of
        true -> al_at(Pol, 2);
        false -> nil
    end,
    case ((Tnm =:= nil orelse Tnm =:= []) orelse (not is_list(Tnm))) of
        true -> nil;
        false -> case ((Pk =:= 5) andalso
            (not (Row =:= nil orelse Row =:= [])) andalso
            (al_nth(3, Row) > 6) andalso
            (Tnm =:= al_nth(1, Row))) of
            true -> 'rt-zc';
            false -> case ((Pk =:= 8) andalso (Arch =:= "aarch64")) of
                true -> Sub = case (al_len(Pol) > 2) of
                    true -> al_at(Pol, 2);
                    false -> nil
                end,
                case (Sub =:= entry) of
                    true -> nil;
                    false -> case ((Tnm =:= "__xa_a64_tramp_tc_rest") andalso ((Sub =:= exit) orelse (Sub =:= 'catch-r'))) of
                        true -> 'tc-rest';
                        false -> case (((Tnm =:= "rt_ffi_set_last_err_val") orelse (Tnm =:= "rt_ffi_set_last_err_val_h")) andalso
                            ((Sub =:= 'catch-f') orelse (Sub =:= 'catch-r'))) of
                            true -> 'cleanup-err';
                            false -> case ((Tnm =:= "rt_arena_unwind_to_depth") andalso ((Sub =:= 'catch-f') orelse (Sub =:= 'catch-r'))) of
                                true -> 'cleanup-arena';
                                false -> case (Tnm =:= "rt_ffi_cleanup_unwind") of
                                    true -> 'cleanup-unw';
                                    false -> case ((Tnm =:= "rt_lib_exit_maybe_trim") andalso (Sub =:= exit)) of
                                        true -> 'cleanup-trim';
                                        false -> nil
                                    end
                                end
                            end
                        end
                    end
                end;
                false -> case (not (Pk =:= 6)) of
                    true -> nil;
                    false -> case ((Tnm =:= "rt_lib_enter") orelse (Tnm =:= "rt_lib_attach_tc")) of
                        true -> 'tc-init';
                        false -> case ((Arch =:= "aarch64") andalso (Tnm =:= "__xa_a64_tramp_tc_save")) of
                            true -> 'tc-save';
                            false -> case ((Arch =:= "aarch64") andalso (Tnm =:= "__xa_a64_tramp_tc_rest")) of
                                true -> 'tc-rest';
                                false -> case ((Arch =:= "aarch64") andalso (Tnm =:= "__xa_a64_tramp_entry")) of
                                    true -> 'tramp-entry';
                                    false -> case ((Arch =:= "aarch64") andalso (Tnm =:= "__xa_a64_tramp_exit")) of
                                        true -> 'tramp-exit';
                                        false -> case ((Arch =:= "aarch64") andalso (Tnm =:= "__xa_a64_tramp_catch_f")) of
                                            true -> 'tramp-catch-f';
                                            false -> case ((Arch =:= "aarch64") andalso (Tnm =:= "__xa_a64_tramp_catch_r")) of
                                                true -> 'tramp-catch-r';
                                                false -> case ((Tnm =:= "rt_ffi_u64_to_val") orelse (Tnm =:= "rt_ffi_i64_to_val")) of
                                                    true -> 'ffi-box';
                                                    false -> case (Tnm =:= "rt_ffi_val_to_i64") of
                                                        true -> 'ffi-unbox';
                                                        false -> case ((not (Row =:= nil orelse Row =:= [])) andalso (Tnm =:= al_nth(2, Row))) of
                                                            true -> case (al_truthy(xav_str_ends_with_p(Tnm, "-open")) orelse
                                                                al_truthy(xav_str_ends_with_p(Tnm, "-open-noclobb"))) of
                                                                true -> 'export-open';
                                                                false -> export
                                                            end;
                                                            false -> case ((Tnm =:= "rt_ffi_set_last_err_val") orelse (Tnm =:= "rt_ffi_set_last_err_val_h")) of
                                                                true -> 'cleanup-err';
                                                                false -> case (Tnm =:= "rt_arena_unwind_to_depth") of
                                                                    true -> 'cleanup-arena';
                                                                    false -> case (Tnm =:= "rt_ffi_cleanup_unwind") of
                                                                        true -> 'cleanup-unw';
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
                end
            end
        end
    end.

%% Fast integer membership in short register-key list `xs` (zero generic `equal` dispatch).
% -spec xcl_int_in_p(integer(), any()) -> boolean().
xcl_int_in_p(X, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case (al_car(Xs) =:= X) of
            true -> true;
            false -> xcl_int_in_p(X, al_cdr(Xs))
        end
    end.

%% True when any element of `xs` equals `a` or `b`.
% local
% -spec xcl_int_in2_p(integer(), integer(), any()) -> boolean().
xcl_int_in2_p(A, B, Xs) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> nil;
        false -> case ((al_car(Xs) =:= A) orelse (al_car(Xs) =:= B)) of
            true -> true;
            false -> xcl_int_in2_p(A, B, al_cdr(Xs))
        end
    end.

%% Check TC-free register discipline on `pk in {4, 5}`: forbid ALL reads, writes, or memory references of
%% `r15` (x86-64) or `x28`/`x18` (AArch64) with zero temporary list allocation.
% -spec xcl_shim_tc_reg_err(string(), integer(), any()) -> any().
xcl_shim_tc_reg_err(Arch, Pk, Ins) ->
    case (not ((Pk =:= 4) orelse (Pk =:= 5))) of
        true -> nil;
        false ->
            Mem = al_at(Ins, 4),
            Ds = al_at(Ins, 2),
            Ss = al_at(Ins, 3),
            case (Arch =:= "aarch64") of
                true -> case (al_truthy(xcl_int_in2_p(28, 18, Ds)) orelse
                    al_truthy(xcl_int_in2_p(28, 18, Ss)) orelse
                    ((not (Mem =:= nil orelse Mem =:= [])) andalso
                        ((al_at(Mem, 0) =:= 28) orelse
                            (al_at(Mem, 0) =:= 18) orelse
                            (al_at(Mem, 1) =:= 28) orelse
                            (al_at(Mem, 1) =:= 18)))) of
                    true -> "TC-free shim must not read or write x28/x18";
                    false -> nil
                end;
                false -> case (al_truthy(xcl_int_in_p(15, Ds)) orelse
                    al_truthy(xcl_int_in_p(15, Ss)) orelse
                    ((not (Mem =:= nil orelse Mem =:= [])) andalso
                        ((al_at(Mem, 0) =:= 15) orelse (al_at(Mem, 1) =:= 15)))) of
                    true -> "TC-free shim must not read or write r15";
                    false -> nil
                end
            end
    end.

%% Check register-preservation write-set contract on `pk == 7` (`x16/x17/flags`) and `pk == 8` `'entry`
%% (`x9..x12/x16/x17/flags`, matching caller `'tramp-entry` clobber summary) with zero list allocation.
xcl_shim_tc_helper_err(Pol, Ins) ->
    Pk = al_at(Pol, 0),
    Sub = case (al_len(Pol) > 2) of
        true -> al_at(Pol, 2);
        false -> nil
    end,
    Ds = al_at(Ins, 2),
    Zd = case al_null(al_at(Ins, 8)) of
        true -> nil;
        false -> al_at(Ins, 8)
    end,
    case (Pk =:= 7) of
        true -> case (al_truthy(xcl_shim_dsts_p7_ok(Ds)) andalso al_truthy(xcl_shim_dsts_p7_ok(Zd))) of
            true -> nil;
            false -> "TC save/restore helper must only write x16/x17/flags"
        end;
        false -> case ((Pk =:= 8) andalso (Sub =:= entry)) of
            true -> case (al_truthy(xcl_shim_dsts_p8e_ok(Ds)) andalso al_truthy(xcl_shim_dsts_p8e_ok(Zd))) of
                true -> nil;
                false -> "outlined tramp entry helper must only write x9..x12/x16/x17/flags"
            end;
            false -> nil
        end
    end.

%% True when every destination key in `ds` is in `{16, 17, 80}`.
% local
% -spec xcl_shim_dsts_p7_ok(any()) -> boolean().
xcl_shim_dsts_p7_ok(Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case al_truthy(begin
            K = al_car(Ds),
            ((K =:= 16) orelse (K =:= 17) orelse (K =:= 80))
        end) of
            true -> xcl_shim_dsts_p7_ok(al_cdr(Ds));
            false -> nil
        end
    end.

%% True when every destination key in `ds` is in `{9, 10, 11, 12, 16, 17, 80}`.
% local
% -spec xcl_shim_dsts_p8e_ok(any()) -> boolean().
xcl_shim_dsts_p8e_ok(Ds) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> true;
        false -> case al_truthy(begin
            K = al_car(Ds),
            (((K >= 9) andalso (K =< 12)) orelse (K =:= 16) orelse (K =:= 17) orelse (K =:= 80))
        end) of
            true -> xcl_shim_dsts_p8e_ok(al_cdr(Ds));
            false -> nil
        end
    end.

%% Check whether falling off the end of symbol `sym` at `addr + size` is allowed (only `alien_<op>` -> `xa_lf_fast_<op>`).
% -spec xcl_shim_fallthrough_ok_p(any()) -> boolean().
xcl_shim_fallthrough_ok_p(Cx) ->
    Pol = maps:get("pol", Cx, nil),
    Pk = al_at(Pol, 0),
    Row = case (al_len(Pol) > 2) of
        true -> al_at(Pol, 2);
        false -> nil
    end,
    Asym = maps:get("asym", Cx, nil),
    ((Pk =:= 4) andalso
        (not (Row =:= nil orelse Row =:= [])) andalso
        ((Asym =:= nil orelse Asym =:= []) orelse
            (maps:get(al_wrap((maps:get("addr", Cx, nil) + maps:get("size", Cx, nil))), Asym, nil) =:= ("xa_lf_fast_" ++ al_nth(0, Row))))).

%% Apply a caller-saved register clobber set (setting each key to `15` = UNDEF/clobbered) after an allowlisted call.
% local
xcl_shim_clobber(St, Ks) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> St;
        false -> xcl_shim_clobber(xcl_set(St, al_car(Ks), 15), al_cdr(Ks))
    end.

%% Check that none of `ks` hold a secret (`2`), clobbered (`15`), or (unless allowed) verdict (`22`/`30`) before a call.
% local
% -spec xcl_shim_arg_bad_p(any(), any(), boolean()) -> boolean().
xcl_shim_arg_bad_p(St, Ks, AllowVd) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> nil;
        false -> case al_truthy(begin
            V = xcl_rv(St, al_car(Ks)),
            case (V =:= 2) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case (V =:= 15) of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            case (not al_truthy(AllowVd)) of true -> xcl_verdict_p(V); false -> nil end
                    end
            end
        end) of
            true -> true;
            false -> xcl_shim_arg_bad_p(St, al_cdr(Ks), AllowVd)
        end
    end.

%% All caller-saved GPRs + vector registers + flags for SysV x86-64 or AAPCS64.
% local
% -spec xcl_shim_call_clob(boolean()) -> any().
xcl_shim_call_clob(A64) ->
    case al_truthy(A64) of
        true ->
            xav_append_fast(
                [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 30, 80],
                xav_append_fast(xcl_range(32, 40, nil), xcl_range(48, 64, nil))
            );
        false -> xav_append_fast([0, 1, 2, 6, 7, 8, 9, 10, 11, 80], xcl_range(16, 80, nil))
    end.

%% Invalidate all frame cells (`c >= 0`) strictly below `sp-off` across a call (no red zone survives a call;
%% when `sp-ok` is false, drop all frame cells `c >= 0`). Preserves negative metadata cells `-1..-3` unless `-3` is below SP.
% local
% -spec xcl_shim_kill_below_sp(any(), boolean(), integer()) -> any().
xcl_shim_kill_below_sp(St, SpOk, SpOff) ->
    Cm = al_at(St, 1),
    Cm1 = case (al_len(Cm) =:= 0) of
        true -> Cm;
        false ->
            al_map_fold(fun(Acc, C, V) -> case ((C >= 0) andalso ((not al_truthy(SpOk)) orelse (xcl_coff(C) < SpOff))) of
        true -> maps:remove(C, Acc);
        false -> case ((C =:= -3) andalso
            ((not al_truthy(SpOk)) orelse ((xcl_k(V) =:= 5) andalso (xcl_splo(V) < SpOff)))) of
            true -> maps:remove(-3, Acc);
            false -> Acc
        end
    end end, Cm, Cm)
    end,
    al_vec([al_at(St, 0), Cm1]).

%% Exact argument register keys read by a C-ABI export (`nargs` in {1, 3, 4, 5, 6, 7, 8, 9, 11, 12}).
% local
% -spec xcl_shim_export_arg_regs(boolean(), any()) -> any().
xcl_shim_export_arg_regs(A64, Pol) ->
    Na = xcl_shim_nargs(Pol),
    case (Na =:= 1) of
        true -> case al_truthy(A64) of
            true -> [0];
            false -> [7]
        end;
        false -> case (Na =:= 3) of
            true -> case al_truthy(A64) of
                true -> [0, 1, 2];
                false -> [7, 6, 2]
            end;
            false -> case (Na =:= 4) of
                true -> case al_truthy(A64) of
                    true -> [0, 1, 2, 3];
                    false -> [7, 6, 2, 1]
                end;
                false -> case (Na =:= 5) of
                    true -> case al_truthy(A64) of
                        true -> [0, 1, 2, 3, 4];
                        false -> [7, 6, 2, 1, 8]
                    end;
                    false -> case (Na =:= 6) of
                        true -> case al_truthy(A64) of
                            true -> [0, 1, 2, 3, 4, 5];
                            false -> [7, 6, 2, 1, 8, 9]
                        end;
                        false -> case (Na =:= 7) of
                            true -> case al_truthy(A64) of
                                true -> [0, 1, 2, 3, 4, 5, 6];
                                false -> [7, 6, 2, 1, 8, 9]
                            end;
                            false -> case al_truthy(A64) of
                                true -> [0, 1, 2, 3, 4, 5, 6, 7];
                                false -> [7, 6, 2, 1, 8, 9]
                            end
                        end
                    end
                end
            end
        end
    end.

%% Mark ONLY the 5 fast-path slots `{16, 24, 80, 96, 128}` of `TC_SAVE_BUF` `[lo, lo+136)` public `1` and record
%% the entry-called save-buffer base token in cell `-3` (leaving the 96 unwritten bytes absent/secret fail-closed).
% local
% -spec xcl_shim_tramp_entry_st(any(), integer(), integer(), integer(), integer(), integer()) -> any().
xcl_shim_tramp_entry_st(St, Lo, Fpv, Sp, CiF, CiR) ->
    St0 = xav_list_fold(
        fun(Acc, Off) -> A = al_wrap((Lo + Off)),
            xcl_cstore(Acc, xcl_ckey(A), xcl_ckey(al_wrap((A + 7))), A, al_wrap((A + 8)), 1, true) end,
        St,
        [16, 24, 80, 96, 128]
    ),
    St1 = xcl_cput(xcl_cput(xcl_cput(St0, -1, Fpv), -2, Sp), -3, xcl_spv(Lo, Lo)),
    xcl_set(xcl_set(St1, 86, CiF), 88, CiR).

%% True when `[lo, lo+120)` and `[lo+128, lo+136)` (excluding caller's `ret_off` at `[lo+120, lo+128)`) match the
%% active `'tramp-entry` token in cell `-3`, have all 5 fast-path slots public, and hold no secret/clobbered/verdict cells.
% local
% -spec xcl_shim_tramp_exit_ok(any(), integer()) -> boolean().
xcl_shim_tramp_exit_ok(St, Lo) ->
    case (al_map_get_or(al_at(St, 1), -3, -1) =:= xcl_spv(Lo, Lo)) of
        true ->
            case al_truthy(xav_list_all_p(
                fun(Off) -> Cj = xcl_cjoin_range(St, xcl_ckey(al_wrap((Lo + Off))), xcl_ckey(al_wrap((Lo + al_wrap((Off + 7))))), 1),
                    ((not (Cj =:= 2)) andalso (not (Cj =:= 15)) andalso (not al_truthy(xcl_verdict_p(Cj)))) end,
                [16, 24, 80, 96, 128]
            )) of
                true ->
                    al_map_fold(fun(Ok, C, V) -> case al_truthy(Ok) of
        true ->
            case (((C >= xcl_ckey(Lo)) andalso (C =< xcl_ckey(al_wrap((Lo + 119))))) orelse
                ((C >= xcl_ckey(al_wrap((Lo + 128)))) andalso (C =< xcl_ckey(al_wrap((Lo + 135)))))) of
                true -> ((not (V =:= 2)) andalso (not (V =:= 15)) andalso (not al_truthy(xcl_verdict_p(V))));
                false -> true
            end;
        false -> nil
    end end, true, al_at(St, 1));
                false -> nil
            end;
        false -> nil
    end.

%% Execute an allowlisted direct `call`/`bl` (`op == 18`) inside a fast or slow shim: returns `(cons st1 errs)`.
%% Invalidates caller stack cells below call-site SP, sets clobbered caller-saved regs to `15` (UNDEF), preserves
%% secret verdict taint (`30`->`22`) across `'export-open`/`'ffi-unbox`, enforces exact args & `st[87]` progress.
xcl_shim_step_call(St, Ins, Cx) ->
    Arch = maps:get("arch", Cx, nil),
    A64 = (Arch =:= "aarch64"),
    Pol = maps:get("pol", Cx, nil),
    Pk = al_at(Pol, 0),
    Ck = al_at(Ins, 10),
    Clob = xcl_shim_call_clob(A64),
    SpK = case al_truthy(A64) of
        true -> 31;
        false -> 4
    end,
    Sp = xcl_rv(St, SpK),
    SpOff = case (xcl_k(Sp) =:= 5) of
        true -> xcl_splo(Sp);
        false -> 1
    end,
    SpOk = ((xcl_k(Sp) =:= 5) andalso
        (SpOff =:= xcl_sphi(Sp)) andalso
        (SpOff =< 0) andalso
        ((SpOff band 15) =:= case al_truthy(A64) of
            true -> 0;
            false -> 8
        end)),
    Cs = xcl_sec_cells(St),
    VecKs = xcl_sec_keys(St, al_at(maps:get("av", Cx, nil), 2), nil),
    GprKs = xcl_sec_keys(
        St,
        xcl_range(
            0,
            case al_truthy(A64) of
                true -> 31;
                false -> 16
            end,
            [80]
        ),
        nil
    ),
    E0 = case (not al_truthy(SpOk)) of
        true -> ["call with untracked, positive, or misaligned stack pointer"];
        false -> case (not (Cs =:= nil orelse Cs =:= [])) of
            true -> ["secret left on stack across shim call"];
            false -> case (not (VecKs =:= nil orelse VecKs =:= [])) of
                true -> ["secret left in vector register across shim call"];
                false -> case (not (GprKs =:= nil orelse GprKs =:= [])) of
                    true -> ["secret left in GPR/flags across shim call"];
                    false -> nil
                end
            end
        end
    end,
    StK = xcl_shim_kill_below_sp(St, SpOk, SpOff),
    case (Ck =:= 'rt-zc') of
        true -> Argk = case al_truthy(A64) of
            true -> 0;
            false -> 7
        end,
        Av = xcl_rv(St, Argk),
        Lo = case (xcl_k(Av) =:= 5) of
            true -> xcl_splo(Av);
            false -> 1
        end,
        Csz = al_wrap((8 * xcl_shim_nargs(Pol))),
        CtxOk = case (Csz > 0) of
            true ->
                case (xcl_k(Av) =:= 5) of
                    true ->
                        case (xcl_splo(Av) =:= xcl_sphi(Av)) of
                            true ->
                                case al_truthy(SpOk) of
                                    true ->
                                        ((Lo >= SpOff) andalso
                                            (al_wrap((Lo + Csz)) =< 0) andalso
                                            ((Lo band 3) =:= 0) andalso
                                            (xcl_k(xcl_cjoin_range(StK, xcl_ckey(Lo), xcl_ckey(al_wrap((Lo + al_wrap((Csz - 1))))), 1)) =:= 1));
                                    false -> nil
                                end;
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end,
        E1 = case al_truthy(CtxOk) of
            true -> E0;
            false -> al_cons(("untracked, out-of-frame, frame-aliasing, or uninitialized/secret " ++ al_str(Csz) ++ "B ctx passed to rt_zc_*"), E0)
        end,
        Rv = case ((al_len(Pol) > 2) andalso
            (not al_null(al_at(Pol, 2))) andalso
            (al_truthy(xav_str_ends_with_p(al_nth(2, al_at(Pol, 2)), "-open")) orelse
                al_truthy(xav_str_ends_with_p(al_nth(2, al_at(Pol, 2)), "-open-noclobb")))) of
            true -> 22;
            false -> 1
        end,
        St1 = xcl_set(xcl_set(xcl_shim_clobber(StK, Clob), 0, Rv), 87, 1),
        al_cons(xcl_set(St1, 81, -1), E1);
        false -> case (Ck =:= 'tc-init') of
            true -> St0 = xcl_set(xcl_set(xcl_shim_clobber(StK, Clob), 0, 11), 87, 1),
            St1_1 = case al_truthy(A64) of
                true -> St0;
                false -> xcl_set(xcl_set(St0, 2, 43), 85, 1)
            end,
            al_cons(xcl_set(St1_1, 81, -1), E0);
            false -> case ((Ck =:= 'tc-save') orelse (Ck =:= 'tc-rest')) of
                true -> Sv = xcl_rv(St, 9),
                Sub = case (al_len(Pol) > 2) of
                    true -> al_at(Pol, 2);
                    false -> nil
                end,
                IsP8Buf = ((Pk =:= 8) andalso
                    (Ck =:= 'tc-rest') andalso
                    (Sv =:= 35) andalso
                    ((Sub =:= exit) orelse (Sub =:= 'catch-r'))),
                P8ReentOk = ((not al_truthy(IsP8Buf)) orelse (not (Sub =:= exit)) orelse (xcl_rv(St, 85) =:= 1)),
                Lo_1 = case (xcl_k(Sv) =:= 5) of
                    true -> xcl_splo(Sv);
                    false -> 1
                end,
                BufOk = case (xcl_rv(St, 28) =:= 11) of
                    true ->
                        case IsP8Buf of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (xcl_k(Sv) =:= 5) of
                                    true ->
                                        case (xcl_splo(Sv) =:= xcl_sphi(Sv)) of
                                            true ->
                                                case al_truthy(SpOk) of
                                                    true ->
                                                        ((Lo_1 >= SpOff) andalso (al_wrap((Lo_1 + 120)) =< 0) andalso ((Lo_1 band 7) =:= 0));
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end;
                    false -> nil
                end,
                RestOk = case (Ck =:= 'tc-save') of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        case IsP8Buf of
                            AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                            _ ->
                                case al_truthy(BufOk) of
                                    true ->
                                        begin
                                            Cj = xcl_cjoin_range(StK, xcl_ckey(Lo_1), xcl_ckey(al_wrap((Lo_1 + 119))), 1),
                                            ((not (Cj =:= 2)) andalso (not (Cj =:= 15)))
                                        end;
                                    false -> nil
                                end
                        end
                end,
                E1_1 = case (not al_truthy(BufOk)) of
                    true -> al_cons("invalid x28 (must be TCB) or out-of-frame/unaligned x9 save buffer", E0);
                    false -> case (not al_truthy(P8ReentOk)) of
                        true -> al_cons("__xa_a64_tramp_tc_rest called in __xa_a64_tramp_exit without proven buf[128] != 0", E0);
                        false -> case (not al_truthy(RestOk)) of
                            true -> al_cons("uninitialized or secret save buffer passed to __xa_a64_tramp_tc_rest", E0);
                            false -> E0
                        end
                    end
                end,
                St0_1 = case ((Ck =:= 'tc-save') andalso al_truthy(BufOk) andalso (not al_truthy(IsP8Buf))) of
                    true ->
                        xcl_shim_inval_sb_tok(
                            xcl_cstore(
                                StK,
                                xcl_ckey(Lo_1),
                                xcl_ckey(al_wrap((Lo_1 + 119))),
                                Lo_1,
                                al_wrap((Lo_1 + 120)),
                                1,
                                true
                            ),
                            Lo_1,
                            al_wrap((Lo_1 + 120))
                        );
                    false -> StK
                end,
                St0b = case (al_truthy(IsP8Buf) andalso al_truthy(P8ReentOk)) of
                    true -> xcl_set(St0_1, 87, (xcl_rv(St0_1, 87) bor 4194304));
                    false -> St0_1
                end,
                St1_2 = xcl_shim_clobber(St0b, [16, 17, 30, 80]),
                al_cons(xcl_set(St1_2, 81, -1), E1_1);
                false -> case (Ck =:= 'tramp-entry') of
                    true -> Sv_1 = xcl_rv(St, 9),
                    Fpv = xcl_rv(St, 29),
                    V11 = xcl_rv(St, 11),
                    V12 = xcl_rv(St, 12),
                    CiF = xcl_global_ci(V11),
                    CiR = xcl_global_ci(V12),
                    Lo_2 = case (xcl_k(Sv_1) =:= 5) of
                        true -> xcl_splo(Sv_1);
                        false -> 1
                    end,
                    Ok = case (xcl_rv(St, 28) =:= 11) of
                        true ->
                            case (xcl_k(Fpv) =:= 5) of
                                true ->
                                    case (xcl_k(Sv_1) =:= 5) of
                                        true ->
                                            case (xcl_splo(Sv_1) =:= xcl_sphi(Sv_1)) of
                                                true ->
                                                    case al_truthy(SpOk) of
                                                        true ->
                                                            ((Lo_2 >= SpOff) andalso
                                                                (al_wrap((Lo_2 + 136)) =< 0) andalso
                                                                ((Lo_2 band 7) =:= 0) andalso
                                                                (CiF >= 0) andalso
                                                                (CiR >= 0));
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
                    E1_2 = case al_truthy(Ok) of
                        true -> E0;
                        false -> al_cons("invalid TCB/save-buf/catch-target args to __xa_a64_tramp_entry", E0)
                    end,
                    St2 = case al_truthy(Ok) of
                        true -> xcl_shim_tramp_entry_st(StK, Lo_2, Fpv, Sp, CiF, CiR);
                        false -> StK
                    end,
                    al_cons(xcl_set(xcl_shim_clobber(St2, [9, 10, 11, 12, 16, 17, 30, 80]), 81, -1), E1_2);
                    false -> case ((Ck =:= 'tramp-exit') orelse (Ck =:= 'tramp-catch-f') orelse (Ck =:= 'tramp-catch-r')) of
                        true -> Sv_2 = xcl_rv(St, 9),
                        Lo_3 = case (xcl_k(Sv_2) =:= 5) of
                            true -> xcl_splo(Sv_2);
                            false -> 1
                        end,
                        BufOk_1 = case (xcl_rv(St, 28) =:= 11) of
                            true ->
                                case (xcl_k(Sv_2) =:= 5) of
                                    true ->
                                        case (xcl_splo(Sv_2) =:= xcl_sphi(Sv_2)) of
                                            true ->
                                                case al_truthy(SpOk) of
                                                    true ->
                                                        case (Lo_3 >= SpOff) of
                                                            true ->
                                                                case (al_wrap((Lo_3 + 136)) =< 0) of
                                                                    true ->
                                                                        case ((Lo_3 band 7) =:= 0) of true -> xcl_shim_tramp_exit_ok(StK, Lo_3); false -> nil end;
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
                        ArgBad = case (not (Ck =:= 'tramp-exit')) of true -> xcl_shim_arg_bad_p(St, [0], nil); false -> nil end,
                        E1_3 = case (not al_truthy(BufOk_1)) of
                            true -> al_cons("invalid TCB or uninitialized/corrupted save buffer passed to __xa_a64_tramp_exit/catch", E0);
                            false -> case al_truthy(ArgBad) of
                                true -> al_cons("secret verdict or clobbered arg passed to __xa_a64_tramp_catch", E0);
                                false -> E0
                            end
                        end,
                        Clob2 = case (Ck =:= 'tramp-exit') of
                            true -> Clob;
                            false -> xav_append_fast([19, 20, 21, 22], Clob)
                        end,
                        al_cons(xcl_set(xcl_shim_clobber(StK, Clob2), 81, -1), E1_3);
                        false -> case (Ck =:= 'ffi-unbox') of
                            true -> Argk_1 = case al_truthy(A64) of
                                true -> 0;
                                false -> 7
                            end,
                            Av_1 = xcl_rv(St, Argk_1),
                            E1_4 = case (Av_1 =:= 15) of
                                true -> al_cons("call-clobbered value passed to rt_ffi_val_to_i64", E0);
                                false -> E0
                            end,
                            Rv_1 = case (al_truthy(xcl_verdict_p(Av_1)) orelse (Av_1 =:= 2)) of
                                true -> 22;
                                false -> 1
                            end,
                            al_cons(xcl_set(xcl_set(xcl_shim_clobber(StK, Clob), 0, Rv_1), 81, -1), E1_4);
                            false -> case ((Ck =:= 'export-open') orelse (Ck =:= export)) of
                                true -> E1_5 = case al_truthy(xcl_shim_arg_bad_p(St, xcl_shim_export_arg_regs(A64, Pol), nil)) of
                                    true -> al_cons("secret verdict or clobbered arg passed to crypto export call", E0);
                                    false -> E0
                                end,
                                Rv_2 = case (Ck =:= 'export-open') of
                                    true -> 30;
                                    false -> 1
                                end,
                                al_cons(xcl_set(xcl_set(xcl_shim_clobber(StK, Clob), 0, Rv_2), 81, -1), E1_5);
                                false -> case (Ck =:= 'ffi-box') of
                                    true -> E1_6 = case al_truthy(xcl_shim_arg_bad_p(
                                        St,
                                        case al_truthy(A64) of
                                            true -> [0];
                                            false -> [7]
                                        end,
                                        nil
                                    )) of
                                        true -> al_cons("secret verdict or clobbered arg passed to public call", E0);
                                        false -> E0
                                    end,
                                    al_cons(xcl_set(xcl_set(xcl_shim_clobber(StK, Clob), 0, 1), 81, -1), E1_6);
                                    false -> case ((Ck =:= 'cleanup-err') orelse
                                        (Ck =:= 'cleanup-arena') orelse
                                        (Ck =:= 'cleanup-unw') orelse
                                        (Ck =:= 'cleanup-trim')) of
                                        true -> Aks = case (Ck =:= 'cleanup-trim') of
                                            true -> nil;
                                            false -> case (Ck =:= 'cleanup-arena') of
                                                true -> case al_truthy(A64) of
                                                    true -> [0, 1];
                                                    false -> [7, 6]
                                                end;
                                                false -> case al_truthy(A64) of
                                                    true -> [0];
                                                    false -> [7]
                                                end
                                            end
                                        end,
                                        E1_7 = case al_truthy(xcl_shim_arg_bad_p(St, Aks, nil)) of
                                            true -> al_cons("secret verdict or clobbered arg passed to cleanup call", E0);
                                            false -> E0
                                        end,
                                        Bit = case (Ck =:= 'cleanup-err') of
                                            true -> 16777216;
                                            false -> case (Ck =:= 'cleanup-arena') of
                                                true -> 33554432;
                                                false -> case (Ck =:= 'cleanup-unw') of
                                                    true -> 67108864;
                                                    false -> 0
                                                end
                                            end
                                        end,
                                        St1_3 = xcl_shim_clobber(StK, Clob),
                                        St2_1 = case ((Pk =:= 8) andalso (Bit > 0)) of
                                            true -> xcl_set(St1_3, 87, (xcl_rv(St1_3, 87) bor Bit));
                                            false -> St1_3
                                        end,
                                        al_cons(xcl_set(St2_1, 81, -1), E1_7);
                                        false -> [StK | al_cons("unallowlisted call target in shim", E0)]
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Propagate post-call throwing state to active slow-shim catch handler(s) in `st[86]` (and `st[88]` for A64 outlined entry).
% -spec xcl_shim_prop_catch(any(), integer(), any(), any()) -> any().
xcl_shim_prop_catch(Cx, I, Ins, StPost) ->
    Pol = maps:get("pol", Cx, nil),
    Pk = al_at(Pol, 0),
    Ck = al_at(Ins, 10),
    Ci = xcl_rv(StPost, 86),
    Ci2 = xcl_rv(StPost, 88),
    case (not ((Pk =:= 6) andalso
        al_truthy(case Ck of
            AlCase_1 when AlCase_1 =:= 'ffi-box'; AlCase_1 =:= 'ffi-unbox'; AlCase_1 =:= export; AlCase_1 =:= 'export-open'; AlCase_1 =:= 'cleanup-err'; AlCase_1 =:= 'cleanup-arena'; AlCase_1 =:= 'cleanup-unw' -> true;
            _ -> nil
        end) andalso
        (Ci >= 0))) of
        true -> Cx;
        false ->
            A64 = (maps:get("arch", Cx, nil) =:= "aarch64"),
            Tfp = al_map_get_or(al_at(StPost, 1), -1, 1),
            Tsp = al_map_get_or(al_at(StPost, 1), -2, 1),
            case (not ((xcl_k(Tfp) =:= 5) andalso (xcl_k(Tsp) =:= 5))) of
                true -> xcl_err(Cx, I, "throwing call with untracked TCB_TRAP_FP/SP for catch handler");
                false ->
                    St0 = xcl_set(xcl_set(StPost, 0, 1), 81, -1),
                    St1 = case al_truthy(A64) of
                        true -> St0;
                        false -> xcl_set(xcl_set(St0, 5, Tfp), 4, Tsp)
                    end,
                    Cx1 = xcl_prop(Cx, Ci, St1),
                    case (al_truthy(A64) andalso (Ci2 >= 0) andalso (not (Ci2 =:= Ci))) of
                        true -> xcl_prop(Cx1, Ci2, St1);
                        false -> Cx1
                    end
            end
    end.

%% Verify the exact 3-instruction linear `arch_prctl(ARCH_SET_GS, old_gs)` syscall sequence at index `i`:
%% `mov $0x9e, %eax; mov $0x1001, %edi; syscall` with `rsi == OLD_GS (43)` and zero secrets.
% local
% -spec xcl_shim_step_syscall(any(), integer(), any()) -> any().
xcl_shim_step_syscall(St, I, Cx) ->
    Im = maps:get("ins", Cx, nil),
    Lead = maps:get("lead", Cx, nil),
    I1 = case (I >= 1) of
        true -> maps:get(al_wrap((I - 1)), Im, nil);
        false -> nil
    end,
    I2 = case (I >= 2) of
        true -> maps:get(al_wrap((I - 2)), Im, nil);
        false -> nil
    end,
    SeqOk = ((not (I1 =:= nil orelse I1 =:= [])) andalso
        (not (I2 =:= nil orelse I2 =:= [])) andalso
        (not maps:is_key(I, Lead)) andalso
        (not maps:is_key(al_wrap((I - 1)), Lead)) andalso
        (al_at(I2, 1) =:= 2) andalso
        (al_at(I2, 2) =:= [0]) andalso
        (al_at(I2, 9) =:= 158) andalso
        (al_at(I1, 1) =:= 2) andalso
        (al_at(I1, 2) =:= [7]) andalso
        (al_at(I1, 9) =:= 4097) andalso
        (xcl_rv(St, 6) =:= 43)),
    Cs = xcl_sec_cells(St),
    Vs = xcl_sec_keys(St, al_at(maps:get("av", Cx, nil), 2), nil),
    Gs = xcl_sec_keys(St, xcl_range(0, 16, [80]), nil),
    St1 = xcl_set(
        xcl_shim_clobber(St, [0, 1, 11, 80]),
        85,
        case al_truthy(SeqOk) of
            true -> 0;
            false -> 2
        end
    ),
    case (not al_truthy(SeqOk)) of
        true -> [St1 | ["syscall must be exact linear arch_prctl(ARCH_SET_GS, old_gs)"]];
        false -> case ((not (Cs =:= nil orelse Cs =:= [])) orelse
            (not (Vs =:= nil orelse Vs =:= [])) orelse
            (not (Gs =:= nil orelse Gs =:= []))) of
            true -> [St1 | ["secret live across arch_prctl syscall"]];
            false -> [xcl_set(St1, 81, -1)]
        end
    end.

%% Execute a validated `%gs:[disp32]` load or store (`op == 20`) inside a slow trampoline (`pk == 6`).
% local
xcl_shim_step_gs(St, Ins, Av) ->
    Mem = al_at(Ins, 4),
    Dir = al_at(Mem, 4),
    Disp = al_at(Mem, 2),
    Ss = al_at(Ins, 3),
    case (not (xcl_rv(St, 85) =:= 1)) of
        true -> [St | ["%gs: access when %gs.base is not proven to be TCB"]];
        false -> case (Dir =:= 1) of
            true -> Lv = case (Disp =:= 0) of
                true -> 11;
                false -> case (Disp =:= 208) of
                    true -> 19;
                    false -> case (Disp =:= 344) of
                        true -> al_map_get_or(al_at(St, 1), -1, 1);
                        false -> case (Disp =:= 352) of
                            true -> al_map_get_or(al_at(St, 1), -2, 1);
                            false -> case (Disp =:= 360) of
                                true -> 27;
                                false -> case (Disp =:= 70032) of
                                    true -> 43;
                                    false -> 1
                                end
                            end
                        end
                    end
                end
            end,
            xcl_finish(St, vec_set(Ins, 4, nil), Lv, Av, nil);
            false -> Sv = case (Ss =:= nil orelse Ss =:= []) of
                true -> xcl_pv(al_at(Ins, 9));
                false -> xcl_jkeys(St, Ss, -1)
            end,
            R = xcl_store_ex(St, al_vec([2, Disp, 11]), 8, Sv, xcl_rv(St, 4), 6),
            al_cons(al_car(R), case al_null(al_cdr(R)) of
    true -> nil;
    false -> [al_cdr(R)]
end)
        end
    end.

%% Execute shim-only ops `19..24` (`push imm8`, `%gs:` mov, `wrgsbase`/`syscall`/`lock xadd`, AArch64 `stp-pre`/`ldp-post`,
%% `ldaxr`/`stlxr`, `ldar`/`ldarb`). Fails closed whenever `pk` does not admit the opcode.
% -spec xcl_shim_step_op(any(), any(), integer(), any()) -> any().
xcl_shim_step_op(St, Ins, I, Cx) ->
    Op = al_at(Ins, 1),
    Pol = maps:get("pol", Cx, nil),
    Pk = al_at(Pol, 0),
    Av = maps:get("av", Cx, nil),
    Arch = maps:get("arch", Cx, nil),
    Txt = al_at(Ins, 6),
    case (Op =:= 19) of
        true -> case (not (Pk =:= 6)) of
            true -> [St | ["push imm8 is only permitted in slow trampolines"]];
            false ->
                Sp = xcl_rv(St, 4),
                case (not ((xcl_k(Sp) =:= 5) andalso (xcl_splo(Sp) =:= xcl_sphi(Sp)))) of
                    true -> [St | ["push imm8 with untracked stack pointer"]];
                    false ->
                        O = al_wrap((xcl_splo(Sp) - 8)),
                        xcl_finish(
                            xcl_set(St, 4, xcl_spv(O, O)),
                            al_vec([0, 0, nil, nil, al_vec([4, -1, 0, 8, 2, 1]), -1, "", nil, nil, 0, nil, 0]),
                            xcl_pv(al_at(Ins, 9)),
                            Av,
                            nil
                        )
                end
        end;
        false -> case (Op =:= 20) of
            true -> case (not (Pk =:= 6)) of
                true -> [St | ["TC-free shim must not access %gs:"]];
                false -> xcl_shim_step_gs(St, Ins, Av)
            end;
            false -> case (Op =:= 21) of
                true -> case (not (Pk =:= 6)) of
                    true -> [St | ["TC-free shim must not execute wrgsbase/syscall/lock"]];
                    false -> case (Txt =:= "syscall") of
                        true -> xcl_shim_step_syscall(St, I, Cx);
                        false -> case (Txt =:= "wrgsbase") of
                            true -> Sv = xcl_rv(St, al_car(al_at(Ins, 3))),
                            case (not (Sv =:= 43)) of
                                true -> [xcl_set(St, 85, 2) | ["wrgsbase requires OLD_GS provenance from rt_lib_enter"]];
                                false -> [xcl_set(St, 85, 0)]
                            end;
                            false -> case (Txt =:= "rdgsbase") of
                                true -> case (not (xcl_rv(St, 85) =:= 0)) of
                                    true -> [St | ["rdgsbase forbidden while Alien TCB is active or mixed on %gs.base (cannot forge OLD_GS)"]];
                                    false -> xcl_finish(St, vec_set(Ins, 4, nil), 43, Av, nil)
                                end;
                                false -> case (Txt =:= "lock xadd") of
                                    true -> Mem = al_at(Ins, 4),
                                    Ea = xcl_ea(St, Mem),
                                    Sv_1 = xcl_rv(St, al_car(al_at(Ins, 3))),
                                    OkM = case (al_at(Ea, 0) =:= 2) of
                                        true ->
                                            case al_truthy(xcl_global_p(al_at(Ea, 2))) of true -> (al_at(Ea, 1) =:= 0); false -> nil end;
                                        false -> nil
                                    end,
                                    OkV = ((not al_truthy(xcl_verdict_p(Sv_1))) andalso
                                        (not (Sv_1 =:= 15)) andalso
                                        ((xcl_k(Sv_1) =:= 1) orelse (Sv_1 =:= 6) orelse (Sv_1 =:= 14) orelse (Sv_1 =:= 38))),
                                    case (not al_truthy(OkM)) of
                                        true -> [St | ["lock xadd must target a public GLOBAL address"]];
                                        false -> case (not al_truthy(OkV)) of
                                            true -> [St | ["lock xadd operand must be a public scalar"]];
                                            false -> xcl_finish(St, vec_set(Ins, 4, nil), 1, Av, nil)
                                        end
                                    end;
                                    false -> [St | [("unmodeled op 21: " ++ Txt)]]
                                end
                            end
                        end
                    end
                end;
                false -> case (Op =:= 22) of
                    true -> case (not ((Pk =:= 5) orelse (Pk =:= 6) orelse (Pk =:= 8))) of
                        true -> [St | ["writeback stp/ldp is only permitted in shims"]];
                        false -> xcl_shim_step_a64_pair(St, Ins, Pol, Arch)
                    end;
                    false -> case (Op =:= 23) of
                        true -> case (not ((Pk =:= 6) orelse (Pk =:= 8))) of
                            true -> [St | ["ldaxr/stlxr is only permitted in slow trampolines"]];
                            false ->
                                Rn = al_car(al_at(Ins, 3)),
                                Bv = xcl_rv(St, Rn),
                                Sv_2 = case al_pairp(al_cdr(al_at(Ins, 3))) of
                                    true -> xcl_rv(St, al_car(al_cdr(al_at(Ins, 3))));
                                    false -> 1
                                end,
                                OkV_1 = ((not al_truthy(xcl_verdict_p(Sv_2))) andalso
                                    (not (Sv_2 =:= 15)) andalso
                                    ((xcl_k(Sv_2) =:= 1) orelse (Sv_2 =:= 6) orelse (Sv_2 =:= 14) orelse (Sv_2 =:= 38))),
                                case (not al_truthy(xcl_global_p(Bv))) of
                                    true -> [St | ["ldaxr/stlxr must target a public GLOBAL address"]];
                                    false -> case (not al_truthy(OkV_1)) of
                                        true -> [St | ["stlxr operand must be a public scalar"]];
                                        false -> xcl_finish(St, vec_set(Ins, 4, nil), 1, Av, nil)
                                    end
                                end
                        end;
                        false -> case (Op =:= 24) of
                            true -> case (Pk < 4) of
                                true -> [St | ["ldar/ldarb is only permitted in shims"]];
                                false ->
                                    Fe = xcl_a64_frame_err(St, Ins, Av),
                                    Ml = xcl_mload_ex(St, Ins, nil, Pol, Arch),
                                    Lv = al_car(Ml),
                                    Err = case Fe of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> al_cdr(Ml) end,
                                    E0 = case (Err =:= nil orelse Err =:= []) of
                                        true -> nil;
                                        false -> [Err]
                                    end,
                                    xcl_finish(
                                        St,
                                        vec_set(Ins, 4, nil),
                                        case (Lv =:= -1) of
                                            true -> 1;
                                            false -> Lv
                                        end,
                                        Av,
                                        E0
                                    )
                            end;
                            false -> [St | [("unmodeled shim op " ++ al_str(Op))]]
                        end
                    end
                end
            end
        end
    end.

%% Execute AArch64 64-bit GPR `stp-pre` (dir=2) or `ldp-post` (dir=1) using exact raw `(vec rt rt2)` in `ins[10]`,
%% enforcing 16-byte SP alignment, exact `xzr` (`31`) slot mapping, and frame / caller-stack-arg bounds.
% local
% -spec xcl_shim_step_a64_pair(any(), any(), any(), string()) -> any().
xcl_shim_step_a64_pair(St, Ins, Pol, Arch) ->
    Mem = al_at(Ins, 4),
    Dir = al_at(Mem, 4),
    Imm = al_at(Ins, 9),
    Pair = al_at(Ins, 10),
    Pk = al_at(Pol, 0),
    Sp = xcl_rv(St, 31),
    case (not ((is_tuple(Pair) andalso element(1, Pair) =:= al_vec) andalso
        (al_at(Mem, 0) =:= 31) andalso
        (xcl_k(Sp) =:= 5) andalso
        (xcl_splo(Sp) =:= xcl_sphi(Sp)))) of
        true -> [St | ["writeback stp/ldp with non-sp or untracked stack pointer"]];
        false ->
            Cur = xcl_splo(Sp),
            Nlo = al_wrap((Cur + Imm)),
            Rt = al_at(Pair, 0),
            Rt2 = al_at(Pair, 1),
            case (not (((Cur band 15) =:= 0) andalso ((Nlo band 15) =:= 0) andalso (Nlo =< 0))) of
                true -> [St | ["writeback stp/ldp violates 16-byte SP alignment or entry_sp bound"]];
                false -> case (Dir =:= 2) of
                    true -> case (Imm >= 0) of
                        true -> [St | ["stp-pre must decrement sp"]];
                        false ->
                            St1 = xcl_set(St, 31, xcl_spv(Nlo, Nlo)),
                            V0 = case (Rt =:= 31) of
                                true -> xcl_pv(0);
                                false -> xcl_rv(St1, Rt)
                            end,
                            V1 = case (Rt2 =:= 31) of
                                true -> xcl_pv(0);
                                false -> xcl_rv(St1, Rt2)
                            end,
                            R0 = xcl_store_pol(St1, al_vec([0, Nlo, Nlo]), 8, V0, xcl_spv(Nlo, Nlo), Pol),
                            R1 = xcl_store_pol(
                                al_car(R0),
                                al_vec([0, al_wrap((Nlo + 8)), al_wrap((Nlo + 8))]),
                                8,
                                V1,
                                xcl_spv(Nlo, Nlo),
                                Pol
                            ),
                            E0 = case al_null(al_cdr(R0)) of
                                true -> nil;
                                false -> [al_cdr(R0)]
                            end,
                            E1 = case al_null(al_cdr(R1)) of
                                true -> E0;
                                false -> al_cons(al_cdr(R1), E0)
                            end,
                            al_cons(al_car(R1), E1)
                    end;
                    false -> RdOk = case (Imm > 0) of
                        true ->
                            case (al_wrap((Cur + 16)) =< 0) of
                                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                _ ->
                                    xcl_shim_stack_arg_ok_p(Arch, Pol, Cur, al_wrap((Cur + 16)))
                            end;
                        false -> nil
                    end,
                    case (not al_truthy(RdOk)) of
                        true -> [St | ["ldp-post reads outside frame/stack-arg window or has non-positive imm"]];
                        false ->
                            InArg = (al_wrap((Cur + 16)) > 0),
                            V0a = case al_truthy(InArg) of
                                true -> 1;
                                false -> xcl_load_ex(St, al_vec([0, Cur, Cur]), 8, nil, Pk)
                            end,
                            V1a = case al_truthy(InArg) of
                                true -> 1;
                                false -> xcl_load_ex(St, al_vec([0, al_wrap((Cur + 8)), al_wrap((Cur + 8))]), 8, nil, Pk)
                            end,
                            V0_1 = case ((V0a =:= 6) andalso (not (Pk =:= 6))) of
                                true -> 1;
                                false -> V0a
                            end,
                            V1_1 = case ((V1a =:= 6) andalso (not (Pk =:= 6))) of
                                true -> 1;
                                false -> V1a
                            end,
                            St1_1 = case (Rt =:= 31) of
                                true -> St;
                                false -> xcl_set(St, Rt, V0_1)
                            end,
                            St2 = case (Rt2 =:= 31) of
                                true -> St1_1;
                                false -> xcl_set(St1_1, Rt2, V1_1)
                            end,
                            [xcl_set(xcl_set(St2, 31, xcl_spv(Nlo, Nlo)), 81, -1)]
                    end
                end
            end
    end.

%% Decode x86-64 `%gs:`-prefixed 64-bit `[disp32]` `mov` / `movq` (`89`, `8b`, `c7`) as shim op `20`, or fail closed.
%% Rejects `0x66`/`0xF0`/`0xF2`/`0xF3` prefixes, non-REX.W partial-width forms, and any register base/index.
% -spec xcl_x86_gs_dec(string(), integer(), integer(), integer(), integer(), integer(), integer()) -> any().
xcl_x86_gs_dec(Code, P0, Q, End, Pf, Rex, B) ->
    case (not (Pf =:= 8)) of
        true -> xcl_bad(al_wrap((al_wrap((Q - P0)) + 1)), "forbidden extra prefix with %gs:");
        false -> case ((Rex band 8) =:= 0) of
            true -> xcl_bad(al_wrap((al_wrap((Q - P0)) + 1)), "non-64-bit %gs: mov (REX.W required)");
            false -> case (not ((B =:= 137) orelse (B =:= 139) orelse (B =:= 199))) of
                true -> xcl_bad(al_wrap((al_wrap((Q - P0)) + 1)), "unmodeled %gs:-prefixed instruction");
                false -> Mr = xcl_modrm(Code, al_wrap((Q + 1)), End, Rex),
                case ((Mr =:= nil orelse Mr =:= []) orelse (al_at(Mr, 1) =:= 3)) of
                    true -> xcl_bad(0, "truncated or register %gs: mov");
                    false ->
                        Isz = case (B =:= 199) of
                            true -> 4;
                            false -> 0
                        end,
                        Ip = al_wrap((al_wrap((Q + 1)) + al_at(Mr, 0))),
                        N = al_wrap((al_wrap((Ip - P0)) + Isz)),
                        Gk = al_at(Mr, 2),
                        M = al_at(Mr, 4),
                        case (al_wrap((Ip + Isz)) > End) of
                            true -> xcl_bad(0, "truncated");
                            false -> case (not ((al_at(M, 0) =:= -1) andalso (al_at(M, 1) =:= -1))) of
                                true -> xcl_bad(N, "%gs: mov must use absolute [disp32] addressing");
                                false -> case ((B =:= 199) andalso (not ((Gk band 7) =:= 0))) of
                                    true -> xcl_bad(N, "unmodeled %gs: C7");
                                    false -> case (B =:= 139) of
                                        true -> xcl_ins(N, 20, [Gk], nil, xcl_memw(M, 8, 1), -1, "mov %gs:,r");
                                        false -> case (B =:= 137) of
                                            true -> xcl_ins(N, 20, nil, [Gk], xcl_memw(M, 8, 2), -1, "mov r,%gs:");
                                            false -> vec_set(xcl_ins(N, 20, nil, nil, xcl_memw(M, 8, 2), -1, "movq imm,%gs:"), 9, xcl_s32(Code, Ip))
                                        end
                                    end
                                end
                            end
                        end
                end
            end
        end
    end.

%% Decode x86-64 64-bit `lock xadd` (`f0 REX.W 0f c1 /r`) as shim op `21`, or fail closed.
% -spec xcl_x86_lock_dec(string(), integer(), integer(), integer(), integer(), integer()) -> any().
xcl_x86_lock_dec(Code, P0, Q, End, Pf, Rex) ->
    case (not (Pf =:= 16)) of
        true -> xcl_bad(al_wrap((al_wrap((Q - P0)) + 1)), "forbidden extra prefix with lock");
        false -> case ((Rex band 8) =:= 0) of
            true -> xcl_bad(al_wrap((al_wrap((Q - P0)) + 1)), "non-64-bit lock xadd (REX.W required)");
            false -> case ((al_wrap((Q + 1)) >= End) orelse
                (not (al_at(Code, Q) =:= 15)) orelse
                (not (al_at(Code, al_wrap((Q + 1))) =:= 193))) of
                true -> xcl_bad(al_wrap((al_wrap((Q - P0)) + 1)), "unmodeled lock-prefixed instruction");
                false -> Mr = xcl_modrm(Code, al_wrap((Q + 2)), End, Rex),
                case ((Mr =:= nil orelse Mr =:= []) orelse (al_at(Mr, 1) =:= 3)) of
                    true -> xcl_bad(0, "truncated or register lock xadd");
                    false ->
                        N = al_wrap((al_wrap((Q - P0)) + al_wrap((2 + al_at(Mr, 0))))),
                        Gk = al_at(Mr, 2),
                        M = al_at(Mr, 4),
                        xcl_ins(N, 21, [Gk, 80], al_cons(Gk, xcl_mregs(M)), xcl_memw(M, 8, 0), -1, "lock xadd")
                end
            end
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

al_mod(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    M = A rem B,
    case (M =/= 0) andalso ((M < 0) =/= (B < 0)) of
        true -> M + B;
        false -> M
    end.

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

al_map_fold(Fn, Init, M) when is_function(Fn, 3), is_map(M) ->
    maps:fold(fun(K, V, Acc) -> Fn(Acc, K, V) end, Init, M);
al_map_fold(_, _, _) -> erlang:error(badarg).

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

