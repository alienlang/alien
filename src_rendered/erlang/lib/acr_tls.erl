% [Alien pure view (erlang) | 150 fns, 0 structs | 34 effectful]
% effects: spawn=2
-module(acr_tls).
-export([x25519_scalarmult/2, x25519_base/1, chacha20_block/3, chacha20_encrypt/4, poly1305_mac/2, aead_encrypt/4, aead_decrypt/4, hkdf_extract/2, hkdf_expand/3, hkdf_expand_label/4, derive_secret/3, sha512/1, ed25519_sign/2, ed25519_verify/3, acr_tls_self_signed_cert/0, acr_tls_connect_pinned/4, acr_tls_connect/3, acr_tls_cert_pubkey/1, acr_tls_accept/4, acr_tls_write/2, acr_tls_read/2, acr_tls_close/1, acr_https_start/4, acr_https_port/1, acr_https_stop/1, acr_https_get/3, acr_https_get_pinned/4, acr_https_request/6, acr_https_request_pinned/7]).

% module acr_tls

%% Tail-recursive constant-time byte-string comparison helper.
% local
% -spec bytes_ct_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
bytes_ct_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> bytes_ct_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
    end.

%% Constant-time byte-string equality comparison for MAC/Finished verification.
% local
% -spec bytes_ct_eq(string(), string()) -> boolean().
bytes_ct_eq(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    case (not (Na =:= Nb)) of
        true -> nil;
        false -> bytes_ct_eq_loop(A, B, 0, Na, 0)
    end.

%% Convert integer to decimal string.
% local
number_to_string(N) ->
    al_str(N).

%% Tail-recursive binary exponentiation helper (BigInt-safe).
% local
expt_loop(B, E, Acc) ->
    case (E == 0) of
        true -> Acc;
        false ->
            expt_loop(
                (B * B),
                al_div(E, 2),
                case (al_mod(E, 2) == 1) of
                    true -> (Acc * B);
                    false -> Acc
                end
            )
    end.

%% Compute integer power b^e (BigInt-safe).
% local
expt(B, E) ->
    expt_loop(B, E, 1).

%% Tail-recursive helper converting a list of byte ints into single-byte strings.
% local
bytes_from_list_loop(Lst, Acc) ->
    case (Lst =:= nil orelse Lst =:= []) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> bytes_from_list_loop(al_cdr(Lst), al_cons(bytes_byte(al_car(Lst)), Acc))
    end.

%% Build a byte string from a list of byte integers.
% local
bytes_from_list(Lst) ->
    bytes_from_list_loop(Lst, nil).

%% Tail-recursive helper gathering random bytes from kernel CSPRNG.
% local
% !caps: !fs-ro
% -spec random_bytes_loop(integer(), integer(), string()) -> any().
random_bytes_loop(N, Ctr, Acc) ->
    case (al_len(Acc) >= N) of
        true -> al_sub(Acc, 0, N);
        false ->
            U = read_file("/proc/sys/kernel/random/uuid"),
            Chunk = sha256((U ++ ":" ++ al_str(Ctr))),
            random_bytes_loop(N, al_wrap((Ctr + 1)), (Acc ++ Chunk))
    end.

%% Return n bytes of cryptographic randomness using kernel CSPRNG with zero forks.
% local
% !caps: !fs-ro
% -spec random_bytes(integer()) -> any().
random_bytes(N) ->
    random_bytes_loop(N, 0, "").

%% XOR two equal-length byte strings.
% local
% -spec bytes_xor(string(), string()) -> any().
bytes_xor(A, B) ->
    N = al_len(A),
    bytes_from_list(
        begin
            _Nl_1 = fun(_Nl, I, Acc) -> case (I >= N) of
                    true -> lists:reverse(Acc);
                    false -> _Nl(_Nl, al_wrap((I + 1)), al_cons((al_at(A, I) bxor al_at(B, I)), Acc))
                end end,
            _Nl_1(_Nl_1, 0, nil)
        end
    ).

%% Encode 16-bit big-endian.
% local
% -spec bytes_u16_be(integer()) -> any().
bytes_u16_be(V) ->
    (bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode 24-bit big-endian.
% local
% -spec bytes_u24_be(integer()) -> any().
bytes_u24_be(V) ->
    (bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode 64-bit big-endian.
% local
% -spec bytes_u64_be(integer()) -> any().
bytes_u64_be(V) ->
    (bytes_byte(((V bsr 56) band 255)) ++ bytes_byte(((V bsr 48) band 255)) ++ bytes_byte(((V bsr 40) band 255)) ++ bytes_byte(((V bsr 32) band 255)) ++ bytes_byte(((V bsr 24) band 255)) ++ bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Read 16-bit big-endian from string.
% local
% -spec u16_be_at(string(), integer()) -> any().
u16_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Read 24-bit big-endian from string.
% local
% -spec u24_be_at(string(), integer()) -> any().
u24_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor al_at(S, al_wrap((I + 2))))).

%% Encode BigInt as 32-byte little-endian string.
% local
bigint_to_bytes32(N) ->
    bytes_from_list(
        begin
            _Nl_1 = fun(_Nl, I, V, Acc) -> case (I >= 32) of
                    true -> lists:reverse(Acc);
                    false -> _Nl(_Nl, al_wrap((I + 1)), al_div(V, 256), al_cons(al_int(al_mod(V, 256)), Acc))
                end end,
            _Nl_1(_Nl_1, 0, N, nil)
        end
    ).

%% Decode 32-byte little-endian string to BigInt.
% local
% -spec bytes32_to_bigint(string()) -> any().
bytes32_to_bigint(S) ->
    _Nl_1 = fun(_Nl, I, Acc) -> case (I < 0) of
            true -> Acc;
            false -> _Nl(_Nl, al_wrap((I - 1)), ((Acc * 256) + al_at(S, I)))
        end end,
    _Nl_1(_Nl_1, 31, 0).

%% Mask to 32 bits.
% local
u32(X) ->
    (X band 4294967295).

%% Wrapping 32-bit add.
% local
u32_plus_(A, B) ->
    u32(al_wrap((A + B))).

%% 32-bit left rotate.
% local
% -spec u32_rotl(integer(), integer()) -> any().
u32_rotl(V, N) ->
    u32((al_wrap((V bsl (N band 63))) bor ((V band 4294967295) bsr (al_wrap((32 - N)) band 63)))).

%% Make n zero bytes.
% local
% -spec zero_bytes(integer()) -> any().
zero_bytes(N) ->
    bytes_from_list(
        begin
            _Nl_1 = fun(_Nl, I, Acc) -> case (I >= N) of
                    true -> lists:reverse(Acc);
                    false -> _Nl(_Nl, al_wrap((I + 1)), al_cons(0, Acc))
                end end,
            _Nl_1(_Nl_1, 0, nil)
        end
    ).

%% Curve25519 prime p = 2^255 - 19.
% local
x25519_p() ->
    57896044618658097711785492504343953926634992332820282019728792003956564819949.

%% Montgomery ladder constant a24 = 121665.
% local
x25519_a24() ->
    121665.

%% Modular add mod p.
% local
fp_add(A, B) ->
    al_mod((A + B), x25519_p()).

%% Modular sub mod p.
% local
fp_sub(A, B) ->
    al_mod(((A - B) + x25519_p()), x25519_p()).

%% Modular mul mod p.
% local
fp_mul(A, B) ->
    al_mod((A * B), x25519_p()).

%% Modular exponentiation (square-and-multiply).
% local
fp_pow(Base, ExpVal) ->
    _Nl_1 = fun(_Nl, B, E, Acc) -> case (E == 0) of
            true -> Acc;
            false ->
                _Nl(_Nl, fp_mul(B, B), al_div(E, 2), case (al_mod(E, 2) == 1) of
    true -> fp_mul(Acc, B);
    false -> Acc
end)
        end end,
    _Nl_1(_Nl_1, al_mod(Base, x25519_p()), ExpVal, 1).

%% Modular inverse via Fermat (z^(p-2) mod p).
% local
fp_inv(Z) ->
    fp_pow(Z, (x25519_p() - 2)).

%% Clamp X25519 scalar per RFC 7748.
% local
% -spec x25519_clamp_scalar(string()) -> any().
x25519_clamp_scalar(K) ->
    B0 = (al_at(K, 0) band 248),
    B31 = ((al_at(K, 31) band 127) bor 64),
    Clamped = (bytes_byte(B0) ++ al_sub(K, 1, 31) ++ bytes_byte(B31)),
    bytes32_to_bigint(Clamped).

%% X25519 Montgomery ladder scalar multiplication returning 32 bytes (RFC 7748 §5 masks bit 255 of u).
% -spec x25519_scalarmult(string(), string()) -> any().
x25519_scalarmult(K, U) ->
    Scalar = x25519_clamp_scalar(K),
    UMasked = (al_sub(U, 0, 31) ++ bytes_byte((al_at(U, 31) band 127))),
    UVal = al_mod(bytes32_to_bigint(UMasked), x25519_p()),
    _Nl_1 = fun(_Nl, I, X2, Z2, X3, Z3, Swap) -> case (I < 0) of
            true ->
                Rx2 = case (Swap == 1) of
                    true -> X3;
                    false -> X2
                end,
                Rz2 = case (Swap == 1) of
                    true -> Z3;
                    false -> Z2
                end,
                bigint_to_bytes32(fp_mul(Rx2, fp_inv(Rz2)));
            false ->
                Bit = al_int(al_mod(al_div(Scalar, expt(2, I)), 2)),
                S = (Swap bxor Bit),
                Nx2 = case (S == 1) of
                    true -> X3;
                    false -> X2
                end,
                Nz2 = case (S == 1) of
                    true -> Z3;
                    false -> Z2
                end,
                Nx3 = case (S == 1) of
                    true -> X2;
                    false -> X3
                end,
                Nz3 = case (S == 1) of
                    true -> Z2;
                    false -> Z3
                end,
                A = fp_add(Nx2, Nz2),
                Aa = fp_mul(A, A),
                B = fp_sub(Nx2, Nz2),
                Bb = fp_mul(B, B),
                E = fp_sub(Aa, Bb),
                C = fp_add(Nx3, Nz3),
                D = fp_sub(Nx3, Nz3),
                Da = fp_mul(D, A),
                Cb = fp_mul(C, B),
                Rx3 = fp_mul(fp_add(Da, Cb), fp_add(Da, Cb)),
                Rz3 = fp_mul(UVal, fp_mul(fp_sub(Da, Cb), fp_sub(Da, Cb))),
                Rx2_1 = fp_mul(Aa, Bb),
                Rz2_1 = fp_mul(E, fp_add(Aa, fp_mul(x25519_a24(), E))),
                _Nl(_Nl, al_wrap((I - 1)), Rx2_1, Rz2_1, Rx3, Rz3, Bit)
        end end,
    _Nl_1(_Nl_1, 254, 1, 0, UVal, 1, 0).

%% X25519 base-point multiplication (u = 9).
% -spec x25519_base(string()) -> any().
x25519_base(K) ->
    Base9 = (bytes_byte(9) ++ zero_bytes(31)),
    x25519_scalarmult(K, Base9).

%% ChaCha20 quarter-round on 4 state words.
% local
% -spec qr(integer(), integer(), integer(), integer()) -> any().
qr(A, B, C, D) ->
    A_1 = u32_plus_(A, B),
    D_1 = u32_rotl((D bxor A_1), 16),
    C_1 = u32_plus_(C, D_1),
    B_1 = u32_rotl((B bxor C_1), 12),
    A_2 = u32_plus_(A_1, B_1),
    D_2 = u32_rotl((D_1 bxor A_2), 8),
    C_2 = u32_plus_(C_1, D_2),
    B_2 = u32_rotl((B_1 bxor C_2), 7),
    [A_2, B_2, C_2, D_2].

%% Initialize ChaCha20 state from key(32), nonce(12), counter.
% local
% -spec chacha20_init_state(string(), integer(), string()) -> any().
chacha20_init_state(Key, Counter, Nonce) ->
    al_vec([
        1634760805,
        857760878,
        2036477234,
        1797285236,
        bytes_u32_at(Key, 0),
        bytes_u32_at(Key, 4),
        bytes_u32_at(Key, 8),
        bytes_u32_at(Key, 12),
        bytes_u32_at(Key, 16),
        bytes_u32_at(Key, 20),
        bytes_u32_at(Key, 24),
        bytes_u32_at(Key, 28),
        Counter,
        bytes_u32_at(Nonce, 0),
        bytes_u32_at(Nonce, 4),
        bytes_u32_at(Nonce, 8)
    ]).

%% Apply a quarter-round to 4 positions in a 16-word state vec.
% local
% -spec qr_state(list(), integer(), integer(), integer(), integer()) -> any().
qr_state(S, A, B, C, D) ->
    Q = qr(al_at(S, A), al_at(S, B), al_at(S, C), al_at(S, D)),
    al_put(al_put(al_put(al_put(S, A, al_nth(0, Q)), B, al_nth(1, Q)), C, al_nth(2, Q)), D, al_nth(3, Q)).

%% Apply 20 rounds (10 double-rounds) of ChaCha20.
% local
% -spec chacha20_rounds(list()) -> any().
chacha20_rounds(St) ->
    _Nl_1 = fun(_Nl, R, S) -> case (R >= 10) of
            true -> S;
            false ->
                S_1 = qr_state(S, 0, 4, 8, 12),
                S_2 = qr_state(S_1, 1, 5, 9, 13),
                S_3 = qr_state(S_2, 2, 6, 10, 14),
                S_4 = qr_state(S_3, 3, 7, 11, 15),
                S_5 = qr_state(S_4, 0, 5, 10, 15),
                S_6 = qr_state(S_5, 1, 6, 11, 12),
                S_7 = qr_state(S_6, 2, 7, 8, 13),
                S_8 = qr_state(S_7, 3, 4, 9, 14),
                _Nl(_Nl, al_wrap((R + 1)), S_8)
        end end,
    _Nl_1(_Nl_1, 0, St).

%% Produce 64-byte ChaCha20 block.
% -spec chacha20_block(string(), integer(), string()) -> any().
chacha20_block(Key, Counter, Nonce) ->
    Init = chacha20_init_state(Key, Counter, Nonce),
    Mixed = chacha20_rounds(Init),
    bytes_concat(
        begin
            _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 16) of
                    true -> lists:reverse(Acc);
                    false -> _Nl(_Nl, al_wrap((I + 1)), al_cons(bytes_u32(u32_plus_(al_at(Init, I), al_at(Mixed, I))), Acc))
                end end,
            _Nl_1(_Nl_1, 0, nil)
        end
    ).

%% Encrypt/decrypt with ChaCha20 stream cipher.
% -spec chacha20_encrypt(string(), integer(), string(), string()) -> any().
chacha20_encrypt(Key, Counter, Nonce, Plaintext) ->
    N = al_len(Plaintext),
    _Nl_1 = fun(_Nl, I, Ctr, Acc) -> case (I >= N) of
            true -> bytes_concat(lists:reverse(Acc));
            false ->
                Block = chacha20_block(Key, Ctr, Nonce),
                Remaining = al_wrap((N - I)),
                ChunkLen = case (Remaining > 64) of
                    true -> 64;
                    false -> Remaining
                end,
                PtChunk = al_sub(Plaintext, I, al_wrap((I + ChunkLen))),
                KsChunk = al_sub(Block, 0, ChunkLen),
                CtChunk = bytes_xor(PtChunk, KsChunk),
                _Nl(_Nl, al_wrap((I + 64)), al_wrap((Ctr + 1)), al_cons(CtChunk, Acc))
        end end,
    _Nl_1(_Nl_1, 0, Counter, nil).

%% Poly1305 prime p = 2^130 - 5.
% local
poly1305_p() ->
    1361129467683753853853498429727072845819.

%% Clamp Poly1305 r value per RFC 8439.
% local
% -spec poly1305_clamp(string()) -> any().
poly1305_clamp(RBytes) ->
    B0 = al_at(RBytes, 0),
    B1 = al_at(RBytes, 1),
    B2 = al_at(RBytes, 2),
    B3 = (al_at(RBytes, 3) band 15),
    B4 = (al_at(RBytes, 4) band 252),
    B5 = al_at(RBytes, 5),
    B6 = al_at(RBytes, 6),
    B7 = (al_at(RBytes, 7) band 15),
    B8 = (al_at(RBytes, 8) band 252),
    B9 = al_at(RBytes, 9),
    B10 = al_at(RBytes, 10),
    B11 = (al_at(RBytes, 11) band 15),
    B12 = (al_at(RBytes, 12) band 252),
    B13 = al_at(RBytes, 13),
    B14 = al_at(RBytes, 14),
    B15 = (al_at(RBytes, 15) band 15),
    Clamped = (bytes_byte(B0) ++ bytes_byte(B1) ++ bytes_byte(B2) ++ bytes_byte(B3) ++ bytes_byte(B4) ++ bytes_byte(B5) ++ bytes_byte(B6) ++ bytes_byte(B7) ++ bytes_byte(B8) ++ bytes_byte(B9) ++ bytes_byte(B10) ++ bytes_byte(B11) ++ bytes_byte(B12) ++ bytes_byte(B13) ++ bytes_byte(B14) ++ bytes_byte(B15)),
    bytes32_to_bigint((Clamped ++ zero_bytes(16))).

%% Compute Poly1305 MAC (16 bytes) over msg with one-time key (32 bytes).
% -spec poly1305_mac(string(), string()) -> any().
poly1305_mac(Key, Msg) ->
    R = poly1305_clamp(al_sub(Key, 0, 16)),
    S = bytes32_to_bigint((al_sub(Key, 16, 32) ++ zero_bytes(16))),
    N = al_len(Msg),
    _Nl_1 = fun(_Nl, I, Acc) -> case (I >= N) of
            true ->
                Final = al_mod((Acc + S), expt(2, 128)),
                al_sub(bigint_to_bytes32(Final), 0, 16);
            false ->
                Remaining = al_wrap((N - I)),
                ChunkLen = case (Remaining > 16) of
                    true -> 16;
                    false -> Remaining
                end,
                Chunk = al_sub(Msg, I, al_wrap((I + ChunkLen))),
                BlockBytes = (Chunk ++ bytes_byte(1)),
                BlockVal = bytes32_to_bigint((BlockBytes ++ zero_bytes(al_wrap((31 - ChunkLen))))),
                Acc_1 = al_mod(((Acc + BlockVal) * R), poly1305_p()),
                _Nl(_Nl, al_wrap((I + 16)), Acc_1)
        end end,
    _Nl_1(_Nl_1, 0, 0).

%% Pad to 16-byte boundary.
% local
% -spec aead_pad16(string()) -> any().
aead_pad16(Data) ->
    Rem = al_mod(al_len(Data), 16),
    case (Rem == 0) of
        true -> "";
        false -> zero_bytes(al_wrap((16 - al_int(Rem))))
    end.

%% Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
% local
% -spec aead_construct(string(), string()) -> any().
aead_construct(Aad, Ct) ->
    (Aad ++ aead_pad16(Aad) ++ Ct ++ aead_pad16(Ct) ++ bytes_u64(al_len(Aad)) ++ bytes_u64(al_len(Ct))).

%% AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
% -spec aead_encrypt(string(), string(), string(), string()) -> any().
aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
    Ct = chacha20_encrypt(Key, 1, Nonce, Plaintext),
    _Th1 = Ct,
    _Th2 = aead_construct(Aad, _Th1),
    _Th3 = poly1305_mac(PolyKey, _Th2),
    (Ct ++ _Th3).

%% AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
% -spec aead_decrypt(string(), string(), string(), string()) -> any().
aead_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case (Total < 16) of
        true -> nil;
        false ->
            CtLen = al_wrap((Total - 16)),
            Ct = al_sub(CiphertextTag, 0, CtLen),
            Tag = al_sub(CiphertextTag, CtLen, Total),
            PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
            MacData = aead_construct(Aad, Ct),
            Expected = poly1305_mac(PolyKey, MacData),
            case al_truthy(bytes_ct_eq(Tag, Expected)) of
                true -> chacha20_encrypt(Key, 1, Nonce, Ct);
                false -> nil
            end
    end.

%% HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
% -spec hkdf_extract(string(), string()) -> any().
hkdf_extract(Salt, Ikm) ->
    hmac_sha256(Salt, Ikm).

%% HKDF-Expand(prk, info, length).
% -spec hkdf_expand(string(), string(), integer()) -> any().
hkdf_expand(Prk, Info, Length) ->
    _Nl_1 = fun(_Nl, I, Prev, Acc) -> case (al_len(Acc) >= Length) of
            true -> al_sub(Acc, 0, Length);
            false ->
                Block = hmac_sha256(Prk, (Prev ++ Info ++ bytes_byte(I))),
                _Nl(_Nl, al_wrap((I + 1)), Block, (Acc ++ Block))
        end end,
    _Nl_1(_Nl_1, 1, "", "").

%% TLS 1.3 HKDF-Expand-Label.
% -spec hkdf_expand_label(string(), string(), string(), integer()) -> any().
hkdf_expand_label(Secret, Label, Context, Length) ->
    TlsLabel = ("tls13 " ++ Label),
    HkdfLabel = (bytes_u16_be(Length) ++ bytes_byte(al_len(TlsLabel)) ++ TlsLabel ++ bytes_byte(al_len(Context)) ++ Context),
    hkdf_expand(Secret, HkdfLabel, Length).

%% Derive-Secret for TLS 1.3 key schedule.
% -spec derive_secret(string(), string(), string()) -> any().
derive_secret(Secret, Label, Messages) ->
    hkdf_expand_label(Secret, Label, sha256(Messages), 32).

%% 32 zero bytes for HKDF inputs.
% local
zero_key() ->
    zero_bytes(32).

%% Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash.
% local
% -spec tls13_derive_hs_secrets(string(), string()) -> any().
tls13_derive_hs_secrets(SharedSecret, HelloHash) ->
    EarlySecret = hkdf_extract(zero_key(), zero_key()),
    Derived = derive_secret(EarlySecret, "derived", ""),
    HsSecret = hkdf_extract(Derived, SharedSecret),
    CHs = hkdf_expand_label(HsSecret, "c hs traffic", HelloHash, 32),
    SHs = hkdf_expand_label(HsSecret, "s hs traffic", HelloHash, 32),
    CKey = hkdf_expand_label(CHs, "key", "", 32),
    CIv = hkdf_expand_label(CHs, "iv", "", 12),
    SKey = hkdf_expand_label(SHs, "key", "", 32),
    SIv = hkdf_expand_label(SHs, "iv", "", 12),
    #{'hs-secret' => HsSecret, 'c-hs' => CHs, 's-hs' => SHs, 'c-key' => CKey, 'c-iv' => CIv, 's-key' => SKey, 's-iv' => SIv}.

%% Derive TLS 1.3 application secrets.
% local
% -spec tls13_derive_app_secrets(string(), string()) -> any().
tls13_derive_app_secrets(HsSecret, FullHash) ->
    Derived = derive_secret(HsSecret, "derived", ""),
    Master = hkdf_extract(Derived, zero_key()),
    CAp = hkdf_expand_label(Master, "c ap traffic", FullHash, 32),
    SAp = hkdf_expand_label(Master, "s ap traffic", FullHash, 32),
    CKey = hkdf_expand_label(CAp, "key", "", 32),
    CIv = hkdf_expand_label(CAp, "iv", "", 12),
    SKey = hkdf_expand_label(SAp, "key", "", 32),
    SIv = hkdf_expand_label(SAp, "iv", "", 12),
    #{'c-key' => CKey, 'c-iv' => CIv, 's-key' => SKey, 's-iv' => SIv, 'c-ap' => CAp, 's-ap' => SAp}.

%% Compute finished verify data.
% local
% -spec tls13_finished_verify(string(), string()) -> any().
tls13_finished_verify(BaseKey, Th) ->
    Fk = hkdf_expand_label(BaseKey, "finished", "", 32),
    hmac_sha256(Fk, Th).

%% XOR two BigInts as 64-bit values.
% local
big_xor64(A, B) ->
    A_1 = al_mod(A, expt(2, 64)),
    B_1 = al_mod(B, expt(2, 64)),
    _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 64) of
            true -> Acc;
            false ->
                Ba = al_int(al_mod(al_div(A_1, expt(2, I)), 2)),
                Bb = al_int(al_mod(al_div(B_1, expt(2, I)), 2)),
                Bx = (Ba bxor Bb),
                _Nl(_Nl, al_wrap((I + 1)), case (Bx == 1) of
    true -> (Acc + expt(2, I));
    false -> Acc
end)
        end end,
    _Nl_1(_Nl_1, 0, 0).

%% BigInt right-rotate for 64-bit values.
% local
big_rotr64(V, N) ->
    (al_div(al_mod(V, expt(2, 64)), expt(2, N)) + (al_mod(V, expt(2, N)) * expt(2, (64 - N)))).

%% BigInt right-shift for 64-bit values.
% local
big_shr64(V, N) ->
    al_div(al_mod(V, expt(2, 64)), expt(2, N)).

%% BigInt 64-bit mask.
% local
big_mask64(V) ->
    al_mod(V, expt(2, 64)).

%% XOR three 64-bit BigInts.
% local
xor3_64(A, B, C) ->
    big_xor64(big_xor64(A, B), C).

%% SHA-512 Ch(x,y,z) bitwise.
% local
sha512_ch(X, Y, Z) ->
    X_1 = al_mod(X, expt(2, 64)),
    Y_1 = al_mod(Y, expt(2, 64)),
    Z_1 = al_mod(Z, expt(2, 64)),
    _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 64) of
            true -> Acc;
            false ->
                Bx = al_int(al_mod(al_div(X_1, expt(2, I)), 2)),
                By = al_int(al_mod(al_div(Y_1, expt(2, I)), 2)),
                Bz = al_int(al_mod(al_div(Z_1, expt(2, I)), 2)),
                Bit = ((Bx band By) bxor ((Bx bxor 1) band Bz)),
                _Nl(_Nl, al_wrap((I + 1)), case (Bit == 1) of
    true -> (Acc + expt(2, I));
    false -> Acc
end)
        end end,
    _Nl_1(_Nl_1, 0, 0).

%% SHA-512 Maj(x,y,z) bitwise.
% local
sha512_maj(X, Y, Z) ->
    X_1 = al_mod(X, expt(2, 64)),
    Y_1 = al_mod(Y, expt(2, 64)),
    Z_1 = al_mod(Z, expt(2, 64)),
    _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 64) of
            true -> Acc;
            false ->
                Bx = al_int(al_mod(al_div(X_1, expt(2, I)), 2)),
                By = al_int(al_mod(al_div(Y_1, expt(2, I)), 2)),
                Bz = al_int(al_mod(al_div(Z_1, expt(2, I)), 2)),
                Bit = (((Bx band By) bxor (Bx band Bz)) bxor (By band Bz)),
                _Nl(_Nl, al_wrap((I + 1)), case (Bit == 1) of
    true -> (Acc + expt(2, I));
    false -> Acc
end)
        end end,
    _Nl_1(_Nl_1, 0, 0).

%% SHA-512 lowercase sigma0.
% local
sha512_s0(X) ->
    xor3_64(big_rotr64(X, 1), big_rotr64(X, 8), big_shr64(X, 7)).

%% SHA-512 lowercase sigma1.
% local
sha512_s1(X) ->
    xor3_64(big_rotr64(X, 19), big_rotr64(X, 61), big_shr64(X, 6)).

%% SHA-512 uppercase Sigma0.
% local
sha512_cap_s0(X) ->
    xor3_64(big_rotr64(X, 28), big_rotr64(X, 34), big_rotr64(X, 39)).

%% SHA-512 uppercase Sigma1.
% local
sha512_cap_s1(X) ->
    xor3_64(big_rotr64(X, 14), big_rotr64(X, 18), big_rotr64(X, 41)).

%% Read 64-bit big-endian from byte string.
% local
% -spec get_u64_be(string(), integer()) -> any().
get_u64_be(S, I) ->
    _Nl_1 = fun(_Nl, J, Acc) -> case (J >= 8) of
            true -> Acc;
            false -> _Nl(_Nl, al_wrap((J + 1)), ((Acc * 256) + al_at(S, al_wrap((I + J)))))
        end end,
    _Nl_1(_Nl_1, 0, 0).

%% Encode 64-bit BigInt as 8 big-endian bytes.
% local
put_u64_be(V) ->
    bytes_from_list(
        begin
            _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 8) of
                    true -> Acc;
                    false -> _Nl(_Nl, al_wrap((I + 1)), al_cons(al_int(al_mod(al_div(V, expt(2, al_wrap((I * 8)))), 256)), Acc))
                end end,
            _Nl_1(_Nl_1, 0, nil)
        end
    ).

%% SHA-512 round constants.
% local
sha512_k() ->
    al_vec([
        4794697086780616226,
        8158064640168781261,
        13096744586834688815,
        16840607885511220156,
        4131703408338449720,
        6480981068601479193,
        10538285296894168987,
        12329834152419229976,
        15566598209576043074,
        1334009975649890238,
        2608012711638119052,
        6128411473006802146,
        8268148722764581231,
        9286055187155687089,
        11230858885718282805,
        13951009754708518548,
        16472876342353939154,
        17275323862435702243,
        1135362057144423861,
        2597628984639134821,
        3308224258029322869,
        5365058923640841347,
        6679025012923562964,
        8573033837759648693,
        10970295158949994411,
        12119686244451234320,
        12683024718118986047,
        13788192230050041572,
        14330467153632333762,
        15395433587784984357,
        489312712824947311,
        1452737877330783856,
        2861767655752347644,
        3322285676063803686,
        5560940570517711597,
        5996557281743188959,
        7280758554555802590,
        8532644243296465576,
        9350256976987008742,
        10552545826968843579,
        11727347734174303076,
        12113106623233404929,
        14000437183269869457,
        14369950271660146224,
        15101387698204529176,
        15463397548674623760,
        17586052441742319658,
        1182934255886127544,
        1847814050463011016,
        2177327727835720531,
        2830643537854262169,
        3796741975233480872,
        4115178125766777443,
        5681478168544905931,
        6601373596472566643,
        7507060721942968483,
        8399075790359081724,
        8693463985226723168,
        9568029438360202098,
        10144078919501101548,
        10430055236837252648,
        11840083180663258601,
        13761210420658862357,
        14299343276471374635,
        14566680578165727644,
        15097957966210449927,
        16922976911328602910,
        17689382322260857208,
        500013540394364858,
        748580250866718886,
        1242879168328830382,
        1977374033974150939,
        2944078676154940804,
        3659926193048069267,
        4368137639120453308,
        4836135668995329356,
        5532061633213252278,
        6448918945643986474,
        6902733635092675308,
        7801388544844847127
    ]).

%% SHA-512 initial hash values.
% local
sha512_h0() ->
    al_vec([
        7640891576956012808,
        13503953896175478587,
        4354685564936845355,
        11912009170470909681,
        5840696475078001361,
        11170449401992604703,
        2270897969802886507,
        6620516959819538809
    ]).

%% Pad message for SHA-512.
% local
% -spec sha512_pad(string()) -> any().
sha512_pad(Msg) ->
    Ml = al_len(Msg),
    MlBits = (Ml * 8),
    Padded = (Msg ++ bytes_byte(128)),
    Pl = al_len(Padded),
    Rem = al_mod(Pl, 128),
    ZerosNeeded = case (al_int(Rem) > 112) of
        true -> al_wrap((240 - al_int(Rem)));
        false -> al_wrap((112 - al_int(Rem)))
    end,
    Padded_1 = (Padded ++ zero_bytes(ZerosNeeded)),
    Padded_2 = (Padded_1 ++ put_u64_be(0) ++ put_u64_be(MlBits)),
    Padded_2.

%% Process one SHA-512 block (128 bytes).
% local
% -spec sha512_block(string(), list()) -> any().
sha512_block(Blk, H) ->
    K = sha512_k(),
    W = begin
        _Nl_1 = fun(_Nl, I, Wv) -> case (I >= 80) of
                true -> Wv;
                false -> case (I < 16) of
                    true -> _Nl(_Nl, al_wrap((I + 1)), al_put(Wv, I, get_u64_be(Blk, al_wrap((I * 8)))));
                    false -> W2 = al_at(Wv, al_wrap((I - 2))),
                    W7 = al_at(Wv, al_wrap((I - 7))),
                    W15 = al_at(Wv, al_wrap((I - 15))),
                    W16 = al_at(Wv, al_wrap((I - 16))),
                    Val = big_mask64((sha512_s1(W2) + (W7 + (sha512_s0(W15) + W16)))),
                    _Nl(_Nl, al_wrap((I + 1)), al_put(Wv, I, Val))
                end
            end end,
        _Nl_1(_Nl_1, 0, al_vec([
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0,
    0
]))
    end,
    _Nl_3 = fun(_Nl_2, I_1, A, B, C, D, E, F, G, Hh) -> case (I_1 >= 80) of
            true ->
                al_vec([
                    big_mask64((al_at(H, 0) + A)),
                    big_mask64((al_at(H, 1) + B)),
                    big_mask64((al_at(H, 2) + C)),
                    big_mask64((al_at(H, 3) + D)),
                    big_mask64((al_at(H, 4) + E)),
                    big_mask64((al_at(H, 5) + F)),
                    big_mask64((al_at(H, 6) + G)),
                    big_mask64((al_at(H, 7) + Hh))
                ]);
            false ->
                T1 = big_mask64((Hh + (sha512_cap_s1(E) + (sha512_ch(E, F, G) + (al_at(K, I_1) + al_at(W, I_1)))))),
                T2 = big_mask64((sha512_cap_s0(A) + sha512_maj(A, B, C))),
                _Nl_2(_Nl_2, al_wrap((I_1 + 1)), big_mask64((T1 + T2)), A, B, C, big_mask64((D + T1)), E, F, G)
        end end,
    _Nl_3(_Nl_3, 0, al_at(H, 0), al_at(H, 1), al_at(H, 2), al_at(H, 3), al_at(H, 4), al_at(H, 5), al_at(H, 6), al_at(H, 7)).

%% Compute SHA-512 hash (64-byte raw digest).
% -spec sha512(string()) -> any().
sha512(Msg) ->
    Padded = sha512_pad(Msg),
    Nblocks = al_div(al_len(Padded), 128),
    _Nl_3 = fun(_Nl, I, H) -> case (I >= Nblocks) of
            true ->
                bytes_concat(
                    begin
                        _Nl_2 = fun(_Nl_1, J, Acc) -> case (J >= 8) of
                                true -> lists:reverse(Acc);
                                false -> _Nl_1(_Nl_1, al_wrap((J + 1)), al_cons(put_u64_be(al_at(H, J)), Acc))
                            end end,
                        _Nl_2(_Nl_2, 0, nil)
                    end
                );
            false -> _Nl(_Nl, al_wrap((I + 1)), sha512_block(al_sub(Padded, al_wrap((I * 128)), al_wrap((al_wrap((I + 1)) * 128))), H))
        end end,
    _Nl_3(_Nl_3, 0, sha512_h0()).

%% Ed25519 prime (same as X25519).
% local
ed_p() ->
    x25519_p().

%% Ed25519 curve constant d = -121665 / 121666 mod p.
% local
ed_d() ->
    37095705934669439343138083508754565189542113879843219016388785533085940283555.

%% Ed25519 group order L.
% local
ed_l() ->
    7237005577332262213973186563042994240857116359379907606001950938285454250989.

%% Ed25519 base point y coordinate (4/5 mod p).
% local
ed_by() ->
    46316835694926478169428394003475163141307993866256225615783033603165251855960.

%% Recover x from y for Ed25519.
% local
ed_recover_x(Y) ->
    Y2 = fp_mul(Y, Y),
    Num = fp_sub(Y2, 1),
    Den = fp_add(fp_mul(ed_d(), Y2), 1),
    X2 = fp_mul(Num, fp_inv(Den)),
    X = fp_pow(X2, al_div((ed_p() + 3), 8)),
    X_1 = case (not (fp_mul(X, X) == X2)) of
        true -> fp_mul(X, fp_pow(2, al_div((ed_p() - 1), 4)));
        false -> X
    end,
    X_2 = case (al_mod(X_1, 2) == 1) of
        true -> fp_sub(ed_p(), X_1);
        false -> X_1
    end,
    X_2.

%% Ed25519 base point x coordinate.
% local
ed_bx() ->
    15112221349535400772501151409588531511454012693041857206046113283949847762202.

%% Ed25519 base point in extended coordinates (x, y, z, t).
% local
ed_b() ->
    [ed_bx(), ed_by(), 1, fp_mul(ed_bx(), ed_by())].

%% Ed25519 identity point.
% local
ed_identity() ->
    [0, 1, 1, 0].

%% Ed25519 extended point addition.
% local
ed_point_add(P1, P2) ->
    X1 = al_nth(0, P1),
    Y1 = al_nth(1, P1),
    Z1 = al_nth(2, P1),
    T1 = al_nth(3, P1),
    X2 = al_nth(0, P2),
    Y2 = al_nth(1, P2),
    Z2 = al_nth(2, P2),
    T2 = al_nth(3, P2),
    A = fp_mul(fp_sub(Y1, X1), fp_sub(Y2, X2)),
    B = fp_mul(fp_add(Y1, X1), fp_add(Y2, X2)),
    C = fp_mul(fp_mul(2, fp_mul(ed_d(), T1)), T2),
    Dd = fp_mul(2, fp_mul(Z1, Z2)),
    E = fp_sub(B, A),
    F = fp_sub(Dd, C),
    G = fp_add(Dd, C),
    Hv = fp_add(B, A),
    X3 = fp_mul(E, F),
    Y3 = fp_mul(G, Hv),
    T3 = fp_mul(E, Hv),
    Z3 = fp_mul(F, G),
    [X3, Y3, Z3, T3].

%% Ed25519 scalar multiplication via double-and-add.
% local
ed_scalarmult(Scalar, Point) ->
    _Nl_1 = fun(_Nl, I, Acc) -> case (I < 0) of
            true -> Acc;
            false ->
                Acc2 = ed_point_add(Acc, Acc),
                Bit = al_int(al_mod(al_div(Scalar, expt(2, I)), 2)),
                Acc2_1 = case (Bit == 1) of
                    true -> ed_point_add(Acc2, Point);
                    false -> Acc2
                end,
                _Nl(_Nl, al_wrap((I - 1)), Acc2_1)
        end end,
    _Nl_1(_Nl_1, 255, ed_identity()).

%% Encode Ed25519 point to 32 bytes.
% local
ed_encode_point(Pt) ->
    X = al_nth(0, Pt),
    Y = al_nth(1, Pt),
    Z = al_nth(2, Pt),
    Zi = fp_inv(Z),
    Xn = fp_mul(X, Zi),
    Yn = fp_mul(Y, Zi),
    Enc = bigint_to_bytes32(Yn),
    case (al_mod(Xn, 2) == 1) of
        true -> (al_sub(Enc, 0, 31) ++ bytes_byte((al_at(Enc, 31) bor 128)));
        false -> Enc
    end.

%% Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
% local
% -spec ed_decode_point(string()) -> any().
ed_decode_point(S) ->
    Y = bytes32_to_bigint((al_sub(S, 0, 31) ++ bytes_byte((al_at(S, 31) band 127)))),
    XSign = (al_at(S, 31) band 128),
    case (Y >= ed_p()) of
        true -> nil;
        false ->
            Y2 = fp_mul(Y, Y),
            Num = fp_sub(Y2, 1),
            Den = fp_add(fp_mul(ed_d(), Y2), 1),
            X2 = fp_mul(Num, fp_inv(Den)),
            X = fp_pow(X2, al_div((ed_p() + 3), 8)),
            X_1 = case (not (fp_mul(X, X) == X2)) of
                true -> fp_mul(X, fp_pow(2, al_div((ed_p() - 1), 4)));
                false -> X
            end,
            case (not (fp_mul(X_1, X_1) == X2)) of
                true -> nil;
                false -> case ((X_1 == 0) andalso (not (XSign == 0))) of
                    true -> nil;
                    false -> X_2 = case ((al_mod(X_1, 2) == 0) andalso (not (XSign == 0))) of
                        true -> fp_sub(ed_p(), X_1);
                        false -> case ((al_mod(X_1, 2) == 1) andalso (XSign == 0)) of
                            true -> fp_sub(ed_p(), X_1);
                            false -> X_1
                        end
                    end,
                    [X_2, Y, 1, fp_mul(X_2, Y)]
                end
            end
    end.

%% Expand Ed25519 secret: returns (cons scalar prefix).
% local
% -spec ed_expand_secret(string()) -> any().
ed_expand_secret(Seed) ->
    H = sha512(Seed),
    ABytes = al_sub(H, 0, 32),
    B0 = (al_at(ABytes, 0) band 248),
    B31 = ((al_at(ABytes, 31) band 63) bor 64),
    A = bytes32_to_bigint((bytes_byte(B0) ++ al_sub(ABytes, 1, 31) ++ bytes_byte(B31))),
    al_cons(A, al_sub(H, 32, 64)).

%% Compute Ed25519 public key from seed.
% local
% -spec ed25519_pubkey(string()) -> any().
ed25519_pubkey(Seed) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    ed_encode_point(ed_scalarmult(A, ed_b())).

%% Reduce 64-byte hash mod L.
% local
% -spec ed_hash_to_scalar(string()) -> any().
ed_hash_to_scalar(H) ->
    _Nl_1 = fun(_Nl, I, Acc) -> case (I < 0) of
            true -> al_mod(Acc, ed_l());
            false -> _Nl(_Nl, al_wrap((I - 1)), ((Acc * 256) + al_at(H, I)))
        end end,
    _Nl_1(_Nl_1, 63, 0).

%% Sign a message with Ed25519 (returns 64-byte signature).
% -spec ed25519_sign(string(), string()) -> any().
ed25519_sign(Seed, Msg) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    Prefix = al_cdr(Expanded),
    Pub = ed_encode_point(ed_scalarmult(A, ed_b())),
    RHash = sha512((Prefix ++ Msg)),
    RSc = ed_hash_to_scalar(RHash),
    REnc = ed_encode_point(ed_scalarmult(RSc, ed_b())),
    KHash = sha512((REnc ++ Pub ++ Msg)),
    K = ed_hash_to_scalar(KHash),
    Sv = al_mod((RSc + (K * A)), ed_l()),
    (REnc ++ bigint_to_bytes32(Sv)).

%% Verify Ed25519 signature with strict validation.
% -spec ed25519_verify(string(), string(), string()) -> any().
ed25519_verify(Pub, Msg, Sig) ->
    case ((not (al_len(Pub) =:= 32)) orelse (not (al_len(Sig) =:= 64))) of
        true -> nil;
        false ->
            RBytes = al_sub(Sig, 0, 32),
            Sv = bytes32_to_bigint(al_sub(Sig, 32, 64)),
            case ((Sv < 0) orelse (Sv >= ed_l())) of
                true -> nil;
                false ->
                    RPt = ed_decode_point(RBytes),
                    APt = ed_decode_point(Pub),
                    case ((RPt =:= nil orelse RPt =:= []) orelse (APt =:= nil orelse APt =:= [])) of
                        true -> nil;
                        false -> case ((al_nth(0, APt) == 0) andalso (al_nth(1, APt) == 1)) of
                            true -> nil;
                            false -> CofactorEnc = ed_encode_point(ed_scalarmult(8, APt)),
                            case (CofactorEnc =:= ed_encode_point(ed_identity())) of
                                true -> nil;
                                false ->
                                    KHash = sha512((RBytes ++ Pub ++ Msg)),
                                    K = ed_hash_to_scalar(KHash),
                                    Sb = ed_scalarmult(Sv, ed_b()),
                                    Ka = ed_scalarmult(K, APt),
                                    Rka = ed_point_add(RPt, Ka),
                                    Lhs = ed_encode_point(Sb),
                                    Rhs = ed_encode_point(Rka),
                                    (Lhs =:= Rhs)
                            end
                        end
                    end
            end
    end.

%% DER encode length.
% local
% -spec der_length(integer()) -> any().
der_length(N) ->
    case (N < 128) of
        true -> bytes_byte(N);
        false -> case (N < 256) of
            true -> (bytes_byte(129) ++ bytes_byte(N));
            false -> (bytes_byte(130) ++ bytes_u16_be(N))
        end
    end.

%% DER wrap content with tag.
% local
% -spec der_wrap(integer(), string()) -> any().
der_wrap(Tag, Content) ->
    (bytes_byte(Tag) ++ der_length(al_len(Content)) ++ Content).

%% DER SEQUENCE.
% local
der_seq(Content) ->
    der_wrap(48, Content).

%% DER BIT STRING with 0 unused bits.
% local
% -spec der_bitstring(string()) -> any().
der_bitstring(Content) ->
    der_wrap(3, (bytes_byte(0) ++ Content)).

%% Ed25519 OID: 1.3.101.112.
% local
ed25519_oid() ->
    (bytes_byte(6) ++ bytes_byte(3) ++ bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112)).

%% Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
% !caps: !fs-ro
acr_tls_self_signed_cert() ->
    Seed = random_bytes(32),
    Pub = ed25519_pubkey(Seed),
    Version = der_wrap(160, der_wrap(2, bytes_byte(2))),
    Serial = der_wrap(2, bytes_byte(1)),
    SigAlg = der_seq(ed25519_oid()),
    CnOid = (bytes_byte(85) ++ bytes_byte(4) ++ bytes_byte(3)),
    Issuer = der_seq(der_wrap(49, der_seq((der_wrap(6, CnOid) ++ der_wrap(12, "alien"))))),
    Validity = der_seq((der_wrap(23, "240101000000Z") ++ der_wrap(23, "340101000000Z"))),
    Spki = der_seq((der_seq(ed25519_oid()) ++ der_bitstring(Pub))),
    Tbs = der_seq((Version ++ Serial ++ SigAlg ++ Issuer ++ Validity ++ Issuer ++ Spki)),
    Sig = ed25519_sign(Seed, Tbs),
    Cert = der_seq((Tbs ++ SigAlg ++ der_bitstring(Sig))),
    al_cons(Cert, Seed).

%% Write a TLS plaintext record to fd.
% local
% !caps: !io
% -spec tls_write_record(integer(), integer(), string()) -> any().
tls_write_record(Fd, Ct, Body) ->
    Hdr = (bytes_byte(Ct) ++ bytes_byte(3) ++ bytes_byte(3) ++ bytes_u16_be(al_len(Body))),
    acr_tcp_write(Fd, (Hdr ++ Body), 10000).

%% Build nonce by XORing IV with sequence number.
% local
% -spec tls_nonce(string(), integer()) -> any().
tls_nonce(Iv, Seq) ->
    SeqBytes = (zero_bytes(4) ++ bytes_u64_be(Seq)),
    bytes_xor(Iv, SeqBytes).

%% Write an encrypted TLS 1.3 record.
% local
% !caps: !io
% -spec tls_write_enc(integer(), string(), string(), integer(), integer(), string()) -> any().
tls_write_enc(Fd, Key, Iv, Seq, Ct, Body) ->
    Inner = (Body ++ bytes_byte(Ct)),
    Nonce = tls_nonce(Iv, Seq),
    EncLen = al_wrap((al_len(Inner) + 16)),
    Aad = (bytes_byte(23) ++ bytes_byte(3) ++ bytes_byte(3) ++ bytes_u16_be(EncLen)),
    Encrypted = aead_encrypt(Key, Nonce, Aad, Inner),
    acr_tcp_write(Fd, (Aad ++ Encrypted), 10000).

%% Tail-recursive helper reading exact remaining bytes from fd.
% local
% !caps: !io
% -spec tcp_read_exact_loop(integer(), integer(), integer(), string()) -> any().
tcp_read_exact_loop(Fd, Remaining, TimeoutMs, Acc) ->
    case (Remaining =< 0) of
        true -> Acc;
        false ->
            Chunk = acr_tcp_read(Fd, Remaining, TimeoutMs),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (Chunk =:= "")) of
                true -> nil;
                false -> tcp_read_exact_loop(Fd, al_wrap((Remaining - al_len(Chunk))), TimeoutMs, (Acc ++ Chunk))
            end
    end.

%% Read exactly n bytes from fd.
% local
% !caps: !io
% -spec tcp_read_exact(integer(), integer(), integer()) -> any().
tcp_read_exact(Fd, N, TimeoutMs) ->
    tcp_read_exact_loop(Fd, N, TimeoutMs, "").

%% Read one TLS record. Returns (cons content-type body) or nil.
% local
% !caps: !io
% -spec tls_read_record(integer(), integer()) -> any().
tls_read_record(Fd, TimeoutMs) ->
    Hdr = tcp_read_exact(Fd, 5, TimeoutMs),
    case (Hdr =:= nil orelse Hdr =:= []) of
        true -> nil;
        false ->
            Ct = al_at(Hdr, 0),
            RecLen = u16_be_at(Hdr, 3),
            Body = tcp_read_exact(Fd, RecLen, TimeoutMs),
            case (Body =:= nil orelse Body =:= []) of
                true -> nil;
                false -> al_cons(Ct, Body)
            end
    end.

%% Decrypt a TLS 1.3 encrypted record. Returns (cons inner-ct plaintext) or nil.
% local
% -spec tls_decrypt_record(string(), string(), string(), integer()) -> any().
tls_decrypt_record(Body, Key, Iv, Seq) ->
    Nonce = tls_nonce(Iv, Seq),
    Aad = (bytes_byte(23) ++ bytes_byte(3) ++ bytes_byte(3) ++ bytes_u16_be(al_len(Body))),
    Inner = aead_decrypt(Key, Nonce, Aad, Body),
    case (Inner =:= nil orelse Inner =:= []) of
        true -> nil;
        false ->
            _Nl_1 = fun(_Nl, I) -> case (I < 0) of
                    true -> nil;
                    false ->
                        B = al_at(Inner, I),
                        case (B == 0) of
                            true -> _Nl(_Nl, al_wrap((I - 1)));
                            false -> al_cons(B, al_sub(Inner, 0, I))
                        end
                end end,
            _Nl_1(_Nl_1, al_wrap((al_len(Inner) - 1)))
    end.

%% Build ClientHello handshake message.
% local
% -spec tls_build_client_hello(string(), string()) -> any().
tls_build_client_hello(Random, PubKey) ->
    Ciphers = (bytes_u16_be(2) ++ bytes_byte(19) ++ bytes_byte(3)),
    Comp = (bytes_byte(1) ++ bytes_byte(0)),
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(3) ++ bytes_byte(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    ExtGrp = (bytes_u16_be(10) ++ bytes_u16_be(4) ++ bytes_u16_be(2) ++ bytes_u16_be(29)),
    ExtSig = (bytes_u16_be(13) ++ bytes_u16_be(4) ++ bytes_u16_be(2) ++ bytes_byte(8) ++ bytes_byte(7)),
    Ke = (bytes_u16_be(29) ++ bytes_u16_be(32) ++ PubKey),
    ExtKs = (bytes_u16_be(51) ++ bytes_u16_be(al_wrap((2 + al_len(Ke)))) ++ bytes_u16_be(al_len(Ke)) ++ Ke),
    SniHost = "localhost",
    SniE = (bytes_byte(0) ++ bytes_u16_be(al_len(SniHost)) ++ SniHost),
    ExtSni = (bytes_u16_be(0) ++ bytes_u16_be(al_wrap((2 + al_len(SniE)))) ++ bytes_u16_be(al_len(SniE)) ++ SniE),
    Exts = (ExtSni ++ ExtVer ++ ExtGrp ++ ExtSig ++ ExtKs),
    ChBody = (bytes_byte(3) ++ bytes_byte(3) ++ Random ++ bytes_byte(0) ++ Ciphers ++ Comp ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(1) ++ bytes_u24_be(al_len(ChBody)) ++ ChBody).

%% Build ServerHello handshake message.
% local
% -spec tls_build_server_hello(string(), string(), string()) -> any().
tls_build_server_hello(Random, PubKey, SessionId) ->
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    ExtKs = (bytes_u16_be(51) ++ bytes_u16_be(36) ++ bytes_u16_be(29) ++ bytes_u16_be(32) ++ PubKey),
    Exts = (ExtVer ++ ExtKs),
    ShBody = (bytes_byte(3) ++ bytes_byte(3) ++ Random ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ bytes_byte(19) ++ bytes_byte(3) ++ bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(2) ++ bytes_u24_be(al_len(ShBody)) ++ ShBody).

%% Parse ServerHello to extract X25519 public key (fully bounds-checked).
% local
% -spec tls_parse_server_hello(string()) -> any().
tls_parse_server_hello(Sh) ->
    Slen = al_len(Sh),
    case ((Slen < 4) orelse (not (al_at(Sh, 0) == 2))) of
        true -> nil;
        false ->
            Blen = u24_be_at(Sh, 1),
            case (al_wrap((4 + Blen)) > Slen) of
                true -> nil;
                false ->
                    B = al_sub(Sh, 4, al_wrap((4 + Blen))),
                    Bn = al_len(B),
                    case (Bn < 40) of
                        true -> nil;
                        false ->
                            SidLen = al_at(B, 34),
                            Off = al_wrap((38 + SidLen)),
                            case (al_wrap((Off + 2)) > Bn) of
                                true -> nil;
                                false ->
                                    ExtLen = u16_be_at(B, Off),
                                    Estart = al_wrap((Off + 2)),
                                    Eend = al_wrap((Estart + ExtLen)),
                                    case (Eend > Bn) of
                                        true -> nil;
                                        false ->
                                            _Nl_1 = fun(_Nl, I) -> case (I >= Eend) of
                                                    true -> nil;
                                                    false -> case (al_wrap((I + 4)) > Eend) of
                                                        true -> nil;
                                                        false -> Etype = u16_be_at(B, I),
                                                        Elen = u16_be_at(B, al_wrap((I + 2))),
                                                        Eoff = al_wrap((I + 4)),
                                                        case (al_wrap((Eoff + Elen)) > Eend) of
                                                            true -> nil;
                                                            false -> case (Etype == 51) of
                                                                true -> case (Elen < 4) of
                                                                    true -> nil;
                                                                    false ->
                                                                        Klen = u16_be_at(B, al_wrap((Eoff + 2))),
                                                                        case (al_wrap((al_wrap((Eoff + 4)) + Klen)) > al_wrap((Eoff + Elen))) of
                                                                            true -> nil;
                                                                            false -> al_sub(B, al_wrap((Eoff + 4)), al_wrap((al_wrap((Eoff + 4)) + Klen)))
                                                                        end
                                                                end;
                                                                false -> _Nl(_Nl, al_wrap((Eoff + Elen)))
                                                            end
                                                        end
                                                    end
                                                end end,
                                            _Nl_1(_Nl_1, Estart)
                                    end
                            end
                    end
            end
    end.

%% Parse ClientHello to extract X25519 public key (bounds-checked).
% local
% -spec tls_parse_client_hello(string()) -> any().
tls_parse_client_hello(Ch) ->
    Clen = al_len(Ch),
    case ((Clen < 4) orelse (not (al_at(Ch, 0) == 1))) of
        true -> nil;
        false ->
            Blen = u24_be_at(Ch, 1),
            case (al_wrap((4 + Blen)) > Clen) of
                true -> nil;
                false ->
                    B = al_sub(Ch, 4, al_wrap((4 + Blen))),
                    Bn = al_len(B),
                    case (Bn < 38) of
                        true -> nil;
                        false ->
                            SidLen = al_at(B, 34),
                            Off = al_wrap((35 + SidLen)),
                            case (al_wrap((Off + 2)) > Bn) of
                                true -> nil;
                                false ->
                                    CsLen = u16_be_at(B, Off),
                                    Off_1 = al_wrap((al_wrap((Off + 2)) + CsLen)),
                                    case (al_wrap((Off_1 + 1)) > Bn) of
                                        true -> nil;
                                        false ->
                                            CmLen = al_at(B, Off_1),
                                            Off_2 = al_wrap((al_wrap((Off_1 + 1)) + CmLen)),
                                            case (al_wrap((Off_2 + 2)) > Bn) of
                                                true -> nil;
                                                false ->
                                                    ExtLen = u16_be_at(B, Off_2),
                                                    Estart = al_wrap((Off_2 + 2)),
                                                    Eend = al_wrap((Estart + ExtLen)),
                                                    case (Eend > Bn) of
                                                        true -> nil;
                                                        false ->
                                                            _Nl_3 = fun(_Nl, I) -> case (I >= Eend) of
                                                                    true -> nil;
                                                                    false -> case (al_wrap((I + 4)) > Eend) of
                                                                        true -> nil;
                                                                        false -> Etype = u16_be_at(B, I),
                                                                        Elen = u16_be_at(B, al_wrap((I + 2))),
                                                                        Eoff = al_wrap((I + 4)),
                                                                        case (al_wrap((Eoff + Elen)) > Eend) of
                                                                            true -> nil;
                                                                            false -> case (Etype == 51) of
                                                                                true -> Si = al_wrap((Eoff + 2)),
                                                                                _Nl_2 = fun(_Nl_1, J) -> case (J >= al_wrap((Eoff + Elen))) of
                                                                                        true -> nil;
                                                                                        false -> case (al_wrap((J + 4)) > Eend) of
                                                                                            true -> nil;
                                                                                            false -> Grp = u16_be_at(B, J),
                                                                                            Klen = u16_be_at(B, al_wrap((J + 2))),
                                                                                            case (al_wrap((al_wrap((J + 4)) + Klen)) > Eend) of
                                                                                                true -> nil;
                                                                                                false -> case (Grp == 29) of
                                                                                                    true -> al_sub(B, al_wrap((J + 4)), al_wrap((al_wrap((J + 4)) + Klen)));
                                                                                                    false -> _Nl_1(_Nl_1, al_wrap((al_wrap((J + 4)) + Klen)))
                                                                                                end
                                                                                            end
                                                                                        end
                                                                                    end end,
                                                                                _Nl_2(_Nl_2, Si);
                                                                                false -> _Nl(_Nl, al_wrap((Eoff + Elen)))
                                                                            end
                                                                        end
                                                                    end
                                                                end end,
                                                            _Nl_3(_Nl_3, Estart)
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Extract session ID from ClientHello (bounds-checked).
% local
% -spec tls_parse_ch_session_id(string()) -> any().
tls_parse_ch_session_id(Ch) ->
    case (al_len(Ch) < 39) of
        true -> "";
        false ->
            B = al_sub(Ch, 4, al_len(Ch)),
            SidLen = al_at(B, 34),
            case ((SidLen == 0) orelse (al_wrap((35 + SidLen)) > al_len(B))) of
                true -> "";
                false -> al_sub(B, 35, al_wrap((35 + SidLen)))
            end
    end.

%% Build EncryptedExtensions (empty).
% local
tls_build_ee() ->
    Body = bytes_u16_be(0),
    (bytes_byte(8) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Build Certificate message.
% local
% -spec tls_build_cert(string()) -> any().
tls_build_cert(CertDer) ->
    Entry = (bytes_u24_be(al_len(CertDer)) ++ CertDer ++ bytes_u16_be(0)),
    Clist = (bytes_byte(0) ++ bytes_u24_be(al_len(Entry)) ++ Entry),
    (bytes_byte(11) ++ bytes_u24_be(al_len(Clist)) ++ Clist).

%% Build CertificateVerify message.
% local
% -spec tls_build_cv(string(), string()) -> any().
tls_build_cv(Seed, Th) ->
    Ctx = (bytes_from_list(
    begin
        _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 64) of
                true -> lists:reverse(Acc);
                false -> _Nl(_Nl, al_wrap((I + 1)), al_cons(32, Acc))
            end end,
        _Nl_1(_Nl_1, 0, nil)
    end
) ++ "TLS 1.3, server CertificateVerify" ++ bytes_byte(0) ++ Th),
    Sig = ed25519_sign(Seed, Ctx),
    Body = (bytes_byte(8) ++ bytes_byte(7) ++ bytes_u16_be(al_len(Sig)) ++ Sig),
    (bytes_byte(15) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Build Finished message.
% local
% -spec tls_build_finished(string(), string()) -> any().
tls_build_finished(BaseKey, Th) ->
    Verify = tls13_finished_verify(BaseKey, Th),
    (bytes_byte(20) ++ bytes_u24_be(al_len(Verify)) ++ Verify).

%% Internal TLS 1.3 client connector with optional 32-byte pinned Ed25519 public key ("" disables pin).
% local
% !caps: (!io !fs-ro)
% -spec tls_connect_impl(string(), integer(), string(), integer()) -> any().
tls_connect_impl(Host, Port, PinPub, TimeoutMs) ->
    Fd = acr_tcp_connect(Host, Port, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            Priv = random_bytes(32),
            Pub = x25519_base(Priv),
            Cr = random_bytes(32),
            Ch = tls_build_client_hello(Cr, Pub),
            Wr = tls_write_record(Fd, 22, Ch),
            Rec = tls_read_record(Fd, TimeoutMs),
            case (Rec =:= nil orelse Rec =:= []) of
                true ->
                    _ = acr_tcp_close(Fd),
                    nil;
                false ->
                    Sh = al_cdr(Rec),
                    Spub = tls_parse_server_hello(Sh),
                    case ((Spub =:= nil orelse Spub =:= []) orelse (not (al_len(Spub) =:= 32))) of
                        true ->
                            _ = acr_tcp_close(Fd),
                            nil;
                        false ->
                            Shared = x25519_scalarmult(Priv, Spub),
                            case al_truthy(bytes_ct_eq(Shared, zero_bytes(32))) of
                                true ->
                                    _ = acr_tcp_close(Fd),
                                    nil;
                                false ->
                                    Hh = sha256((Ch ++ Sh)),
                                    Hk = tls13_derive_hs_secrets(Shared, Hh),
                                    tls_client_process_hs(Fd, Hk, Ch, Sh, PinPub, TimeoutMs)
                            end
                    end
            end
    end.

%% Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
%% Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_pinned(string(), integer(), string(), integer()) -> any().
acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> tls_connect_impl(Host, Port, ExpectedPub, TimeoutMs)
    end.

%% Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
%% Use acr-tls-connect-pinned when authenticating a specific server identity.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect(string(), integer(), integer()) -> any().
acr_tls_connect(Host, Port, TimeoutMs) ->
    tls_connect_impl(Host, Port, "", TimeoutMs).

%% Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
% local
% -spec der_read_tlv(string(), integer(), integer()) -> any().
der_read_tlv(Buf, Off, End) ->
    case (al_wrap((Off + 2)) > End) of
        true -> nil;
        false ->
            Tag = al_at(Buf, Off),
            L0 = al_at(Buf, al_wrap((Off + 1))),
            case (L0 < 128) of
                true -> Vstart = al_wrap((Off + 2)),
                Vend = al_wrap((al_wrap((Off + 2)) + L0)),
                case (Vend > End) of
                    true -> nil;
                    false -> [Tag, Vstart, Vend, Vend]
                end;
                false -> case (L0 =:= 129) of
                    true -> case (al_wrap((Off + 3)) > End) of
                        true -> nil;
                        false ->
                            Vlen = al_at(Buf, al_wrap((Off + 2))),
                            Vstart_1 = al_wrap((Off + 3)),
                            Vend_1 = al_wrap((Vstart_1 + Vlen)),
                            case (Vend_1 > End) of
                                true -> nil;
                                false -> [Tag, Vstart_1, Vend_1, Vend_1]
                            end
                    end;
                    false -> case (L0 =:= 130) of
                        true -> case (al_wrap((Off + 4)) > End) of
                            true -> nil;
                            false ->
                                Vlen_1 = (al_wrap((al_at(Buf, al_wrap((Off + 2))) bsl 8)) bor al_at(Buf, al_wrap((Off + 3)))),
                                Vstart_2 = al_wrap((Off + 4)),
                                Vend_2 = al_wrap((Vstart_2 + Vlen_1)),
                                case (Vend_2 > End) of
                                    true -> nil;
                                    false -> [Tag, Vstart_2, Vend_2, Vend_2]
                                end
                        end;
                        false -> nil
                    end
                end
            end
    end.

%% Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
% local
% -spec der_skip_n(string(), integer(), integer(), integer()) -> integer().
der_skip_n(Buf, Off, End, N) ->
    case (N =< 0) of
        true -> Off;
        false ->
            Tlv = der_read_tlv(Buf, Off, End),
            case (Tlv =:= nil orelse Tlv =:= []) of
                true -> -1;
                false -> der_skip_n(Buf, al_nth(3, Tlv), End, al_wrap((N - 1)))
            end
    end.

%% Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
% local
% -spec tls_extract_cert_ed25519_pub(string()) -> any().
tls_extract_cert_ed25519_pub(CertDer) ->
    N = al_len(CertDer),
    CTlv = der_read_tlv(CertDer, 0, N),
    case ((CTlv =:= nil orelse CTlv =:= []) orelse (not (al_nth(0, CTlv) =:= 48))) of
        true -> nil;
        false ->
            Tbs = der_read_tlv(CertDer, al_nth(1, CTlv), al_nth(2, CTlv)),
            case ((Tbs =:= nil orelse Tbs =:= []) orelse (not (al_nth(0, Tbs) =:= 48))) of
                true -> nil;
                false ->
                    Tstart = al_nth(1, Tbs),
                    Tend = al_nth(2, Tbs),
                    First = der_read_tlv(CertDer, Tstart, Tend),
                    case (First =:= nil orelse First =:= []) of
                        true -> nil;
                        false ->
                            AfterVer = case (al_nth(0, First) =:= 160) of
                                true -> al_nth(3, First);
                                false -> Tstart
                            end,
                            SpkiOff = der_skip_n(CertDer, AfterVer, Tend, 5),
                            case (SpkiOff < 0) of
                                true -> nil;
                                false ->
                                    Spki = der_read_tlv(CertDer, SpkiOff, Tend),
                                    case ((Spki =:= nil orelse Spki =:= []) orelse (not (al_nth(0, Spki) =:= 48))) of
                                        true -> nil;
                                        false ->
                                            Alg = der_read_tlv(CertDer, al_nth(1, Spki), al_nth(2, Spki)),
                                            Bs = case (Alg =:= nil orelse Alg =:= []) of
                                                true -> nil;
                                                false -> der_read_tlv(CertDer, al_nth(3, Alg), al_nth(2, Spki))
                                            end,
                                            case ((Alg =:= nil orelse Alg =:= []) orelse
                                                (not (al_nth(0, Alg) =:= 48)) orelse
                                                (Bs =:= nil orelse Bs =:= []) orelse
                                                (not (al_nth(0, Bs) =:= 3))) of
                                                true -> nil;
                                                false ->
                                                    OidTlv = der_read_tlv(CertDer, al_nth(1, Alg), al_nth(2, Alg)),
                                                    BsStart = al_nth(1, Bs),
                                                    BsEnd = al_nth(2, Bs),
                                                    case ((OidTlv =:= nil orelse OidTlv =:= []) orelse
                                                        (not (al_nth(0, OidTlv) =:= 6)) orelse
                                                        (not (al_sub(CertDer, al_nth(1, OidTlv), al_nth(2, OidTlv)) =:= bytes_concat([bytes_byte(43), bytes_byte(101), bytes_byte(112)]))) orelse
                                                        (not (al_wrap((BsEnd - BsStart)) =:= 33)) orelse
                                                        (not (al_at(CertDer, BsStart) =:= 0))) of
                                                        true -> nil;
                                                        false -> al_sub(CertDer, al_wrap((BsStart + 1)), BsEnd)
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
% -spec acr_tls_cert_pubkey(string()) -> any().
acr_tls_cert_pubkey(CertDer) ->
    tls_extract_cert_ed25519_pub(CertDer).

%% Extract leaf certificate DER bytes from a TLS Certificate handshake message.
% local
% -spec tls_extract_leaf_cert(string()) -> any().
tls_extract_leaf_cert(Msg) ->
    N = al_len(Msg),
    case (N < 11) of
        true -> nil;
        false ->
            CertLen = u24_be_at(Msg, 8),
            case (al_wrap((11 + CertLen)) > N) of
                true -> nil;
                false -> al_sub(Msg, 11, al_wrap((11 + CertLen)))
            end
    end.

%% Build CertificateVerify context bytes for signature verification.
% local
% -spec tls_cv_context(string()) -> any().
tls_cv_context(ThHash) ->
    (bytes_from_list(
    begin
        _Nl_1 = fun(_Nl, I, Acc) -> case (I >= 64) of
                true -> lists:reverse(Acc);
                false -> _Nl(_Nl, al_wrap((I + 1)), al_cons(32, Acc))
            end end,
        _Nl_1(_Nl_1, 0, nil)
    end
) ++ "TLS 1.3, server CertificateVerify" ++ bytes_byte(0) ++ ThHash).

%% Parse and verify CertificateVerify message; returns t if valid, nil otherwise.
% local
% -spec tls_verify_cv(string(), string(), string()) -> any().
tls_verify_cv(Msg, CertPub, Transcript) ->
    case (al_len(Msg) < 8) of
        true -> nil;
        false ->
            SchemeHi = al_at(Msg, 4),
            SchemeLo = al_at(Msg, 5),
            SigLen = u16_be_at(Msg, 6),
            case ((not (SchemeHi == 8)) orelse (not (SchemeLo == 7))) of
                true -> nil;
                false -> case (not (SigLen == 64)) of
                    true -> nil;
                    false -> case (al_len(Msg) < al_wrap((8 + SigLen))) of
                        true -> nil;
                        false -> Sig = al_sub(Msg, 8, al_wrap((8 + SigLen))),
                        Ctx = tls_cv_context(sha256(Transcript)),
                        ed25519_verify(CertPub, Ctx, Sig)
                    end
                end
            end
    end.

%% Parse handshake messages, authenticating Certificate (plus optional pubkey pin), CertificateVerify, and Finished.
%% Returns (list 'done full-tr) | (list 'more tr remaining seen-cert seen-cv cert-pub) | 'err.
% local
% -spec tls_client_consume_hs(string(), integer(), string(), string(), string(), boolean(), boolean(), string()) -> any().
tls_client_consume_hs(Buf, Off, Tr, SHs, PinPub, SeenCert, SeenCv, CertPub) ->
    N = al_len(Buf),
    case (Off >= N) of
        true -> [more, Tr, "", SeenCert, SeenCv, CertPub];
        false -> case (al_wrap((Off + 4)) > N) of
            true -> [more, Tr, al_sub(Buf, Off, N), SeenCert, SeenCv, CertPub];
            false -> Ht = al_at(Buf, Off),
            Mlen = al_wrap((al_wrap((al_at(Buf, al_wrap((Off + 1))) bsl 16)) + al_wrap((al_wrap((al_at(Buf, al_wrap((Off + 2))) bsl 8)) + al_at(Buf, al_wrap((Off + 3))))))),
            End = al_wrap((al_wrap((Off + 4)) + Mlen)),
            case (End > N) of
                true -> [more, Tr, al_sub(Buf, Off, N), SeenCert, SeenCv, CertPub];
                false ->
                    Msg = al_sub(Buf, Off, End),
                    case (Ht == 11) of
                        true -> Leaf = tls_extract_leaf_cert(Msg),
                        Pub = case (Leaf =:= nil orelse Leaf =:= []) of
                            true -> nil;
                            false -> tls_extract_cert_ed25519_pub(Leaf)
                        end,
                        case ((Pub =:= nil orelse Pub =:= []) orelse
                            ((al_len(PinPub) > 0) andalso (not al_truthy(bytes_ct_eq(Pub, PinPub))))) of
                            true -> err;
                            false -> tls_client_consume_hs(Buf, End, (Tr ++ Msg), SHs, PinPub, true, SeenCv, Pub)
                        end;
                        false -> case (Ht == 15) of
                            true -> case (not al_truthy(SeenCert)) of
                                true -> err;
                                false -> case (not al_truthy(tls_verify_cv(Msg, CertPub, Tr))) of
                                    true -> err;
                                    false -> tls_client_consume_hs(Buf, End, (Tr ++ Msg), SHs, PinPub, SeenCert, true, CertPub)
                                end
                            end;
                            false -> case (Ht == 20) of
                                true -> case ((not al_truthy(SeenCert)) orelse (not al_truthy(SeenCv))) of
                                    true -> err;
                                    false ->
                                        Expected = tls13_finished_verify(SHs, sha256(Tr)),
                                        Got = al_sub(Msg, 4, al_len(Msg)),
                                        case al_truthy(bytes_ct_eq(Got, Expected)) of
                                            true -> [done, (Tr ++ Msg)];
                                            false -> err
                                        end
                                end;
                                false -> tls_client_consume_hs(Buf, End, (Tr ++ Msg), SHs, PinPub, SeenCert, SeenCv, CertPub)
                            end
                        end
                    end
            end
        end
    end.

%% Tail-recursive client handshake record reader with server authentication state.
% local
% !caps: !io
% -spec tls_client_hs_loop(integer(), map(), string(), string(), string(), string(), integer(), string(), string(), integer(), boolean(), boolean(), string()) -> any().
tls_client_hs_loop(Fd, Hk, Sk, Siv, SHs, PinPub, Seq, Tr, HsBuf, TimeoutMs, SeenCert, SeenCv, CertPub) ->
    Rec = tls_read_record(Fd, TimeoutMs),
    case (Rec =:= nil orelse Rec =:= []) of
        true ->
            _ = acr_tcp_close(Fd),
            nil;
        false ->
            Ct = al_car(Rec),
            Body = al_cdr(Rec),
            case (Ct == 20) of
                true -> tls_client_hs_loop(
                    Fd,
                    Hk,
                    Sk,
                    Siv,
                    SHs,
                    PinPub,
                    Seq,
                    Tr,
                    HsBuf,
                    TimeoutMs,
                    SeenCert,
                    SeenCv,
                    CertPub
                );
                false -> case (Ct == 23) of
                    true -> Dec = tls_decrypt_record(Body, Sk, Siv, Seq),
                    case (Dec =:= nil orelse Dec =:= []) of
                        true ->
                            _ = acr_tcp_close(Fd),
                            nil;
                        false ->
                            Ict = al_car(Dec),
                            Ibody = al_cdr(Dec),
                            case (not (Ict == 22)) of
                                true ->
                                    tls_client_hs_loop(
                                        Fd,
                                        Hk,
                                        Sk,
                                        Siv,
                                        SHs,
                                        PinPub,
                                        al_wrap((Seq + 1)),
                                        Tr,
                                        HsBuf,
                                        TimeoutMs,
                                        SeenCert,
                                        SeenCv,
                                        CertPub
                                    );
                                false ->
                                    Combined = (HsBuf ++ Ibody),
                                    St = tls_client_consume_hs(Combined, 0, Tr, SHs, PinPub, SeenCert, SeenCv, CertPub),
                                    case (St =:= err) of
                                        true -> _ = acr_tcp_close(Fd),
                                        nil;
                                        false -> case (al_car(St) =:= done) of
                                            true -> tls_client_send_finished(Fd, Hk, al_nth(1, St), TimeoutMs);
                                            false -> tls_client_hs_loop(
                                                Fd,
                                                Hk,
                                                Sk,
                                                Siv,
                                                SHs,
                                                PinPub,
                                                al_wrap((Seq + 1)),
                                                al_nth(1, St),
                                                al_nth(2, St),
                                                TimeoutMs,
                                                al_nth(3, St),
                                                al_nth(4, St),
                                                al_nth(5, St)
                                            )
                                        end
                                    end
                            end
                    end;
                    false -> _ = acr_tcp_close(Fd),
                    nil
                end
            end
    end.

%% Process server handshake (EncryptedExtensions, Certificate, CertVerify, Finished).
% local
% !caps: !io
% -spec tls_client_process_hs(integer(), map(), string(), string(), string(), integer()) -> any().
tls_client_process_hs(Fd, Hk, Ch, Sh, PinPub, TimeoutMs) ->
    Sk = maps:get('s-key', Hk, nil),
    Siv = maps:get('s-iv', Hk, nil),
    SHs = maps:get('s-hs', Hk, nil),
    tls_client_hs_loop(Fd, Hk, Sk, Siv, SHs, PinPub, 0, (Ch ++ Sh), "", TimeoutMs, nil, nil, "").

%% Send client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
% local
% !caps: !io
% -spec tls_client_send_finished(integer(), map(), string(), integer()) -> any().
tls_client_send_finished(Fd, Hk, Transcript, TimeoutMs) ->
    CHs = maps:get('c-hs', Hk, nil),
    CKey = maps:get('c-key', Hk, nil),
    CIv = maps:get('c-iv', Hk, nil),
    HsSecret = maps:get('hs-secret', Hk, nil),
    Wr1 = tls_write_record(Fd, 20, bytes_byte(1)),
    Fh = sha256(Transcript),
    CFin = tls_build_finished(CHs, Fh),
    Wr2 = tls_write_enc(Fd, CKey, CIv, 0, 22, CFin),
    Ak = tls13_derive_app_secrets(HsSecret, Fh),
    #{fd => Fd, 'c-key' => maps:get('c-key', Ak, nil), 'c-iv' => maps:get('c-iv', Ak, nil), 's-key' => maps:get('s-key', Ak, nil), 's-iv' => maps:get('s-iv', Ak, nil), 'c-seq' => 0, 's-seq' => 0, role => client}.

%% Accept TLS 1.3 connection as server. Returns conn map or nil.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept(integer(), string(), string(), integer()) -> any().
acr_tls_accept(Lfd, CertDer, PrivSeed, TimeoutMs) ->
    Fd = acr_tcp_accept(Lfd, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false -> tls_server_hs(Fd, CertDer, PrivSeed, TimeoutMs)
    end.

%% Perform server-side TLS 1.3 handshake on accepted fd.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hs(integer(), string(), string(), integer()) -> any().
tls_server_hs(Fd, CertDer, PrivSeed, TimeoutMs) ->
    Rec = tls_read_record(Fd, TimeoutMs),
    case (Rec =:= nil orelse Rec =:= []) of
        true ->
            _ = acr_tcp_close(Fd),
            nil;
        false ->
            Ch = al_cdr(Rec),
            Cpub = tls_parse_client_hello(Ch),
            case ((Cpub =:= nil orelse Cpub =:= []) orelse (not (al_len(Cpub) =:= 32))) of
                true ->
                    _ = acr_tcp_close(Fd),
                    nil;
                false ->
                    Sid = tls_parse_ch_session_id(Ch),
                    Priv = random_bytes(32),
                    Pub = x25519_base(Priv),
                    Sr = random_bytes(32),
                    Sh = tls_build_server_hello(Sr, Pub, Sid),
                    Wr1 = tls_write_record(Fd, 22, Sh),
                    Wr2 = tls_write_record(Fd, 20, bytes_byte(1)),
                    Shared = x25519_scalarmult(Priv, Cpub),
                    case al_truthy(bytes_ct_eq(Shared, zero_bytes(32))) of
                        true ->
                            _ = acr_tcp_close(Fd),
                            nil;
                        false ->
                            Hh = sha256((Ch ++ Sh)),
                            Hk = tls13_derive_hs_secrets(Shared, Hh),
                            Sk = maps:get('s-key', Hk, nil),
                            Siv = maps:get('s-iv', Hk, nil),
                            SHs = maps:get('s-hs', Hk, nil),
                            CHs = maps:get('c-hs', Hk, nil),
                            Ck = maps:get('c-key', Hk, nil),
                            Civ = maps:get('c-iv', Hk, nil),
                            HsSecret = maps:get('hs-secret', Hk, nil),
                            Tr = (Ch ++ Sh),
                            Ee = tls_build_ee(),
                            Wr3 = tls_write_enc(Fd, Sk, Siv, 0, 22, Ee),
                            Tr_1 = (Tr ++ Ee),
                            CertMsg = tls_build_cert(CertDer),
                            Wr4 = tls_write_enc(Fd, Sk, Siv, 1, 22, CertMsg),
                            Tr_2 = (Tr_1 ++ CertMsg),
                            Cv = tls_build_cv(PrivSeed, sha256(Tr_2)),
                            Wr5 = tls_write_enc(Fd, Sk, Siv, 2, 22, Cv),
                            Tr_3 = (Tr_2 ++ Cv),
                            Fh = sha256(Tr_3),
                            SFin = tls_build_finished(SHs, Fh),
                            Wr6 = tls_write_enc(Fd, Sk, Siv, 3, 22, SFin),
                            Tr_4 = (Tr_3 ++ SFin),
                            tls_server_read_fin(Fd, Ck, Civ, CHs, HsSecret, Tr_4, TimeoutMs)
                    end
            end
    end.

%% Tail-recursive helper reading client Finished record.
% local
% !caps: !io
% -spec tls_server_read_fin_loop(integer(), string(), string(), string(), string(), string(), integer(), integer()) -> any().
tls_server_read_fin_loop(Fd, Ck, Civ, CHs, HsSecret, Tr, TimeoutMs, Seq) ->
    Rec = tls_read_record(Fd, TimeoutMs),
    case (Rec =:= nil orelse Rec =:= []) of
        true ->
            _ = acr_tcp_close(Fd),
            nil;
        false ->
            Ct = al_car(Rec),
            Body = al_cdr(Rec),
            case (Ct == 20) of
                true -> tls_server_read_fin_loop(Fd, Ck, Civ, CHs, HsSecret, Tr, TimeoutMs, Seq);
                false -> case (Ct == 23) of
                    true -> Dec = tls_decrypt_record(Body, Ck, Civ, Seq),
                    case (Dec =:= nil orelse Dec =:= []) of
                        true ->
                            _ = acr_tcp_close(Fd),
                            nil;
                        false ->
                            Ict = al_car(Dec),
                            Ibody = al_cdr(Dec),
                            case ((Ict == 22) andalso (al_at(Ibody, 0) == 20)) of
                                true ->
                                    Fh = sha256(Tr),
                                    Expected = tls13_finished_verify(CHs, Fh),
                                    Got = al_sub(Ibody, 4, al_len(Ibody)),
                                    case al_truthy(bytes_ct_eq(Got, Expected)) of
                                        true ->
                                            Ak = tls13_derive_app_secrets(HsSecret, Fh),
                                            #{fd => Fd, 'c-key' => maps:get('c-key', Ak, nil), 'c-iv' => maps:get('c-iv', Ak, nil), 's-key' => maps:get('s-key', Ak, nil), 's-iv' => maps:get('s-iv', Ak, nil), 'c-seq' => 0, 's-seq' => 0, role => server};
                                        false ->
                                            _ = acr_tcp_close(Fd),
                                            nil
                                    end;
                                false -> tls_server_read_fin_loop(Fd, Ck, Civ, CHs, HsSecret, Tr, TimeoutMs, al_wrap((Seq + 1)))
                            end
                    end;
                    false -> _ = acr_tcp_close(Fd),
                    nil
                end
            end
    end.

%% Read client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
% local
% !caps: !io
% -spec tls_server_read_fin(integer(), string(), string(), string(), string(), string(), integer()) -> any().
tls_server_read_fin(Fd, Ck, Civ, CHs, HsSecret, Tr, TimeoutMs) ->
    tls_server_read_fin_loop(Fd, Ck, Civ, CHs, HsSecret, Tr, TimeoutMs, 0).

%% Tail-recursive chunked TLS record writer (seq capped at 2^50; closes fd on error to prevent AEAD nonce reuse).
% local
% !caps: !io
% -spec tls_write_loop(integer(), atom(), string(), string(), string(), integer(), integer(), map()) -> any().
tls_write_loop(Fd, Role, Key, Iv, Data, Off, S, Conn) ->
    case (Off >= al_len(Data)) of
        true -> case (Role =:= client) of
            true -> al_put(Conn, 'c-seq', S);
            false -> al_put(Conn, 's-seq', S)
        end;
        false -> case (S >= 1125899906842624) of
            true -> acr_tcp_close(Fd),
            nil;
            false -> Rem = al_wrap((al_len(Data) - Off)),
            ChunkLen = case (Rem > 16384) of
                true -> 16384;
                false -> Rem
            end,
            Chunk = al_sub(Data, Off, al_wrap((Off + ChunkLen))),
            Wr = tls_write_enc(Fd, Key, Iv, S, 23, Chunk),
            case (Wr =:= nil orelse Wr =:= []) of
                true ->
                    acr_tcp_close(Fd),
                    nil;
                false -> tls_write_loop(Fd, Role, Key, Iv, Data, al_wrap((Off + ChunkLen)), al_wrap((S + 1)), Conn)
            end
        end
    end.

%% Write application data over TLS.
% !caps: !io
% -spec acr_tls_write(map(), string()) -> any().
acr_tls_write(Conn, Data) ->
    Role = maps:get(role, Conn, nil),
    Key = case (Role =:= client) of
        true -> maps:get('c-key', Conn, nil);
        false -> maps:get('s-key', Conn, nil)
    end,
    Iv = case (Role =:= client) of
        true -> maps:get('c-iv', Conn, nil);
        false -> maps:get('s-iv', Conn, nil)
    end,
    Seq = case (Role =:= client) of
        true -> maps:get('c-seq', Conn, nil);
        false -> maps:get('s-seq', Conn, nil)
    end,
    Fd = maps:get(fd, Conn, nil),
    tls_write_loop(Fd, Role, Key, Iv, Data, 0, Seq, Conn).

%% Tail-recursive TLS application record reader.
% local
% !caps: !io
% -spec tls_read_loop(integer(), atom(), string(), string(), map(), integer(), integer()) -> any().
tls_read_loop(Fd, Role, Key, Iv, Conn, TimeoutMs, S) ->
    Rec = tls_read_record(Fd, TimeoutMs),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false ->
            Ct = al_car(Rec),
            Body = al_cdr(Rec),
            case (Ct == 20) of
                true -> tls_read_loop(Fd, Role, Key, Iv, Conn, TimeoutMs, S);
                false -> case (Ct == 23) of
                    true -> Dec = tls_decrypt_record(Body, Key, Iv, S),
                    case (Dec =:= nil orelse Dec =:= []) of
                        true -> nil;
                        false ->
                            Ict = al_car(Dec),
                            Ibody = al_cdr(Dec),
                            case (Ict == 23) of
                                true -> C = case (Role =:= client) of
                                    true -> al_put(Conn, 's-seq', al_wrap((S + 1)));
                                    false -> al_put(Conn, 'c-seq', al_wrap((S + 1)))
                                end,
                                al_cons(C, Ibody);
                                false -> case (Ict == 22) of
                                    true -> tls_read_loop(Fd, Role, Key, Iv, Conn, TimeoutMs, al_wrap((S + 1)));
                                    false -> case (Ict == 21) of
                                        true -> case ((al_len(Ibody) >= 2) andalso (al_at(Ibody, 1) =:= 0)) of
                                            true ->
                                                C_1 = case (Role =:= client) of
                                                    true -> al_put(Conn, 's-seq', al_wrap((S + 1)));
                                                    false -> al_put(Conn, 'c-seq', al_wrap((S + 1)))
                                                end,
                                                al_cons(C_1, eof);
                                            false -> nil
                                        end;
                                        false -> tls_read_loop(Fd, Role, Key, Iv, Conn, TimeoutMs, al_wrap((S + 1)))
                                    end
                                end
                            end
                    end;
                    false -> nil
                end
            end
    end.

%% Read application data from TLS. Returns (cons updated-conn str), (cons updated-conn 'eof) on
%% authenticated close_notify, or nil on transport/timeout/AEAD error.
% !caps: !io
% -spec acr_tls_read(map(), integer()) -> any().
acr_tls_read(Conn, TimeoutMs) ->
    Role = maps:get(role, Conn, nil),
    Key = case (Role =:= client) of
        true -> maps:get('s-key', Conn, nil);
        false -> maps:get('c-key', Conn, nil)
    end,
    Iv = case (Role =:= client) of
        true -> maps:get('s-iv', Conn, nil);
        false -> maps:get('c-iv', Conn, nil)
    end,
    Seq = case (Role =:= client) of
        true -> maps:get('s-seq', Conn, nil);
        false -> maps:get('c-seq', Conn, nil)
    end,
    Fd = maps:get(fd, Conn, nil),
    tls_read_loop(Fd, Role, Key, Iv, Conn, TimeoutMs, Seq).

%% Close TLS connection with close_notify.
% !caps: !io
% -spec acr_tls_close(map()) -> any().
acr_tls_close(Conn) ->
    Fd = maps:get(fd, Conn, nil),
    Role = maps:get(role, Conn, nil),
    Key = case (Role =:= client) of
        true -> maps:get('c-key', Conn, nil);
        false -> maps:get('s-key', Conn, nil)
    end,
    Iv = case (Role =:= client) of
        true -> maps:get('c-iv', Conn, nil);
        false -> maps:get('s-iv', Conn, nil)
    end,
    Seq = case (Role =:= client) of
        true -> maps:get('c-seq', Conn, nil);
        false -> maps:get('s-seq', Conn, nil)
    end,
    tls_write_enc(Fd, Key, Iv, Seq, 21, (bytes_byte(1) ++ bytes_byte(0))),
    acr_tcp_close(Fd).

%% Tail-recursive HTTPS accept loop.
% local
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_accept_loop(integer(), string(), string(), any()) -> any().
acr_https_accept_loop(Lfd, CertDer, PrivSeed, Handler) ->
    Fd = acr_tcp_accept(Lfd, 60000),
    case (not (Fd =:= nil orelse Fd =:= [])) of
        true ->
            spawn(fun() -> al_apply(fun() -> acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler) end, nil) end),
            acr_https_accept_loop(Lfd, CertDer, PrivSeed, Handler);
        false -> nil
    end.

%% Start HTTPS server. Returns handle map.
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_start(integer(), any(), string(), string()) -> any().
acr_https_start(Port, Handler, CertDer, PrivSeed) ->
    Lr = acr_tcp_listen(Port),
    Lfd = al_car(Lr),
    ActualPort = al_cdr(Lr),
    Parent = self(),
    SrvPid = spawn(fun() -> al_apply(fun() -> (Parent ! [ready, ActualPort]),
    acr_https_accept_loop(Lfd, CertDer, PrivSeed, Handler) end, nil) end),
    receive
        [ready, P] -> #{lfd => Lfd, port => P, pid => SrvPid}
    after 5000 ->
        error("acr-https-start timeout")
    end.

%% Get HTTPS server port.
% -spec acr_https_port(map()) -> integer().
acr_https_port(Handle) ->
    maps:get(port, Handle, nil).

%% Stop HTTPS server.
% !caps: (!io !actors)
% -spec acr_https_stop(map()) -> any().
acr_https_stop(Handle) ->
    acr_tcp_close(maps:get(lfd, Handle, nil)),
    true.

%% Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch.
% local
% !caps: !io
% -spec acr_https_read_req_loop(map(), integer(), string(), integer()) -> any().
acr_https_read_req_loop(Conn, TimeoutMs, Acc, MaxLen) ->
    case (al_len(Acc) >= MaxLen) of
        true -> nil;
        false ->
            Bs = find_http_body_start(Acc, 0),
            case (Bs >= 0) of
                true ->
                    Cl = parse_http_content_length(Acc, 0, Bs, -2),
                    case (Cl =:= -1) of
                        true -> nil;
                        false -> case (Cl =:= -2) of
                            true -> al_cons(Conn, Acc);
                            false -> case (al_wrap((al_len(Acc) - Bs)) >= Cl) of
                                true -> al_cons(Conn, al_sub(Acc, 0, al_wrap((Bs + Cl))));
                                false -> Rd = acr_tls_read(Conn, TimeoutMs),
                                case ((Rd =:= nil orelse Rd =:= []) orelse (al_cdr(Rd) =:= eof)) of
                                    true -> nil;
                                    false -> acr_https_read_req_loop(al_car(Rd), TimeoutMs, (Acc ++ al_cdr(Rd)), MaxLen)
                                end
                            end
                        end
                    end;
                false ->
                    Rd_1 = acr_tls_read(Conn, TimeoutMs),
                    case ((Rd_1 =:= nil orelse Rd_1 =:= []) orelse (al_cdr(Rd_1) =:= eof)) of
                        true -> nil;
                        false -> acr_https_read_req_loop(al_car(Rd_1), TimeoutMs, (Acc ++ al_cdr(Rd_1)), MaxLen)
                    end
            end
    end.

%% Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces).
% local
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_handle_conn(integer(), string(), string(), any()) -> any().
acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler) ->
    Conn = tls_server_hs(Fd, CertDer, PrivSeed, 10000),
    case (Conn =:= nil orelse Conn =:= []) of
        true -> acr_tcp_close(Fd);
        false ->
            Rd = acr_https_read_req_loop(Conn, 10000, "", 4194304),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> acr_tcp_close(maps:get(fd, Conn, nil));
                false ->
                    Conn2 = al_car(Rd),
                    RespWire = build_http_resp(Handler(parse_http_req(al_cdr(Rd)))),
                    Conn3 = acr_tls_write(Conn2, RespWire),
                    case (Conn3 =:= nil orelse Conn3 =:= []) of
                        true -> nil;
                        false -> acr_tls_close(Conn3)
                    end
            end
    end.

%% Parse simple HTTP request.
% local
% -spec parse_http_req(string()) -> any().
parse_http_req(Data) ->
    Nl = begin
        _Nl_1 = fun(_Nl, I) -> case (I >= al_len(Data)) of
                true -> al_len(Data);
                false -> case ((al_at(Data, I) == 13) andalso
                    (al_wrap((I + 1)) < al_len(Data)) andalso
                    (al_at(Data, al_wrap((I + 1))) == 10)) of
                    true -> I;
                    false -> _Nl(_Nl, al_wrap((I + 1)))
                end
            end end,
        _Nl_1(_Nl_1, 0)
    end,
    Rl = al_sub(Data, 0, Nl),
    Sp1 = begin
        _Nl_3 = fun(_Nl_2, I_1) -> case (I_1 >= al_len(Rl)) of
                true -> 0;
                false -> case (al_at(Rl, I_1) == 32) of
                    true -> I_1;
                    false -> _Nl_2(_Nl_2, al_wrap((I_1 + 1)))
                end
            end end,
        _Nl_3(_Nl_3, 0)
    end,
    Method = al_sub(Rl, 0, Sp1),
    Rest = al_sub(Rl, al_wrap((Sp1 + 1)), al_len(Rl)),
    Sp2 = begin
        _Nl_5 = fun(_Nl_4, I_2) -> case (I_2 >= al_len(Rest)) of
                true -> al_len(Rest);
                false -> case (al_at(Rest, I_2) == 32) of
                    true -> I_2;
                    false -> _Nl_4(_Nl_4, al_wrap((I_2 + 1)))
                end
            end end,
        _Nl_5(_Nl_5, 0)
    end,
    Fpath = al_sub(Rest, 0, Sp2),
    Qpos = begin
        _Nl_7 = fun(_Nl_6, I_3) -> case (I_3 >= al_len(Fpath)) of
                true -> al_len(Fpath);
                false -> case (al_at(Fpath, I_3) == 63) of
                    true -> I_3;
                    false -> _Nl_6(_Nl_6, al_wrap((I_3 + 1)))
                end
            end end,
        _Nl_7(_Nl_7, 0)
    end,
    Path = al_sub(Fpath, 0, Qpos),
    Query = case (Qpos < al_len(Fpath)) of
        true -> al_sub(Fpath, al_wrap((Qpos + 1)), al_len(Fpath));
        false -> ""
    end,
    Bstart = begin
        _Nl_9 = fun(_Nl_8, I_4) -> case (al_wrap((I_4 + 3)) >= al_len(Data)) of
                true -> al_len(Data);
                false -> case ((al_at(Data, I_4) == 13) andalso
                    (al_at(Data, al_wrap((I_4 + 1))) == 10) andalso
                    (al_at(Data, al_wrap((I_4 + 2))) == 13) andalso
                    (al_at(Data, al_wrap((I_4 + 3))) == 10)) of
                    true -> al_wrap((I_4 + 4));
                    false -> _Nl_8(_Nl_8, al_wrap((I_4 + 1)))
                end
            end end,
        _Nl_9(_Nl_9, 0)
    end,
    Body = case (Bstart < al_len(Data)) of
        true -> al_sub(Data, Bstart, al_len(Data));
        false -> ""
    end,
    #{':method' => Method, ':path' => Path, ':query' => Query, ':body' => Body, ':headers' => #{}}.

%% Build simple HTTP response.
% local
% -spec build_http_resp(map()) -> any().
build_http_resp(Resp) ->
    Status = case maps:is_key(':status', Resp) of
        true -> maps:get(':status', Resp, nil);
        false -> 200
    end,
    Body = case maps:is_key(':body', Resp) of
        true -> maps:get(':body', Resp, nil);
        false -> ""
    end,
    Ct = case maps:is_key(':content-type', Resp) of
        true -> maps:get(':content-type', Resp, nil);
        false -> "text/plain"
    end,
    ("HTTP/1.1 " ++ number_to_string(Status) ++ " OK\r\n" ++ "Content-Type: " ++ Ct ++ "\r\n" ++ "Content-Length: " ++ number_to_string(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body).

%% Make HTTPS GET request (unpinned).
% !caps: (!io !fs-ro)
% -spec acr_https_get(string(), integer(), string()) -> any().
acr_https_get(Host, Port, Path) ->
    acr_https_request(Host, Port, "GET", Path, "", 10000).

%% Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
% !caps: (!io !fs-ro)
% -spec acr_https_get_pinned(string(), integer(), string(), string()) -> any().
acr_https_get_pinned(Host, Port, Path, ExpectedPub) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_https_request_impl(Host, Port, "GET", Path, "", ExpectedPub, 10000)
    end.

%% Find the byte offset right after "\r\n\r\n" in an HTTP response (or -1 if incomplete).
% local
% -spec find_http_body_start(string(), integer()) -> integer().
find_http_body_start(Resp, I) ->
    case (al_wrap((I + 3)) >= al_len(Resp)) of
        true -> -1;
        false -> case ((al_at(Resp, I) == 13) andalso
            (al_at(Resp, al_wrap((I + 1))) == 10) andalso
            (al_at(Resp, al_wrap((I + 2))) == 13) andalso
            (al_at(Resp, al_wrap((I + 3))) == 10)) of
            true -> al_wrap((I + 4));
            false -> find_http_body_start(Resp, al_wrap((I + 1)))
        end
    end.

%% Parse decimal digits starting at s[i..end) after optional spaces/tabs, returning -1 on invalid.
% local
% -spec parse_cl_digits(string(), integer(), integer(), integer(), integer()) -> integer().
parse_cl_digits(S, I, End, Acc, Nd) ->
    case (I >= End) of
        true ->
            case (Nd > 0) of
                true -> Acc;
                false -> -1
            end;
        false ->
            C = al_at(S, I),
            case ((Nd =:= 0) andalso ((C =:= 32) orelse (C =:= 9))) of
                true -> parse_cl_digits(S, al_wrap((I + 1)), End, Acc, 0);
                false -> case ((C >= 48) andalso (C =< 57)) of
                    true -> parse_cl_digits(
                        S,
                        al_wrap((I + 1)),
                        End,
                        al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                        al_wrap((Nd + 1))
                    );
                    false -> case ((C =:= 13) orelse (C =:= 10) orelse (C =:= 32) orelse (C =:= 9)) of
                        true -> case (Nd > 0) of
                            true -> Acc;
                            false -> -1
                        end;
                        false -> -1
                    end
                end
            end
    end.

%% Case-insensitive prefix check for "content-length:" at s[i..end).
% local
% -spec is_cl_header_at(string(), integer(), integer(), string(), integer()) -> boolean().
is_cl_header_at(S, I, End, Pat, J) ->
    case (J >= al_len(Pat)) of
        true -> true;
        false -> case (al_wrap((I + J)) >= End) of
            true -> nil;
            false -> C = al_at(S, al_wrap((I + J))),
            Lc = case ((C >= 65) andalso (C =< 90)) of
                true -> al_wrap((C + 32));
                false -> C
            end,
            case (Lc =:= al_at(Pat, J)) of
                true -> is_cl_header_at(S, I, End, Pat, al_wrap((J + 1)));
                false -> nil
            end
        end
    end.

%% Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
%% Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
% local
% -spec parse_http_content_length(string(), integer(), integer(), integer()) -> integer().
parse_http_content_length(Hdrs, I, End, Found) ->
    case (I >= End) of
        true -> Found;
        false ->
            Nl0 = bytes_find_byte(Hdrs, I, 10),
            NextI = case ((Nl0 < 0) orelse (Nl0 >= End)) of
                true -> End;
                false -> al_wrap((Nl0 + 1))
            end,
            case al_truthy(is_cl_header_at(Hdrs, I, End, "transfer-encoding:", 0)) of
                true -> -1;
                false -> case al_truthy(is_cl_header_at(Hdrs, I, End, "content-length:", 0)) of
                    true -> case (not (Found =:= -2)) of
                        true -> -1;
                        false ->
                            V = parse_cl_digits(Hdrs, al_wrap((I + 15)), End, 0, 0),
                            case (V < 0) of
                                true -> -1;
                                false -> parse_http_content_length(Hdrs, NextI, End, V)
                            end
                    end;
                    false -> parse_http_content_length(Hdrs, NextI, End, Found)
                end
            end
    end.

%% Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads.
% local
% !caps: !io
% -spec acr_https_read_loop(map(), integer(), string(), integer()) -> any().
acr_https_read_loop(Conn, TimeoutMs, Acc, MaxLen) ->
    case (al_len(Acc) >= MaxLen) of
        true -> nil;
        false ->
            Rd = acr_tls_read(Conn, TimeoutMs),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> nil;
                false -> case (al_cdr(Rd) =:= eof) of
                    true -> al_cons(al_car(Rd), Acc);
                    false -> Conn2 = al_car(Rd),
                    Data = al_cdr(Rd),
                    Acc2 = (Acc ++ Data),
                    Bs = find_http_body_start(Acc2, 0),
                    case (Bs >= 0) of
                        true ->
                            Cl = parse_http_content_length(Acc2, 0, Bs, -2),
                            case (Cl =:= -1) of
                                true -> nil;
                                false -> case ((Cl >= 0) andalso (al_wrap((al_len(Acc2) - Bs)) >= Cl)) of
                                    true -> al_cons(Conn2, Acc2);
                                    false -> acr_https_read_loop(Conn2, TimeoutMs, Acc2, MaxLen)
                                end
                            end;
                        false -> acr_https_read_loop(Conn2, TimeoutMs, Acc2, MaxLen)
                    end
                end
            end
    end.

%% Internal HTTPS request implementation with optional Ed25519 pubkey pinning.
% local
% !caps: (!io !fs-ro)
% -spec acr_https_request_impl(string(), integer(), string(), string(), string(), string(), integer()) -> any().
acr_https_request_impl(Host, Port, Method, Path, Body, PinPub, TimeoutMs) ->
    Conn = case (al_len(PinPub) > 0) of
        true -> acr_tls_connect_pinned(Host, Port, PinPub, TimeoutMs);
        false -> acr_tls_connect(Host, Port, TimeoutMs)
    end,
    case (Conn =:= nil orelse Conn =:= []) of
        true -> nil;
        false ->
            Req = (Method ++ " " ++ Path ++ " HTTP/1.1\r\n" ++ "Host: " ++ Host ++ "\r\n" ++ "Content-Length: " ++ number_to_string(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body),
            Conn2 = acr_tls_write(Conn, Req),
            case (Conn2 =:= nil orelse Conn2 =:= []) of
                true -> nil;
                false ->
                    RdResult = acr_https_read_loop(Conn2, TimeoutMs, "", 4194304),
                    case (RdResult =:= nil orelse RdResult =:= []) of
                        true ->
                            _ = acr_tcp_close(maps:get(fd, Conn2, nil)),
                            nil;
                        false ->
                            Conn3 = al_car(RdResult),
                            Resp = al_cdr(RdResult),
                            acr_tls_close(Conn3),
                            Bs = find_http_body_start(Resp, 0),
                            case (Bs < 0) of
                                true -> nil;
                                false ->
                                    Cl = parse_http_content_length(Resp, 0, Bs, -2),
                                    GotBody = al_sub(Resp, Bs, al_len(Resp)),
                                    case (Cl =:= -1) of
                                        true -> nil;
                                        false -> case ((Cl >= 0) andalso (not (al_len(GotBody) =:= Cl))) of
                                            true -> nil;
                                            false -> GotBody
                                        end
                                    end
                            end
                    end
            end
    end.

%% Make HTTPS request (unpinned). Returns verified response body or nil.
% !caps: (!io !fs-ro)
% -spec acr_https_request(string(), integer(), string(), string(), string(), integer()) -> any().
acr_https_request(Host, Port, Method, Path, Body, TimeoutMs) ->
    acr_https_request_impl(Host, Port, Method, Path, Body, "", TimeoutMs).

%% Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
% !caps: (!io !fs-ro)
% -spec acr_https_request_pinned(string(), integer(), string(), string(), string(), string(), integer()) -> any().
acr_https_request_pinned(Host, Port, Method, Path, Body, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_https_request_impl(Host, Port, Method, Path, Body, ExpectedPub, TimeoutMs)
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

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

