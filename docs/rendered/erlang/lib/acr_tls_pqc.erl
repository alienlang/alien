% [Alien pure view (erlang) | 20 fns, 0 structs | 0 effectful]
-module(acr_tls_pqc).
-export([tls_record_seal/4, tls_record_open/4, tls_next_traffic/2, tls_slot_alg/1, tls_slot_klen_tag/1, tls_slot_from_key/1, tls_slot_seal/5, tls_slot_open/5, tls_slot_next_traffic/3, tls_slot_wipe_all_bang/4, tls_mldsa_level/1, tls_mldsa_scheme_kind/1, tls_mldsa_sign/4, tls_mldsa_verify/4, tls_pqc_self_check/0]).

% module acr_tls_pqc

%% AEAD inputs inside the RFC 8446 / SP 800-38D limits for a record key: 12-byte nonce, plaintext under 2^32-2 blocks.
% local
% -spec record_inputs_ok(string(), string(), integer()) -> boolean().
record_inputs_ok(Key, Nonce, N) ->
    Kl = al_len(Key),
    (((Kl =:= 16) orelse (Kl =:= 32) orelse ((Kl =:= 33) andalso (al_at(Key, 32) =:= 2))) andalso
        (al_len(Nonce) =:= 12) andalso
        (N >= 0) andalso
        (N =< 68719476704)).

%% Seal plaintext as ciphertext || 16-byte tag under the record key's suite: AES-128-GCM (16 bytes),
%% ChaCha20-Poly1305 (32 bytes) or AES-256-GCM (32 key bytes plus the 0x02 suite byte); errors on invalid inputs.
% -spec tls_record_seal(string(), string(), string(), string()) -> string().
tls_record_seal(Key, Nonce, Aad, Plaintext) ->
    case (not al_truthy(record_inputs_ok(Key, Nonce, al_len(Plaintext)))) of
        true -> error("TLS record AEAD: invalid key or nonce");
        false -> case (al_len(Key) =:= 16) of
            true -> bytes_aes128_gcm_seal(Key, Nonce, Aad, Plaintext);
            false -> case (al_len(Key) =:= 33) of
                true -> bytes_aes256_gcm_seal(al_sub(Key, 0, 32), Nonce, Aad, Plaintext);
                false -> bytes_chacha20_poly1305_seal(Key, Nonce, Aad, Plaintext)
            end
        end
    end.

%% Open ciphertext || tag under the record key's suite; nil on malformed input or authentication failure.
% -spec tls_record_open(string(), string(), string(), string()) -> string() | nil.
tls_record_open(Key, Nonce, Aad, Ct) ->
    case ((al_len(Ct) < 16) orelse
        (not al_truthy(record_inputs_ok(Key, Nonce, al_wrap((al_len(Ct) - 16)))))) of
        true -> nil;
        false -> case (al_len(Key) =:= 16) of
            true -> bytes_aes128_gcm_open(Key, Nonce, Aad, Ct);
            false -> case (al_len(Key) =:= 33) of
                true -> bytes_aes256_gcm_open(al_sub(Key, 0, 32), Nonce, Aad, Ct);
                false -> bytes_chacha20_poly1305_open(Key, Nonce, Aad, Ct)
            end
        end
    end.

%% RFC 8446 7.2 KeyUpdate for the suite of record key key: the "traffic upd" successor of secret (Hash.length
%% bytes) with its record key and IV, as #(secret key iv).
% -spec tls_next_traffic(string(), string()) -> {string(), string(), string()}.
tls_next_traffic(Secret, Key) ->
    Cipher = tls_key_cipher(Key),
    Hl = tls_cipher_hash_len(Cipher),
    Next = hkdf_expand_label_h(Hl, Secret, "traffic upd", "", Hl),
    al_vec([Next, tls_traffic_key(Cipher, Next), tls_traffic_iv(Cipher, Next)]).

%% SecretSlot AEAD alg ID for a TLS 1.3 cipher suite: 4865->1 (AES-128-GCM), 4866->2 (AES-256-GCM), 4867->3 (ChaCha20).
% -spec tls_slot_alg(integer()) -> integer().
tls_slot_alg(Cipher) ->
    case (Cipher =:= 4865) of
        true -> 1;
        false -> case (Cipher =:= 4866) of
            true -> 2;
            false -> 3
        end
    end.

%% Tagged key length matching tls-record-limit: 16 (AES-128-GCM), 33 (AES-256-GCM), 32 (ChaCha20-Poly1305).
% -spec tls_slot_klen_tag(integer()) -> integer().
tls_slot_klen_tag(Cipher) ->
    case (Cipher =:= 4865) of
        true -> 16;
        false -> case (Cipher =:= 4866) of
            true -> 33;
            false -> 32
        end
    end.

%% Build an RFC 8446 Section 7.1 HkdfLabel info string for secret-slot-hkdf-expand / -iv12.
% local
% -spec tls_hkdf_label_info(integer(), string()) -> string().
tls_hkdf_label_info(OutLen, Label) ->
    Full = ("tls13 " ++ Label),
    (bytes_byte(((OutLen bsr 8) band 255)) ++ bytes_byte((OutLen band 255)) ++ bytes_byte(al_len(Full)) ++ Full ++ bytes_byte(0)).

%% Move a TLS traffic key (16 B, 32 B, or 33 B tagged AES-256) into a non-moving SecretSlot (0 if empty).
% -spec tls_slot_from_key(string()) -> integer().
tls_slot_from_key(K) ->
    N = al_len(K),
    case (N =:= 0) of
        true -> 0;
        false -> case (N =:= 33) of
            true -> secret_slot_from_bytes(al_sub(K, 0, 32));
            false -> secret_slot_from_bytes(K)
        end
    end.

%% Seal a TLS record reading the key directly from non-moving SecretSlot (zero GC-heap key copy).
% -spec tls_slot_seal(integer(), integer(), string(), string(), string()) -> string().
tls_slot_seal(Cipher, Slot, Nonce, Aad, Plaintext) ->
    case ((Slot =< 0) orelse (not (al_len(Nonce) =:= 12)) orelse (al_len(Plaintext) > 68719476704)) of
        true -> error("TLS slot AEAD: invalid slot or nonce");
        false -> secret_slot_aead_seal(tls_slot_alg(Cipher), Slot, Nonce, Aad, Plaintext)
    end.

%% Open a TLS record reading the key directly from non-moving SecretSlot; nil on auth failure.
% -spec tls_slot_open(integer(), integer(), string(), string(), string()) -> string() | nil.
tls_slot_open(Cipher, Slot, Nonce, Aad, Ct) ->
    case ((Slot =< 0) orelse (al_len(Ct) < 16) orelse (not (al_len(Nonce) =:= 12))) of
        true -> nil;
        false -> secret_slot_aead_open(tls_slot_alg(Cipher), Slot, Nonce, Aad, Ct)
    end.

%% RFC 8446 Section 7.2 KeyUpdate directly SecretSlot -> SecretSlot: derives next traffic secret, key, and 12-B IV
%% without materializing any secret or key on the GC heap, then deterministically wipes old sec-slot and key-slot.
% -spec tls_slot_next_traffic(integer(), integer(), integer()) -> {integer(), integer(), string()}.
tls_slot_next_traffic(Cipher, SecSlot, KeySlot) ->
    Halg = case (Cipher =:= 4866) of
        true -> 2;
        false -> 1
    end,
    Hl = case (Cipher =:= 4866) of
        true -> 48;
        false -> 32
    end,
    Kl = case (Cipher =:= 4865) of
        true -> 16;
        false -> 32
    end,
    Nsec = secret_slot_hkdf_expand(Halg, SecSlot, tls_hkdf_label_info(Hl, "traffic upd"), Hl),
    Nkey = secret_slot_hkdf_expand(Halg, Nsec, tls_hkdf_label_info(Kl, "key"), Kl),
    Niv = secret_slot_hkdf_iv12(Halg, Nsec, tls_hkdf_label_info(12, "iv")),
    _W1 = case (KeySlot > 0) of
        true -> secret_slot_wipe_bang(KeySlot);
        false -> nil
    end,
    _W2 = case (SecSlot > 0) of
        true -> secret_slot_wipe_bang(SecSlot);
        false -> nil
    end,
    al_vec([Nsec, Nkey, Niv]).

%% Deterministically wipe up to four SecretSlots (0 entries are no-ops).
% -spec tls_slot_wipe_all_bang(integer(), integer(), integer(), integer()) -> boolean().
tls_slot_wipe_all_bang(S1, S2, S3, S4) ->
    _1 = case (S1 > 0) of
        true -> secret_slot_wipe_bang(S1);
        false -> nil
    end,
    _2 = case (S2 > 0) of
        true -> secret_slot_wipe_bang(S2);
        false -> nil
    end,
    _3 = case (S3 > 0) of
        true -> secret_slot_wipe_bang(S3);
        false -> nil
    end,
    _4 = case (S4 > 0) of
        true -> secret_slot_wipe_bang(S4);
        false -> nil
    end,
    true.

%% FIPS 204 parameter set of an ML-DSA key kind ('mldsa44, 'mldsa65, 'mldsa87), else 0.
% -spec tls_mldsa_level(atom()) -> integer().
tls_mldsa_level(Kind) ->
    case (Kind =:= mldsa44) of
        true -> 44;
        false -> case (Kind =:= mldsa65) of
            true -> 65;
            false -> case (Kind =:= mldsa87) of
                true -> 87;
                false -> 0
            end
        end
    end.

%% Key kind of an ML-DSA SignatureScheme (0x0904, 0x0905, 0x0906), else 'none.
% -spec tls_mldsa_scheme_kind(integer()) -> atom().
tls_mldsa_scheme_kind(Scheme) ->
    case (Scheme =:= 2308) of
        true -> mldsa44;
        false -> case (Scheme =:= 2309) of
            true -> mldsa65;
            false -> case (Scheme =:= 2310) of
                true -> mldsa87;
                false -> none
            end
        end
    end.

%% Hedged pure ML-DSA signature (empty context) over the RFC 8446 4.4.3 CertificateVerify content msg with the
%% 32-byte seed xi and a fresh 32-byte rnd; nil for a non-ML-DSA kind or malformed key.
% -spec tls_mldsa_sign(atom(), string(), string(), string()) -> string() | nil.
tls_mldsa_sign(Kind, Xi, Msg, Rnd) ->
    Lvl = tls_mldsa_level(Kind),
    case ((Lvl =:= 0) orelse (not (al_len(Xi) =:= 32)) orelse (not (al_len(Rnd) =:= 32))) of
        true -> nil;
        false ->
            case crypto_mldsa:mldsa_sign(Lvl, Xi, Msg, "", Rnd) of
                _ -> sig;
                _ -> nil;
                _ -> nil
            end
    end.

%% Verify a pure ML-DSA signature (empty context) of kind over msg with public key pk (strict FIPS 204 lengths).
% -spec tls_mldsa_verify(atom(), string(), string(), string()) -> boolean().
tls_mldsa_verify(Kind, Pk, Msg, Sig) ->
    Lvl = tls_mldsa_level(Kind),
    case (Lvl > 0) of true -> crypto_mldsa:mldsa_verify(Lvl, Pk, Msg, "", Sig); false -> nil end.

%% Value of one ASCII hex digit.
% local
% -spec hex_val(integer()) -> integer().
hex_val(C) ->
    case (C =< 57) of
        true -> al_wrap((C - 48));
        false -> al_wrap((C - 87))
    end.

%% Decode a lowercase hex fixture.
% local
% -spec unhex(string(), integer(), list(string())) -> string().
unhex(S, I, Acc) ->
    case (I >= al_len(S)) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            unhex(
                S,
                al_wrap((I + 2)),
                al_cons(bytes_byte((al_wrap((hex_val(al_at(S, I)) bsl 4)) bor hex_val(al_at(S, al_wrap((I + 1)))))), Acc)
            )
    end.

%% n copies of byte b.
% local
% -spec bytes_repeat_byte(integer(), integer()) -> string().
bytes_repeat_byte(B, N) ->
    case (N =< 0) of
        true -> "";
        false -> (bytes_byte(B) ++ bytes_repeat_byte(B, al_wrap((N - 1))))
    end.

%% FIPS 180-4 SHA-384 "abc", RFC 4231 HMAC-SHA384 test cases 1 and 6, NIST GCM test cases 13 and 14 (AES-256),
%% tagged-key tamper and untagged 33-byte key rejection, and the SHA-384 KeyUpdate successor lengths.
% -spec tls_pqc_self_check() -> boolean().
tls_pqc_self_check() ->
    K = (zero_bytes(32) ++ bytes_byte(2)),
    Iv = zero_bytes(12),
    Tc13 = tls_record_seal(K, Iv, "", ""),
    Tc14 = tls_record_seal(K, Iv, "", zero_bytes(16)),
    Bad = (al_sub(Tc14, 0, 31) ++ bytes_byte((al_at(Tc14, 31) bxor 1))),
    Sec = zero_bytes(48),
    Nx = tls_next_traffic(Sec, K),
    ((sha384_impl("abc") =:= unhex(
            ("cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed" ++ "8086072ba1e7cc2358baeca134c825a7"),
            0,
            nil
        )) andalso
        (hmac_sha384_impl(unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", 0, nil), "Hi There") =:= unhex(
            ("afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59c" ++ "faea9ea9076ede7f4af152e8b2fa9cb6"),
            0,
            nil
        )) andalso
        (hmac_sha384_impl(
            bytes_repeat_byte(170, 131),
            "Test Using Larger Than Block-Size Key - Hash Key First"
        ) =:= unhex(
            ("4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c6" ++ "0c2ef6ab4030fe8296248df163f44952"),
            0,
            nil
        )) andalso
        (Tc13 =:= unhex("530f8afbc74536b9a963b4f1c4cb738b", 0, nil)) andalso
        (Tc14 =:= unhex("cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919", 0, nil)) andalso
        (tls_record_open(K, Iv, "", Tc14) =:= zero_bytes(16)) andalso
        al_null(tls_record_open(K, Iv, "", Bad)) andalso
        al_null(tls_record_open(K, Iv, "x", Tc14)) andalso
        al_null(tls_record_open((zero_bytes(32) ++ bytes_byte(1)), Iv, "", Tc14)) andalso
        (tls_key_cipher(K) =:= 4866) andalso
        (al_len(al_at(Nx, 0)) =:= 48) andalso
        (al_len(al_at(Nx, 1)) =:= 33) andalso
        (al_len(al_at(Nx, 2)) =:= 12) andalso
        (al_at(Nx, 0) =:= hkdf_expand_label_h(48, Sec, "traffic upd", "", 48)) andalso
        (tls_mldsa_level(tls_mldsa_scheme_kind(2309)) =:= 65) andalso
        (tls_mldsa_scheme_kind(2055) =:= none)).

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

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

