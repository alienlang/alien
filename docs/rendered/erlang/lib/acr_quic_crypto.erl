% [Alien pure view (erlang) | 119 fns, 3 structs | 0 effectful]
-module(acr_quic_crypto).
-export([cipher_aes_128_gcm/0, cipher_aes_256_gcm/0, cipher_chacha20_poly1305/0, group_x25519/0, group_x25519_mlkem768/0, kex_pq_flag/0, kex_pq_only_flag/0, kex_classic_flag/0, aes128_ecb_block/2, aes256_ecb_block/2, aes128_hp_mask/2, aes256_hp_mask/2, quic_key_len/1, quic_hp_mask_for/3, quic_aead_seal/5, quic_aead_open/5, quic_hp_mask/2, quic_aead_encrypt/4, quic_aead_decrypt/4, quic_hkdf_label/3, quic_secret_len_ok/1, quic_transcript_hash/2, quic_slot_keys_from_secret/2, quic_slot_ku_next_bang/1, quic_slot_aead_seal/4, quic_slot_aead_open/4, quic_slot_aes128_hp/2, quic_slot_aes256_hp/2, quic_slot_aes128_hp_mask5/3, quic_slot_aes128_hp_into/3, quic_slot_aes256_hp_into/3, quic_slot_keys_wipe_bang/1, quic_suite_for_key/2, quic_packet_keys/2, quic_ku_secret/1, quic_next_app_secret/1, quic_aead_conf_limit/1, quic_aead_integ_limit/1, unmask_short_cipher/6, open_short_unmasked/6, unmask_short_slot_cipher/7, open_short_slot_unmasked/6, protect_short_slot_cipher/10, protect_short_cipher/9, protect_short_raw/7, protect_long_cipher/11, protect_long_raw/10, unprotect_raw_any/8, unprotect_raw_any_for/9, unprotect_raw/8, unprotect_cipher/9, quic_ed25519_cert/2, quic_mldsa_cert/2, quic_mldsa_id_blob/3, quic_id_mldsa_level/1, quic_server_cert/2, quic_server_scheme/2, quic_server_cv/4, tls_build_ch/5, tls_parse_ch/3, tls_build_sh/4, tls_parse_sh/2, tls_build_ee/2, tls_parse_ee/1, tls_build_cert/1, tls_parse_cert/1, tls_parse_cert_key/1, tls_build_cv/1, tls_build_cv_scheme/2, sig_ed25519/0, sig_mldsa_for_key/1, quic_cv_verify/4, tls_ch_sig_offered/2, tls_parse_cv/1, quic_hybrid_client_share/1, quic_srv_kex/2, quic_cli_kex/2, quic_build_ch/5]).

%% Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed).
-record(qslotkeys, {cipher, sec_slot, key_slot, iv, hp_slot}).

%% Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys.
-record(unmaskedshort, {pn, hdr, ct_off, b0}).

%% Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
%% peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
-record(tlschparsed, {session_id, cipher, peer_pub, alpn, tp, err}).

% module acr_quic_crypto

%% RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
% -spec cipher_aes_128_gcm() -> integer().
cipher_aes_128_gcm() ->
    4865.

%% RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets).
% -spec cipher_aes_256_gcm() -> integer().
cipher_aes_256_gcm() ->
    4866.

%% RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
% -spec cipher_chacha20_poly1305() -> integer().
cipher_chacha20_poly1305() ->
    4867.

%% TLS 1.3 NamedGroup x25519 (0x001d).
% -spec group_x25519() -> integer().
group_x25519() ->
    29.

%% TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519.
% -spec group_x25519_mlkem768() -> integer().
group_x25519_mlkem768() ->
    4588.

%% Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares.
% -spec kex_pq_flag() -> integer().
kex_pq_flag() ->
    65536.

%% Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768.
% -spec kex_pq_only_flag() -> integer().
kex_pq_only_flag() ->
    262144.

%% Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares).
% -spec kex_classic_flag() -> integer().
kex_classic_flag() ->
    131072.

%% Cipher suite part of a combined cipher/key-exchange preference (0 = any).
% local
% -spec pref_cipher(integer()) -> integer().
pref_cipher(Pref) ->
    (Pref band 65535).

%% True when the preference is restricted to X25519.
% local
% -spec pref_classic(integer()) -> boolean().
pref_classic(Pref) ->
    ((Pref band 131072) =:= 131072).

%% True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit).
% local
% -spec pref_pq_only(integer()) -> boolean().
pref_pq_only(Pref) ->
    ((not al_truthy(pref_classic(Pref))) andalso ((Pref band 262144) =:= 262144)).

%% True when a client with this preference offers an X25519MLKEM768 key share.
% local
% -spec pref_offer_pq(integer()) -> boolean().
pref_offer_pq(Pref) ->
    case (not al_truthy(pref_classic(Pref))) of
        true ->
            case pref_pq_only(Pref) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    ((Pref band 65536) =:= 65536)
            end;
        false -> nil
    end.

%% Encode low 16 bits of v big-endian.
% local
% -spec u16be(integer()) -> string().
u16be(V) ->
    (acr_quic_wire:b1((V bsr 8)) ++ acr_quic_wire:b1(V)).

%% Encode low 24 bits of v big-endian.
% local
% -spec u24be(integer()) -> string().
u24be(V) ->
    (acr_quic_wire:b1((V bsr 16)) ++ acr_quic_wire:b1((V bsr 8)) ++ acr_quic_wire:b1(V)).

%% Read big-endian 16-bit integer at offset i.
% local
% -spec rd16(string(), integer()) -> integer().
rd16(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Length-prefixed 16-bit TLS vector.
% local
% -spec vec16(string()) -> string().
vec16(S) ->
    (u16be(al_len(S)) ++ S).

%% Length-prefixed 24-bit TLS vector.
% local
% -spec vec24(string()) -> string().
vec24(S) ->
    (u24be(al_len(S)) ++ S).

%% Length-prefixed TLS extension (2-byte type, 2-byte length, body).
% local
% -spec tls_ext(integer(), string()) -> string().
tls_ext(Etype, Body) ->
    (u16be(Etype) ++ vec16(Body)).

%% AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
%% fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
% -spec aes128_ecb_block(string(), string()) -> string().
aes128_ecb_block(Key, Block) ->
    case ((not (al_len(Key) =:= 16)) orelse (not (al_len(Block) =:= 16))) of
        true -> error("acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
        false -> bytes_aes128_ecb_block(Key, Block)
    end.

%% AES-256 single block on the constant-time bitsliced crypto_aes_ct (no table lookups, no secret
%% branches); other key or block lengths are fatal.
% -spec aes256_ecb_block(string(), string()) -> string().
aes256_ecb_block(Key, Block) ->
    case ((not (al_len(Key) =:= 32)) orelse (not (al_len(Block) =:= 16))) of
        true -> error("acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block");
        false -> crypto_aes_ct:aes256_ct_block(Key, Block)
    end.

%% RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
% -spec aes128_hp_mask(string(), string()) -> string().
aes128_hp_mask(Hp, Sample) ->
    al_sub(aes128_ecb_block(Hp, Sample), 0, 5).

%% RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes).
% -spec aes256_hp_mask(string(), string()) -> string().
aes256_hp_mask(Hp, Sample) ->
    al_sub(aes256_ecb_block(Hp, Sample), 0, 5).

%% Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
%% anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
% local
% -spec cipher_for_key(string()) -> integer().
cipher_for_key(Key) ->
    case (al_len(Key) =:= 16) of
        true -> cipher_aes_128_gcm();
        false -> cipher_chacha20_poly1305()
    end.

%% Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20.
% -spec quic_key_len(integer()) -> integer().
quic_key_len(Cipher) ->
    case (Cipher =:= cipher_aes_128_gcm()) of
        true -> 16;
        false -> 32
    end.

%% Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
%% ChaCha20 block; an unknown suite is fatal.
% -spec quic_hp_mask_for(integer(), string(), string()) -> string().
quic_hp_mask_for(Cipher, Hp, Sample) ->
    case (Cipher =:= cipher_aes_128_gcm()) of
        true -> aes128_hp_mask(Hp, Sample);
        false -> case (Cipher =:= cipher_aes_256_gcm()) of
            true -> aes256_hp_mask(Hp, Sample);
            false -> case (Cipher =:= cipher_chacha20_poly1305()) of
                true -> acr_quic_wire:hp_mask(Hp, Sample);
                false -> error("acr_quic_crypto: unsupported header protection suite")
            end
        end
    end.

%% AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
%% nonce lengths and unknown suites are fatal.
% -spec quic_aead_seal(integer(), string(), string(), string(), string()) -> string().
quic_aead_seal(Cipher, Key, Nonce, Aad, Pt) ->
    case (Cipher =:= cipher_aes_128_gcm()) of
        true -> acr_tls:aes128_gcm_encrypt(Key, Nonce, Aad, Pt);
        false -> case (Cipher =:= cipher_chacha20_poly1305()) of
            true -> acr_tls:aead_encrypt(Key, Nonce, Aad, Pt);
            false -> case ((Cipher =:= cipher_aes_256_gcm()) andalso (al_len(Key) =:= 32) andalso (al_len(Nonce) =:= 12)) of
                true -> bytes_aes256_gcm_seal(Key, Nonce, Aad, Pt);
                false -> error("acr_quic_crypto: unsupported AEAD suite or bad key/nonce length")
            end
        end
    end.

%% AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
%% unknown suite (the full tag is checked before any plaintext is released).
% -spec quic_aead_open(integer(), string(), string(), string(), string()) -> string() | nil.
quic_aead_open(Cipher, Key, Nonce, Aad, Ct) ->
    case (Cipher =:= cipher_aes_128_gcm()) of
        true -> acr_tls:aes128_gcm_decrypt(Key, Nonce, Aad, Ct);
        false -> case (Cipher =:= cipher_chacha20_poly1305()) of
            true -> acr_tls:aead_decrypt(Key, Nonce, Aad, Ct);
            false -> case ((Cipher =:= cipher_aes_256_gcm()) andalso
                (al_len(Key) =:= 32) andalso
                (al_len(Nonce) =:= 12) andalso
                (al_len(Ct) >= 16)) of
                true -> bytes_aes256_gcm_open(Key, Nonce, Aad, Ct);
                false -> nil
            end
        end
    end.

%% Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
% -spec quic_hp_mask(string(), string()) -> string().
quic_hp_mask(Hp, Sample) ->
    quic_hp_mask_for(cipher_for_key(Hp), Hp, Sample).

%% Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
% -spec quic_aead_encrypt(string(), string(), string(), string()) -> string().
quic_aead_encrypt(Key, Nonce, Aad, Pt) ->
    quic_aead_seal(cipher_for_key(Key), Key, Nonce, Aad, Pt).

%% Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
% -spec quic_aead_decrypt(string(), string(), string(), string()) -> string() | nil.
quic_aead_decrypt(Key, Nonce, Aad, Ct) ->
    quic_aead_open(cipher_for_key(Key), Key, Nonce, Aad, Ct).

%% HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
%% TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
% -spec quic_hkdf_label(string(), string(), integer()) -> string().
quic_hkdf_label(Secret, Label, N) ->
    acr_tls_crypto:hkdf_expand_label_h(
        case (al_len(Secret) =:= 48) of
            true -> 48;
            false -> 32
        end,
        Secret,
        Label,
        "",
        N
    ).

%% True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384).
% -spec quic_secret_len_ok(string()) -> boolean().
quic_secret_len_ok(Secret) ->
    ((al_len(Secret) =:= 32) orelse (al_len(Secret) =:= 48)).

%% TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256).
% -spec quic_transcript_hash(integer(), string()) -> string().
quic_transcript_hash(Cipher, Msgs) ->
    acr_tls_crypto:tls_th(Cipher, Msgs).

make_qslotkeys(Cipher, SecSlot, KeySlot, Iv, HpSlot) -> #qslotkeys{cipher = Cipher, sec_slot = SecSlot, key_slot = KeySlot, iv = Iv, hp_slot = HpSlot}.
qslotkeys_p(X) -> is_record(X, qslotkeys).
qslotkeys_cipher(#qslotkeys{cipher = Val}) -> Val.
qslotkeys_with_cipher(Rec, Val) -> Rec#qslotkeys{cipher = Val}.
qslotkeys_sec_slot(#qslotkeys{sec_slot = Val}) -> Val.
qslotkeys_with_sec_slot(Rec, Val) -> Rec#qslotkeys{sec_slot = Val}.
qslotkeys_key_slot(#qslotkeys{key_slot = Val}) -> Val.
qslotkeys_with_key_slot(Rec, Val) -> Rec#qslotkeys{key_slot = Val}.
qslotkeys_iv(#qslotkeys{iv = Val}) -> Val.
qslotkeys_with_iv(Rec, Val) -> Rec#qslotkeys{iv = Val}.
qslotkeys_hp_slot(#qslotkeys{hp_slot = Val}) -> Val.
qslotkeys_with_hp_slot(Rec, Val) -> Rec#qslotkeys{hp_slot = Val}.

%% RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12.
% local
% -spec quic_slot_hkdf_info(integer(), string()) -> string().
quic_slot_hkdf_info(OutLen, Label) ->
    Full = ("tls13 " ++ Label),
    (bytes_byte(((OutLen bsr 8) band 255)) ++ bytes_byte((OutLen band 255)) ++ bytes_byte(al_len(Full)) ++ Full ++ bytes_byte(0)).

%% SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite.
% local
% -spec quic_slot_alg(integer()) -> integer().
quic_slot_alg(Cipher) ->
    case (Cipher =:= cipher_aes_128_gcm()) of
        true -> 1;
        false -> case (Cipher =:= cipher_aes_256_gcm()) of
            true -> 2;
            false -> 3
        end
    end.

%% Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots.
% -spec quic_slot_keys_from_secret(integer(), string()) -> qslotkeys().
quic_slot_keys_from_secret(Cipher, Secret) ->
    Halg = case (al_len(Secret) =:= 48) of
        true -> 2;
        false -> 1
    end,
    Kl = quic_key_len(Cipher),
    Ss = secret_slot_from_bytes(Secret),
    Ks = secret_slot_hkdf_expand(Halg, Ss, quic_slot_hkdf_info(Kl, "quic key"), Kl),
    Iv = secret_slot_hkdf_iv12(Halg, Ss, quic_slot_hkdf_info(12, "quic iv")),
    Hs = secret_slot_hkdf_expand(Halg, Ss, quic_slot_hkdf_info(Kl, "quic hp"), Kl),
    make_qslotkeys(Cipher, Ss, Ks, Iv, Hs).

%% RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot.
% -spec quic_slot_ku_next_bang(qslotkeys()) -> qslotkeys().
quic_slot_ku_next_bang(Sk) ->
    Cipher = qslotkeys_cipher(Sk),
    OldSs = qslotkeys_sec_slot(Sk),
    OldKs = qslotkeys_key_slot(Sk),
    Hl = case (Cipher =:= cipher_aes_256_gcm()) of
        true -> 48;
        false -> 32
    end,
    Halg = case (Hl =:= 48) of
        true -> 2;
        false -> 1
    end,
    Kl = quic_key_len(Cipher),
    Nss = secret_slot_hkdf_expand(Halg, OldSs, quic_slot_hkdf_info(Hl, "quic ku"), Hl),
    Nks = secret_slot_hkdf_expand(Halg, Nss, quic_slot_hkdf_info(Kl, "quic key"), Kl),
    Niv = secret_slot_hkdf_iv12(Halg, Nss, quic_slot_hkdf_info(12, "quic iv")),
    _W1 = case (OldKs > 0) of
        true -> secret_slot_wipe_bang(OldKs);
        false -> nil
    end,
    _W2 = case (OldSs > 0) of
        true -> secret_slot_wipe_bang(OldSs);
        false -> nil
    end,
    make_qslotkeys(Cipher, Nss, Nks, Niv, qslotkeys_hp_slot(Sk)).

%% Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy).
% -spec quic_slot_aead_seal(qslotkeys(), string(), string(), string()) -> string().
quic_slot_aead_seal(Sk, Nonce, Aad, Pt) ->
    secret_slot_aead_seal(quic_slot_alg(qslotkeys_cipher(Sk)), qslotkeys_key_slot(Sk), Nonce, Aad, Pt).

%% Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure.
% -spec quic_slot_aead_open(qslotkeys(), string(), string(), string()) -> string() | nil.
quic_slot_aead_open(Sk, Nonce, Aad, Ct) ->
    secret_slot_aead_open(quic_slot_alg(qslotkeys_cipher(Sk)), qslotkeys_key_slot(Sk), Nonce, Aad, Ct).

%% Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
% -spec quic_slot_aes128_hp(qslotkeys(), string()) -> string().
quic_slot_aes128_hp(Sk, Sample) ->
    al_sub(secret_slot_aes128_ecb(qslotkeys_hp_slot(Sk), Sample), 0, 5).

%% Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
% -spec quic_slot_aes256_hp(qslotkeys(), string()) -> string().
quic_slot_aes256_hp(Sk, Sample) ->
    al_sub(secret_slot_aes256_ecb(qslotkeys_hp_slot(Sk), Sample), 0, 5).

%% Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot.
% -spec quic_slot_aes128_hp_mask5(qslotkeys(), string(), integer()) -> integer().
quic_slot_aes128_hp_mask5(Sk, Pkt, Off) ->
    secret_slot_aes128_hp_mask5(qslotkeys_hp_slot(Sk), Pkt, Off).

%% Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`.
% !unique: Dst: !u8-vec, -> !u8-vec
% -spec quic_slot_aes128_hp_into(qslotkeys(), list(integer()), list(integer())) -> list(integer()).
quic_slot_aes128_hp_into(Sk, Dst, Sample) ->
    secret_slot_aes128_ecb_into(Dst, qslotkeys_hp_slot(Sk), Sample, 5).

%% Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`.
% !unique: Dst: !u8-vec, -> !u8-vec
% -spec quic_slot_aes256_hp_into(qslotkeys(), list(integer()), list(integer())) -> list(integer()).
quic_slot_aes256_hp_into(Sk, Dst, Sample) ->
    secret_slot_aes256_ecb_into(Dst, qslotkeys_hp_slot(Sk), Sample, 5).

%% Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys.
% -spec quic_slot_keys_wipe_bang(qslotkeys()) -> boolean().
quic_slot_keys_wipe_bang(Sk) ->
    _1 = case (qslotkeys_key_slot(Sk) > 0) of
        true -> secret_slot_wipe_bang(qslotkeys_key_slot(Sk));
        false -> nil
    end,
    _2 = case (qslotkeys_sec_slot(Sk) > 0) of
        true -> secret_slot_wipe_bang(qslotkeys_sec_slot(Sk));
        false -> nil
    end,
    _3 = case (qslotkeys_hp_slot(Sk) > 0) of
        true -> secret_slot_wipe_bang(qslotkeys_hp_slot(Sk));
        false -> nil
    end,
    true.

%% Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
%% keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
% -spec quic_suite_for_key(integer(), string()) -> integer().
quic_suite_for_key(Cipher, Key) ->
    case (al_len(Key) =:= 16) of
        true -> cipher_aes_128_gcm();
        false -> case (Cipher =:= cipher_aes_256_gcm()) of
            true -> cipher_aes_256_gcm();
            false -> cipher_chacha20_poly1305()
        end
    end.

%% RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
%% (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
% -spec quic_packet_keys(integer(), string()) -> list(string()).
quic_packet_keys(Cipher, Secret) ->
    N = quic_key_len(Cipher),
    [
        quic_hkdf_label(Secret, "quic key", N),
        quic_hkdf_label(Secret, "quic iv", 12),
        quic_hkdf_label(Secret, "quic hp", N)
    ].

%% RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
%% 48-byte SHA-384); the header protection key is never updated.
% -spec quic_ku_secret(string()) -> string().
quic_ku_secret(Secret) ->
    quic_hkdf_label(
        Secret,
        "quic ku",
        case (al_len(Secret) =:= 48) of
            true -> 48;
            false -> 32
        end
    ).

%% Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret.
% -spec quic_next_app_secret(string()) -> string().
quic_next_app_secret(Secret) ->
    quic_ku_secret(Secret).

%% RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20).
% -spec quic_aead_conf_limit(integer()) -> integer().
quic_aead_conf_limit(Cipher) ->
    case (Cipher =:= cipher_chacha20_poly1305()) of
        true -> 9007199254740991;
        false -> 8388608
    end.

%% RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20).
% -spec quic_aead_integ_limit(integer()) -> integer().
quic_aead_integ_limit(Cipher) ->
    case (Cipher =:= cipher_chacha20_poly1305()) of
        true -> 68719476736;
        false -> 4503599627370496
    end.

make_unmaskedshort(Pn, Hdr, CtOff, B0) -> #unmaskedshort{pn = Pn, hdr = Hdr, ct_off = CtOff, b0 = B0}.
unmaskedshort_p(X) -> is_record(X, unmaskedshort).
unmaskedshort_pn(#unmaskedshort{pn = Val}) -> Val.
unmaskedshort_with_pn(Rec, Val) -> Rec#unmaskedshort{pn = Val}.
unmaskedshort_hdr(#unmaskedshort{hdr = Val}) -> Val.
unmaskedshort_with_hdr(Rec, Val) -> Rec#unmaskedshort{hdr = Val}.
unmaskedshort_ct_off(#unmaskedshort{ct_off = Val}) -> Val.
unmaskedshort_with_ct_off(Rec, Val) -> Rec#unmaskedshort{ct_off = Val}.
unmaskedshort_b0(#unmaskedshort{b0 = Val}) -> Val.
unmaskedshort_with_b0(Rec, Val) -> Rec#unmaskedshort{b0 = Val}.

%% Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates).
% -spec unmask_short_cipher(integer(), string(), integer(), integer(), string(), integer()) -> unmaskedshort() | nil.
unmask_short_cipher(Cipher, Pkt, Pnoff, End, Hp, Largest) ->
    Klen = quic_key_len(Cipher),
    case ((not ((Cipher =:= cipher_aes_128_gcm()) orelse
            (Cipher =:= cipher_aes_256_gcm()) orelse
            (Cipher =:= cipher_chacha20_poly1305()))) orelse
        (not (al_len(Hp) =:= Klen)) orelse
        (Pnoff < 1) orelse
        (End > al_len(Pkt)) orelse
        (End < 20) orelse
        (Pnoff > al_wrap((End - 20))) orelse
        (not ((al_at(Pkt, 0) band 128) =:= 0))) of
        true -> nil;
        false ->
            Mask = quic_hp_mask_for(Cipher, Hp, al_sub(Pkt, al_wrap((Pnoff + 4)), al_wrap((Pnoff + 20)))),
            B0 = (al_at(Pkt, 0) bxor (al_at(Mask, 0) band 31)),
            Pnlen = al_wrap(((B0 band 3) + 1)),
            Pnraw = acr_quic_wire:xor_bytes(
                al_sub(Pkt, Pnoff, al_wrap((Pnoff + Pnlen))),
                al_sub(Mask, 1, al_wrap((1 + Pnlen)))
            ),
            Pn = acr_quic_wire:pn_decode(
                Largest,
                acr_quic_wire:be_int(Pnraw, 0, al_len(Pnraw), 0),
                al_wrap((8 * Pnlen))
            ),
            Hdr = (acr_quic_wire:b1(B0) ++ al_sub(Pkt, 1, Pnoff) ++ Pnraw),
            make_unmaskedshort(Pn, Hdr, al_wrap((Pnoff + Pnlen)), B0)
    end.

%% Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv).
% -spec open_short_unmasked(integer(), string(), unmaskedshort(), integer(), string(), string()) -> string() | nil.
open_short_unmasked(Cipher, Pkt, U, End, Key, Iv) ->
    Klen = quic_key_len(Cipher),
    case ((not (al_len(Key) =:= Klen)) orelse (not (al_len(Iv) =:= 12))) of
        true -> nil;
        false ->
            quic_aead_open(
                Cipher,
                Key,
                acr_quic_wire:pn_nonce(Iv, unmaskedshort_pn(U)),
                unmaskedshort_hdr(U),
                al_sub(Pkt, unmaskedshort_ct_off(U), End)
            )
    end.

%% Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes.
% local
% -spec hp_mask_slot_or_bytes(integer(), integer(), string(), string()) -> string() | nil.
hp_mask_slot_or_bytes(Cipher, HpSlot, Hp, Sample) ->
    case ((Cipher =:= cipher_aes_128_gcm()) andalso
        (HpSlot > 0) andalso
        al_truthy(secret_slot_live_p(HpSlot))) of
        true -> al_sub(secret_slot_aes128_ecb(HpSlot, Sample), 0, 5);
        false -> case ((Cipher =:= cipher_aes_256_gcm()) andalso
            (HpSlot > 0) andalso
            al_truthy(secret_slot_live_p(HpSlot))) of
            true -> al_sub(secret_slot_aes256_ecb(HpSlot, Sample), 0, 5);
            false -> case (al_len(Hp) =:= quic_key_len(Cipher)) of
                true -> quic_hp_mask_for(Cipher, Hp, Sample);
                false -> nil
            end
        end
    end.

%% Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes.
% -spec unmask_short_slot_cipher(integer(), string(), integer(), integer(), integer(), string(), integer()) -> unmaskedshort() | nil.
unmask_short_slot_cipher(Cipher, Pkt, Pnoff, End, HpSlot, Hp, Largest) ->
    case ((not ((Cipher =:= cipher_aes_128_gcm()) orelse
            (Cipher =:= cipher_aes_256_gcm()) orelse
            (Cipher =:= cipher_chacha20_poly1305()))) orelse
        (Pnoff < 1) orelse
        (End > al_len(Pkt)) orelse
        (End < 20) orelse
        (Pnoff > al_wrap((End - 20))) orelse
        (not ((al_at(Pkt, 0) band 128) =:= 0))) of
        true -> nil;
        false -> case ((Cipher =:= cipher_aes_128_gcm()) andalso
            (HpSlot > 0) andalso
            al_truthy(secret_slot_live_p(HpSlot))) of
            true -> M5 = secret_slot_aes128_hp_mask5(HpSlot, Pkt, al_wrap((Pnoff + 4))),
            B0 = (al_at(Pkt, 0) bxor (M5 band 31)),
            Pnlen = al_wrap(((B0 band 3) + 1)),
            P0 = (al_at(Pkt, Pnoff) bxor ((M5 bsr 8) band 255)),
            P1 = case (Pnlen >= 2) of
                true -> (al_at(Pkt, al_wrap((Pnoff + 1))) bxor ((M5 bsr 16) band 255));
                false -> 0
            end,
            P2 = case (Pnlen >= 3) of
                true -> (al_at(Pkt, al_wrap((Pnoff + 2))) bxor ((M5 bsr 24) band 255));
                false -> 0
            end,
            P3 = case (Pnlen >= 4) of
                true -> (al_at(Pkt, al_wrap((Pnoff + 3))) bxor ((M5 bsr 32) band 255));
                false -> 0
            end,
            Pnraw = case (Pnlen =:= 1) of
                true -> acr_quic_wire:b1(P0);
                false -> case (Pnlen =:= 2) of
                    true -> (acr_quic_wire:b1(P0) ++ acr_quic_wire:b1(P1));
                    false -> case (Pnlen =:= 3) of
                        true -> (acr_quic_wire:b1(P0) ++ acr_quic_wire:b1(P1) ++ acr_quic_wire:b1(P2));
                        false -> (acr_quic_wire:b1(P0) ++ acr_quic_wire:b1(P1) ++ acr_quic_wire:b1(P2) ++ acr_quic_wire:b1(P3))
                    end
                end
            end,
            PnBe = case (Pnlen =:= 1) of
                true -> P0;
                false -> case (Pnlen =:= 2) of
                    true -> (al_wrap((P0 bsl 8)) bor P1);
                    false -> case (Pnlen =:= 3) of
                        true -> (al_wrap((P0 bsl 16)) bor (al_wrap((P1 bsl 8)) bor P2));
                        false -> (al_wrap((P0 bsl 24)) bor (al_wrap((P1 bsl 16)) bor (al_wrap((P2 bsl 8)) bor P3)))
                    end
                end
            end,
            Pn = acr_quic_wire:pn_decode(Largest, PnBe, al_wrap((8 * Pnlen))),
            Hdr = (acr_quic_wire:b1(B0) ++ al_sub(Pkt, 1, Pnoff) ++ Pnraw),
            make_unmaskedshort(Pn, Hdr, al_wrap((Pnoff + Pnlen)), B0);
            false -> Mask = hp_mask_slot_or_bytes(Cipher, HpSlot, Hp, al_sub(Pkt, al_wrap((Pnoff + 4)), al_wrap((Pnoff + 20)))),
            case (Mask =:= nil orelse Mask =:= []) of
                true -> nil;
                false ->
                    B0_1 = (al_at(Pkt, 0) bxor (al_at(Mask, 0) band 31)),
                    Pnlen_1 = al_wrap(((B0_1 band 3) + 1)),
                    Pnraw_1 = acr_quic_wire:xor_bytes(
                        al_sub(Pkt, Pnoff, al_wrap((Pnoff + Pnlen_1))),
                        al_sub(Mask, 1, al_wrap((1 + Pnlen_1)))
                    ),
                    Pn_1 = acr_quic_wire:pn_decode(
                        Largest,
                        acr_quic_wire:be_int(Pnraw_1, 0, al_len(Pnraw_1), 0),
                        al_wrap((8 * Pnlen_1))
                    ),
                    Hdr_1 = (acr_quic_wire:b1(B0_1) ++ al_sub(Pkt, 1, Pnoff) ++ Pnraw_1),
                    make_unmaskedshort(Pn_1, Hdr_1, al_wrap((Pnoff + Pnlen_1)), B0_1)
            end
        end
    end.

%% Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot.
% -spec open_short_slot_unmasked(integer(), string(), unmaskedshort(), integer(), integer(), string()) -> string() | nil.
open_short_slot_unmasked(Cipher, Pkt, U, End, KeySlot, Iv) ->
    case ((KeySlot =< 0) orelse
        (not al_truthy(secret_slot_live_p(KeySlot))) orelse
        (not (al_len(Iv) =:= 12))) of
        true -> nil;
        false ->
            secret_slot_aead_open(
                quic_slot_alg(Cipher),
                KeySlot,
                acr_quic_wire:pn_nonce(Iv, unmaskedshort_pn(U)),
                unmaskedshort_hdr(U),
                al_sub(Pkt, unmaskedshort_ct_off(U), End)
            )
    end.

%% Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
%% from hp-slot when > 0), with zero GC-heap AEAD key copy.
% -spec protect_short_slot_cipher(integer(), integer(), string(), integer(), integer(), string(), integer(), string(), integer(), string()) -> string().
protect_short_slot_cipher(Cipher, Phase, Dcid, Pn, LargestAcked, Payload, KeySlot, Iv, HpSlot, Hp) ->
    Pnlen = acr_quic_wire:pn_encode_len(Pn, LargestAcked),
    Hdr = (acr_quic_wire:b1((64 bor (al_wrap(((Phase band 1) bsl 2)) bor al_wrap((Pnlen - 1))))) ++ Dcid ++ acr_quic_wire:pn_bytes(Pn, Pnlen)),
    Pnoff = al_wrap((1 + al_len(Dcid))),
    Pl = acr_quic_wire:pad_min(Payload, al_wrap((4 - Pnlen))),
    Ct = secret_slot_aead_seal(quic_slot_alg(Cipher), KeySlot, acr_quic_wire:pn_nonce(Iv, Pn), Hdr, Pl),
    Soff = al_wrap((4 - Pnlen)),
    Mask = hp_mask_slot_or_bytes(Cipher, HpSlot, Hp, al_sub(Ct, Soff, al_wrap((Soff + 16)))),
    case (Mask =:= nil orelse Mask =:= []) of
        true -> "";
        false ->
            B0 = (al_at(Hdr, 0) bxor (al_at(Mask, 0) band 31)),
            Pnm = acr_quic_wire:xor_bytes(
                al_sub(Hdr, Pnoff, al_wrap((Pnoff + Pnlen))),
                al_sub(Mask, 1, al_wrap((1 + Pnlen)))
            ),
            (acr_quic_wire:b1(B0) ++ al_sub(Hdr, 1, Pnoff) ++ Pnm ++ Ct)
    end.

%% Encrypt payload under hdr and apply RFC 9001 header protection with an explicit suite.
% local
% -spec protect_raw(integer(), string(), integer(), integer(), integer(), string(), string(), string(), string(), boolean()) -> string().
protect_raw(Cipher, Hdr, Pnoff, Pnlen, Pn, Payload, Key, Iv, Hp, Long) ->
    Ct = quic_aead_seal(Cipher, Key, acr_quic_wire:pn_nonce(Iv, Pn), Hdr, Payload),
    Soff = al_wrap((4 - Pnlen)),
    Mask = quic_hp_mask_for(Cipher, Hp, al_sub(Ct, Soff, al_wrap((Soff + 16)))),
    B0 = (al_at(Hdr, 0) bxor (al_at(Mask, 0) band case al_truthy(Long) of
    true -> 15;
    false -> 31
end)),
    Pnm = acr_quic_wire:xor_bytes(
        al_sub(Hdr, Pnoff, al_wrap((Pnoff + Pnlen))),
        al_sub(Mask, 1, al_wrap((1 + Pnlen)))
    ),
    (acr_quic_wire:b1(B0) ++ al_sub(Hdr, 1, Pnoff) ++ Pnm ++ Ct).

%% Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
%% Key Phase bit (0 or 1).
% -spec protect_short_cipher(integer(), integer(), string(), integer(), integer(), string(), string(), string(), string()) -> string().
protect_short_cipher(Cipher, Phase, Dcid, Pn, LargestAcked, Payload, Key, Iv, Hp) ->
    Pnlen = acr_quic_wire:pn_encode_len(Pn, LargestAcked),
    Hdr = (acr_quic_wire:b1((64 bor (al_wrap(((Phase band 1) bsl 2)) bor al_wrap((Pnlen - 1))))) ++ Dcid ++ acr_quic_wire:pn_bytes(Pn, Pnlen)),
    protect_raw(
        Cipher,
        Hdr,
        al_wrap((1 + al_len(Dcid))),
        Pnlen,
        Pn,
        acr_quic_wire:pad_min(Payload, al_wrap((4 - Pnlen))),
        Key,
        Iv,
        Hp,
        nil
    ).

%% Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length).
% -spec protect_short_raw(string(), integer(), integer(), string(), string(), string(), string()) -> string().
protect_short_raw(Dcid, Pn, LargestAcked, Payload, Key, Iv, Hp) ->
    protect_short_cipher(cipher_for_key(Key), 0, Dcid, Pn, LargestAcked, Payload, Key, Iv, Hp).

%% Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite.
% -spec protect_long_cipher(integer(), integer(), string(), string(), string(), integer(), integer(), string(), string(), string(), string()) -> string().
protect_long_cipher(Cipher, Ptype, Dcid, Scid, Token, Pn, LargestAcked, Payload, Key, Iv, Hp) ->
    Pnlen = acr_quic_wire:pn_encode_len(Pn, LargestAcked),
    Pl = acr_quic_wire:pad_min(Payload, al_wrap((4 - Pnlen))),
    H0 = (acr_quic_wire:b1((192 bor (al_wrap((Ptype bsl 4)) bor al_wrap((Pnlen - 1))))) ++ acr_quic_wire:be32(1) ++ acr_quic_wire:b1(al_len(Dcid)) ++ Dcid ++ acr_quic_wire:b1(al_len(Scid)) ++ Scid ++ case (Ptype =:= 0) of
    true -> (acr_quic_wire:vlq(al_len(Token)) ++ Token);
    false -> ""
end),
    Lenv = acr_quic_wire:vlq(al_wrap((Pnlen + al_wrap((al_len(Pl) + 16))))),
    Hdr = (H0 ++ Lenv ++ acr_quic_wire:pn_bytes(Pn, Pnlen)),
    protect_raw(Cipher, Hdr, al_wrap((al_len(H0) + al_len(Lenv))), Pnlen, Pn, Pl, Key, Iv, Hp, true).

%% Build a protected long header packet (suite inferred from the key length).
% -spec protect_long_raw(integer(), string(), string(), string(), integer(), integer(), string(), string(), string(), string()) -> string().
protect_long_raw(Ptype, Dcid, Scid, Token, Pn, LargestAcked, Payload, Key, Iv, Hp) ->
    protect_long_cipher(
        cipher_for_key(Key),
        Ptype,
        Dcid,
        Scid,
        Token,
        Pn,
        LargestAcked,
        Payload,
        Key,
        Iv,
        Hp
    ).

%% True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
%% matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
% local
% -spec unprotect_args_ok(integer(), string(), integer(), integer(), boolean(), string(), string(), string()) -> boolean().
unprotect_args_ok(Cipher, Pkt, Pnoff, End, Long, Key, Iv, Hp) ->
    Klen = quic_key_len(Cipher),
    (((Cipher =:= cipher_aes_128_gcm()) orelse
            (Cipher =:= cipher_aes_256_gcm()) orelse
            (Cipher =:= cipher_chacha20_poly1305())) andalso
        (al_len(Key) =:= Klen) andalso
        (al_len(Hp) =:= Klen) andalso
        (al_len(Iv) =:= 12) andalso
        (Pnoff >= 1) andalso
        (End =< al_len(Pkt)) andalso
        (End >= 20) andalso
        (Pnoff =< al_wrap((End - 20))) andalso
        (Long =:= (not ((al_at(Pkt, 0) band 128) =:= 0)))).

%% Remove header protection and authenticate pkt for an explicit suite as (pn . (plaintext . first-byte)), or
%% nil; a short header Key Phase of 1 is accepted only when kp-ok, reserved bits are left to the caller.
% local
% -spec unprotect_core(integer(), string(), integer(), integer(), boolean(), string(), string(), string(), integer(), boolean()) -> {integer(), {string(), integer()}} | nil.
unprotect_core(Cipher, Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest, KpOk) ->
    case (not al_truthy(unprotect_args_ok(Cipher, Pkt, Pnoff, End, Long, Key, Iv, Hp))) of
        true -> nil;
        false ->
            Mask = quic_hp_mask_for(Cipher, Hp, al_sub(Pkt, al_wrap((Pnoff + 4)), al_wrap((Pnoff + 20)))),
            B0 = (al_at(Pkt, 0) bxor (al_at(Mask, 0) band case al_truthy(Long) of
    true -> 15;
    false -> 31
end)),
            Pnlen = al_wrap(((B0 band 3) + 1)),
            Pnraw = acr_quic_wire:xor_bytes(
                al_sub(Pkt, Pnoff, al_wrap((Pnoff + Pnlen))),
                al_sub(Mask, 1, al_wrap((1 + Pnlen)))
            ),
            Pn = acr_quic_wire:pn_decode(
                Largest,
                acr_quic_wire:be_int(Pnraw, 0, al_len(Pnraw), 0),
                al_wrap((8 * Pnlen))
            ),
            case ((not al_truthy(Long)) andalso (not al_truthy(KpOk)) andalso ((B0 band 4) =:= 4)) of
                true -> nil;
                false ->
                    Hdr = (acr_quic_wire:b1(B0) ++ al_sub(Pkt, 1, Pnoff) ++ Pnraw),
                    Pt = quic_aead_open(
                        Cipher,
                        Key,
                        acr_quic_wire:pn_nonce(Iv, Pn),
                        Hdr,
                        al_sub(Pkt, al_wrap((Pnoff + Pnlen)), End)
                    ),
                    case (Pt =:= nil orelse Pt =:= []) of
                        true -> nil;
                        false -> [Pn | al_cons(Pt, B0)]
                    end
            end
    end.

%% True when the unmasked first byte has zero RFC 9001 Section 5.4.1 reserved bits (long 0x0c, short 0x18);
%% strict additionally rejects a short header Key Phase of 1.
% local
% -spec reserved_ok(integer(), boolean(), boolean()) -> boolean().
reserved_ok(B0, Long, Strict) ->
    case al_truthy(Long) of
        true -> ((B0 band 12) =:= 0);
        false ->
            ((B0 band case al_truthy(Strict) of
    true -> 28;
    false -> 24
end) =:= 0)
    end.

%% Remove header protection and authenticate pkt without rejecting reserved header bits (for
%% RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
% -spec unprotect_raw_any(string(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> {integer(), {string(), integer()}} | nil.
unprotect_raw_any(Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest) ->
    case ((not (al_len(Key) =:= 16)) andalso (not (al_len(Key) =:= 32))) of
        true -> nil;
        false -> unprotect_core(cipher_for_key(Key), Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest, nil)
    end.

%% unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
%% spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
% -spec unprotect_raw_any_for(integer(), string(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> {integer(), {string(), integer()}} | nil.
unprotect_raw_any_for(Cipher, Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest) ->
    case ((not (al_len(Key) =:= 16)) andalso (not (al_len(Key) =:= 32))) of
        true -> nil;
        false -> unprotect_core(quic_suite_for_key(Cipher, Key), Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest, nil)
    end.

%% Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
% -spec unprotect_raw(string(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> {integer(), {string(), integer()}} | nil.
unprotect_raw(Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest) ->
    R = unprotect_raw_any(Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest),
    case ((R =:= nil orelse R =:= []) orelse (not al_truthy(reserved_ok(al_cdr(al_cdr(R)), Long, true)))) of
        true -> nil;
        false -> R
    end.

%% Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
%% Section 6) and rejects non-zero reserved bits; nil on any failure.
% -spec unprotect_cipher(integer(), string(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> {integer(), {string(), integer()}} | nil.
unprotect_cipher(Cipher, Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest) ->
    R = unprotect_core(Cipher, Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest, true),
    case ((R =:= nil orelse R =:= []) orelse (not al_truthy(reserved_ok(al_cdr(al_cdr(R)), Long, nil)))) of
        true -> nil;
        false -> R
    end.

%% Encode a DER length field (short form < 128, 1-byte or 2-byte long form).
% local
% -spec der_len(integer()) -> string().
der_len(N) ->
    case (N < 128) of
        true -> bytes_byte(N);
        false -> case (N < 256) of
            true -> (bytes_byte(129) ++ bytes_byte(N));
            false -> (bytes_byte(130) ++ u16be(N))
        end
    end.

%% Wrap DER content bytes with tag and DER length.
% local
% -spec der_wrap(integer(), string()) -> string().
der_wrap(Tag, Body) ->
    (bytes_byte(Tag) ++ der_len(al_len(Body)) ++ Body).

%% Wrap DER SEQUENCE (tag 0x30).
% local
% -spec der_seq(string()) -> string().
der_seq(Body) ->
    der_wrap(48, Body).

%% Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits.
% local
% -spec der_bits(string()) -> string().
der_bits(Body) ->
    der_wrap(3, (bytes_byte(0) ++ Body)).

%% Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate.
% -spec quic_ed25519_cert(string(), string()) -> string().
quic_ed25519_cert(Seed, Pub) ->
    EdOid = acr_quic_wire:hexc("06032b6570"),
    SigAlg = der_seq(EdOid),
    Ver = der_wrap(160, der_wrap(2, bytes_byte(2))),
    Ser = der_wrap(2, bytes_byte(1)),
    CnOid = acr_quic_wire:hexc("550403"),
    Name = der_seq(der_wrap(49, der_seq((der_wrap(6, CnOid) ++ der_wrap(12, "localhost"))))),
    Val = der_seq((der_wrap(23, "240101000000Z") ++ der_wrap(23, "340101000000Z"))),
    Spki = der_seq((SigAlg ++ der_bits(Pub))),
    Tbs = der_seq((Ver ++ Ser ++ SigAlg ++ Name ++ Val ++ Name ++ Spki)),
    Sig = acr_tls:ed25519_sign(Seed, Tbs),
    der_seq((Tbs ++ SigAlg ++ der_bits(Sig))).

%% Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
%% ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
% -spec quic_mldsa_cert(integer(), string()) -> {string(), string()} | nil.
quic_mldsa_cert(Level, Xi) ->
    case x509_pqc:mldsa_key_from_seed(Level, Xi) of
        _ -> nil;
        _ -> case x509_pqc:mldsa_spki_encode(Level, x509_pqc:mldsaprivkey_pk(k)) of
            _ -> nil;
            _ -> Alg = x509_pqc:mldsa_alg_id_der(Level),
            Name = der_seq(der_wrap(49, der_seq((der_wrap(6, acr_quic_wire:hexc("550403")) ++ der_wrap(12, "localhost"))))),
            Val = der_seq((der_wrap(23, "240101000000Z") ++ der_wrap(23, "340101000000Z"))),
            Tbs = der_seq((der_wrap(160, der_wrap(2, bytes_byte(2))) ++ der_wrap(2, bytes_byte(Level)) ++ Alg ++ Name ++ Val ++ Name ++ spki)),
            case x509_pqc:mldsa_sign_tbs(k, Tbs, "") of
                _ -> al_cons(der_seq((Tbs ++ Alg ++ der_bits(sig))), x509_pqc:mldsaprivkey_pk(k));
                _ -> nil;
                _ -> nil
            end;
            _ -> nil
        end;
        _ -> nil
    end.

%% QuicConfig seed of an ML-DSA server identity: "mldsa:", the level byte, the 32-byte seed xi, then the DER
%% certificate (a plain 32-byte seed stays an Ed25519 identity).
% -spec quic_mldsa_id_blob(integer(), string(), string()) -> string().
quic_mldsa_id_blob(Level, Xi, Cert) ->
    ("mldsa:" ++ bytes_byte(Level) ++ Xi ++ Cert).

%% ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519).
% -spec quic_id_mldsa_level(string()) -> integer().
quic_id_mldsa_level(Seed) ->
    case ((al_len(Seed) < 40) orelse (not (al_sub(Seed, 0, 6) =:= "mldsa:"))) of
        true -> 0;
        false ->
            L = al_at(Seed, 6),
            case ((L =:= 44) orelse (L =:= 65) orelse (L =:= 87)) of
                true -> L;
                false -> 0
            end
    end.

%% Leaf certificate DER a server identity presents: the ML-DSA blob's certificate or the Ed25519 self-signed one.
% -spec quic_server_cert(string(), string()) -> string().
quic_server_cert(Seed, Pub) ->
    case (quic_id_mldsa_level(Seed) > 0) of
        true -> al_sub(Seed, 39, al_len(Seed));
        false -> quic_ed25519_cert(Seed, Pub)
    end.

%% SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519.
% -spec quic_server_scheme(string(), string()) -> integer().
quic_server_scheme(Seed, Pub) ->
    case (quic_id_mldsa_level(Seed) > 0) of
        true -> sig_mldsa_for_key(Pub);
        false -> sig_ed25519()
    end.

%% Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
%% the 32-byte rnd; "" when signing fails.
% -spec quic_server_cv(string(), string(), string(), string()) -> string().
quic_server_cv(Seed, Pub, Th, Rnd) ->
    Msg = acr_quic_wire:cv_content(Th),
    Scheme = quic_server_scheme(Seed, Pub),
    case (Scheme =:= sig_ed25519()) of
        true -> tls_build_cv(acr_tls:ed25519_sign(Seed, Msg));
        false ->
            Sig = acr_tls_pqc:tls_mldsa_sign(acr_tls_pqc:tls_mldsa_scheme_kind(Scheme), al_sub(Seed, 7, 39), Msg, Rnd),
            case (Sig =:= nil orelse Sig =:= []) of
                true -> "";
                false -> tls_build_cv_scheme(Scheme, Sig)
            end
    end.

make_tlschparsed(SessionId, Cipher, PeerPub, Alpn, Tp, Err) -> #tlschparsed{session_id = SessionId, cipher = Cipher, peer_pub = PeerPub, alpn = Alpn, tp = Tp, err = Err}.
tlschparsed_p(X) -> is_record(X, tlschparsed).
tlschparsed_session_id(#tlschparsed{session_id = Val}) -> Val.
tlschparsed_with_session_id(Rec, Val) -> Rec#tlschparsed{session_id = Val}.
tlschparsed_cipher(#tlschparsed{cipher = Val}) -> Val.
tlschparsed_with_cipher(Rec, Val) -> Rec#tlschparsed{cipher = Val}.
tlschparsed_peer_pub(#tlschparsed{peer_pub = Val}) -> Val.
tlschparsed_with_peer_pub(Rec, Val) -> Rec#tlschparsed{peer_pub = Val}.
tlschparsed_alpn(#tlschparsed{alpn = Val}) -> Val.
tlschparsed_with_alpn(Rec, Val) -> Rec#tlschparsed{alpn = Val}.
tlschparsed_tp(#tlschparsed{tp = Val}) -> Val.
tlschparsed_with_tp(Rec, Val) -> Rec#tlschparsed{tp = Val}.
tlschparsed_err(#tlschparsed{err = Val}) -> Val.
tlschparsed_with_err(Rec, Val) -> Rec#tlschparsed{err = Val}.

%% Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups.
% local
% -spec build_ch(string(), string(), string(), string(), string(), integer()) -> string().
build_ch(Random, Ks, Groups, Alpn, Tp, CipherPref) ->
    Cp = pref_cipher(CipherPref),
    Suites = case (Cp =:= cipher_aes_128_gcm()) of
        true -> u16be(cipher_aes_128_gcm());
        false -> case (Cp =:= cipher_aes_256_gcm()) of
            true -> u16be(cipher_aes_256_gcm());
            false -> case (Cp =:= cipher_chacha20_poly1305()) of
                true -> u16be(cipher_chacha20_poly1305());
                false -> (u16be(cipher_aes_128_gcm()) ++ u16be(cipher_aes_256_gcm()) ++ u16be(cipher_chacha20_poly1305()))
            end
        end
    end,
    EVer = tls_ext(43, (bytes_byte(2) ++ u16be(772))),
    EGrp = tls_ext(10, vec16(Groups)),
    ESig = tls_ext(13, vec16((u16be(2055) ++ u16be(2308) ++ u16be(2309) ++ u16be(2310)))),
    EKs = tls_ext(51, vec16(Ks)),
    EAlpn = tls_ext(16, vec16(acr_quic_wire:alpn_bytes(Alpn))),
    ETp = tls_ext(57, Tp),
    Body = (u16be(771) ++ Random ++ bytes_byte(0) ++ vec16(Suites) ++ bytes_byte(1) ++ bytes_byte(0) ++ vec16((EVer ++ EGrp ++ ESig ++ EKs ++ EAlpn ++ ETp))),
    acr_quic_wire:hs_wrap(1, Body).

%% Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
%% offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
%% ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
% -spec tls_build_ch(string(), string(), string(), string(), integer()) -> string().
tls_build_ch(Random, Pub, Alpn, Tp, CipherPref) ->
    build_ch(Random, (u16be(29) ++ vec16(Pub)), u16be(29), Alpn, Tp, CipherPref).

%% Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
%% a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
% local
% -spec pick_cipher(string(), integer(), integer(), integer(), boolean(), boolean(), boolean()) -> integer().
pick_cipher(S, P, End, Pref, HasAes, HasCc, Has256) ->
    case (P >= End) of
        true ->
            case (Pref =:= cipher_aes_128_gcm()) of
                true -> case al_truthy(HasAes) of
                    true -> cipher_aes_128_gcm();
                    false -> 0
                end;
                false -> case (Pref =:= cipher_aes_256_gcm()) of
                    true -> case al_truthy(Has256) of
                        true -> cipher_aes_256_gcm();
                        false -> 0
                    end;
                    false -> case (Pref =:= cipher_chacha20_poly1305()) of
                        true -> case al_truthy(HasCc) of
                            true -> cipher_chacha20_poly1305();
                            false -> 0
                        end;
                        false -> case al_truthy(HasAes) of
                            true -> cipher_aes_128_gcm();
                            false -> case al_truthy(Has256) of
                                true -> cipher_aes_256_gcm();
                                false -> case al_truthy(HasCc) of
                                    true -> cipher_chacha20_poly1305();
                                    false -> 0
                                end
                            end
                        end
                    end
                end
            end;
        false ->
            Cs = rd16(S, P),
            pick_cipher(
                S,
                al_wrap((P + 2)),
                End,
                Pref,
                case HasAes of
                    AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                    _ ->
                        (Cs =:= cipher_aes_128_gcm())
                end,
                case HasCc of
                    AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                    _ ->
                        (Cs =:= cipher_chacha20_poly1305())
                end,
                case Has256 of
                    AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                    _ ->
                        (Cs =:= cipher_aes_256_gcm())
                end
            )
    end.

%% Check whether a 2-byte big-endian list in s[p..end) contains want.
% local
% -spec has_u16(string(), integer(), integer(), integer()) -> boolean().
has_u16(S, P, End, Want) ->
    case (al_wrap((P + 2)) > End) of
        true -> nil;
        false -> case (rd16(S, P) =:= Want) of
            true -> true;
            false -> has_u16(S, al_wrap((P + 2)), End, Want)
        end
    end.

%% Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
%% ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
% local
% -spec find_shares(string(), integer(), integer(), string(), string()) -> list(string()).
find_shares(S, P, End, X, H) ->
    case (P =:= End) of
        true -> [X, H, "1"];
        false -> case (al_wrap((P + 4)) > End) of
            true -> ["", "", "0"];
            false -> Grp = rd16(S, P),
            Kl = rd16(S, al_wrap((P + 2))),
            Nxt = al_wrap((al_wrap((P + 4)) + Kl)),
            case (Nxt > End) of
                true -> ["", "", "0"];
                false -> case (Grp =:= 29) of
                    true -> case ((not (Kl =:= 32)) orelse (al_len(X) > 0)) of
                        true -> ["", "", "0"];
                        false -> find_shares(S, Nxt, End, al_sub(S, al_wrap((P + 4)), Nxt), H)
                    end;
                    false -> case (Grp =:= 4588) of
                        true -> case ((not (Kl =:= 1216)) orelse (al_len(H) > 0)) of
                            true -> ["", "", "0"];
                            false -> find_shares(S, Nxt, End, X, al_sub(S, al_wrap((P + 4)), Nxt))
                        end;
                        false -> find_shares(S, Nxt, End, X, H)
                    end
                end
            end
        end
    end.

%% True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with.
% local
% -spec sig_any(string(), integer(), integer()) -> boolean().
sig_any(S, P, End) ->
    case has_u16(S, P, End, sig_ed25519()) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case has_u16(S, P, End, 2308) of
                AlOr_2 when AlOr_2 =/= nil, AlOr_2 =/= false -> AlOr_2;
                _ ->
                    case has_u16(S, P, End, 2309) of
                        AlOr_3 when AlOr_3 =/= nil, AlOr_3 =/= false -> AlOr_3;
                        _ ->
                            has_u16(S, P, End, 2310)
                    end
            end
    end.

%% Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share).
% local
% -spec ch_err(string()) -> list(string()).
ch_err(M) ->
    [M, "", "", "", "0", "", "0"].

%% Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
%% QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
%% Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
%% neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
% local
% -spec scan_ch_exts(string(), integer(), integer(), string(), #{integer() => boolean()}, integer(), boolean(), string(), string(), string(), boolean(), string(), boolean()) -> list(string()).
scan_ch_exts(S, P, End, WantAlpn, Seen, Cnt, V13, Pub, Alpn, Tp, GotTp, Hyb, Ghyb) ->
    case (P >= End) of
        true -> [
            case al_truthy(V13) of
                true -> "1";
                false -> "0"
            end,
            Pub,
            Alpn,
            Tp,
            case al_truthy(GotTp) of
                true -> "1";
                false -> "0"
            end,
            Hyb,
            case al_truthy(Ghyb) of
                true -> "1";
                false -> "0"
            end
        ];
        false -> case ((al_wrap((P + 4)) > End) orelse (Cnt >= 64)) of
            true -> ch_err("E");
            false -> Et = rd16(S, P),
            El = rd16(S, al_wrap((P + 2))),
            B0 = al_wrap((P + 4)),
            Nxt = al_wrap((B0 + El)),
            Sn = al_put(Seen, Et, true),
            C1 = al_wrap((Cnt + 1)),
            case (Nxt > End) of
                true -> ch_err("E");
                false -> case maps:is_key(Et, Seen) of
                    true -> ch_err("I");
                    false -> case (Et =:= 43) of
                        true -> Ok = case (El >= 3) of
                            true ->
                                case (al_wrap((1 + al_at(S, B0))) =:= El) of
                                    true ->
                                        has_u16(S, al_wrap((B0 + 1)), Nxt, 772);
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        scan_ch_exts(
                            S,
                            Nxt,
                            End,
                            WantAlpn,
                            Sn,
                            C1,
                            case V13 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ok end,
                            Pub,
                            Alpn,
                            Tp,
                            GotTp,
                            Hyb,
                            Ghyb
                        );
                        false -> case (Et =:= 13) of
                            true -> case ((El < 4) orelse (not ((El band 1) =:= 0)) orelse (not (al_wrap((2 + rd16(S, B0))) =:= El))) of
                                true -> ch_err("E");
                                false -> case (not al_truthy(sig_any(S, al_wrap((B0 + 2)), Nxt))) of
                                    true -> ch_err("S");
                                    false -> scan_ch_exts(S, Nxt, End, WantAlpn, Sn, C1, V13, Pub, Alpn, Tp, GotTp, Hyb, Ghyb)
                                end
                            end;
                            false -> case (Et =:= 10) of
                                true -> case ((El < 4) orelse (not ((El band 1) =:= 0)) orelse (not (al_wrap((2 + rd16(S, B0))) =:= El))) of
                                    true -> ch_err("E");
                                    false ->
                                        scan_ch_exts(
                                            S,
                                            Nxt,
                                            End,
                                            WantAlpn,
                                            Sn,
                                            C1,
                                            V13,
                                            Pub,
                                            Alpn,
                                            Tp,
                                            GotTp,
                                            Hyb,
                                            has_u16(S, al_wrap((B0 + 2)), Nxt, 4588)
                                        )
                                end;
                                false -> case (Et =:= 51) of
                                    true -> K = case ((El >= 2) andalso (al_wrap((2 + rd16(S, B0))) =:= El)) of
                                        true -> find_shares(S, al_wrap((B0 + 2)), Nxt, "", "");
                                        false -> ["", "", "0"]
                                    end,
                                    case (not (al_nth(2, K) =:= "1")) of
                                        true -> ch_err("P");
                                        false -> scan_ch_exts(S, Nxt, End, WantAlpn, Sn, C1, V13, al_nth(0, K), Alpn, Tp, GotTp, al_nth(1, K), Ghyb)
                                    end;
                                    false -> case (Et =:= 16) of
                                        true -> A = case ((El >= 2) andalso (al_wrap((2 + rd16(S, B0))) =:= El)) of
                                            true -> find_alpn(S, al_wrap((B0 + 2)), Nxt, WantAlpn);
                                            false -> ""
                                        end,
                                        scan_ch_exts(
                                            S,
                                            Nxt,
                                            End,
                                            WantAlpn,
                                            Sn,
                                            C1,
                                            V13,
                                            Pub,
                                            case (al_len(A) > 0) of
                                                true -> A;
                                                false -> Alpn
                                            end,
                                            Tp,
                                            GotTp,
                                            Hyb,
                                            Ghyb
                                        );
                                        false -> case (Et =:= 57) of
                                            true -> scan_ch_exts(S, Nxt, End, WantAlpn, Sn, C1, V13, Pub, Alpn, al_sub(S, B0, Nxt), true, Hyb, Ghyb);
                                            false -> scan_ch_exts(S, Nxt, End, WantAlpn, Sn, C1, V13, Pub, Alpn, Tp, GotTp, Hyb, Ghyb)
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

%% Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "".
% local
% -spec find_alpn(string(), integer(), integer(), string()) -> string().
find_alpn(S, P, End, Want) ->
    case (P >= End) of
        true -> "";
        false ->
            N = al_at(S, P),
            Nxt = al_wrap((al_wrap((P + 1)) + N)),
            case ((N =:= 0) orelse (Nxt > End)) of
                true -> "";
                false -> case (al_sub(S, al_wrap((P + 1)), Nxt) =:= Want) of
                    true -> Want;
                    false -> find_alpn(S, Nxt, End, Want)
                end
            end
    end.

%% Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
%% (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
% local
% -spec select_share(string(), string(), integer()) -> string().
select_share(Xpub, Hyb, Pref) ->
    case ((al_len(Hyb) =:= 1216) andalso (not al_truthy(pref_classic(Pref)))) of
        true -> Hyb;
        false -> case al_truthy(pref_pq_only(Pref)) of
            true -> "";
            false -> Xpub
        end
    end.

%% Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP.
% local
% -spec ch_from_scan(list(string()), string(), integer(), string(), integer()) -> tlschparsed().
ch_from_scan(Ex, Sid, Cipher, WantAlpn, Pref) ->
    V13 = al_nth(0, Ex),
    Hyb = al_nth(5, Ex),
    Share = select_share(al_nth(1, Ex), Hyb, Pref),
    Alpn = al_nth(2, Ex),
    case (V13 =:= "E") of
        true -> make_tlschparsed("", 0, "", "", "", 306);
        false -> case (V13 =:= "I") of
            true -> make_tlschparsed("", 0, "", "", "", 303);
            false -> case (V13 =:= "P") of
                true -> make_tlschparsed("", 0, "", "", "", 303);
                false -> case (V13 =:= "S") of
                    true -> make_tlschparsed("", 0, "", "", "", 296);
                    false -> case (not (V13 =:= "1")) of
                        true -> make_tlschparsed("", 0, "", "", "", 326);
                        false -> case ((al_len(Hyb) > 0) andalso (not (al_nth(6, Ex) =:= "1"))) of
                            true -> make_tlschparsed("", 0, "", "", "", 303);
                            false -> case (Cipher =:= 0) of
                                true -> make_tlschparsed("", 0, "", "", "", 296);
                                false -> case (al_len(Share) =:= 0) of
                                    true -> make_tlschparsed("", 0, "", "", "", 296);
                                    false -> case (not (Alpn =:= WantAlpn)) of
                                        true -> make_tlschparsed("", 0, "", "", "", 376);
                                        false -> case (not (al_nth(4, Ex) =:= "1")) of
                                            true -> make_tlschparsed("", 0, "", "", "", 365);
                                            false -> make_tlschparsed(Sid, Cipher, Share, Alpn, al_nth(3, Ex), 0)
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

%% Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
%% cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
% -spec tls_parse_ch(string(), string(), integer()) -> tlschparsed().
tls_parse_ch(Body, WantAlpn, CipherPref) ->
    N = al_len(Body),
    case ((N < 39) orelse (not (rd16(Body, 0) =:= 771))) of
        true -> make_tlschparsed("", 0, "", "", "", 306);
        false ->
            Sidl = al_at(Body, 34),
            P1 = al_wrap((35 + Sidl)),
            case ((Sidl > 32) orelse (al_wrap((P1 + 2)) > N)) of
                true -> make_tlschparsed("", 0, "", "", "", 306);
                false ->
                    Sid = al_sub(Body, 35, P1),
                    Csl = rd16(Body, P1),
                    P2 = al_wrap((al_wrap((P1 + 2)) + Csl)),
                    case ((Csl < 2) orelse (not ((Csl band 1) =:= 0)) orelse (al_wrap((P2 + 1)) > N)) of
                        true -> make_tlschparsed("", 0, "", "", "", 306);
                        false ->
                            Cipher = pick_cipher(Body, al_wrap((P1 + 2)), P2, pref_cipher(CipherPref), nil, nil, nil),
                            Cml = al_at(Body, P2),
                            P3 = al_wrap((al_wrap((P2 + 1)) + Cml)),
                            case ((not (Cml =:= 1)) orelse
                                (al_wrap((P3 + 2)) > N) orelse
                                (not (al_at(Body, al_wrap((P2 + 1))) =:= 0))) of
                                true -> make_tlschparsed("", 0, "", "", "", 306);
                                false ->
                                    Extl = rd16(Body, P3),
                                    E0 = al_wrap((P3 + 2)),
                                    case (not (al_wrap((E0 + Extl)) =:= N)) of
                                        true -> make_tlschparsed("", 0, "", "", "", 306);
                                        false ->
                                            ch_from_scan(
                                                scan_ch_exts(Body, E0, N, WantAlpn, #{}, 0, nil, "", "", "", nil, "", nil),
                                                Sid,
                                                Cipher,
                                                WantAlpn,
                                                CipherPref
                                            )
                                    end
                            end
                    end
            end
    end.

%% Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and the selected key share: a
%% 32-byte X25519 key or a 1120-byte X25519MLKEM768 share (ML-KEM-768 ciphertext || X25519 key).
% -spec tls_build_sh(string(), string(), integer(), string()) -> string().
tls_build_sh(Random, SessionId, Cipher, Pub) ->
    EVer = tls_ext(43, u16be(772)),
    EKs = tls_ext(
        51,
        (u16be(
            case (al_len(Pub) =:= 1120) of
                true -> 4588;
                false -> 29
            end
        ) ++ vec16(Pub))
    ),
    Body = (u16be(771) ++ Random ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ u16be(Cipher) ++ bytes_byte(0) ++ vec16((EVer ++ EKs))),
    acr_quic_wire:hs_wrap(2, Body).

%% True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size.
% local
% -spec sh_share_ok(string(), integer(), integer(), integer()) -> boolean().
sh_share_ok(S, B0, El, Pref) ->
    Grp = rd16(S, B0),
    Kl = rd16(S, al_wrap((B0 + 2))),
    case ((El =:= 36) andalso (Grp =:= 29) andalso (Kl =:= 32)) of
        true -> (not al_truthy(pref_pq_only(Pref)));
        false -> case ((El =:= 1124) andalso (Grp =:= 4588) andalso (Kl =:= 1120)) of
            true -> pref_offer_pq(Pref);
            false -> nil
        end
    end.

%% Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
%% > 64 extensions and a group the client did not offer.
% local
% -spec scan_sh_exts(string(), integer(), integer(), #{integer() => boolean()}, integer(), boolean(), string(), integer()) -> string() | nil.
scan_sh_exts(S, P, End, Seen, Cnt, V13, Pub, Pref) ->
    case (P >= End) of
        true -> case (al_truthy(V13) andalso (al_len(Pub) > 0)) of
            true -> Pub;
            false -> nil
        end;
        false -> case ((al_wrap((P + 4)) > End) orelse (Cnt >= 64)) of
            true -> nil;
            false -> Et = rd16(S, P),
            El = rd16(S, al_wrap((P + 2))),
            B0 = al_wrap((P + 4)),
            Nxt = al_wrap((B0 + El)),
            case ((Nxt > End) orelse maps:is_key(Et, Seen)) of
                true -> nil;
                false -> case (Et =:= 43) of
                    true -> case ((El =:= 2) andalso (rd16(S, B0) =:= 772)) of
                        true -> scan_sh_exts(S, Nxt, End, al_put(Seen, Et, true), al_wrap((Cnt + 1)), true, Pub, Pref);
                        false -> nil
                    end;
                    false -> case (Et =:= 51) of
                        true -> case ((El >= 4) andalso al_truthy(sh_share_ok(S, B0, El, Pref))) of
                            true ->
                                scan_sh_exts(
                                    S,
                                    Nxt,
                                    End,
                                    al_put(Seen, Et, true),
                                    al_wrap((Cnt + 1)),
                                    V13,
                                    al_sub(S, al_wrap((B0 + 4)), Nxt),
                                    Pref
                                );
                            false -> nil
                        end;
                        false -> scan_sh_exts(S, Nxt, End, al_put(Seen, Et, true), al_wrap((Cnt + 1)), V13, Pub, Pref)
                    end
                end
            end
        end
    end.

%% RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
% local
% -spec hrr_random() -> string().
hrr_random() ->
    acr_quic_wire:hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c").

%% Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
%% X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
%% Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
% -spec tls_parse_sh(string(), integer()) -> {integer(), string()} | nil.
tls_parse_sh(Body, CipherPref) ->
    N = al_len(Body),
    Cp = pref_cipher(CipherPref),
    case ((N < 40) orelse (not (rd16(Body, 0) =:= 771)) orelse (al_sub(Body, 2, 34) =:= hrr_random())) of
        true -> nil;
        false ->
            Sidl = al_at(Body, 34),
            P1 = al_wrap((35 + Sidl)),
            case ((not (Sidl =:= 0)) orelse (al_wrap((P1 + 5)) > N)) of
                true -> nil;
                false ->
                    Cs = rd16(Body, P1),
                    Comp = al_at(Body, al_wrap((P1 + 2))),
                    Extl = rd16(Body, al_wrap((P1 + 3))),
                    E0 = al_wrap((P1 + 5)),
                    CsOk = (((Cs =:= cipher_aes_128_gcm()) orelse
                            (Cs =:= cipher_aes_256_gcm()) orelse
                            (Cs =:= cipher_chacha20_poly1305())) andalso
                        ((Cp =:= 0) orelse (Cs =:= Cp))),
                    case ((not al_truthy(CsOk)) orelse (not (Comp =:= 0)) orelse (not (al_wrap((E0 + Extl)) =:= N))) of
                        true -> nil;
                        false ->
                            Pub = scan_sh_exts(Body, E0, N, #{}, 0, nil, "", CipherPref),
                            case (Pub =:= nil orelse Pub =:= []) of
                                true -> nil;
                                false -> al_cons(Cs, Pub)
                            end
                    end
            end
    end.

%% Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039).
% -spec tls_build_ee(string(), string()) -> string().
tls_build_ee(Alpn, Tp) ->
    Exts = (tls_ext(16, vec16(acr_quic_wire:alpn_bytes(Alpn))) ++ tls_ext(57, Tp)),
    acr_quic_wire:hs_wrap(8, vec16(Exts)).

%% Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions.
% local
% -spec scan_ee_exts(string(), integer(), integer(), #{integer() => boolean()}, integer(), string(), string(), boolean()) -> {string(), string()} | nil.
scan_ee_exts(S, P, End, Seen, Cnt, Alpn, Tp, GotTp) ->
    case (P >= End) of
        true -> case al_truthy(GotTp) of
            true -> al_cons(Alpn, Tp);
            false -> nil
        end;
        false -> case ((al_wrap((P + 4)) > End) orelse (Cnt >= 64)) of
            true -> nil;
            false -> Et = rd16(S, P),
            El = rd16(S, al_wrap((P + 2))),
            B0 = al_wrap((P + 4)),
            Nxt = al_wrap((B0 + El)),
            case ((Nxt > End) orelse maps:is_key(Et, Seen)) of
                true -> nil;
                false -> case (Et =:= 16) of
                    true -> case ((El < 4) orelse (not (al_wrap((2 + rd16(S, B0))) =:= El))) of
                        true -> nil;
                        false ->
                            Al = al_at(S, al_wrap((B0 + 2))),
                            case (not (al_wrap((al_wrap((B0 + 3)) + Al)) =:= Nxt)) of
                                true -> nil;
                                false ->
                                    scan_ee_exts(
                                        S,
                                        Nxt,
                                        End,
                                        al_put(Seen, Et, true),
                                        al_wrap((Cnt + 1)),
                                        al_sub(S, al_wrap((B0 + 3)), Nxt),
                                        Tp,
                                        GotTp
                                    )
                            end
                    end;
                    false -> case (Et =:= 57) of
                        true -> scan_ee_exts(
                            S,
                            Nxt,
                            End,
                            al_put(Seen, Et, true),
                            al_wrap((Cnt + 1)),
                            Alpn,
                            al_sub(S, B0, Nxt),
                            true
                        );
                        false -> scan_ee_exts(S, Nxt, End, al_put(Seen, Et, true), al_wrap((Cnt + 1)), Alpn, Tp, GotTp)
                    end
                end
            end
        end
    end.

%% Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil.
% -spec tls_parse_ee(string()) -> {string(), string()} | nil.
tls_parse_ee(Body) ->
    N = al_len(Body),
    case (N < 2) of
        true -> nil;
        false ->
            Extl = rd16(Body, 0),
            case (not (al_wrap((2 + Extl)) =:= N)) of
                true -> nil;
                false -> scan_ee_exts(Body, 2, N, #{}, 0, "", "", nil)
            end
    end.

%% Build a standard RFC 8446 Certificate message containing one X.509 DER certificate.
% -spec tls_build_cert(string()) -> string().
tls_build_cert(CertDer) ->
    Entry = (vec24(CertDer) ++ u16be(0)),
    acr_quic_wire:hs_wrap(11, (bytes_byte(0) ++ vec24(Entry))).

%% Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation.
% local
% -spec walk_cert_entries(string(), integer(), integer()) -> boolean().
walk_cert_entries(Body, P, End) ->
    case (P =:= End) of
        true -> true;
        false -> case (al_wrap((P + 5)) > End) of
            true -> nil;
            false -> Clen = acr_quic_wire:rd24(Body, P),
            C1 = al_wrap((al_wrap((P + 3)) + Clen)),
            case ((Clen =:= 0) orelse (al_wrap((C1 + 2)) > End)) of
                true -> nil;
                false ->
                    Extl = rd16(Body, C1),
                    Nxt = al_wrap((al_wrap((C1 + 2)) + Extl)),
                    case (Nxt > End) of
                        true -> nil;
                        false -> walk_cert_entries(Body, Nxt, End)
                    end
            end
        end
    end.

%% Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil.
% -spec tls_parse_cert(string()) -> string() | nil.
tls_parse_cert(Body) ->
    Leaf = cert_leaf(Body),
    case (Leaf =:= nil orelse Leaf =:= []) of
        true -> nil;
        false -> acr_tls:acr_tls_cert_pubkey(Leaf)
    end.

%% Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil.
% local
% -spec cert_leaf(string()) -> string() | nil.
cert_leaf(Body) ->
    N = al_len(Body),
    case (N < 7) of
        true -> nil;
        false ->
            Ctxl = al_at(Body, 0),
            P1 = al_wrap((1 + Ctxl)),
            case ((not (Ctxl =:= 0)) orelse (al_wrap((P1 + 6)) > N)) of
                true -> nil;
                false ->
                    Listl = acr_quic_wire:rd24(Body, P1),
                    P2 = al_wrap((P1 + 3)),
                    case ((Listl < 5) orelse (not (al_wrap((P2 + Listl)) =:= N))) of
                        true -> nil;
                        false ->
                            Clen = acr_quic_wire:rd24(Body, P2),
                            C0 = al_wrap((P2 + 3)),
                            C1 = al_wrap((C0 + Clen)),
                            case ((Clen =:= 0) orelse (al_wrap((C1 + 2)) > N)) of
                                true -> nil;
                                false ->
                                    Extl = rd16(Body, C1),
                                    Nxt = al_wrap((al_wrap((C1 + 2)) + Extl)),
                                    case ((Nxt > N) orelse (not al_truthy(walk_cert_entries(Body, Nxt, N)))) of
                                        true -> nil;
                                        false -> al_sub(Body, C0, C1)
                                    end
                            end
                    end
            end
    end.

%% Leaf public key of a Certificate body as (kind . key): ('ed25519 . 32-byte key) for an Ed25519 leaf, or
%% ('mldsa44 / 'mldsa65 / 'mldsa87 . FIPS 204 key) for an ML-DSA leaf parsed by lib/acr_tls_asn1.aln; nil otherwise.
% -spec tls_parse_cert_key(string()) -> {atom(), string()} | nil.
tls_parse_cert_key(Body) ->
    Leaf = cert_leaf(Body),
    case (Leaf =:= nil orelse Leaf =:= []) of
        true -> nil;
        false ->
            Ed = acr_tls:acr_tls_cert_pubkey(Leaf),
            case ((not (Ed =:= nil orelse Ed =:= [])) andalso (al_len(Ed) =:= 32)) of
                true -> al_cons(ed25519, Ed);
                false ->
                    Cs = acr_tls_asn1:x509_parse_list([Leaf], nil),
                    case ((Cs =:= nil orelse Cs =:= []) orelse al_null(al_car(Cs))) of
                        true -> nil;
                        false ->
                            Pk = acr_tls_asn1:x509certificate_public_key(al_car(Cs)),
                            Kind = acr_tls_asn1:x509publickey_kind(Pk),
                            case (acr_tls_pqc:tls_mldsa_level(Kind) > 0) of
                                true -> al_cons(Kind, acr_tls_asn1:x509publickey_key(Pk));
                                false -> nil
                            end
                    end
            end
    end.

%% Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
% -spec tls_build_cv(string()) -> string().
tls_build_cv(Sig) ->
    tls_build_cv_scheme(sig_ed25519(), Sig).

%% Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme.
% -spec tls_build_cv_scheme(integer(), string()) -> string().
tls_build_cv_scheme(Scheme, Sig) ->
    acr_quic_wire:hs_wrap(15, (u16be(Scheme) ++ vec16(Sig))).

%% RFC 8032 Ed25519 SignatureScheme (0x0807).
% -spec sig_ed25519() -> integer().
sig_ed25519() ->
    2055.

%% ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0.
% -spec sig_mldsa_for_key(string()) -> integer().
sig_mldsa_for_key(Pk) ->
    case (al_len(Pk) =:= 1312) of
        true -> 2308;
        false -> case (al_len(Pk) =:= 1952) of
            true -> 2309;
            false -> case (al_len(Pk) =:= 2592) of
                true -> 2310;
                false -> 0
            end
        end
    end.

%% Verify a server CertificateVerify (scheme . sig) over the content for transcript hash th against the
%% certificate key pk: Ed25519 (32-byte key, 0x0807) or the pure ML-DSA level matching pk's length (empty context).
% -spec quic_cv_verify(string(), integer(), string(), string()) -> boolean().
quic_cv_verify(Pk, Scheme, Sig, Th) ->
    Msg = acr_quic_wire:cv_content(Th),
    case ((Scheme =:= sig_ed25519()) andalso (al_len(Pk) =:= 32) andalso (al_len(Sig) =:= 64)) of
        true -> acr_tls:ed25519_verify(Pk, Msg, Sig);
        false -> case ((Scheme > 0) andalso (Scheme =:= sig_mldsa_for_key(Pk))) of
            true -> acr_tls_pqc:tls_mldsa_verify(acr_tls_pqc:tls_mldsa_scheme_kind(Scheme), Pk, Msg, Sig);
            false -> nil
        end
    end.

%% True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms.
% -spec tls_ch_sig_offered(string(), integer()) -> boolean().
tls_ch_sig_offered(Body, Scheme) ->
    P1 = al_wrap((35 + al_at(Body, 34))),
    P2 = al_wrap((al_wrap((P1 + 2)) + rd16(Body, P1))),
    P3 = al_wrap((al_wrap((P2 + 1)) + al_at(Body, P2))),
    ch_sig_scan(Body, al_wrap((P3 + 2)), al_len(Body), Scheme).

%% Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme.
% local
% -spec ch_sig_scan(string(), integer(), integer(), integer()) -> boolean().
ch_sig_scan(S, P, End, Scheme) ->
    case (al_wrap((P + 4)) > End) of
        true -> nil;
        false ->
            Nxt = al_wrap((al_wrap((P + 4)) + rd16(S, al_wrap((P + 2))))),
            case (Nxt > End) of
                true -> nil;
                false -> case ((rd16(S, P) =:= 13) andalso (al_wrap((Nxt - P)) >= 6)) of
                    true -> has_u16(S, al_wrap((P + 6)), Nxt, Scheme);
                    false -> ch_sig_scan(S, Nxt, End, Scheme)
                end
            end
    end.

%% Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil.
% -spec tls_parse_cv(string()) -> {integer(), string()} | nil.
tls_parse_cv(Body) ->
    N = al_len(Body),
    case (N < 4) of
        true -> nil;
        false ->
            Alg = rd16(Body, 0),
            Sl = rd16(Body, 2),
            case (not (al_wrap((4 + Sl)) =:= N)) of
                true -> nil;
                false -> al_cons(Alg, al_sub(Body, 4, N))
            end
    end.

%% Per-connection key material from the CSPRNG-derived X25519 private scalar under a distinct label, so
%% the hybrid's ML-KEM seed, encapsulation message and X25519 scalar are independent of the classic share.
% local
% -spec kex_derive(string(), string(), integer()) -> string().
kex_derive(Priv, Label, N) ->
    acr_tls:hkdf_expand_label(Priv, Label, "", N).

%% True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
%% constant time; crypto already rejects low-order points, this guards the combined value too).
% local
% -spec hybrid_ss_ok(string()) -> boolean().
hybrid_ss_ok(Ss) ->
    ((al_len(Ss) =:= 64) andalso
        (not al_truthy(acr_quic_wire:ct_eq(al_sub(Ss, 32, 64), acr_quic_wire:zeros(32)))) andalso
        (not al_truthy(acr_quic_wire:ct_eq(al_sub(Ss, 0, 32), acr_quic_wire:zeros(32))))).

%% Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "".
% -spec quic_hybrid_client_share(string()) -> string().
quic_hybrid_client_share(Priv) ->
    case crypto_mlkem:x25519_mlkem768_client_share(
    kex_derive(Priv, "quic mlkem seed", 64),
    kex_derive(Priv, "quic hybrid x25519", 32)
) of
        _ -> s;
        _ -> "";
        _ -> nil
    end.

%% Server key agreement on the selected client share as (server-share . shared-secret): a 32-byte X25519 key
%% gives the classic share and secret, a 1216-byte hybrid share is validated (FIPS 203 Section 7.2 length and
%% modulus check, non-zero X25519 output) and encapsulated into a 1120-byte share and 64-byte secret.
%% Any failure returns ("" . "").
% -spec quic_srv_kex(string(), string()) -> {string(), string()}.
quic_srv_kex(Priv, Peer) ->
    case (al_len(Peer) =:= 32) of
        true -> Ss = acr_tls:x25519_scalarmult(Priv, Peer),
        case al_truthy(acr_quic_wire:ct_eq(Ss, acr_quic_wire:zeros(32))) of
            true -> al_cons("", "");
            false -> al_cons(acr_tls:x25519_base(Priv), Ss)
        end;
        false -> case (al_len(Peer) =:= 1216) of
            true -> case crypto_mlkem:x25519_mlkem768_server_encaps(
    Peer,
    kex_derive(Priv, "quic mlkem m", 32),
    kex_derive(Priv, "quic hybrid x25519", 32)
) of
                _ -> case al_truthy(hybrid_ss_ok(crypto_mlkem:kemenc_ss(enc))) of
                    true -> al_cons(crypto_mlkem:kemenc_ct(enc), crypto_mlkem:kemenc_ss(enc));
                    false -> al_cons("", "")
                end;
                _ -> al_cons("", "");
                _ -> nil
            end;
            false -> al_cons("", "")
        end
    end.

%% Client shared secret from the ServerHello share (32-byte X25519 or 1120-byte hybrid), or "" for a
%% degenerate X25519 output or a malformed share; a tampered ML-KEM ciphertext yields the FIPS 203 implicit
%% rejection secret, which then fails the server Finished check.
% -spec quic_cli_kex(string(), string()) -> string().
quic_cli_kex(Priv, Peer) ->
    case (al_len(Peer) =:= 32) of
        true -> Ss = acr_tls:x25519_scalarmult(Priv, Peer),
        case al_truthy(acr_quic_wire:ct_eq(Ss, acr_quic_wire:zeros(32))) of
            true -> "";
            false -> Ss
        end;
        false -> case (al_len(Peer) =:= 1120) of
            true -> case crypto_mlkem:x25519_mlkem768_client_decaps(
    kex_derive(Priv, "quic mlkem seed", 64),
    kex_derive(Priv, "quic hybrid x25519", 32),
    Peer
) of
                _ -> case al_truthy(hybrid_ss_ok(ss)) of
                    true -> ss;
                    false -> ""
                end;
                _ -> "";
                _ -> nil
            end;
            false -> ""
        end
    end.

%% Build the QUIC ClientHello for the X25519 scalar priv under cipher-pref: X25519 alone by default, the
%% X25519MLKEM768 share followed by X25519 with kex-pq-flag, or the hybrid share alone with kex-pq-only-flag.
%% The hybrid ClientHello exceeds one 1200-byte Initial and is carried in several CRYPTO frames.
% -spec quic_build_ch(string(), string(), string(), string(), integer()) -> string().
quic_build_ch(Random, Priv, Alpn, Tp, CipherPref) ->
    Xks = (u16be(29) ++ vec16(acr_tls:x25519_base(Priv))),
    Hyb = case al_truthy(pref_offer_pq(CipherPref)) of
        true -> quic_hybrid_client_share(Priv);
        false -> ""
    end,
    Hks = case (al_len(Hyb) =:= 1216) of
        true -> (u16be(4588) ++ vec16(Hyb));
        false -> ""
    end,
    case (al_len(Hks) =:= 0) of
        true -> build_ch(Random, Xks, u16be(29), Alpn, Tp, CipherPref);
        false -> case al_truthy(pref_pq_only(CipherPref)) of
            true -> build_ch(Random, Hks, u16be(4588), Alpn, Tp, CipherPref);
            false -> build_ch(Random, (Hks ++ Xks), (u16be(4588) ++ u16be(29)), Alpn, Tp, CipherPref)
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

