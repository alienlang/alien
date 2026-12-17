% [Alien pure view (erlang) | 214 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_word_builtin_info/1, xa_word_push_p/1, xa_word_pushf_p/1, xa_word_pure2_p/1, xa_word_f64load_p/1, xa_word_case_p/1, xa_word_xxh_p/1, xa_word_aead4_p/1, xa_word_keccak_p/2, xa_word_sha512_p/1, xa_word_blake2b_p/2, xa_word_sha1_p/2, xa_word_hmac_keyed_p/2, xa_word_modexp_p/2, xa_word_ret_type/2, xa_word_arg_type/3, xa_word_rt_f64_p/1, xa_word_rt_bitop_p/1, xa_word_bitop_lop/1, xa_word_rt_bits_p/1, xa_word_rt_kind/1, xa_word_strbuf_rt_p/1, xa_word_rt_kind_fact/1, xa_word_rt_fix_p/1, xa_word_rt_fixres_p/1, xa_word_rt_nogc_p/1, xa_word_rt_arity/1, xa_word_rt_arity2_p/1, xa_word_rt_arity1_p/1, xa_word_ntt_rt_p/1, xa_word_rt_arity3_p/1, xa_word_rt_arity5_p/1, xa_word_rt_arity6_p/1, xa_word_rt_arity7_p/1, xa_word_rt_arity8_p/1, xa_word_rt_arity4_p/1, xa_word_rt_arity9_p/1, xa_word_rt_arity11_p/1, xa_word_rt_arity12_p/1, xa_word_rt_zc_ffi_p/1, xa_word_zc_ffi_code/1, xa_word_zc_ffi_lower_builtin/1, xa_word_zc_ffi_argc_ok_p/2, xa_word_push_rt_width/1, xa_word_pushf_rt_width/1, xa_word_u8load_width/1, xa_word_u8set_width/1, xa_word_load_rt_kind/1, xa_air_h2l_word_p/7, xa_air_h2l_word_pushf_p/4, xa_air_h2l_word_emit/10, xa_air_h2l_word_emit_mulhi/8, xa_air_h2l_word_owner_guard/4, xa_air_h2l_word_push_store/5, xa_air_h2l_word_emit_push/7, xa_air_h2l_word_push_val/6, xa_air_h2l_word_push_raw/4, xa_air_h2l_word_push_cold/4, xa_air_h2l_word_span/1, xa_air_h2l_word_mem/1, xa_air_h2l_word_value/4, xa_air_h2l_word_str_guards/7, xa_air_h2l_word_fix_check/6, xa_air_h2l_emit_str_word/10, xa_air_h2l_word_emit_wide/10, xa_air_h2l_word_bounds_tr/7, xa_air_h2l_word_guard_trap/8, xa_air_h2l_word_raw_idx/4, xa_air_h2l_word_bounds/7, xa_air_h2l_word_f64_p/3, xa_air_h2l_word_f64_load/5, xa_air_h2l_word_emit_f64/12, xa_air_h2l_word_f2b_p/4, xa_air_h2l_word_emit_f2b/4, xa_air_h2l_word_b2f_p/3, xa_air_h2l_word_b2f_big/5, xa_air_h2l_word_emit_b2f/6, xa_word_b2f_const_bits/5, xa_air_h2l_word_bitop_p/4, xa_air_h2l_word_emit_bitop/5, xa_air_h2l_word_u8load_raw/5, xa_air_h2l_word_emit_u8load/9, xa_air_h2l_word_u8set_store/6, xa_air_h2l_word_emit_u8set/8, xa_air_h2l_word_emit_u8copy/11, xa_air_h2l_word_u8mut_p/5, xa_air_h2l_word_emit_u8mut/10, xa_air_l_dual_tvec_p/3, xa_air_l_dual_guards_map/2, xa_air_l_dual_self_rec_p/2, xa_air_l_dual_nproven_p/3, xa_word_u64_cw_rt_kind/1, xa_word_u64_bclo_specs/0, xa_word_u64_rt1_p/1, xa_word_u64_rt2_p/1, xa_word_u64_rt_p/1, xa_word_u64_canon_rt_p/1, xa_word_u64_bin_lop/1, xa_word_u64_cmp_lop/1, xa_word_u64_norm_i64/1, xa_word_u64_const_i64/4, xa_word_u64_const_canon/4, xa_word_u64_put_map/4, xa_word_u64_lookup/2, xa_word_u64_lookup_canon/2, xa_word_u64_lookup_signed/2, xa_word_u64_lookup_fix_p/2, xa_word_u64_has_call_blks/3, xa_word_u64_has_call_insts/3, xa_word_u64_peel_clean_blks/3, xa_word_u64_peel_clean_insts/3, xa_word_u64_peel_edges/5, xa_word_u64_peel_term_edges/3, xa_word_u64_peel_prod_p/3, xa_word_u64_peel_param_ok/7, xa_word_u64_peel_any_param/7, xa_word_u64_peel_sfx/3, xa_word_u64_peel_sfx_free_p/2, xa_word_u64_peel_maps/6, xa_word_u64_peel_add_ps/3, xa_word_u64_peel_add_is/5, xa_word_u64_peel_facts/3, xa_word_u64_peel_vops/3, xa_word_u64_peel_bref/5, xa_word_u64_peel_ops/6, xa_word_u64_peel_ps/3, xa_word_u64_peel_is/6, xa_word_u64_peel_ds/3, xa_word_u64_peel_orig/6, xa_word_u64_peel_clone/6, xa_word_u64_peel_entry/2, xa_word_u64_prod_kind/4, xa_word_u64_scan_prods/10, xa_word_u64_scan_prods_is/11, xa_word_u64_cons_kind/5, xa_word_u64_param_cands/7, xa_word_u64_add_bcands/4, xa_word_u64_edge_ok_p/9, xa_word_u64_edge_prune/11, xa_word_u64_edge_prune_ps/11, xa_word_u64_edges_all_ok/9, xa_word_u64_edge_fix/9, xa_word_u64_mark_box/4, xa_word_u64_scan_puses/14, xa_word_u64_scan_puses_is/8, xa_word_u64_scan_tm_ops/6, xa_word_u64_scan_edge_deps/6, xa_word_u64_filter_umat/4, xa_word_u64_filter_names/3, xa_word_u64_eq_edge_ok_p/9, xa_word_u64_eq_edges_ok/10, xa_word_u64_eq_prune_blks/13, xa_word_u64_eq_prune_ps/13, xa_word_u64_eq_fix/17, xa_word_u64_param_names/3, xa_word_u64_mark_arg/6, xa_word_u64_scan_elide/12, xa_word_u64_scan_elide_is/11, xa_word_u64_ev_bad/12, xa_word_u64_init/11, xa_word_u64_block_params/3, xa_word_u64_blk_setup/9, xa_word_u64_mat_blk/3, xa_word_u64_edge_arg/5, xa_word_u64_edge_args/7, xa_word_u64_term_ops/7, xa_word_u64_close_both/6, xa_word_u64_unbox_op/6, xa_word_u64_as_var/2, xa_word_u64_box_to/5, xa_word_u64_op_fix_p/3, xa_word_u64_bin_fixsafe_p/5, xa_word_u64_emit_rot/5, xa_word_u64_emit_udiv/5, xa_word_u64_call_p/4, xa_word_u64_emit/8, xa_word_l_cse_addc_fn/1, xa_word_l_sr_umulh/4, xa_word_l_fold_loadx_add/6, xa_word_l_sc_check_imm/4, xa_word_l_sr_umulh_step/29, xa_word_l_sc_resolve_param/13, xa_word_kd_caller_u64_const/3]).

%% Parse unsigned decimal integer in `s[i..end)`.
% local
xa_word_bi_uint(S, I, End, Acc) ->
    case (I >= End) of
        true -> Acc;
        false ->
            xa_word_bi_uint(
                S,
                al_wrap((I + 1)),
                End,
                al_wrap((al_wrap((Acc * 10)) + al_wrap((al_at(S, I) - 48))))
            )
    end.

%% Parse signed decimal integer in `s[i..end)` (optional leading `-` at `i` only).
% local
xa_word_bi_int(S, I, End) ->
    case ((I < End) andalso (al_at(S, I) =:= 45)) of
        true -> al_wrap((0 - xa_word_bi_uint(S, al_wrap((I + 1)), End, 0)));
        false -> xa_word_bi_uint(S, I, End, 0)
    end.

%% Look up `name` in `|name:arity:stem|` flat string table, returning `(arity "rt_b_<stem>" "rt_clo_<stem>")` or nil.
% local
xa_word_bi_find(Name, Tbl) ->
    P0 = xa_kv_pos(Name, Tbl),
    case (P0 < 0) of
        true -> nil;
        false ->
            Sp = string_find(Tbl, " ", P0),
            C2 = string_find(Tbl, ":", P0),
            Has2 = ((C2 >= 0) andalso (C2 < Sp)),
            Ar = xa_word_bi_int(
                Tbl,
                P0,
                case al_truthy(Has2) of
                    true -> C2;
                    false -> Sp
                end
            ),
            Stem = case al_truthy(Has2) of
                true -> al_sub(Tbl, al_wrap((C2 + 1)), Sp);
                false -> xa_bi_stem_u(Name, 0, al_len(Name), nil)
            end,
            [Ar, ("rt_b_" ++ Stem), ("rt_clo_" ++ Stem)]
    end.

%% Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
%% entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
xa_word_builtin_info(Name) ->
    xa_word_bi_find(
        Name,
        " bytes-u16-at:2 bytes-u56-at:2 bytes-u16be-at:2 bytes-u32be-at:2 fxmulhi:2 strbuf-push-u16!:2 strbuf-push-u32!:2 strbuf-push-u56!:2 strbuf-push-u64!:2 bytes-f64-at:2 bytes-f32-at:2 bytes-f64be-at:2 f64-vec-make:2 vec-make:2 bytes-ascii-upcase:1 bytes-ascii-downcase:1 bytes-xxh32:4 bytes-xxh64:4 bytes-xxh64-low:4 strbuf-push-f64!:2 strbuf-push-f32!:2 bytes-aes128-ecb-block:2 bytes-aes256-ecb-block:2 bytes-aes128-ecb-decrypt-block:2 bytes-aes256-ecb-decrypt-block:2 bytes-aes128-cbc-mac:3 bytes-aes128-ctr32be:3 bytes-aes128-ccm-star-seal:5 bytes-aes128-ccm-star-open:5 bytes-chacha20-block:3 bytes-chacha20-xor:4 bytes-aes128-gcm-seal:4 bytes-aes128-gcm-open:4 bytes-aes256-gcm-seal:4 bytes-aes256-gcm-open:4 bytes-aes128-gcm-seal-iv:4 bytes-aes128-gcm-open-iv:4 bytes-aes256-gcm-seal-iv:4 bytes-aes256-gcm-open-iv:4 bytes-chacha20-poly1305-seal:4 bytes-chacha20-poly1305-open:4 bytes-aes256-gcm-siv-seal:4 bytes-aes256-gcm-siv-open:4 secret-slot-from-bytes:1 secret-slot-from-ffi:2 secret-slot-random:1 secret-slot-len:1 secret-slot-live-p:1 secret-slot-slice:3 secret-slot-concat:2 secret-slot-wipe!:1 secret-slot-aead-seal:5 secret-slot-aead-open:5 secret-slot-aead-seal-into:7 secret-slot-aead-open-into:7 secret-slot-tls13-seal:5 secret-slot-tls13-open:4 secret-slot-quic-1rtt-seal-into:8 secret-slot-quic-1rtt-open-into:7 secret-slot-hmac-into:3 secret-slot-hkdf-expand:4 secret-slot-hkdf-iv12:3 secret-slot-aes128-ecb:2 secret-slot-aes256-ecb:2 secret-slot-aes128-ecb-into:4 secret-slot-aes256-ecb-into:4 secret-slot-aes128-ecb-u64:3 secret-slot-aes128-hp-mask5:3 secret-slot-ct-eq:2 bytes-keccak-f1600:1 bytes-sha512:1 bytes-sha384:1 bytes-sha1:1 bytes-hmac-sha1:2 bytes-hmac-sha256-init:1 bytes-hmac-sha256-mac:2 bytes-hmac-sha384-init:1 bytes-hmac-sha384-mac:2 bytes-hkdf-sha256-expand:3 bytes-hkdf-sha256-expand-label:4 bytes-sha256-midstate:1 bytes-sha256-from-midstate:5 bytes-sha256-slice:4 bytes-blake2b:3 bytes-blake2b-param:5 bytes-modexp-ct:3 bytes-keccak-absorb:3 bytes-keccak-sponge:4 bytes-keccak-f1600-4x:1 bytes-keccak-xof4x:4 f64->bits:1:f64_to_bits bits->f64:1:bits_to_f64 f16-bits->f32:1:f16_bits_to_f32 f32->f16-bits:1:f32_to_f16_bits i64-popcnt:1 i64-ctz:1 i64-clz:1 crc32-ieee-str:4 crc32-ieee-u8-vec:4 adler32-update:4 adler32-combine:3 u64:1 u64->i64:1:u64_to_i64 u64-not:1 u64-bswap:1 u64+:2:u64_add u64-:2:u64_sub u64*:2:u64_mul u64-mulhi:2 u64-div:2 u64-rem:2 u64-add-carry:2 u64-sub-borrow:2 u64-and:2 u64-or:2 u64-xor:2 u64-shl:2 u64-shr:2 u64-sar:2 u64-rotl:2 u64-rotr:2 u64=:2:u64_eq u64<:2:u64_lt u64<=:2:u64_le u64>:2:u64_gt u64>=:2:u64_ge "
    ).

%% The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
xa_word_push_p(Hn) ->
    xa_str_in(Hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!").

%% The strbuf float appends, shaped like the integer ones: the 8 IEEE-754 bytes of a number as f64, or the 4 of its
%% single rounding.
xa_word_pushf_p(Hn) ->
    xa_str_in(Hn, "strbuf-push-f64!", "strbuf-push-f32!").

%% Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
%% fixnum (static type `i64`).
xa_word_pure2_p(Hn) ->
    xa_set_has(
        Hn,
        " bytes-u16-at bytes-u32-at bytes-u56-at bytes-u16be-at bytes-u32be-at fxmulhi u8-vec-u16-at u8-vec-u32-at u8-vec-u56-at "
    ).

%% The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64.
xa_word_f64load_p(Hn) ->
    xa_str_in(Hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at").

%% The ASCII case maps, each returning its argument itself when no byte changes.
xa_word_case_p(Hn) ->
    xa_str_in(Hn, "bytes-ascii-upcase", "bytes-ascii-downcase").

%% The range hashes `(s start end seed)`: XXH32, the exact XXH64 and the low 32 bits of the XXH64.
xa_word_xxh_p(Hn) ->
    xa_str_in(Hn, "bytes-xxh32", "bytes-xxh64", "bytes-xxh64-low").

%% The 4-argument AEAD seal/open builtins `(key nonce aad data)`.
xa_word_aead4_p(Hn) ->
    xa_set_has(
        Hn,
        " bytes-aes128-gcm-seal bytes-aes128-gcm-open bytes-aes256-gcm-seal bytes-aes256-gcm-open bytes-aes128-gcm-seal-iv bytes-aes128-gcm-open-iv bytes-aes256-gcm-seal-iv bytes-aes256-gcm-open-iv bytes-chacha20-poly1305-seal bytes-chacha20-poly1305-open bytes-aes256-gcm-siv-seal bytes-aes256-gcm-siv-open "
    ).

%% The Keccak builtins `(bytes-keccak-f1600 st)`, `(bytes-keccak-absorb msg rate ds)`,
%% `(bytes-keccak-sponge msg rate ds outlen)` and the 4-way `(bytes-keccak-f1600-4x st4)` and
%% `(bytes-keccak-xof4x msgs rate ds outlen)`, keyed by their exact arity.
xa_word_keccak_p(Hn, Argc) ->
    case (Hn =:= "bytes-keccak-f1600") of
        true -> (Argc =:= 1);
        false -> case (Hn =:= "bytes-keccak-absorb") of
            true -> (Argc =:= 3);
            false -> case (Hn =:= "bytes-keccak-sponge") of
                true -> (Argc =:= 4);
                false -> case (Hn =:= "bytes-keccak-f1600-4x") of
                    true -> (Argc =:= 1);
                    false -> case (Hn =:= "bytes-keccak-xof4x") of
                        true -> (Argc =:= 4);
                        false -> nil
                    end
                end
            end
        end
    end.

%% The one-argument SHA-2 builtins `(bytes-sha512 s)` and `(bytes-sha384 s)`.
xa_word_sha512_p(Hn) ->
    xa_str_in(Hn, "bytes-sha512", "bytes-sha384").

%% The RFC 7693 BLAKE2b builtins `(bytes-blake2b data out-len key)` and `(bytes-blake2b-param data out-len key salt personal)`.
xa_word_blake2b_p(Hn, Argc) ->
    case (Hn =:= "bytes-blake2b") of
        true -> (Argc =:= 3);
        false -> case (Hn =:= "bytes-blake2b-param") of
            true -> (Argc =:= 5);
            false -> nil
        end
    end.

%% The FIPS 180-4 SHA-1 and RFC 2104 HMAC-SHA1 builtins `(bytes-sha1 data)` and `(bytes-hmac-sha1 key msg)`.
xa_word_sha1_p(Hn, Argc) ->
    case (Hn =:= "bytes-sha1") of
        true -> (Argc =:= 1);
        false -> case (Hn =:= "bytes-hmac-sha1") of
            true -> (Argc =:= 2);
            false -> nil
        end
    end.

%% The keyed HMAC-SHA256 and SHA-256 midstate/slice builtins `(bytes-hmac-sha256-init key)`, `(bytes-hmac-sha256-mac state64 msg)`,
%% `(bytes-sha256-midstate blk)`, `(bytes-sha256-from-midstate st32 hdr msg prefix-bytes out-len)`, and `(bytes-sha256-slice hdr data off len)`.
xa_word_hmac_keyed_p(Hn, Argc) ->
    case ((Hn =:= "bytes-hmac-sha256-init") orelse (Hn =:= "bytes-hmac-sha384-init")) of
        true -> (Argc =:= 1);
        false -> case ((Hn =:= "bytes-hmac-sha256-mac") orelse (Hn =:= "bytes-hmac-sha384-mac")) of
            true -> (Argc =:= 2);
            false -> case (Hn =:= "bytes-hkdf-sha256-expand") of
                true -> (Argc =:= 3);
                false -> case (Hn =:= "bytes-hkdf-sha256-expand-label") of
                    true -> (Argc =:= 4);
                    false -> case (Hn =:= "bytes-sha256-midstate") of
                        true -> (Argc =:= 1);
                        false -> case (Hn =:= "bytes-sha256-from-midstate") of
                            true -> (Argc =:= 5);
                            false -> case (Hn =:= "bytes-sha256-slice") of
                                true -> (Argc =:= 4);
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`.
xa_word_modexp_p(Hn, Argc) ->
    ((Hn =:= "bytes-modexp-ct") andalso (Argc =:= 3)).

%% Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
%% f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
%% XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
%% f64 (`bits->f64`).
% local
% -spec xa_word_ret_arity_ok(integer(), any()) -> any().
xa_word_ret_arity_ok(Ac, Argc) ->
    case Ac of
        49 -> (Argc =:= 1);
        50 -> (Argc =:= 2);
        51 -> (Argc =:= 3);
        52 -> (Argc =:= 4);
        53 -> (Argc =:= 5);
        54 -> (Argc =:= 6);
        55 -> (Argc =:= 7);
        56 -> (Argc =:= 8);
        _ -> nil
    end.

% local
% -spec xa_word_ret_decode(integer()) -> any().
xa_word_ret_decode(Tc) ->
    case Tc of
        97 -> "f64-vec";
        98 -> "vec";
        99 -> "str";
        100 -> 1;
        101 -> "u8-vec";
        102 -> "opt:u8-vec";
        103 -> "i32-vec";
        104 -> "i64-vec";
        105 -> "int";
        106 -> "f64";
        107 -> "bool";
        _ -> 0
    end.

xa_word_ret_type(Hn, Argc) ->
    Tbl = " f64-vec-make:2a vec-make:2b bytes-aes128-ecb-block:2c bytes-aes256-ecb-block:2c bytes-aes128-ecb-decrypt-block:2c bytes-aes256-ecb-decrypt-block:2c bytes-aes128-cbc-mac:3c bytes-aes128-ctr32be:3c bytes-aes128-ccm-star-seal:5c bytes-chacha20-block:3c bytes-chacha20-xor:4c bytes-aes128-gcm-seal:4c bytes-aes256-gcm-seal:4c bytes-aes128-gcm-seal-iv:4c bytes-aes256-gcm-seal-iv:4c bytes-chacha20-poly1305-seal:4c bytes-aes256-gcm-siv-seal:4c secret-slot-from-bytes:1d secret-slot-random:1d secret-slot-len:1d secret-slot-concat:2d secret-slot-from-ffi:2d secret-slot-slice:3d secret-slot-aead-seal:5c secret-slot-tls13-seal:5c secret-slot-aead-seal-into:7e secret-slot-aead-open-into:7f secret-slot-quic-1rtt-seal-into:8e secret-slot-quic-1rtt-open-into:7f i32-vec-argon2-fill-block:7g i32-vec-vp8l-xform:6g i32-vec-jpeg-idct8x8:5g i32-vec-simd-batch:5g i32-vec-cms3-add:5g i32-vec-cms3-sum:4d i64-vec-jpeg-fdct8x8:7h secret-slot-hmac-into:3d secret-slot-hkdf-expand:4d secret-slot-hkdf-iv12:3c secret-slot-aes128-ecb:2c secret-slot-aes256-ecb:2c secret-slot-aes128-ecb-into:4e secret-slot-aes256-ecb-into:4e secret-slot-aes128-ecb-u64:3i secret-slot-aes128-hp-mask5:3d f64->bits:1i bits->f64:1j f16-bits->f32:1j f32->f16-bits:1d f64-fma:3j f32-fma:3j i64-vec-ntt:4h i64-vec-pqmul:4h i64-vec-ecc:4h crc32-ieee-str:4d crc32-ieee-u8-vec:4d adler32-update:4d adler32-combine:3d u64:1i u64->i64:1i u64-not:1i u64-bswap:1i u64+:2i u64-:2i u64*:2i u64-mulhi:2i u64-div:2i u64-rem:2i u64-and:2i u64-or:2i u64-xor:2i u64-shl:2i u64-shr:2i u64-sar:2i u64-rotl:2i u64-rotr:2i u64-add-carry:2d u64-sub-borrow:2d u64=:2k u64<:2k u64<=:2k u64>:2k u64>=:2k ",
    P = xa_kv_pos(Hn, Tbl),
    case ((P >= 0) andalso al_truthy(xa_word_ret_arity_ok(al_at(Tbl, P), Argc))) of
        true -> xa_word_ret_decode(al_at(Tbl, al_wrap((P + 1))));
        false -> case ((Argc =:= 2) andalso al_truthy(xa_word_f64load_p(Hn))) of
            true -> "f64";
            false -> case ((Argc =:= 1) andalso al_truthy(xa_word_case_p(Hn))) of
                true -> "str";
                false -> case ((Argc =:= 4) andalso al_truthy(xa_word_xxh_p(Hn))) of
                    true -> case (Hn =:= "bytes-xxh64") of
                        true -> "int";
                        false -> 1
                    end;
                    false -> case (al_truthy(xa_word_keccak_p(Hn, Argc)) orelse
                        ((Argc =:= 1) andalso al_truthy(xa_word_sha512_p(Hn))) orelse
                        al_truthy(xa_word_blake2b_p(Hn, Argc)) orelse
                        al_truthy(xa_word_sha1_p(Hn, Argc)) orelse
                        al_truthy(xa_word_hmac_keyed_p(Hn, Argc)) orelse
                        al_truthy(xa_word_modexp_p(Hn, Argc))) of
                        true -> "str";
                        false -> 0
                    end
                end
            end
        end
    end.

%% Static argument type of a wave-2 or wave-3 builtin call (0 = any): the loads take a string and an integer
%% offset, f64-vec-make an integer count and any number, vec-make an integer count and any fill, the ASCII case maps
%% and AEAD builtins take strings, the range hashes a string, two fixnum bounds and an exact integer seed, and
%% `bits->f64` an exact integer (`f64->bits` is typed with the other unary f64 builtins in xa_comp_types.aln).
xa_word_arg_type(Hn, Argc, Idx) ->
    case ((Argc =:= 2) andalso al_truthy(xa_word_f64load_p(Hn))) of
        true -> case (Idx =:= 0) of
            true -> "str";
            false -> 1
        end;
        false -> case ((Argc =:= 2) andalso al_truthy(xa_str_in(Hn, "f64-vec-make", "vec-make"))) of
            true -> case (Idx =:= 0) of
                true -> 1;
                false -> 0
            end;
            false -> case ((Argc =:= 2) andalso
                al_truthy(xa_str_in(
                    Hn,
                    "bytes-aes128-ecb-block",
                    "bytes-aes256-ecb-block",
                    "bytes-aes128-ecb-decrypt-block",
                    "bytes-aes256-ecb-decrypt-block"
                ))) of
                true -> "str";
                false -> case ((Argc =:= 3) andalso al_truthy(xa_str_in(Hn, "bytes-aes128-cbc-mac", "bytes-aes128-ctr32be"))) of
                    true -> "str";
                    false -> case ((Argc =:= 5) andalso
                        al_truthy(xa_str_in(Hn, "bytes-aes128-ccm-star-seal", "bytes-aes128-ccm-star-open"))) of
                        true -> case (Idx =:= 4) of
                            true -> 1;
                            false -> "str"
                        end;
                        false -> case ((Argc =:= 3) andalso (Hn =:= "bytes-chacha20-block")) of
                            true -> case (Idx =:= 1) of
                                true -> 1;
                                false -> "str"
                            end;
                            false -> case ((Argc =:= 4) andalso (Hn =:= "bytes-chacha20-xor")) of
                                true -> case (Idx =:= 1) of
                                    true -> 1;
                                    false -> "str"
                                end;
                                false -> case ((Argc =:= 1) andalso al_truthy(xa_word_case_p(Hn))) of
                                    true -> "str";
                                    false -> case ((Argc =:= 4) andalso al_truthy(xa_word_xxh_p(Hn))) of
                                        true -> case (Idx =:= 0) of
                                            true -> "str";
                                            false -> case (Idx =:= 3) of
                                                true -> "int";
                                                false -> 1
                                            end
                                        end;
                                        false -> case ((Argc =:= 4) andalso al_truthy(xa_word_aead4_p(Hn))) of
                                            true -> "str";
                                            false -> case ((Argc =:= 1) andalso (Hn =:= "secret-slot-from-bytes")) of
                                                true -> "str";
                                                false -> case ((Argc =:= 2) andalso (Hn =:= "secret-slot-from-ffi")) of
                                                    true -> "int";
                                                    false -> case ((Argc =:= 1) andalso
                                                        al_truthy(xa_str_in(Hn, "secret-slot-random", "secret-slot-len", "secret-slot-live-p", "secret-slot-wipe!"))) of
                                                        true -> 1;
                                                        false -> case ((Argc =:= 2) andalso (Hn =:= "secret-slot-concat")) of
                                                            true -> 1;
                                                            false -> case ((Argc =:= 3) andalso (Hn =:= "secret-slot-slice")) of
                                                                true -> 1;
                                                                false -> case ((Argc =:= 5) andalso
                                                                    al_truthy(xa_str_in(Hn, "secret-slot-aead-seal", "secret-slot-aead-open"))) of
                                                                    true -> case (Idx < 2) of
                                                                        true -> 1;
                                                                        false -> "str"
                                                                    end;
                                                                    false -> case ((Argc =:= 5) andalso (Hn =:= "secret-slot-tls13-seal")) of
                                                                        true -> case (Idx < 4) of
                                                                            true -> 1;
                                                                            false -> "str"
                                                                        end;
                                                                        false -> case ((Argc =:= 4) andalso (Hn =:= "secret-slot-tls13-open")) of
                                                                            true -> case (Idx < 3) of
                                                                                true -> 1;
                                                                                false -> "str"
                                                                            end;
                                                                            false -> case ((Argc =:= 7) andalso
                                                                                al_truthy(xa_str_in(Hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into"))) of
                                                                                true -> case ((Idx =:= 0) orelse (Idx =:= 5)) of
                                                                                    true -> "u8-vec";
                                                                                    false -> case ((Idx =:= 3) orelse (Idx =:= 4)) of
                                                                                        true -> "str";
                                                                                        false -> 1
                                                                                    end
                                                                                end;
                                                                                false -> case ((Argc =:= 8) andalso (Hn =:= "secret-slot-quic-1rtt-seal-into")) of
                                                                                    true -> case ((Idx =:= 0) orelse (Idx =:= 6)) of
                                                                                        true -> "u8-vec";
                                                                                        false -> case (Idx =:= 3) of
                                                                                            true -> "int";
                                                                                            false -> 1
                                                                                        end
                                                                                    end;
                                                                                    false -> case ((Argc =:= 7) andalso (Hn =:= "secret-slot-quic-1rtt-open-into")) of
                                                                                        true -> case ((Idx =:= 0) orelse (Idx =:= 5)) of
                                                                                            true -> "u8-vec";
                                                                                            false -> case (Idx =:= 3) of
                                                                                                true -> "int";
                                                                                                false -> 1
                                                                                            end
                                                                                        end;
                                                                                        false -> case ((Argc =:= 7) andalso (Hn =:= "i32-vec-argon2-fill-block")) of
                                                                                            true -> case (Idx =:= 0) of
                                                                                                true -> "i32-vec";
                                                                                                false -> case ((Idx =:= 2) orelse (Idx =:= 4)) of
                                                                                                    true -> 0;
                                                                                                    false -> 1
                                                                                                end
                                                                                            end;
                                                                                            false -> case ((Argc =:= 6) andalso (Hn =:= "i32-vec-vp8l-xform")) of
                                                                                                true -> case ((Idx =:= 1) orelse (Idx =:= 3)) of
                                                                                                    true -> "i32-vec";
                                                                                                    false -> 1
                                                                                                end;
                                                                                                false -> case ((Argc =:= 5) andalso (Hn =:= "i32-vec-jpeg-idct8x8")) of
                                                                                                    true -> case (Idx =:= 0) of
                                                                                                        true -> "i32-vec";
                                                                                                        false -> case (Idx =:= 3) of
                                                                                                            true -> "i64-vec";
                                                                                                            false -> 1
                                                                                                        end
                                                                                                    end;
                                                                                                    false -> case ((Argc =:= 5) andalso (Hn =:= "i32-vec-simd-batch")) of
                                                                                                        true -> case ((Idx >= 1) andalso (Idx =< 3)) of
                                                                                                            true -> "i32-vec";
                                                                                                            false -> 1
                                                                                                        end;
                                                                                                        false -> case ((Argc =:= 5) andalso (Hn =:= "i32-vec-cms3-add")) of
                                                                                                            true -> case (Idx =:= 0) of
                                                                                                                true -> "i32-vec";
                                                                                                                false -> case (Idx =:= 1) of
                                                                                                                    true -> "i64-vec";
                                                                                                                    false -> 1
                                                                                                                end
                                                                                                            end;
                                                                                                            false -> case ((Argc =:= 4) andalso (Hn =:= "i32-vec-cms3-sum")) of
                                                                                                                true -> case (Idx =:= 0) of
                                                                                                                    true -> "i32-vec";
                                                                                                                    false -> case (Idx =:= 1) of
                                                                                                                        true -> "i64-vec";
                                                                                                                        false -> 1
                                                                                                                    end
                                                                                                                end;
                                                                                                                false -> case ((Argc =:= 7) andalso (Hn =:= "i64-vec-jpeg-fdct8x8")) of
                                                                                                                    true -> case ((Idx =:= 0) orelse (Idx =:= 5)) of
                                                                                                                        true -> "i64-vec";
                                                                                                                        false -> case (Idx =:= 2) of
                                                                                                                            true -> "u8-vec";
                                                                                                                            false -> 1
                                                                                                                        end
                                                                                                                    end;
                                                                                                                    false -> case ((Argc =:= 3) andalso
                                                                                                                        al_truthy(xa_str_in(Hn, "secret-slot-hmac-into", "secret-slot-hkdf-iv12"))) of
                                                                                                                        true -> case (Idx < 2) of
                                                                                                                            true -> 1;
                                                                                                                            false -> "str"
                                                                                                                        end;
                                                                                                                        false -> case ((Argc =:= 4) andalso (Hn =:= "secret-slot-hkdf-expand")) of
                                                                                                                            true -> case (Idx =:= 2) of
                                                                                                                                true -> "str";
                                                                                                                                false -> 1
                                                                                                                            end;
                                                                                                                            false -> case ((Argc =:= 2) andalso
                                                                                                                                al_truthy(xa_str_in(Hn, "secret-slot-aes128-ecb", "secret-slot-aes256-ecb"))) of
                                                                                                                                true -> case (Idx =:= 0) of
                                                                                                                                    true -> 1;
                                                                                                                                    false -> "str"
                                                                                                                                end;
                                                                                                                                false -> case ((Argc =:= 4) andalso
                                                                                                                                    al_truthy(xa_str_in(Hn, "secret-slot-aes128-ecb-into", "secret-slot-aes256-ecb-into"))) of
                                                                                                                                    true -> case ((Idx =:= 0) orelse (Idx =:= 2)) of
                                                                                                                                        true -> "u8-vec";
                                                                                                                                        false -> 1
                                                                                                                                    end;
                                                                                                                                    false -> case ((Argc =:= 3) andalso
                                                                                                                                        al_truthy(xa_str_in(Hn, "secret-slot-aes128-ecb-u64", "secret-slot-aes128-hp-mask5"))) of
                                                                                                                                        true -> case (Idx =:= 1) of
                                                                                                                                            true -> 0;
                                                                                                                                            false -> 1
                                                                                                                                        end;
                                                                                                                                        false -> case ((Argc =:= 2) andalso (Hn =:= "secret-slot-ct-eq")) of
                                                                                                                                            true -> 1;
                                                                                                                                            false -> case ((Argc =:= 1) andalso al_truthy(xa_str_in(Hn, "bits->f64", "f16-bits->f32"))) of
                                                                                                                                                true -> "int";
                                                                                                                                                false -> case al_truthy(xa_word_keccak_p(Hn, Argc)) of
                                                                                                                                                    true -> case (Idx =:= 0) of
                                                                                                                                                        true -> "str";
                                                                                                                                                        false -> 1
                                                                                                                                                    end;
                                                                                                                                                    false -> case ((Argc =:= 1) andalso al_truthy(xa_word_sha512_p(Hn))) of
                                                                                                                                                        true -> "str";
                                                                                                                                                        false -> case al_truthy(xa_word_blake2b_p(Hn, Argc)) of
                                                                                                                                                            true -> case (Idx =:= 1) of
                                                                                                                                                                true -> 1;
                                                                                                                                                                false -> "str"
                                                                                                                                                            end;
                                                                                                                                                            false -> case al_truthy(xa_word_sha1_p(Hn, Argc)) of
                                                                                                                                                                true -> "str";
                                                                                                                                                                false -> case al_truthy(xa_word_hmac_keyed_p(Hn, Argc)) of
                                                                                                                                                                    true -> case (((Hn =:= "bytes-sha256-from-midstate") andalso (Idx >= 3)) orelse
                                                                                                                                                                        ((Hn =:= "bytes-sha256-slice") andalso (Idx >= 2)) orelse
                                                                                                                                                                        ((Hn =:= "bytes-hkdf-sha256-expand") andalso (Idx =:= 2)) orelse
                                                                                                                                                                        ((Hn =:= "bytes-hkdf-sha256-expand-label") andalso (Idx =:= 3))) of
                                                                                                                                                                        true -> 1;
                                                                                                                                                                        false -> "str"
                                                                                                                                                                    end;
                                                                                                                                                                    false -> case al_truthy(xa_word_modexp_p(Hn, Argc)) of
                                                                                                                                                                        true -> "str";
                                                                                                                                                                        false -> case ((Argc =:= 4) andalso (Hn =:= "i64-vec-ntt")) of
                                                                                                                                                                            true -> case (Idx =:= 0) of
                                                                                                                                                                                true -> "i64-vec";
                                                                                                                                                                                false -> 1
                                                                                                                                                                            end;
                                                                                                                                                                            false -> case ((Argc =:= 4) andalso (Hn =:= "i64-vec-pqmul")) of
                                                                                                                                                                                true -> case (Idx < 3) of
                                                                                                                                                                                    true -> "i64-vec";
                                                                                                                                                                                    false -> 1
                                                                                                                                                                                end;
                                                                                                                                                                                false -> case ((Argc =:= 4) andalso (Hn =:= "i64-vec-ecc")) of
                                                                                                                                                                                    true -> case (Idx =:= 0) of
                                                                                                                                                                                        true -> "i64-vec";
                                                                                                                                                                                        false -> case (Idx =:= 1) of
                                                                                                                                                                                            true -> "str";
                                                                                                                                                                                            false -> 1
                                                                                                                                                                                        end
                                                                                                                                                                                    end;
                                                                                                                                                                                    false -> case ((Argc =:= 4) andalso (Hn =:= "crc32-ieee-str")) of
                                                                                                                                                                                        true -> case (Idx =:= 1) of
                                                                                                                                                                                            true -> "str";
                                                                                                                                                                                            false -> 1
                                                                                                                                                                                        end;
                                                                                                                                                                                        false -> case ((Argc =:= 4) andalso (Hn =:= "crc32-ieee-u8-vec")) of
                                                                                                                                                                                            true -> case (Idx =:= 1) of
                                                                                                                                                                                                true -> "u8-vec";
                                                                                                                                                                                                false -> 1
                                                                                                                                                                                            end;
                                                                                                                                                                                            false -> case ((Argc =:= 4) andalso (Hn =:= "adler32-update")) of
                                                                                                                                                                                                true -> case (Idx =:= 1) of
                                                                                                                                                                                                    true -> 0;
                                                                                                                                                                                                    false -> 1
                                                                                                                                                                                                end;
                                                                                                                                                                                                false -> case ((Argc =:= 3) andalso (Hn =:= "adler32-combine")) of
                                                                                                                                                                                                    true -> 1;
                                                                                                                                                                                                    false -> case ((Argc =:= 1) andalso al_truthy(xa_str_in(Hn, "u64", "u64->i64", "u64-not", "u64-bswap"))) of
                                                                                                                                                                                                        true -> "int";
                                                                                                                                                                                                        false -> case ((Argc =:= 2) andalso
                                                                                                                                                                                                            al_truthy(xa_str_in(
                                                                                                                                                                                                                Hn,
                                                                                                                                                                                                                "u64+",
                                                                                                                                                                                                                "u64-",
                                                                                                                                                                                                                "u64*",
                                                                                                                                                                                                                "u64-mulhi",
                                                                                                                                                                                                                "u64-div",
                                                                                                                                                                                                                "u64-rem",
                                                                                                                                                                                                                "u64-add-carry",
                                                                                                                                                                                                                "u64-sub-borrow",
                                                                                                                                                                                                                "u64-and",
                                                                                                                                                                                                                "u64-or",
                                                                                                                                                                                                                "u64-xor",
                                                                                                                                                                                                                "u64-shl",
                                                                                                                                                                                                                "u64-shr",
                                                                                                                                                                                                                "u64-sar",
                                                                                                                                                                                                                "u64-rotl",
                                                                                                                                                                                                                "u64-rotr",
                                                                                                                                                                                                                "u64=",
                                                                                                                                                                                                                "u64<",
                                                                                                                                                                                                                "u64<=",
                                                                                                                                                                                                                "u64>",
                                                                                                                                                                                                                "u64>="
                                                                                                                                                                                                            ))) of
                                                                                                                                                                                                            true -> "int";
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

%% Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed.
xa_word_rt_f64_p(Rtn) ->
    xa_str_in(Rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at").

%% Runtime labels of the 64-bit bit-manipulation builtins (`i64-popcnt`, `i64-ctz`, `i64-clz`).
xa_word_rt_bitop_p(Rtn) ->
    xa_str_in(Rtn, "rt_b_i64_popcnt", "rt_b_i64_ctz", "rt_b_i64_clz").

%% AIR-L opcode for a 64-bit bit-manipulation runtime label, or nil.
xa_word_bitop_lop(Rtn) ->
    case (Rtn =:= "rt_b_i64_popcnt") of
        true -> "l.popcnt";
        false -> case (Rtn =:= "rt_b_i64_ctz") of
            true -> "l.ctz";
            false -> case (Rtn =:= "rt_b_i64_clz") of
                true -> "l.clz";
                false -> nil
            end
        end
    end.

%% Runtime labels of the IEEE-754 bit casts: `rt_b_f64_to_bits` (an exact integer) and `rt_b_bits_to_f64` (an f64).
xa_word_rt_bits_p(Rtn) ->
    xa_str_in(Rtn, "rt_b_f64_to_bits", "rt_b_bits_to_f64").

%% Proven result kind of a wave-2 or wave-3 runtime label for the AIR-H facts and the H-to-L kind map, or nil
%% (XXH32 and the XXH64 low word always return a fixnum or raise; `rt_b_bits_to_f64` an f64 or raises; a builder
%% routine returns a builder or raises).
xa_word_rt_kind(Rtn) ->
    C = case (is_list(Rtn) andalso (al_len(Rtn) >= 13)) of
        true ->
            xa_kv_code(
                Rtn,
                " rt_b_bits_to_f64:a rt_b_f64_vec_make:b rt_b_vec_make:c rt_b_list_to_vec:c rt_b_bytes_ascii_upcase:d rt_b_bytes_ascii_downcase:d rt_b_bytes_aes128_ecb_block:d rt_b_bytes_aes256_ecb_block:d rt_b_bytes_aes128_ecb_decrypt_block:d rt_b_bytes_aes256_ecb_decrypt_block:d rt_b_bytes_aes128_cbc_mac:d rt_b_bytes_aes128_ctr32be:d rt_b_bytes_aes128_ccm_star_seal:d rt_b_bytes_chacha20_block:d rt_b_bytes_chacha20_xor:d rt_b_bytes_aes128_gcm_seal:d rt_b_bytes_aes256_gcm_seal:d rt_b_bytes_aes128_gcm_seal_iv:d rt_b_bytes_aes256_gcm_seal_iv:d rt_b_bytes_chacha20_poly1305_seal:d rt_b_bytes_aes256_gcm_siv_seal:d rt_b_secret_slot_aead_seal:d rt_b_secret_slot_tls13_seal:d rt_b_secret_slot_aes128_ecb:d rt_b_secret_slot_aes256_ecb:d rt_b_secret_slot_hkdf_iv12:d rt_b_strbuf_to_str:d rt_fbip_strbuf_to_str:d rt_b_bytes_keccak_f1600:d rt_b_bytes_keccak_absorb:d rt_b_bytes_keccak_sponge:d rt_b_bytes_sha512:d rt_b_bytes_sha384:d rt_b_bytes_sha1:d rt_b_bytes_hmac_sha1:d rt_b_bytes_hmac_sha256_init:d rt_b_bytes_hmac_sha256_mac:d rt_b_bytes_hmac_sha384_init:d rt_b_bytes_hmac_sha384_mac:d rt_b_bytes_hkdf_sha256_expand:d rt_b_bytes_hkdf_sha256_expand_label:d rt_b_bytes_sha256_midstate:d rt_b_bytes_sha256_from_midstate:d rt_b_bytes_sha256_slice:d rt_b_bytes_blake2b:d rt_b_bytes_blake2b_param:d rt_b_bytes_modexp_ct:d rt_b_bytes_keccak_f1600_4x:d rt_b_bytes_keccak_xof4x:d rt_b_bytes_xxh32:e rt_b_bytes_xxh64_low:e rt_b_crc32_ieee_str:e rt_b_crc32_ieee_u8_vec:e rt_b_adler32_update:e rt_b_adler32_combine:e rt_b_i32_vec_cms3_sum:e rt_b_secret_slot_from_bytes:e rt_b_secret_slot_from_ffi:e rt_b_secret_slot_random:e rt_b_secret_slot_len:e rt_b_secret_slot_slice:e rt_b_secret_slot_concat:e rt_b_secret_slot_hmac_into:e rt_b_secret_slot_hkdf_expand:e rt_b_secret_slot_aes128_hp_mask5:e rt_b_u64_add_carry:e rt_b_u64_sub_borrow:e rt_b_u8_vec_set_u16:f rt_fbip_u8_vec_set_u16:f rt_b_u8_vec_set_u32:f rt_fbip_u8_vec_set_u32:f rt_b_u8_vec_set_u56:f rt_fbip_u8_vec_set_u56:f rt_b_u8_vec_copy:f rt_fbip_u8_vec_copy:f rt_b_u8_vec_fill:f rt_fbip_u8_vec_fill:f rt_b_secret_slot_aead_seal_into:f rt_fbip_secret_slot_aead_seal_into:f rt_b_secret_slot_aes128_ecb_into:f rt_fbip_secret_slot_aes128_ecb_into:f rt_b_secret_slot_aes256_ecb_into:f rt_fbip_secret_slot_aes256_ecb_into:f rt_b_secret_slot_quic_1rtt_seal_into:f rt_fbip_secret_slot_quic_1rtt_seal_into:f rt_b_u8_vec_byte_op:f rt_fbip_u8_vec_byte_op:f rt_b_u8_vec_lut256:f rt_fbip_u8_vec_lut256:f rt_b_u8_vec_swizzle4:f rt_fbip_u8_vec_swizzle4:f rt_b_u8_vec_deinterleave:f rt_fbip_u8_vec_deinterleave:f rt_b_u8_vec_interleave:f rt_fbip_u8_vec_interleave:f rt_b_u8_vec_macc_u8:f rt_fbip_u8_vec_macc_u8:f rt_b_u8_vec_resample_v16:f rt_fbip_u8_vec_resample_v16:f rt_b_u8_vec_png_unfilter_row:f rt_fbip_u8_vec_png_unfilter_row:f rt_b_u8_vec_vp8_lpf:f rt_fbip_u8_vec_vp8_lpf:f rt_b_u8_vec_resample_h:g rt_fbip_u8_vec_resample_h:g rt_b_i32_vec_argon2_fill_block:g rt_fbip_i32_vec_argon2_fill_block:g rt_b_i32_vec_vp8l_xform:g rt_fbip_i32_vec_vp8l_xform:g rt_b_i32_vec_jpeg_idct8x8:g rt_fbip_i32_vec_jpeg_idct8x8:g rt_b_i32_vec_simd_batch:g rt_fbip_i32_vec_simd_batch:g rt_b_i32_vec_cms3_add:g rt_fbip_i32_vec_cms3_add:g rt_b_i64_vec_jpeg_fdct8x8:h rt_fbip_i64_vec_jpeg_fdct8x8:h "
            );
        false -> 0
    end,
    case (C > 0) of
        true -> case C of
            97 -> "f64";
            98 -> "f64-vec";
            99 -> "vec";
            100 -> "string";
            101 -> "fix";
            102 -> "u8-vec";
            103 -> "i32-vec";
            104 -> "i64-vec";
            _ -> nil
        end;
        false -> case al_truthy(xa_word_rt_f64_p(Rtn)) of
            true -> "f64";
            false -> case al_truthy(xa_word_rt_bitop_p(Rtn)) of
                true -> "fix";
                false -> case (is_list(Rtn) andalso
                    (al_truthy(string_eq_at(Rtn, 0, "rt_b_r5_")) orelse
                        al_truthy(string_eq_at(Rtn, 0, "rt_fbip_r5_")))) of
                    true -> "u8-vec";
                    false -> case al_truthy(xa_word_strbuf_rt_p(Rtn)) of
                        true -> "strbuf";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Runtime labels whose every normal return is a string builder: `strbuf-new` and the shared and affine appends and
%% clears, each of which validates its builder (or allocates a fresh one) before returning it and raises otherwise.
xa_word_strbuf_rt_p(Rtn) ->
    case is_list(Rtn) of
        true ->
            case string_eq_at(Rtn, 0, "rt_b_strbuf_push_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case string_eq_at(Rtn, 0, "rt_fbip_strbuf_push_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            xa_str_in(Rtn, "rt_b_strbuf_new", "rt_b_strbuf_clear", "rt_fbip_strbuf_clear")
                    end
            end;
        false -> nil
    end.

%% AIR-H proven `kind` fact of a heap result that xa-air-opt-h-rt-proven-fact does not list itself (vec-make's
%% fresh boxed vector, a string builder, or a u8-vec word/copy/fill update), else nil.
xa_word_rt_kind_fact(Rtn) ->
    K = xa_word_rt_kind(Rtn),
    case ((K =:= "vec") orelse
        (K =:= "strbuf") orelse
        (K =:= "u8-vec") orelse
        (K =:= "i32-vec") orelse
        (K =:= "i64-vec")) of
        true -> ["kind", K];
        false -> nil
    end.

%% Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
xa_word_rt_fix_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u32_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_fxmulhi",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at"
    ).

%% Runtime labels whose result is always a fixnum (the AIR-H `fix` fact): the pure word builtins, plus the wave-3
%% labels of proven kind `fix` (XXH32 and the XXH64 low word, which raise rather than return anything else).
xa_word_rt_fixres_p(Rtn) ->
    case xa_word_rt_fix_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            (xa_word_rt_kind(Rtn) =:= "fix")
    end.

%% Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins, the
%% 64-bit bitops, the in-place writability probe of the inline appends, and the hand-assembled AEAD hardware leaves.
xa_word_rt_nogc_p(Rtn) ->
    case xa_word_rt_fix_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_word_rt_bitop_p(Rtn) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Rtn =:= "rt_b_i64_bit_raw") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_word_rt_zc_ffi_p(Rtn) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case is_list(Rtn) of
                                        true ->
                                            case (al_len(Rtn) >= 11) of
                                                true ->
                                                    case (al_at(Rtn, 0) =:= 114) of
                                                        true ->
                                                            xa_set_has(
                                                                Rtn,
                                                                " rt_w1d_strbuf_writable rt_aead_hw_probe rt_aead_aes128_ecb_hw rt_aead_aes256_ecb_hw rt_aead_aes_ecb_hw rt_aead_aes128_cbcmac_hw rt_aead_aes128_ctr_hw rt_aead_chacha20_block_hw rt_aead_chacha20_xor_hw rt_aead_aes128_gcm_hw rt_aead_aes256_gcm_hw rt_aead_aes128_gcm_fast_hw rt_aead_aes256_gcm_fast_hw rt_aead_chacha20_avx2 rt_aead_chacha20_avx512 rt_aead_aes256_gcm_siv_hw rt_argon2_fill_block_avx512 rt_argon2_fill_block_avx2 rt_media_hw_probe rt_crc32_ieee_hw rt_adler32_hw rt_r4_byte_op_hw rt_r4_swizzle4_hw rt_r4_deinterleave_hw rt_r4_interleave_hw rt_r4_macc_u8_hw rt_r4_resample_h_hw rt_r4_resample_v16_hw rt_r5_png_unfilter_hw rt_r5_media_ext_hw rt_r5_inflate_hw rt_r5_color_hw rt_r5_jdec_hw rt_r5_jenc_hw rt_r5_vp8l_xform_hw rt_r5_idct8x8_hw rt_r5_fdct8x8_hw rt_r5_vp8_lpf_hw rt_simd_batch_hw rt_b_crc32_ieee_str rt_b_crc32_ieee_u8_vec rt_b_adler32_update rt_b_adler32_combine rt_ext_bytes_len rt_ext_bytes_u8_at rt_ext_bytes_u16_at rt_ext_bytes_u32_at rt_ext_bytes_eq rt_ext_bytes_eq_str_at rt_ext_bytes_cmp_str_range rt_ext_bytes_crc32c rt_ext_bytes_f32_dot_at_u rt_ext_bytes_f32_l2_at_u rt_mut_bytes_len rt_mut_bytes_u8_at rt_mut_bytes_u16_at rt_mut_bytes_u32_at rt_mut_bytes_set_u8 rt_mut_bytes_set_u16 rt_mut_bytes_set_u32 rt_mut_bytes_set_i64 rt_mut_bytes_fill rt_mut_bytes_copy_from rt_mut_bytes_swizzle4 rt_mut_bytes_color_conv rt_mut_bytes_png_unfilter rt_mut_bytes_yuv420_to_rgba rt_b_secret_slot_aes128_hp_mask5 rt_w1d_val_to_low_u64 rt_b_u64_add_carry rt_b_u64_sub_borrow rt_b_u64_eq rt_b_u64_lt rt_b_u64_le rt_b_u64_gt rt_b_u64_ge "
                                                            );
                                                        false -> nil
                                                    end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end
                            end
                    end
            end
    end.

%% Compact flat arity table for wave-2/3 word/crypto/media runtime labels (backend ABI descriptors).
% local
% -spec xa_word_rt_arity_code(any()) -> integer().
xa_word_rt_arity_code(Rtn) ->
    case (is_list(Rtn) andalso (al_len(Rtn) >= 11)) of
        true ->
            xa_kv_code(
                Rtn,
                " rt_b_i64_bit_raw:1 rt_b_bytes_ascii_upcase:1 rt_b_bytes_ascii_downcase:1 rt_b_list_to_vec:1 rt_w1d_strbuf_writable:1 rt_w1d_vec_writable:1 rt_w1d_in_nursery:1 rt_aead_hw_probe:1 rt_aead_aes128_ecb_hw:1 rt_aead_aes256_ecb_hw:1 rt_aead_aes_ecb_hw:1 rt_aead_aes128_cbcmac_hw:1 rt_aead_aes128_ctr_hw:1 rt_aead_chacha20_block_hw:1 rt_aead_chacha20_xor_hw:1 rt_aead_aes128_gcm_hw:1 rt_aead_aes256_gcm_hw:1 rt_aead_aes128_gcm_fast_hw:1 rt_aead_aes256_gcm_fast_hw:1 rt_aead_chacha20_avx2:1 rt_aead_chacha20_avx512:1 rt_aead_aes256_gcm_siv_hw:1 rt_b_bytes_keccak_f1600:1 rt_b_bytes_sha512:1 rt_b_bytes_sha384:1 rt_b_bytes_sha1:1 rt_b_bytes_hmac_sha256_init:1 rt_b_bytes_hmac_sha384_init:1 rt_b_bytes_sha256_midstate:1 rt_sha512_hw_probe:1 rt_b_bytes_keccak_f1600_4x:1 rt_pqc_hw_probe:1 rt_media_hw_probe:1 rt_ext_bytes_from_str:1 rt_ext_bytes_len:1 rt_ffi_ext_bytes_wrap:1 rt_mut_bytes_p:1 rt_mut_bytes_len:1 rt_b_secret_slot_from_bytes:1 rt_b_secret_slot_random:1 rt_b_secret_slot_len:1 rt_b_secret_slot_live_p:1 rt_b_secret_slot_wipe:1 rt_ffi_zc_aes128_ecb_ctx_wipe:1 rt_ffi_zc_aes256_ecb_ctx_wipe:1 rt_ffi_zc_aes128_gcm_ctx_wipe:1 rt_ffi_zc_aes256_gcm_ctx_wipe:1 rt_w1d_val_to_low_u64:1 rt_w1d_u64_to_val:1 rt_w1d_i64_to_val:1 rt_b_f64_vec_make:2 rt_b_vec_make:2 rt_b_bytes_aes128_ecb_block:2 rt_b_bytes_aes256_ecb_block:2 rt_b_bytes_aes128_ecb_decrypt_block:2 rt_b_bytes_aes256_ecb_decrypt_block:2 rt_b_bytes_hmac_sha1:2 rt_b_bytes_hmac_sha256_mac:2 rt_b_bytes_hmac_sha384_mac:2 rt_b_secret_slot_aes128_ecb:2 rt_b_secret_slot_aes256_ecb:2 rt_b_secret_slot_ct_eq:2 rt_b_secret_slot_concat:2 rt_b_secret_slot_from_ffi:2 rt_ext_bytes_u8_at:2 rt_ext_bytes_u16_at:2 rt_ext_bytes_u32_at:2 rt_ext_bytes_i64_at:2 rt_ext_bytes_u64_at:2 rt_ext_bytes_eq:2 rt_mut_bytes_u8_at:2 rt_mut_bytes_u16_at:2 rt_mut_bytes_u32_at:2 rt_mut_bytes_i64_at:2 rt_keccak4x_hw:2 rt_keccak1x_hw:2 rt_keccak1x_avx512:2 rt_b_bytes_keccak_absorb:3 rt_w1f_u8_copy_fast:3 rt_b_bytes_blake2b:3 rt_b_bytes_modexp_ct:3 rt_b_adler32_combine:3 rt_b_bytes_aes128_cbc_mac:3 rt_b_bytes_aes128_ctr32be:3 rt_b_bytes_chacha20_block:3 rt_b_bytes_hkdf_sha256_expand:3 rt_b_secret_slot_hmac_into:3 rt_b_secret_slot_hkdf_iv12:3 rt_b_secret_slot_slice:3 rt_b_secret_slot_aes128_ecb_u64:3 rt_b_secret_slot_aes128_hp_mask5:3 rt_b_u8_vec_set_u16:3 rt_fbip_u8_vec_set_u16:3 rt_b_u8_vec_set_u32:3 rt_fbip_u8_vec_set_u32:3 rt_b_u8_vec_set_u56:3 rt_fbip_u8_vec_set_u56:3 rt_ext_bytes_slice:3 rt_ext_bytes_to_str:3 rt_ext_bytes_eq_str_at:3 rt_mut_bytes_set_u8:3 rt_mut_bytes_set_u16:3 rt_mut_bytes_set_u32:3 rt_mut_bytes_set_i64:3 rt_ffi_zc_aes128_ecb_ctx_init:3 rt_ffi_zc_aes256_ecb_ctx_init:3 rt_ffi_zc_aes128_gcm_ctx_init:3 rt_ffi_zc_aes256_gcm_ctx_init:3 rt_b_bytes_xxh32:4 rt_b_bytes_xxh64:4 rt_b_bytes_xxh64_low:4 rt_b_bytes_aes128_gcm_seal:4 rt_b_bytes_aes128_gcm_open:4 rt_b_bytes_aes256_gcm_seal:4 rt_b_bytes_aes256_gcm_open:4 rt_b_bytes_aes128_gcm_seal_iv:4 rt_b_bytes_aes128_gcm_open_iv:4 rt_b_bytes_aes256_gcm_seal_iv:4 rt_b_bytes_aes256_gcm_open_iv:4 rt_b_bytes_chacha20_poly1305_seal:4 rt_b_bytes_chacha20_poly1305_open:4 rt_b_bytes_chacha20_xor:4 rt_b_bytes_aes256_gcm_siv_seal:4 rt_b_bytes_aes256_gcm_siv_open:4 rt_b_bytes_hkdf_sha256_expand_label:4 rt_b_secret_slot_aes128_ecb_into:4 rt_fbip_secret_slot_aes128_ecb_into:4 rt_b_secret_slot_aes256_ecb_into:4 rt_fbip_secret_slot_aes256_ecb_into:4 rt_ext_bytes_crc32c:4 rt_ext_bytes_cmp_str_range:4 rt_ext_bytes_f32_dot_at:4 rt_ext_bytes_f32_l2_at:4 rt_ext_bytes_f32_dot_at_u:4 rt_ext_bytes_f32_l2_at_u:4 rt_b_secret_slot_hkdf_expand:4 rt_b_secret_slot_tls13_open:4 rt_b_bytes_keccak_sponge:4 rt_b_i64_vec_ntt:4 rt_fbip_i64_vec_ntt:4 rt_sha512_blocks_hw:4 rt_sha512_blocks_avx512:4 rt_argon2_fill_block_avx512:4 rt_argon2_fill_block_avx2:4 rt_b_bytes_keccak_xof4x:4 rt_b_bytes_sha256_slice:4 rt_ntt_avx2:4 rt_b_i64_vec_pqmul:4 rt_fbip_i64_vec_pqmul:4 rt_b_i64_vec_ecc:4 rt_fbip_i64_vec_ecc:4 rt_b_crc32_ieee_str:4 rt_b_crc32_ieee_u8_vec:4 rt_crc32_ieee_hw:4 rt_b_adler32_update:4 rt_adler32_hw:4 rt_b_u8_vec_fill:4 rt_fbip_u8_vec_fill:4 rt_mut_bytes_fill:4 rt_r5_vp8l_xform_hw:4 rt_r5_idct8x8_hw:4 rt_r5_vp8_lpf_hw:4 rt_b_i32_vec_cms3_sum:4 rt_ffi_zc_sha256:4 rt_b_bytes_blake2b_param:5 rt_b_bytes_sha256_from_midstate:5 rt_b_bytes_aes128_ccm_star_seal:5 rt_b_bytes_aes128_ccm_star_open:5 rt_b_secret_slot_aead_seal:5 rt_b_secret_slot_aead_open:5 rt_b_secret_slot_tls13_seal:5 rt_b_u8_vec_copy:5 rt_fbip_u8_vec_copy:5 rt_b_u8_vec_eq_range:5 rt_keccak1x_absorb_avx512:5 rt_r4_swizzle4_hw:5 rt_r4_macc_u8_hw:5 rt_r5_png_unfilter_hw:5 rt_r5_media_ext_hw:5 rt_r5_inflate_hw:5 rt_r5_color_hw:5 rt_r5_jdec_hw:5 rt_r5_jenc_hw:5 rt_b_i32_vec_jpeg_idct8x8:5 rt_fbip_i32_vec_jpeg_idct8x8:5 rt_b_i32_vec_simd_batch:5 rt_fbip_i32_vec_simd_batch:5 rt_b_i32_vec_cms3_add:5 rt_fbip_i32_vec_cms3_add:5 rt_mut_bytes_copy_from:5 rt_ffi_zc_aes128_ecb_ctx_encrypt_block:5 rt_ffi_zc_aes128_ecb_ctx_hp_mask:5 rt_ffi_zc_aes256_ecb_ctx_encrypt_block:5 rt_ffi_zc_aes256_ecb_ctx_hp_mask:5 rt_b_u8_vec_lut256:6 rt_fbip_u8_vec_lut256:6 rt_b_u8_vec_swizzle4:6 rt_fbip_u8_vec_swizzle4:6 rt_r4_byte_op_hw:6 rt_r4_deinterleave_hw:6 rt_r4_interleave_hw:6 rt_r4_resample_h_hw:6 rt_r4_resample_v16_hw:6 rt_r5_fdct8x8_hw:6 rt_simd_batch_hw:6 rt_b_i32_vec_vp8l_xform:6 rt_fbip_i32_vec_vp8l_xform:6 rt_b_u8_vec_vp8_lpf:6 rt_fbip_u8_vec_vp8_lpf:6 rt_mut_bytes_swizzle4:6 rt_ffi_zc_hmac_sha256:6 rt_ffi_zc_hmac_sha256_trunc:6 rt_ffi_zc_aes128_ecb_block:6 rt_ffi_zc_aes256_ecb_block:6 rt_ffi_zc_chacha20_hp_mask:6 rt_ffi_zc_hkdf_sha256_extract:6 rt_ffi_zc_hkdf_sha256_expand:6 rt_b_u8_vec_deinterleave:7 rt_fbip_u8_vec_deinterleave:7 rt_b_u8_vec_interleave:7 rt_fbip_u8_vec_interleave:7 rt_b_secret_slot_quic_1rtt_open_into:7 rt_fbip_secret_slot_quic_1rtt_open_into:7 rt_b_i32_vec_argon2_fill_block:7 rt_fbip_i32_vec_argon2_fill_block:7 rt_b_i64_vec_jpeg_fdct8x8:7 rt_fbip_i64_vec_jpeg_fdct8x8:7 rt_ffi_zc_chacha20_block:7 rt_b_u8_vec_byte_op:8 rt_fbip_u8_vec_byte_op:8 rt_b_u8_vec_macc_u8:8 rt_fbip_u8_vec_macc_u8:8 rt_b_u8_vec_resample_h:8 rt_fbip_u8_vec_resample_h:8 rt_b_u8_vec_resample_v16:8 rt_fbip_u8_vec_resample_v16:8 rt_b_secret_slot_quic_1rtt_seal_into:8 rt_fbip_secret_slot_quic_1rtt_seal_into:8 rt_ffi_zc_hkdf_sha256_expand_label:8 "
            );
        false -> 0
    end.

%% Single-pass fixed arity (1..12) of any wave-2/3 word/crypto/media runtime label, or -1 if absent.
% -spec xa_word_rt_arity(any()) -> integer().
xa_word_rt_arity(Rtn) ->
    C = xa_word_rt_arity_code(Rtn),
    case (C > 0) of
        true -> al_wrap((C - 48));
        false -> case (al_truthy(xa_word_rt_fix_p(Rtn)) orelse
            (xa_word_push_rt_width(Rtn) > 0) orelse
            (xa_word_pushf_rt_width(Rtn) > 0) orelse
            al_truthy(xa_word_rt_f64_p(Rtn)) orelse
            al_truthy(xa_word_u64_rt2_p(Rtn))) of
            true -> 2;
            false -> case (al_truthy(xa_word_rt_bits_p(Rtn)) orelse
                al_truthy(xa_word_rt_bitop_p(Rtn)) orelse
                al_truthy(xa_word_u64_rt1_p(Rtn))) of
                true -> 1;
                false -> case al_truthy(xa_word_rt_arity9_p(Rtn)) of
                    true -> 9;
                    false -> case al_truthy(xa_word_rt_arity11_p(Rtn)) of
                        true -> 11;
                        false -> case al_truthy(xa_word_rt_arity12_p(Rtn)) of
                            true -> 12;
                            false -> -1
                        end
                    end
                end
            end
        end
    end.

%% Runtime labels of the word builtins, their integer and float appends, the float loads, f64-vec-make, vec-make and
%% AES-ECB, all of fixed arity two (backend ABI descriptors).
xa_word_rt_arity2_p(Rtn) ->
    case xa_word_rt_fix_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (xa_word_push_rt_width(Rtn) > 0) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (xa_word_pushf_rt_width(Rtn) > 0) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            case xa_word_rt_f64_p(Rtn) of
                                AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                                _ ->
                                    case xa_word_u64_rt2_p(Rtn) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            (xa_word_rt_arity_code(Rtn) =:= 50)
                                    end
                            end
                    end
            end
    end.

%% Runtime labels taking exactly one argument for the backend ABI descriptors.
xa_word_rt_arity1_p(Rtn) ->
    case xa_word_rt_bits_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_word_rt_bitop_p(Rtn) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_word_u64_rt1_p(Rtn) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            (xa_word_rt_arity_code(Rtn) =:= 49)
                    end
            end
    end.

%% The `i64-vec-ntt`, `i64-vec-pqmul` and `i64-vec-ecc` runtime labels: the copying `rt_b_` forms and the in-place `rt_fbip_`
%% forms, each returning an i64-vec or raising.
xa_word_ntt_rt_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_i64_vec_ntt",
        "rt_fbip_i64_vec_ntt",
        "rt_b_i64_vec_pqmul",
        "rt_fbip_i64_vec_pqmul",
        "rt_b_i64_vec_ecc",
        "rt_fbip_i64_vec_ecc"
    ).

%% Runtime labels taking exactly three arguments for the backend ABI descriptors.
xa_word_rt_arity3_p(Rtn) ->
    (xa_word_rt_arity_code(Rtn) =:= 51).

%% Runtime labels taking exactly five arguments for the backend ABI descriptors.
xa_word_rt_arity5_p(Rtn) ->
    (xa_word_rt_arity_code(Rtn) =:= 53).

%% Runtime labels taking exactly six arguments for the backend ABI descriptors.
xa_word_rt_arity6_p(Rtn) ->
    (xa_word_rt_arity_code(Rtn) =:= 54).

%% Runtime labels taking exactly seven arguments for the backend ABI descriptors.
xa_word_rt_arity7_p(Rtn) ->
    (xa_word_rt_arity_code(Rtn) =:= 55).

%% Runtime labels taking exactly eight arguments for the backend ABI descriptors.
xa_word_rt_arity8_p(Rtn) ->
    (xa_word_rt_arity_code(Rtn) =:= 56).

%% Runtime labels taking exactly four arguments for the backend ABI descriptors.
xa_word_rt_arity4_p(Rtn) ->
    (xa_word_rt_arity_code(Rtn) =:= 52).

%% Runtime labels taking exactly nine arguments: R5 per-codec entrypoints and `mut-bytes` 9-arg pixel kernels.
xa_word_rt_arity9_p(Rtn) ->
    case is_list(Rtn) of
        true ->
            case string_eq_at(Rtn, 0, "rt_b_r5_") of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case string_eq_at(Rtn, 0, "rt_fbip_r5_") of
                        AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                        _ ->
                            ((Rtn =:= "rt_mut_bytes_color_conv") orelse
                                (Rtn =:= "rt_mut_bytes_png_unfilter") orelse
                                (Rtn =:= "rt_mut_bytes_yuv420_to_rgba") orelse
                                (Rtn =:= "rt_ffi_zc_chacha20_xor"))
                    end
            end;
        false -> nil
    end.

%% Runtime labels taking exactly eleven arguments: pre-expanded AES-GCM ctx seal/open `!ffi` wrappers.
xa_word_rt_arity11_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_ffi_zc_aes128_gcm_ctx_seal",
        "rt_ffi_zc_aes128_gcm_ctx_open",
        "rt_ffi_zc_aes128_gcm_ctx_open_noclobb",
        "rt_ffi_zc_aes256_gcm_ctx_seal",
        "rt_ffi_zc_aes256_gcm_ctx_open",
        "rt_ffi_zc_aes256_gcm_ctx_open_noclobb"
    ).

%% Runtime labels taking exactly twelve arguments: zero-copy borrowed-buffer AEAD `!ffi` wrappers.
xa_word_rt_arity12_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_ffi_zc_aes128_gcm_seal",
        "rt_ffi_zc_aes128_gcm_open",
        "rt_ffi_zc_aes128_gcm_open_noclobb",
        "rt_ffi_zc_aes256_gcm_seal",
        "rt_ffi_zc_aes256_gcm_open",
        "rt_ffi_zc_aes256_gcm_open_noclobb",
        "rt_ffi_zc_chacha20_poly1305_seal",
        "rt_ffi_zc_chacha20_poly1305_open",
        "rt_ffi_zc_chacha20_poly1305_open_noclobb"
    ).

%% True when `rtn` is one of the 38 zero-copy borrowed-buffer crypto `!ffi` wrappers (all nogc, fixnum-returning).
xa_word_rt_zc_ffi_p(Rtn) ->
    case is_list(Rtn) of
        true ->
            case (al_len(Rtn) >= 16) of
                true ->
                    case (al_at(Rtn, 0) =:= 114) of
                        true ->
                            case (al_at(Rtn, 7) =:= 122) of
                                true ->
                                    xa_set_has(
                                        Rtn,
                                        " rt_ffi_zc_aes128_gcm_seal rt_ffi_zc_aes128_gcm_open rt_ffi_zc_aes128_gcm_open_noclobb rt_ffi_zc_aes256_gcm_seal rt_ffi_zc_aes256_gcm_open rt_ffi_zc_aes256_gcm_open_noclobb rt_ffi_zc_chacha20_poly1305_seal rt_ffi_zc_chacha20_poly1305_open rt_ffi_zc_chacha20_poly1305_open_noclobb rt_ffi_zc_sha256 rt_ffi_zc_hmac_sha256 rt_ffi_zc_hmac_sha256_trunc rt_ffi_zc_aes128_ecb_block rt_ffi_zc_aes256_ecb_block rt_ffi_zc_chacha20_block rt_ffi_zc_chacha20_hp_mask rt_ffi_zc_chacha20_xor rt_ffi_zc_aes128_ecb_ctx_init rt_ffi_zc_aes128_ecb_ctx_encrypt_block rt_ffi_zc_aes128_ecb_ctx_hp_mask rt_ffi_zc_aes128_ecb_ctx_wipe rt_ffi_zc_aes256_ecb_ctx_init rt_ffi_zc_aes256_ecb_ctx_encrypt_block rt_ffi_zc_aes256_ecb_ctx_hp_mask rt_ffi_zc_aes256_ecb_ctx_wipe rt_ffi_zc_aes128_gcm_ctx_init rt_ffi_zc_aes128_gcm_ctx_seal rt_ffi_zc_aes128_gcm_ctx_open rt_ffi_zc_aes128_gcm_ctx_open_noclobb rt_ffi_zc_aes128_gcm_ctx_wipe rt_ffi_zc_aes256_gcm_ctx_init rt_ffi_zc_aes256_gcm_ctx_seal rt_ffi_zc_aes256_gcm_ctx_open rt_ffi_zc_aes256_gcm_ctx_open_noclobb rt_ffi_zc_aes256_gcm_ctx_wipe rt_ffi_zc_hkdf_sha256_extract rt_ffi_zc_hkdf_sha256_expand rt_ffi_zc_hkdf_sha256_expand_label "
                                    );
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Zero-allocation arity code (`48 + arity`) for all 38 zero-copy crypto `!ffi` builtins, or 0 if absent.
% -spec xa_word_zc_ffi_code(any()) -> integer().
xa_word_zc_ffi_code(Hn) ->
    case ((not is_list(Hn)) orelse (al_len(Hn) < 10) orelse (not al_truthy(string_eq_at(Hn, 0, "ffi-")))) of
        true -> 0;
        false ->
            xa_kv_code(
                Hn,
                " ffi-aes128-gcm-seal:< ffi-aes128-gcm-open:< ffi-aes128-gcm-open-noclobb:< ffi-aes256-gcm-seal:< ffi-aes256-gcm-open:< ffi-aes256-gcm-open-noclobb:< ffi-chacha20-poly1305-seal:< ffi-chacha20-poly1305-open:< ffi-chacha20-poly1305-open-noclobb:< ffi-sha256:4 ffi-hmac-sha256:6 ffi-hmac-sha256-trunc:6 ffi-aes128-ecb-block:6 ffi-aes256-ecb-block:6 ffi-chacha20-block:7 ffi-chacha20-hp-mask:6 ffi-chacha20-xor:9 ffi-aes128-ecb-ctx-init:3 ffi-aes128-ecb-ctx-encrypt-block:5 ffi-aes128-ecb-ctx-hp-mask:5 ffi-aes128-ecb-ctx-wipe:1 ffi-aes256-ecb-ctx-init:3 ffi-aes256-ecb-ctx-encrypt-block:5 ffi-aes256-ecb-ctx-hp-mask:5 ffi-aes256-ecb-ctx-wipe:1 ffi-aes128-gcm-ctx-init:3 ffi-aes128-gcm-ctx-seal:; ffi-aes128-gcm-ctx-open:; ffi-aes128-gcm-ctx-open-noclobb:; ffi-aes128-gcm-ctx-wipe:1 ffi-aes256-gcm-ctx-init:3 ffi-aes256-gcm-ctx-seal:; ffi-aes256-gcm-ctx-open:; ffi-aes256-gcm-ctx-open-noclobb:; ffi-aes256-gcm-ctx-wipe:1 ffi-hkdf-sha256-extract:6 ffi-hkdf-sha256-expand:6 ffi-hkdf-sha256-expand-label:8 "
            )
    end.

%% Lowering descriptor `(min max rt-name cap)` for all 38 zero-copy crypto `!ffi` builtins, or nil.
xa_word_zc_ffi_lower_builtin(Hn) ->
    C = xa_word_zc_ffi_code(Hn),
    case (C =:= 0) of
        true -> nil;
        false ->
            Ar = al_wrap((C - 48)),
            [Ar, Ar, ("rt_ffi_zc_" ++ xa_bi_stem_u(Hn, 4, al_len(Hn), nil)), "ffi"]
    end.

%% True when `hn` is a zero-copy crypto `!ffi` builtin called with its exact required arity `argc` (zero-alloc).
xa_word_zc_ffi_argc_ok_p(Hn, Argc) ->
    C = xa_word_zc_ffi_code(Hn),
    ((C > 0) andalso (Argc =:= al_wrap((C - 48)))).

%% Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
xa_word_push_rt_width(Rtn) ->
    case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16")) of
        true -> 2;
        false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32")) of
            true -> 4;
            false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56")) of
                true -> 7;
                false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64")) of
                    true -> 8;
                    false -> 0
                end
            end
        end
    end.

%% Byte width of a float append routine (`rt_b_` or `rt_fbip_strbuf_push_f64` / `_f32`), or 0 for any other label.
xa_word_pushf_rt_width(Rtn) ->
    case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_f64", "rt_fbip_strbuf_push_f64")) of
        true -> 8;
        false -> case al_truthy(xa_str_in(Rtn, "rt_b_strbuf_push_f32", "rt_fbip_strbuf_push_f32")) of
            true -> 4;
            false -> 0
        end
    end.

%% Byte width of an inline u8-vec little-endian word load (`rt_b_u8_vec_u{16,32,56}_at`), or 0.
xa_word_u8load_width(Rtn) ->
    case (Rtn =:= "rt_b_u8_vec_u16_at") of
        true -> 2;
        false -> case (Rtn =:= "rt_b_u8_vec_u32_at") of
            true -> 4;
            false -> case (Rtn =:= "rt_b_u8_vec_u56_at") of
                true -> 7;
                false -> 0
            end
        end
    end.

%% Byte width of an affine inline u8-vec little-endian word store (`rt_fbip_u8_vec_set_u{16,32,56}`), or 0.
xa_word_u8set_width(Rtn) ->
    case (Rtn =:= "rt_fbip_u8_vec_set_u16") of
        true -> 2;
        false -> case (Rtn =:= "rt_fbip_u8_vec_set_u32") of
            true -> 4;
            false -> case (Rtn =:= "rt_fbip_u8_vec_set_u56") of
                true -> 7;
                false -> 0
            end
        end
    end.

%% Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label. The 64-bit
%% loads (`i64s` signed, `u64` unsigned) return a BigInt for a word outside the fixnum range.
xa_word_load_rt_kind(Rtn) ->
    case (Rtn =:= "rt_b_bytes_u32_at") of
        true -> "i32";
        false -> case (Rtn =:= "rt_b_bytes_u16_at") of
            true -> "i16";
            false -> case (Rtn =:= "rt_b_bytes_u56_at") of
                true -> "u56";
                false -> case (Rtn =:= "rt_b_bytes_u16be_at") of
                    true -> "be16";
                    false -> case (Rtn =:= "rt_b_bytes_u32be_at") of
                        true -> "be32";
                        false -> case (Rtn =:= "rt_b_bytes_i64_at") of
                            true -> "i64s";
                            false -> case (Rtn =:= "rt_b_bytes_u64_at") of
                                true -> "u64";
                                false -> nil
                            end
                        end
                    end
                end
            end
        end
    end.

%% Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
%% a u8-vec LE word load, an affine integer or float append (`rt_fbip_strbuf_push_uN`, `_f64`, `_f32`) and `fxmulhi`,
%% each with two tagged `val` arguments.
xa_air_h2l_word_p(Cname, Args, OrigArgs, Ak1, Kmap, Valtbl, Dst) ->
    case (xa_list_len(Args) =:= 3) of
        true ->
            case (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") of
                true ->
                    case (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val") of
                        true ->
                            case (not al_null(xa_word_load_rt_kind(Cname))) of
                                true -> xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "string");
                                false -> case (xa_word_u8load_width(Cname) > 0) of
                                    true -> ((not (Dst =:= nil orelse Dst =:= [])) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var));
                                    false -> case (Cname =:= "rt_b_fxmulhi") of
                                        true -> (not (Dst =:= nil orelse Dst =:= []));
                                        false -> case (xa_word_push_rt_width(Cname) > 0) of
                                            true -> case al_truthy(string_eq_at(Cname, 0, "rt_fbip_")) of
                                                true ->
                                                    ((not (Dst =:= nil orelse Dst =:= [])) andalso (xa_air_v_op_tag(al_nth(1, Args)) =:= var));
                                                false -> nil
                                            end;
                                            false -> case (xa_word_pushf_rt_width(Cname) > 0) of
                                                true -> xa_air_h2l_word_pushf_p(Cname, Args, Valtbl, Dst);
                                                false -> nil
                                            end
                                        end
                                    end
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Selects the affine float appends lowered inline (`rt_fbip_strbuf_push_f64` / `_f32` on a named builder, with two
%% tagged arguments and a destination). The H-to-L box-elision scan applies the same test, since such a site reads
%% its value from `f64-unbox-map` when the producer's box was elided.
xa_air_h2l_word_pushf_p(Cname, Args, Valtbl, Dst) ->
    case al_truthy(string_eq_at(Cname, 0, "rt_fbip_")) of
        true ->
            ((xa_word_pushf_rt_width(Cname) > 0) andalso
                (xa_list_len(Args) =:= 3) andalso
                (not (Dst =:= nil orelse Dst =:= [])) andalso
                (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val"));
        false -> nil
    end.

%% Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
xa_air_h2l_word_emit(Cname, Args, OrigArgs, Ak1, Ak2, Kmap, Valtbl, Blocks, Dst, St) ->
    A1 = al_nth(1, Args),
    A2 = al_nth(2, Args),
    C2 = xa_air_h2l_const_fixnum(A2, Valtbl, Blocks),
    Kf2 = case (Ak2 =:= "fix") of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_air_h2l_op_is_kind_p(A2, Kmap, "fix") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    xa_air_h2l_op_known_fix_p(A2, Valtbl, Blocks)
            end
    end,
    Lk = xa_word_load_rt_kind(Cname),
    U8w = xa_word_u8load_width(Cname),
    case (not (Lk =:= nil orelse Lk =:= [])) of
        true -> Ck = xa_air_h2l_const_nonneg_idx(A2, nil, C2, 268435450),
        xa_air_h2l_emit_str_word(A1, A2, nil, true, Kf2, Ck, Lk, Cname, Dst, St);
        false -> case (U8w > 0) of
            true -> Ck_1 = xa_air_h2l_const_nonneg_idx(A2, nil, C2, 268435450),
            Kv = xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "u8-vec"),
            xa_air_h2l_word_emit_u8load(A1, A2, Kv, Kf2, Ck_1, U8w, Cname, Dst, St);
            false -> case (Cname =:= "rt_b_fxmulhi") of
                true -> C1 = xa_air_h2l_const_fixnum(A1, Valtbl, Blocks),
                xa_air_h2l_word_emit_mulhi(
                    A1,
                    A2,
                    case (not (C1 =:= nil orelse C1 =:= [])) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_air_h2l_arg_fix_p(1, Ak1, OrigArgs, Args, Kmap, Valtbl, Blocks)
                    end,
                    case (not (C2 =:= nil orelse C2 =:= [])) of
                        AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                        _ ->
                            Kf2
                    end,
                    C1,
                    C2,
                    Dst,
                    St
                );
                false -> case (xa_word_pushf_rt_width(Cname) > 0) of
                    true -> xa_air_h2l_word_emit_push(
                        Args,
                        xa_word_pushf_rt_width(Cname),
                        xa_air_h2l_arg_kind_p(2, Ak2, OrigArgs, Args, Kmap, "f64"),
                        true,
                        xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "strbuf"),
                        Dst,
                        St
                    );
                    false -> xa_air_h2l_word_emit_push(
                        Args,
                        xa_word_push_rt_width(Cname),
                        Kf2,
                        nil,
                        xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "strbuf"),
                        Dst,
                        St
                    )
                end
            end
        end
    end.

%% `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
%% three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
%% equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
xa_air_h2l_word_emit_mulhi(AOp, BOp, AFix, BFix, AConst, BConst, Dst, St) ->
    Gr = xa_air_h2l_guard_fx2(AOp, BOp, AFix, BFix, AConst, BConst, St),
    Hr = xa_air_h2l_emit_fresh("i64", "l.mulh", [al_nth(0, Gr), al_nth(1, Gr)], al_nth(2, Gr)),
    Sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Hr)], ['imm-i', 1]], al_cdr(Hr)),
    Mr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Sr)], ['imm-i', -8]], al_cdr(Sr)),
    xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Mr)]], [["tag0", true]], al_cdr(Mr)).

%% In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
%% packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
%% arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
%% `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
%% the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
%% branches to `fail`.
xa_air_h2l_word_owner_guard(VOp, Fail, Src, St) ->
    Vw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [VOp], St),
    Obj = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Vw)], ['imm-i', 5]], al_cdr(Vw)),
    Own = xa_air_h2l_emit_fresh(
        "i64",
        "call.rt",
        [['imm-sym', "rt_w1d_vec_writable"], [var, al_car(Obj)]],
        al_cdr(Obj)
    ),
    xa_air_h2l_guard("l.ne", [[var, al_car(Own)], ['imm-i', 0]], Fail, Src, al_cdr(Own)).

%% Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
%% one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
xa_air_h2l_word_push_store(SbOp, NOp, RawOp, K, St) ->
    Sty = case (K =:= 2) of
        true -> "i16";
        false -> case (K =:= 4) of
            true -> "i32";
            false -> "i64"
        end
    end,
    Vr = case (Sty =:= "i64") of
        true -> al_cons(RawOp, St);
        false ->
            Tr = xa_air_h2l_emit_fresh(Sty, "l.trunc", [['imm-type', Sty], RawOp], St),
            al_cons([var, al_car(Tr)], al_cdr(Tr))
    end,
    xa_air_h2l_emit_facts(
        nil,
        "l.storex",
        [['imm-type', Sty], SbOp, NOp, ['imm-i', 1], ['imm-i', 19], al_car(Vr)],
        nil,
        nil,
        al_cdr(Vr)
    ).

%% Inline an affine strbuf integer or float append into a writable builder with room for the store
%% (xa-air-h2l-word-owner-guard: the nursery or current arena, or old space outside arenas, so large builders stay
%% inline): length and capacity loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short
%% builder and a value outside the inline case (a non-fixnum for the integer appends, BigInts included; anything but
%% an f64 for the float appends, integers included) branch to the cold `rt_fbip_strbuf_push_*` routine, which owns
%% those cases. `kf` proves the value a fixnum (integer) or an f64 (`float`), and `ksb` the builder (its tag and
%% subtag guards are skipped). The value check comes first, so the sandbox check heads the checks the writable-flag
%% pass (xa-air-opt-pwf-fn) elides.
xa_air_h2l_word_emit_push(Args, K, Kf, Float, Ksb, Dst, St) ->
    SbOp = al_nth(1, Args),
    XOp = al_nth(2, Args),
    Uv = case al_truthy(Float) of
        true -> xa_air_h2l_lookup_unboxed_f64(XOp, St);
        false -> nil
    end,
    U64v = case ((not al_truthy(Float)) andalso (K =:= 8)) of
        true -> xa_word_u64_lookup(XOp, St);
        false -> nil
    end,
    case al_truthy(xa_air_h2l_st_sz_p(St)) of
        true -> xa_air_h2l_word_push_direct(Args, Uv, U64v, Dst, St);
        false ->
            Src = xa_air_h2l_st_src(St),
            Slow = xa_air_h2l_fresh_blk(St),
            Fail = al_car(Slow),
            Join = xa_air_h2l_fresh_blk(al_cdr(Slow)),
            Xr = case (not (U64v =:= nil orelse U64v =:= [])) of
                true -> al_cons(U64v, al_cdr(Join));
                false -> xa_air_h2l_word_push_val(XOp, Float, Kf, Fail, Src, al_cdr(Join))
            end,
            Sbm = xa_air_h2l_emit_fresh("i64", "l.tc.load", [['imm-type', "i64"], ['imm-sym', "sandbox"]], al_cdr(Xr)),
            S0 = xa_air_h2l_guard("l.ne", [[var, al_car(Sbm)], ['imm-i', 2]], Fail, Src, al_cdr(Sbm)),
            S1 = case al_truthy(Ksb) of
                true -> S0;
                false -> xa_air_h2l_emit_subtag_guard(SbOp, 208, Fail, Src, S0)
            end,
            S3 = xa_air_h2l_word_owner_guard(SbOp, Fail, Src, S1),
            Nr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SbOp, ['imm-i', 3]], S3),
            Capr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SbOp, ['imm-i', 11]], al_cdr(Nr)),
            Endr = xa_air_h2l_emit_fresh(
                "i64",
                "l.add",
                [
                    [var, al_car(Nr)],
                    [
                        'imm-i',
                        case (K =:= 7) of
                            true -> 8;
                            false -> K
                        end
                    ]
                ],
                al_cdr(Capr)
            ),
            S4 = xa_air_h2l_guard("l.ule", [[var, al_car(Endr)], [var, al_car(Capr)]], Fail, Src, al_cdr(Endr)),
            Rw = case (not (U64v =:= nil orelse U64v =:= [])) of
                true -> al_cons([var, U64v], S4);
                false ->
                    xa_air_h2l_word_push_raw(
                        XOp,
                        case al_truthy(Float) of
                            true -> K;
                            false -> 0
                        end,
                        al_car(Xr),
                        S4
                    )
            end,
            S5 = xa_air_h2l_word_push_store(SbOp, [var, al_car(Nr)], al_car(Rw), K, al_cdr(Rw)),
            N1 = xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Nr)], ['imm-i', K]], S5),
            S6 = xa_air_h2l_emit_facts(
                nil,
                "l.store",
                [['imm-type', "i64"], SbOp, ['imm-i', 3], [var, al_car(N1)]],
                nil,
                nil,
                al_cdr(N1)
            ),
            S7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [xa_air_v_op_arg1(SbOp)], Src), S6),
            S8 = xa_air_h2l_open_blk(Fail, nil, ["cold"], S7),
            Ret = xa_air_h2l_word_push_cold(Args, Uv, U64v, S8),
            S9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [al_car(Ret)], Src), al_cdr(Ret)),
            xa_air_h2l_open_blk(al_car(Join), [[Dst, "val", nil]], nil, S9)
    end.

%% Size-compact `-Os`/`--wasm-compact` direct `call.rt` lowering for `rt_fbip_strbuf_push_*`, re-boxing elided f64/u64.
% local
xa_air_h2l_word_push_direct(Args, Uv, U64v, Dst, St) ->
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> Bx = xa_air_h2l_box_f64_to(Uv, nil, nil, nil, St),
        xa_air_h2l_emit_dst(
            Dst,
            "val",
            "call.rt",
            [al_nth(0, Args), al_nth(1, Args), [var, al_car(Bx)]],
            nil,
            al_cdr(Bx)
        );
        false -> case (not (U64v =:= nil orelse U64v =:= [])) of
            true -> Bx_1 = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_w1d_u64_to_val"], [var, U64v]], St),
            xa_air_h2l_emit_dst(
                Dst,
                "val",
                "call.rt",
                [al_nth(0, Args), al_nth(1, Args), [var, al_car(Bx_1)]],
                nil,
                al_cdr(Bx_1)
            );
            false -> xa_air_h2l_emit_dst(Dst, "val", "call.rt", Args, nil, St)
        end
    end.

%% Value check of an inline append, as `(f64-var . state)`: the fixnum tag guard of an integer append (skipped when
%% `kf` proves it; no f64), or the unboxed f64 of a float append (the elided box's value, a proven f64's payload or a
%% checked f64 box; anything else, an integer included, branches to `fail`).
xa_air_h2l_word_push_val(XOp, Float, Kf, Fail, Src, St) ->
    case al_truthy(Float) of
        true -> xa_air_h2l_unbox_f64_chk(XOp, Kf, Fail, Src, St);
        false -> case al_truthy(Kf) of
            true -> al_cons(nil, St);
            false -> al_cons(nil, xa_air_h2l_emit_fix_guard(XOp, Fail, Src, St))
        end
    end.

%% Raw little-endian word an inline append stores, as `(operand . state)`: the untagged fixnum `x-op` (`fk` 0), the
%% bits of the f64 `fv` (`fk` 8), or the zero-extended bits of its single rounding (`fk` 4, like f32-vec-set).
xa_air_h2l_word_push_raw(XOp, Fk, Fv, St) ->
    case (Fk =:= 8) of
        true -> B = xa_air_h2l_emit_fresh("i64", "l.bitcast", [['imm-type', "i64"], [var, Fv]], St),
        al_cons([var, al_car(B)], al_cdr(B));
        false -> case (Fk =:= 4) of
            true -> C = xa_air_h2l_emit_fresh("f32", "l.cvt.f32.f64", [[var, Fv]], St),
            B_1 = xa_air_h2l_emit_fresh("i32", "l.bitcast", [['imm-type', "i32"], [var, al_car(C)]], al_cdr(C)),
            Z = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(B_1)]], al_cdr(B_1)),
            al_cons([var, al_car(Z)], al_cdr(Z));
            false -> Xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            Raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Xw)], ['imm-i', 3]], al_cdr(Xw)),
            al_cons([var, al_car(Raw)], al_cdr(Raw))
        end
    end.

%% Cold call of an inline append: the original runtime call, re-boxing an elided f64 or u64 operand when needed.
xa_air_h2l_word_push_cold(Args, Uv, U64v, St) ->
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> Bx = xa_air_h2l_box_f64_to(Uv, nil, nil, nil, St),
        xa_air_h2l_emit_fresh(
            "val",
            "call.rt",
            [al_nth(0, Args), al_nth(1, Args), [var, al_car(Bx)]],
            al_cdr(Bx)
        );
        false -> case (not (U64v =:= nil orelse U64v =:= [])) of
            true -> Bx_1 = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_w1d_u64_to_val"], [var, U64v]], St),
            xa_air_h2l_emit_fresh(
                "val",
                "call.rt",
                [al_nth(0, Args), al_nth(1, Args), [var, al_car(Bx_1)]],
                al_cdr(Bx_1)
            );
            false -> xa_air_h2l_emit_fresh("val", "call.rt", Args, St)
        end
    end.

%% Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
xa_air_h2l_word_span(Ty) ->
    case (Ty =:= "i8") of
        true -> 1;
        false -> case al_truthy(xa_str_in(Ty, "i16", "be16")) of
            true -> 2;
            false -> case (Ty =:= "u56") of
                true -> 7;
                false -> case al_truthy(xa_str_in(Ty, "i64s", "u64")) of
                    true -> 8;
                    false -> 4
                end
            end
        end
    end.

%% `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
%% pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
%% neither touches a byte past the string (both stay inside the length word at offset 0).
xa_air_h2l_word_mem(Ty) ->
    case (Ty =:= "u56") of
        true -> al_cons("i64", 13);
        false -> case (Ty =:= "be16") of
            true -> al_cons("i32", 12);
            false -> case (Ty =:= "be32") of
                true -> al_cons("i32", 14);
                false -> case al_truthy(xa_str_in(Ty, "i64s", "u64")) of
                    true -> al_cons("i64", 14);
                    false -> al_cons(Ty, 14)
                end
            end
        end
    end.

%% Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty` (the 64-bit kinds keep
%% the whole word): `(var . state)`.
xa_air_h2l_word_value(Ty, Mty, Wv, St) ->
    case al_truthy(xa_str_in(Ty, "i64s", "u64")) of
        true -> al_cons(Wv, St);
        false -> case (Ty =:= "u56") of
            true -> xa_air_h2l_emit_fresh("i64", "l.shr", [[var, Wv], ['imm-i', 8]], St);
            false -> case al_truthy(xa_str_in(Ty, "be16", "be32")) of
                true -> Sw = xa_air_h2l_emit_fresh(Mty, "l.bswap", [[var, Wv]], St),
                Zr = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Sw)]], al_cdr(Sw)),
                case (Ty =:= "be32") of
                    true -> Zr;
                    false -> xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Zr)], ['imm-i', 65535]], al_cdr(Zr))
                end;
                false -> xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, Wv]], St)
            end
        end
    end.

%% Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
%% positioned in the block where both passed; a failed check branches to `sblk`.
xa_air_h2l_word_str_guards(SOp, IdxOp, KnownStr, IdxKnown, Sblk, Src, St1) ->
    case (al_truthy(KnownStr) andalso al_truthy(IdxKnown)) of
        true -> St1;
        false -> case al_truthy(KnownStr) of
            true -> Brl = xa_air_h2l_fresh_blk(St1),
            Lblk = al_car(Brl),
            Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], al_cdr(Brl)),
            Itr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir)], ['imm-i', 7]], al_cdr(Wir)),
            Ifr = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr)], ['imm-i', 0]], al_cdr(Itr)),
            S0 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr), Lblk, nil, Sblk, nil, Src), al_cdr(Ifr)),
            xa_air_h2l_open_blk(Lblk, nil, nil, S0);
            false -> Brl_1 = xa_air_h2l_fresh_blk(St1),
            Lblk_1 = al_car(Brl_1),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [SOp], al_cdr(Brl_1)),
            Tgr = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Wr)),
            I2r = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tgr)], ['imm-i', 2]], al_cdr(Tgr)),
            S0_1 = case al_truthy(IdxKnown) of
                true -> xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Lblk_1, nil, Sblk, nil, Src), al_cdr(I2r));
                false ->
                    Brix = xa_air_h2l_fresh_blk(al_cdr(I2r)),
                    Ixblk = al_car(Brix),
                    S0a = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(I2r), Ixblk, nil, Sblk, nil, Src), al_cdr(Brix)),
                    S0b = xa_air_h2l_open_blk(Ixblk, nil, nil, S0a),
                    Wir_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], S0b),
                    Itr_1 = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wir_1)], ['imm-i', 7]], al_cdr(Wir_1)),
                    Ifr_1 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Itr_1)], ['imm-i', 0]], al_cdr(Itr_1)),
                    xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Ifr_1), Lblk_1, nil, Sblk, nil, Src), al_cdr(Ifr_1))
            end,
            xa_air_h2l_open_blk(Lblk_1, nil, nil, S0_1)
        end
    end.

%% The 64-bit loads keep only fixnum-range words inline, `raw` being the loaded word and `sh` its tagged shift:
%% `i64s` when shifting the tag back out restores the signed word, `u64` when the top four bits are clear. Any other
%% word branches to `sblk`, whose runtime call boxes the exact BigInt. Every narrower kind fits and passes `st` on.
xa_air_h2l_word_fix_check(Ty, Raw, Sh, Sblk, Src, St) ->
    case (Ty =:= "i64s") of
        true -> Back = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, Sh], ['imm-i', 3]], St),
        xa_air_h2l_guard("l.eq", [[var, al_car(Back)], [var, Raw]], Sblk, Src, al_cdr(Back));
        false -> case (Ty =:= "u64") of
            true -> Top = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, Raw], ['imm-i', 60]], St),
            xa_air_h2l_guard("l.eq", [[var, al_car(Top)], ['imm-i', 0]], Sblk, Src, al_cdr(Top));
            false -> St
        end
    end.

%% Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
%% reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
%% 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
xa_air_h2l_emit_str_word(SOp, IdxOp, IsI64Idx, KnownStr, KnownFixIdx, ConstK, Ty, Rtn, Dst, St) ->
    HasConstK = (not (ConstK =:= nil orelse ConstK =:= [])),
    Span = xa_air_h2l_word_span(Ty),
    Mem = xa_air_h2l_word_mem(Ty),
    IdxKnown = case IsI64Idx of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case KnownFixIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> HasConstK end
    end,
    case ((Span =:= 1) andalso
        al_truthy(KnownStr) andalso
        al_truthy(IdxKnown) andalso
        (not al_truthy(IsI64Idx)) andalso
        al_truthy(xa_air_h2l_vs_inb_p(Dst, St))) of
        true ->
            Uir = xa_air_h2l_word_raw_idx(IdxOp, nil, ConstK, St),
            B8r = case al_truthy(HasConstK) of
                true ->
                    xa_air_h2l_emit_fresh(
                        al_car(Mem),
                        "l.load",
                        [['imm-type', al_car(Mem)], SOp, ['imm-i', (al_cdr(Mem) + ConstK)]],
                        al_cdr(Uir)
                    );
                false ->
                    xa_air_h2l_emit_fresh(
                        al_car(Mem),
                        "l.loadx",
                        [['imm-type', al_car(Mem)], SOp, al_car(Uir), ['imm-i', 1], ['imm-i', al_cdr(Mem)]],
                        al_cdr(Uir)
                    )
            end,
            Zr = xa_air_h2l_word_value(Ty, al_car(Mem), al_car(B8r), al_cdr(B8r)),
            Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Zr)], ['imm-i', 3]], al_cdr(Zr)),
            xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Shr)]], [["tag0", true]], al_cdr(Shr));
        false ->
            Src = xa_air_h2l_st_src(St),
            Brg = xa_air_h2l_fresh_blk(St),
            Brt = xa_air_h2l_ensure_type_trap_blk("bounds", Src, al_cdr(Brg)),
            St4 = xa_air_h2l_word_str_guards(SOp, IdxOp, KnownStr, IdxKnown, al_car(Brg), Src, al_cdr(Brt)),
            Uir_1 = xa_air_h2l_word_raw_idx(IdxOp, IsI64Idx, ConstK, St4),
            Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], al_cdr(Uir_1)),
            Cr = xa_air_h2l_word_bounds_tr(
                al_car(Uir_1),
                al_car(Lr),
                Span,
                ((Span =:= 1) andalso (not al_truthy(HasConstK))),
                al_car(Brt),
                Src,
                al_cdr(Lr)
            ),
            St5 = begin
                _Th1 = al_cdr(al_cdr(Cr)),
                _Th2 = xa_air_h2l_finish_local_trap_blk("bounds", al_car(Brt), Src, _Th1),
                xa_air_h2l_word_guard_trap(
                    case al_truthy(KnownStr) of true -> IdxKnown; false -> nil end,
                    al_car(Brg),
                    SOp,
                    IdxOp,
                    IsI64Idx,
                    Rtn,
                    Src,
                    _Th2
                )
            end,
            St6 = xa_air_h2l_open_blk(
                al_car(Cr),
                case al_null(al_nth(1, Cr)) of
                    true -> nil;
                    false -> [[al_nth(1, Cr), "i64", nil]]
                end,
                nil,
                St5
            ),
            UiOp = case al_null(al_nth(1, Cr)) of
                true -> al_car(Uir_1);
                false -> [var, al_nth(1, Cr)]
            end,
            B8r_1 = case al_truthy(HasConstK) of
                true ->
                    xa_air_h2l_emit_fresh(
                        al_car(Mem),
                        "l.load",
                        [['imm-type', al_car(Mem)], SOp, ['imm-i', (al_cdr(Mem) + ConstK)]],
                        St6
                    );
                false ->
                    xa_air_h2l_emit_fresh(
                        al_car(Mem),
                        "l.loadx",
                        [['imm-type', al_car(Mem)], SOp, UiOp, ['imm-i', 1], ['imm-i', al_cdr(Mem)]],
                        St6
                    )
            end,
            Zr_1 = xa_air_h2l_word_value(Ty, al_car(Mem), al_car(B8r_1), al_cdr(B8r_1)),
            case (al_truthy(xa_str_in(Ty, "i64s", "u64")) andalso
                al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elideu64(al_cdr(Zr_1))))) of
                true -> xa_word_u64_put_map(Dst, al_car(Zr_1), (Ty =:= "i64s"), al_cdr(Zr_1));
                false ->
                    Shr_1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Zr_1)], ['imm-i', 3]], al_cdr(Zr_1)),
                    case al_truthy(xa_str_in(Ty, "i64s", "u64")) of
                        true ->
                            xa_air_h2l_word_emit_wide(
                                Ty,
                                al_car(Zr_1),
                                al_car(Shr_1),
                                SOp,
                                IdxOp,
                                IsI64Idx,
                                Rtn,
                                Dst,
                                Src,
                                al_cdr(Shr_1)
                            );
                        false ->
                            xa_air_h2l_emit_dst(
                                Dst,
                                "val",
                                "l.fix.word",
                                [[var, al_car(Shr_1)]],
                                [["tag0", true]],
                                al_cdr(Shr_1)
                            )
                    end
            end
    end.

%% Tags the 64-bit word `raw` (tagged shift `sh`) into `dst` when it fits a fixnum (xa-air-h2l-word-fix-check); any
%% other word joins from a cold `rtn` call on the original operands, which returns the exact BigInt.
xa_air_h2l_word_emit_wide(Ty, Raw, Sh, SOp, IdxOp, IsI64Idx, Rtn, Dst, Src, St) ->
    Brs = xa_air_h2l_fresh_blk(St),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    Stf = xa_air_h2l_word_fix_check(Ty, Raw, Sh, Sblk, Src, al_cdr(Brj)),
    Fwr = xa_air_h2l_emit_fresh_attrs("val", "l.fix.word", [[var, Sh]], [["tag0", true]], Stf),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
    St8 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St7),
    Boxr = case al_truthy(IsI64Idx) of
        true -> xa_air_h2l_box_i64_idx(IdxOp, St8);
        false -> al_cons(IdxOp, St8)
    end,
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Rtn], SOp, al_car(Boxr)], al_cdr(Boxr)),
    St9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Svr)], Src), al_cdr(Svr)),
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St9).

%% Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
%% `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
xa_air_h2l_word_bounds_tr(UiOp, N, Span, Rebase, Tblk, Src, St) ->
    Brl = xa_air_h2l_fresh_blk(St),
    Pr = case al_truthy(Rebase) of
        true -> xa_air_h2l_fresh_val(al_cdr(Brl));
        false -> al_cons(nil, al_cdr(Brl))
    end,
    St1 = case (al_truthy(Rebase) andalso (not (xa_air_v_op_tag(UiOp) =:= var))) of
        true -> Ar = xa_air_h2l_emit_fresh("i64", "l.add", [[var, N], UiOp], al_cdr(Pr)),
        C2 = xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Ar)], [var, N]], al_cdr(Ar)),
        xa_air_h2l_close_blk(
            xa_air_h2l_br_term(al_car(C2), al_car(Brl), [al_car(Ar)], Tblk, nil, Src),
            al_cdr(C2)
        );
        false -> case al_truthy(Rebase) of
            true -> C1 = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, N]], al_cdr(Pr)),
            Brn = xa_air_h2l_fresh_blk(al_cdr(C1)),
            S0 = begin
                _Th1 = al_cdr(Brn),
                _Th2 = xa_air_h2l_close_blk(
                    xa_air_h2l_br_term(al_car(C1), al_car(Brl), [xa_air_v_op_arg1(UiOp)], al_car(Brn), nil, Src),
                    _Th1
                ),
                xa_air_h2l_open_blk(al_car(Brn), nil, ["cold"], _Th2)
            end,
            Ar_1 = xa_air_h2l_emit_fresh("i64", "l.add", [UiOp, [var, N]], S0),
            C2_1 = xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Ar_1)], [var, N]], al_cdr(Ar_1)),
            xa_air_h2l_close_blk(
                xa_air_h2l_br_term(al_car(C2_1), al_car(Brl), [al_car(Ar_1)], Tblk, nil, Src),
                al_cdr(C2_1)
            );
            false -> C1_1 = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, N]], al_cdr(Pr)),
            More = xa_air_h2l_fresh_blk(al_cdr(C1_1)),
            C2_2 = case (Span =:= 1) of
                true -> al_cons(al_car(C1_1), al_cdr(More));
                false ->
                    S0_1 = begin
                        _Th1_1 = al_cdr(More),
                        _Th2_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(C1_1), al_car(More), nil, Tblk, nil, Src), _Th1_1),
                        xa_air_h2l_open_blk(al_car(More), nil, nil, _Th2_1)
                    end,
                    Last = xa_air_h2l_emit_fresh("i64", "l.add", [UiOp, ['imm-i', al_wrap((Span - 1))]], S0_1),
                    xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Last)], [var, N]], al_cdr(Last))
            end,
            xa_air_h2l_close_blk(
                xa_air_h2l_br_term(al_car(C2_2), al_car(Brl), nil, Tblk, nil, Src),
                al_cdr(C2_2)
            )
        end
    end,
    [al_car(Brl) | al_cons(al_car(Pr), St1)].

%% Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
%% i64 index boxed, saturating) raises the exact error.
xa_air_h2l_word_guard_trap(Skip, Gblk, SOp, IdxOp, IsI64Idx, Rtn, Src, St) ->
    case al_truthy(Skip) of
        true -> St;
        false ->
            St1 = xa_air_h2l_open_blk(Gblk, nil, ["cold"], St),
            Boxr = case al_truthy(IsI64Idx) of
                true -> xa_air_h2l_box_i64_idx(IdxOp, St1);
                false -> al_cons(IdxOp, St1)
            end,
            xa_air_h2l_close_trap_call(Rtn, SOp, al_car(Boxr), Src, al_cdr(Boxr))
    end.

%% Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
%% index, as `(operand . state)`.
xa_air_h2l_word_raw_idx(IdxOp, IsI64Idx, ConstK, St) ->
    case (not (ConstK =:= nil orelse ConstK =:= [])) of
        true -> al_cons(['imm-i', ConstK], St);
        false -> case al_truthy(IsI64Idx) of
            true -> al_cons(IdxOp, St);
            false -> Wir = xa_air_h2l_emit_fresh("i64", "l.val.bits", [IdxOp], St),
            Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wir)], ['imm-i', 3]], al_cdr(Wir)),
            al_cons([var, al_car(Sr)], al_cdr(Sr))
        end
    end.

%% Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
%% then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
%% opened in `fblk`, where both held; a failure branches to `sblk`.
xa_air_h2l_word_bounds(SOp, UiOp, Span, Fblk, Sblk, Src, St) ->
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], St),
    Bndr = case (Span =:= 1) of
        true -> xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr));
        false ->
            First = xa_air_h2l_emit_fresh("b1", "l.ult", [UiOp, [var, al_car(Lr)]], al_cdr(Lr)),
            More = xa_air_h2l_fresh_blk(al_cdr(First)),
            Sb = begin
                _Th1 = al_cdr(More),
                _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(First), al_car(More), nil, Sblk, nil, Src), _Th1),
                xa_air_h2l_open_blk(al_car(More), nil, nil, _Th2)
            end,
            Last = xa_air_h2l_emit_fresh("i64", "l.add", [UiOp, ['imm-i', al_wrap((Span - 1))]], Sb),
            xa_air_h2l_emit_fresh("b1", "l.ult", [[var, al_car(Last)], [var, al_car(Lr)]], al_cdr(Last))
    end,
    _Th1_1 = al_cdr(Bndr),
    _Th2_1 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Bndr), Fblk, nil, Sblk, nil, Src), _Th1_1),
    xa_air_h2l_open_blk(Fblk, nil, nil, _Th2_1).

%% Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
%% the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
xa_air_h2l_word_f64_p(Cname, Args, Valtbl) ->
    case al_truthy(xa_word_rt_f64_p(Cname)) of
        true ->
            ((xa_list_len(Args) =:= 3) andalso
                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val"));
        false -> nil
    end.

%% Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
%% an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
xa_air_h2l_word_f64_load(Cname, SOp, UiOp, Ck, St) ->
    Mty = case (Cname =:= "rt_b_bytes_f64_at") of
        true -> "f64";
        false -> case (Cname =:= "rt_b_bytes_f32_at") of
            true -> "f32";
            false -> "i64"
        end
    end,
    Lr = case (Ck =:= nil orelse Ck =:= []) of
        true ->
            xa_air_h2l_emit_fresh(
                Mty,
                "l.loadx",
                [['imm-type', Mty], SOp, UiOp, ['imm-i', 1], ['imm-i', 14]],
                St
            );
        false -> xa_air_h2l_emit_fresh(Mty, "l.load", [['imm-type', Mty], SOp, ['imm-i', (14 + Ck)]], St)
    end,
    case (Mty =:= "f64") of
        true -> Lr;
        false -> case (Mty =:= "f32") of
            true -> xa_air_h2l_emit_fresh("f64", "l.cvt.f64.f32", [[var, al_car(Lr)]], al_cdr(Lr));
            false -> Sw = xa_air_h2l_emit_fresh("i64", "l.bswap", [[var, al_car(Lr)]], al_cdr(Lr)),
            xa_air_h2l_emit_fresh("f64", "l.bitcast", [['imm-type', "f64"], [var, al_car(Sw)]], al_cdr(Sw))
        end
    end.

%% Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
%% bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
%% calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
xa_air_h2l_word_emit_f64(Cname, Args, OrigArgs, Ak1, Ak2, Kmap, Valtbl, Blocks, Dst, Facts, Attrs, St) ->
    SOp = al_nth(1, Args),
    IdxOp = al_nth(2, Args),
    Ck = xa_air_h2l_const_nonneg_idx(IdxOp, nil, xa_air_h2l_const_fixnum(IdxOp, Valtbl, Blocks), 268435450),
    Kf = case (not (Ck =:= nil orelse Ck =:= [])) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (Ak2 =:= "fix") of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case xa_air_h2l_op_is_kind_p(IdxOp, Kmap, "fix") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_air_h2l_op_known_fix_p(IdxOp, Valtbl, Blocks)
                    end
            end
    end,
    Src = xa_air_h2l_st_src(St),
    Brf = xa_air_h2l_fresh_blk(St),
    Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    St4 = xa_air_h2l_word_str_guards(
        SOp,
        IdxOp,
        xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "string"),
        Kf,
        Sblk,
        Src,
        al_cdr(Brj)
    ),
    Uir = xa_air_h2l_word_raw_idx(IdxOp, nil, Ck, St4),
    St6 = xa_air_h2l_word_bounds(
        SOp,
        al_car(Uir),
        case (Cname =:= "rt_b_bytes_f32_at") of
            true -> 4;
            false -> 8
        end,
        al_car(Brf),
        Sblk,
        Src,
        al_cdr(Uir)
    ),
    Fr = xa_air_h2l_word_f64_load(Cname, SOp, al_car(Uir), Ck, St6),
    St7 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fr)], Src), al_cdr(Fr)),
    St8 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St7),
    Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Cname], SOp, IdxOp], St8),
    Uvr = xa_air_h2l_emit_fresh(
        "f64",
        "call.rt",
        [['imm-sym', "rt_f64_unbox"], [var, al_car(Svr)]],
        al_cdr(Svr)
    ),
    St9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Uvr)], Src), al_cdr(Uvr)),
    Fvr = xa_air_h2l_fresh_val(St9),
    St10 = xa_air_h2l_open_blk(Jblk, [[al_car(Fvr), "f64", nil]], nil, al_cdr(Fvr)),
    al_cdr(xa_air_h2l_box_f64_to(al_car(Fvr), Dst, Facts, Attrs, St10)).

%% Selects the `rt_b_f64_to_bits` sites lowered inline (one tagged argument and a destination). The H-to-L
%% box-elision scan applies the same test, since such a site reads its operand from `f64-unbox-map` when the
%% producer's box was elided.
xa_air_h2l_word_f2b_p(Cname, Args, Valtbl, Dst) ->
    ((Cname =:= "rt_b_f64_to_bits") andalso
        (xa_list_len(Args) =:= 2) andalso
        (not (Dst =:= nil orelse Dst =:= [])) andalso
        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")).

%% Lowers `(f64->bits x)` inline: the unboxed f64 (an elided box's value, a proven f64's payload or a checked box),
%% its raw bits by `l.bitcast`, tagged in place when the top four bits are clear. Anything but an f64 (the runtime
%% raises) and a pattern from 2^60 up (the runtime returns the exact BigInt) join from a cold `rt_b_f64_to_bits`
%% call, which re-boxes an elided operand.
xa_air_h2l_word_emit_f2b(XOp, Kf, Dst, St) ->
    case (al_truthy(Kf) andalso al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elideu64(St)))) of
        true ->
            Fr = xa_air_h2l_unbox_f64_chk(XOp, true, nil, xa_air_h2l_st_src(St), St),
            Br = xa_air_h2l_emit_fresh("i64", "l.bitcast", [['imm-type', "i64"], [var, al_car(Fr)]], al_cdr(Fr)),
            xa_word_u64_put_map(Dst, al_car(Br), nil, al_cdr(Br));
        false ->
            Uv = xa_air_h2l_lookup_unboxed_f64(XOp, St),
            Src = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Fr_1 = xa_air_h2l_unbox_f64_chk(XOp, Kf, Sblk, Src, al_cdr(Brj)),
            Br_1 = xa_air_h2l_emit_fresh("i64", "l.bitcast", [['imm-type', "i64"], [var, al_car(Fr_1)]], al_cdr(Fr_1)),
            St1 = xa_air_h2l_word_fix_check("u64", al_car(Br_1), nil, Sblk, Src, al_cdr(Br_1)),
            Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br_1)], ['imm-i', 3]], St1),
            Fwr = xa_air_h2l_emit_fresh_attrs(
                "val",
                "l.fix.word",
                [[var, al_car(Shr)]],
                [["tag0", true]],
                al_cdr(Shr)
            ),
            St2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
            St3 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St2),
            Ar = case (Uv =:= nil orelse Uv =:= []) of
                true -> al_cons(XOp, St3);
                false ->
                    Bx = xa_air_h2l_box_f64_to(Uv, nil, nil, nil, St3),
                    al_cons([var, al_car(Bx)], al_cdr(Bx))
            end,
            Cr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_f64_to_bits"], al_car(Ar)], al_cdr(Ar)),
            St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Cr)], Src), al_cdr(Cr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St4)
    end.

%% Selects the `rt_b_bits_to_f64` sites lowered inline (one tagged argument). The H-to-L box-elision scan uses the
%% same test, since every such site joins an unboxed f64 under its (elidable) box.
xa_air_h2l_word_b2f_p(Cname, Args, Valtbl) ->
    ((Cname =:= "rt_b_bits_to_f64") andalso
        (xa_list_len(Args) =:= 2) andalso
        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")).

%% The BigInt half of the inline `bits->f64`, from its own block: a two-limb BigInt with a non-negative sign (the
%% canonical form of every pattern from 2^60 up) is the pattern itself, one 64-bit load of its limbs; any other value
%% branches to `sblk`. Returns `(f64-var . state)`.
xa_air_h2l_word_b2f_big(XOp, W, Sblk, Src, St) ->
    Tg = xa_air_h2l_emit_fresh("i64", "l.and", [[var, W], ['imm-i', 7]], St),
    St1 = xa_air_h2l_guard("l.eq", [[var, al_car(Tg)], ['imm-i', 6]], Sblk, Src, al_cdr(Tg)),
    Nl = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 10]], St1),
    St2 = xa_air_h2l_guard("l.eq", [[var, al_car(Nl)], ['imm-i', 2]], Sblk, Src, al_cdr(Nl)),
    Sg = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 2]], St2),
    Sh = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, al_car(Sg)], ['imm-i', 63]], al_cdr(Sg)),
    St3 = xa_air_h2l_guard("l.eq", [[var, al_car(Sh)], ['imm-i', 0]], Sblk, Src, al_cdr(Sh)),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 18]], St3),
    xa_air_h2l_emit_fresh("f64", "l.bitcast", [['imm-type', "f64"], [var, al_car(Lr)]], al_cdr(Lr)).

%% Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
%% proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
%% to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
%% the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
xa_air_h2l_word_emit_b2f(XOp, Kf, Dst, Facts, Attrs, St) ->
    U64v = xa_word_u64_lookup_canon(XOp, St),
    case (not (U64v =:= nil orelse U64v =:= [])) of
        true ->
            Fr = xa_air_h2l_emit_fresh("f64", "l.bitcast", [['imm-type', "f64"], [var, U64v]], St),
            al_cdr(xa_air_h2l_box_f64_to(al_car(Fr), Dst, Facts, Attrs, al_cdr(Fr)));
        false ->
            Src = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brb = case al_truthy(Kf) of
                true -> al_cons(Sblk, al_cdr(Brs));
                false -> xa_air_h2l_fresh_blk(al_cdr(Brs))
            end,
            Bblk = al_car(Brb),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brb)),
            Jblk = al_car(Brj),
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], al_cdr(Brj)),
            Sg = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, al_car(Wr)], ['imm-i', 63]], al_cdr(Wr)),
            Tr = case al_truthy(Kf) of
                true -> al_cons(al_car(Sg), al_cdr(Sg));
                false ->
                    Tg = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr)], ['imm-i', 7]], al_cdr(Sg)),
                    xa_air_h2l_emit_fresh("i64", "l.or", [[var, al_car(Tg)], [var, al_car(Sg)]], al_cdr(Tg))
            end,
            St1 = xa_air_h2l_guard("l.eq", [[var, al_car(Tr)], ['imm-i', 0]], Bblk, Src, al_cdr(Tr)),
            Rr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], St1),
            Fr_1 = xa_air_h2l_emit_fresh("f64", "l.bitcast", [['imm-type', "f64"], [var, al_car(Rr)]], al_cdr(Rr)),
            St2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fr_1)], Src), al_cdr(Fr_1)),
            St3 = case al_truthy(Kf) of
                true -> St2;
                false ->
                    Gr = xa_air_h2l_word_b2f_big(XOp, al_car(Wr), Sblk, Src, xa_air_h2l_open_blk(Bblk, nil, nil, St2)),
                    xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Gr)], Src), al_cdr(Gr))
            end,
            St4 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St3),
            Svr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_b_bits_to_f64"], XOp], St4),
            Uvr = xa_air_h2l_emit_fresh(
                "f64",
                "call.rt",
                [['imm-sym', "rt_f64_unbox"], [var, al_car(Svr)]],
                al_cdr(Svr)
            ),
            St5 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Uvr)], Src), al_cdr(Uvr)),
            Fvr = xa_air_h2l_fresh_val(St5),
            St6 = xa_air_h2l_open_blk(Jblk, [[al_car(Fvr), "f64", nil]], nil, al_cdr(Fvr)),
            al_cdr(xa_air_h2l_box_f64_to(al_car(Fvr), Dst, Facts, Attrs, St6))
    end.

%% Exact signed 64-bit pattern `(t . i64)` for a constant canonical `[0, 2^64 - 1]` operand of `bits->f64`, else nil.
xa_word_b2f_const_bits(XOp, OrigX, Valtbl, Blocks, Dkmap) ->
    case al_truthy(xa_word_u64_const_canon(XOp, Valtbl, Blocks, Dkmap)) of
        true -> xa_word_u64_const_i64(XOp, Valtbl, Blocks, Dkmap);
        false -> case ((not (OrigX =:= XOp)) andalso al_truthy(xa_word_u64_const_canon(OrigX, Valtbl, Blocks, Dkmap))) of
            true -> xa_word_u64_const_i64(OrigX, Valtbl, Blocks, Dkmap);
            false -> nil
        end
    end.

%% Selects the `rt_b_i64_{popcnt,ctz,clz}` sites lowered inline (one tagged argument and a destination).
xa_air_h2l_word_bitop_p(Cname, Args, Valtbl, Dst) ->
    case al_truthy(xa_word_rt_bitop_p(Cname)) of
        true ->
            ((xa_list_len(Args) =:= 2) andalso
                (not (Dst =:= nil orelse Dst =:= [])) andalso
                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val"));
        false -> nil
    end.

%% Lowers `(i64-popcnt x)` / `(i64-ctz x)` / `(i64-clz x)` inline to native `l.popcnt`/`l.ctz`/`l.clz`.
%% Proven fixnums emit zero branches and zero calls; unproven values guard tag 0 and delegate BigInt/errors cold.
xa_air_h2l_word_emit_bitop(Cname, XOp, Kf, Dst, St) ->
    Lop = xa_word_bitop_lop(Cname),
    U64v = xa_word_u64_lookup(XOp, St),
    case (not (U64v =:= nil orelse U64v =:= [])) of
        true -> Br = xa_air_h2l_emit_fresh("i64", Lop, [[var, U64v]], St),
        Sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br)], ['imm-i', 3]], al_cdr(Br)),
        xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sr)]], [["tag0", true]], al_cdr(Sr));
        false -> case al_truthy(Kf) of
            true -> Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            Ur = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], al_cdr(Wr)),
            Br_1 = xa_air_h2l_emit_fresh("i64", Lop, [[var, al_car(Ur)]], al_cdr(Ur)),
            Sr_1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br_1)], ['imm-i', 3]], al_cdr(Br_1)),
            xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sr_1)]], [["tag0", true]], al_cdr(Sr_1));
            false -> Src = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Wr_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], al_cdr(Brj)),
            Tg = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr_1)], ['imm-i', 7]], al_cdr(Wr_1)),
            St1 = xa_air_h2l_guard("l.eq", [[var, al_car(Tg)], ['imm-i', 0]], Sblk, Src, al_cdr(Tg)),
            Ur_1 = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr_1)], ['imm-i', 3]], St1),
            Br_2 = xa_air_h2l_emit_fresh("i64", Lop, [[var, al_car(Ur_1)]], al_cdr(Ur_1)),
            Sr_2 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br_2)], ['imm-i', 3]], al_cdr(Br_2)),
            Fwr = xa_air_h2l_emit_fresh_attrs(
                "val",
                "l.fix.word",
                [[var, al_car(Sr_2)]],
                [["tag0", true]],
                al_cdr(Sr_2)
            ),
            St2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
            St3 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St2),
            Cr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Cname], XOp], St3),
            St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Cr)], Src), al_cdr(Cr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St4)
        end
    end.

%% Emit exact little-endian load of `width` (2, 4, or 7) bytes from u8-vec `v-op` at raw index `ui-op` or constant
%% `const-k`; width 7 composes i32 + i16 + i8 so byte `off + 7` is never read. Returns `(i64-var . state)`.
xa_air_h2l_word_u8load_raw(VOp, UiOp, ConstK, Width, St) ->
    HasCk = (not (ConstK =:= nil orelse ConstK =:= [])),
    case (Width =:= 2) of
        true -> Lr = case al_truthy(HasCk) of
            true -> xa_air_h2l_emit_fresh("i16", "l.load", [['imm-type', "i16"], VOp, ['imm-i', (11 + ConstK)]], St);
            false ->
                xa_air_h2l_emit_fresh(
                    "i16",
                    "l.loadx",
                    [['imm-type', "i16"], VOp, UiOp, ['imm-i', 1], ['imm-i', 11]],
                    St
                )
        end,
        xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Lr)]], al_cdr(Lr));
        false -> case (Width =:= 4) of
            true -> Lr_1 = case al_truthy(HasCk) of
                true -> xa_air_h2l_emit_fresh("i32", "l.load", [['imm-type', "i32"], VOp, ['imm-i', (11 + ConstK)]], St);
                false ->
                    xa_air_h2l_emit_fresh(
                        "i32",
                        "l.loadx",
                        [['imm-type', "i32"], VOp, UiOp, ['imm-i', 1], ['imm-i', 11]],
                        St
                    )
            end,
            xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Lr_1)]], al_cdr(Lr_1));
            false -> L0 = case al_truthy(HasCk) of
                true -> xa_air_h2l_emit_fresh("i32", "l.load", [['imm-type', "i32"], VOp, ['imm-i', (11 + ConstK)]], St);
                false ->
                    xa_air_h2l_emit_fresh(
                        "i32",
                        "l.loadx",
                        [['imm-type', "i32"], VOp, UiOp, ['imm-i', 1], ['imm-i', 11]],
                        St
                    )
            end,
            Z0 = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(L0)]], al_cdr(L0)),
            L1 = case al_truthy(HasCk) of
                true ->
                    xa_air_h2l_emit_fresh(
                        "i16",
                        "l.load",
                        [['imm-type', "i16"], VOp, ['imm-i', (15 + ConstK)]],
                        al_cdr(Z0)
                    );
                false ->
                    xa_air_h2l_emit_fresh(
                        "i16",
                        "l.loadx",
                        [['imm-type', "i16"], VOp, UiOp, ['imm-i', 1], ['imm-i', 15]],
                        al_cdr(Z0)
                    )
            end,
            Z1 = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(L1)]], al_cdr(L1)),
            S1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Z1)], ['imm-i', 32]], al_cdr(Z1)),
            O1 = xa_air_h2l_emit_fresh("i64", "l.or", [[var, al_car(Z0)], [var, al_car(S1)]], al_cdr(S1)),
            L2 = case al_truthy(HasCk) of
                true ->
                    xa_air_h2l_emit_fresh(
                        "i8",
                        "l.load",
                        [['imm-type', "i8"], VOp, ['imm-i', (17 + ConstK)]],
                        al_cdr(O1)
                    );
                false ->
                    xa_air_h2l_emit_fresh(
                        "i8",
                        "l.loadx",
                        [['imm-type', "i8"], VOp, UiOp, ['imm-i', 1], ['imm-i', 17]],
                        al_cdr(O1)
                    )
            end,
            Z2 = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(L2)]], al_cdr(L2)),
            S2 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Z2)], ['imm-i', 48]], al_cdr(Z2)),
            xa_air_h2l_emit_fresh("i64", "l.or", [[var, al_car(O1)], [var, al_car(S2)]], al_cdr(S2))
        end
    end.

%% Checked inline u8-vec little-endian word read (`u8-vec-u{16,32,56}-at`) into fixnum `dst`: bad offsets hit the
%% shared `bounds` trap and wrong receivers delegate cold to `rtn`, keeping zero calls and zero joins on the hot path.
xa_air_h2l_word_emit_u8load(VOp, IdxOp, KnownV, KnownFix, ConstK, Width, Rtn, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    HasCk = (not (ConstK =:= nil orelse ConstK =:= [])),
    Brg = case al_truthy(KnownV) of
        true -> al_cons(nil, St);
        false -> xa_air_h2l_fresh_blk(St)
    end,
    Brt = xa_air_h2l_ensure_type_trap_blk("bounds", Src, al_cdr(Brg)),
    Tblk = al_car(Brt),
    St1 = case al_truthy(KnownV) of
        true -> al_cdr(Brt);
        false -> xa_air_h2l_emit_subtag_guard(VOp, 248, al_car(Brg), Src, al_cdr(Brt))
    end,
    St2 = case (al_truthy(HasCk) orelse al_truthy(KnownFix)) of
        true -> St1;
        false -> xa_air_h2l_emit_fix_guard(IdxOp, Tblk, Src, St1)
    end,
    Uir = xa_air_h2l_word_raw_idx(IdxOp, nil, ConstK, St2),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], VOp, ['imm-i', 3]], al_cdr(Uir)),
    Cr = case al_truthy(HasCk) of
        true ->
            C1 = xa_air_h2l_emit_fresh(
                "b1",
                "l.ult",
                [['imm-i', (ConstK + (Width - 1))], [var, al_car(Lr)]],
                al_cdr(Lr)
            ),
            Brl = xa_air_h2l_fresh_blk(al_cdr(C1)),
            [al_car(Brl) | al_cons(nil, xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(C1), al_car(Brl), nil, Tblk, nil, Src), al_cdr(Brl)))];
        false -> xa_air_h2l_word_bounds_tr(al_car(Uir), al_car(Lr), Width, nil, Tblk, Src, al_cdr(Lr))
    end,
    St5 = xa_air_h2l_finish_local_trap_blk("bounds", Tblk, Src, al_cdr(al_cdr(Cr))),
    St6 = case al_truthy(KnownV) of
        true -> St5;
        false ->
            xa_air_h2l_close_trap_call(
                Rtn,
                VOp,
                IdxOp,
                Src,
                xa_air_h2l_open_blk(al_car(Brg), nil, ["cold"], St5)
            )
    end,
    St7 = xa_air_h2l_open_blk(al_car(Cr), nil, nil, St6),
    Zr = xa_air_h2l_word_u8load_raw(VOp, al_car(Uir), ConstK, Width, St7),
    Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Zr)], ['imm-i', 3]], al_cdr(Zr)),
    xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Shr)]], [["tag0", true]], al_cdr(Shr)).

%% Emit exact little-endian store of the low `width` (2, 4, or 7) bytes of `raw-op` into u8-vec `v-op` at raw index
%% `ui-op` or constant `const-k`; width 7 uses exact 4+2+1 stores so byte `off + 7` is never touched.
xa_air_h2l_word_u8set_store(VOp, UiOp, ConstK, RawOp, Width, St) ->
    HasCk = (not (ConstK =:= nil orelse ConstK =:= [])),
    case (Width =:= 2) of
        true -> T16 = xa_air_h2l_emit_fresh("i16", "l.trunc", [['imm-type', "i16"], RawOp], St),
        case al_truthy(HasCk) of
            true ->
                xa_air_h2l_emit_facts(
                    nil,
                    "l.store",
                    [['imm-type', "i16"], VOp, ['imm-i', (11 + ConstK)], [var, al_car(T16)]],
                    nil,
                    nil,
                    al_cdr(T16)
                );
            false ->
                xa_air_h2l_emit_facts(
                    nil,
                    "l.storex",
                    [['imm-type', "i16"], VOp, UiOp, ['imm-i', 1], ['imm-i', 11], [var, al_car(T16)]],
                    nil,
                    nil,
                    al_cdr(T16)
                )
        end;
        false -> case (Width =:= 4) of
            true -> T32 = xa_air_h2l_emit_fresh("i32", "l.trunc", [['imm-type', "i32"], RawOp], St),
            case al_truthy(HasCk) of
                true ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.store",
                        [['imm-type', "i32"], VOp, ['imm-i', (11 + ConstK)], [var, al_car(T32)]],
                        nil,
                        nil,
                        al_cdr(T32)
                    );
                false ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.storex",
                        [['imm-type', "i32"], VOp, UiOp, ['imm-i', 1], ['imm-i', 11], [var, al_car(T32)]],
                        nil,
                        nil,
                        al_cdr(T32)
                    )
            end;
            false -> T32_1 = xa_air_h2l_emit_fresh("i32", "l.trunc", [['imm-type', "i32"], RawOp], St),
            S1 = case al_truthy(HasCk) of
                true ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.store",
                        [['imm-type', "i32"], VOp, ['imm-i', (11 + ConstK)], [var, al_car(T32_1)]],
                        nil,
                        nil,
                        al_cdr(T32_1)
                    );
                false ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.storex",
                        [['imm-type', "i32"], VOp, UiOp, ['imm-i', 1], ['imm-i', 11], [var, al_car(T32_1)]],
                        nil,
                        nil,
                        al_cdr(T32_1)
                    )
            end,
            R32 = xa_air_h2l_emit_fresh("i64", "l.shr", [RawOp, ['imm-i', 32]], S1),
            T16_1 = xa_air_h2l_emit_fresh("i16", "l.trunc", [['imm-type', "i16"], [var, al_car(R32)]], al_cdr(R32)),
            S2 = case al_truthy(HasCk) of
                true ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.store",
                        [['imm-type', "i16"], VOp, ['imm-i', (15 + ConstK)], [var, al_car(T16_1)]],
                        nil,
                        nil,
                        al_cdr(T16_1)
                    );
                false ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.storex",
                        [['imm-type', "i16"], VOp, UiOp, ['imm-i', 1], ['imm-i', 15], [var, al_car(T16_1)]],
                        nil,
                        nil,
                        al_cdr(T16_1)
                    )
            end,
            R48 = xa_air_h2l_emit_fresh("i64", "l.shr", [RawOp, ['imm-i', 48]], S2),
            T8 = xa_air_h2l_emit_fresh("i8", "l.trunc", [['imm-type', "i8"], [var, al_car(R48)]], al_cdr(R48)),
            case al_truthy(HasCk) of
                true ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.store",
                        [['imm-type', "i8"], VOp, ['imm-i', (17 + ConstK)], [var, al_car(T8)]],
                        nil,
                        nil,
                        al_cdr(T8)
                    );
                false ->
                    xa_air_h2l_emit_facts(
                        nil,
                        "l.storex",
                        [['imm-type', "i8"], VOp, UiOp, ['imm-i', 1], ['imm-i', 17], [var, al_car(T8)]],
                        nil,
                        nil,
                        al_cdr(T8)
                    )
            end
        end
    end.

%% Inline affine FBIP u8-vec word store (`rt_fbip_u8_vec_set_u{16,32,56}`), structured for `xa-air-opt-pwf` writable-flag
%% threading: checks sandbox != 2, subtag 248 (when unproven), `rt_w1d_vec_writable`, overflow-safe bounds, and fixnum
%% value BEFORE any byte store; non-writable, sandboxed, or invalid calls delegate cold to the runtime entry.
xa_air_h2l_word_emit_u8set(Width, Args, KnownV, KnownI, KnownX, ConstK, Dst, St) ->
    V = al_nth(1, Args),
    Idx = al_nth(2, Args),
    X = al_nth(3, Args),
    HasCk = (not (ConstK =:= nil orelse ConstK =:= [])),
    Src = xa_air_h2l_st_src(St),
    Slow = xa_air_h2l_fresh_blk(St),
    Fail = al_car(Slow),
    Join = xa_air_h2l_fresh_blk(al_cdr(Slow)),
    Sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [['imm-type', "i64"], ['imm-sym', "sandbox"]],
        al_cdr(Join)
    ),
    S0 = xa_air_h2l_guard("l.ne", [[var, al_car(Sbm)], ['imm-i', 2]], Fail, Src, al_cdr(Sbm)),
    S1 = case al_truthy(KnownV) of
        true -> S0;
        false -> xa_air_h2l_emit_subtag_guard(V, 248, Fail, Src, S0)
    end,
    S3 = xa_air_h2l_word_owner_guard(V, Fail, Src, S1),
    S4 = case (al_truthy(HasCk) orelse al_truthy(KnownI)) of
        true -> S3;
        false -> xa_air_h2l_emit_fix_guard(Idx, Fail, Src, S3)
    end,
    Lenr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], V, ['imm-i', 3]], S4),
    Br = case al_truthy(HasCk) of
        true ->
            al_cons(nil, xa_air_h2l_guard(
    "l.ult",
    [['imm-i', (ConstK + (Width - 1))], [var, al_car(Lenr)]],
    Fail,
    Src,
    al_cdr(Lenr)
));
        false ->
            Iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [Idx], al_cdr(Lenr)),
            Ui = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Iw)], ['imm-i', 3]], al_cdr(Iw)),
            Sb1 = xa_air_h2l_guard("l.ule", [['imm-i', (Width - 1)], [var, al_car(Lenr)]], Fail, Src, al_cdr(Ui)),
            Lim = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Lenr)], ['imm-i', (Width - 1)]], Sb1),
            al_cons([var, al_car(Ui)], xa_air_h2l_guard("l.ult", [[var, al_car(Ui)], [var, al_car(Lim)]], Fail, Src, al_cdr(Lim)))
    end,
    S6 = case al_truthy(KnownX) of
        true -> al_cdr(Br);
        false -> xa_air_h2l_emit_fix_guard(X, Fail, Src, al_cdr(Br))
    end,
    Xw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [X], S6),
    Raw = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Xw)], ['imm-i', 3]], al_cdr(Xw)),
    S7 = xa_air_h2l_word_u8set_store(V, al_car(Br), ConstK, [var, al_car(Raw)], Width, al_cdr(Raw)),
    S8 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [xa_air_v_op_arg1(V)], Src), S7),
    S9 = xa_air_h2l_open_blk(Fail, nil, ["cold"], S8),
    Ret = xa_air_h2l_emit_fresh("val", "call.rt", Args, S9),
    S10 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [al_car(Ret)], Src), al_cdr(Ret)),
    xa_air_h2l_open_blk(al_car(Join), [[Dst, "val", nil]], nil, S10).

%% Validate offset and count bounds against vector `v`'s byte length (`l.ule` catches negatives); returns `(off-op . st)`.
% local
xa_air_h2l_u8copy_bound(V, OffOp, KnownOff, ConstOff, CntOp, Fail, Src, St) ->
    Lenr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], V, ['imm-i', 3]], St),
    case (ConstOff =:= 0) of
        true -> al_cons(nil, xa_air_h2l_guard("l.ule", [CntOp, [var, al_car(Lenr)]], Fail, Src, al_cdr(Lenr)));
        false ->
            OpSt = case (not (ConstOff =:= nil orelse ConstOff =:= [])) of
                true -> al_cons(['imm-i', ConstOff], al_cdr(Lenr));
                false ->
                    S0 = case al_truthy(KnownOff) of
                        true -> al_cdr(Lenr);
                        false -> xa_air_h2l_emit_fix_guard(OffOp, Fail, Src, al_cdr(Lenr))
                    end,
                    Ow = xa_air_h2l_emit_fresh("i64", "l.val.bits", [OffOp], S0),
                    Uo = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Ow)], ['imm-i', 3]], al_cdr(Ow)),
                    al_cons([var, al_car(Uo)], al_cdr(Uo))
            end,
            S1 = xa_air_h2l_guard("l.ule", [al_car(OpSt), [var, al_car(Lenr)]], Fail, Src, al_cdr(OpSt)),
            Rem = xa_air_h2l_emit_fresh("i64", "l.sub", [[var, al_car(Lenr)], al_car(OpSt)], S1),
            al_cons(al_car(OpSt), xa_air_h2l_guard("l.ule", [CntOp, [var, al_car(Rem)]], Fail, Src, al_cdr(Rem)))
    end.

%% Emit the non-overlapping fast copy tail of `u8-vec-copy` (`dst != src`, `cnt > 0`), jumping to `join` with `dv`.
% local
xa_air_h2l_u8copy_fast(Dv, Sv, DoOp, SoOp, CntOp, Fail, Jblk, Src, St) ->
    Db = xa_air_h2l_emit_fresh("i64", "l.val.bits", [Dv], St),
    Sb = xa_air_h2l_emit_fresh("i64", "l.val.bits", [Sv], al_cdr(Db)),
    S0 = xa_air_h2l_guard("l.ne", [[var, al_car(Db)], [var, al_car(Sb)]], Fail, Src, al_cdr(Sb)),
    Dp0 = xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Db)], ['imm-i', 11]], S0),
    Dp = case (DoOp =:= nil orelse DoOp =:= []) of
        true -> Dp0;
        false -> xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Dp0)], DoOp], al_cdr(Dp0))
    end,
    Sp0 = xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Sb)], ['imm-i', 11]], al_cdr(Dp)),
    Sp = case (SoOp =:= nil orelse SoOp =:= []) of
        true -> Sp0;
        false -> xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Sp0)], SoOp], al_cdr(Sp0))
    end,
    S1 = xa_air_h2l_emit_inst(
        xa_air_mk_inst(
            nil,
            "call.rt",
            [['imm-sym', "rt_w1f_u8_copy_fast"], [var, al_car(Dp)], [var, al_car(Sp)], CntOp],
            nil,
            Src,
            nil
        ),
        al_cdr(Sp)
    ),
    xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [xa_air_v_op_arg1(Dv)], Src), S1).

%% Branch straight to `jblk` with `dv` when runtime `cnt-op == 0`, opening the non-zero continuation block.
% local
xa_air_h2l_u8copy_nz(Dv, CntOp, Jblk, Src, St) ->
    Nz = xa_air_h2l_fresh_blk(St),
    Zr = xa_air_h2l_emit_fresh("b1", "l.eq", [CntOp, ['imm-i', 0]], al_cdr(Nz)),
    xa_air_h2l_open_blk(
        al_car(Nz),
        nil,
        nil,
        xa_air_h2l_close_blk(
            xa_air_h2l_br_term(al_car(Zr), Jblk, [xa_air_v_op_arg1(Dv)], al_car(Nz), nil, Src),
            al_cdr(Zr)
        )
    ).

%% Lower certified-affine `rt_fbip_u8_vec_copy` inline with PWF writable-flag threading, exact OOB/overlap fallback,
%% and zero-check `rt_w1f_u8_copy_fast` leaf copy on proven disjoint in-bounds spans.
xa_air_h2l_word_emit_u8copy(Args, Kd, Ks, Kdoff, Ksoff, Kcnt, Cdoff, Csoff, Ccnt, Dst, St) ->
    Dv = al_nth(1, Args),
    Doff = al_nth(2, Args),
    Sv = al_nth(3, Args),
    Soff = al_nth(4, Args),
    Cnt = al_nth(5, Args),
    Src = xa_air_h2l_st_src(St),
    Slow = xa_air_h2l_fresh_blk(St),
    Fail = al_car(Slow),
    Join = xa_air_h2l_fresh_blk(al_cdr(Slow)),
    Jblk = al_car(Join),
    Sbm = xa_air_h2l_emit_fresh(
        "i64",
        "l.tc.load",
        [['imm-type', "i64"], ['imm-sym', "sandbox"]],
        al_cdr(Join)
    ),
    S0 = xa_air_h2l_guard("l.ne", [[var, al_car(Sbm)], ['imm-i', 2]], Fail, Src, al_cdr(Sbm)),
    S1 = case al_truthy(Kd) of
        true -> S0;
        false -> xa_air_h2l_emit_subtag_guard(Dv, 248, Fail, Src, S0)
    end,
    S2 = xa_air_h2l_word_owner_guard(Dv, Fail, Src, S1),
    S3 = case al_truthy(Ks) of
        true -> S2;
        false -> xa_air_h2l_emit_subtag_guard(Sv, 248, Fail, Src, S2)
    end,
    Cr = case (not (Ccnt =:= nil orelse Ccnt =:= [])) of
        true -> al_cons(['imm-i', Ccnt], S3);
        false ->
            Cw = xa_air_h2l_emit_fresh(
                "i64",
                "l.val.bits",
                [Cnt],
                case al_truthy(Kcnt) of
                    true -> S3;
                    false -> xa_air_h2l_emit_fix_guard(Cnt, Fail, Src, S3)
                end
            ),
            Uc = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Cw)], ['imm-i', 3]], al_cdr(Cw)),
            al_cons([var, al_car(Uc)], al_cdr(Uc))
    end,
    CntOp = al_car(Cr),
    Z0P = ((Cdoff =:= 0) andalso (Csoff =:= 0)),
    S6 = case (al_truthy(Z0P) andalso (Ccnt =:= 0)) of
        true -> xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [xa_air_v_op_arg1(Dv)], Src), al_cdr(Cr));
        false -> case al_truthy(Z0P) of
            true -> S4 = case (not (Ccnt =:= nil orelse Ccnt =:= [])) of
                true -> al_cdr(Cr);
                false -> xa_air_h2l_u8copy_nz(Dv, CntOp, Jblk, Src, al_cdr(Cr))
            end,
            Cm1 = case (not (Ccnt =:= nil orelse Ccnt =:= [])) of
                true -> al_cons(['imm-i', al_wrap((Ccnt - 1))], S4);
                false ->
                    R = xa_air_h2l_emit_fresh("i64", "l.sub", [CntOp, ['imm-i', 1]], S4),
                    al_cons([var, al_car(R)], al_cdr(R))
            end,
            Dl = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], Dv, ['imm-i', 3]], al_cdr(Cm1)),
            Sl = xa_air_h2l_emit_fresh(
                "i64",
                "l.load",
                [['imm-type', "i64"], Sv, ['imm-i', 3]],
                xa_air_h2l_guard("l.ult", [al_car(Cm1), [var, al_car(Dl)]], Fail, Src, al_cdr(Dl))
            ),
            xa_air_h2l_u8copy_fast(
                Dv,
                Sv,
                nil,
                nil,
                CntOp,
                Fail,
                Jblk,
                Src,
                xa_air_h2l_guard("l.ult", [al_car(Cm1), [var, al_car(Sl)]], Fail, Src, al_cdr(Sl))
            );
            false -> Db = xa_air_h2l_u8copy_bound(Dv, Doff, Kdoff, Cdoff, CntOp, Fail, Src, al_cdr(Cr)),
            Sb = xa_air_h2l_u8copy_bound(Sv, Soff, Ksoff, Csoff, CntOp, Fail, Src, al_cdr(Db)),
            case (Ccnt =:= 0) of
                true -> xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [xa_air_v_op_arg1(Dv)], Src), al_cdr(Sb));
                false -> case (not (Ccnt =:= nil orelse Ccnt =:= [])) of
                    true -> xa_air_h2l_u8copy_fast(Dv, Sv, al_car(Db), al_car(Sb), CntOp, Fail, Jblk, Src, al_cdr(Sb));
                    false -> xa_air_h2l_u8copy_fast(
                        Dv,
                        Sv,
                        al_car(Db),
                        al_car(Sb),
                        CntOp,
                        Fail,
                        Jblk,
                        Src,
                        xa_air_h2l_u8copy_nz(Dv, CntOp, Jblk, Src, al_cdr(Sb))
                    )
                end
            end
        end
    end,
    Ret = xa_air_h2l_emit_fresh("val", "call.rt", Args, xa_air_h2l_open_blk(Fail, nil, ["cold"], S6)),
    xa_air_h2l_open_blk(
        Jblk,
        [[Dst, "val", nil]],
        nil,
        xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Ret)], Src), al_cdr(Ret))
    ).

%% True when every operand in `xs` has AIR type `"val"` in `valtbl`.
% local
xa_air_h2l_all_val_p(Xs, Valtbl) ->
    case (Xs =:= nil orelse Xs =:= []) of
        true -> true;
        false -> case (xa_air_v_op_type(al_car(Xs), Valtbl) =:= "val") of
            true -> xa_air_h2l_all_val_p(al_cdr(Xs), Valtbl);
            false -> nil
        end
    end.

%% True when `call.rt cname` is an inlinable certified-affine u8-vec mutator (`u8-vec-set-u*` or `u8-vec-copy`).
xa_air_h2l_word_u8mut_p(Cname, Args, Valtbl, Dst, St) ->
    case (not al_truthy(xa_air_h2l_st_sz_p(St))) of
        true ->
            case (not (Dst =:= nil orelse Dst =:= [])) of
                true ->
                    case (xa_air_v_op_tag(al_nth(1, Args)) =:= var) of
                        true ->
                            case al_truthy(xa_air_h2l_all_val_p(al_cdr(Args), Valtbl)) of
                                true ->
                                    (((xa_word_u8set_width(Cname) > 0) andalso (xa_list_len(Args) =:= 4)) orelse
                                        ((Cname =:= "rt_fbip_u8_vec_copy") andalso
                                            (xa_list_len(Args) =:= 6) andalso
                                            (xa_air_v_op_tag(al_nth(3, Args)) =:= var)));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Extract a non-negative constant fixnum index `<= 268435450` from AIR operand `op`, or nil.
% local
xa_air_h2l_u8_cidx(Op, Valtbl, Blocks) ->
    xa_air_h2l_const_nonneg_idx(Op, nil, xa_air_h2l_const_fixnum(Op, Valtbl, Blocks), 268435450).

%% Dispatch certified-affine `u8-vec-set-u*` and `u8-vec-copy` inline AIR-L lowering.
xa_air_h2l_word_emit_u8mut(Cname, Args, OrigArgs, Ak1, Ak2, Kmap, Valtbl, Blocks, Dst, St) ->
    W = xa_word_u8set_width(Cname),
    case (W > 0) of
        true ->
            Ck = xa_air_h2l_u8_cidx(al_nth(2, Args), Valtbl, Blocks),
            xa_air_h2l_word_emit_u8set(
                W,
                Args,
                xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "u8-vec"),
                case (not (Ck =:= nil orelse Ck =:= [])) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        xa_air_h2l_arg_fix_p(2, Ak2, OrigArgs, Args, Kmap, Valtbl, Blocks)
                end,
                xa_air_h2l_arg_fix_p(3, nil, OrigArgs, Args, Kmap, Valtbl, Blocks),
                Ck,
                Dst,
                St
            );
        false ->
            Cdo = xa_air_h2l_u8_cidx(al_nth(2, Args), Valtbl, Blocks),
            Cso = xa_air_h2l_u8_cidx(al_nth(4, Args), Valtbl, Blocks),
            Ccn = xa_air_h2l_u8_cidx(al_nth(5, Args), Valtbl, Blocks),
            xa_air_h2l_word_emit_u8copy(
                Args,
                xa_air_h2l_arg_kind_p(1, Ak1, OrigArgs, Args, Kmap, "u8-vec"),
                xa_air_h2l_arg_kind_p(3, nil, OrigArgs, Args, Kmap, "u8-vec"),
                case (not (Cdo =:= nil orelse Cdo =:= [])) of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        xa_air_h2l_arg_fix_p(2, Ak2, OrigArgs, Args, Kmap, Valtbl, Blocks)
                end,
                case (not (Cso =:= nil orelse Cso =:= [])) of
                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                    _ ->
                        xa_air_h2l_arg_fix_p(4, nil, OrigArgs, Args, Kmap, Valtbl, Blocks)
                end,
                case (not (Ccn =:= nil orelse Ccn =:= [])) of
                    AlOr_4 when AlOr_4 =/= nil, AlOr_4 =/= false -> AlOr_4;
                    _ ->
                        xa_air_h2l_arg_fix_p(5, nil, OrigArgs, Args, Kmap, Valtbl, Blocks)
                end,
                Cdo,
                Cso,
                Ccn,
                Dst,
                St
            )
    end.

%% True when parameter guard list `gs` carries at least one packed-vector guard and at least three non-nil guards total.
xa_air_l_dual_tvec_p(Gs, N, HasV) ->
    case (not (is_list(Gs) andalso Gs =/= [])) of
        true -> case al_truthy(HasV) of true -> (N >= 3); false -> nil end;
        false ->
            xa_air_l_dual_tvec_p(
                al_cdr(Gs),
                case al_null(al_car(Gs)) of
                    true -> N;
                    false -> al_wrap((N + 1))
                end,
                case HasV of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case is_list(al_car(Gs)) of
                            true ->
                                xa_set_has(al_car(Gs), " i64-vec u8-vec f64-vec i32-vec f32-vec ");
                            false -> nil
                        end
                end
            )
    end.

%% Map each definition name in `defs` to its parameter guard list `(nth 6 d)` for dual-entry proof filtering.
xa_air_l_dual_guards_map(Defs, Acc) ->
    case (Defs =:= nil orelse Defs =:= []) of
        true -> Acc;
        false ->
            xa_air_l_dual_guards_map(
                al_cdr(Defs),
                case is_list(al_nth(0, al_car(Defs))) of
                    true -> xa_sb_put(al_nth(0, al_car(Defs)), al_nth(6, al_car(Defs)), Acc);
                    false -> Acc
                end
            )
    end.

%% True when AST worklist `stk` contains a direct call to `nm` (self-recursive loops keep their single checked entry).
xa_air_l_dual_self_rec_p(Nm, Stk) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> nil;
        false -> case (not al_pairp(al_car(Stk))) of
            true -> xa_air_l_dual_self_rec_p(Nm, al_cdr(Stk));
            false -> case (is_atom(al_car(al_car(Stk))) andalso (al_str(al_car(al_car(Stk))) =:= Nm)) of
                true -> true;
                false -> xa_air_l_dual_self_rec_p(Nm, xa_append_fast(al_car(Stk), al_cdr(Stk)))
            end
        end
    end.

%% True when closed-world proof list `pf` proves at least two non-nil parameter guards in `gs` across all direct calls.
xa_air_l_dual_nproven_p(Gs, Pf, N) ->
    case (N >= 2) of
        true -> true;
        false -> case ((not (is_list(Gs) andalso Gs =/= [])) orelse (not (is_list(Pf) andalso Pf =/= []))) of
            true -> nil;
            false -> xa_air_l_dual_nproven_p(
                al_cdr(Gs),
                al_cdr(Pf),
                case ((not al_null(al_car(Gs))) andalso al_truthy(al_car(Pf))) of
                    true -> al_wrap((N + 1));
                    false -> N
                end
            )
        end
    end.

%% Closed-world result kind of runtime label `rtn`: AIR-H proven fact, else `"int"` for exact-int u64/word ops.
xa_word_u64_cw_rt_kind(Rtn) ->
    Fk = xa_air_l_cw_fact_kind(xa_air_opt_h_rt_proven_fact(Rtn)),
    case (not (Fk =:= none)) of
        true -> Fk;
        false -> case (al_truthy(xa_word_u64_canon_rt_p(Rtn)) orelse
            al_truthy(xa_str_in(
                Rtn,
                "rt_b_u64_to_i64",
                "rt_b_bytes_u64_at",
                "rt_b_bytes_i64_at",
                "rt_b_f64_to_bits",
                "rt_b_bytes_xxh64",
                "rt_b_i64_vec_ref",
                "rt_b_secret_slot_aes128_ecb_u64"
            ))) of
            true -> "int";
            false -> none
        end
    end.

%% Closure descriptor specs for all 25 u64 builtins (`xa-air-rt-bclo-table-b`).
xa_word_u64_bclo_specs() ->
    [
        ["u64", 1],
        ["u64_to_i64", 1],
        ["u64_not", 1],
        ["u64_bswap", 1],
        ["u64_add", 2],
        ["u64_sub", 2],
        ["u64_mul", 2],
        ["u64_mulhi", 2],
        ["u64_div", 2],
        ["u64_rem", 2],
        ["u64_add_carry", 2],
        ["u64_sub_borrow", 2],
        ["u64_and", 2],
        ["u64_or", 2],
        ["u64_xor", 2],
        ["u64_shl", 2],
        ["u64_shr", 2],
        ["u64_sar", 2],
        ["u64_rotl", 2],
        ["u64_rotr", 2],
        ["u64_eq", 2],
        ["u64_lt", 2],
        ["u64_le", 2],
        ["u64_gt", 2],
        ["u64_ge", 2]
    ].

%% Unary u64 runtime labels (`u64`, `u64->i64`, `u64-not`, `u64-bswap`).
xa_word_u64_rt1_p(Rtn) ->
    xa_str_in(Rtn, "rt_b_u64", "rt_b_u64_to_i64", "rt_b_u64_not", "rt_b_u64_bswap").

%% Binary u64 runtime labels (arithmetic, mulhi, div/rem, carry/borrow, bitwise, shifts, rotates, compares).
xa_word_u64_rt2_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_u64_add",
        "rt_b_u64_sub",
        "rt_b_u64_mul",
        "rt_b_u64_mulhi",
        "rt_b_u64_div",
        "rt_b_u64_rem",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_and",
        "rt_b_u64_or",
        "rt_b_u64_xor",
        "rt_b_u64_shl",
        "rt_b_u64_shr",
        "rt_b_u64_sar",
        "rt_b_u64_rotl",
        "rt_b_u64_rotr",
        "rt_b_u64_eq",
        "rt_b_u64_lt",
        "rt_b_u64_le",
        "rt_b_u64_gt",
        "rt_b_u64_ge"
    ).

%% True for any u64 runtime builtin label (unary or binary).
xa_word_u64_rt_p(Rtn) ->
    case xa_word_u64_rt1_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            xa_word_u64_rt2_p(Rtn)
    end.

%% True for u64 runtime labels that produce a canonical unsigned 64-bit exact integer in `[0, 2^64 - 1]`.
xa_word_u64_canon_rt_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_u64",
        "rt_b_u64_not",
        "rt_b_u64_bswap",
        "rt_b_u64_add",
        "rt_b_u64_sub",
        "rt_b_u64_mul",
        "rt_b_u64_mulhi",
        "rt_b_u64_div",
        "rt_b_u64_rem",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_and",
        "rt_b_u64_or",
        "rt_b_u64_xor",
        "rt_b_u64_shl",
        "rt_b_u64_shr",
        "rt_b_u64_sar",
        "rt_b_u64_rotl",
        "rt_b_u64_rotr"
    ).

%% AIR-L binary ALU opcode for a u64 runtime label, or nil.
xa_word_u64_bin_lop(Rtn) ->
    case (Rtn =:= "rt_b_u64_add") of
        true -> "l.add";
        false -> case (Rtn =:= "rt_b_u64_sub") of
            true -> "l.sub";
            false -> case (Rtn =:= "rt_b_u64_mul") of
                true -> "l.mul";
                false -> case (Rtn =:= "rt_b_u64_mulhi") of
                    true -> "l.umulh";
                    false -> case (Rtn =:= "rt_b_u64_and") of
                        true -> "l.and";
                        false -> case (Rtn =:= "rt_b_u64_or") of
                            true -> "l.or";
                            false -> case (Rtn =:= "rt_b_u64_xor") of
                                true -> "l.xor";
                                false -> case (Rtn =:= "rt_b_u64_shl") of
                                    true -> "l.shl";
                                    false -> case (Rtn =:= "rt_b_u64_shr") of
                                        true -> "l.shr";
                                        false -> case (Rtn =:= "rt_b_u64_sar") of
                                            true -> "l.sar";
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
    end.

%% AIR-L unsigned comparison opcode for a u64 compare runtime label, or nil.
xa_word_u64_cmp_lop(Rtn) ->
    case (Rtn =:= "rt_b_u64_eq") of
        true -> "l.eq";
        false -> case (Rtn =:= "rt_b_u64_lt") of
            true -> "l.ult";
            false -> case (Rtn =:= "rt_b_u64_le") of
                true -> "l.ule";
                false -> case (Rtn =:= "rt_b_u64_gt") of
                    true -> "l.ugt";
                    false -> case (Rtn =:= "rt_b_u64_ge") of
                        true -> "l.uge";
                        false -> nil
                    end
                end
            end
        end
    end.

%% Wrap any exact integer `n` into signed two's-complement 64-bit `[-2^63, 2^63 - 1]` for AIR-L `imm-i`.
xa_word_u64_norm_i64(N) ->
    U = al_mod(N, 18446744073709551616),
    case (U >= 9223372036854775808) of
        true -> (U - 18446744073709551616);
        false -> U
    end.

%% Extract a compile-time 64-bit signed integer `(t . i64)` from an AIR-H operand (`imm-i`, or `h.const` of
%% `imm-i` / interned `bigint` datum in `dkmap`), or nil.
xa_word_u64_const_i64(Opnd, Valtbl, Blocks, Dkmap) ->
    Tg = xa_air_v_op_tag(Opnd),
    case (Tg =:= 'imm-i') of
        true -> N = xa_air_v_op_arg1(Opnd),
        case (is_number(N) andalso al_null(is_float(N))) of
            true -> al_cons(true, xa_word_u64_norm_i64(N));
            false -> nil
        end;
        false -> case (Tg =:= var) of
            true -> Ve = xa_air_v_val_entry(xa_air_v_op_arg1(Opnd), Valtbl),
            case ((Ve =:= nil orelse Ve =:= []) orelse
                (not (al_str(al_nth(5, Ve)) =:= "h.const")) orelse
                (not is_number(al_nth(3, Ve))) orelse
                (not is_number(al_nth(4, Ve))) orelse
                (al_nth(3, Ve) < 0) orelse
                (al_nth(4, Ve) < 0)) of
                true -> nil;
                false ->
                    Dins = xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(Blocks, al_nth(3, Ve))), al_nth(4, Ve)),
                    Iargs = xa_air_inst_args(Dins),
                    A0 = case (is_list(Iargs) andalso Iargs =/= []) of
                        true -> al_car(Iargs);
                        false -> nil
                    end,
                    Atg = xa_air_v_op_tag(A0),
                    case (Atg =:= 'imm-i') of
                        true -> N_1 = xa_air_v_op_arg1(A0),
                        case (is_number(N_1) andalso al_null(is_float(N_1))) of
                            true -> al_cons(true, xa_word_u64_norm_i64(N_1));
                            false -> nil
                        end;
                        false -> case (Atg =:= 'imm-data') of
                            true -> V = xa_sb_get_val(("$i:" ++ al_str(xa_air_v_op_arg1(A0))), Dkmap),
                            case (is_number(V) andalso al_null(is_float(V))) of
                                true -> al_cons(true, V);
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
            end;
            false -> nil
        end
    end.

%% Classify a compile-time constant operand in canonical unsigned `[0, 2^64 - 1]`: `'fix` (`< 2^60`), `'big`
%% (`2^60 <= v < 2^64`), or nil for negative/wider/non-constant operands.
xa_word_u64_const_canon(Opnd, Valtbl, Blocks, Dkmap) ->
    Tg = xa_air_v_op_tag(Opnd),
    case (Tg =:= 'imm-i') of
        true -> N = xa_air_v_op_arg1(Opnd),
        case (is_number(N) andalso al_null(is_float(N)) andalso (N >= 0) andalso (N < 1152921504606846976)) of
            true -> fix;
            false -> nil
        end;
        false -> case (Tg =:= var) of
            true -> Ve = xa_air_v_val_entry(xa_air_v_op_arg1(Opnd), Valtbl),
            case ((Ve =:= nil orelse Ve =:= []) orelse
                (not (al_str(al_nth(5, Ve)) =:= "h.const")) orelse
                (not is_number(al_nth(3, Ve))) orelse
                (not is_number(al_nth(4, Ve))) orelse
                (al_nth(3, Ve) < 0) orelse
                (al_nth(4, Ve) < 0)) of
                true -> nil;
                false ->
                    Dins = xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(Blocks, al_nth(3, Ve))), al_nth(4, Ve)),
                    Iargs = xa_air_inst_args(Dins),
                    A0 = case (is_list(Iargs) andalso Iargs =/= []) of
                        true -> al_car(Iargs);
                        false -> nil
                    end,
                    Atg = xa_air_v_op_tag(A0),
                    case (Atg =:= 'imm-i') of
                        true -> N_1 = xa_air_v_op_arg1(A0),
                        case (is_number(N_1) andalso
                            al_null(is_float(N_1)) andalso
                            (N_1 >= 0) andalso
                            (N_1 < 1152921504606846976)) of
                            true -> fix;
                            false -> nil
                        end;
                        false -> case (Atg =:= 'imm-data') of
                            true -> case al_truthy(xa_sb_has_p(("$u:" ++ al_str(xa_air_v_op_arg1(A0))), Dkmap)) of
                                true -> big;
                                false -> nil
                            end;
                            false -> nil
                        end
                    end
            end;
            false -> nil
        end
    end.

%% Record raw `i64` SSA vreg `rvar` in `u64-unbox-map` under `dst`: bare string for canonical `[0, 2^64 - 1]`
%% producers (`signed-p` = nil), `(rvar . 'fix)` for fixnum-safe `[0, 2^60 - 1]` producers (both canonical unsigned
%% and signed fixnum), or `(rvar . 'signed)` for signed `[-2^63, 2^63 - 1]` producers (`u64->i64`, `bytes-i64-at`,
%% `i64-vec-ref`). An unboxed consumer may skip only the domain checks guaranteed by its kind.
xa_word_u64_put_map(Dst, Rvar, SignedP, St) ->
    Ent = case (SignedP =:= fix) of
        true -> al_cons(Rvar, fix);
        false -> case al_truthy(SignedP) of
            true -> al_cons(Rvar, signed);
            false -> Rvar
        end
    end,
    xa_air_h2l_st_set_u64map(St, xa_sb_put(Dst, Ent, xa_air_h2l_st_u64map(St))).

%% Look up an already-live raw `i64` SSA vreg for `val` operand `x-op` in `u64-unbox-map` (any domain kind), else nil.
xa_word_u64_lookup(XOp, St) ->
    case (xa_air_v_op_tag(XOp) =:= var) of
        true ->
            E = xa_sb_get_val(xa_air_v_op_arg1(XOp), xa_air_h2l_st_u64map(St)),
            case is_list(E) of
                true -> E;
                false -> case (is_list(E) andalso E =/= []) of
                    true -> al_car(E);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Look up a canonical `[0, 2^64 - 1]` raw `i64` vreg for `x-op` (for range-checked unsigned consumers like `bits->f64`).
xa_word_u64_lookup_canon(XOp, St) ->
    case (xa_air_v_op_tag(XOp) =:= var) of
        true ->
            E = xa_sb_get_val(xa_air_v_op_arg1(XOp), xa_air_h2l_st_u64map(St)),
            case is_list(E) of
                true -> E;
                false -> case ((is_list(E) andalso E =/= []) andalso (al_cdr(E) =:= fix)) of
                    true -> al_car(E);
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Look up a signed `[-2^63, 2^63 - 1]` raw `i64` vreg for `x-op` (for range-checked signed consumers like `i64-vec-set`).
xa_word_u64_lookup_signed(XOp, St) ->
    case (xa_air_v_op_tag(XOp) =:= var) of
        true ->
            E = xa_sb_get_val(xa_air_v_op_arg1(XOp), xa_air_h2l_st_u64map(St)),
            case (is_list(E) andalso E =/= []) of
                true -> al_car(E);
                false -> nil
            end;
        false -> nil
    end.

%% True when `x-op` is recorded in `u64-unbox-map` as provably inside fixnum-safe `[0, 2^60 - 1]`.
xa_word_u64_lookup_fix_p(XOp, St) ->
    case (xa_air_v_op_tag(XOp) =:= var) of
        true ->
            E = xa_sb_get_val(xa_air_v_op_arg1(XOp), xa_air_h2l_st_u64map(St)),
            ((is_list(E) andalso E =/= []) andalso (al_cdr(E) =:= fix));
        false -> nil
    end.

%% True when `blocks[b..nb-1]` contains at least one `call.rt` to a `u64` runtime builtin.
xa_word_u64_has_call_blks(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_word_u64_has_call_insts(
            xa_air_blk_insts(al_at(Blocks, B)),
            0,
            al_len(xa_air_blk_insts(al_at(Blocks, B)))
        )) of
            true -> true;
            false -> xa_word_u64_has_call_blks(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% True when `insts[i..n-1]` contains a `call.rt` to a `u64` runtime builtin.
xa_word_u64_has_call_insts(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case ((Op =:= "call.rt") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                al_truthy(xa_word_u64_rt_p(al_str(xa_air_v_op_arg1(al_car(Args)))))) of
                true -> true;
                false -> xa_word_u64_has_call_insts(Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when `blocks[b..nb-1]` contains a `call.rt` to a `u64` builtin or an unboxable 64-bit consumer builtin.
% local
xa_word_u64_has_cons_blks(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(xa_word_u64_has_cons_insts(
            xa_air_blk_insts(al_at(Blocks, B)),
            0,
            al_len(xa_air_blk_insts(al_at(Blocks, B)))
        )) of
            true -> true;
            false -> xa_word_u64_has_cons_blks(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% True when `insts[i..n-1]` contains a `call.rt` to a `u64` builtin or an unboxable 64-bit consumer builtin.
% local
xa_word_u64_has_cons_insts(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case ((Op =:= "call.rt") andalso
                (is_list(Args) andalso Args =/= []) andalso
                (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
                al_truthy(begin
                    Cn = al_str(xa_air_v_op_arg1(al_car(Args))),
                    case xa_word_u64_rt_p(Cn) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_word_rt_bitop_p(Cn) of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    ((Cn =:= "rt_fbip_i64_vec_set") orelse
                                        (Cn =:= "rt_fbip_strbuf_push_u64") orelse
                                        (Cn =:= "rt_b_bits_to_f64"))
                            end
                    end
                end)) of
                true -> true;
                false -> xa_word_u64_has_cons_insts(Insts, al_wrap((I + 1)), N)
            end
    end.

%% True when `fn`'s blocks are free of handlers, regions, `h.case` and `wproof` attributes so peeling is sound.
xa_word_u64_peel_clean_blks(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> true;
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            case (al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler")) orelse
                (not al_truthy(xa_word_u64_peel_clean_insts(Insts, 0, al_len(Insts))))) of
                true -> nil;
                false -> xa_word_u64_peel_clean_blks(Blocks, al_wrap((B + 1)), Nb)
            end
    end.

%% True when `insts[i..n-1]` contains no catch/arena/case ops or instruction-level `blk-ref`s.
xa_word_u64_peel_clean_insts(Insts, I, N) ->
    case (I >= N) of
        true -> true;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case ((Op =:= "h.arena.enter") orelse
                (Op =:= "h.arena.exit") orelse
                (Op =:= "h.catch.enter") orelse
                (Op =:= "h.catch.exit") orelse
                (Op =:= "h.case") orelse
                (not al_null(xa_air_v_get_attr(xa_air_inst_attrs(Ins), "wproof"))) orelse
                (al_len(xa_air_h2l_mark_inst_blkrefs(Args, #{})) > 0)) of
                true -> nil;
                false -> xa_word_u64_peel_clean_insts(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Collect all incoming edge argument lists to `target` from terminators of `blocks[b..nb-1]`.
xa_word_u64_peel_edges(Blocks, B, Nb, Target, Acc) ->
    case (B >= Nb) of
        true -> Acc;
        false ->
            Term = xa_air_blk_term(al_at(Blocks, B)),
            xa_word_u64_peel_edges(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Target,
                case (Term =:= nil orelse Term =:= []) of
                    true -> Acc;
                    false -> xa_word_u64_peel_term_edges(xa_air_term_args(Term), Target, Acc)
                end
            )
    end.

%% Collect `blk-ref` argument lists targeting `target` inside a terminator operand list.
xa_word_u64_peel_term_edges(Ops, Target, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> Acc;
        false ->
            O = al_car(Ops),
            case ((is_list(O) andalso O =/= []) andalso
                (al_car(O) =:= 'blk-ref') andalso
                (al_nth(1, O) =:= Target)) of
                true -> xa_word_u64_peel_term_edges(al_cdr(Ops), Target, al_cons(al_nth(2, O), Acc));
                false -> case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'sw-arm')) of
                    true -> xa_word_u64_peel_term_edges(al_cons(al_nth(2, O), al_cdr(Ops)), Target, Acc);
                    false -> xa_word_u64_peel_term_edges(al_cdr(Ops), Target, Acc)
                end
            end
    end.

%% True when `vname` is defined by a canonical `u64` producer call in `blocks`.
xa_word_u64_peel_prod_p(Vname, Valtbl, Blocks) ->
    Ve = xa_air_v_val_entry(Vname, Valtbl),
    case ((Ve =:= nil orelse Ve =:= []) orelse
        (not is_number(al_nth(3, Ve))) orelse
        (not is_number(al_nth(4, Ve))) orelse
        (al_nth(3, Ve) < 0) orelse
        (al_nth(4, Ve) < 0)) of
        true -> nil;
        false ->
            Ins = xa_air_v_inst_at(xa_air_blk_insts(xa_air_v_blk_at(Blocks, al_nth(3, Ve))), al_nth(4, Ve)),
            Op = al_str(xa_air_inst_op(Ins)),
            Args = xa_air_inst_args(Ins),
            case (Op =:= "call.rt") of
                true ->
                    case (is_list(Args) andalso Args =/= []) of
                        true ->
                            case (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') of
                                true ->
                                    case xa_word_u64_canon_rt_p(al_str(xa_air_v_op_arg1(al_car(Args)))) of
                                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                                        _ ->
                                            (al_str(xa_air_v_op_arg1(al_car(Args))) =:= "rt_b_bytes_u64_at")
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% True when parameter `j` (`pnm`) receives only canonical u64 producers/constants/self across all back-edges `edges`,
%% with at least one real `u64` producer edge.
xa_word_u64_peel_param_ok(Edges, J, Pnm, Valtbl, Blocks, Dkmap, SawProd) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> SawProd;
        false ->
            Args = al_car(Edges),
            A = case (J < xa_list_len(Args)) of
                true -> al_nth(J, Args);
                false -> nil
            end,
            Tg = xa_air_v_op_tag(A),
            case (A =:= nil orelse A =:= []) of
                true -> nil;
                false -> case (not al_null(xa_word_u64_const_canon(A, Valtbl, Blocks, Dkmap))) of
                    true -> xa_word_u64_peel_param_ok(al_cdr(Edges), J, Pnm, Valtbl, Blocks, Dkmap, SawProd);
                    false -> case ((Tg =:= var) andalso (xa_air_v_op_arg1(A) =:= Pnm)) of
                        true -> xa_word_u64_peel_param_ok(al_cdr(Edges), J, Pnm, Valtbl, Blocks, Dkmap, SawProd);
                        false -> case ((Tg =:= var) andalso al_truthy(xa_word_u64_peel_prod_p(xa_air_v_op_arg1(A), Valtbl, Blocks))) of
                            true -> xa_word_u64_peel_param_ok(al_cdr(Edges), J, Pnm, Valtbl, Blocks, Dkmap, true);
                            false -> nil
                        end
                    end
                end
            end
    end.

%% True when parameter `j` (`pnm`) of `b1` needs entry-iteration peeling because `entry-args[j]` from a preheader
%% block 0 is neither a canonical `u64` constant nor a canonical `u64` producer (otherwise Pass B already unboxes it).
% local
xa_word_u64_peel_entry_needs_p(EntryArgs, J, Valtbl, Blocks, Dkmap) ->
    case (EntryArgs =:= nil orelse EntryArgs =:= []) of
        true -> true;
        false ->
            A = case (J < xa_list_len(EntryArgs)) of
                true -> al_nth(J, EntryArgs);
                false -> nil
            end,
            Tg = xa_air_v_op_tag(A),
            ((not (A =:= nil orelse A =:= [])) andalso
                al_null(xa_word_u64_const_canon(A, Valtbl, Blocks, Dkmap)) andalso
                (not ((Tg =:= var) andalso al_truthy(xa_word_u64_peel_prod_p(xa_air_v_op_arg1(A), Valtbl, Blocks)))))
    end.

%% True when at least one `val` parameter of the loop header satisfies `xa-word-u64-peel-param-ok` and needs peeling.
xa_word_u64_peel_any_param(Ps, J, Edges, EntryArgs, Valtbl, Blocks, Dkmap) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> nil;
        false ->
            P = al_car(Ps),
            case ((al_str(al_nth(1, P)) =:= "val") andalso
                al_truthy(xa_word_u64_peel_param_ok(Edges, J, al_nth(0, P), Valtbl, Blocks, Dkmap, nil)) andalso
                al_truthy(xa_word_u64_peel_entry_needs_p(EntryArgs, J, Valtbl, Blocks, Dkmap))) of
                true -> true;
                false -> xa_word_u64_peel_any_param(al_cdr(Ps), al_wrap((J + 1)), Edges, EntryArgs, Valtbl, Blocks, Dkmap)
            end
    end.

%% Pick a collision-free clone suffix `_u<k>` disjoint from all names in `valtbl` and `blkidx`.
xa_word_u64_peel_sfx(K, Valtbl, Blkidx) ->
    S = ("_u" ++ al_str(K)),
    case (al_truthy(xa_word_u64_peel_sfx_free_p(maps:keys(Valtbl), S)) andalso
        al_truthy(xa_word_u64_peel_sfx_free_p(maps:keys(Blkidx), S))) of
        true -> S;
        false -> xa_word_u64_peel_sfx(al_wrap((K + 1)), Valtbl, Blkidx)
    end.

%% True when no string in `ks` ends with suffix `s`.
xa_word_u64_peel_sfx_free_p(Ks, S) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> true;
        false -> case al_truthy(begin
            K = al_car(Ks),
            Ls = al_len(S),
            case is_list(K) of
                true ->
                    case (al_len(K) >= Ls) of
                        true ->
                            string_eq_at(K, al_wrap((al_len(K) - Ls)), S);
                        false -> nil
                    end;
                false -> nil
            end
        end) of
            true -> nil;
            false -> xa_word_u64_peel_sfx_free_p(al_cdr(Ks), S)
        end
    end.

%% Build `(bmap . vmap)` renaming every block name, block parameter and instruction destination in `blocks[b..nb-1]`.
xa_word_u64_peel_maps(Blocks, B, Nb, Sfx, Bmap, Vmap) ->
    case (B >= Nb) of
        true -> al_cons(Bmap, Vmap);
        false ->
            Blk = al_at(Blocks, B),
            Bn = xa_air_blk_name(Blk),
            Bm1 = xa_sb_put(Bn, (Bn ++ Sfx), Bmap),
            Vm1 = xa_word_u64_peel_add_ps(xa_air_blk_params(Blk), Sfx, Vmap),
            Insts = xa_air_blk_insts(Blk),
            Vm2 = xa_word_u64_peel_add_is(Insts, 0, al_len(Insts), Sfx, Vm1),
            xa_word_u64_peel_maps(Blocks, al_wrap((B + 1)), Nb, Sfx, Bm1, Vm2)
    end.

%% Add renamed block parameters to `vmap`.
xa_word_u64_peel_add_ps(Ps, Sfx, Vmap) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Vmap;
        false ->
            xa_word_u64_peel_add_ps(
                al_cdr(Ps),
                Sfx,
                xa_sb_put(al_nth(0, al_car(Ps)), (al_nth(0, al_car(Ps)) ++ Sfx), Vmap)
            )
    end.

%% Add renamed instruction destinations in `insts[i..n-1]` to `vmap`.
xa_word_u64_peel_add_is(Insts, I, N, Sfx, Vmap) ->
    case (I >= N) of
        true -> Vmap;
        false ->
            xa_word_u64_peel_add_is(
                Insts,
                al_wrap((I + 1)),
                N,
                Sfx,
                xa_word_u64_peel_add_ps(xa_air_inst_dsts(al_at(Insts, I)), Sfx, Vmap)
            )
    end.

%% Rename peer references inside fact list `fs` through `vmap` (dropping any peer fact whose peer is absent).
xa_word_u64_peel_facts(Fs, Vmap, Acc) ->
    case (Fs =:= nil orelse Fs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            F = al_car(Fs),
            case (not al_truthy(xa_air_fact_peer_p(F))) of
                true -> xa_word_u64_peel_facts(al_cdr(Fs), Vmap, al_cons(F, Acc));
                false -> case (al_car(F) =:= "len-of") of
                    true -> Nv = xa_sb_get_val(al_nth(1, F), Vmap),
                    xa_word_u64_peel_facts(
                        al_cdr(Fs),
                        Vmap,
                        case (Nv =:= nil orelse Nv =:= []) of
                            true -> Acc;
                            false -> al_cons(["len-of", Nv], Acc)
                        end
                    );
                    false -> xa_word_u64_peel_facts(al_cdr(Fs), Vmap, Acc)
                end
            end
    end.

%% Rename a flat operand list (no nested `blk-ref`/`sw-arm`, e.g., `blk-ref` argument list) through `vmap`.
xa_word_u64_peel_vops(Ops, Vmap, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            O = al_car(Ops),
            xa_word_u64_peel_vops(
                al_cdr(Ops),
                Vmap,
                al_cons(case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= var)) of
                    true ->
                        Nv = xa_sb_get_val(al_nth(1, O), Vmap),
                        case (Nv =:= nil orelse Nv =:= []) of
                            true -> O;
                            false -> [var, Nv]
                        end;
                    false -> O
                end, Acc)
            )
    end.

%% Rename one `blk-ref` operand through `bmap`/`vmap` (`full-p` = clone; nil = redirect `e-name` only).
xa_word_u64_peel_bref(O, Bmap, Vmap, EName, FullP) ->
    Tn = al_nth(1, O),
    Nt = case (al_truthy(FullP) orelse (Tn =:= EName)) of
        true -> xa_sb_get_val(Tn, Bmap);
        false -> Tn
    end,
    Na = case al_truthy(FullP) of
        true -> xa_word_u64_peel_vops(al_nth(2, O), Vmap, nil);
        false -> al_nth(2, O)
    end,
    [
        'blk-ref',
        case (Nt =:= nil orelse Nt =:= []) of
            true -> Tn;
            false -> Nt
        end,
        Na
    ].

%% Rename operand list `ops` through `bmap` and `vmap` (`full-p` = clone; nil = redirect `e-name` only).
xa_word_u64_peel_ops(Ops, Bmap, Vmap, EName, FullP, Acc) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> lists:reverse(Acc);
        false ->
            O = al_car(Ops),
            case (al_truthy(FullP) andalso (is_list(O) andalso O =/= []) andalso (al_car(O) =:= var)) of
                true -> Nv = xa_sb_get_val(al_nth(1, O), Vmap),
                xa_word_u64_peel_ops(
                    al_cdr(Ops),
                    Bmap,
                    Vmap,
                    EName,
                    FullP,
                    al_cons(case (Nv =:= nil orelse Nv =:= []) of
                        true -> O;
                        false -> [var, Nv]
                    end, Acc)
                );
                false -> case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'blk-ref')) of
                    true -> xa_word_u64_peel_ops(
                        al_cdr(Ops),
                        Bmap,
                        Vmap,
                        EName,
                        FullP,
                        al_cons(xa_word_u64_peel_bref(O, Bmap, Vmap, EName, FullP), Acc)
                    );
                    false -> case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'sw-arm')) of
                        true -> xa_word_u64_peel_ops(
                            al_cdr(Ops),
                            Bmap,
                            Vmap,
                            EName,
                            FullP,
                            al_cons(['sw-arm', al_nth(1, O), xa_word_u64_peel_bref(al_nth(2, O), Bmap, Vmap, EName, FullP)], Acc)
                        );
                        false -> xa_word_u64_peel_ops(al_cdr(Ops), Bmap, Vmap, EName, FullP, al_cons(O, Acc))
                    end
                end
            end
    end.

%% Clone block parameter list `ps` through `vmap`.
xa_word_u64_peel_ps(Ps, Vmap, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Nv = xa_sb_get_val(al_nth(0, P), Vmap),
            xa_word_u64_peel_ps(
                al_cdr(Ps),
                Vmap,
                al_cons([
                    case (Nv =:= nil orelse Nv =:= []) of
                        true -> al_nth(0, P);
                        false -> Nv
                    end,
                    al_nth(1, P),
                    xa_word_u64_peel_facts(al_nth(2, P), Vmap, nil)
                ], Acc)
            )
    end.

%% Clone instruction vector `insts[i..n-1]` through `bmap` and `vmap`, returning an instruction list.
xa_word_u64_peel_is(Insts, I, N, Bmap, Vmap, Acc) ->
    case (I >= N) of
        true -> lists:reverse(Acc);
        false ->
            Ins = al_at(Insts, I),
            Nds = xa_word_u64_peel_ds(xa_air_inst_dsts(Ins), Vmap, nil),
            Nargs = xa_word_u64_peel_ops(xa_air_inst_args(Ins), Bmap, Vmap, "", true, nil),
            Nfs = xa_word_u64_peel_facts(xa_air_inst_facts(Ins), Vmap, nil),
            xa_word_u64_peel_is(
                Insts,
                al_wrap((I + 1)),
                N,
                Bmap,
                Vmap,
                al_cons(xa_air_mk_inst(Nds, xa_air_inst_op(Ins), Nargs, Nfs, xa_air_inst_src(Ins), xa_air_inst_attrs(Ins)), Acc)
            )
    end.

%% Clone instruction destination list `ds` through `vmap`.
xa_word_u64_peel_ds(Ds, Vmap, Acc) ->
    case (Ds =:= nil orelse Ds =:= []) of
        true -> lists:reverse(Acc);
        false ->
            D = al_car(Ds),
            Nv = xa_sb_get_val(al_nth(0, D), Vmap),
            xa_word_u64_peel_ds(
                al_cdr(Ds),
                Vmap,
                al_cons([
                    case (Nv =:= nil orelse Nv =:= []) of
                        true -> al_nth(0, D);
                        false -> Nv
                    end,
                    al_nth(1, D)
                ], Acc)
            )
    end.

%% Rewrite blocks `b..nb-1` for iteration 0 (redirecting `e-name` edges to cloned loop header), returning raw block list.
xa_word_u64_peel_orig(Blocks, B, Nb, Bmap, EName, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            Tm = xa_air_blk_term(Blk),
            Ntm = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false ->
                    xa_air_mk_term(
                        xa_air_term_op(Tm),
                        xa_word_u64_peel_ops(xa_air_term_args(Tm), Bmap, #{}, EName, nil, nil),
                        xa_air_term_src(Tm),
                        xa_air_term_attrs(Tm)
                    )
            end,
            Ats = case (xa_air_blk_name(Blk) =:= EName) of
                true -> xa_air_opt_loop_no_lh(xa_air_blk_attrs(Blk), nil);
                false -> xa_air_blk_attrs(Blk)
            end,
            xa_word_u64_peel_orig(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Bmap,
                EName,
                al_cons([
                    xa_air_blk_name(Blk),
                    xa_air_blk_params(Blk),
                    xa_air_w13b_vec_to_list(xa_air_blk_insts(Blk), 0, al_len(xa_air_blk_insts(Blk)), nil),
                    Ntm,
                    Ats
                ], Acc)
            )
    end.

%% Clone blocks `b..nb-1` into the raw-u64 hot loop body.
xa_word_u64_peel_clone(Blocks, B, Nb, Bmap, Vmap, Acc) ->
    case (B >= Nb) of
        true -> lists:reverse(Acc);
        false ->
            Blk = al_at(Blocks, B),
            Bn = xa_sb_get_val(xa_air_blk_name(Blk), Bmap),
            Ps = xa_word_u64_peel_ps(xa_air_blk_params(Blk), Vmap, nil),
            Is = xa_word_u64_peel_is(xa_air_blk_insts(Blk), 0, al_len(xa_air_blk_insts(Blk)), Bmap, Vmap, nil),
            Tm = xa_air_blk_term(Blk),
            Ntm = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false ->
                    xa_air_mk_term(
                        xa_air_term_op(Tm),
                        xa_word_u64_peel_ops(xa_air_term_args(Tm), Bmap, Vmap, "", true, nil),
                        xa_air_term_src(Tm),
                        xa_air_term_attrs(Tm)
                    )
            end,
            xa_word_u64_peel_clone(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Bmap,
                Vmap,
                al_cons([Bn, Ps, Is, Ntm, xa_air_blk_attrs(Blk)], Acc)
            )
    end.

%% Extract `(b1-name . entry-args)` when block 0 is a straight-line preheader unconditionally jumping to block 1.
% local
xa_word_u64_peel_pre0_args(Blocks, Nb) ->
    case (Nb < 2) of
        true -> nil;
        false ->
            B0 = al_at(Blocks, 0),
            Tm0 = xa_air_blk_term(B0),
            Ta = case ((not (Tm0 =:= nil orelse Tm0 =:= [])) andalso
                (al_str(xa_air_term_op(Tm0)) =:= "jump") andalso
                al_null(xa_air_term_attrs(Tm0))) of
                true -> xa_air_term_args(Tm0);
                false -> nil
            end,
            case ((is_list(Ta) andalso Ta =/= []) andalso
                al_null(al_cdr(Ta)) andalso
                (xa_air_v_op_tag(al_car(Ta)) =:= 'blk-ref') andalso
                (xa_air_v_op_arg1(al_car(Ta)) =:= xa_air_blk_name(al_at(Blocks, 1))) andalso
                al_pairp(xa_air_v_op_arg2(al_car(Ta))) andalso
                (xa_list_len(xa_air_v_op_arg2(al_car(Ta))) =:= xa_list_len(xa_air_blk_params(al_at(Blocks, 1))))) of
                true -> xa_air_v_op_arg2(al_car(Ta));
                false -> nil
            end
    end.

%% Peel 1 entry iteration of a small (`<= 16` loop blocks) self-tail-recursive loop at block 0 (or at block 1 behind a
%% straight-line entry preheader such as `ptwc_pre0`) carrying at least one canonical `u64` accumulator, turning the
%% first iteration into a 1-time validation preheader and the cloned header into a non-entry `loop-header` whose `u64`
%% parameters unbox completely into raw `i64` GPRs.
xa_word_u64_peel_entry(Fn, Dkmap) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    case ((Nb < 1) orelse
        (Nb > 17) orelse
        (not al_truthy(xa_word_u64_has_call_blks(Blocks, 0, Nb))) orelse
        (not al_truthy(xa_word_u64_peel_clean_blks(Blocks, 0, Nb)))) of
        true -> Fn;
        false ->
            B0 = al_at(Blocks, 0),
            E0Edges = xa_word_u64_peel_edges(Blocks, 0, Nb, xa_air_blk_name(B0), nil),
            EntryArgs = case (E0Edges =:= nil orelse E0Edges =:= []) of
                true -> xa_word_u64_peel_pre0_args(Blocks, Nb);
                false -> nil
            end,
            UseB1 = (not (EntryArgs =:= nil orelse EntryArgs =:= [])),
            Hbid = case al_truthy(UseB1) of
                true -> 1;
                false -> 0
            end,
            case (al_wrap((Nb - Hbid)) > 16) of
                true -> Fn;
                false ->
                    Hb = al_at(Blocks, Hbid),
                    EName = xa_air_blk_name(Hb),
                    Ps0 = xa_air_blk_params(Hb),
                    Edges = case al_truthy(UseB1) of
                        true -> xa_word_u64_peel_edges(Blocks, 1, Nb, EName, nil);
                        false -> E0Edges
                    end,
                    case ((Ps0 =:= nil orelse Ps0 =:= []) orelse
                        (Edges =:= nil orelse Edges =:= []) orelse
                        (not al_truthy(xa_word_u64_peel_any_param(Ps0, 0, Edges, EntryArgs, xa_air_fn_valtbl(Fn), Blocks, Dkmap)))) of
                        true -> Fn;
                        false ->
                            Sfx = xa_word_u64_peel_sfx(0, xa_air_fn_valtbl(Fn), xa_air_fn_blkidx(Fn)),
                            Maps = xa_word_u64_peel_maps(Blocks, Hbid, Nb, Sfx, #{}, #{}),
                            Orig0 = xa_word_u64_peel_orig(Blocks, Hbid, Nb, al_car(Maps), EName, nil),
                            Orig = case al_truthy(UseB1) of
                                true ->
                                    al_cons([
    xa_air_blk_name(B0),
    xa_air_blk_params(B0),
    xa_air_w13b_vec_to_list(xa_air_blk_insts(B0), 0, al_len(xa_air_blk_insts(B0)), nil),
    xa_air_blk_term(B0),
    xa_air_blk_attrs(B0)
], Orig0);
                                false -> Orig0
                            end,
                            Raw = xa_append_fast(Orig, xa_word_u64_peel_clone(Blocks, Hbid, Nb, al_car(Maps), al_cdr(Maps), nil)),
                            Bi = xa_air_l_build_blks_loop(Raw, 0, nil, nil, nil, #{}, nil, 0, #{}),
                            xa_air_mk_fn(
                                xa_air_fn_name(Fn),
                                xa_air_fn_params(Fn),
                                xa_air_fn_rets(Fn),
                                xa_air_fn_effects(Fn),
                                xa_air_fn_caps(Fn),
                                xa_air_list_to_vec(al_nth(0, Bi)),
                                al_nth(1, Bi),
                                al_nth(2, Bi),
                                al_nth(3, Bi),
                                xa_air_fn_attrs(Fn)
                            )
                    end
            end
    end.

%% Classify an AIR-H instruction as a `u64` box-elision producer: `'canon` (always in `[0, 2^64 - 1]`),
%% `'signed` (raw 64-bit two's complement, elidable only when every use is a `u64` consumer), `'to-i64`
%% (`rt_b_u64_to_i64`, also feeds `rt_fbip_i64_vec_set`), or nil.
xa_word_u64_prod_kind(Ins, Subst, Kmap, Valtbl) ->
    Op = al_str(xa_air_inst_op(Ins)),
    Dsts = xa_air_inst_dsts(Ins),
    case (not ((Op =:= "call.rt") andalso
        (is_list(Dsts) andalso Dsts =/= []) andalso
        al_null(al_cdr(Dsts)) andalso
        al_truthy(begin
            Ty = xa_air_v_param_type(al_car(Dsts)),
            ((Ty =:= nil orelse Ty =:= []) orelse (Ty =:= "val"))
        end) andalso
        al_null(xa_air_v_get_attr(xa_air_inst_attrs(Ins), "cap")))) of
        true -> nil;
        false ->
            OrigArgs = xa_air_inst_args(Ins),
            Args = xa_air_h2l_subst_ops(OrigArgs, Subst),
            Cname = case ((is_list(Args) andalso Args =/= []) andalso (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym')) of
                true -> al_str(xa_air_v_op_arg1(al_car(Args)));
                false -> ""
            end,
            N = xa_list_len(Args),
            case (al_truthy(xa_word_u64_canon_rt_p(Cname)) andalso
                ((al_truthy(xa_word_u64_rt1_p(Cname)) andalso
                        (N =:= 2) andalso
                        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) orelse
                    (al_truthy(xa_word_u64_rt2_p(Cname)) andalso
                        (N =:= 3) andalso
                        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                        (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")))) of
                true -> canon;
                false -> case ((Cname =:= "rt_b_u64_to_i64") andalso
                    (N =:= 2) andalso
                    (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                    true -> 'to-i64';
                    false -> case ((Cname =:= "rt_b_bytes_u64_at") andalso
                        (N =:= 3) andalso
                        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                        (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val") andalso
                        al_truthy(xa_air_h2l_arg_kind_p(1, nil, OrigArgs, Args, Kmap, "string"))) of
                        true -> canon;
                        false -> case ((Cname =:= "rt_b_bytes_i64_at") andalso
                            (N =:= 3) andalso
                            (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                            (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val") andalso
                            al_truthy(xa_air_h2l_arg_kind_p(1, nil, OrigArgs, Args, Kmap, "string"))) of
                            true -> signed;
                            false -> case ((Cname =:= "rt_b_f64_to_bits") andalso
                                (N =:= 2) andalso
                                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                                al_truthy(xa_air_h2l_arg_kind_p(1, nil, OrigArgs, Args, Kmap, "f64"))) of
                                true -> canon;
                                false -> case ((xa_air_h2l_tvec_ref_kind(Cname, Args, OrigArgs, Dsts, xa_air_inst_attrs(Ins), Kmap, Valtbl) =:= i64) andalso
                                    ((not (Cname =:= "rt_b_at")) orelse
                                        al_truthy(xa_air_h2l_arg_kind_p(1, nil, OrigArgs, Args, Kmap, "i64-vec")))) of
                                    true -> signed;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Collect `(def-blk canon-set cands signed-set)` over all instructions in `blocks[b..nb-1]`.
xa_word_u64_scan_prods(Blocks, B, Nb, Subst, Kmap, Valtbl, DefBlk, CanonSet, Cands, SignedSet) ->
    case (B >= Nb) of
        true -> [DefBlk, CanonSet, Cands, SignedSet];
        false ->
            Insts = xa_air_blk_insts(al_at(Blocks, B)),
            R = xa_word_u64_scan_prods_is(
                Insts,
                0,
                al_len(Insts),
                B,
                Subst,
                Kmap,
                Valtbl,
                DefBlk,
                CanonSet,
                Cands,
                SignedSet
            ),
            xa_word_u64_scan_prods(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Subst,
                Kmap,
                Valtbl,
                al_nth(0, R),
                al_nth(1, R),
                al_nth(2, R),
                al_nth(3, R)
            )
    end.

%% Collect `u64` producer candidates within block `b`'s instruction vector.
xa_word_u64_scan_prods_is(Insts, I, N, B, Subst, Kmap, Valtbl, DefBlk, CanonSet, Cands, SignedSet) ->
    case (I >= N) of
        true -> [DefBlk, CanonSet, Cands, SignedSet];
        false ->
            Ins = al_at(Insts, I),
            Pk = xa_word_u64_prod_kind(Ins, Subst, Kmap, Valtbl),
            case (Pk =:= nil orelse Pk =:= []) of
                true ->
                    xa_word_u64_scan_prods_is(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        B,
                        Subst,
                        Kmap,
                        Valtbl,
                        DefBlk,
                        CanonSet,
                        Cands,
                        SignedSet
                    );
                false ->
                    D = al_car(al_car(xa_air_inst_dsts(Ins))),
                    xa_word_u64_scan_prods_is(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        B,
                        Subst,
                        Kmap,
                        Valtbl,
                        xa_sb_put(D, B, DefBlk),
                        case (Pk =:= canon) of
                            true -> xa_sb_put(D, true, CanonSet);
                            false -> CanonSet
                        end,
                        al_cons(D, Cands),
                        case ((Pk =:= signed) orelse (Pk =:= 'to-i64')) of
                            true -> xa_sb_put(D, true, SignedSet);
                            false -> SignedSet
                        end
                    )
            end
    end.

%% Classify an AIR-H instruction as an inline `u64` consumer: `'u1` (arg 1, mod-2^64 or [-2^63, 2^64-1]), `'u2`
%% (args 1 & 2, mod-2^64), `'b2f` (arg 1 of `rt_b_bits_to_f64`, requires canonical [0, 2^64-1]), `'push` (arg 2 of
%% `rt_fbip_strbuf_push_u64`), `'iset` (arg 3 of `rt_fbip_i64_vec_set`, requires signed [-2^63, 2^63-1]), or nil.
xa_word_u64_cons_kind(Op, Args, Dsts, Attrs, Valtbl) ->
    case (not ((Op =:= "call.rt") andalso
        (is_list(Args) andalso Args =/= []) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
        al_null(xa_air_v_get_attr(Attrs, "cap")))) of
        true -> nil;
        false ->
            Cn = al_str(xa_air_v_op_arg1(al_car(Args))),
            N = xa_list_len(Args),
            HasD = ((is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                (not al_null(al_nth(0, al_car(Dsts))))),
            case (al_truthy(HasD) andalso
                al_truthy(xa_word_u64_rt1_p(Cn)) andalso
                (N =:= 2) andalso
                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                true -> u1;
                false -> case (al_truthy(HasD) andalso
                    al_truthy(xa_word_u64_rt2_p(Cn)) andalso
                    (N =:= 3) andalso
                    (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                    (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                    true -> u2;
                    false -> case (al_truthy(HasD) andalso
                        (Cn =:= "rt_fbip_strbuf_push_u64") andalso
                        (N =:= 3) andalso
                        (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                        (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                        (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val")) of
                        true -> push;
                        false -> case (al_truthy(HasD) andalso
                            (Cn =:= "rt_b_bits_to_f64") andalso
                            (N =:= 2) andalso
                            (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                            true -> b2f;
                            false -> case (al_truthy(HasD) andalso
                                al_truthy(xa_word_rt_bitop_p(Cn)) andalso
                                (N =:= 2) andalso
                                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val")) of
                                true -> u1;
                                false -> case (al_truthy(HasD) andalso
                                    (Cn =:= "rt_fbip_i64_vec_set") andalso
                                    (N =:= 4) andalso
                                    (xa_air_v_op_tag(al_nth(1, Args)) =:= var) andalso
                                    (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                                    (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val") andalso
                                    (xa_air_v_op_type(al_nth(3, Args), Valtbl) =:= "val")) of
                                    true -> iset;
                                    false -> nil
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Candidate non-entry block params (`b >= 1`, non-handler, not in `irefs`, `type == "val"`, not in `fp-conv`),
%% returning `(cands . bparams-map)` where `cands` maps `pnm -> b`.
xa_word_u64_param_cands(Blocks, B, Nb, Emap, Irefs, FpConv, Cands) ->
    case (B >= Nb) of
        true -> Cands;
        false ->
            Blk = al_at(Blocks, B),
            Bn = xa_air_blk_name(Blk),
            Ps = xa_air_blk_params(Blk),
            Edges = xa_sb_get_val(Bn, Emap),
            Ok = case (is_list(Ps) andalso Ps =/= []) of
                true ->
                    case (is_list(Edges) andalso Edges =/= []) of
                        true ->
                            case (not al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(Blk), "handler"))) of
                                true ->
                                    case al_null(xa_sb_get_val(Bn, Irefs)) of
                                        true ->
                                            xa_air_h2l_mp_edges_arity_p(Edges, xa_list_len(Ps));
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xa_word_u64_param_cands(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Emap,
                Irefs,
                FpConv,
                case al_truthy(Ok) of
                    true -> xa_word_u64_add_bcands(Ps, B, FpConv, Cands);
                    false -> Cands
                end
            )
    end.

%% Add `"val"` parameters of block `b` not in `fp-conv` into candidate map `cands`.
xa_word_u64_add_bcands(Ps, B, FpConv, Cands) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Cands;
        false ->
            P = al_car(Ps),
            xa_word_u64_add_bcands(
                al_cdr(Ps),
                B,
                FpConv,
                case ((al_str(al_nth(1, P)) =:= "val") andalso (not al_truthy(xa_sb_has_p(al_nth(0, P), FpConv)))) of
                    true -> xa_sb_put(al_nth(0, P), B, Cands);
                    false -> Cands
                end
            )
    end.

%% True when edge argument `a` from source block `sb` is provably canonical `u64` under current `ucands`.
xa_word_u64_edge_ok_p(A, Sb, Subst, DefBlk, CanonSet, Ucands, Valtbl, Blocks, Dkmap) ->
    Cc = xa_word_u64_const_canon(A, Valtbl, Blocks, Dkmap),
    case (Cc =:= fix) of
        true -> true;
        false -> case (Cc =:= big) of
            true -> true;
            false -> case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> nil;
                false -> Rv = xa_air_h2l_resolve_var(xa_air_v_op_arg1(A), Subst, 0),
                case al_truthy(xa_sb_has_p(Rv, Ucands)) of
                    true -> true;
                    false -> case al_truthy(xa_sb_has_p(Rv, CanonSet)) of
                        true -> Db = xa_sb_get_val(Rv, DefBlk),
                        ((not (Db =:= nil orelse Db =:= [])) andalso (Db =< Sb));
                        false -> nil
                    end
                end
            end
        end
    end.

%% One greatest-fixpoint pass pruning any candidate parameter in `ucands` whose incoming edges do not all pass
%% canonical `u64` values. Returns `(ucands . changed)`.
xa_word_u64_edge_prune(Blocks, B, Nb, Emap, Subst, DefBlk, CanonSet, Ucands, Valtbl, Dkmap, Chg) ->
    case (B >= Nb) of
        true -> al_cons(Ucands, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Ps = xa_air_blk_params(Blk),
            Edges = xa_sb_get_val(xa_air_blk_name(Blk), Emap),
            R = case ((is_list(Ps) andalso Ps =/= []) andalso (is_list(Edges) andalso Edges =/= [])) of
                true -> xa_word_u64_edge_prune_ps(Ps, 0, Edges, Subst, DefBlk, CanonSet, Ucands, Valtbl, Blocks, Dkmap, Chg);
                false -> al_cons(Ucands, Chg)
            end,
            xa_word_u64_edge_prune(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Emap,
                Subst,
                DefBlk,
                CanonSet,
                al_car(R),
                Valtbl,
                Dkmap,
                al_cdr(R)
            )
    end.

%% Prune parameters of one block against its incoming edge list `edges`.
xa_word_u64_edge_prune_ps(Ps, J, Edges, Subst, DefBlk, CanonSet, Ucands, Valtbl, Blocks, Dkmap, Chg) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(Ucands, Chg);
        false ->
            Pnm = al_nth(0, al_car(Ps)),
            case (not al_truthy(xa_sb_has_p(Pnm, Ucands))) of
                true -> xa_word_u64_edge_prune_ps(
                    al_cdr(Ps),
                    al_wrap((J + 1)),
                    Edges,
                    Subst,
                    DefBlk,
                    CanonSet,
                    Ucands,
                    Valtbl,
                    Blocks,
                    Dkmap,
                    Chg
                );
                false -> case al_truthy(xa_word_u64_edges_all_ok(Edges, J, Subst, DefBlk, CanonSet, Ucands, Valtbl, Blocks, Dkmap)) of
                    true -> xa_word_u64_edge_prune_ps(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Edges,
                        Subst,
                        DefBlk,
                        CanonSet,
                        Ucands,
                        Valtbl,
                        Blocks,
                        Dkmap,
                        Chg
                    );
                    false -> xa_word_u64_edge_prune_ps(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Edges,
                        Subst,
                        DefBlk,
                        CanonSet,
                        maps:remove(Pnm, Ucands),
                        Valtbl,
                        Blocks,
                        Dkmap,
                        true
                    )
                end
            end
    end.

%% True when every `(src-blk . arg-list)` in `edges` passes a canonical `u64` at parameter index `j`.
xa_word_u64_edges_all_ok(Edges, J, Subst, DefBlk, CanonSet, Ucands, Valtbl, Blocks, Dkmap) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> true;
        false -> case al_truthy(xa_word_u64_edge_ok_p(
            al_nth(J, al_cdr(al_car(Edges))),
            al_car(al_car(Edges)),
            Subst,
            DefBlk,
            CanonSet,
            Ucands,
            Valtbl,
            Blocks,
            Dkmap
        )) of
            true -> xa_word_u64_edges_all_ok(al_cdr(Edges), J, Subst, DefBlk, CanonSet, Ucands, Valtbl, Blocks, Dkmap);
            false -> nil
        end
    end.

%% Iterate `xa-word-u64-edge-prune` to fixpoint.
xa_word_u64_edge_fix(Blocks, Nb, Emap, Subst, DefBlk, CanonSet, Ucands, Valtbl, Dkmap) ->
    R = xa_word_u64_edge_prune(Blocks, 1, Nb, Emap, Subst, DefBlk, CanonSet, Ucands, Valtbl, Dkmap, nil),
    case al_truthy(al_cdr(R)) of
        true -> xa_word_u64_edge_fix(Blocks, Nb, Emap, Subst, DefBlk, CanonSet, al_car(R), Valtbl, Dkmap);
        false -> al_car(R)
    end.

%% True when edge list `edges` passes at least one real 64-bit value (BigInt `'big` constant, `canon-set` producer,
%% or an already-seeded param in `real`) at parameter index `j`.
% local
xa_word_u64_edges_real_p(Edges, J, Subst, CanonSet, Real, Valtbl, Blocks, Dkmap) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> nil;
        false ->
            A = al_nth(J, al_cdr(al_car(Edges))),
            Cc = xa_word_u64_const_canon(A, Valtbl, Blocks, Dkmap),
            case (Cc =:= big) of
                true -> true;
                false -> case ((xa_air_v_op_tag(A) =:= var) andalso
                    al_truthy(begin
                        Rv = xa_air_h2l_resolve_var(xa_air_v_op_arg1(A), Subst, 0),
                        case xa_sb_has_p(Rv, CanonSet) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                xa_sb_has_p(Rv, Real)
                        end
                    end)) of
                    true -> true;
                    false -> xa_word_u64_edges_real_p(al_cdr(Edges), J, Subst, CanonSet, Real, Valtbl, Blocks, Dkmap)
                end
            end
    end.

%% One least-fixpoint pass adding `ucands` params fed by a real 64-bit producer or seeded param into `real`.
% local
xa_word_u64_real_step_ps(Ps, J, Edges, Subst, CanonSet, Ucands, Real, Valtbl, Blocks, Dkmap, Chg) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(Real, Chg);
        false ->
            Pnm = al_nth(0, al_car(Ps)),
            case (al_truthy(xa_sb_has_p(Pnm, Ucands)) andalso
                (not al_truthy(xa_sb_has_p(Pnm, Real))) andalso
                al_truthy(xa_word_u64_edges_real_p(Edges, J, Subst, CanonSet, Real, Valtbl, Blocks, Dkmap))) of
                true ->
                    xa_word_u64_real_step_ps(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Edges,
                        Subst,
                        CanonSet,
                        Ucands,
                        xa_sb_put(Pnm, true, Real),
                        Valtbl,
                        Blocks,
                        Dkmap,
                        true
                    );
                false ->
                    xa_word_u64_real_step_ps(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Edges,
                        Subst,
                        CanonSet,
                        Ucands,
                        Real,
                        Valtbl,
                        Blocks,
                        Dkmap,
                        Chg
                    )
            end
    end.

%% Walk blocks `b..nb-1` for one least-fixpoint pass of real-u64 parameter reachability.
% local
xa_word_u64_real_step(Blocks, B, Nb, Emap, Subst, CanonSet, Ucands, Real, Valtbl, Dkmap, Chg) ->
    case (B >= Nb) of
        true -> al_cons(Real, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Ps = xa_air_blk_params(Blk),
            Edges = xa_sb_get_val(xa_air_blk_name(Blk), Emap),
            R = case ((is_list(Ps) andalso Ps =/= []) andalso (is_list(Edges) andalso Edges =/= [])) of
                true -> xa_word_u64_real_step_ps(Ps, 0, Edges, Subst, CanonSet, Ucands, Real, Valtbl, Blocks, Dkmap, Chg);
                false -> al_cons(Real, Chg)
            end,
            xa_word_u64_real_step(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Emap,
                Subst,
                CanonSet,
                Ucands,
                al_car(R),
                Valtbl,
                Dkmap,
                al_cdr(R)
            )
    end.

%% Least-fixpoint set of `ucands` params transitively fed by a `'big` constant or `canon-set` producer.
% local
xa_word_u64_real_fix(Blocks, Nb, Emap, Subst, CanonSet, Ucands, Real, Valtbl, Dkmap) ->
    R = xa_word_u64_real_step(Blocks, 1, Nb, Emap, Subst, CanonSet, Ucands, Real, Valtbl, Dkmap, nil),
    case al_truthy(al_cdr(R)) of
        true -> xa_word_u64_real_fix(Blocks, Nb, Emap, Subst, CanonSet, Ucands, al_car(R), Valtbl, Dkmap);
        false -> al_car(R)
    end.

%% Partition `u0` keys `ks` into `(uc1 . fixp)`: params in `real` keep their block id in `uc1`, others enter `fixp`.
% local
xa_word_u64_split_real(Ks, U0, Real, Uc1, Fixp) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> al_cons(Uc1, Fixp);
        false ->
            K = al_car(Ks),
            case al_truthy(xa_sb_has_p(K, Real)) of
                true -> xa_word_u64_split_real(al_cdr(Ks), U0, Real, xa_sb_put(K, xa_sb_get_val(K, U0), Uc1), Fixp);
                false -> xa_word_u64_split_real(al_cdr(Ks), U0, Real, Uc1, xa_sb_put(K, true, Fixp))
            end
    end.

%% Record proven non-negative constant-only fixnum block params `ks` as `"fix"` in `kmap`.
% local
xa_word_u64_mark_fixp(Ks, Kmap) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Kmap;
        false -> xa_word_u64_mark_fixp(al_cdr(Ks), xa_sb_put(al_car(Ks), "fix", Kmap))
    end.

%% Collect every candidate param in `ucands` used boxed in `stk` into `acc` (either `bad` outside `er` or per-block `bm`).
xa_word_u64_mark_box(Stk, Subst, Ucands, Acc) ->
    case (Stk =:= nil orelse Stk =:= []) of
        true -> Acc;
        false ->
            O = al_car(Stk),
            Rem = al_cdr(Stk),
            case (not (is_list(O) andalso O =/= [])) of
                true -> xa_word_u64_mark_box(Rem, Subst, Ucands, Acc);
                false -> case (al_car(O) =:= var) of
                    true -> Rv = xa_air_h2l_resolve_var(al_nth(1, O), Subst, 0),
                    xa_word_u64_mark_box(
                        Rem,
                        Subst,
                        Ucands,
                        case al_truthy(xa_sb_has_p(Rv, Ucands)) of
                            true -> xa_sb_put(Rv, true, Acc);
                            false -> Acc
                        end
                    );
                    false -> case (al_car(O) =:= 'blk-ref') of
                        true -> xa_word_u64_mark_box(xa_append_fast(al_nth(2, O), Rem), Subst, Ucands, Acc);
                        false -> case (al_car(O) =:= 'sw-arm') of
                            true -> xa_word_u64_mark_box(al_cons(al_nth(2, O), Rem), Subst, Ucands, Acc);
                            false -> xa_word_u64_mark_box(Rem, Subst, Ucands, Acc)
                        end
                    end
                end
            end
    end.

%% Scan all blocks for uses of `ucands`, mirroring `xa-air-h2l-fp-scan-blks`: returns `(bad deps rets mat r1)`,
%% where `mat` maps each exit-region block name (`er[bn]`) to the candidates it uses boxed and `r1` maps each
%% single-value `(ret p)` block name to `p`, ready for `xa-air-h2l-fp-ev-bad`.
xa_word_u64_scan_puses(Blocks, B, Nb, Subst, Valtbl, Ucands, Kmap, Bpm, Er, Bad, Deps, Rets, Mat, R1) ->
    case (B >= Nb) of
        true -> [Bad, Deps, Rets, Mat, R1];
        false ->
            Blk = al_at(Blocks, B),
            Bn = xa_air_blk_name(Blk),
            Is = xa_air_blk_insts(Blk),
            ExitP = xa_sb_has_p(Bn, Er),
            Bad1 = xa_word_u64_scan_puses_is(
                Is,
                0,
                al_len(Is),
                Subst,
                Valtbl,
                Ucands,
                Kmap,
                case al_truthy(ExitP) of
                    true -> #{};
                    false -> Bad
                end
            ),
            Tm = xa_air_blk_term(Blk),
            Targs = case (Tm =:= nil orelse Tm =:= []) of
                true -> nil;
                false -> xa_air_term_args(Tm)
            end,
            Top = case (Tm =:= nil orelse Tm =:= []) of
                true -> "";
                false -> al_str(xa_air_term_op(Tm))
            end,
            Ret1 = ((Top =:= "ret") andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                al_null(al_cdr(Targs)) andalso
                (xa_air_v_op_tag(al_car(Targs)) =:= var)),
            Rv = case al_truthy(Ret1) of
                true -> xa_air_h2l_resolve_var(xa_air_v_op_arg1(al_car(Targs)), Subst, 0);
                false -> nil
            end,
            R = case (Tm =:= nil orelse Tm =:= []) of
                true -> al_cons(Bad1, Deps);
                false -> case (al_truthy(Ret1) andalso al_truthy(xa_sb_has_p(Rv, Ucands))) of
                    true -> al_cons(Bad1, Deps);
                    false -> case ((Top =:= "jump") orelse (Top =:= "br") orelse (Top =:= "switch")) of
                        true -> xa_word_u64_scan_tm_ops(Targs, Subst, Ucands, Bpm, Bad1, Deps);
                        false -> al_cons(xa_word_u64_mark_box(Targs, Subst, Ucands, Bad1), Deps)
                    end
                end
            end,
            Bm = case al_truthy(ExitP) of
                true -> al_car(R);
                false -> nil
            end,
            xa_word_u64_scan_puses(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Subst,
                Valtbl,
                Ucands,
                Kmap,
                Bpm,
                Er,
                case al_truthy(ExitP) of
                    true -> Bad;
                    false -> al_car(R)
                end,
                al_cdr(R),
                case (al_truthy(Ret1) andalso al_truthy(xa_sb_has_p(Rv, Ucands))) of
                    true -> xa_sb_put(Rv, true, Rets);
                    false -> Rets
                end,
                case ((Bm =:= nil orelse Bm =:= []) orelse (al_len(Bm) =:= 0)) of
                    true -> Mat;
                    false -> xa_sb_put(Bn, maps:keys(Bm), Mat)
                end,
                case (al_truthy(Ret1) andalso al_truthy(xa_sb_has_p(Rv, Ucands))) of
                    true -> xa_sb_put(Bn, Rv, R1);
                    false -> R1
                end
            )
    end.

%% Scan instructions `insts[i..n-1]` for boxed uses of `ucands` (selected params are canonical `[0, 2^64-1]`, so
%% `'u1`, `'u2`, `'b2f`, and `'push` arg 2 consume them unboxed, while `'iset` requires signed and counts as boxed).
xa_word_u64_scan_puses_is(Insts, I, N, Subst, Valtbl, Ucands, Kmap, Bad) ->
    case (I >= N) of
        true -> Bad;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Dsts = xa_air_inst_dsts(Ins),
            Oargs = xa_air_inst_args(Ins),
            Args = xa_air_h2l_subst_ops(Oargs, Subst),
            Ck = case ((Op =:= "h.check") andalso
                al_truthy(xa_air_h2l_check_known_p(xa_air_v_op_arg1(al_nth(0, Args)), al_nth(1, Args), Kmap))) of
                true -> skip;
                false -> xa_word_u64_cons_kind(Op, Args, Dsts, xa_air_inst_attrs(Ins), Valtbl)
            end,
            BoxOps = case ((Ck =:= skip) orelse (Ck =:= u1) orelse (Ck =:= u2) orelse (Ck =:= b2f)) of
                true -> nil;
                false -> case (Ck =:= push) of
                    true -> [al_nth(1, Oargs)];
                    false -> Oargs
                end
            end,
            Nbad = case (BoxOps =:= nil orelse BoxOps =:= []) of
                true -> Bad;
                false -> xa_word_u64_mark_box(BoxOps, Subst, Ucands, Bad)
            end,
            xa_word_u64_scan_puses_is(Insts, al_wrap((I + 1)), N, Subst, Valtbl, Ucands, Kmap, Nbad)
    end.

%% Walk terminator operands of `jump`/`br`/`switch` tracking `ucands` edge dependencies and boxed uses.
xa_word_u64_scan_tm_ops(Ops, Subst, Ucands, Bpm, Bad, Deps) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(Bad, Deps);
        false ->
            O = al_car(Ops),
            case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'blk-ref')) of
                true -> R = xa_word_u64_scan_edge_deps(al_nth(2, O), xa_sb_get_val(al_nth(1, O), Bpm), Subst, Ucands, Bad, Deps),
                xa_word_u64_scan_tm_ops(al_cdr(Ops), Subst, Ucands, Bpm, al_car(R), al_cdr(R));
                false -> case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'sw-arm')) of
                    true -> xa_word_u64_scan_tm_ops(al_cons(al_nth(2, O), al_cdr(Ops)), Subst, Ucands, Bpm, Bad, Deps);
                    false -> xa_word_u64_scan_tm_ops(
                        al_cdr(Ops),
                        Subst,
                        Ucands,
                        Bpm,
                        xa_word_u64_mark_box([O], Subst, Ucands, Bad),
                        Deps
                    )
                end
            end
    end.

%% Walk one `blk-ref` edge's arguments against target params `qs`, adding `p -> q` deps for `ucands`.
xa_word_u64_scan_edge_deps(Args, Qs, Subst, Ucands, Bad, Deps) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(Bad, Deps);
        false ->
            A = al_car(Args),
            Q = case (is_list(Qs) andalso Qs =/= []) of
                true -> al_car(Qs);
                false -> nil
            end,
            Qnm = case (is_list(Q) andalso Q =/= []) of
                true -> al_nth(0, Q);
                false -> nil
            end,
            case ((not (Qnm =:= nil orelse Qnm =:= [])) andalso al_truthy(xa_sb_has_p(Qnm, Ucands))) of
                true ->
                    Rv = case (xa_air_v_op_tag(A) =:= var) of
                        true -> xa_air_h2l_resolve_var(xa_air_v_op_arg1(A), Subst, 0);
                        false -> nil
                    end,
                    Nd = case ((not (Rv =:= nil orelse Rv =:= [])) andalso al_truthy(xa_sb_has_p(Rv, Ucands))) of
                        true -> xa_sb_put(Rv, al_cons(Qnm, xa_sb_get_val(Rv, Deps)), Deps);
                        false -> Deps
                    end,
                    xa_word_u64_scan_edge_deps(al_cdr(Args), al_cdr(Qs), Subst, Ucands, Bad, Nd);
                false ->
                    xa_word_u64_scan_edge_deps(
                        al_cdr(Args),
                        case (is_list(Qs) andalso Qs =/= []) of
                            true -> al_cdr(Qs);
                            false -> nil
                        end,
                        Subst,
                        Ucands,
                        xa_word_u64_mark_box([A], Subst, Ucands, Bad),
                        Deps
                    )
            end
    end.

%% Filter exit-block `mat` lists (`bname -> list of params`) to only kept parameters in `kset`.
xa_word_u64_filter_umat(Ks, Mat, Kset, Acc) ->
    case (Ks =:= nil orelse Ks =:= []) of
        true -> Acc;
        false ->
            Bn = al_car(Ks),
            Ps = xa_word_u64_filter_names(xa_sb_get_val(Bn, Mat), Kset, nil),
            xa_word_u64_filter_umat(
                al_cdr(Ks),
                Mat,
                Kset,
                case (Ps =:= nil orelse Ps =:= []) of
                    true -> Acc;
                    false -> xa_sb_put(Bn, Ps, Acc)
                end
            )
    end.

%% Keep elements of `ps` present in `kset`.
xa_word_u64_filter_names(Ps, Kset, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xa_word_u64_filter_names(
                al_cdr(Ps),
                Kset,
                case al_truthy(xa_sb_has_p(al_car(Ps), Kset)) of
                    true -> al_cons(al_car(Ps), Acc);
                    false -> Acc
                end
            )
    end.

%% True when edge arg `a` entering a box-reaching param preserves `eq` identity (`'fix`, `fixp`, `kset`, or elided prod).
xa_word_u64_eq_edge_ok_p(A, Subst, CanonSet, Kset, Fixp, Mb, Valtbl, Blocks, Dkmap) ->
    Cc = xa_word_u64_const_canon(A, Valtbl, Blocks, Dkmap),
    case (Cc =:= fix) of
        true -> true;
        false -> case (Cc =:= big) of
            true -> nil;
            false -> case (not (xa_air_v_op_tag(A) =:= var)) of
                true -> nil;
                false -> Rv = xa_air_h2l_resolve_var(xa_air_v_op_arg1(A), Subst, 0),
                case xa_sb_has_p(Rv, Kset) of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        case xa_sb_has_p(Rv, Fixp) of
                            AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                            _ ->
                                case al_truthy(xa_sb_has_p(Rv, CanonSet)) of
                                    true ->
                                        (not al_truthy(xa_sb_has_p(Rv, Mb)));
                                    false -> nil
                                end
                        end
                end
            end
        end
    end.

%% True when every incoming edge at param index `j` passes an `eq`-safe argument.
xa_word_u64_eq_edges_ok(Edges, J, Subst, CanonSet, Kset, Fixp, Mb, Valtbl, Blocks, Dkmap) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> true;
        false -> case al_truthy(xa_word_u64_eq_edge_ok_p(
            al_nth(J, al_cdr(al_car(Edges))),
            Subst,
            CanonSet,
            Kset,
            Fixp,
            Mb,
            Valtbl,
            Blocks,
            Dkmap
        )) of
            true -> xa_word_u64_eq_edges_ok(al_cdr(Edges), J, Subst, CanonSet, Kset, Fixp, Mb, Valtbl, Blocks, Dkmap);
            false -> nil
        end
    end.

%% Prune any parameter in `need` (kept params reaching a box event) that receives an edge violating `eq`-identity.
xa_word_u64_eq_prune_blks(Blocks, B, Nb, Emap, Subst, CanonSet, Need, Kset, Fixp, Mb, Valtbl, Dkmap, Chg) ->
    case (B >= Nb) of
        true -> al_cons(Kset, Chg);
        false ->
            Blk = al_at(Blocks, B),
            Ps = xa_air_blk_params(Blk),
            Edges = xa_sb_get_val(xa_air_blk_name(Blk), Emap),
            R = case ((is_list(Ps) andalso Ps =/= []) andalso (is_list(Edges) andalso Edges =/= [])) of
                true ->
                    xa_word_u64_eq_prune_ps(
                        Ps,
                        0,
                        Edges,
                        Subst,
                        CanonSet,
                        Need,
                        Kset,
                        Fixp,
                        Mb,
                        Valtbl,
                        Blocks,
                        Dkmap,
                        Chg
                    );
                false -> al_cons(Kset, Chg)
            end,
            xa_word_u64_eq_prune_blks(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Emap,
                Subst,
                CanonSet,
                Need,
                al_car(R),
                Fixp,
                Mb,
                Valtbl,
                Dkmap,
                al_cdr(R)
            )
    end.

%% Check parameters of one block against `need` and `eq`-safety.
xa_word_u64_eq_prune_ps(Ps, J, Edges, Subst, CanonSet, Need, Kset, Fixp, Mb, Valtbl, Blocks, Dkmap, Chg) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> al_cons(Kset, Chg);
        false ->
            Pnm = al_nth(0, al_car(Ps)),
            case ((not al_truthy(xa_sb_has_p(Pnm, Need))) orelse
                (not al_truthy(xa_sb_has_p(Pnm, Kset))) orelse
                al_truthy(xa_word_u64_eq_edges_ok(Edges, J, Subst, CanonSet, Kset, Fixp, Mb, Valtbl, Blocks, Dkmap))) of
                true ->
                    xa_word_u64_eq_prune_ps(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Edges,
                        Subst,
                        CanonSet,
                        Need,
                        Kset,
                        Fixp,
                        Mb,
                        Valtbl,
                        Blocks,
                        Dkmap,
                        Chg
                    );
                false ->
                    xa_word_u64_eq_prune_ps(
                        al_cdr(Ps),
                        al_wrap((J + 1)),
                        Edges,
                        Subst,
                        CanonSet,
                        Need,
                        maps:remove(Pnm, Kset),
                        Fixp,
                        Mb,
                        Valtbl,
                        Blocks,
                        Dkmap,
                        true
                    )
            end
    end.

%% Iterate `must-box` + `eq`-identity pruning to fixpoint; returns `(kset . mb)`.
xa_word_u64_eq_fix(Blocks, Nb, Emap, Subst, DefBlk, CanonSet, SignedSet, Kmap, Bpm, Valtbl, Dkmap, Deps, Rets, Mat, Mbox, Kset, Fixp) ->
    Mb = xa_word_u64_scan_elide(
        Blocks,
        0,
        Nb,
        Valtbl,
        Subst,
        DefBlk,
        CanonSet,
        SignedSet,
        Kmap,
        Kset,
        Bpm,
        Mbox
    ),
    Need0 = xa_air_h2l_fp_mat_cands(maps:keys(Mat), Mat, Rets),
    Need = case (al_len(Kset) =:= 0) of
        true -> #{};
        false ->
            xa_air_h2l_fp_memo_fix(
                maps:keys(Kset),
                Deps,
                Kset,
                xa_air_h2l_fp_only_kept(maps:keys(Need0), Kset, #{})
            )
    end,
    Pr = case (al_len(Need) =:= 0) of
        true -> [Kset];
        false ->
            xa_word_u64_eq_prune_blks(
                Blocks,
                1,
                Nb,
                Emap,
                Subst,
                CanonSet,
                Need,
                Kset,
                Fixp,
                Mb,
                Valtbl,
                Dkmap,
                nil
            )
    end,
    case al_truthy(al_cdr(Pr)) of
        true ->
            xa_word_u64_eq_fix(
                Blocks,
                Nb,
                Emap,
                Subst,
                DefBlk,
                CanonSet,
                SignedSet,
                Kmap,
                Bpm,
                Valtbl,
                Dkmap,
                Deps,
                Rets,
                Mat,
                Mbox,
                xa_air_h2l_fp_prune_fix(Deps, al_car(Pr)),
                Fixp
            );
        false -> al_cons(Kset, Mb)
    end.

%% Assign fresh raw `i64` parameter names for every selected `u64` parameter in `names`; returns `(uconv . st)`.
xa_word_u64_param_names(Names, Uconv, St) ->
    case (Names =:= nil orelse Names =:= []) of
        true -> al_cons(Uconv, St);
        false ->
            Rr = xa_air_h2l_fresh_val(St),
            xa_word_u64_param_names(al_cdr(Names), xa_sb_put(al_car(Names), al_car(Rr), Uconv), al_cdr(Rr))
    end.

%% Mark a `u64` consumer operand as `must-box` if it crosses back across blocks (`db > b`), aliases differently,
%% or lacks the required domain set (`req-set`: `canon-set` for `bits->f64`, `signed-set` for `i64-vec-set`, else nil).
xa_word_u64_mark_arg(Opnd, OrigOp, B, DefBlk, ReqSet, MustBox) ->
    Mb0 = case ((xa_air_v_op_tag(OrigOp) =:= var) andalso
        ((not (xa_air_v_op_tag(Opnd) =:= var)) orelse
            (not (xa_air_v_op_arg1(OrigOp) =:= xa_air_v_op_arg1(Opnd))))) of
        true -> xa_sb_put(xa_air_v_op_arg1(OrigOp), true, MustBox);
        false -> MustBox
    end,
    case (not (xa_air_v_op_tag(Opnd) =:= var)) of
        true -> Mb0;
        false ->
            Vn = xa_air_v_op_arg1(Opnd),
            Db = xa_sb_get_val(Vn, DefBlk),
            case ((Db =:= nil orelse Db =:= []) orelse
                (Db > B) orelse
                ((not (ReqSet =:= nil orelse ReqSet =:= [])) andalso (not al_truthy(xa_sb_has_p(Vn, ReqSet))))) of
                true -> xa_sb_put(Vn, true, Mb0);
                false -> Mb0
            end
    end.

%% Scan all instructions & terminators of `blocks[b..nb-1]` to compute `must-box` for `u64` box elision.
xa_word_u64_scan_elide(Blocks, B, Nb, Valtbl, Subst, DefBlk, CanonSet, SignedSet, Kmap, Uconv, Bpm, MustBox) ->
    case (B >= Nb) of
        true -> MustBox;
        false ->
            Blk = al_at(Blocks, B),
            Is = xa_air_blk_insts(Blk),
            Mb1 = xa_word_u64_scan_elide_is(
                Is,
                0,
                al_len(Is),
                B,
                Valtbl,
                Subst,
                DefBlk,
                CanonSet,
                SignedSet,
                Kmap,
                MustBox
            ),
            Tm = xa_air_blk_term(Blk),
            Mb2 = case (Tm =:= nil orelse Tm =:= []) of
                true -> Mb1;
                false -> case (al_len(Uconv) =:= 0) of
                    true -> xa_air_h2l_mark_vars_stk(xa_air_term_args(Tm), Subst, Mb1);
                    false -> xa_air_h2l_fp_mark_term(xa_air_term_args(Tm), B, Subst, DefBlk, Uconv, Bpm, Mb1)
                end
            end,
            xa_word_u64_scan_elide(
                Blocks,
                al_wrap((B + 1)),
                Nb,
                Valtbl,
                Subst,
                DefBlk,
                CanonSet,
                SignedSet,
                Kmap,
                Uconv,
                Bpm,
                Mb2
            )
    end.

%% Scan one block's instructions `insts[i..n-1]` for non-`u64` or domain-mismatched uses of box-elidable producers.
xa_word_u64_scan_elide_is(Insts, I, N, B, Valtbl, Subst, DefBlk, CanonSet, SignedSet, Kmap, MustBox) ->
    case (I >= N) of
        true -> MustBox;
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Dsts = xa_air_inst_dsts(Ins),
            Oargs = xa_air_inst_args(Ins),
            Args = xa_air_h2l_subst_ops(Oargs, Subst),
            Ck = case ((Op =:= "h.check") andalso
                al_truthy(xa_air_h2l_check_known_p(xa_air_v_op_arg1(al_nth(0, Args)), al_nth(1, Args), Kmap))) of
                true -> skip;
                false -> xa_word_u64_cons_kind(Op, Args, Dsts, xa_air_inst_attrs(Ins), Valtbl)
            end,
            Nmb = case (Ck =:= skip) of
                true -> MustBox;
                false -> case (Ck =:= u1) of
                    true -> xa_word_u64_mark_arg(al_nth(1, Args), al_nth(1, Oargs), B, DefBlk, nil, MustBox);
                    false -> case (Ck =:= b2f) of
                        true -> xa_word_u64_mark_arg(al_nth(1, Args), al_nth(1, Oargs), B, DefBlk, CanonSet, MustBox);
                        false -> case (Ck =:= u2) of
                            true -> xa_word_u64_mark_arg(
                                al_nth(2, Args),
                                al_nth(2, Oargs),
                                B,
                                DefBlk,
                                nil,
                                xa_word_u64_mark_arg(al_nth(1, Args), al_nth(1, Oargs), B, DefBlk, nil, MustBox)
                            );
                            false -> case (Ck =:= push) of
                                true -> xa_word_u64_mark_arg(
                                    al_nth(2, Args),
                                    al_nth(2, Oargs),
                                    B,
                                    DefBlk,
                                    nil,
                                    xa_air_h2l_mark_vars_stk([al_nth(1, Oargs)], Subst, MustBox)
                                );
                                false -> case (Ck =:= iset) of
                                    true -> xa_word_u64_mark_arg(
                                        al_nth(3, Args),
                                        al_nth(3, Oargs),
                                        B,
                                        DefBlk,
                                        SignedSet,
                                        xa_air_h2l_mark_vars_stk([al_nth(1, Oargs), al_nth(2, Oargs)], Subst, MustBox)
                                    );
                                    false -> xa_air_h2l_mark_vars_stk(Oargs, Subst, MustBox)
                                end
                            end
                        end
                    end
                end
            end,
            xa_word_u64_scan_elide_is(
                Insts,
                al_wrap((I + 1)),
                N,
                B,
                Valtbl,
                Subst,
                DefBlk,
                CanonSet,
                SignedSet,
                Kmap,
                Nmb
            )
    end.

%% Resolve exit-region box events without memo parameters: unlike f64, u64 params carry no memo box, so every
%% `p -> q` edge in `er` propagates unboxed ancestry (empty `mat` to `fp-rdeps`) and any clashing final-region
%% candidate also stays boxed (empty `ercs` to `fp-mat-bad`).
xa_word_u64_ev_bad(Us, Mat, R1, Blocks, Nb, Blkidx, Bpm, Er, Subst, Cands, Pdef, Bad) ->
    Es = xa_air_h2l_fp_edges(Blocks, 0, Nb, Subst, nil),
    Ncap = xa_air_l_rcc_name_set(maps:keys(Pdef), xa_air_l_rcc_name_set(maps:keys(Cands), #{})),
    Cb = xa_air_h2l_fp_cand_blks(
        Blocks,
        0,
        Nb,
        Cands,
        Er,
        xa_air_h2l_merge_maps(maps:keys(Pdef), Pdef, #{}),
        #{}
    ),
    Anc = xa_air_h2l_fp_anc_map(
        xa_air_h2l_fp_evs_of(Us, Mat, R1, nil),
        xa_air_h2l_fp_rdeps(Es, Bpm, Er, Cands, Ncap, #{}, #{}),
        #{}
    ),
    Al = xa_air_h2l_fp_al_fix(
        Es,
        Bpm,
        Er,
        Cands,
        Ncap,
        al_car(Cb),
        Blkidx,
        al_nth(2, xa_air_opt_blks_pri(Blocks, Blkidx)),
        #{}
    ),
    xa_air_h2l_fp_mat_bad(Us, Mat, R1, Anc, Al, Cands, #{}, Blocks, Blkidx, Er, al_cons(Bad, #{})).

%% Analyze one AIR-H function for `u64` block-parameter unboxing and producer box elision; installs `elide-u64`
%% and `u64map` seed on `st` and returns `(up . st1)` where `up` is `(uconv bpm umat)` or nil.
xa_word_u64_init(Blocks, Nb, Blkidx, Escan, Kmap, Subst, Valtbl, Dkmap, HasReg, FpConv, St) ->
    case (not al_truthy(xa_word_u64_has_cons_blks(Blocks, 0, Nb))) of
        true -> al_cons(nil, St);
        false ->
            Pi = xa_word_u64_scan_prods(Blocks, 0, Nb, Subst, Kmap, Valtbl, #{}, #{}, nil, #{}),
            DefBlk = al_nth(0, Pi),
            CanonSet = al_nth(1, Pi),
            Cands = al_nth(2, Pi),
            SignedSet = al_nth(3, Pi),
            Bpm = xa_air_h2l_fp_bparams(Blocks, 0, Nb, #{}),
            Uc0 = case al_truthy(HasReg) of
                true -> #{};
                false -> xa_word_u64_param_cands(Blocks, 1, Nb, al_car(Escan), al_cdr(Escan), FpConv, #{})
            end,
            U0 = case (al_len(Uc0) =:= 0) of
                true -> Uc0;
                false -> xa_word_u64_edge_fix(Blocks, Nb, al_car(Escan), Subst, DefBlk, CanonSet, Uc0, Valtbl, Dkmap)
            end,
            Sp = case (al_len(U0) =:= 0) of
                true -> al_cons(U0, #{});
                false ->
                    xa_word_u64_split_real(
                        maps:keys(U0),
                        U0,
                        xa_word_u64_real_fix(Blocks, Nb, al_car(Escan), Subst, CanonSet, U0, #{}, Valtbl, Dkmap),
                        #{},
                        #{}
                    )
            end,
            Uc1 = al_car(Sp),
            Fixp = al_cdr(Sp),
            Kmap1 = case (al_len(Fixp) =:= 0) of
                true -> Kmap;
                false -> xa_word_u64_mark_fixp(maps:keys(Fixp), Kmap)
            end,
            Sr = case (al_len(Uc1) =:= 0) of
                true -> [#{}, #{}, #{}, #{}, #{}];
                false ->
                    Er = xa_air_h2l_fp_er(Blocks, Nb, al_cdr(Escan), #{}),
                    Ur = xa_word_u64_scan_puses(Blocks, 0, Nb, Subst, Valtbl, Uc1, Kmap1, Bpm, Er, #{}, #{}, #{}, #{}, #{}),
                    Mat = al_nth(3, Ur),
                    R1 = al_nth(4, Ur),
                    Us = maps:keys(xa_air_l_rcc_name_set(maps:keys(R1), xa_air_l_rcc_name_set(maps:keys(Mat), #{}))),
                    Bm = case (Us =:= nil orelse Us =:= []) of
                        true -> al_cons(al_nth(0, Ur), #{});
                        false -> xa_word_u64_ev_bad(Us, Mat, R1, Blocks, Nb, Blkidx, Bpm, Er, Subst, Uc1, DefBlk, al_nth(0, Ur))
                    end,
                    K0 = xa_air_h2l_fp_prune_fix(
                        al_nth(1, Ur),
                        xa_air_h2l_fp_keep(maps:keys(Uc1), al_car(Bm), al_nth(1, Ur), #{})
                    ),
                    [K0, al_nth(1, Ur), al_nth(2, Ur), Mat, al_cdr(Bm)]
            end,
            Eqr = xa_word_u64_eq_fix(
                Blocks,
                Nb,
                al_car(Escan),
                Subst,
                DefBlk,
                CanonSet,
                SignedSet,
                Kmap1,
                Bpm,
                Valtbl,
                Dkmap,
                al_nth(1, Sr),
                al_nth(2, Sr),
                al_nth(3, Sr),
                al_nth(4, Sr),
                al_nth(0, Sr),
                Fixp
            ),
            Kset = al_car(Eqr),
            Mb = al_cdr(Eqr),
            Umat = case (al_len(Kset) =:= 0) of
                true -> #{};
                false -> xa_word_u64_filter_umat(maps:keys(al_nth(3, Sr)), al_nth(3, Sr), Kset, #{})
            end,
            Elide = xa_air_h2l_build_elide_set(Cands, Mb, #{}),
            St0k = case (al_len(Fixp) =:= 0) of
                true -> St;
                false -> xa_air_h2l_st_set_kinds(St, Kmap1, xa_air_h2l_st_dkmap(St))
            end,
            St1 = xa_air_h2l_st_set_elideu64(St0k, Elide),
            case (al_len(Kset) =:= 0) of
                true -> al_cons(nil, St1);
                false ->
                    Nr = xa_word_u64_param_names(maps:keys(Kset), #{}, St1),
                    Uconv = al_car(Nr),
                    St2 = xa_air_h2l_st_set_u64map(al_cdr(Nr), Uconv),
                    al_cons([Uconv, Bpm, Umat], St2)
            end
    end.

%% Replace selected `u64` block parameters in `ps` with their raw `i64` parameter names.
xa_word_u64_block_params(Ps, Uconv, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> lists:reverse(Acc);
        false ->
            P = al_car(Ps),
            Raw = xa_sb_get_val(al_nth(0, P), Uconv),
            xa_word_u64_block_params(
                al_cdr(Ps),
                Uconv,
                al_cons(case (Raw =:= nil orelse Raw =:= []) of
                    true -> P;
                    false -> [Raw, "i64", nil]
                end, Acc)
            )
    end.

%% Helper for `xa-air-h2l-blks-loop`: apply both `fp` and `up` block parameter rewrites, open block `bname`,
%% and run exit-block materializations. Returns `(list st1 bvt)`.
xa_word_u64_blk_setup(Bname, Bparams0, Battrs, B, Fp, Up, Seed, Valtbl, St) ->
    Bp1 = case (Fp =:= nil orelse Fp =:= []) of
        true -> Bparams0;
        false -> xa_air_h2l_fp_block_params(Bparams0, al_nth(0, Fp), nil, nil)
    end,
    Bp2 = case (Up =:= nil orelse Up =:= []) of
        true -> Bp1;
        false -> xa_word_u64_block_params(Bp1, al_nth(0, Up), nil)
    end,
    St0 = xa_air_h2l_open_blk(Bname, Bp2, Battrs, xa_air_h2l_vs_enter(B, St)),
    St1a = case (B =:= 0) of
        true -> xa_air_h2l_st_set_f64map(St0, Seed);
        false -> St0
    end,
    Fmats = case (Fp =:= nil orelse Fp =:= []) of
        true -> nil;
        false -> xa_sb_get_val(Bname, al_nth(3, Fp))
    end,
    St1b = case (Fmats =:= nil orelse Fmats =:= []) of
        true -> St1a;
        false -> xa_air_h2l_fp_mat_blk(Fmats, al_nth(0, Fp), St1a)
    end,
    Umats = case (Up =:= nil orelse Up =:= []) of
        true -> nil;
        false -> xa_sb_get_val(Bname, al_nth(2, Up))
    end,
    St1 = case (Umats =:= nil orelse Umats =:= []) of
        true -> St1b;
        false -> xa_word_u64_mat_blk(Umats, al_nth(0, Up), St1b)
    end,
    Bvt1 = case (Fmats =:= nil orelse Fmats =:= []) of
        true -> Valtbl;
        false -> xa_air_h2l_fp_mat_vt(Fmats, xa_air_h2l_st_subst(St1), Valtbl)
    end,
    Bvt = case (Umats =:= nil orelse Umats =:= []) of
        true -> Bvt1;
        false -> xa_air_h2l_fp_mat_vt(Umats, xa_air_h2l_st_subst(St1), Bvt1)
    end,
    [St1, Bvt].

%% Materialize each `u64` parameter in `ps` once at the top of an exit block via `rt_w1d_u64_to_val`.
xa_word_u64_mat_blk(Ps, Uconv, St) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> St;
        false ->
            P = al_car(Ps),
            Raw = xa_sb_get_val(P, Uconv),
            case (Raw =:= nil orelse Raw =:= []) of
                true -> xa_word_u64_mat_blk(al_cdr(Ps), Uconv, St);
                false ->
                    Br = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_w1d_u64_to_val"], [var, Raw]], St),
                    St1 = xa_air_h2l_st_set_subst(al_cdr(Br), xa_sb_put(P, al_car(Br), xa_air_h2l_st_subst(al_cdr(Br)))),
                    St2 = xa_air_h2l_st_set_u64map(St1, xa_sb_put(al_car(Br), Raw, xa_air_h2l_st_u64map(St1))),
                    xa_word_u64_mat_blk(al_cdr(Ps), Uconv, St2)
            end
    end.

%% Produce a raw `i64` SSA variable for edge argument `a` entering an unboxed `u64` block parameter.
xa_word_u64_edge_arg(A, Uconv, Valtbl, Blocks, St) ->
    Uv = case (xa_air_v_op_tag(A) =:= var) of
        true ->
            C = xa_sb_get_val(xa_air_v_op_arg1(A), Uconv),
            case (not (C =:= nil orelse C =:= [])) of
                true -> C;
                false -> xa_word_u64_lookup(A, St)
            end;
        false -> nil
    end,
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> al_cons([var, Uv], St);
        false ->
            Ci = xa_word_u64_const_i64(A, Valtbl, Blocks, xa_air_h2l_st_dkmap(St)),
            case (is_list(Ci) andalso Ci =/= []) of
                true ->
                    Vr = xa_air_h2l_emit_fresh("i64", "l.add", [['imm-i', al_cdr(Ci)], ['imm-i', 0]], St),
                    al_cons([var, al_car(Vr)], al_cdr(Vr));
                false ->
                    Ur = xa_word_u64_unbox_op(A, A, xa_air_h2l_st_kmap(St), Valtbl, Blocks, St),
                    case (xa_air_v_op_tag(al_car(Ur)) =:= var) of
                        true -> Ur;
                        false ->
                            Vr_1 = xa_air_h2l_emit_fresh("i64", "l.add", [al_car(Ur), ['imm-i', 0]], al_cdr(Ur)),
                            al_cons([var, al_car(Vr_1)], al_cdr(Vr_1))
                    end
            end
    end.

%% Rewrite edge arguments `args` against original block parameters `qs` for selected `u64` params.
xa_word_u64_edge_args(Args, Qs, Uconv, Valtbl, Blocks, Acc, St) ->
    case (Args =:= nil orelse Args =:= []) of
        true -> al_cons(lists:reverse(Acc), St);
        false ->
            A = al_car(Args),
            Q = case (is_list(Qs) andalso Qs =/= []) of
                true -> al_car(Qs);
                false -> nil
            end,
            case ((is_list(Q) andalso Q =/= []) andalso al_truthy(xa_sb_has_p(al_nth(0, Q), Uconv))) of
                true ->
                    R = xa_word_u64_edge_arg(A, Uconv, Valtbl, Blocks, St),
                    xa_word_u64_edge_args(
                        al_cdr(Args),
                        al_cdr(Qs),
                        Uconv,
                        Valtbl,
                        Blocks,
                        al_cons(al_car(R), Acc),
                        al_cdr(R)
                    );
                false ->
                    xa_word_u64_edge_args(
                        al_cdr(Args),
                        case (is_list(Qs) andalso Qs =/= []) of
                            true -> al_cdr(Qs);
                            false -> nil
                        end,
                        Uconv,
                        Valtbl,
                        Blocks,
                        al_cons(A, Acc),
                        St
                    )
            end
    end.

%% Rewrite terminator operands `ops` targeting blocks with unboxed `u64` parameters.
xa_word_u64_term_ops(Ops, Uconv, Bpm, Valtbl, Blocks, Acc, St) ->
    case (Ops =:= nil orelse Ops =:= []) of
        true -> al_cons(lists:reverse(Acc), St);
        false ->
            O = al_car(Ops),
            case ((is_list(O) andalso O =/= []) andalso (al_car(O) =:= 'blk-ref')) of
                true -> R = xa_word_u64_edge_args(
                    al_nth(2, O),
                    xa_sb_get_val(al_nth(1, O), Bpm),
                    Uconv,
                    Valtbl,
                    Blocks,
                    nil,
                    St
                ),
                xa_word_u64_term_ops(
                    al_cdr(Ops),
                    Uconv,
                    Bpm,
                    Valtbl,
                    Blocks,
                    al_cons(['blk-ref', al_nth(1, O), al_car(R)], Acc),
                    al_cdr(R)
                );
                false -> case ((is_list(O) andalso O =/= []) andalso
                    (al_car(O) =:= 'sw-arm') andalso
                    al_pairp(al_nth(2, O)) andalso
                    (al_car(al_nth(2, O)) =:= 'blk-ref')) of
                    true -> B = al_nth(2, O),
                    R_1 = xa_word_u64_edge_args(
                        al_nth(2, B),
                        xa_sb_get_val(al_nth(1, B), Bpm),
                        Uconv,
                        Valtbl,
                        Blocks,
                        nil,
                        St
                    ),
                    xa_word_u64_term_ops(
                        al_cdr(Ops),
                        Uconv,
                        Bpm,
                        Valtbl,
                        Blocks,
                        al_cons(['sw-arm', al_nth(1, O), ['blk-ref', al_nth(1, B), al_car(R_1)]], Acc),
                        al_cdr(R_1)
                    );
                    false -> xa_word_u64_term_ops(al_cdr(Ops), Uconv, Bpm, Valtbl, Blocks, al_cons(O, Acc), St)
                end
            end
    end.

%% Close block with terminator `term` honoring both `fp` (unboxed f64 params) and `up` (unboxed u64 params).
xa_word_u64_close_both(Term, Fp, Up, Valtbl, Blocks, St) ->
    case (Term =:= nil orelse Term =:= []) of
        true -> xa_air_h2l_close_blk(Term, St);
        false -> case (Up =:= nil orelse Up =:= []) of
            true -> case (Fp =:= nil orelse Fp =:= []) of
                true -> xa_air_h2l_close_blk(Term, St);
                false -> xa_air_h2l_fp_close(Term, al_nth(0, Fp), al_nth(2, Fp), St)
            end;
            false -> Uconv = al_nth(0, Up),
            Ubpm = al_nth(1, Up),
            Top = al_str(xa_air_term_op(Term)),
            Targs = xa_air_term_args(Term),
            Src = xa_air_term_src(Term),
            Tattrs = xa_air_term_attrs(Term),
            Uraw = case ((Top =:= "ret") andalso
                (is_list(Targs) andalso Targs =/= []) andalso
                al_null(al_cdr(Targs)) andalso
                (xa_air_v_op_tag(al_car(Targs)) =:= var)) of
                true -> xa_sb_get_val(xa_air_v_op_arg1(al_car(Targs)), Uconv);
                false -> nil
            end,
            case (not (Uraw =:= nil orelse Uraw =:= [])) of
                true -> Br = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', "rt_w1d_u64_to_val"], [var, Uraw]], St),
                xa_air_h2l_close_blk(xa_air_mk_term("ret", [[var, al_car(Br)]], Src, Tattrs), al_cdr(Br));
                false -> case ((Top =:= "jump") orelse (Top =:= "br") orelse (Top =:= "switch")) of
                    true -> R = xa_word_u64_term_ops(Targs, Uconv, Ubpm, Valtbl, Blocks, nil, St),
                    T1 = xa_air_mk_term(xa_air_term_op(Term), al_car(R), Src, Tattrs),
                    case (Fp =:= nil orelse Fp =:= []) of
                        true -> xa_air_h2l_close_blk(T1, al_cdr(R));
                        false -> xa_air_h2l_fp_close(T1, al_nth(0, Fp), al_nth(2, Fp), al_cdr(R))
                    end;
                    false -> case (Fp =:= nil orelse Fp =:= []) of
                        true -> xa_air_h2l_close_blk(Term, St);
                        false -> xa_air_h2l_fp_close(Term, al_nth(0, Fp), al_nth(2, Fp), St)
                    end
                end
            end
        end
    end.

%% Obtain a raw `i64` operand (`(var r)` or `(imm-i c)`) for `u64` argument `x-op`: reuses `u64map` (0 insns),
%% compile-time integer constant (0 insns), proven fixnum (`sar 3`, 1 insn), or tag-0 fast path + cold
%% `rt_w1d_val_to_low_u64`. Returns `(operand . st)`.
xa_word_u64_unbox_op(XOp, OrigOp, Kmap, Valtbl, Blocks, St) ->
    Uv = xa_word_u64_lookup(XOp, St),
    case (not (Uv =:= nil orelse Uv =:= [])) of
        true -> al_cons([var, Uv], St);
        false ->
            Ci = xa_word_u64_const_i64(XOp, Valtbl, Blocks, xa_air_h2l_st_dkmap(St)),
            case (is_list(Ci) andalso Ci =/= []) of
                true -> al_cons(['imm-i', al_cdr(Ci)], St);
                false -> case (al_truthy(xa_air_h2l_op_is_kind_p(OrigOp, Kmap, "fix")) orelse
                    al_truthy(xa_air_h2l_op_is_kind_p(XOp, Kmap, "fix")) orelse
                    al_truthy(xa_air_h2l_op_known_fix_p(XOp, Valtbl, Blocks))) of
                    true -> Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
                    Sr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], al_cdr(Wr)),
                    al_cons([var, al_car(Sr)], al_cdr(Sr));
                    false -> Src = xa_air_h2l_st_src(St),
                    Brf = xa_air_h2l_fresh_blk(St),
                    Brs = xa_air_h2l_fresh_blk(al_cdr(Brf)),
                    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
                    Jv = xa_air_h2l_fresh_val(al_cdr(Brj)),
                    Wr_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], al_cdr(Jv)),
                    Tg = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr_1)], ['imm-i', 7]], al_cdr(Wr_1)),
                    Is0 = xa_air_h2l_emit_fresh("b1", "l.eq", [[var, al_car(Tg)], ['imm-i', 0]], al_cdr(Tg)),
                    S1 = xa_air_h2l_close_blk(
                        xa_air_h2l_br_term(al_car(Is0), al_car(Brf), nil, al_car(Brs), nil, Src),
                        al_cdr(Is0)
                    ),
                    Sr_1 = xa_air_h2l_emit_fresh(
                        "i64",
                        "l.sar",
                        [[var, al_car(Wr_1)], ['imm-i', 3]],
                        xa_air_h2l_open_blk(al_car(Brf), nil, nil, S1)
                    ),
                    S2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Brj), [al_car(Sr_1)], Src), al_cdr(Sr_1)),
                    Cr = xa_air_h2l_emit_fresh(
                        "i64",
                        "call.rt",
                        [['imm-sym', "rt_w1d_val_to_low_u64"], XOp],
                        xa_air_h2l_open_blk(al_car(Brs), nil, ["cold"], S2)
                    ),
                    S3 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Brj), [al_car(Cr)], Src), al_cdr(Cr)),
                    al_cons([var, al_car(Jv)], xa_air_h2l_open_blk(al_car(Brj), [[al_car(Jv), "i64", nil]], nil, S3))
                end
            end
    end.

%% Ensure `opnd` is an `i64` variable (materializing an immediate once if needed for ops requiring a `var`).
xa_word_u64_as_var(Opnd, St) ->
    case (xa_air_v_op_tag(Opnd) =:= var) of
        true -> al_cons(xa_air_v_op_arg1(Opnd), St);
        false -> xa_air_h2l_emit_fresh("i64", "l.add", [Opnd, ['imm-i', 0]], St)
    end.

%% Record raw `i64` `rvar` in `u64map` under `dst` and skip boxing when `dst` is in `elide-u64`; else box to
%% fixnum (when `fix-safe-p` guarantees `< 2^60`), signed `rt_w1d_i64_to_val`, or unsigned `rt_w1d_u64_to_val`.
xa_word_u64_box_to(Rvar, Dst, FixSafeP, SignedP, St) ->
    St1 = xa_word_u64_put_map(
        Dst,
        Rvar,
        case al_truthy(FixSafeP) of
            true -> fix;
            false -> SignedP
        end,
        St
    ),
    case al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elideu64(St1))) of
        true -> St1;
        false -> case al_truthy(FixSafeP) of
            true -> Sh = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, Rvar], ['imm-i', 3]], St1),
            xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sh)]], [["tag0", true]], al_cdr(Sh));
            false -> Rt = case al_truthy(SignedP) of
                true -> "rt_w1d_i64_to_val";
                false -> "rt_w1d_u64_to_val"
            end,
            xa_air_h2l_emit_dst(Dst, "val", "call.rt", [['imm-sym', Rt], [var, Rvar]], nil, St1)
        end
    end.

%% True when `x-op` is provably inside `[0, 2^60 - 1]`: either recorded as `'fix` in `u64-unbox-map` or an `imm-i` in `[0, 2^60 - 1]`.
xa_word_u64_op_fix_p(OrigOp, RawOp, St) ->
    case xa_word_u64_lookup_fix_p(OrigOp, St) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            ((xa_air_v_op_tag(RawOp) =:= 'imm-i') andalso
                (xa_air_v_op_arg1(RawOp) >= 0) andalso
                (xa_air_v_op_arg1(RawOp) < 1152921504606846976))
    end.

%% True when `rt_b_u64_*` binary op `lop` on raw operands `oa`, `ob` (with `[0, 2^60-1]` flags `fa`, `fb`) yields `[0, 2^60 - 1]`.
xa_word_u64_bin_fixsafe_p(Lop, Oa, Ob, Fa, Fb) ->
    case (Lop =:= "l.and") of
        true -> case Fa of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Fb end;
        false -> case ((Lop =:= "l.or") orelse (Lop =:= "l.xor")) of
            true -> case al_truthy(Fa) of true -> Fb; false -> nil end;
            false -> case (Lop =:= "l.shr") of
                true -> case Fa of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        ((xa_air_v_op_tag(Ob) =:= 'imm-i') andalso (al_mod(xa_air_v_op_arg1(Ob), 64) >= 4))
                end;
                false -> nil
            end
        end
    end.

%% Emit inline 64-bit rotate (`rotl-p` = left, else right): constant count `1..63` emits the exact 3-instruction
%% `l.shl`/`l.shr`/`l.or` idiom matched to 1-insn `ror`/`EXTR`/`i64.rotl` on x86-64, AArch64 and Wasm32.
xa_word_u64_emit_rot(Oa, Ob, RotlP, Dst, St) ->
    case (xa_air_v_op_tag(Ob) =:= 'imm-i') of
        true ->
            K0 = al_mod(xa_air_v_op_arg1(Ob), 64),
            K = case al_truthy(RotlP) of
                true -> K0;
                false -> al_mod((64 - K0), 64)
            end,
            case (K =:= 0) of
                true ->
                    Vr = xa_word_u64_as_var(Oa, St),
                    xa_word_u64_box_to(al_car(Vr), Dst, nil, nil, al_cdr(Vr));
                false ->
                    Vr_1 = xa_word_u64_as_var(Oa, St),
                    Xv = [var, al_car(Vr_1)],
                    S1 = xa_air_h2l_emit_fresh("i64", "l.shl", [Xv, ['imm-i', K]], al_cdr(Vr_1)),
                    S2 = xa_air_h2l_emit_fresh("i64", "l.shr", [Xv, ['imm-i', al_wrap((64 - K))]], al_cdr(S1)),
                    Or1 = xa_air_h2l_emit_fresh("i64", "l.or", [[var, al_car(S1)], [var, al_car(S2)]], al_cdr(S2)),
                    xa_word_u64_box_to(al_car(Or1), Dst, nil, nil, al_cdr(Or1))
            end;
        false ->
            Vr_2 = xa_word_u64_as_var(Oa, St),
            Xv_1 = [var, al_car(Vr_2)],
            K1 = xa_air_h2l_emit_fresh("i64", "l.and", [Ob, ['imm-i', 63]], al_cdr(Vr_2)),
            Nk = xa_air_h2l_emit_fresh("i64", "l.sub", [['imm-i', 0], [var, al_car(K1)]], al_cdr(K1)),
            S1_1 = xa_air_h2l_emit_fresh(
                "i64",
                case al_truthy(RotlP) of
                    true -> "l.shl";
                    false -> "l.shr"
                end,
                [Xv_1, [var, al_car(K1)]],
                al_cdr(Nk)
            ),
            S2_1 = xa_air_h2l_emit_fresh(
                "i64",
                case al_truthy(RotlP) of
                    true -> "l.shr";
                    false -> "l.shl"
                end,
                [Xv_1, [var, al_car(Nk)]],
                al_cdr(S1_1)
            ),
            Or1_1 = xa_air_h2l_emit_fresh("i64", "l.or", [[var, al_car(S1_1)], [var, al_car(S2_1)]], al_cdr(S2_1)),
            xa_word_u64_box_to(al_car(Or1_1), Dst, nil, nil, al_cdr(Or1_1))
    end.

%% Emit inline unsigned 64-bit div/rem (`l.udiv` / `l.urem`) with explicit `div0` trap unless divisor is a nonzero const.
xa_word_u64_emit_udiv(Lop, Oa, Ob, Dst, St) ->
    case ((xa_air_v_op_tag(Ob) =:= 'imm-i') andalso (not (xa_air_v_op_arg1(Ob) == 0))) of
        true ->
            Rr = xa_air_h2l_emit_fresh("i64", Lop, [Oa, Ob], St),
            xa_word_u64_box_to(al_car(Rr), Dst, nil, nil, al_cdr(Rr));
        false ->
            Src = xa_air_h2l_st_src(St),
            Nz = xa_air_h2l_emit_fresh("b1", "l.ne", [Ob, ['imm-i', 0]], St),
            Bro = xa_air_h2l_fresh_blk(al_cdr(Nz)),
            Brt = xa_air_h2l_ensure_type_trap_blk("div0", Src, al_cdr(Bro)),
            St1 = begin
                _Th1 = al_cdr(Brt),
                _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Nz), al_car(Bro), nil, al_car(Brt), nil, Src), _Th1),
                _Th3 = xa_air_h2l_finish_local_trap_blk("div0", al_car(Brt), Src, _Th2),
                xa_air_h2l_open_blk(al_car(Bro), nil, nil, _Th3)
            end,
            Rr_1 = xa_air_h2l_emit_fresh("i64", Lop, [Oa, Ob], St1),
            xa_word_u64_box_to(al_car(Rr_1), Dst, nil, nil, al_cdr(Rr_1))
    end.

%% True when `call.rt` site `cname` is a `u64` builtin lowered inline by `xa-word-u64-emit`.
xa_word_u64_call_p(Cname, Args, Dst, Valtbl) ->
    case (not (Dst =:= nil orelse Dst =:= [])) of
        true ->
            case case al_truthy(xa_word_u64_rt1_p(Cname)) of
                true ->
                    ((xa_list_len(Args) =:= 2) andalso (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val"));
                false -> nil
            end of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    case al_truthy(xa_word_u64_rt2_p(Cname)) of
                        true ->
                            ((xa_list_len(Args) =:= 3) andalso
                                (xa_air_v_op_type(al_nth(1, Args), Valtbl) =:= "val") andalso
                                (xa_air_v_op_type(al_nth(2, Args), Valtbl) =:= "val"));
                        false -> nil
                    end
            end;
        false -> nil
    end.

%% Lower any inline `u64` builtin (`u64`, `u64->i64`, `u64+`..`u64>=`) directly to native AIR-L `i64` ops.
xa_word_u64_emit(Cname, Args, OrigArgs, Kmap, Valtbl, Blocks, Dst, St) ->
    case al_truthy(xa_word_u64_rt1_p(Cname)) of
        true ->
            FixInP = xa_word_u64_lookup_fix_p(al_nth(1, Args), St),
            Ra = xa_word_u64_unbox_op(al_nth(1, Args), al_nth(1, OrigArgs), Kmap, Valtbl, Blocks, St),
            Oa = al_car(Ra),
            St1 = al_cdr(Ra),
            case (Cname =:= "rt_b_u64") of
                true -> case ((xa_air_v_op_tag(Oa) =:= 'imm-i') andalso
                    (xa_air_v_op_arg1(Oa) >= 0) andalso
                    (xa_air_v_op_arg1(Oa) =< 1152921504606846975) andalso
                    (not al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elideu64(St1))))) of
                    true -> xa_air_h2l_emit_dst(Dst, "val", "h.const", [Oa], nil, St1);
                    false ->
                        Vr = xa_word_u64_as_var(Oa, St1),
                        xa_word_u64_box_to(al_car(Vr), Dst, FixInP, nil, al_cdr(Vr))
                end;
                false -> case (Cname =:= "rt_b_u64_to_i64") of
                    true -> case ((xa_air_v_op_tag(Oa) =:= 'imm-i') andalso
                        al_truthy(xa_air_l_fixnum_fits(xa_air_v_op_arg1(Oa))) andalso
                        (not al_truthy(xa_sb_has_p(Dst, xa_air_h2l_st_elideu64(St1))))) of
                        true -> xa_air_h2l_emit_dst(Dst, "val", "h.const", [Oa], nil, St1);
                        false ->
                            Vr_1 = xa_word_u64_as_var(Oa, St1),
                            xa_word_u64_box_to(al_car(Vr_1), Dst, FixInP, true, al_cdr(Vr_1))
                    end;
                    false -> case (Cname =:= "rt_b_u64_not") of
                        true -> Rr = xa_air_h2l_emit_fresh("i64", "l.not", [Oa], St1),
                        xa_word_u64_box_to(al_car(Rr), Dst, nil, nil, al_cdr(Rr));
                        false -> Rr_1 = xa_air_h2l_emit_fresh("i64", "l.bswap", [Oa], St1),
                        xa_word_u64_box_to(al_car(Rr_1), Dst, nil, nil, al_cdr(Rr_1))
                    end
                end
            end;
        false ->
            Ra_1 = xa_word_u64_unbox_op(al_nth(1, Args), al_nth(1, OrigArgs), Kmap, Valtbl, Blocks, St),
            Rb = xa_word_u64_unbox_op(al_nth(2, Args), al_nth(2, OrigArgs), Kmap, Valtbl, Blocks, al_cdr(Ra_1)),
            Oa0 = al_car(Ra_1),
            Ob0 = al_car(Rb),
            St2 = al_cdr(Rb),
            Blop = xa_word_u64_bin_lop(Cname),
            Clop = xa_word_u64_cmp_lop(Cname),
            case (not (Blop =:= nil orelse Blop =:= [])) of
                true -> Fa0 = xa_word_u64_op_fix_p(al_nth(1, Args), Oa0, St),
                Fb0 = xa_word_u64_op_fix_p(al_nth(2, Args), Ob0, St),
                Comm = xa_str_in(Blop, "l.add", "l.mul", "l.umulh", "l.and", "l.or", "l.xor"),
                Sw = case al_truthy(Comm) of
                    true ->
                        ((xa_air_v_op_tag(Oa0) =:= 'imm-i') andalso (not (xa_air_v_op_tag(Ob0) =:= 'imm-i')));
                    false -> nil
                end,
                Oa_1 = case al_truthy(Sw) of
                    true -> Ob0;
                    false -> Oa0
                end,
                Ob = case al_truthy(Sw) of
                    true -> Oa0;
                    false -> Ob0
                end,
                Fa = case al_truthy(Sw) of
                    true -> Fb0;
                    false -> Fa0
                end,
                Fb = case al_truthy(Sw) of
                    true -> Fa0;
                    false -> Fb0
                end,
                Rr_2 = xa_air_h2l_emit_fresh("i64", Blop, [Oa_1, Ob], St2),
                xa_word_u64_box_to(
                    al_car(Rr_2),
                    Dst,
                    xa_word_u64_bin_fixsafe_p(Blop, Oa_1, Ob, Fa, Fb),
                    nil,
                    al_cdr(Rr_2)
                );
                false -> case (not (Clop =:= nil orelse Clop =:= [])) of
                    true -> Cr = xa_air_h2l_emit_fresh("b1", Clop, [Oa0, Ob0], St2),
                    Tv = xa_air_h2l_emit_fresh("val", "h.const", [['imm-t']], al_cdr(Cr)),
                    Nv = xa_air_h2l_emit_fresh("val", "h.const", [['imm-nil']], al_cdr(Tv)),
                    xa_air_h2l_emit_dst(
                        Dst,
                        "val",
                        "l.select",
                        [[var, al_car(Cr)], [var, al_car(Tv)], [var, al_car(Nv)]],
                        nil,
                        al_cdr(Nv)
                    );
                    false -> case ((Cname =:= "rt_b_u64_rotl") orelse (Cname =:= "rt_b_u64_rotr")) of
                        true -> xa_word_u64_emit_rot(Oa0, Ob0, (Cname =:= "rt_b_u64_rotl"), Dst, St2);
                        false -> case ((Cname =:= "rt_b_u64_div") orelse (Cname =:= "rt_b_u64_rem")) of
                            true -> xa_word_u64_emit_udiv(
                                case (Cname =:= "rt_b_u64_div") of
                                    true -> "l.udiv";
                                    false -> "l.urem"
                                end,
                                Oa0,
                                Ob0,
                                Dst,
                                St2
                            );
                            false -> Cop = case (Cname =:= "rt_b_u64_add_carry") of
                                true -> "l.add.c";
                                false -> "l.sub.c"
                            end,
                            Sv = xa_air_h2l_fresh_val(St2),
                            Cv = xa_air_h2l_fresh_val(al_cdr(Sv)),
                            S3 = xa_air_h2l_emit([[al_car(Sv), "i64"], [al_car(Cv), "b1"]], Cop, [Oa0, Ob0], nil, al_cdr(Cv)),
                            Zr = xa_air_h2l_emit_fresh("i64", "l.zext", [['imm-type', "i64"], [var, al_car(Cv)]], S3),
                            xa_word_u64_box_to(al_car(Zr), Dst, true, nil, al_cdr(Zr))
                        end
                    end
                end
            end
    end.

%% Format an AIR-L i64 operand (`var` or `imm-i`) into a canonical key string for intra-block carry CSE, or nil.
% local
xa_word_l_op_key(Op) ->
    Tg = xa_air_v_op_tag(Op),
    case (Tg =:= var) of
        true -> ("v:" ++ al_str(xa_air_v_op_arg1(Op)));
        false -> case (Tg =:= 'imm-i') of
            true -> ("i:" ++ al_str(xa_air_v_op_arg1(Op)));
            false -> nil
        end
    end.

%% Lexicographic string `<` helper (Stage-0 compliant) for commutative operand-key ordering.
% local
% -spec xa_word_l_str_lt(any(), any(), integer(), integer(), integer()) -> any().
xa_word_l_str_lt(A, B, I, Na, Nb) ->
    case (I >= Na) of
        true -> (Na < Nb);
        false -> case (I >= Nb) of
            true -> nil;
            false -> Ca = al_at(A, I),
            Cb = al_at(B, I),
            case (Ca < Cb) of
                true -> true;
                false -> case (Ca > Cb) of
                    true -> nil;
                    false -> xa_word_l_str_lt(A, B, al_wrap((I + 1)), Na, Nb)
                end
            end
        end
    end.

%% Canonical key for `(l.add|l.add.c a b)` (commutative) or `(l.sub|l.sub.c a b)` (ordered), or nil.
% local
xa_word_l_addc_key(AddP, A0, A1) ->
    K0 = xa_word_l_op_key(A0),
    K1 = xa_word_l_op_key(A1),
    case ((K0 =:= nil orelse K0 =:= []) orelse (K1 =:= nil orelse K1 =:= [])) of
        true -> nil;
        false -> case (al_truthy(AddP) andalso al_truthy(xa_word_l_str_lt(K1, K0, 0, al_len(K1), al_len(K0)))) of
            true -> ("a|" ++ (K1 ++ ("|" ++ K0)));
            false -> (case al_truthy(AddP) of
    true -> "a|";
    false -> "s|"
end ++ (K0 ++ ("|" ++ K1)))
        end
    end.

%% Zero-alloc scan: true when block vector contains any `l.add.c` or `l.sub.c` instruction.
% local
% -spec xa_word_l_has_addc_insts_p(list(), integer(), integer()) -> any().
xa_word_l_has_addc_insts_p(Insts, I, N) ->
    case (I >= N) of
        true -> nil;
        false ->
            Op = al_str(xa_air_inst_op(al_at(Insts, I))),
            case ((Op =:= "l.add.c") orelse (Op =:= "l.sub.c")) of
                true -> true;
                false -> xa_word_l_has_addc_insts_p(Insts, al_wrap((I + 1)), N)
            end
    end.

%% Zero-alloc scan across blocks `b..nb-1` for any `l.add.c` or `l.sub.c` instruction.
% local
% -spec xa_word_l_has_addc_blks_p(list(), integer(), integer()) -> any().
xa_word_l_has_addc_blks_p(Blocks, B, Nb) ->
    case (B >= Nb) of
        true -> nil;
        false -> case al_truthy(begin
            Is = xa_air_blk_insts(al_at(Blocks, B)),
            xa_word_l_has_addc_insts_p(Is, 0, al_len(Is))
        end) of
            true -> true;
            false -> xa_word_l_has_addc_blks_p(Blocks, al_wrap((B + 1)), Nb)
        end
    end.

%% Scan one block `insts[i..n)` for redundant `l.add`/`l.add.c` and `l.sub`/`l.sub.c` pairs sharing operands.
%% Returns `(drop-m repl-m subst chg)` where `drop-m` maps deleted indices and `repl-m` maps moved `l.add.c` indices.
% local
% -spec xa_word_l_cse_addc_scan(list(), integer(), integer(), any(), any(), any(), any(), any(), any()) -> any().
xa_word_l_cse_addc_scan(Insts, I, N, AddM, AvailM, DropM, ReplM, Subst, Chg) ->
    case (I >= N) of
        true -> [DropM, ReplM, Subst, Chg];
        false ->
            Ins = al_at(Insts, I),
            Op = al_str(xa_air_inst_op(Ins)),
            Dsts = xa_air_inst_dsts(Ins),
            Args = xa_air_inst_args(Ins),
            case (((Op =:= "l.add") orelse (Op =:= "l.sub")) andalso
                (is_list(Dsts) andalso Dsts =/= []) andalso
                al_null(al_cdr(Dsts)) andalso
                (al_str(xa_air_v_param_type(al_car(Dsts))) =:= "i64") andalso
                al_null(xa_air_inst_facts(Ins)) andalso
                (xa_list_len(Args) =:= 2)) of
                true -> Dn = xa_air_v_dst_name(al_car(Dsts)),
                K = xa_word_l_addc_key((Op =:= "l.add"), al_nth(0, Args), al_nth(1, Args)),
                Av = case (K =:= nil orelse K =:= []) of
                    true -> nil;
                    false -> maps:get(K, AvailM, nil)
                end,
                case (not (Av =:= nil orelse Av =:= [])) of
                    true -> xa_word_l_cse_addc_scan(
                        Insts,
                        al_wrap((I + 1)),
                        N,
                        AddM,
                        AvailM,
                        al_put(DropM, I, true),
                        ReplM,
                        al_put(Subst, Dn, [var, Av]),
                        true
                    );
                    false -> case (not (K =:= nil orelse K =:= [])) of
                        true -> xa_word_l_cse_addc_scan(
                            Insts,
                            al_wrap((I + 1)),
                            N,
                            al_put(AddM, K, al_cons(I, Dn)),
                            AvailM,
                            DropM,
                            ReplM,
                            Subst,
                            Chg
                        );
                        false -> xa_word_l_cse_addc_scan(Insts, al_wrap((I + 1)), N, AddM, AvailM, DropM, ReplM, Subst, Chg)
                    end
                end;
                false -> case (((Op =:= "l.add.c") orelse (Op =:= "l.sub.c")) andalso
                    (is_list(Dsts) andalso Dsts =/= []) andalso
                    al_pairp(al_cdr(Dsts)) andalso
                    al_null(al_cdr(al_cdr(Dsts))) andalso
                    (al_str(xa_air_v_param_type(al_nth(0, Dsts))) =:= "i64") andalso
                    (xa_list_len(Args) =:= 2)) of
                    true -> S2 = xa_air_v_dst_name(al_nth(0, Dsts)),
                    K_1 = xa_word_l_addc_key((Op =:= "l.add.c"), al_nth(0, Args), al_nth(1, Args)),
                    Prev = case (K_1 =:= nil orelse K_1 =:= []) of
                        true -> nil;
                        false -> maps:get(K_1, AddM, nil)
                    end,
                    case (Prev =:= nil orelse Prev =:= []) of
                        true ->
                            xa_word_l_cse_addc_scan(
                                Insts,
                                al_wrap((I + 1)),
                                N,
                                AddM,
                                case (K_1 =:= nil orelse K_1 =:= []) of
                                    true -> AvailM;
                                    false -> al_put(AvailM, K_1, S2)
                                end,
                                DropM,
                                ReplM,
                                Subst,
                                Chg
                            );
                        false ->
                            J = al_car(Prev),
                            S1 = al_cdr(Prev),
                            Add1 = maps:remove(K_1, AddM),
                            case (not al_truthy(xa_air_opt_l_fabs_insts_has_p(Insts, al_wrap((J + 1)), I, S1))) of
                                true ->
                                    xa_word_l_cse_addc_scan(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Add1,
                                        al_put(AvailM, K_1, S2),
                                        al_put(DropM, J, true),
                                        ReplM,
                                        al_put(Subst, S1, [var, S2]),
                                        true
                                    );
                                false ->
                                    Moved = xa_air_mk_inst(
                                        [[S1, "i64"], al_nth(1, Dsts)],
                                        Op,
                                        Args,
                                        xa_air_inst_facts(Ins),
                                        xa_air_inst_src(Ins),
                                        xa_air_inst_attrs(Ins)
                                    ),
                                    xa_word_l_cse_addc_scan(
                                        Insts,
                                        al_wrap((I + 1)),
                                        N,
                                        Add1,
                                        al_put(AvailM, K_1, S1),
                                        al_put(DropM, I, true),
                                        al_put(ReplM, J, Moved),
                                        al_put(Subst, S2, [var, S1]),
                                        true
                                    )
                            end
                    end;
                    false -> xa_word_l_cse_addc_scan(Insts, al_wrap((I + 1)), N, AddM, AvailM, DropM, ReplM, Subst, Chg)
                end
            end
    end.

%% Rebuild one block's instructions after `xa-word-l-cse-addc-scan`.
% local
% -spec xa_word_l_cse_addc_rebuild(list(), integer(), integer(), any(), any(), any()) -> any().
xa_word_l_cse_addc_rebuild(Insts, I, N, DropM, ReplM, Acc) ->
    case (I >= N) of
        true -> xa_air_list_to_vec(lists:reverse(Acc));
        false -> case maps:is_key(I, DropM) of
            true -> xa_word_l_cse_addc_rebuild(Insts, al_wrap((I + 1)), N, DropM, ReplM, Acc);
            false -> case maps:is_key(I, ReplM) of
                true -> xa_word_l_cse_addc_rebuild(
                    Insts,
                    al_wrap((I + 1)),
                    N,
                    DropM,
                    ReplM,
                    al_cons(maps:get(I, ReplM, nil), Acc)
                );
                false -> xa_word_l_cse_addc_rebuild(Insts, al_wrap((I + 1)), N, DropM, ReplM, al_cons(al_at(Insts, I), Acc))
            end
        end
    end.

%% Walk blocks `b..nb-1`, fusing redundant `l.add`+`l.add.c` and `l.sub`+`l.sub.c` pairs in place.
% local
% -spec xa_word_l_cse_addc_blks(list(), integer(), integer(), any(), any(), any()) -> any().
xa_word_l_cse_addc_blks(Blocks, B, Nb, Subst, Acc, Chg) ->
    case (B >= Nb) of
        true ->
            [
                case al_truthy(Chg) of
                    true -> xa_air_list_to_vec(lists:reverse(Acc));
                    false -> Blocks
                end,
                Subst,
                Chg
            ];
        false ->
            Blk = al_at(Blocks, B),
            Insts = xa_air_blk_insts(Blk),
            Ni = al_len(Insts),
            Sr = case al_truthy(xa_word_l_has_addc_insts_p(Insts, 0, Ni)) of
                true -> xa_word_l_cse_addc_scan(Insts, 0, Ni, #{}, #{}, #{}, #{}, Subst, nil);
                false -> [#{}, #{}, Subst, nil]
            end,
            case al_truthy(al_nth(3, Sr)) of
                true ->
                    Nblk = xa_air_mk_blk(
                        xa_air_blk_id(Blk),
                        xa_air_blk_name(Blk),
                        xa_air_blk_params(Blk),
                        xa_word_l_cse_addc_rebuild(Insts, 0, Ni, al_nth(0, Sr), al_nth(1, Sr), nil),
                        xa_air_blk_term(Blk),
                        xa_air_blk_attrs(Blk)
                    ),
                    xa_word_l_cse_addc_blks(Blocks, al_wrap((B + 1)), Nb, al_nth(2, Sr), al_cons(Nblk, Acc), true);
                false -> xa_word_l_cse_addc_blks(Blocks, al_wrap((B + 1)), Nb, Subst, al_cons(Blk, Acc), Chg)
            end
    end.

%% Function-level CSE pass eliminating duplicate `l.add`/`l.sub` paired with `l.add.c`/`l.sub.c` on the same operands.
xa_word_l_cse_addc_fn(Fn) ->
    Blocks = xa_air_fn_blocks(Fn),
    Nb = case (is_tuple(Blocks) andalso element(1, Blocks) =:= al_vec) of
        true -> al_len(Blocks);
        false -> 0
    end,
    case (not al_truthy(xa_word_l_has_addc_blks_p(Blocks, 0, Nb))) of
        true -> Fn;
        false ->
            R = xa_word_l_cse_addc_blks(Blocks, 0, Nb, #{}, nil, nil),
            case (not al_truthy(al_nth(2, R))) of
                true -> Fn;
                false ->
                    Bs0 = al_nth(0, R),
                    Sub = al_nth(1, R),
                    Bs1 = case (al_len(Sub) =:= 0) of
                        true -> Bs0;
                        false -> xa_air_opt_apply_subst_blks(Bs0, 0, al_len(Bs0), Sub, nil)
                    end,
                    xa_air_opt_rebuild_fn(Fn, Bs1)
            end
    end.

%% Strength-reduce `l.umulh` on constant operands: exact constant fold, 0/1 -> 0, or 2^k (1..63) -> `l.shr x (64 - k)`.
%% Returns `(list 'const rv)`, `(list 'shr x-op shift)`, or nil.
xa_word_l_sr_umulh(A0, A1, Ca, Cb) ->
    case ((not (Ca =:= nil orelse Ca =:= [])) andalso
        (not (Cb =:= nil orelse Cb =:= [])) andalso
        al_truthy(xa_air_opt_kb_word_p(al_cdr(Ca))) andalso
        al_truthy(xa_air_opt_kb_word_p(al_cdr(Cb)))) of
        true -> Ua = xa_air_opt_u64_wrap(al_cdr(Ca)),
        Ub = xa_air_opt_u64_wrap(al_cdr(Cb)),
        [const, xa_air_opt_i64_wrap(al_div((Ua * Ub), 18446744073709551616))];
        false -> case (((not (Cb =:= nil orelse Cb =:= [])) andalso al_truthy(xa_air_opt_kb_word_p(al_cdr(Cb)))) orelse
            ((not (Ca =:= nil orelse Ca =:= [])) andalso al_truthy(xa_air_opt_kb_word_p(al_cdr(Ca))))) of
            true -> RightP = case (not (Cb =:= nil orelse Cb =:= [])) of
                true ->
                    xa_air_opt_kb_word_p(al_cdr(Cb));
                false -> nil
            end,
            XOp = case al_truthy(RightP) of
                true -> A0;
                false -> A1
            end,
            Uc = xa_air_opt_u64_wrap(
                case al_truthy(RightP) of
                    true -> al_cdr(Cb);
                    false -> al_cdr(Ca)
                end
            ),
            case ((Uc == 0) orelse (Uc == 1)) of
                true -> [const, 0];
                false -> K = xa_air_opt_u64_pow2_exp(Uc),
                case ((K >= 1) andalso (K =< 63)) of
                    true -> [shr, XOp, al_wrap((64 - K))];
                    false -> nil
                end
            end;
            false -> nil
        end
    end.

%% Fold `(l.loadx (type T) base (l.add idx (i k)) (i sc) [(i d)])` to `(l.loadx (type T) base idx (i sc) (i k*sc+d))`
%% whenever `def-m` proves `idx + k` and `0 <= k*sc + d <= 2^31 - 1` (valid on x86-64, AArch64 and Wasm32).
xa_word_l_fold_loadx_add(Dsts, Args, Facts, Isrc, Attrs, DefM) ->
    N = xa_list_len(Args),
    case ((N < 4) orelse
        (N > 5) orelse
        (not (xa_air_v_op_tag(al_nth(0, Args)) =:= 'imm-type')) orelse
        (not (xa_air_v_op_tag(al_nth(2, Args)) =:= var)) orelse
        (not (xa_air_v_op_tag(al_nth(3, Args)) =:= 'imm-i'))) of
        true -> nil;
        false ->
            Di = maps:get(xa_air_v_op_arg1(al_nth(2, Args)), DefM, nil),
            case ((Di =:= nil orelse Di =:= []) orelse
                (not (al_car(Di) =:= 'add-imm')) orelse
                (not (xa_air_v_op_tag(al_nth(1, Di)) =:= var))) of
                true -> nil;
                false ->
                    K = al_nth(2, Di),
                    Sc = xa_air_v_op_arg1(al_nth(3, Args)),
                    D = case (N =:= 5) of
                        true ->
                            case (xa_air_v_op_tag(al_nth(4, Args)) =:= 'imm-i') of
                                true -> xa_air_v_op_arg1(al_nth(4, Args));
                                false -> nil
                            end;
                        false -> 0
                    end,
                    case ((D =:= nil orelse D =:= []) orelse
                        (not is_number(K)) orelse
                        is_float(K) orelse
                        (not is_number(Sc)) orelse
                        (Sc < 1) orelse
                        (Sc > 8) orelse
                        (K < -268435456) orelse
                        (K > 268435456)) of
                        true -> nil;
                        false ->
                            Comb = ((K * Sc) + D),
                            case ((Comb >= 0) andalso (Comb =< 2147483647)) of
                                true ->
                                    xa_air_mk_inst(
                                        Dsts,
                                        "l.loadx",
                                        [al_nth(0, Args), al_nth(1, Args), al_nth(1, Di), al_nth(3, Args), ['imm-i', Comb]],
                                        Facts,
                                        Isrc,
                                        Attrs
                                    );
                                false -> nil
                            end
                    end
            end
    end.

%% Check whether every incoming edge slot `j` passes either `(var pname)` or one agreeing `(imm-i K)` constant.
%% Returns `(list 'imm-i K)` when all non-self incoming values match, or nil.
xa_word_l_sc_check_imm(Edges, J, Pname, Rep) ->
    case (Edges =:= nil orelse Edges =:= []) of
        true -> Rep;
        false ->
            Arg = al_nth(J, al_car(Edges)),
            Tg = xa_air_v_op_tag(Arg),
            case ((Tg =:= var) andalso (xa_air_v_op_arg1(Arg) =:= Pname)) of
                true -> xa_word_l_sc_check_imm(al_cdr(Edges), J, Pname, Rep);
                false -> case (Tg =:= 'imm-i') of
                    true -> case (Rep =:= nil orelse Rep =:= []) of
                        true -> xa_word_l_sc_check_imm(al_cdr(Edges), J, Pname, Arg);
                        false -> case (Rep =:= Arg) of
                            true -> xa_word_l_sc_check_imm(al_cdr(Edges), J, Pname, Rep);
                            false -> nil
                        end
                    end;
                    false -> nil
                end
            end
    end.

%% Strength-reduction step for `l.umulh` inside `xa-air-opt-l-sr-insts`: folds constant pairs, 0/1 -> 0, or 2^k -> `l.shr`.
% -spec xa_word_l_sr_umulh_step(list(), integer(), integer(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any(), any()) -> any().
xa_word_l_sr_umulh_step(Insts, I, N, Valtbl, Blocks, Tag0M, Ci64M, Cb1M, NotB1M, DefM, Subst, Ext1, TmpId, Acc, Chg, AccKeep, NchgKeep, D0, Dsts, A0, A1, Ca, Cb, Facts, Isrc, Attrs, Fit61M, AllocM, Fstore1) ->
    Ur = xa_word_l_sr_umulh(A0, A1, Ca, Cb),
    case (Ur =:= nil orelse Ur =:= []) of
        true -> xa_air_opt_l_sr_insts(
            Insts,
            al_wrap((I + 1)),
            N,
            Valtbl,
            Blocks,
            Tag0M,
            Ci64M,
            Cb1M,
            NotB1M,
            DefM,
            Subst,
            Ext1,
            TmpId,
            AccKeep,
            NchgKeep
        );
        false -> case (al_car(Ur) =:= const) of
            true -> Rv = al_nth(1, Ur),
            Nins = xa_air_mk_inst(Dsts, "l.add", [['imm-i', Rv], ['imm-i', 0]], Facts, Isrc, Attrs),
            Nsubst = al_put(Subst, D0, ['imm-i', Rv]),
            Nci64 = al_put(Ci64M, D0, Rv),
            Ntag0 = case (al_mod(Rv, 8) == 0) of
                true -> al_put(Tag0M, D0, true);
                false -> Tag0M
            end,
            Nfit = case al_truthy(xa_air_l_fixnum_fits(Rv)) of
                true -> al_put(Fit61M, D0, true);
                false -> Fit61M
            end,
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Ntag0,
                Nci64,
                Cb1M,
                NotB1M,
                DefM,
                Nsubst,
                [Nfit, AllocM, Fstore1],
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins, Acc, Chg, true),
                true
            );
            false -> Nins_1 = xa_air_mk_inst(Dsts, "l.shr", [al_nth(1, Ur), ['imm-i', al_nth(2, Ur)]], Facts, Isrc, Attrs),
            xa_air_opt_l_sr_insts(
                Insts,
                al_wrap((I + 1)),
                N,
                Valtbl,
                Blocks,
                Tag0M,
                Ci64M,
                Cb1M,
                NotB1M,
                DefM,
                Subst,
                Ext1,
                TmpId,
                xa_air_opt_l_sr_acc(Insts, I, Nins_1, Acc, Chg, true),
                true
            )
        end
    end.

%% Reject replacing a block parameter carrying a `(kind K)` or `(tag T)` fact with an AIR-H `h.check` or
%% `h.refine` dst whose SSA name H2L may substitute back to its unrefined operand (erasing the fact before AIR-L).
% local
xa_word_l_sc_hcheck_loss_p(Pfacts, Vfacts, Ve) ->
    case (xa_list_len(Ve) >= 6) of
        true ->
            case al_truthy(begin
                Op = al_str(al_nth(5, Ve)),
                ((Op =:= "h.check") orelse (Op =:= "h.refine"))
            end) of
                true ->
                    case xa_air_opt_tags_has_p(Pfacts, "kind") of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            case xa_air_opt_tags_has_p(Pfacts, "tag") of
                                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                                _ ->
                                    case xa_air_opt_tags_has_p(Vfacts, "kind") of
                                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                                        _ ->
                                            xa_air_opt_tags_has_p(Vfacts, "tag")
                                    end
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Resolve one block parameter `p` to an invariant dominating `'var` or an agreeing `'imm-i` constant (for raw `i64`
%% params without facts), or nil if non-trivial.
xa_word_l_sc_resolve_param(Pname, Pty, Pfacts, Vfacts, Edges, J, BpSet, BRpo, RpoNum, Valtbl, OrigBlocks, MutM, Subst) ->
    case (al_truthy(xa_air_opt_l_sc_protected_fact_p(Pfacts)) orelse
        al_truthy(xa_air_opt_l_sc_protected_fact_p(Vfacts))) of
        true -> nil;
        false ->
            Rep = xa_air_opt_l_sc_check_param(Edges, J, Pname, nil),
            case ((not (Rep =:= nil orelse Rep =:= [])) andalso (not maps:is_key(Rep, BpSet))) of
                true -> RootOp = xa_air_opt_subst_resolve([var, Rep], Subst, 0),
                RootNm = case ((is_list(RootOp) andalso RootOp =/= []) andalso (al_car(RootOp) =:= var)) of
                    true -> al_car(al_cdr(RootOp));
                    false -> nil
                end,
                Ve = case ((not (RootNm =:= nil orelse RootNm =:= [])) andalso (not maps:is_key(RootNm, BpSet))) of
                    true -> maps:get(RootNm, Valtbl, nil);
                    false -> nil
                end,
                DefRpo = case (Ve =:= nil orelse Ve =:= []) of
                    true -> nil;
                    false -> xa_air_opt_rn_get(RpoNum, al_nth(3, Ve))
                end,
                case ((not (Ve =:= nil orelse Ve =:= [])) andalso
                    (not (DefRpo =:= nil orelse DefRpo =:= [])) andalso
                    (DefRpo < BRpo) andalso
                    al_truthy(xa_air_type_eq_p(Pty, al_nth(1, Ve))) andalso
                    al_truthy(xa_air_opt_l_sc_facts_compat_p(Pfacts, al_nth(2, Ve))) andalso
                    al_truthy(xa_air_opt_l_sc_facts_compat_p(Vfacts, al_nth(2, Ve))) andalso
                    (not al_truthy(xa_air_opt_tags_has_p(al_nth(2, Ve), "unique"))) andalso
                    (not al_truthy(xa_air_opt_tags_has_p(al_nth(2, Ve), "young"))) andalso
                    (not al_truthy(xa_word_l_sc_hcheck_loss_p(Pfacts, Vfacts, Ve))) andalso
                    al_truthy(xa_air_opt_l_sc_imm_ok_p(Pname, RootNm, Ve, Valtbl, OrigBlocks, MutM))) of
                    true -> RootOp;
                    false -> case ((is_list(RootOp) andalso RootOp =/= []) andalso
                        (al_car(RootOp) =:= 'imm-i') andalso
                        (al_str(Pty) =:= "i64") andalso
                        (Pfacts =:= nil orelse Pfacts =:= []) andalso
                        (Vfacts =:= nil orelse Vfacts =:= [])) of
                        true -> RootOp;
                        false -> nil
                    end
                end;
                false -> case ((al_str(Pty) =:= "i64") andalso
                    (Pfacts =:= nil orelse Pfacts =:= []) andalso
                    (Vfacts =:= nil orelse Vfacts =:= [])) of
                    true -> xa_word_l_sc_check_imm(Edges, J, Pname, nil);
                    false -> nil
                end
            end
    end.

%% Track constant fixnum pass-through for `call.rt rt_b_u64` (`[0, 2^60 - 1]`) and `rt_b_u64_to_i64` in AIR-H caller
%% constant propagation (`xa-air-opt-kd-caller-consts`).
xa_word_kd_caller_u64_const(Dn, Args, Cm) ->
    case (not ((is_list(Args) andalso Args =/= []) andalso
        al_pairp(al_cdr(Args)) andalso
        al_null(al_cdr(al_cdr(Args))) andalso
        (xa_air_v_op_tag(al_car(Args)) =:= 'imm-sym') andalso
        (xa_air_v_op_tag(al_car(al_cdr(Args))) =:= var))) of
        true -> Cm;
        false ->
            Nm = al_str(xa_air_v_op_arg1(al_car(Args))),
            R = maps:get(xa_air_v_op_arg1(al_car(al_cdr(Args))), Cm, nil),
            case ((is_list(R) andalso R =/= []) andalso
                (al_car(R) == al_cdr(R)) andalso
                (al_mod(al_car(R), 8) == 0) andalso
                ((Nm =:= "rt_b_u64_to_i64") orelse
                    ((Nm =:= "rt_b_u64") andalso (al_car(R) >= 0) andalso (al_car(R) =< 9223372036854775800)))) of
                true -> al_put(Cm, Dn, R);
                false -> Cm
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

