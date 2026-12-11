% [Alien pure view (erlang) | 78 fns, 0 structs | 0 effectful]
-module(alien_mod).
-export([xa_word_builtin_info/1, xa_word_push_p/1, xa_word_pushf_p/1, xa_word_pure2_p/1, xa_word_f64load_p/1, xa_word_case_p/1, xa_word_xxh_p/1, xa_word_aead4_p/1, xa_word_keccak_p/2, xa_word_sha512_p/1, xa_word_blake2b_p/2, xa_word_sha1_p/2, xa_word_hmac_keyed_p/2, xa_word_modexp_p/2, xa_word_ret_type/2, xa_word_arg_type/3, xa_word_rt_f64_p/1, xa_word_rt_bitop_p/1, xa_word_bitop_lop/1, xa_word_rt_bits_p/1, xa_word_rt_kind/1, xa_word_strbuf_rt_p/1, xa_word_rt_kind_fact/1, xa_word_rt_fix_p/1, xa_word_rt_fixres_p/1, xa_word_rt_nogc_p/1, xa_word_rt_arity2_p/1, xa_word_rt_arity1_p/1, xa_word_ntt_rt_p/1, xa_word_rt_arity3_p/1, xa_word_rt_arity5_p/1, xa_word_rt_arity6_p/1, xa_word_rt_arity7_p/1, xa_word_rt_arity8_p/1, xa_word_rt_arity4_p/1, xa_word_abi_arity_ok_p/2, xa_word_abi_selftest/0, xa_word_push_rt_width/1, xa_word_pushf_rt_width/1, xa_word_u8load_width/1, xa_word_u8set_width/1, xa_word_load_rt_kind/1, xa_air_h2l_word_p/7, xa_air_h2l_word_pushf_p/4, xa_air_h2l_word_emit/10, xa_air_h2l_word_emit_mulhi/8, xa_air_h2l_word_guard/5, xa_air_h2l_word_owner_guard/4, xa_air_h2l_word_push_store/5, xa_air_h2l_word_emit_push/7, xa_air_h2l_word_push_val/6, xa_air_h2l_word_push_raw/4, xa_air_h2l_word_push_cold/3, xa_air_h2l_word_span/1, xa_air_h2l_word_mem/1, xa_air_h2l_word_value/4, xa_air_h2l_word_str_guards/7, xa_air_h2l_word_fix_check/6, xa_air_h2l_emit_str_word/10, xa_air_h2l_word_emit_wide/10, xa_air_h2l_word_bounds_tr/7, xa_air_h2l_word_guard_trap/8, xa_air_h2l_word_raw_idx/4, xa_air_h2l_word_bounds/7, xa_air_h2l_word_f64_p/3, xa_air_h2l_word_f64_load/5, xa_air_h2l_word_emit_f64/12, xa_air_h2l_word_f2b_p/4, xa_air_h2l_word_emit_f2b/4, xa_air_h2l_word_b2f_p/3, xa_air_h2l_word_b2f_big/5, xa_air_h2l_word_emit_b2f/6, xa_air_h2l_word_bitop_p/4, xa_air_h2l_word_emit_bitop/5, xa_air_h2l_word_u8load_raw/5, xa_air_h2l_word_emit_u8load/9, xa_air_h2l_word_u8set_store/6, xa_air_h2l_word_emit_u8set/8]).

%% Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
%% entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
xa_word_builtin_info(Name) ->
    case (Name =:= "bytes-u16-at") of
        true -> [2, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"];
        false -> case (Name =:= "bytes-u56-at") of
            true -> [2, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"];
            false -> case (Name =:= "bytes-u16be-at") of
                true -> [2, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"];
                false -> case (Name =:= "bytes-u32be-at") of
                    true -> [2, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"];
                    false -> case (Name =:= "fxmulhi") of
                        true -> [2, "rt_b_fxmulhi", "rt_clo_fxmulhi"];
                        false -> case (Name =:= "strbuf-push-u16!") of
                            true -> [2, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"];
                            false -> case (Name =:= "strbuf-push-u32!") of
                                true -> [2, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"];
                                false -> case (Name =:= "strbuf-push-u56!") of
                                    true -> [2, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"];
                                    false -> case (Name =:= "strbuf-push-u64!") of
                                        true -> [2, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"];
                                        false -> case (Name =:= "bytes-f64-at") of
                                            true -> [2, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"];
                                            false -> case (Name =:= "bytes-f32-at") of
                                                true -> [2, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"];
                                                false -> case (Name =:= "bytes-f64be-at") of
                                                    true -> [2, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"];
                                                    false -> case (Name =:= "f64-vec-make") of
                                                        true -> [2, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"];
                                                        false -> case (Name =:= "vec-make") of
                                                            true -> [2, "rt_b_vec_make", "rt_clo_vec_make"];
                                                            false -> case (Name =:= "bytes-ascii-upcase") of
                                                                true -> [1, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"];
                                                                false -> case (Name =:= "bytes-ascii-downcase") of
                                                                    true -> [1, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"];
                                                                    false -> case (Name =:= "bytes-xxh32") of
                                                                        true -> [4, "rt_b_bytes_xxh32", "rt_clo_bytes_xxh32"];
                                                                        false -> case (Name =:= "bytes-xxh64") of
                                                                            true -> [4, "rt_b_bytes_xxh64", "rt_clo_bytes_xxh64"];
                                                                            false -> case (Name =:= "bytes-xxh64-low") of
                                                                                true -> [4, "rt_b_bytes_xxh64_low", "rt_clo_bytes_xxh64_low"];
                                                                                false -> case (Name =:= "strbuf-push-f64!") of
                                                                                    true -> [2, "rt_b_strbuf_push_f64", "rt_clo_strbuf_push_f64"];
                                                                                    false -> case (Name =:= "strbuf-push-f32!") of
                                                                                        true -> [2, "rt_b_strbuf_push_f32", "rt_clo_strbuf_push_f32"];
                                                                                        false -> case (Name =:= "bytes-aes128-ecb-block") of
                                                                                            true -> [2, "rt_b_bytes_aes128_ecb_block", "rt_clo_bytes_aes128_ecb_block"];
                                                                                            false -> case (Name =:= "bytes-aes128-gcm-seal") of
                                                                                                true -> [4, "rt_b_bytes_aes128_gcm_seal", "rt_clo_bytes_aes128_gcm_seal"];
                                                                                                false -> case (Name =:= "bytes-aes128-gcm-open") of
                                                                                                    true -> [4, "rt_b_bytes_aes128_gcm_open", "rt_clo_bytes_aes128_gcm_open"];
                                                                                                    false -> case (Name =:= "bytes-aes256-gcm-seal") of
                                                                                                        true -> [4, "rt_b_bytes_aes256_gcm_seal", "rt_clo_bytes_aes256_gcm_seal"];
                                                                                                        false -> case (Name =:= "bytes-aes256-gcm-open") of
                                                                                                            true -> [4, "rt_b_bytes_aes256_gcm_open", "rt_clo_bytes_aes256_gcm_open"];
                                                                                                            false -> case (Name =:= "bytes-aes128-gcm-seal-iv") of
                                                                                                                true -> [4, "rt_b_bytes_aes128_gcm_seal_iv", "rt_clo_bytes_aes128_gcm_seal_iv"];
                                                                                                                false -> case (Name =:= "bytes-aes128-gcm-open-iv") of
                                                                                                                    true -> [4, "rt_b_bytes_aes128_gcm_open_iv", "rt_clo_bytes_aes128_gcm_open_iv"];
                                                                                                                    false -> case (Name =:= "bytes-aes256-gcm-seal-iv") of
                                                                                                                        true -> [4, "rt_b_bytes_aes256_gcm_seal_iv", "rt_clo_bytes_aes256_gcm_seal_iv"];
                                                                                                                        false -> case (Name =:= "bytes-aes256-gcm-open-iv") of
                                                                                                                            true -> [4, "rt_b_bytes_aes256_gcm_open_iv", "rt_clo_bytes_aes256_gcm_open_iv"];
                                                                                                                            false -> case (Name =:= "bytes-chacha20-poly1305-seal") of
                                                                                                                                true -> [4, "rt_b_bytes_chacha20_poly1305_seal", "rt_clo_bytes_chacha20_poly1305_seal"];
                                                                                                                                false -> case (Name =:= "bytes-chacha20-poly1305-open") of
                                                                                                                                    true -> [4, "rt_b_bytes_chacha20_poly1305_open", "rt_clo_bytes_chacha20_poly1305_open"];
                                                                                                                                    false -> case (Name =:= "bytes-aes256-gcm-siv-seal") of
                                                                                                                                        true -> [4, "rt_b_bytes_aes256_gcm_siv_seal", "rt_clo_bytes_aes256_gcm_siv_seal"];
                                                                                                                                        false -> case (Name =:= "bytes-aes256-gcm-siv-open") of
                                                                                                                                            true -> [4, "rt_b_bytes_aes256_gcm_siv_open", "rt_clo_bytes_aes256_gcm_siv_open"];
                                                                                                                                            false -> case (Name =:= "secret-slot-from-bytes") of
                                                                                                                                                true -> [1, "rt_b_secret_slot_from_bytes", "rt_clo_secret_slot_from_bytes"];
                                                                                                                                                false -> case (Name =:= "secret-slot-random") of
                                                                                                                                                    true -> [1, "rt_b_secret_slot_random", "rt_clo_secret_slot_random"];
                                                                                                                                                    false -> case (Name =:= "secret-slot-len") of
                                                                                                                                                        true -> [1, "rt_b_secret_slot_len", "rt_clo_secret_slot_len"];
                                                                                                                                                        false -> case (Name =:= "secret-slot-live-p") of
                                                                                                                                                            true -> [1, "rt_b_secret_slot_live_p", "rt_clo_secret_slot_live_p"];
                                                                                                                                                            false -> case (Name =:= "secret-slot-slice") of
                                                                                                                                                                true -> [3, "rt_b_secret_slot_slice", "rt_clo_secret_slot_slice"];
                                                                                                                                                                false -> case (Name =:= "secret-slot-concat") of
                                                                                                                                                                    true -> [2, "rt_b_secret_slot_concat", "rt_clo_secret_slot_concat"];
                                                                                                                                                                    false -> case (Name =:= "secret-slot-wipe!") of
                                                                                                                                                                        true -> [1, "rt_b_secret_slot_wipe", "rt_clo_secret_slot_wipe"];
                                                                                                                                                                        false -> case (Name =:= "secret-slot-aead-seal") of
                                                                                                                                                                            true -> [5, "rt_b_secret_slot_aead_seal", "rt_clo_secret_slot_aead_seal"];
                                                                                                                                                                            false -> case (Name =:= "secret-slot-aead-open") of
                                                                                                                                                                                true -> [5, "rt_b_secret_slot_aead_open", "rt_clo_secret_slot_aead_open"];
                                                                                                                                                                                false -> case (Name =:= "secret-slot-aead-seal-into") of
                                                                                                                                                                                    true -> [7, "rt_b_secret_slot_aead_seal_into", "rt_clo_secret_slot_aead_seal_into"];
                                                                                                                                                                                    false -> case (Name =:= "secret-slot-aead-open-into") of
                                                                                                                                                                                        true -> [7, "rt_b_secret_slot_aead_open_into", "rt_clo_secret_slot_aead_open_into"];
                                                                                                                                                                                        false -> case (Name =:= "secret-slot-hmac-into") of
                                                                                                                                                                                            true -> [3, "rt_b_secret_slot_hmac_into", "rt_clo_secret_slot_hmac_into"];
                                                                                                                                                                                            false -> case (Name =:= "secret-slot-hkdf-expand") of
                                                                                                                                                                                                true -> [4, "rt_b_secret_slot_hkdf_expand", "rt_clo_secret_slot_hkdf_expand"];
                                                                                                                                                                                                false -> case (Name =:= "secret-slot-hkdf-iv12") of
                                                                                                                                                                                                    true -> [3, "rt_b_secret_slot_hkdf_iv12", "rt_clo_secret_slot_hkdf_iv12"];
                                                                                                                                                                                                    false -> case (Name =:= "secret-slot-aes128-ecb") of
                                                                                                                                                                                                        true -> [2, "rt_b_secret_slot_aes128_ecb", "rt_clo_secret_slot_aes128_ecb"];
                                                                                                                                                                                                        false -> case (Name =:= "secret-slot-ct-eq") of
                                                                                                                                                                                                            true -> [2, "rt_b_secret_slot_ct_eq", "rt_clo_secret_slot_ct_eq"];
                                                                                                                                                                                                            false -> case (Name =:= "bytes-keccak-f1600") of
                                                                                                                                                                                                                true -> [1, "rt_b_bytes_keccak_f1600", "rt_clo_bytes_keccak_f1600"];
                                                                                                                                                                                                                false -> case (Name =:= "bytes-sha512") of
                                                                                                                                                                                                                    true -> [1, "rt_b_bytes_sha512", "rt_clo_bytes_sha512"];
                                                                                                                                                                                                                    false -> case (Name =:= "bytes-sha384") of
                                                                                                                                                                                                                        true -> [1, "rt_b_bytes_sha384", "rt_clo_bytes_sha384"];
                                                                                                                                                                                                                        false -> case (Name =:= "bytes-sha1") of
                                                                                                                                                                                                                            true -> [1, "rt_b_bytes_sha1", "rt_clo_bytes_sha1"];
                                                                                                                                                                                                                            false -> case (Name =:= "bytes-hmac-sha1") of
                                                                                                                                                                                                                                true -> [2, "rt_b_bytes_hmac_sha1", "rt_clo_bytes_hmac_sha1"];
                                                                                                                                                                                                                                false -> case (Name =:= "bytes-hmac-sha256-init") of
                                                                                                                                                                                                                                    true -> [1, "rt_b_bytes_hmac_sha256_init", "rt_clo_bytes_hmac_sha256_init"];
                                                                                                                                                                                                                                    false -> case (Name =:= "bytes-hmac-sha256-mac") of
                                                                                                                                                                                                                                        true -> [2, "rt_b_bytes_hmac_sha256_mac", "rt_clo_bytes_hmac_sha256_mac"];
                                                                                                                                                                                                                                        false -> case (Name =:= "bytes-blake2b") of
                                                                                                                                                                                                                                            true -> [3, "rt_b_bytes_blake2b", "rt_clo_bytes_blake2b"];
                                                                                                                                                                                                                                            false -> case (Name =:= "bytes-blake2b-param") of
                                                                                                                                                                                                                                                true -> [5, "rt_b_bytes_blake2b_param", "rt_clo_bytes_blake2b_param"];
                                                                                                                                                                                                                                                false -> case (Name =:= "bytes-modexp-ct") of
                                                                                                                                                                                                                                                    true -> [3, "rt_b_bytes_modexp_ct", "rt_clo_bytes_modexp_ct"];
                                                                                                                                                                                                                                                    false -> case (Name =:= "bytes-keccak-absorb") of
                                                                                                                                                                                                                                                        true -> [3, "rt_b_bytes_keccak_absorb", "rt_clo_bytes_keccak_absorb"];
                                                                                                                                                                                                                                                        false -> case (Name =:= "bytes-keccak-sponge") of
                                                                                                                                                                                                                                                            true -> [4, "rt_b_bytes_keccak_sponge", "rt_clo_bytes_keccak_sponge"];
                                                                                                                                                                                                                                                            false -> case (Name =:= "bytes-keccak-f1600-4x") of
                                                                                                                                                                                                                                                                true -> [1, "rt_b_bytes_keccak_f1600_4x", "rt_clo_bytes_keccak_f1600_4x"];
                                                                                                                                                                                                                                                                false -> case (Name =:= "bytes-keccak-xof4x") of
                                                                                                                                                                                                                                                                    true -> [4, "rt_b_bytes_keccak_xof4x", "rt_clo_bytes_keccak_xof4x"];
                                                                                                                                                                                                                                                                    false -> case (Name =:= "f64->bits") of
                                                                                                                                                                                                                                                                        true -> [1, "rt_b_f64_to_bits", "rt_clo_f64_to_bits"];
                                                                                                                                                                                                                                                                        false -> case (Name =:= "bits->f64") of
                                                                                                                                                                                                                                                                            true -> [1, "rt_b_bits_to_f64", "rt_clo_bits_to_f64"];
                                                                                                                                                                                                                                                                            false -> case (Name =:= "f16-bits->f32") of
                                                                                                                                                                                                                                                                                true -> [1, "rt_b_f16_bits_to_f32", "rt_clo_f16_bits_to_f32"];
                                                                                                                                                                                                                                                                                false -> case (Name =:= "f32->f16-bits") of
                                                                                                                                                                                                                                                                                    true -> [1, "rt_b_f32_to_f16_bits", "rt_clo_f32_to_f16_bits"];
                                                                                                                                                                                                                                                                                    false -> case (Name =:= "i64-popcnt") of
                                                                                                                                                                                                                                                                                        true -> [1, "rt_b_i64_popcnt", "rt_clo_i64_popcnt"];
                                                                                                                                                                                                                                                                                        false -> case (Name =:= "i64-ctz") of
                                                                                                                                                                                                                                                                                            true -> [1, "rt_b_i64_ctz", "rt_clo_i64_ctz"];
                                                                                                                                                                                                                                                                                            false -> case (Name =:= "i64-clz") of
                                                                                                                                                                                                                                                                                                true -> [1, "rt_b_i64_clz", "rt_clo_i64_clz"];
                                                                                                                                                                                                                                                                                                false -> case (Name =:= "crc32-ieee-str") of
                                                                                                                                                                                                                                                                                                    true -> [4, "rt_b_crc32_ieee_str", "rt_clo_crc32_ieee_str"];
                                                                                                                                                                                                                                                                                                    false -> case (Name =:= "crc32-ieee-u8-vec") of
                                                                                                                                                                                                                                                                                                        true -> [4, "rt_b_crc32_ieee_u8_vec", "rt_clo_crc32_ieee_u8_vec"];
                                                                                                                                                                                                                                                                                                        false -> case (Name =:= "adler32-update") of
                                                                                                                                                                                                                                                                                                            true -> [4, "rt_b_adler32_update", "rt_clo_adler32_update"];
                                                                                                                                                                                                                                                                                                            false -> case (Name =:= "adler32-combine") of
                                                                                                                                                                                                                                                                                                                true -> [3, "rt_b_adler32_combine", "rt_clo_adler32_combine"];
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
    xa_str_in(
        Hn,
        "bytes-u16-at",
        "bytes-u32-at",
        "bytes-u56-at",
        "bytes-u16be-at",
        "bytes-u32be-at",
        "fxmulhi",
        "u8-vec-u16-at",
        "u8-vec-u32-at",
        "u8-vec-u56-at"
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
    xa_str_in(
        Hn,
        "bytes-aes128-gcm-seal",
        "bytes-aes128-gcm-open",
        "bytes-aes256-gcm-seal",
        "bytes-aes256-gcm-open",
        "bytes-aes128-gcm-seal-iv",
        "bytes-aes128-gcm-open-iv",
        "bytes-aes256-gcm-seal-iv",
        "bytes-aes256-gcm-open-iv",
        "bytes-chacha20-poly1305-seal",
        "bytes-chacha20-poly1305-open",
        "bytes-aes256-gcm-siv-seal",
        "bytes-aes256-gcm-siv-open"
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

%% The keyed HMAC-SHA256 midstate builtins `(bytes-hmac-sha256-init key)` and `(bytes-hmac-sha256-mac state64 msg)`.
xa_word_hmac_keyed_p(Hn, Argc) ->
    case (Hn =:= "bytes-hmac-sha256-init") of
        true -> (Argc =:= 1);
        false -> case (Hn =:= "bytes-hmac-sha256-mac") of
            true -> (Argc =:= 2);
            false -> nil
        end
    end.

%% The constant-time Montgomery modular exponentiation builtin `(bytes-modexp-ct base exp mod)`.
xa_word_modexp_p(Hn, Argc) ->
    ((Hn =:= "bytes-modexp-ct") andalso (Argc =:= 3)).

%% Static return type of a wave-2 or wave-3 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
%% f64-vec-make, a vec for vec-make, a string for the ASCII case maps and AEAD seals/ECB, a fixnum for XXH32 and the
%% XXH64 low word, an int for XXH64, and for the IEEE-754 bit casts an int (`f64->bits`, a BigInt from 2^60 up) or an
%% f64 (`bits->f64`).
xa_word_ret_type(Hn, Argc) ->
    case ((Argc =:= 2) andalso al_truthy(xa_word_f64load_p(Hn))) of
        true -> "f64";
        false -> case ((Argc =:= 2) andalso (Hn =:= "f64-vec-make")) of
            true -> "f64-vec";
            false -> case ((Argc =:= 2) andalso (Hn =:= "vec-make")) of
                true -> "vec";
                false -> case ((Argc =:= 2) andalso (Hn =:= "bytes-aes128-ecb-block")) of
                    true -> "str";
                    false -> case ((Argc =:= 1) andalso al_truthy(xa_word_case_p(Hn))) of
                        true -> "str";
                        false -> case ((Argc =:= 4) andalso al_truthy(xa_word_xxh_p(Hn))) of
                            true -> case (Hn =:= "bytes-xxh64") of
                                true -> "int";
                                false -> 1
                            end;
                            false -> case ((Argc =:= 4) andalso
                                al_truthy(xa_str_in(
                                    Hn,
                                    "bytes-aes128-gcm-seal",
                                    "bytes-aes256-gcm-seal",
                                    "bytes-aes128-gcm-seal-iv",
                                    "bytes-aes256-gcm-seal-iv",
                                    "bytes-chacha20-poly1305-seal",
                                    "bytes-aes256-gcm-siv-seal"
                                ))) of
                                true -> "str";
                                false -> case ((Argc =:= 1) andalso
                                    al_truthy(xa_str_in(Hn, "secret-slot-from-bytes", "secret-slot-random", "secret-slot-len"))) of
                                    true -> 1;
                                    false -> case ((Argc =:= 2) andalso (Hn =:= "secret-slot-concat")) of
                                        true -> 1;
                                        false -> case ((Argc =:= 3) andalso (Hn =:= "secret-slot-slice")) of
                                            true -> 1;
                                            false -> case ((Argc =:= 5) andalso (Hn =:= "secret-slot-aead-seal")) of
                                                true -> "str";
                                                false -> case ((Argc =:= 7) andalso (Hn =:= "secret-slot-aead-seal-into")) of
                                                    true -> "u8-vec";
                                                    false -> case ((Argc =:= 7) andalso (Hn =:= "secret-slot-aead-open-into")) of
                                                        true -> "opt:u8-vec";
                                                        false -> case ((Argc =:= 7) andalso (Hn =:= "i32-vec-argon2-fill-block")) of
                                                            true -> "i32-vec";
                                                            false -> case ((Argc =:= 3) andalso (Hn =:= "secret-slot-hmac-into")) of
                                                                true -> 1;
                                                                false -> case ((Argc =:= 4) andalso (Hn =:= "secret-slot-hkdf-expand")) of
                                                                    true -> 1;
                                                                    false -> case ((Argc =:= 3) andalso (Hn =:= "secret-slot-hkdf-iv12")) of
                                                                        true -> "str";
                                                                        false -> case ((Argc =:= 2) andalso (Hn =:= "secret-slot-aes128-ecb")) of
                                                                            true -> "str";
                                                                            false -> case ((Argc =:= 1) andalso (Hn =:= "f64->bits")) of
                                                                                true -> "int";
                                                                                false -> case ((Argc =:= 1) andalso al_truthy(xa_str_in(Hn, "bits->f64", "f16-bits->f32"))) of
                                                                                    true -> "f64";
                                                                                    false -> case ((Argc =:= 1) andalso (Hn =:= "f32->f16-bits")) of
                                                                                        true -> 1;
                                                                                        false -> case ((Argc =:= 3) andalso al_truthy(xa_str_in(Hn, "f64-fma", "f32-fma"))) of
                                                                                            true -> "f64";
                                                                                            false -> case al_truthy(xa_word_keccak_p(Hn, Argc)) of
                                                                                                true -> "str";
                                                                                                false -> case ((Argc =:= 1) andalso al_truthy(xa_word_sha512_p(Hn))) of
                                                                                                    true -> "str";
                                                                                                    false -> case al_truthy(xa_word_blake2b_p(Hn, Argc)) of
                                                                                                        true -> "str";
                                                                                                        false -> case al_truthy(xa_word_sha1_p(Hn, Argc)) of
                                                                                                            true -> "str";
                                                                                                            false -> case al_truthy(xa_word_hmac_keyed_p(Hn, Argc)) of
                                                                                                                true -> "str";
                                                                                                                false -> case al_truthy(xa_word_modexp_p(Hn, Argc)) of
                                                                                                                    true -> "str";
                                                                                                                    false -> case ((Argc =:= 4) andalso al_truthy(xa_str_in(Hn, "i64-vec-ntt", "i64-vec-pqmul", "i64-vec-ecc"))) of
                                                                                                                        true -> "i64-vec";
                                                                                                                        false -> case (((Argc =:= 4) andalso
                                                                                                                                al_truthy(xa_str_in(Hn, "crc32-ieee-str", "crc32-ieee-u8-vec", "adler32-update"))) orelse
                                                                                                                            ((Argc =:= 3) andalso (Hn =:= "adler32-combine"))) of
                                                                                                                            true -> 1;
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
            false -> case ((Argc =:= 2) andalso (Hn =:= "bytes-aes128-ecb-block")) of
                true -> "str";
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
                                                false -> case ((Argc =:= 7) andalso
                                                    al_truthy(xa_str_in(Hn, "secret-slot-aead-seal-into", "secret-slot-aead-open-into"))) of
                                                    true -> case ((Idx =:= 0) orelse (Idx =:= 5)) of
                                                        true -> "u8-vec";
                                                        false -> case ((Idx =:= 3) orelse (Idx =:= 4)) of
                                                            true -> "str";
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
                                                                false -> case ((Argc =:= 2) andalso (Hn =:= "secret-slot-aes128-ecb")) of
                                                                    true -> case (Idx =:= 0) of
                                                                        true -> 1;
                                                                        false -> "str"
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
                                                                                                true -> "str";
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
    case (al_truthy(xa_word_rt_f64_p(Rtn)) orelse (Rtn =:= "rt_b_bits_to_f64")) of
        true -> "f64";
        false -> case (Rtn =:= "rt_b_f64_vec_make") of
            true -> "f64-vec";
            false -> case ((Rtn =:= "rt_b_vec_make") orelse (Rtn =:= "rt_b_list_to_vec")) of
                true -> "vec";
                false -> case al_truthy(xa_str_in(
                    Rtn,
                    "rt_b_bytes_ascii_upcase",
                    "rt_b_bytes_ascii_downcase",
                    "rt_b_bytes_aes128_ecb_block",
                    "rt_b_bytes_aes128_gcm_seal",
                    "rt_b_bytes_aes256_gcm_seal",
                    "rt_b_bytes_aes128_gcm_seal_iv",
                    "rt_b_bytes_aes256_gcm_seal_iv",
                    "rt_b_bytes_chacha20_poly1305_seal",
                    "rt_b_bytes_aes256_gcm_siv_seal",
                    "rt_b_secret_slot_aead_seal",
                    "rt_b_secret_slot_aes128_ecb",
                    "rt_b_secret_slot_hkdf_iv12",
                    "rt_b_strbuf_to_str",
                    "rt_fbip_strbuf_to_str",
                    "rt_b_bytes_keccak_f1600",
                    "rt_b_bytes_keccak_absorb",
                    "rt_b_bytes_keccak_sponge",
                    "rt_b_bytes_sha512",
                    "rt_b_bytes_sha384",
                    "rt_b_bytes_sha1",
                    "rt_b_bytes_hmac_sha1",
                    "rt_b_bytes_hmac_sha256_init",
                    "rt_b_bytes_hmac_sha256_mac",
                    "rt_b_bytes_blake2b",
                    "rt_b_bytes_blake2b_param",
                    "rt_b_bytes_modexp_ct",
                    "rt_b_bytes_keccak_f1600_4x",
                    "rt_b_bytes_keccak_xof4x"
                )) of
                    true -> "string";
                    false -> case (al_truthy(xa_word_rt_bitop_p(Rtn)) orelse
                        al_truthy(xa_str_in(
                            Rtn,
                            "rt_b_bytes_xxh32",
                            "rt_b_bytes_xxh64_low",
                            "rt_b_crc32_ieee_str",
                            "rt_b_crc32_ieee_u8_vec",
                            "rt_b_adler32_update",
                            "rt_b_adler32_combine",
                            "rt_b_secret_slot_from_bytes",
                            "rt_b_secret_slot_random",
                            "rt_b_secret_slot_len",
                            "rt_b_secret_slot_slice",
                            "rt_b_secret_slot_concat",
                            "rt_b_secret_slot_hmac_into",
                            "rt_b_secret_slot_hkdf_expand"
                        ))) of
                        true -> "fix";
                        false -> case al_truthy(xa_str_in(
                            Rtn,
                            "rt_b_u8_vec_set_u16",
                            "rt_fbip_u8_vec_set_u16",
                            "rt_b_u8_vec_set_u32",
                            "rt_fbip_u8_vec_set_u32",
                            "rt_b_u8_vec_set_u56",
                            "rt_fbip_u8_vec_set_u56",
                            "rt_b_u8_vec_copy",
                            "rt_fbip_u8_vec_copy",
                            "rt_b_u8_vec_fill",
                            "rt_fbip_u8_vec_fill",
                            "rt_b_secret_slot_aead_seal_into",
                            "rt_fbip_secret_slot_aead_seal_into",
                            "rt_b_u8_vec_byte_op",
                            "rt_fbip_u8_vec_byte_op",
                            "rt_b_u8_vec_lut256",
                            "rt_fbip_u8_vec_lut256",
                            "rt_b_u8_vec_swizzle4",
                            "rt_fbip_u8_vec_swizzle4",
                            "rt_b_u8_vec_deinterleave",
                            "rt_fbip_u8_vec_deinterleave",
                            "rt_b_u8_vec_interleave",
                            "rt_fbip_u8_vec_interleave",
                            "rt_b_u8_vec_macc_u8",
                            "rt_fbip_u8_vec_macc_u8",
                            "rt_b_u8_vec_resample_v16",
                            "rt_fbip_u8_vec_resample_v16"
                        )) of
                            true -> "u8-vec";
                            false -> case al_truthy(xa_str_in(
                                Rtn,
                                "rt_b_u8_vec_resample_h",
                                "rt_fbip_u8_vec_resample_h",
                                "rt_b_i32_vec_argon2_fill_block",
                                "rt_fbip_i32_vec_argon2_fill_block"
                            )) of
                                true -> "i32-vec";
                                false -> case al_truthy(xa_word_strbuf_rt_p(Rtn)) of
                                    true -> "strbuf";
                                    false -> nil
                                end
                            end
                        end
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
    case ((K =:= "vec") orelse (K =:= "strbuf") orelse (K =:= "u8-vec") orelse (K =:= "i32-vec")) of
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
                            xa_str_in(
                                Rtn,
                                "rt_w1d_strbuf_writable",
                                "rt_aead_hw_probe",
                                "rt_aead_aes128_ecb_hw",
                                "rt_aead_aes128_gcm_hw",
                                "rt_aead_aes256_gcm_hw",
                                "rt_aead_chacha20_avx2",
                                "rt_aead_chacha20_avx512",
                                "rt_aead_aes256_gcm_siv_hw",
                                "rt_argon2_fill_block_avx512",
                                "rt_argon2_fill_block_avx2",
                                "rt_media_hw_probe",
                                "rt_crc32_ieee_hw",
                                "rt_adler32_hw",
                                "rt_r4_byte_op_hw",
                                "rt_r4_swizzle4_hw",
                                "rt_r4_deinterleave_hw",
                                "rt_r4_interleave_hw",
                                "rt_r4_macc_u8_hw",
                                "rt_r4_resample_h_hw",
                                "rt_r4_resample_v16_hw",
                                "rt_b_crc32_ieee_str",
                                "rt_b_crc32_ieee_u8_vec",
                                "rt_b_adler32_update",
                                "rt_b_adler32_combine",
                                "rt_ext_bytes_len",
                                "rt_ext_bytes_u8_at",
                                "rt_ext_bytes_u16_at",
                                "rt_ext_bytes_u32_at",
                                "rt_ext_bytes_eq",
                                "rt_ext_bytes_eq_str_at",
                                "rt_ext_bytes_cmp_str_range",
                                "rt_ext_bytes_crc32c"
                            )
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
                                    case xa_str_in(
                                        Rtn,
                                        "rt_b_f64_vec_make",
                                        "rt_b_vec_make",
                                        "rt_b_bytes_aes128_ecb_block",
                                        "rt_b_bytes_hmac_sha1",
                                        "rt_b_bytes_hmac_sha256_mac",
                                        "rt_b_secret_slot_aes128_ecb",
                                        "rt_b_secret_slot_ct_eq",
                                        "rt_b_secret_slot_concat",
                                        "rt_ext_bytes_u8_at",
                                        "rt_ext_bytes_u16_at",
                                        "rt_ext_bytes_u32_at",
                                        "rt_ext_bytes_i64_at",
                                        "rt_ext_bytes_u64_at",
                                        "rt_ext_bytes_eq"
                                    ) of
                                        AlOr_5 when AlOr_5 =/= nil, AlOr_5 =/= false -> AlOr_5;
                                        _ ->
                                            ((Rtn =:= "rt_keccak4x_hw") orelse
                                                (Rtn =:= "rt_keccak1x_hw") orelse
                                                (Rtn =:= "rt_keccak1x_avx512"))
                                    end
                            end
                    end
            end
    end.

%% Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps, the IEEE-754 bit
%% casts, the 64-bit bitops, the inline FBIP ownership probes (AArch64 calls them; x86-64 expands `rt_w1d_in_nursery`
%% and `rt_w1d_vec_writable` inline), the AEAD hardware leaf entrypoints, the SHA-2 builtins and the SHA-512 HW probe.
xa_word_rt_arity1_p(Rtn) ->
    case xa_word_rt_bits_p(Rtn) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case xa_word_rt_bitop_p(Rtn) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case (Rtn =:= "rt_b_i64_bit_raw") of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            xa_str_in(
                                Rtn,
                                "rt_b_bytes_ascii_upcase",
                                "rt_b_bytes_ascii_downcase",
                                "rt_b_list_to_vec",
                                "rt_w1d_strbuf_writable",
                                "rt_w1d_vec_writable",
                                "rt_w1d_in_nursery",
                                "rt_aead_hw_probe",
                                "rt_aead_aes128_ecb_hw",
                                "rt_aead_aes128_gcm_hw",
                                "rt_aead_aes256_gcm_hw",
                                "rt_aead_chacha20_avx2",
                                "rt_aead_chacha20_avx512",
                                "rt_aead_aes256_gcm_siv_hw",
                                "rt_b_bytes_keccak_f1600",
                                "rt_b_bytes_sha512",
                                "rt_b_bytes_sha384",
                                "rt_b_bytes_sha1",
                                "rt_b_bytes_hmac_sha256_init",
                                "rt_sha512_hw_probe",
                                "rt_b_bytes_keccak_f1600_4x",
                                "rt_pqc_hw_probe",
                                "rt_media_hw_probe",
                                "rt_ext_bytes_from_str",
                                "rt_ext_bytes_len",
                                "rt_ffi_ext_bytes_wrap",
                                "rt_b_secret_slot_from_bytes",
                                "rt_b_secret_slot_random",
                                "rt_b_secret_slot_len",
                                "rt_b_secret_slot_live_p",
                                "rt_b_secret_slot_wipe"
                            )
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

%% Runtime labels taking exactly three arguments for the backend ABI descriptors: Keccak absorb, BLAKE2b, modexp,
%% SecretSlot HMAC/IV12, Adler-32 combine, the IEEE CRC-32 HW leaf, and u8-vec LE word stores.
xa_word_rt_arity3_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_bytes_keccak_absorb",
        "rt_b_bytes_blake2b",
        "rt_b_bytes_modexp_ct",
        "rt_b_adler32_combine",
        "rt_crc32_ieee_hw",
        "rt_b_secret_slot_hmac_into",
        "rt_b_secret_slot_hkdf_iv12",
        "rt_b_secret_slot_slice",
        "rt_b_u8_vec_set_u16",
        "rt_fbip_u8_vec_set_u16",
        "rt_b_u8_vec_set_u32",
        "rt_fbip_u8_vec_set_u32",
        "rt_b_u8_vec_set_u56",
        "rt_fbip_u8_vec_set_u56",
        "rt_ext_bytes_slice",
        "rt_ext_bytes_to_str",
        "rt_ext_bytes_eq_str_at"
    ).

%% Runtime labels taking exactly five arguments for the backend ABI descriptors: parameterized BLAKE2b, SecretSlot AEAD,
%% u8-vec-copy, and R4 5-arg hardware leaves.
xa_word_rt_arity5_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_bytes_blake2b_param",
        "rt_b_secret_slot_aead_seal",
        "rt_b_secret_slot_aead_open",
        "rt_b_u8_vec_copy",
        "rt_fbip_u8_vec_copy",
        "rt_b_u8_vec_eq_range",
        "rt_keccak1x_absorb_avx512",
        "rt_r4_swizzle4_hw",
        "rt_r4_macc_u8_hw"
    ).

%% Runtime labels taking exactly six arguments for the backend ABI descriptors: R4 6-arg builtins and HW leaves.
xa_word_rt_arity6_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_u8_vec_lut256",
        "rt_fbip_u8_vec_lut256",
        "rt_b_u8_vec_swizzle4",
        "rt_fbip_u8_vec_swizzle4",
        "rt_r4_byte_op_hw",
        "rt_r4_deinterleave_hw",
        "rt_r4_interleave_hw",
        "rt_r4_resample_h_hw",
        "rt_r4_resample_v16_hw"
    ).

%% Runtime labels taking exactly seven arguments for the backend ABI descriptors: R4 deinterleave/interleave.
xa_word_rt_arity7_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_u8_vec_deinterleave",
        "rt_fbip_u8_vec_deinterleave",
        "rt_b_u8_vec_interleave",
        "rt_fbip_u8_vec_interleave",
        "rt_b_i32_vec_argon2_fill_block",
        "rt_fbip_i32_vec_argon2_fill_block"
    ).

%% Runtime labels taking exactly eight arguments for the backend ABI descriptors: R4 8-arg builtins.
xa_word_rt_arity8_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_u8_vec_byte_op",
        "rt_fbip_u8_vec_byte_op",
        "rt_b_u8_vec_macc_u8",
        "rt_fbip_u8_vec_macc_u8",
        "rt_b_u8_vec_resample_h",
        "rt_fbip_u8_vec_resample_h",
        "rt_b_u8_vec_resample_v16",
        "rt_fbip_u8_vec_resample_v16"
    ).

%% Runtime labels taking exactly four arguments for the backend ABI descriptors: the range hashes, AEAD seal/open, the
%% Keccak sponge, the NTT, the SHA-512 hardware compressor, IEEE CRC-32 / Adler-32 checksums, and u8-vec-fill.
xa_word_rt_arity4_p(Rtn) ->
    xa_str_in(
        Rtn,
        "rt_b_bytes_xxh32",
        "rt_b_bytes_xxh64",
        "rt_b_bytes_xxh64_low",
        "rt_b_bytes_aes128_gcm_seal",
        "rt_b_bytes_aes128_gcm_open",
        "rt_b_bytes_aes256_gcm_seal",
        "rt_b_bytes_aes256_gcm_open",
        "rt_b_bytes_aes128_gcm_seal_iv",
        "rt_b_bytes_aes128_gcm_open_iv",
        "rt_b_bytes_aes256_gcm_seal_iv",
        "rt_b_bytes_aes256_gcm_open_iv",
        "rt_b_bytes_chacha20_poly1305_seal",
        "rt_b_bytes_chacha20_poly1305_open",
        "rt_b_bytes_aes256_gcm_siv_seal",
        "rt_b_bytes_aes256_gcm_siv_open",
        "rt_ext_bytes_crc32c",
        "rt_ext_bytes_cmp_str_range",
        "rt_b_secret_slot_hkdf_expand",
        "rt_b_bytes_keccak_sponge",
        "rt_b_i64_vec_ntt",
        "rt_fbip_i64_vec_ntt",
        "rt_sha512_blocks_hw",
        "rt_sha512_blocks_avx512",
        "rt_argon2_fill_block_avx512",
        "rt_argon2_fill_block_avx2",
        "rt_b_bytes_keccak_xof4x",
        "rt_ntt_avx2",
        "rt_b_i64_vec_pqmul",
        "rt_fbip_i64_vec_pqmul",
        "rt_b_i64_vec_ecc",
        "rt_fbip_i64_vec_ecc",
        "rt_b_crc32_ieee_str",
        "rt_b_crc32_ieee_u8_vec",
        "rt_b_adler32_update",
        "rt_adler32_hw",
        "rt_b_u8_vec_fill",
        "rt_fbip_u8_vec_fill"
    ).

%% True when both backend kits give runtime label `rtn` the fixed arity `n`.
xa_word_abi_arity_ok_p(Rtn, N) ->
    ((xa_be_x64_rt_fixed_arity_1(Rtn) =:= N) andalso (xa_be_a64_rt_fixed_arity_1(Rtn) =:= N)).

%% Backend ABI regression check run by xa-be-x64-selftest: both kits give the range hashes arity 4, the float
%% appends arity 2 and the IEEE-754 bit casts arity 1; raises on any mismatch.
xa_word_abi_selftest() ->
    case (al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh32", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_xxh64_low", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_strbuf_push_f64", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_strbuf_push_f32", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_f64_to_bits", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bits_to_f64", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_popcnt", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_ctz", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_clz", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_i64_bit_raw", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_blake2b_param", 5)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_sha1", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha1", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_init", 1)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_hmac_sha256_mac", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_bytes_modexp_ct", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_str", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_crc32_ieee_u8_vec", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_adler32_update", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_adler32_combine", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u16_at", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u32_at", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_u56_at", 2)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u16", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u16", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u32", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u32", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_set_u56", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_set_u56", 3)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_copy", 5)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_copy", 5)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_fill", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_fbip_u8_vec_fill", 4)) andalso
        al_truthy(xa_word_abi_arity_ok_p("rt_b_u8_vec_eq_range", 5))) of
        true -> true;
        false -> error("x64 selftest: word builtin runtime arity regression (range hashes 4, float appends 2, bit casts 1)")
    end.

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

%% Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
xa_air_h2l_word_guard(Cmp, Args, Fail, Src, St) ->
    Test = xa_air_h2l_emit_fresh("b1", Cmp, Args, St),
    Next = xa_air_h2l_fresh_blk(al_cdr(Test)),
    _Th1 = al_cdr(Next),
    _Th2 = xa_air_h2l_close_blk(xa_air_h2l_br_term(al_car(Test), al_car(Next), nil, Fail, nil, Src), _Th1),
    xa_air_h2l_open_blk(al_car(Next), nil, nil, _Th2).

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
    xa_air_h2l_word_guard("l.ne", [[var, al_car(Own)], ['imm-i', 0]], Fail, Src, al_cdr(Own)).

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
    Src = xa_air_h2l_st_src(St),
    Slow = xa_air_h2l_fresh_blk(St),
    Fail = al_car(Slow),
    Join = xa_air_h2l_fresh_blk(al_cdr(Slow)),
    Xr = xa_air_h2l_word_push_val(XOp, Float, Kf, Fail, Src, al_cdr(Join)),
    Sbm = xa_air_h2l_emit_fresh("i64", "l.tc.load", [['imm-type', "i64"], ['imm-sym', "sandbox"]], al_cdr(Xr)),
    S0 = xa_air_h2l_word_guard("l.ne", [[var, al_car(Sbm)], ['imm-i', 2]], Fail, Src, al_cdr(Sbm)),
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
    S4 = xa_air_h2l_word_guard("l.ule", [[var, al_car(Endr)], [var, al_car(Capr)]], Fail, Src, al_cdr(Endr)),
    Rw = xa_air_h2l_word_push_raw(
        XOp,
        case al_truthy(Float) of
            true -> K;
            false -> 0
        end,
        al_car(Xr),
        S4
    ),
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
    Ret = xa_air_h2l_word_push_cold(Args, Uv, S8),
    S9 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(al_car(Join), [al_car(Ret)], Src), al_cdr(Ret)),
    xa_air_h2l_open_blk(al_car(Join), [[Dst, "val", nil]], nil, S9).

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

%% Cold call of an inline append: the original runtime call, re-boxing an elided f64 operand from its unboxed value
%% `uv` (nil when the operand is an ordinary tagged value).
xa_air_h2l_word_push_cold(Args, Uv, St) ->
    case (Uv =:= nil orelse Uv =:= []) of
        true -> xa_air_h2l_emit_fresh("val", "call.rt", Args, St);
        false ->
            Bx = xa_air_h2l_box_f64_to(Uv, nil, nil, nil, St),
            xa_air_h2l_emit_fresh(
                "val",
                "call.rt",
                [al_nth(0, Args), al_nth(1, Args), [var, al_car(Bx)]],
                al_cdr(Bx)
            )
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
        xa_air_h2l_word_guard("l.eq", [[var, al_car(Back)], [var, Raw]], Sblk, Src, al_cdr(Back));
        false -> case (Ty =:= "u64") of
            true -> Top = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, Raw], ['imm-i', 60]], St),
            xa_air_h2l_word_guard("l.eq", [[var, al_car(Top)], ['imm-i', 0]], Sblk, Src, al_cdr(Top));
            false -> St
        end
    end.

%% Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
%% reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join (a
%% 64-bit word outside the fixnum range joins from a cold `rtn` call that returns the exact BigInt).
xa_air_h2l_emit_str_word(SOp, IdxOp, IsI64Idx, KnownStr, KnownFixIdx, ConstK, Ty, Rtn, Dst, St) ->
    Src = xa_air_h2l_st_src(St),
    HasConstK = (not (ConstK =:= nil orelse ConstK =:= [])),
    Span = xa_air_h2l_word_span(Ty),
    Mem = xa_air_h2l_word_mem(Ty),
    IdxKnown = case IsI64Idx of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case KnownFixIdx of AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2; _ -> HasConstK end
    end,
    Brg = xa_air_h2l_fresh_blk(St),
    Brt = xa_air_h2l_ensure_type_trap_blk("bounds", Src, al_cdr(Brg)),
    St4 = xa_air_h2l_word_str_guards(SOp, IdxOp, KnownStr, IdxKnown, al_car(Brg), Src, al_cdr(Brt)),
    Uir = xa_air_h2l_word_raw_idx(IdxOp, IsI64Idx, ConstK, St4),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], SOp, ['imm-i', 6]], al_cdr(Uir)),
    Cr = xa_air_h2l_word_bounds_tr(
        al_car(Uir),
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
        true -> al_car(Uir);
        false -> [var, al_nth(1, Cr)]
    end,
    B8r = case al_truthy(HasConstK) of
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
    Zr = xa_air_h2l_word_value(Ty, al_car(Mem), al_car(B8r), al_cdr(B8r)),
    Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Zr)], ['imm-i', 3]], al_cdr(Zr)),
    case al_truthy(xa_str_in(Ty, "i64s", "u64")) of
        true ->
            xa_air_h2l_word_emit_wide(
                Ty,
                al_car(Zr),
                al_car(Shr),
                SOp,
                IdxOp,
                IsI64Idx,
                Rtn,
                Dst,
                Src,
                al_cdr(Shr)
            );
        false -> xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Shr)]], [["tag0", true]], al_cdr(Shr))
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
    Uv = xa_air_h2l_lookup_unboxed_f64(XOp, St),
    Src = xa_air_h2l_st_src(St),
    Brs = xa_air_h2l_fresh_blk(St),
    Sblk = al_car(Brs),
    Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
    Jblk = al_car(Brj),
    Fr = xa_air_h2l_unbox_f64_chk(XOp, Kf, Sblk, Src, al_cdr(Brj)),
    Br = xa_air_h2l_emit_fresh("i64", "l.bitcast", [['imm-type', "i64"], [var, al_car(Fr)]], al_cdr(Fr)),
    St1 = xa_air_h2l_word_fix_check("u64", al_car(Br), nil, Sblk, Src, al_cdr(Br)),
    Shr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br)], ['imm-i', 3]], St1),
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
    xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St4).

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
    St1 = xa_air_h2l_word_guard("l.eq", [[var, al_car(Tg)], ['imm-i', 6]], Sblk, Src, al_cdr(Tg)),
    Nl = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 10]], St1),
    St2 = xa_air_h2l_word_guard("l.eq", [[var, al_car(Nl)], ['imm-i', 2]], Sblk, Src, al_cdr(Nl)),
    Sg = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 2]], St2),
    Sh = xa_air_h2l_emit_fresh("i64", "l.shr", [[var, al_car(Sg)], ['imm-i', 63]], al_cdr(Sg)),
    St3 = xa_air_h2l_word_guard("l.eq", [[var, al_car(Sh)], ['imm-i', 0]], Sblk, Src, al_cdr(Sh)),
    Lr = xa_air_h2l_emit_fresh("i64", "l.load", [['imm-type', "i64"], XOp, ['imm-i', 18]], St3),
    xa_air_h2l_emit_fresh("f64", "l.bitcast", [['imm-type', "f64"], [var, al_car(Lr)]], al_cdr(Lr)).

%% Lowers `(bits->f64 u)` inline: a non-negative fixnum (one test of its tag and sign bits; the sign alone when `kf`
%% proves a fixnum) untags to the pattern, a canonical BigInt (xa-air-h2l-word-b2f-big) loads it, and either bitcasts
%% to the unboxed f64 its box wraps (elided for an f64 consumer). A negative, oversized or non-integer value joins from
%% the cold `rt_b_bits_to_f64` call, which owns the exact range check and the errors.
xa_air_h2l_word_emit_b2f(XOp, Kf, Dst, Facts, Attrs, St) ->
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
    St1 = xa_air_h2l_word_guard("l.eq", [[var, al_car(Tr)], ['imm-i', 0]], Bblk, Src, al_cdr(Tr)),
    Rr = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], St1),
    Fr = xa_air_h2l_emit_fresh("f64", "l.bitcast", [['imm-type', "f64"], [var, al_car(Rr)]], al_cdr(Rr)),
    St2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fr)], Src), al_cdr(Fr)),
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
    al_cdr(xa_air_h2l_box_f64_to(al_car(Fvr), Dst, Facts, Attrs, St6)).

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
    case al_truthy(Kf) of
        true ->
            Wr = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], St),
            Ur = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr)], ['imm-i', 3]], al_cdr(Wr)),
            Br = xa_air_h2l_emit_fresh("i64", Lop, [[var, al_car(Ur)]], al_cdr(Ur)),
            Sr = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br)], ['imm-i', 3]], al_cdr(Br)),
            xa_air_h2l_emit_dst(Dst, "val", "l.fix.word", [[var, al_car(Sr)]], [["tag0", true]], al_cdr(Sr));
        false ->
            Src = xa_air_h2l_st_src(St),
            Brs = xa_air_h2l_fresh_blk(St),
            Sblk = al_car(Brs),
            Brj = xa_air_h2l_fresh_blk(al_cdr(Brs)),
            Jblk = al_car(Brj),
            Wr_1 = xa_air_h2l_emit_fresh("i64", "l.val.bits", [XOp], al_cdr(Brj)),
            Tg = xa_air_h2l_emit_fresh("i64", "l.and", [[var, al_car(Wr_1)], ['imm-i', 7]], al_cdr(Wr_1)),
            St1 = xa_air_h2l_word_guard("l.eq", [[var, al_car(Tg)], ['imm-i', 0]], Sblk, Src, al_cdr(Tg)),
            Ur_1 = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Wr_1)], ['imm-i', 3]], St1),
            Br_1 = xa_air_h2l_emit_fresh("i64", Lop, [[var, al_car(Ur_1)]], al_cdr(Ur_1)),
            Sr_1 = xa_air_h2l_emit_fresh("i64", "l.shl", [[var, al_car(Br_1)], ['imm-i', 3]], al_cdr(Br_1)),
            Fwr = xa_air_h2l_emit_fresh_attrs(
                "val",
                "l.fix.word",
                [[var, al_car(Sr_1)]],
                [["tag0", true]],
                al_cdr(Sr_1)
            ),
            St2 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Fwr)], Src), al_cdr(Fwr)),
            St3 = xa_air_h2l_open_blk(Sblk, nil, ["cold"], St2),
            Cr = xa_air_h2l_emit_fresh("val", "call.rt", [['imm-sym', Cname], XOp], St3),
            St4 = xa_air_h2l_close_blk(xa_air_h2l_jump_term(Jblk, [al_car(Cr)], Src), al_cdr(Cr)),
            xa_air_h2l_open_blk(Jblk, [[Dst, "val", nil]], nil, St4)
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
    S0 = xa_air_h2l_word_guard("l.ne", [[var, al_car(Sbm)], ['imm-i', 2]], Fail, Src, al_cdr(Sbm)),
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
            al_cons(nil, xa_air_h2l_word_guard(
    "l.ult",
    [['imm-i', (ConstK + (Width - 1))], [var, al_car(Lenr)]],
    Fail,
    Src,
    al_cdr(Lenr)
));
        false ->
            Iw = xa_air_h2l_emit_fresh("i64", "l.val.bits", [Idx], al_cdr(Lenr)),
            Ui = xa_air_h2l_emit_fresh("i64", "l.sar", [[var, al_car(Iw)], ['imm-i', 3]], al_cdr(Iw)),
            Sb1 = xa_air_h2l_word_guard("l.ult", [[var, al_car(Ui)], [var, al_car(Lenr)]], Fail, Src, al_cdr(Ui)),
            Lst = xa_air_h2l_emit_fresh("i64", "l.add", [[var, al_car(Ui)], ['imm-i', (Width - 1)]], Sb1),
            al_cons([var, al_car(Ui)], xa_air_h2l_word_guard("l.ult", [[var, al_car(Lst)], [var, al_car(Lenr)]], Fail, Src, al_cdr(Lst)))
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

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

