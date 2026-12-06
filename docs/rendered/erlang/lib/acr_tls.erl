% [Alien pure view (erlang) | 166 fns, 3 structs | 54 effectful]
% effects: spawn=3
-module(acr_tls).
-export([acr_tls_hostname_match/4, acr_tls_parse_pem/1, acr_tls_load_system_ca/0, x25519_scalarmult/2, x25519_base/1, chacha20_block/3, chacha20_encrypt/4, poly1305_mac/2, aead_encrypt/4, aead_decrypt/4, aes128_gcm_encrypt/4, aes128_gcm_decrypt/4, hkdf_extract/2, hkdf_expand/3, hkdf_expand_label/4, derive_secret/3, sha512/1, ed25519_sign/2, ed25519_verify/3, ecdsa_p256_verify/3, ecdsa_p256_public_key/1, ecdsa_p256_sign/2, acr_tls_parse_ec_key/1, rsa_pss_sha256_verify/4, rsa_pkcs1_sha256_verify/4, acr_tls_self_signed_cert/0, acr_tls_self_check/0, acr_tls_connect_pinned/4, acr_tls_connect/3, acr_tls_connect_ca/4, acr_tls_connect_opts/4, acr_tls_cert_pubkey/1, acr_tls_accept/4, acr_tls_accept_opts/4, acr_tls_server_cfg_opts/3, acr_tls_accept_fd_opts/3, acr_tls_accept_fd/4, acr_tls_write/2, acr_tls_key_update/2, acr_tls_read/2, acr_tls_close_notify/1, acr_tls_close/1, acr_tls_cipher/1, acr_tls_alpn/1, acr_tls_update_owed/1, acr_tls_peer_cert/1, acr_https_start/4, acr_https_port/1, acr_https_stop/1, acr_https_get/3, acr_https_get_pinned/4, acr_https_get_ca/4, acr_https_request/6, acr_https_request_pinned/7, acr_https_request_ca/8]).
-export_type([aeskeys/0]).

%% Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite, the ALPN protocol
%% ("" for none), the authenticated peer leaf DER ("" when none), and ciphertext read ahead past the last record
%% (unread bytes of rbuf from offset roff).
-record(tlsconnmeta, {update_owed, cipher, alpn, peer_cert, rbuf, roff}).

%% Opaque application traffic state; use only the latest returned state for each socket. It keeps
%% both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
%% interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
%% The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
%% ahead in the metadata. lib/acr_grpc_tls.aln splits a connection without its metadata, which lib/acr_grpc.aln does
%% right after the handshake; a split after acr-tls-read would drop read-ahead and fail closed on the next record.
-record(tlsconnection, {fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq, c_secret, s_secret, meta}).

%% Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
%% server preference order, client trust anchors (non-empty requests a client certificate), whether a
%% client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
-record(tlsservercfg, {chain, key, key_kind, alpn, client_roots, require_client, cipher_pref}).

%% Eleven AES-128 round keys as 44 little-endian 32-bit words.
-type aeskeys() :: list(integer()).

% module acr_tls

%% Match a host against SAN identities, falling back to CN only when SAN is absent.
% -spec acr_tls_hostname_match(string(), list(string()), string(), boolean()) -> boolean().
acr_tls_hostname_match(Host, SanNames, CommonName, SanPresent) ->
    x509_hostname_match(Host, SanNames, CommonName, SanPresent).

%% Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
% -spec acr_tls_parse_pem(string()) -> list(string()).
acr_tls_parse_pem(Pem) ->
    pem_parse_certs(Pem).

%% Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
% !caps: (!fs-ro !try)
% -spec acr_tls_load_system_ca() -> string().
acr_tls_load_system_ca() ->
    pem_load_system_ca().

%% Emit n carry passes over the ten radix-2^25.5 limbs v0..v9 (26 bits for even limbs, 25 for odd; the carry out
%% of v9 folds into v0 as 2^255 = 19 mod p), then one more v0 -> v1 carry, and pack the limbs into a Field vector.
% @macro
fp_reduce_passes(N) ->
    Limb = fun(I) -> al_sym(("v" ++ al_str(I))) end,
    Width = fun(I_1) -> case (al_mod(I_1, 2) == 0) of
            true -> 26;
            false -> 25
        end end,
    Mask = fun(I_2) -> case (al_mod(I_2, 2) == 0) of
            true -> 67108863;
            false -> 33554431
        end end,
    AddPass = fun(Self, I_3, Acc) -> case (I_3 >= 10) of
            true -> al_cons([v0, ['fx+', v0, ['fx*', c, 19]]], Acc);
            false ->
                V = Limb(I_3),
                Acc1 = case (I_3 == 0) of
                    true -> Acc;
                    false -> al_cons([V, ['fx+', V, c]], Acc)
                end,
                Acc2 = al_cons([c, [fxshr, V, Width(I_3)]], Acc1),
                Acc3 = al_cons([V, [fxand, V, Mask(I_3)]], Acc2),
                Self(Self, (I_3 + 1), Acc3)
        end end,
    Passes = fun(Self_1, P, Acc_1) -> case (P >= N) of
            true -> Acc_1;
            false -> Self_1(Self_1, (P + 1), AddPass(AddPass, 0, Acc_1))
        end end,
    Tail = [[v0, [fxand, v0, 67108863]], [v1, ['fx+', v1, [fxshr, v0, 26]]]],
    Limbs = fun(Self_2, I_4, Acc_2) -> case (I_4 < 0) of
            true -> Acc_2;
            false -> Self_2(Self_2, (I_4 - 1), al_cons(Limb(I_4), Acc_2))
        end end,
    Bnds = lists:reverse(al_cons([[r, ['!i64-vec', 10]], ['i64-vec-from-list', al_cons(list, Limbs(Limbs, 9, nil))]], (Tail ++ Passes(Passes, 0, nil)))),
    ['let*', Bnds, r].

%% Emit a 10-limb fp-reduce call applying binary op to corresponding limbs of a and b.
% @macro
fp_binop_reduce(Op, A, B) ->
    Go = fun(Self, I, Acc) -> case (I < 0) of
            true -> al_cons('fp-reduce', Acc);
            false -> Self(Self, (I - 1), al_cons([Op, ['i64-vec-ref', A, I], ['i64-vec-ref', B, I]], Acc))
        end end,
    Go(Go, 9, nil).

%% Emit a 10-limb fp-reduce call of a - b + 4p, whose limbs (each at least the matching limb of a reduced b)
%% keep every intermediate limb nonnegative.
% @macro
fp_sub_reduce(A, B) ->
    Go = fun(Self, I, Acc) -> case (I < 0) of
            true -> al_cons('fp-reduce', Acc);
            false ->
                Self(Self, (I - 1), al_cons([
    'fx+',
    ['fx-', ['i64-vec-ref', A, I], ['i64-vec-ref', B, I]],
    case (I == 0) of
        true -> 268435380;
        false -> case (al_mod(I, 2) == 0) of
            true -> 268435452;
            false -> 134217724
        end
    end
], Acc))
        end end,
    Go(Go, 9, nil).

%% Emit a 10-limb fp-reduce call scaling each limb of a by constant or scalar k.
% @macro
fp_scale_reduce(A, K) ->
    Go = fun(Self, I, Acc) -> case (I < 0) of
            true -> al_cons('fp-reduce', Acc);
            false -> Self(Self, (I - 1), al_cons(['fx*', K, ['i64-vec-ref', A, I]], Acc))
        end end,
    Go(Go, 9, nil).

%% Emit a 10-limb masked selection packed into a Field vector.
% @macro
fp_select_limbs(A, B, Mask) ->
    Go = fun(Self, I, Acc) -> case (I < 0) of
            true -> ['i64-vec-from-list', al_cons(list, Acc)];
            false -> Self(Self, (I - 1), al_cons(['fp-select-limb', A, B, Mask, I], Acc))
        end end,
    Go(Go, 9, nil).

%% Emit the unrolled radix-2^25.5 product. Coefficient k sums a[i]*b[j] over i+j = k plus 19*a[i]*b[j] over
%% i+j = k+10, doubling a[i] when i and j are both odd (two odd limb weights overshoot their sum by one bit);
%% 19*b[j] and 2*a[i] are computed once.
% @macro
fp_mul_body(A, B) ->
    Lsym = fun(Pfx, I) -> al_sym((Pfx ++ al_str(I))) end,
    SumFold = fun(Self, Acc, Xs) -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Acc;
            false -> Self(Self, ['fx+', Acc, al_car(Xs)], al_cdr(Xs))
        end end,
    SumList = fun(Xs_1) -> SumFold(SumFold, al_car(Xs_1), al_cdr(Xs_1)) end,
    Term = fun(I_1, J) -> [
            'fx*',
            case ((al_mod(I_1, 2) == 1) andalso (al_mod(J, 2) == 1)) of
                true -> Lsym("a2_", I_1);
                false -> Lsym("a", I_1)
            end,
            case ((I_1 + J) >= 10) of
                true -> Lsym("b19_", J);
                false -> Lsym("b", J)
            end
        ] end,
    Terms = fun(Self_1, K, I_2, Acc_1) -> case (I_2 > 9) of
            true -> lists:reverse(Acc_1);
            false -> Self_1(Self_1, K, (I_2 + 1), al_cons(Term(I_2, al_mod(((K - I_2) + 10), 10)), Acc_1))
        end end,
    Coeffs = fun(Self_2, K_1, Acc_2) -> case (K_1 < 0) of
            true -> Acc_2;
            false -> Self_2(Self_2, (K_1 - 1), al_cons(SumList(Terms(Terms, K_1, 0, nil)), Acc_2))
        end end,
    Loads = fun(Self_3, I_3, Acc_3) -> case (I_3 < 0) of
            true -> Acc_3;
            false -> Self_3(Self_3, (I_3 - 1), [[Lsym("a", I_3), ['i64-vec-ref', A, I_3]] | al_cons([Lsym("b", I_3), ['i64-vec-ref', B, I_3]], Acc_3)])
        end end,
    Scaled = fun(Self_4, I_4, Acc_4) -> case (I_4 > 9) of
            true -> Acc_4;
            false ->
                Self_4(Self_4, (I_4 + 1), (Acc_4 ++ al_cons([Lsym("b19_", I_4), ['fx*', 19, Lsym("b", I_4)]], case (al_mod(I_4, 2) == 1) of
    true -> [[Lsym("a2_", I_4), ['fx*', 2, Lsym("a", I_4)]]];
    false -> nil
end)))
        end end,
    Bnds = Scaled(Scaled, 1, Loads(Loads, 9, nil)),
    ['let*', Bnds, al_cons('fp-reduce', Coeffs(Coeffs, 9, nil))].

%% Emit the unrolled radix-2^25.5 square: each pair i < j counts twice, odd-odd pairs double again and pairs with
%% i+j >= 10 fold by 19 (so 55 limb products instead of 100).
% @macro
fp_square_body(A) ->
    Asym = fun(I) -> al_sym(("a" ++ al_str(I))) end,
    SumFold = fun(Self, Acc, Xs) -> case (Xs =:= nil orelse Xs =:= []) of
            true -> Acc;
            false -> Self(Self, ['fx+', Acc, al_car(Xs)], al_cdr(Xs))
        end end,
    SumList = fun(Xs_1) -> SumFold(SumFold, al_car(Xs_1), al_cdr(Xs_1)) end,
    Loads = fun(Self_1, I_1, Acc_1) -> case (I_1 < 0) of
            true -> Acc_1;
            false -> Self_1(Self_1, (I_1 - 1), al_cons([Asym(I_1), ['i64-vec-ref', A, I_1]], Acc_1))
        end end,
    Term = fun(I_2, J) -> F = ((case (I_2 < J) of
    true -> 2;
    false -> 1
end * case ((al_mod(I_2, 2) == 1) andalso (al_mod(J, 2) == 1)) of
    true -> 2;
    false -> 1
end) * case ((I_2 + J) >= 10) of
    true -> 19;
    false -> 1
end),
        Prod = ['fx*', Asym(I_2), Asym(J)],
        case (F == 1) of
            true -> Prod;
            false -> ['fx*', F, Prod]
        end end,
    Pairs = fun(Self_2, K, I_3, Acc_2) -> case (I_3 > 9) of
            true -> lists:reverse(Acc_2);
            false ->
                J_1 = al_mod(((K - I_3) + 10), 10),
                Self_2(Self_2, K, (I_3 + 1), case (I_3 =< J_1) of
    true -> al_cons(Term(I_3, J_1), Acc_2);
    false -> Acc_2
end)
        end end,
    Coeffs = fun(Self_3, K_1, Acc_3) -> case (K_1 < 0) of
            true -> Acc_3;
            false -> Self_3(Self_3, (K_1 - 1), al_cons(SumList(Pairs(Pairs, K_1, 0, nil)), Acc_3))
        end end,
    ['let*', Loads(Loads, 9, nil), al_cons('fp-reduce', Coeffs(Coeffs, 9, nil))].

%% Carry ten nonnegative limb sums once through every limb (folding 2^255 -> 19) and once more from limb 0 into
%% limb 1, then materialize one Field vector. Each limb ends within its width except limb 1, which may exceed
%% 2^25 by less than 2^13; with such inputs every product coefficient stays below 125*2^52 < 2^59, inside the
%% signed 61-bit fixnum range.
% local
% -spec fp_reduce(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> field().
fp_reduce(V0, V1, V2, V3, V4, V5, V6, V7, V8, V9) ->
    fp_reduce_passes(1).

%% Add two field elements modulo p.
% local
% -spec fp_add(field(), field()) -> field().
fp_add(A, B) ->
    fp_binop_reduce('fx+', A, B).

%% Subtract two field elements modulo p (adding 4p keeps every limb nonnegative).
% local
% -spec fp_sub(field(), field()) -> field().
fp_sub(A, B) ->
    fp_sub_reduce(A, B).

%% Reduced schoolbook product of two reduced elements (see fp-reduce for the coefficient bound).
% local
% -spec fp_mul(field(), field()) -> field().
fp_mul(A, B) ->
    fp_mul_body(A, B).

%% Multiply by the public Montgomery coefficient without a full convolution.
% local
% -spec fp_scale(field(), integer()) -> field().
fp_scale(A, K) ->
    fp_scale_reduce(A, K).

%% Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
%% an X25519 scalar bit.
% local
% -spec fp_select(field(), field(), integer()) -> field().
fp_select(A, B, Bit) ->
    Mask = al_wrap((-Bit)),
    R = fp_select_limbs(A, B, Mask),
    R.

%% Square in radix 2^25.5 with a fixed access pattern; the coefficient bound matches fp-mul.
% local
% -spec fp_square(field()) -> field().
fp_square(A) ->
    fp_square_body(A).

%% Repeated squares over a fixed field exponent or addition-chain segment.
% local
% -spec fp_squares(field(), integer()) -> field().
fp_squares(A, Count) ->
    case (Count =:= 0) of
        true -> A;
        false -> fp_squares(fp_square(A), al_wrap((Count - 1)))
    end.

%% Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
% local
% -spec fp_chain250(field()) -> {field(), field()}.
fp_chain250(Z) ->
    Z2 = fp_square(Z),
    Z8 = fp_squares(Z2, 2),
    Z9 = fp_mul(Z, Z8),
    Z11 = fp_mul(Z2, Z9),
    P5 = fp_mul(fp_square(Z11), Z9),
    P10 = fp_mul(fp_squares(P5, 5), P5),
    P20 = fp_mul(fp_squares(P10, 10), P10),
    P40 = fp_mul(fp_squares(P20, 20), P20),
    P50 = fp_mul(fp_squares(P40, 10), P10),
    P100 = fp_mul(fp_squares(P50, 50), P50),
    P200 = fp_mul(fp_squares(P100, 100), P100),
    P250 = fp_mul(fp_squares(P200, 50), P50),
    al_cons(P250, Z11).

%% Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
% local
% -spec fp_inv(field()) -> field().
fp_inv(Z) ->
    Chain = fp_chain250(Z),
    fp_mul(fp_squares(al_car(Chain), 5), al_cdr(Chain)).

%% Advance the RFC 7748 Montgomery ladder in projective coordinates.
%% The ladder uses fixed-width field operations and masked swaps on every scalar bit.
% local
% -spec x25519_ladder(string(), field(), integer(), field(), field(), field(), field(), integer()) -> string().
x25519_ladder(Scalar, U, I, X2, Z2, X3, Z3, Swap) ->
    case (I < 0) of
        true ->
            X = fp_select(X2, X3, Swap),
            Z = fp_select(Z2, Z3, Swap),
            fp_to_bytes(fp_mul(X, fp_inv(Z)));
        false ->
            Bit = scalar_bit(Scalar, I),
            S = (Swap bxor Bit),
            Nx2 = fp_select(X2, X3, S),
            Nz2 = fp_select(Z2, Z3, S),
            Nx3 = fp_select(X3, X2, S),
            Nz3 = fp_select(Z3, Z2, S),
            A = fp_add(Nx2, Nz2),
            Aa = fp_square(A),
            B = fp_sub(Nx2, Nz2),
            Bb = fp_square(B),
            E = fp_sub(Aa, Bb),
            C = fp_add(Nx3, Nz3),
            D = fp_sub(Nx3, Nz3),
            Da = fp_mul(D, A),
            Cb = fp_mul(C, B),
            Sum = fp_add(Da, Cb),
            Diff = fp_sub(Da, Cb),
            x25519_ladder(
                Scalar,
                U,
                al_wrap((I - 1)),
                fp_mul(Aa, Bb),
                fp_mul(E, fp_add(Aa, fp_scale(E, 121665))),
                fp_square(Sum),
                fp_mul(U, fp_square(Diff)),
                Bit
            )
    end.

%% Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
% -spec x25519_scalarmult(string(), string()) -> string().
x25519_scalarmult(K, U) ->
    case ((not (al_len(K) =:= 32)) orelse (not (al_len(U) =:= 32))) of
        true -> error("X25519 requires 32-byte inputs");
        false ->
            Coord = fp_load(U),
            x25519_ladder(x25519_clamp_scalar(K), Coord, 254, fp_small(1), fp_small(0), Coord, fp_small(1), 0)
    end.

%% X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the fixed-base
%% comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
% -spec x25519_base(string()) -> string().
x25519_base(K) ->
    case (not (al_len(K) =:= 32)) of
        true -> error("X25519 requires 32-byte inputs");
        false ->
            Pt = ed_scalarmult_base(x25519_clamp_scalar(K)),
            Y = al_nth(1, Pt),
            Z = al_nth(2, Pt),
            fp_to_bytes(fp_mul(fp_add(Z, Y), fp_inv(fp_sub(Z, Y))))
    end.

%% Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers.
% @macro
chacha20_unrolled_xor64(Key, Ctr, Nonce, Data, Off) ->
    Xsym = fun(I) -> al_sym(("x" ++ al_str(I))) end,
    Rot32 = fun(V, L, R) -> [fxand, [fxor, [fxshl, V, L], [fxshr, V, R]], 4294967295] end,
    QrStep = fun(A, B, D, L_1, R_1, Acc) -> [[D, Rot32(D, L_1, R_1)] | [[D, [fxxor, D, A]] | al_cons([A, [fxand, ['fx+', A, B], 4294967295]], Acc)]] end,
    Qr = fun(Ia, Ib, Ic, Id, Acc_1) -> A_1 = Xsym(Ia),
        B_1 = Xsym(Ib),
        C = Xsym(Ic),
        D_1 = Xsym(Id),
        QrStep(C, D_1, B_1, 7, 25, QrStep(A_1, B_1, D_1, 8, 24, QrStep(C, D_1, B_1, 12, 20, QrStep(A_1, B_1, D_1, 16, 16, Acc_1)))) end,
    Dr = fun(Acc_2) -> Qr(3, 4, 9, 14, Qr(2, 7, 8, 13, Qr(1, 6, 11, 12, Qr(0, 5, 10, 15, Qr(3, 7, 11, 15, Qr(2, 6, 10, 14, Qr(1, 5, 9, 13, Qr(0, 4, 8, 12, Acc_2)))))))) end,
    Rounds = fun(Self, N, Acc_3) -> case (N =< 0) of
            true -> Acc_3;
            false -> Self(Self, (N - 1), Dr(Acc_3))
        end end,
    InitBnds = [
        [k0, ['bytes-u32-at', Key, 0]],
        [k1, ['bytes-u32-at', Key, 4]],
        [k2, ['bytes-u32-at', Key, 8]],
        [k3, ['bytes-u32-at', Key, 12]],
        [k4, ['bytes-u32-at', Key, 16]],
        [k5, ['bytes-u32-at', Key, 20]],
        [k6, ['bytes-u32-at', Key, 24]],
        [k7, ['bytes-u32-at', Key, 28]],
        [n0, ['bytes-u32-at', Nonce, 0]],
        [n1, ['bytes-u32-at', Nonce, 4]],
        [n2, ['bytes-u32-at', Nonce, 8]],
        [x0, 1634760805],
        [x1, 857760878],
        [x2, 2036477234],
        [x3, 1797285236],
        [x4, k0],
        [x5, k1],
        [x6, k2],
        [x7, k3],
        [x8, k4],
        [x9, k5],
        [x10, k6],
        [x11, k7],
        [x12, Ctr],
        [x13, n0],
        [x14, n1],
        [x15, n2]
    ],
    Inits = [1634760805, 857760878, 2036477234, 1797285236, k0, k1, k2, k3, k4, k5, k6, k7, Ctr, n0, n1, n2],
    OutWords = fun(Self_1, I_1, Ys, Acc_4) -> case (Ys =:= nil orelse Ys =:= []) of
            true -> al_cons(cat, lists:reverse(Acc_4));
            false ->
                Pos = case (I_1 == 0) of
                    true -> Off;
                    false -> ['fx+', Off, (I_1 * 4)]
                end,
                Self_1(Self_1, (I_1 + 1), al_cdr(Ys), al_cons(['bytes-u32', [fxxor, ['fx+', Xsym(I_1), al_car(Ys)], ['bytes-u32-at', Data, Pos]]], Acc_4))
        end end,
    AllBnds = lists:reverse(Rounds(Rounds, 10, lists:reverse(InitBnds))),
    ['let*', AllBnds, OutWords(OutWords, 0, Inits, nil)].

%% XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
%% are unrolled at compile time into flat locals so the state stays in registers/frame.
% local
% -spec chacha20_xor64(string(), integer(), string(), string(), integer()) -> string().
chacha20_xor64(Key, Ctr, Nonce, Data, Off) ->
    chacha20_unrolled_xor64(Key, Ctr, Nonce, Data, Off).

%% Produce a block after the caller has checked key, nonce and counter bounds.
% local
% -spec chacha20_block_core(string(), integer(), string()) -> string().
chacha20_block_core(Key, Counter, Nonce) ->
    chacha20_xor64(Key, Counter, Nonce, zero_bytes(64), 0).

%% Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
% local
% -spec chacha20_inputs_ok(string(), integer(), string(), integer()) -> boolean().
chacha20_inputs_ok(Key, Ctr, Nonce, N) ->
    ((al_len(Key) =:= 32) andalso
        (al_len(Nonce) =:= 12) andalso
        (Ctr >= 0) andalso
        (Ctr =< 4294967295) andalso
        (N =< ((4294967296 - Ctr) * 64))).

%% Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
% -spec chacha20_block(string(), integer(), string()) -> string().
chacha20_block(Key, Counter, Nonce) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, 64)) of
        true -> chacha20_block_core(Key, Counter, Nonce);
        false -> error("Invalid ChaCha20 key, nonce or counter")
    end.

%% Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
%% Only a final partial block slices its input and keystream.
% local
% -spec chacha20_stream(string(), integer(), string(), string(), integer(), integer(), list(string())) -> string().
chacha20_stream(Key, Ctr, Nonce, Data, Off, End, Acc) ->
    Rem = al_wrap((End - Off)),
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (Rem >= 64) of
            true -> chacha20_stream(
                Key,
                al_wrap((Ctr + 1)),
                Nonce,
                Data,
                al_wrap((Off + 64)),
                End,
                al_cons(chacha20_xor64(Key, Ctr, Nonce, Data, Off), Acc)
            );
            false -> bytes_concat(lists:reverse(al_cons(bytes_xor(al_sub(Data, Off, End), al_sub(chacha20_block_core(Key, Ctr, Nonce), 0, Rem)), Acc)))
        end
    end.

%% Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
% -spec chacha20_encrypt(string(), integer(), string(), string()) -> string().
chacha20_encrypt(Key, Counter, Nonce, Plaintext) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, al_len(Plaintext))) of
        true -> chacha20_stream(Key, Counter, Nonce, Plaintext, 0, al_len(Plaintext), nil);
        false -> error("Invalid ChaCha20 key, nonce or counter range")
    end.

%% Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
% local
% -spec poly1305_finish(string(), integer(), integer(), integer(), integer(), integer()) -> string().
poly1305_finish(Key, H0, H1, H2, H3, H4) ->
    Mask = 67108863,
    H2_1 = al_wrap((H2 + (H1 bsr 26))),
    H1_1 = (H1 band Mask),
    H3_1 = al_wrap((H3 + (H2_1 bsr 26))),
    H2_2 = (H2_1 band Mask),
    H4_1 = al_wrap((H4 + (H3_1 bsr 26))),
    H3_2 = (H3_1 band Mask),
    H0_1 = al_wrap((H0 + al_wrap(((H4_1 bsr 26) * 5)))),
    H4_2 = (H4_1 band Mask),
    H1_2 = al_wrap((H1_1 + (H0_1 bsr 26))),
    H0_2 = (H0_1 band Mask),
    G0 = al_wrap((H0_2 + 5)),
    G1 = al_wrap((H1_2 + (G0 bsr 26))),
    G2 = al_wrap((H2_2 + (G1 bsr 26))),
    G3 = al_wrap((H3_2 + (G2 bsr 26))),
    G4 = al_wrap((al_wrap((H4_2 + (G3 bsr 26))) - 67108864)),
    Keep = (G4 bsr 26),
    Reduce = (Keep bxor -1),
    H0_3 = ((H0_2 band Keep) bor ((G0 band Mask) band Reduce)),
    H1_3 = ((H1_2 band Keep) bor ((G1 band Mask) band Reduce)),
    H2_3 = ((H2_2 band Keep) bor ((G2 band Mask) band Reduce)),
    H3_3 = ((H3_2 band Keep) bor ((G3 band Mask) band Reduce)),
    H4_3 = ((H4_2 band Keep) bor (G4 band Reduce)),
    F0 = al_wrap((u32((H0_3 bor al_wrap((H1_3 bsl 26)))) + bytes_u32_at(Key, 16))),
    F1 = al_wrap((al_wrap((u32(((H1_3 bsr 6) bor al_wrap((H2_3 bsl 20)))) + bytes_u32_at(Key, 20))) + (F0 bsr 32))),
    F2 = al_wrap((al_wrap((u32(((H2_3 bsr 12) bor al_wrap((H3_3 bsl 14)))) + bytes_u32_at(Key, 24))) + (F1 bsr 32))),
    F3 = al_wrap((al_wrap((u32(((H3_3 bsr 18) bor al_wrap((H4_3 bsl 8)))) + bytes_u32_at(Key, 28))) + (F2 bsr 32))),
    (bytes_u32(F0) ++ bytes_u32(F1) ++ bytes_u32(F2) ++ bytes_u32(F3)).

%% Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
%% then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
%% terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
% local
% -spec poly1305_loop(string(), string(), integer(), integer(), list({string(), integer()}), boolean(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
poly1305_loop(Key, Msg, I, N, Segs, Padded, R0, R1, R2, R3, R4, H0, H1, H2, H3, H4) ->
    Remaining = al_wrap((N - I)),
    case (Remaining > 0) of
        true -> Mask = 67108863,
        Full = case Padded of
            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
            _ ->
                (Remaining >= 16)
        end,
        Block = case (Remaining >= 16) of
            true -> Msg;
            false -> case al_truthy(Padded) of
                true -> (al_sub(Msg, I, N) ++ zero_bytes(16));
                false -> (al_sub(Msg, I, N) ++ bytes_u64(1) ++ bytes_u64(0))
            end
        end,
        Off = case (Remaining >= 16) of
            true -> I;
            false -> 0
        end,
        Hibit = case al_truthy(Full) of
            true -> 16777216;
            false -> 0
        end,
        H0_1 = al_wrap((H0 + (bytes_u32_at(Block, Off) band Mask))),
        H1_1 = al_wrap((H1 + ((bytes_u32_at(Block, al_wrap((Off + 3))) bsr 2) band Mask))),
        H2_1 = al_wrap((H2 + ((bytes_u32_at(Block, al_wrap((Off + 6))) bsr 4) band Mask))),
        H3_1 = al_wrap((H3 + ((bytes_u32_at(Block, al_wrap((Off + 9))) bsr 6) band Mask))),
        H4_1 = al_wrap((H4 + al_wrap(((bytes_u32_at(Block, al_wrap((Off + 12))) bsr 8) + Hibit)))),
        S1 = al_wrap((R1 * 5)),
        S2 = al_wrap((R2 * 5)),
        S3 = al_wrap((R3 * 5)),
        S4 = al_wrap((R4 * 5)),
        D0 = al_wrap((al_wrap((al_wrap((H0_1 * R0)) + al_wrap((H1_1 * S4)))) + al_wrap((al_wrap((H2_1 * S3)) + al_wrap((al_wrap((H3_1 * S2)) + al_wrap((H4_1 * S1)))))))),
        D1 = al_wrap((al_wrap((al_wrap((H0_1 * R1)) + al_wrap((H1_1 * R0)))) + al_wrap((al_wrap((H2_1 * S4)) + al_wrap((al_wrap((H3_1 * S3)) + al_wrap((H4_1 * S2)))))))),
        D2 = al_wrap((al_wrap((al_wrap((H0_1 * R2)) + al_wrap((H1_1 * R1)))) + al_wrap((al_wrap((H2_1 * R0)) + al_wrap((al_wrap((H3_1 * S4)) + al_wrap((H4_1 * S3)))))))),
        D3 = al_wrap((al_wrap((al_wrap((H0_1 * R3)) + al_wrap((H1_1 * R2)))) + al_wrap((al_wrap((H2_1 * R1)) + al_wrap((al_wrap((H3_1 * R0)) + al_wrap((H4_1 * S4)))))))),
        D4 = al_wrap((al_wrap((al_wrap((H0_1 * R4)) + al_wrap((H1_1 * R3)))) + al_wrap((al_wrap((H2_1 * R2)) + al_wrap((al_wrap((H3_1 * R1)) + al_wrap((H4_1 * R0)))))))),
        D1_1 = al_wrap((D1 + (D0 bsr 26))),
        D2_1 = al_wrap((D2 + (D1_1 bsr 26))),
        D3_1 = al_wrap((D3 + (D2_1 bsr 26))),
        D4_1 = al_wrap((D4 + (D3_1 bsr 26))),
        A0 = al_wrap(((D0 band Mask) + al_wrap(((D4_1 bsr 26) * 5)))),
        poly1305_loop(
            Key,
            Msg,
            al_wrap((I + 16)),
            N,
            Segs,
            Padded,
            R0,
            R1,
            R2,
            R3,
            R4,
            (A0 band Mask),
            al_wrap(((D1_1 band Mask) + (A0 bsr 26))),
            (D2_1 band Mask),
            (D3_1 band Mask),
            (D4_1 band Mask)
        );
        false -> case (Segs =:= nil orelse Segs =:= []) of
            true -> poly1305_finish(Key, H0, H1, H2, H3, H4);
            false -> Seg = al_car(Segs),
            poly1305_loop(
                Key,
                al_car(Seg),
                0,
                al_cdr(Seg),
                al_cdr(Segs),
                Padded,
                R0,
                R1,
                R2,
                R3,
                R4,
                H0,
                H1,
                H2,
                H3,
                H4
            )
        end
    end.

%% Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
% local
% -spec poly1305_run(string(), string(), integer(), list({string(), integer()}), boolean()) -> string().
poly1305_run(Key, Msg, N, Segs, Padded) ->
    poly1305_loop(
        Key,
        Msg,
        0,
        N,
        Segs,
        Padded,
        (bytes_u32_at(Key, 0) band 67108863),
        ((bytes_u32_at(Key, 3) bsr 2) band 67108611),
        ((bytes_u32_at(Key, 6) bsr 4) band 67092735),
        ((bytes_u32_at(Key, 9) bsr 6) band 66076671),
        ((bytes_u32_at(Key, 12) bsr 8) band 1048575),
        0,
        0,
        0,
        0,
        0
    ).

%% Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
% -spec poly1305_mac(string(), string()) -> string().
poly1305_mac(Key, Msg) ->
    case (not (al_len(Key) =:= 32)) of
        true -> error("Poly1305 requires a 32-byte key");
        false -> poly1305_run(Key, Msg, al_len(Msg), nil, nil)
    end.

%% RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
%% in place instead of first concatenating the whole construction.
% local
% -spec aead_tag(string(), string(), string(), integer()) -> string().
aead_tag(PolyKey, Aad, Ct, CtLen) ->
    poly1305_run(
        PolyKey,
        Aad,
        al_len(Aad),
        [al_cons(Ct, CtLen), al_cons((bytes_u64(al_len(Aad)) ++ bytes_u64(CtLen)), 16)],
        true
    ).

%% AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
% -spec aead_encrypt(string(), string(), string(), string()) -> string().
aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
    Ct = chacha20_encrypt(Key, 1, Nonce, Plaintext),
    (Ct ++ aead_tag(PolyKey, Aad, Ct, al_len(Ct))).

%% AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
%% time over the ciphertext prefix in place, before any plaintext is produced.
% -spec aead_decrypt(string(), string(), string(), string()) -> string() | nil.
aead_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(chacha20_inputs_ok(Key, 1, Nonce, al_wrap((Total - 16)))))) of
        true -> nil;
        false ->
            CtLen = al_wrap((Total - 16)),
            PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
            Expected = aead_tag(PolyKey, Aad, CiphertextTag, CtLen),
            case al_truthy(bytes_ct_eq(al_sub(CiphertextTag, CtLen, Total), Expected)) of
                true -> chacha20_stream(Key, 1, Nonce, CiphertextTag, 0, CtLen, nil);
                false -> nil
            end
    end.

%% Concatenate 16 byte values into one S-box row.
% local
% -spec bytes16(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
bytes16(A, B, C, D, E, F, G, H, I, J, K, L, M, N, O, P) ->
    (bytes_byte(A) ++ bytes_byte(B) ++ bytes_byte(C) ++ bytes_byte(D) ++ bytes_byte(E) ++ bytes_byte(F) ++ bytes_byte(G) ++ bytes_byte(H) ++ bytes_byte(I) ++ bytes_byte(J) ++ bytes_byte(K) ++ bytes_byte(L) ++ bytes_byte(M) ++ bytes_byte(N) ++ bytes_byte(O) ++ bytes_byte(P)).

%% FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
% local
% -spec aes_sbox() -> string().
aes_sbox() ->
    bytes_concat(
        [
            bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
            bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
            bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
            bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
            bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
            bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
            bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
            bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
            bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
            bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
            bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
            bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
            bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
            bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
            bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
            bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
        ]
    ).

%% GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
% local
% -spec aes_xtime(integer()) -> integer().
aes_xtime(A) ->
    ((al_wrap((A bsl 1)) band 255) bxor (27 band al_wrap((0 - (A bsr 7))))).

%% S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table.
% local
% -spec aes_sub_shift(string(), integer(), integer(), integer(), integer()) -> integer().
aes_sub_shift(Sbox, A, B, C, D) ->
    ((al_at(Sbox, (A band 255)) bor al_wrap((al_at(Sbox, ((B bsr 8) band 255)) bsl 8))) bor (al_wrap((al_at(Sbox, ((C bsr 16) band 255)) bsl 16)) bor al_wrap((al_at(Sbox, (D bsr 24)) bsl 24)))).

%% MixColumns of one little-endian packed column u, then AddRoundKey rk.
% local
% -spec aes_mix_column(integer(), integer()) -> integer().
aes_mix_column(U, Rk) ->
    R1 = (((U bsr 8) bor al_wrap((U bsl 24))) band 4294967295),
    T0 = (U bxor R1),
    Xt = (al_wrap(((T0 band 2139062143) bsl 1)) bxor al_wrap((((T0 bsr 7) band 16843009) * 27))),
    R2 = (((T0 bsr 16) bor al_wrap((T0 bsl 16))) band 4294967295),
    ((Xt bxor R1) bxor (R2 bxor Rk)).

%% FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
%% one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
% local
% -spec aes128_expand(string(), integer(), integer(), integer(), integer(), integer(), integer(), list(integer())) -> list(integer()).
aes128_expand(Sbox, I, Rcon, W0, W1, W2, W3, Acc) ->
    case (I =:= 44) of
        true -> lists:reverse(Acc);
        false ->
            Word0 = ((I band 3) =:= 0),
            Rot = ((W3 bsr 8) bor al_wrap(((W3 band 255) bsl 24))),
            W = case al_truthy(Word0) of
                true -> ((W0 bxor Rcon) bxor aes_sub_shift(Sbox, Rot, Rot, Rot, Rot));
                false -> (W0 bxor W3)
            end,
            aes128_expand(
                Sbox,
                al_wrap((I + 1)),
                case al_truthy(Word0) of
                    true -> aes_xtime(Rcon);
                    false -> Rcon
                end,
                W1,
                W2,
                W3,
                W,
                al_cons(W, Acc)
            )
    end.

%% Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector.
% local
% -spec aes128_key_schedule(string(), string()) -> aeskeys().
aes128_key_schedule(Sbox, Key) ->
    K0 = bytes_u32_at(Key, 0),
    K1 = bytes_u32_at(Key, 4),
    K2 = bytes_u32_at(Key, 8),
    K3 = bytes_u32_at(Key, 12),
    Ks = al_vec(aes128_expand(Sbox, 4, 1, K0, K1, K2, K3, [K3, K2, K1, K0])),
    Ks.

%% Emit 10-round unrolled AES-128 encryption and XOR with data[off..off+16) in flat let* locals.
% @macro
aes128_unrolled_xor(Sbox, Ks, W0, W1, W2, W3, Data, Off) ->
    AddRound = fun(R, Acc) -> Base = (R * 4),
        [[s3, t3] | [[s2, t2] | [[s1, t1] | [[s0, t0] | [[t3, ['aes-mix-column', ['aes-sub-shift', Sbox, s3, s0, s1, s2], ['i64-vec-ref', Ks, (Base + 3)]]] | [[t2, ['aes-mix-column', ['aes-sub-shift', Sbox, s2, s3, s0, s1], ['i64-vec-ref', Ks, (Base + 2)]]] | [[t1, ['aes-mix-column', ['aes-sub-shift', Sbox, s1, s2, s3, s0], ['i64-vec-ref', Ks, (Base + 1)]]] | al_cons([t0, ['aes-mix-column', ['aes-sub-shift', Sbox, s0, s1, s2, s3], ['i64-vec-ref', Ks, Base]]], Acc)]]]]]]] end,
    Rounds = fun(Self, R_1, Acc_1) -> case (R_1 >= 10) of
            true -> Acc_1;
            false -> Self(Self, (R_1 + 1), AddRound(R_1, Acc_1))
        end end,
    Init = [
        [s3, [fxxor, W3, ['i64-vec-ref', Ks, 3]]],
        [s2, [fxxor, W2, ['i64-vec-ref', Ks, 2]]],
        [s1, [fxxor, W1, ['i64-vec-ref', Ks, 1]]],
        [s0, [fxxor, W0, ['i64-vec-ref', Ks, 0]]]
    ],
    FinalWord = fun(A, B, C, D, Ki, ByteOff) -> Pos = case (ByteOff == 0) of
            true -> Off;
            false -> ['fx+', Off, ByteOff]
        end,
        [
            'bytes-u32',
            [
                fxxor,
                [fxxor, ['aes-sub-shift', Sbox, A, B, C, D], ['i64-vec-ref', Ks, Ki]],
                ['bytes-u32-at', Data, Pos]
            ]
        ] end,
    [
        'let*',
        lists:reverse(Rounds(Rounds, 1, Init)),
        [
            cat,
            FinalWord(s0, s1, s2, s3, 40, 0),
            FinalWord(s1, s2, s3, s0, 41, 4),
            FinalWord(s2, s3, s0, s1, 42, 8),
            FinalWord(s3, s0, s1, s2, 43, 12)
        ]
    ].

%% Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
%% All ten rounds are unrolled at compile time into flat locals so state stays in registers.
% local
% -spec aes_xor_block(string(), aeskeys(), integer(), integer(), integer(), integer(), string(), integer()) -> string().
aes_xor_block(Sbox, Ks, W0, W1, W2, W3, Data, Off) ->
    aes128_unrolled_xor(Sbox, Ks, W0, W1, W2, W3, Data, Off).

%% Encrypt one 16-byte block.
% local
% -spec aes128_block(string(), aeskeys(), string()) -> string().
aes128_block(Sbox, Ks, Input) ->
    aes_xor_block(
        Sbox,
        Ks,
        bytes_u32_at(Input, 0),
        bytes_u32_at(Input, 4),
        bytes_u32_at(Input, 8),
        bytes_u32_at(Input, 12),
        zero_bytes(16),
        0
    ).

%% Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes.
% local
% -spec bswap32(integer()) -> integer().
bswap32(V) ->
    ((al_wrap(((V band 255) bsl 24)) bor al_wrap(((V band 65280) bsl 8))) bor (((V bsr 8) band 65280) bor (V bsr 24))).

%% XOR two 16-byte blocks in four 32-bit lanes.
% local
% -spec block16_xor(string(), string()) -> string().
block16_xor(A, B) ->
    (bytes_u32((bytes_u32_at(A, 0) bxor bytes_u32_at(B, 0))) ++ bytes_u32((bytes_u32_at(A, 4) bxor bytes_u32_at(B, 4))) ++ bytes_u32((bytes_u32_at(A, 8) bxor bytes_u32_at(B, 8))) ++ bytes_u32((bytes_u32_at(A, 12) bxor bytes_u32_at(B, 12)))).

%% Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free.
% local
% -spec clmul_32x16(integer(), integer(), integer(), integer()) -> integer().
clmul_32x16(Xa, Xb, Xc, Y) ->
    Ya = (Y band 37449),
    Yb = (Y band 9362),
    Yc = (Y band 18724),
    (((((al_wrap((Xa * Ya)) bxor al_wrap((Xb * Yc))) bxor al_wrap((Xc * Yb))) band 40210710958665) bor (((al_wrap((Xa * Yb)) bxor al_wrap((Xb * Ya))) bxor al_wrap((Xc * Yc))) band 80421421917330)) bor (((al_wrap((Xa * Yc)) bxor al_wrap((Xb * Yb))) bxor al_wrap((Xc * Ya))) band 160842843834660)).

%% Right shift of a 128-bit value by s, for the word whose next higher word is hi.
% local
% -spec shr128_word(integer(), integer(), integer()) -> integer().
shr128_word(Hi, Lo, S) ->
    (((Lo bsr (S band 63)) bor al_wrap((Hi bsl (al_wrap((32 - S)) band 63)))) band 4294967295).

%% Emit branch-free Karatsuba GF(2^128) multiplication of (y xor block) * h into z0..z3, then evaluate body.
% @macro
ghash_karatsuba_step(Data, Off, Y0, Y1, Y2, Y3, H0, H1, H2, H3, Body) ->
    Psym = fun(Pfx, Name) -> al_sym((Pfx ++ Name)) end,
    Clmul32 = fun(Pfx_1, XExpr, YExpr, Out0, Out1, Acc) -> Vx = Psym(Pfx_1, "_x"),
        Vy = Psym(Pfx_1, "_y"),
        Xa = Psym(Pfx_1, "_xa"),
        Xb = Psym(Pfx_1, "_xb"),
        Xc = Psym(Pfx_1, "_xc"),
        Rl = Psym(Pfx_1, "_rl"),
        Rh = Psym(Pfx_1, "_rh"),
        [[Out1, [fxxor, [fxshr, Rh, 16], [fxshr, Rl, 32]]] | [[Out0, [fxand, [fxxor, Rl, [fxshl, Rh, 16]], 4294967295]] | [[Rh, ['clmul-32x16', Xa, Xb, Xc, [fxshr, Vy, 16]]] | [[Rl, ['clmul-32x16', Xa, Xb, Xc, [fxand, Vy, 65535]]] | [[Xc, [fxand, Vx, 613566756]] | [[Xb, [fxand, Vx, 2454267026]] | [[Xa, [fxand, Vx, 1227133513]] | [[Vy, YExpr] | al_cons([Vx, XExpr], Acc)]]]]]]]] end,
    Clmul64 = fun(Pfx_2, U1E, U0E, V1E, V0E, Acc_1) -> U1 = Psym(Pfx_2, "_u1"),
        U0 = Psym(Pfx_2, "_u0"),
        V1 = Psym(Pfx_2, "_v1"),
        V0 = Psym(Pfx_2, "_v0"),
        L0 = Psym(Pfx_2, "_l0"),
        L1 = Psym(Pfx_2, "_l1"),
        Hh0 = Psym(Pfx_2, "_h0"),
        Hh1 = Psym(Pfx_2, "_h1"),
        M0 = Psym(Pfx_2, "_m0"),
        M1 = Psym(Pfx_2, "_m1"),
        Acc0 = [[V0, V0E] | [[V1, V1E] | [[U0, U0E] | al_cons([U1, U1E], Acc_1)]]],
        Acc1 = Clmul32((Pfx_2 ++ "_l"), U0, V0, L0, L1, Acc0),
        Acc2 = Clmul32((Pfx_2 ++ "_h"), U1, V1, Hh0, Hh1, Acc1),
        Acc3 = Clmul32((Pfx_2 ++ "_m"), [fxxor, U0, U1], [fxxor, V0, V1], M0, M1, Acc2),
        [[Psym(Pfx_2, "0"), L0] | [[Psym(Pfx_2, "1"), [fxxor, L1, [fxxor, M0, [fxxor, L0, Hh0]]]] | [[Psym(Pfx_2, "2"), [fxxor, Hh0, [fxxor, M1, [fxxor, L1, Hh1]]]] | al_cons([Psym(Pfx_2, "3"), Hh1], Acc3)]]] end,
    Init = [
        [a3, [fxxor, Y3, [bswap32, ['bytes-u32-at', Data, ['fx+', Off, 12]]]]],
        [a2, [fxxor, Y2, [bswap32, ['bytes-u32-at', Data, ['fx+', Off, 8]]]]],
        [a1, [fxxor, Y1, [bswap32, ['bytes-u32-at', Data, ['fx+', Off, 4]]]]],
        [a0, [fxxor, Y0, [bswap32, ['bytes-u32-at', Data, Off]]]]
    ],
    AfterMuls = Clmul64("pm", [fxxor, a0, a2], [fxxor, a1, a3], [fxxor, H0, H2], [fxxor, H1, H3], Clmul64("ph", a0, a1, H0, H1, Clmul64("pl", a2, a3, H2, H3, Init))),
    ShrMix = fun(Hi, Lo) -> [
            fxxor,
            [fxxor, Lo, ['shr128-word', Hi, Lo, 1]],
            [fxxor, ['shr128-word', Hi, Lo, 2], ['shr128-word', Hi, Lo, 7]]
        ] end,
    ReduceBnds = [
        [p2, [fxxor, pl2, [fxxor, pm0, [fxxor, pl0, ph0]]]],
        [p3, [fxxor, pl3, [fxxor, pm1, [fxxor, pl1, ph1]]]],
        [p4, [fxxor, ph0, [fxxor, pm2, [fxxor, pl2, ph2]]]],
        [p5, [fxxor, ph1, [fxxor, pm3, [fxxor, pl3, ph3]]]],
        [d0, [fxand, [fxshl, pl0, 1], 4294967295]],
        [d1, [fxand, [fxor, [fxshl, pl1, 1], [fxshr, pl0, 31]], 4294967295]],
        [d2, [fxand, [fxor, [fxshl, p2, 1], [fxshr, pl1, 31]], 4294967295]],
        [d3, [fxand, [fxor, [fxshl, p3, 1], [fxshr, p2, 31]], 4294967295]],
        [e3, [fxand, [fxxor, [fxxor, [fxshl, d0, 31], [fxshl, d0, 30]], [fxshl, d0, 25]], 4294967295]],
        [f0, [fxxor, [fxxor, e3, [fxshr, e3, 1]], [fxxor, [fxshr, e3, 2], [fxshr, e3, 7]]]],
        [
            z0,
            [
                fxxor,
                [fxxor, [fxand, [fxor, [fxshl, ph3, 1], [fxshr, ph2, 31]], 4294967295], f0],
                [fxxor, [fxxor, d3, [fxshr, d3, 1]], [fxxor, [fxshr, d3, 2], [fxshr, d3, 7]]]
            ]
        ],
        [z1, [fxxor, [fxand, [fxor, [fxshl, ph2, 1], [fxshr, p5, 31]], 4294967295], ShrMix(d3, d2)]],
        [z2, [fxxor, [fxand, [fxor, [fxshl, p5, 1], [fxshr, p4, 31]], 4294967295], ShrMix(d2, d1)]],
        [z3, [fxxor, [fxand, [fxor, [fxshl, p4, 1], [fxshr, p3, 31]], 4294967295], ShrMix(d1, d0)]]
    ],
    ['let*', (lists:reverse(AfterMuls) ++ ReduceBnds), Body].

%% Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
%% h0..h3, using branch-free table-free Karatsuba carry-less multiplication unrolled at compile time.
% local
% -spec ghash_loop(string(), integer(), integer(), list({string(), integer()}), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
ghash_loop(Data, Off, End, Segs, H0, H1, H2, H3, Y0, Y1, Y2, Y3) ->
    Rem = al_wrap((End - Off)),
    case (Rem >= 16) of
        true -> ghash_karatsuba_step(
            Data,
            Off,
            Y0,
            Y1,
            Y2,
            Y3,
            H0,
            H1,
            H2,
            H3,
            ghash_loop(Data, al_wrap((Off + 16)), End, Segs, H0, H1, H2, H3, z0, z1, z2, z3)
        );
        false -> case (Rem > 0) of
            true -> ghash_loop(
                (al_sub(Data, Off, End) ++ zero_bytes(al_wrap((16 - Rem)))),
                0,
                16,
                Segs,
                H0,
                H1,
                H2,
                H3,
                Y0,
                Y1,
                Y2,
                Y3
            );
            false -> case (Segs =:= nil orelse Segs =:= []) of
                true -> (bytes_u32(bswap32(Y0)) ++ bytes_u32(bswap32(Y1)) ++ bytes_u32(bswap32(Y2)) ++ bytes_u32(bswap32(Y3)));
                false -> Seg = al_car(Segs),
                ghash_loop(al_car(Seg), 0, al_cdr(Seg), al_cdr(Segs), H0, H1, H2, H3, Y0, Y1, Y2, Y3)
            end
        end
    end.

%% Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
% local
% -spec ghash_bit_length(integer()) -> string().
ghash_bit_length(N) ->
    (bytes_u32_be((N bsr 29)) ++ bytes_u32_be((al_wrap((N bsl 3)) band 4294967295))).

%% GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths.
% local
% -spec ghash(string(), string(), string(), integer()) -> string().
ghash(H, Aad, Ct, CtLen) ->
    ghash_loop(
        Aad,
        0,
        al_len(Aad),
        [al_cons(Ct, CtLen), al_cons((ghash_bit_length(al_len(Aad)) ++ ghash_bit_length(CtLen)), 16)],
        bswap32(bytes_u32_at(H, 0)),
        bswap32(bytes_u32_at(H, 4)),
        bswap32(bytes_u32_at(H, 8)),
        bswap32(bytes_u32_at(H, 12)),
        0,
        0,
        0,
        0
    ).

%% CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
%% incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
% local
% -spec aes_gcm_ctr(string(), aeskeys(), integer(), integer(), integer(), string(), integer(), integer(), integer(), list(string())) -> string().
aes_gcm_ctr(Sbox, Ks, N0, N1, N2, Data, Off, End, Ctr, Acc) ->
    Rem = al_wrap((End - Off)),
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false -> case (Rem >= 16) of
            true -> aes_gcm_ctr(
                Sbox,
                Ks,
                N0,
                N1,
                N2,
                Data,
                al_wrap((Off + 16)),
                End,
                (al_wrap((Ctr + 1)) band 4294967295),
                al_cons(aes_xor_block(Sbox, Ks, N0, N1, N2, bswap32(Ctr), Data, Off), Acc)
            );
            false -> bytes_concat(
                lists:reverse(al_cons(bytes_xor(
                    al_sub(Data, Off, End),
                    al_sub(aes_xor_block(Sbox, Ks, N0, N1, N2, bswap32(Ctr), zero_bytes(16), 0), 0, Rem)
                ), Acc))
            )
        end
    end.

%% Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
% local
% -spec aes_gcm_tag(string(), aeskeys(), string(), string(), string(), integer()) -> string().
aes_gcm_tag(Sbox, Ks, Nonce, Aad, Ct, CtLen) ->
    block16_xor(
        ghash(aes128_block(Sbox, Ks, zero_bytes(16)), Aad, Ct, CtLen),
        aes128_block(Sbox, Ks, (al_sub(Nonce, 0, 12) ++ bytes_u32_be(1)))
    ).

%% Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
% local
% -spec aes_gcm_inputs_ok(string(), string(), integer()) -> boolean().
aes_gcm_inputs_ok(Key, Nonce, N) ->
    ((al_len(Key) =:= 16) andalso
        (al_len(Nonce) =:= 12) andalso
        (N >= 0) andalso
        (N =< 68719476704)).

%% AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
% -spec aes128_gcm_encrypt(string(), string(), string(), string()) -> string().
aes128_gcm_encrypt(Key, Nonce, Aad, Plaintext) ->
    case (not al_truthy(aes_gcm_inputs_ok(Key, Nonce, al_len(Plaintext)))) of
        true -> error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
        false ->
            Sbox = aes_sbox(),
            Ks = aes128_key_schedule(Sbox, Key),
            Ct = aes_gcm_ctr(
                Sbox,
                Ks,
                bytes_u32_at(Nonce, 0),
                bytes_u32_at(Nonce, 4),
                bytes_u32_at(Nonce, 8),
                Plaintext,
                0,
                al_len(Plaintext),
                2,
                nil
            ),
            (Ct ++ aes_gcm_tag(Sbox, Ks, Nonce, Aad, Ct, al_len(Ct)))
    end.

%% AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
%% constant time over the ciphertext prefix in place, before any plaintext is produced).
% -spec aes128_gcm_decrypt(string(), string(), string(), string()) -> string() | nil.
aes128_gcm_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(aes_gcm_inputs_ok(Key, Nonce, al_wrap((Total - 16)))))) of
        true -> nil;
        false ->
            CtLen = al_wrap((Total - 16)),
            Sbox = aes_sbox(),
            Ks = aes128_key_schedule(Sbox, Key),
            case al_truthy(bytes_ct_eq(
                al_sub(CiphertextTag, CtLen, Total),
                aes_gcm_tag(Sbox, Ks, Nonce, Aad, CiphertextTag, CtLen)
            )) of
                true ->
                    aes_gcm_ctr(
                        Sbox,
                        Ks,
                        bytes_u32_at(Nonce, 0),
                        bytes_u32_at(Nonce, 4),
                        bytes_u32_at(Nonce, 8),
                        CiphertextTag,
                        0,
                        CtLen,
                        2,
                        nil
                    );
                false -> nil
            end
    end.

%% Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
% local
% -spec tls_aead_encrypt(string(), string(), string(), string()) -> string().
tls_aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    case (al_len(Key) =:= 16) of
        true -> aes128_gcm_encrypt(Key, Nonce, Aad, Plaintext);
        false -> aead_encrypt(Key, Nonce, Aad, Plaintext)
    end.

%% Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
% local
% -spec tls_aead_decrypt(string(), string(), string(), string()) -> string() | nil.
tls_aead_decrypt(Key, Nonce, Aad, Ct) ->
    case (al_len(Key) =:= 16) of
        true -> aes128_gcm_decrypt(Key, Nonce, Aad, Ct);
        false -> aead_decrypt(Key, Nonce, Aad, Ct)
    end.

%% HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
% -spec hkdf_extract(string(), string()) -> string().
hkdf_extract(Salt, Ikm) ->
    hkdf_extract_impl(Salt, Ikm).

%% Expand up to 255 SHA-256 blocks as required by RFC 5869.
% -spec hkdf_expand(string(), string(), integer()) -> string().
hkdf_expand(Prk, Info, Length) ->
    hkdf_expand_impl(Prk, Info, Length).

%% Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
% -spec hkdf_expand_label(string(), string(), string(), integer()) -> string().
hkdf_expand_label(Secret, Label, Context, Length) ->
    hkdf_expand_label_impl(Secret, Label, Context, Length).

%% Derive-Secret for TLS 1.3 key schedule.
% -spec derive_secret(string(), string(), string()) -> string().
derive_secret(Secret, Label, Messages) ->
    derive_secret_impl(Secret, Label, Messages).

%% Compute the raw, 64-byte SHA-512 digest.
% -spec sha512(string()) -> string().
sha512(Msg) ->
    sha512_impl(Msg).

%% Compute v^((p-5)/8) using 251 squares and 11 general products.
% local
% -spec ed_pow22523(field()) -> field().
ed_pow22523(V) ->
    fp_mul(fp_squares(al_car(fp_chain250(V)), 2), V).

%% Ed25519 base point in extended coordinates (x, y, z, t).
% local
% -spec ed_b() -> list(field()).
ed_b() ->
    [ed_bx(), ed_by(), fp_small(1), fp_mul(ed_bx(), ed_by())].

%% Ed25519 extended point addition.
% local
% -spec ed_point_add(list(field()), list(field())) -> list(field()).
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
    C = fp_mul(ed_d2(), fp_mul(T1, T2)),
    Zz = fp_mul(Z1, Z2),
    Dd = fp_add(Zz, Zz),
    E = fp_sub(B, A),
    F = fp_sub(Dd, C),
    G = fp_add(Dd, C),
    Hv = fp_add(B, A),
    X3 = fp_mul(E, F),
    Y3 = fp_mul(G, Hv),
    T3 = fp_mul(E, Hv),
    Z3 = fp_mul(F, G),
    [X3, Y3, Z3, T3].

%% Double an extended Edwards point (a = -1) using four squares and four products.
% local
% -spec ed_point_double(list(field())) -> list(field()).
ed_point_double(P) ->
    X = al_nth(0, P),
    Y = al_nth(1, P),
    Z = al_nth(2, P),
    A = fp_square(X),
    B = fp_square(Y),
    Z2 = fp_square(Z),
    C = fp_add(Z2, Z2),
    D = fp_sub(fp_small(0), A),
    E = fp_sub(fp_sub(fp_square(fp_add(X, Y)), A), B),
    G = fp_add(D, B),
    F = fp_sub(G, C),
    H = fp_sub(D, B),
    [fp_mul(E, F), fp_mul(G, H), fp_mul(F, G), fp_mul(E, H)].

%% Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
% local
% -spec ed_table_fill(list(integer()), list(field()), list(field()), integer()) -> list(integer()).
ed_table_fill(Tbl, P, Prev, J) ->
    case (J =:= 16) of
        true -> Tbl;
        false ->
            Cur = case (J =:= 2) of
                true -> ed_point_double(P);
                false -> ed_point_add(Prev, P)
            end,
            Tbl_1 = ed_table_store(Tbl, Cur, al_wrap((J * 40)), 0),
            ed_table_fill(Tbl_1, P, Cur, al_wrap((J + 1)))
    end.

%% Precompute [0]P..[15]P as one 640-limb table for the radix-16 fixed-window multiplication.
% local
% -spec ed_table(list(field())) -> list(integer()).
ed_table(P) ->
    Tbl = ed_table_store(al_vec(lists:duplicate(640, 0)), ed_identity(), 0, 0),
    Tbl_1 = ed_table_store(Tbl, P, 40, 0),
    ed_table_fill(Tbl_1, P, P, 2).

%% Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
% local
% -spec ed_window_loop(string(), list(integer()), boolean(), integer(), list(field())) -> list(field()).
ed_window_loop(Scalar, Tbl, Secret, W, Acc) ->
    case (W < 0) of
        true -> Acc;
        false ->
            D = ((al_at(Scalar, (W bsr 1)) bsr (al_wrap(((W band 1) bsl 2)) band 63)) band 15),
            Acc_1 = ed_point_double(ed_point_double(ed_point_double(ed_point_double(Acc)))),
            ed_window_loop(
                Scalar,
                Tbl,
                Secret,
                al_wrap((W - 1)),
                ed_point_add(Acc_1, ed_table_entry(Tbl, D, Secret))
            )
    end.

%% Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
% local
% -spec ed_scalarmult(string(), list(integer()), boolean()) -> list(field()).
ed_scalarmult(Scalar, Tbl, Secret) ->
    ed_window_loop(Scalar, Tbl, Secret, 63, ed_identity()).

%% Add a comb entry (Niels y+x, y-x, 2dxy with z = 1) to an extended point in seven products. A negative digit
%% swaps y+x with y-x and negates 2dxy under masks, so the sign never selects a branch.
% local
% -spec ed_comb_madd(list(field()), {list(field()), integer()}) -> list(field()).
ed_comb_madd(P, Entry) ->
    N = al_car(Entry),
    Neg = al_cdr(Entry),
    Ypx = al_nth(0, N),
    Ymx = al_nth(1, N),
    T2d = al_nth(2, N),
    Qp = fp_select(Ypx, Ymx, Neg),
    Qm = fp_select(Ymx, Ypx, Neg),
    Qt = fp_select(T2d, fp_sub(fp_small(0), T2d), Neg),
    X1 = al_nth(0, P),
    Y1 = al_nth(1, P),
    Z1 = al_nth(2, P),
    A = fp_mul(fp_sub(Y1, X1), Qm),
    B = fp_mul(fp_add(Y1, X1), Qp),
    C = fp_mul(al_nth(3, P), Qt),
    Dd = fp_add(Z1, Z1),
    E = fp_sub(B, A),
    F = fp_sub(Dd, C),
    G = fp_add(Dd, C),
    H = fp_add(B, A),
    [fp_mul(E, F), fp_mul(G, H), fp_mul(F, G), fp_mul(E, H)].

%% Add the comb entries of digits i, i+2, .. 63 (row i/2 each) to acc.
% local
% -spec ed_comb_loop(list(integer()), integer(), list(field())) -> list(field()).
ed_comb_loop(E, I, Acc) ->
    case (I > 63) of
        true -> Acc;
        false -> ed_comb_loop(E, al_wrap((I + 2)), ed_comb_madd(Acc, ed_comb_entry((I bsr 1), al_at(E, I))))
    end.

%% Fixed-base [s]B for a 32-byte scalar below 2^255 from the precomputed comb: the odd digits, four doublings,
%% then the even digits (64 masked lookups and mixed additions, no secret-dependent branch or index).
% local
% -spec ed_scalarmult_base(string()) -> list(field()).
ed_scalarmult_base(S) ->
    E = ed_comb_digits(S),
    Odd = ed_comb_loop(E, 1, ed_identity()),
    ed_comb_loop(E, 0, ed_point_double(ed_point_double(ed_point_double(ed_point_double(Odd))))).

%% The masked and direct table walks and the fixed-base comb must agree, including the all-ones digit and
%% [L]B = identity.
% local
% -spec ed_window_self_check() -> boolean().
ed_window_self_check() ->
    Tbl = ed_table(ed_b()),
    K = (bytes_u64(-1) ++ bytes_u64(81985529216486895) ++ zero_bytes(15) ++ bytes_byte(15)),
    K2 = (bytes_u64(-1) ++ bytes_u64(-1) ++ bytes_u64(-1) ++ bytes_u64(9223372036854775807)),
    Lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989"),
    Kb = ed_encode_point(ed_scalarmult(K, Tbl, true)),
    ((Kb =:= ed_encode_point(ed_scalarmult(K, Tbl, nil))) andalso
        (Kb =:= ed_encode_point(ed_scalarmult_base(K))) andalso
        (ed_encode_point(ed_scalarmult(K2, Tbl, nil)) =:= ed_encode_point(ed_scalarmult_base(K2))) andalso
        (ed_encode_point(ed_scalarmult(Lb, Tbl, true)) =:= ed_encode_point(ed_identity())) andalso
        (ed_encode_point(ed_scalarmult_base(Lb)) =:= ed_encode_point(ed_identity()))).

%% ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
%% y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
%% or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
% local
% -spec ed_decode_self_check() -> boolean().
ed_decode_self_check() ->
    ((not al_null(ed_decode_point((bytes_byte(3) ++ zero_bytes(31))))) andalso
        al_null(ed_decode_point(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")))).

%% Encode Ed25519 point to 32 bytes.
% local
% -spec ed_encode_point(list(field())) -> string().
ed_encode_point(Pt) ->
    X = al_nth(0, Pt),
    Y = al_nth(1, Pt),
    Z = al_nth(2, Pt),
    Zi = fp_inv(Z),
    Xn = fp_to_bytes(fp_mul(X, Zi)),
    Yn = fp_mul(Y, Zi),
    Enc = fp_to_bytes(Yn),
    case ((al_at(Xn, 0) band 1) =:= 1) of
        true -> (al_sub(Enc, 0, 31) ++ bytes_byte((al_at(Enc, 31) bor 128)));
        false -> Enc
    end.

%% Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
% local
% -spec ed_decode_point(string()) -> a__p().
ed_decode_point(S) ->
    Result_1 = begin
        RawY = (al_sub(S, 0, 31) ++ bytes_byte((al_at(S, 31) band 127))),
        Y = fp_load(RawY),
        XSign = (al_at(S, 31) band 128),
        case (not (RawY =:= fp_to_bytes(Y))) of
            true -> nil;
            false ->
                Y2 = fp_mul(Y, Y),
                Num = fp_sub(Y2, fp_small(1)),
                Den = fp_add(fp_mul(ed_d(), Y2), fp_small(1)),
                V2 = fp_mul(Den, Den),
                V3 = fp_mul(V2, Den),
                V7 = fp_mul(fp_mul(V3, V3), Den),
                X = fp_mul(fp_mul(Num, V3), ed_pow22523(fp_mul(Num, V7))),
                Check = fp_mul(Den, fp_mul(X, X)),
                X_1 = case al_truthy(fp_eq(Check, Num)) of
                    true -> X;
                    false -> case al_truthy(fp_eq(Check, fp_sub(fp_small(0), Num))) of
                        true -> fp_mul(X, ed_sqrt_minus_one());
                        false -> nil
                    end
                end,
                case (X_1 =:= nil orelse X_1 =:= []) of
                    true -> nil;
                    false -> case (al_truthy(fp_eq(X_1, fp_small(0))) andalso (not (XSign == 0))) of
                        true -> nil;
                        false -> X_2 = case (((al_at(fp_to_bytes(X_1), 0) band 1) =:= 0) andalso (not (XSign == 0))) of
                            true -> fp_sub(fp_small(0), X_1);
                            false -> case (((al_at(fp_to_bytes(X_1), 0) band 1) =:= 1) andalso (XSign == 0)) of
                                true -> fp_sub(fp_small(0), X_1);
                                false -> X_1
                            end
                        end,
                        [X_2, Y, fp_small(1), fp_mul(X_2, Y)]
                    end
                end
        end
    end,
    al_assert(al_truthy([field]), "ensures"),
    Result_1.

%% Compute Ed25519 public key from seed with the constant-time base-point multiplication.
% local
% -spec ed25519_pubkey(string()) -> string().
ed25519_pubkey(Seed) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    ed_encode_point(ed_scalarmult_base(A)).

%% Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
% -spec ed25519_sign(string(), string()) -> string().
ed25519_sign(Seed, Msg) ->
    case (not (al_len(Seed) =:= 32)) of
        true -> error("Ed25519 requires a 32-byte seed");
        false -> ed_sign_core(Seed, nil, Msg)
    end.

%% Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
%% (pub given), which saves one of the two secret scalar multiplications per signature. Both use one base-point
%% table and the masked fixed-window lookup, so no table read depends on a key bit.
% local
% -spec ed_sign_core(string(), string() | nil, string()) -> string().
ed_sign_core(Seed, Pub, Msg) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    Prefix = al_cdr(Expanded),
    Pub_1 = case (Pub =:= nil orelse Pub =:= []) of
        true -> ed_encode_point(ed_scalarmult_base(A));
        false -> Pub
    end,
    RHash = sha512((Prefix ++ Msg)),
    RSc = ed_hash_to_scalar(RHash),
    REnc = ed_encode_point(ed_scalarmult_base(RSc)),
    KHash = sha512((REnc ++ Pub_1 ++ Msg)),
    K = ed_hash_to_scalar(KHash),
    Sv = decimal_to_le32(al_str(al_mod((al_int(le32_decimal(RSc)) + (al_int(le32_decimal(K)) * al_int(le32_decimal(A)))), 7237005577332262213973186563042994240857116359379907606001950938285454250989))),
    (REnc ++ Sv).

%% Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
% local
% -spec ed_small_order(list(field())) -> boolean().
ed_small_order(P) ->
    Q = ed_point_double(P),
    Q_1 = ed_point_double(Q),
    Q_2 = ed_point_double(Q_1),
    case al_truthy(fp_eq(al_nth(0, Q_2), fp_small(0))) of
        true ->
            fp_eq(al_nth(1, Q_2), al_nth(2, Q_2));
        false -> nil
    end.

%% Compare two extended points projectively without computing two field inverses.
% local
% -spec ed_point_eq(list(field()), list(field())) -> boolean().
ed_point_eq(A, B) ->
    Az = al_nth(2, A),
    Bz = al_nth(2, B),
    case al_truthy(fp_eq(fp_mul(al_nth(0, A), Bz), fp_mul(al_nth(0, B), Az))) of
        true ->
            fp_eq(fp_mul(al_nth(1, A), Bz), fp_mul(al_nth(1, B), Az));
        false -> nil
    end.

%% Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
% -spec ed25519_verify(string(), string(), string()) -> boolean().
ed25519_verify(Pub, Msg, Sig) ->
    case ((not (al_len(Pub) =:= 32)) orelse (not (al_len(Sig) =:= 64))) of
        true -> nil;
        false ->
            Sv = al_sub(Sig, 32, 64),
            case (al_int(le32_decimal(Sv)) >= 7237005577332262213973186563042994240857116359379907606001950938285454250989) of
                true -> nil;
                false ->
                    RBytes = al_sub(Sig, 0, 32),
                    R = ed_decode_point(RBytes),
                    A = ed_decode_point(Pub),
                    case ((R =:= nil orelse R =:= []) orelse
                        (A =:= nil orelse A =:= []) orelse
                        al_truthy(ed_small_order(R)) orelse
                        al_truthy(ed_small_order(A))) of
                        true -> nil;
                        false ->
                            K = ed_hash_to_scalar(sha512((RBytes ++ Pub ++ Msg))),
                            Sb = ed_scalarmult_base(Sv),
                            Ka = ed_scalarmult(K, ed_table(A), nil),
                            ed_point_eq(Sb, ed_point_add(R, Ka))
                    end
            end
    end.

%% Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
% -spec ecdsa_p256_verify(string(), string(), string()) -> boolean().
ecdsa_p256_verify(PublicKey, Msg, Signature) ->
    ecdsa_p256_verify_impl(PublicKey, Msg, Signature).

%% Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
% -spec ecdsa_p256_public_key(string()) -> string() | nil.
ecdsa_p256_public_key(PrivateKey) ->
    ecdsa_p256_public_key_impl(PrivateKey).

%% Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
%% outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
% -spec ecdsa_p256_sign(string(), string()) -> string() | nil.
ecdsa_p256_sign(PrivateKey, Msg) ->
    ecdsa_p256_sign_impl(PrivateKey, Msg).

%% Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
%% (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
% -spec acr_tls_parse_ec_key(string()) -> {atom(), string()} | nil.
acr_tls_parse_ec_key(Pem) ->
    pem_parse_ec_key(Pem).

%% Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
% -spec rsa_pss_sha256_verify(string(), integer(), string(), string()) -> boolean().
rsa_pss_sha256_verify(Modulus, Exponent, Msg, Signature) ->
    rsa_pss_sha256_verify_impl(Modulus, Exponent, Msg, Signature).

%% Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
% -spec rsa_pkcs1_sha256_verify(string(), integer(), string(), string()) -> boolean().
rsa_pkcs1_sha256_verify(Modulus, Exponent, Msg, Signature) ->
    rsa_pkcs1_sha256_verify_impl(Modulus, Exponent, Msg, Signature).

%% Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
% !caps: !fs-ro
% -spec acr_tls_self_signed_cert() -> {string(), string()}.
acr_tls_self_signed_cert() ->
    Seed = random32(),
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

make_tlsconnmeta(UpdateOwed, Cipher, Alpn, PeerCert, Rbuf, Roff) -> #tlsconnmeta{update_owed = UpdateOwed, cipher = Cipher, alpn = Alpn, peer_cert = PeerCert, rbuf = Rbuf, roff = Roff}.
tlsconnmeta_p(X) -> is_record(X, tlsconnmeta).
tlsconnmeta_update_owed(#tlsconnmeta{update_owed = Val}) -> Val.
tlsconnmeta_with_update_owed(Rec, Val) -> Rec#tlsconnmeta{update_owed = Val}.
tlsconnmeta_cipher(#tlsconnmeta{cipher = Val}) -> Val.
tlsconnmeta_with_cipher(Rec, Val) -> Rec#tlsconnmeta{cipher = Val}.
tlsconnmeta_alpn(#tlsconnmeta{alpn = Val}) -> Val.
tlsconnmeta_with_alpn(Rec, Val) -> Rec#tlsconnmeta{alpn = Val}.
tlsconnmeta_peer_cert(#tlsconnmeta{peer_cert = Val}) -> Val.
tlsconnmeta_with_peer_cert(Rec, Val) -> Rec#tlsconnmeta{peer_cert = Val}.
tlsconnmeta_rbuf(#tlsconnmeta{rbuf = Val}) -> Val.
tlsconnmeta_with_rbuf(Rec, Val) -> Rec#tlsconnmeta{rbuf = Val}.
tlsconnmeta_roff(#tlsconnmeta{roff = Val}) -> Val.
tlsconnmeta_with_roff(Rec, Val) -> Rec#tlsconnmeta{roff = Val}.

make_tlsconnection(Fd, Client, CKey, CIv, SKey, SIv, CSeq, SSeq, CSecret, SSecret, Meta) -> #tlsconnection{fd = Fd, client = Client, c_key = CKey, c_iv = CIv, s_key = SKey, s_iv = SIv, c_seq = CSeq, s_seq = SSeq, c_secret = CSecret, s_secret = SSecret, meta = Meta}.
tlsconnection_p(X) -> is_record(X, tlsconnection).
tlsconnection_fd(#tlsconnection{fd = Val}) -> Val.
tlsconnection_with_fd(Rec, Val) -> Rec#tlsconnection{fd = Val}.
tlsconnection_client(#tlsconnection{client = Val}) -> Val.
tlsconnection_with_client(Rec, Val) -> Rec#tlsconnection{client = Val}.
tlsconnection_c_key(#tlsconnection{c_key = Val}) -> Val.
tlsconnection_with_c_key(Rec, Val) -> Rec#tlsconnection{c_key = Val}.
tlsconnection_c_iv(#tlsconnection{c_iv = Val}) -> Val.
tlsconnection_with_c_iv(Rec, Val) -> Rec#tlsconnection{c_iv = Val}.
tlsconnection_s_key(#tlsconnection{s_key = Val}) -> Val.
tlsconnection_with_s_key(Rec, Val) -> Rec#tlsconnection{s_key = Val}.
tlsconnection_s_iv(#tlsconnection{s_iv = Val}) -> Val.
tlsconnection_with_s_iv(Rec, Val) -> Rec#tlsconnection{s_iv = Val}.
tlsconnection_c_seq(#tlsconnection{c_seq = Val}) -> Val.
tlsconnection_with_c_seq(Rec, Val) -> Rec#tlsconnection{c_seq = Val}.
tlsconnection_s_seq(#tlsconnection{s_seq = Val}) -> Val.
tlsconnection_with_s_seq(Rec, Val) -> Rec#tlsconnection{s_seq = Val}.
tlsconnection_c_secret(#tlsconnection{c_secret = Val}) -> Val.
tlsconnection_with_c_secret(Rec, Val) -> Rec#tlsconnection{c_secret = Val}.
tlsconnection_s_secret(#tlsconnection{s_secret = Val}) -> Val.
tlsconnection_with_s_secret(Rec, Val) -> Rec#tlsconnection{s_secret = Val}.
tlsconnection_meta(#tlsconnection{meta = Val}) -> Val.
tlsconnection_with_meta(Rec, Val) -> Rec#tlsconnection{meta = Val}.

make_tlsservercfg(Chain, Key, KeyKind, Alpn, ClientRoots, RequireClient, CipherPref) -> #tlsservercfg{chain = Chain, key = Key, key_kind = KeyKind, alpn = Alpn, client_roots = ClientRoots, require_client = RequireClient, cipher_pref = CipherPref}.
tlsservercfg_p(X) -> is_record(X, tlsservercfg).
tlsservercfg_chain(#tlsservercfg{chain = Val}) -> Val.
tlsservercfg_with_chain(Rec, Val) -> Rec#tlsservercfg{chain = Val}.
tlsservercfg_key(#tlsservercfg{key = Val}) -> Val.
tlsservercfg_with_key(Rec, Val) -> Rec#tlsservercfg{key = Val}.
tlsservercfg_key_kind(#tlsservercfg{key_kind = Val}) -> Val.
tlsservercfg_with_key_kind(Rec, Val) -> Rec#tlsservercfg{key_kind = Val}.
tlsservercfg_alpn(#tlsservercfg{alpn = Val}) -> Val.
tlsservercfg_with_alpn(Rec, Val) -> Rec#tlsservercfg{alpn = Val}.
tlsservercfg_client_roots(#tlsservercfg{client_roots = Val}) -> Val.
tlsservercfg_with_client_roots(Rec, Val) -> Rec#tlsservercfg{client_roots = Val}.
tlsservercfg_require_client(#tlsservercfg{require_client = Val}) -> Val.
tlsservercfg_with_require_client(Rec, Val) -> Rec#tlsservercfg{require_client = Val}.
tlsservercfg_cipher_pref(#tlsservercfg{cipher_pref = Val}) -> Val.
tlsservercfg_with_cipher_pref(Rec, Val) -> Rec#tlsservercfg{cipher_pref = Val}.

%% Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
% local
% !caps: !io
% -spec tls_write_enc(integer(), string(), string(), word64(), integer(), string()) -> integer() | nil.
tls_write_enc(Fd, Key, Iv, Seq, Ct, Body) ->
    case ((not al_truthy(tls_seq_ok(Seq))) orelse (al_len(Body) > 16384)) of
        true -> nil;
        false ->
            Inner = (Body ++ bytes_byte(Ct)),
            Aad = tls_header(23, al_wrap((al_len(Inner) + 16))),
            Encrypted = tls_aead_encrypt(Key, tls_nonce(Iv, Seq), Aad, Inner),
            acr_tcp_write(Fd, (Aad ++ Encrypted), 10000)
    end.

%% Authenticate and decode one encrypted record, including its exact wire header.
%% Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
%% tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
% local
% -spec tls_decrypt_record(tlsrecord(), string(), string(), word64()) -> {integer(), string()} | nil.
tls_decrypt_record(Rec, Key, Iv, Seq) ->
    case ((not (al_at(Rec, 0) =:= 23)) orelse (not al_truthy(tls_seq_ok(Seq)))) of
        true -> nil;
        false ->
            Inner = tls_aead_decrypt(Key, tls_nonce(Iv, Seq), al_at(Rec, 1), al_at(Rec, 2)),
            case ((Inner =:= nil orelse Inner =:= []) orelse (al_len(Inner) > 16624)) of
                true -> nil;
                false -> tls_strip_inner(Inner, al_wrap((al_len(Inner) - 1)))
            end
    end.

%% Read one handshake fragment under the current traffic keys (empty key means plaintext).
%% When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
% local
% !caps: !io
% -spec tls_read_hs_fragment(integer(), integer(), string(), string(), word64(), boolean()) -> a__p().
tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, AllowCcs) ->
    Result_1 = begin
        Rec = tls_read_record(Fd, Deadline),
        case (Rec =:= nil orelse Rec =:= []) of
            true -> nil;
            false -> case (al_truthy(AllowCcs) andalso al_truthy(tls_dummy_ccs(Rec))) of
                true -> tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, nil);
                false -> case (Key =:= "") of
                    true -> case (al_at(Rec, 0) =:= 22) of
                        true -> al_cons(Seq, al_at(Rec, 2));
                        false -> nil
                    end;
                    false -> Dec = tls_decrypt_record(Rec, Key, Iv, Seq),
                    case ((not (Dec =:= nil orelse Dec =:= [])) andalso (al_car(Dec) =:= 22)) of
                        true -> al_cons(tls_seq_next(Seq), al_cdr(Dec));
                        false -> nil
                    end
                end
            end
        end
    end,
    al_assert(al_truthy(pair(word64, str)), "ensures"),
    Result_1.

%% Gather a known-length handshake body, copying all fragments only once at completion.
%% Disallows interleaved CCS records mid-message.
% local
% !caps: !io
% -spec tls_gather_hs(integer(), integer(), string(), string(), word64(), integer(), list(string())) -> tlshandshake() | nil.
tls_gather_hs(Fd, Deadline, Key, Iv, Seq, Want, Acc) ->
    Part = tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, nil),
    case (Part =:= nil orelse Part =:= []) of
        true -> nil;
        false ->
            Seq_1 = al_car(Part),
            Body = al_cdr(Part),
            N = al_len(Body),
            case (N < Want) of
                true -> tls_gather_hs(Fd, Deadline, Key, Iv, Seq_1, al_wrap((Want - N)), al_cons(Body, Acc));
                false ->
                    al_vec([
                        bytes_concat(lists:reverse(al_cons(al_sub(Body, 0, Want), Acc))),
                        al_sub(Body, Want, N),
                        Seq_1
                    ])
            end
    end.

%% Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
%% Only allows a single dummy CCS before the first byte of the expected message.
% local
% !caps: !io
% -spec tls_read_hs(integer(), integer(), string(), string(), word64(), string(), integer(), boolean()) -> tlshandshake() | nil.
tls_read_hs(Fd, Deadline, Key, Iv, Seq, Buf, ExpectedType, AllowCcs) ->
    N = al_len(Buf),
    case ((N > 0) andalso (not al_truthy(tls_hs_type_ok(al_at(Buf, 0), ExpectedType)))) of
        true -> nil;
        false -> case (N < 4) of
            true -> Part = tls_read_hs_fragment(
                Fd,
                Deadline,
                Key,
                Iv,
                Seq,
                case al_truthy(AllowCcs) of true -> (N =:= 0); false -> nil end
            ),
            case (Part =:= nil orelse Part =:= []) of
                true -> nil;
                false -> tls_read_hs(Fd, Deadline, Key, Iv, al_car(Part), (Buf ++ al_cdr(Part)), ExpectedType, nil)
            end;
            false -> End = al_wrap((4 + u24_be_at(Buf, 1))),
            case (End > 262144) of
                true -> nil;
                false -> case (N >= End) of
                    true -> al_vec([al_sub(Buf, 0, End), al_sub(Buf, End, N), Seq]);
                    false -> tls_gather_hs(Fd, Deadline, Key, Iv, Seq, al_wrap((End - N)), [Buf])
                end
            end
        end
    end.

%% Send a handshake message in one or more encrypted TLS records, returning the next sequence.
% local
% !caps: !io
% -spec tls_write_hs(integer(), string(), string(), word64(), string(), integer()) -> word64() | nil.
tls_write_hs(Fd, Key, Iv, Seq, Msg, Off) ->
    case (Off =:= al_len(Msg)) of
        true -> Seq;
        false ->
            End = tls_chunk_end(Msg, Off),
            case al_null(tls_write_enc(Fd, Key, Iv, Seq, 22, al_sub(Msg, Off, End))) of
                true -> nil;
                false -> tls_write_hs(Fd, Key, Iv, tls_seq_next(Seq), Msg, End)
            end
    end.

%% Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
% local
% -spec tls_shared_secret(string(), string()) -> string() | nil.
tls_shared_secret(Priv, Peer) ->
    Shared = x25519_scalarmult(Priv, Peer),
    case al_truthy(bytes_ct_eq(Shared, zero_key())) of
        true -> nil;
        false -> Shared
    end.

%% Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
%% Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
%% post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
%% X.509 extension DER, identity matching and the certificate validity window.
% -spec acr_tls_self_check() -> boolean().
acr_tls_self_check() ->
    Last = make_word64(4294967295, 4294967294),
    Spent = tls_seq_next(Last),
    Carry = tls_seq_next(make_word64(0, 4294967295)),
    Pad = (bytes_byte(0) ++ "abc" ++ bytes_byte(23) ++ zero_bytes(5)),
    Inner = tls_strip_inner(Pad, al_wrap((al_len(Pad) - 1))),
    Full = tls_strip_inner((zero_bytes(16384) ++ bytes_byte(23) ++ zero_bytes(239)), 16623),
    Priv = ("abcd" ++ zero_bytes(28)),
    case al_truthy(tls_record_header_ok(tls_header(22, 16384))) of
        true ->
            case (not al_truthy(tls_record_header_ok(tls_header(22, 16385)))) of
                true ->
                    case al_truthy(tls_record_header_ok(tls_header(23, 16640))) of
                        true ->
                            case (not al_truthy(tls_record_header_ok(tls_header(23, 16641)))) of
                                true ->
                                    case (not al_truthy(tls_record_header_ok(tls_header(23, 16)))) of
                                        true ->
                                            case al_truthy(tls_seq_ok(Last)) of
                                                true ->
                                                    case (not al_truthy(tls_seq_ok(Spent))) of
                                                        true ->
                                                            case (word64_be(Carry) =:= (bytes_u32_be(1) ++ bytes_u32_be(0))) of
                                                                true ->
                                                                    case (not (Inner =:= nil orelse Inner =:= [])) of
                                                                        true ->
                                                                            case (al_car(Inner) =:= 23) of
                                                                                true ->
                                                                                    case (al_cdr(Inner) =:= (bytes_byte(0) ++ "abc")) of
                                                                                        true ->
                                                                                            case al_null(tls_strip_inner(zero_bytes(16), 15)) of
                                                                                                true ->
                                                                                                    case al_null(tls_strip_inner(bytes_byte(20), 0)) of
                                                                                                        true ->
                                                                                                            case (not (Full =:= nil orelse Full =:= [])) of
                                                                                                                true ->
                                                                                                                    case (al_car(Full) =:= 23) of
                                                                                                                        true ->
                                                                                                                            case (al_len(al_cdr(Full)) =:= 16384) of
                                                                                                                                true ->
                                                                                                                                    case al_null(tls_strip_inner((zero_bytes(16385) ++ bytes_byte(23)), 16385)) of
                                                                                                                                        true ->
                                                                                                                                            case al_null(tls_shared_secret(Priv, zero_key())) of
                                                                                                                                                true ->
                                                                                                                                                    case al_null(tls_shared_secret(Priv, (bytes_byte(1) ++ zero_bytes(31)))) of
                                                                                                                                                        true ->
                                                                                                                                                            case (tls_hrr_random() =:= sha256("HelloRetryRequest")) of
                                                                                                                                                                true ->
                                                                                                                                                                    case al_truthy(ed_window_self_check()) of
                                                                                                                                                                        true ->
                                                                                                                                                                            case al_truthy(ed_decode_self_check()) of
                                                                                                                                                                                true ->
                                                                                                                                                                                    case al_truthy(tls_post_hs_self_check()) of
                                                                                                                                                                                        true ->
                                                                                                                                                                                            case al_truthy(https_self_check()) of
                                                                                                                                                                                                true ->
                                                                                                                                                                                                    case al_truthy(tls_cert_msg_self_check()) of
                                                                                                                                                                                                        true ->
                                                                                                                                                                                                            case al_truthy(tls_aes_alpn_self_check()) of true -> x509_self_check(); false -> nil end;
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

%% NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
% local
% -spec tls_aes_alpn_self_check() -> boolean().
tls_aes_alpn_self_check() ->
    K = zero_bytes(16),
    Iv = zero_bytes(12),
    Tc1 = aes128_gcm_encrypt(K, Iv, "", ""),
    Tc2 = aes128_gcm_encrypt(K, Iv, "", zero_bytes(16)),
    Bad = (al_sub(Tc2, 0, 31) ++ bytes_byte((al_at(Tc2, 31) bxor 1))),
    Wire = tls_alpn_wire(["h2", "http/1.1"], nil),
    case (Tc1 =:= be_words(1491270862, 4202573921, 914300247, 2766619994)) of
        true ->
            case (Tc2 =:= (be_words(59300558, 1622582162, 4079534777, 1907555960) ++ be_words(2876131284, 753669053, 4114245554, 307740127))) of
                true ->
                    case (aes128_gcm_decrypt(K, Iv, "", Tc2) =:= zero_bytes(16)) of
                        true ->
                            case al_null(aes128_gcm_decrypt(K, Iv, "", Bad)) of
                                true ->
                                    case al_null(aes128_gcm_decrypt(K, Iv, "x", Tc2)) of
                                        true ->
                                            case al_truthy(tls_alpn_csv_ok("", 0)) of
                                                true ->
                                                    case al_truthy(tls_alpn_csv_ok("h2,http/1.1", 0)) of
                                                        true ->
                                                            case (not al_truthy(tls_alpn_csv_ok(",h2", 0))) of
                                                                true ->
                                                                    case (not al_truthy(tls_alpn_csv_ok("h2,", 0))) of
                                                                        true ->
                                                                            case (not al_truthy(tls_alpn_csv_ok("a,,b", 0))) of
                                                                                true ->
                                                                                    case (tls_alpn_csv("h2,http/1.1", 0, nil) =:= ["h2", "http/1.1"]) of
                                                                                        true ->
                                                                                            case (tls_alpn_parse((bytes_u16_be(al_len(Wire)) ++ Wire)) =:= ["h2", "http/1.1"]) of
                                                                                                true ->
                                                                                                    case al_null(tls_alpn_parse((bytes_u16_be(3) ++ bytes_byte(0) ++ "h2"))) of
                                                                                                        true ->
                                                                                                            case al_null(tls_alpn_parse((bytes_u16_be(3) ++ bytes_byte(3) ++ "h2"))) of
                                                                                                                true ->
                                                                                                                    case al_null(tls_alpn_parse(bytes_u16_be(0))) of
                                                                                                                        true ->
                                                                                                                            case (tls_alpn_select(["h2", "http/1.1"], ["http/1.1", "h2"]) =:= "h2") of
                                                                                                                                true ->
                                                                                                                                    case (tls_alpn_select(["h2"], ["http/1.1"]) =:= "") of
                                                                                                                                        true ->
                                                                                                                                            tls_negotiation_self_check();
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

%% Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
%% ECDSA-P256-SHA256; nil when the signing key is unusable.
% local
% -spec tls_build_cv(string(), atom(), string(), boolean()) -> string() | nil.
tls_build_cv(Key, Kind, Th, Client) ->
    Ctx = tls_cv_context(Th, Client),
    Sig = case (Kind =:= p256) of
        true -> ecdsa_p256_sign(Key, Ctx);
        false -> case (al_len(Key) =:= 32) of
            true -> ed25519_sign(Key, Ctx);
            false -> case (al_len(Key) =:= 64) of
                true -> ed_sign_core(al_sub(Key, 0, 32), al_sub(Key, 32, 64), Ctx);
                false -> nil
            end
        end
    end,
    case (Sig =:= nil orelse Sig =:= []) of
        true -> nil;
        false ->
            Body = (bytes_u16_be(tls_key_scheme(Kind)) ++ bytes_u16_be(al_len(Sig)) ++ Sig),
            (bytes_byte(15) ++ bytes_u24_be(al_len(Body)) ++ Body)
    end.

%% Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
%% Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
%% timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
% local
% !caps: (!io !fs-ro)
% -spec tls_connect_impl(string(), integer(), tlsclientcfg(), integer()) -> tlsconnection() | nil.
tls_connect_impl(Host, Port, Cfg, TimeoutMs) ->
    case (al_truthy(tlsclientcfg_require_ca(Cfg)) andalso
        ((not al_truthy(https_wire_atom_p(tlsclientcfg_sni(Cfg)))) orelse
            (tlsclientcfg_ca_pem(Cfg) =:= "") orelse
            al_null(x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(Cfg)), nil)))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Fd = acr_tcp_connect(Host, Port, TimeoutMs),
            case (Fd =:= nil orelse Fd =:= []) of
                true -> nil;
                false ->
                    Rnd = random32_pair(),
                    Priv = al_car(Rnd),
                    Pub = x25519_base(Priv),
                    Ch = tls_build_client_hello(
                        al_cdr(Rnd),
                        Pub,
                        tlsclientcfg_sni(Cfg),
                        tlsclientcfg_ciphers(Cfg),
                        tlsclientcfg_alpn(Cfg)
                    ),
                    Wr = tls_write_record(Fd, 22, Ch),
                    Rec = case (Wr =:= nil orelse Wr =:= []) of
                        true -> nil;
                        false -> tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 2, nil)
                    end,
                    case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
                        true -> tls_abort(Fd);
                        false ->
                            Sh = al_at(Rec, 0),
                            Parsed = tls_parse_server_hello(Sh, tlsclientcfg_ciphers(Cfg)),
                            case (Parsed =:= nil orelse Parsed =:= []) of
                                true -> tls_abort(Fd);
                                false ->
                                    Shared = tls_shared_secret(Priv, al_cdr(Parsed)),
                                    Cipher = al_car(Parsed),
                                    case (Shared =:= nil orelse Shared =:= []) of
                                        true -> tls_abort(Fd);
                                        false ->
                                            Tr = (Ch ++ Sh),
                                            Hk = tls13_derive_hs_secrets(Shared, sha256(Tr), tls_cipher_key_len(Cipher)),
                                            tls_client_process_hs(Fd, Hk, Tr, Cfg, Deadline, Cipher)
                                    end
                            end
                    end
            end
    end.

%% Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
%% Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_pinned(string(), integer(), string(), integer()) -> tlsconnection() | nil.
acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> tls_connect_impl(Host, Port, tls_client_cfg(Host, ExpectedPub, "", nil), TimeoutMs)
    end.

%% Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
%% Use acr-tls-connect-pinned when authenticating a specific server identity.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect(string(), integer(), integer()) -> tlsconnection() | nil.
acr_tls_connect(Host, Port, TimeoutMs) ->
    tls_connect_impl(Host, Port, tls_client_cfg(Host, "", "", nil), TimeoutMs).

%% Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
%% Always fails closed when the CA bundle is empty or contains no usable trust anchors.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_ca(string(), integer(), string(), string()) -> tlsconnection() | nil.
acr_tls_connect_ca(Host, Port, Sni, CaPemOrPath) ->
    case (not al_truthy(https_wire_atom_p(Sni))) of
        true -> nil;
        false ->
            Pem = x509_load_ca_argument(CaPemOrPath),
            tls_connect_impl(Host, Port, tls_client_cfg(Sni, "", Pem, true), 15000)
    end.

%% Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
%% sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
%% ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
%% Invalid options return nil before connecting.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_opts(string(), integer(), string(), #{atom() => string()}) -> tlsconnection() | nil.
acr_tls_connect_opts(Host, Port, Sni, Opts) ->
    CaArg = al_map_get_or(Opts, 'ca-pem', ""),
    Pin = al_map_get_or(Opts, pin, ""),
    AlpnS = al_map_get_or(Opts, alpn, ""),
    Suites = tls_client_suites(al_map_get_or(Opts, 'cipher-pref', "")),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 15000),
    Ident = tls_client_identity(Opts),
    case ((Suites =:= nil orelse Suites =:= []) orelse
        (Ident =:= nil orelse Ident =:= []) orelse
        (Timeout < 0) orelse
        (not al_truthy(tls_alpn_csv_ok(AlpnS, 0))) orelse
        (not ((Pin =:= "") orelse (al_len(Pin) =:= 32))) orelse
        ((not (CaArg =:= "")) andalso (not al_truthy(https_wire_atom_p(Sni))))) of
        true -> nil;
        false ->
            Pem = case (CaArg =:= "") of
                true -> "";
                false -> x509_load_ca_argument(CaArg)
            end,
            HasId = (not (al_car(al_car(Ident)) =:= none)),
            Cfg = make_tlsclientcfg(
                Sni,
                Pin,
                Pem,
                (not (CaArg =:= "")),
                Suites,
                tls_alpn_csv(AlpnS, 0, nil),
                case al_truthy(HasId) of
                    true -> al_cdr(Ident);
                    false -> nil
                end,
                case al_truthy(HasId) of
                    true -> al_cdr(al_car(Ident));
                    false -> ""
                end,
                case al_truthy(HasId) of
                    true -> al_car(al_car(Ident));
                    false -> none
                end
            ),
            tls_connect_impl(Host, Port, Cfg, Timeout)
    end.

%% Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
% -spec acr_tls_cert_pubkey(string()) -> string() | nil.
acr_tls_cert_pubkey(CertDer) ->
    x509_cert_pubkey(CertDer).

%% Verify one certificate signature with the issuer public key.
% local
% -spec x509_verify_signature(x509certificate(), x509certificate()) -> boolean().
x509_verify_signature(Cert, Issuer) ->
    Key = x509certificate_public_key(Issuer),
    Kind = x509certificate_sig_alg(Cert),
    Msg = x509certificate_tbs(Cert),
    Sig = x509certificate_signature(Cert),
    case ((Kind =:= ed25519) andalso (x509publickey_kind(Key) =:= ed25519)) of
        true -> ed25519_verify(x509publickey_key(Key), Msg, Sig);
        false -> case ((Kind =:= 'ecdsa-sha256') andalso (x509publickey_kind(Key) =:= p256)) of
            true -> ecdsa_p256_verify(x509publickey_key(Key), Msg, Sig);
            false -> case ((Kind =:= 'rsa-sha256') andalso (x509publickey_kind(Key) =:= rsa)) of
                true -> rsa_pkcs1_sha256_verify(x509publickey_key(Key), x509publickey_exponent(Key), Msg, Sig);
                false -> case ((Kind =:= 'rsa-pss-sha256') andalso (x509publickey_kind(Key) =:= rsa)) of
                    true -> rsa_pss_sha256_verify(x509publickey_key(Key), x509publickey_exponent(Key), Msg, Sig);
                    false -> nil
                end
            end
        end
    end.

%% Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
%% enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
% local
% -spec x509_try_roots(x509certificate(), list(x509certificate()), integer(), integer(), boolean(), integer()) -> x509pathres().
x509_try_roots(Cert, Roots, Now, CaBelow, ClientAuth, Budget) ->
    case (Roots =:= nil orelse Roots =:= []) of
        true -> make_x509pathres(nil, Budget);
        false -> case (Budget =< 0) of
            true -> make_x509pathres(nil, 0);
            false -> case ((not al_truthy(x509_eku_permits(al_car(Roots), ClientAuth))) orelse
                (not al_truthy(x509_issuer_eligible(Cert, al_car(Roots), Now, CaBelow)))) of
                true -> x509_try_roots(Cert, al_cdr(Roots), Now, CaBelow, ClientAuth, Budget);
                false -> case al_truthy(x509_verify_signature(Cert, al_car(Roots))) of
                    true -> make_x509pathres(true, al_wrap((Budget - 1)));
                    false -> x509_try_roots(Cert, al_cdr(Roots), Now, CaBelow, ClientAuth, al_wrap((Budget - 1)))
                end
            end
        end
    end.

%% Try every matching intermediate candidate in cands and continue path building toward roots; each
%% intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
%% from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
%% is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
%% rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
%% or renewed intermediate sharing a subject and key with a rejected one is still tried.
% local
% -spec x509_try_intermediates(x509certificate(), list(x509certificate()), list(x509certificate()), list(x509certificate()), integer(), integer(), integer(), boolean(), integer()) -> x509pathres().
x509_try_intermediates(Cert, Cands, AllInter, Roots, Now, CaBelow, Depth, ClientAuth, Budget) ->
    case (Cands =:= nil orelse Cands =:= []) of
        true -> make_x509pathres(nil, Budget);
        false -> case (Budget =< 0) of
            true -> make_x509pathres(nil, 0);
            false -> Cand = al_car(Cands),
            case ((not al_truthy(x509_eku_permits(Cand, ClientAuth))) orelse
                (not al_truthy(x509_issuer_eligible(Cert, Cand, Now, CaBelow)))) of
                true -> x509_try_intermediates(
                    Cert,
                    al_cdr(Cands),
                    AllInter,
                    Roots,
                    Now,
                    CaBelow,
                    Depth,
                    ClientAuth,
                    Budget
                );
                false -> case (not al_truthy(x509_verify_signature(Cert, Cand))) of
                    true -> x509_try_intermediates(
                        Cert,
                        al_cdr(Cands),
                        AllInter,
                        Roots,
                        Now,
                        CaBelow,
                        Depth,
                        ClientAuth,
                        al_wrap((Budget - 1))
                    );
                    false -> Deeper = x509_validate_path_loop(
                        Cand,
                        x509_without(AllInter, Cand, nil),
                        Roots,
                        Now,
                        al_wrap((CaBelow + 1)),
                        al_wrap((Depth + 1)),
                        ClientAuth,
                        al_wrap((Budget - 1))
                    ),
                    case al_truthy(x509pathres_ok(Deeper)) of
                        true -> Deeper;
                        false ->
                            x509_try_intermediates(
                                Cert,
                                al_cdr(Cands),
                                AllInter,
                                Roots,
                                Now,
                                CaBelow,
                                Depth,
                                ClientAuth,
                                x509pathres_budget(Deeper)
                            )
                    end
                end
            end
        end
    end.

%% Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
%% constraints, bounded by the depth limit and the shared signature-verification budget.
% local
% -spec x509_validate_path_loop(x509certificate(), list(x509certificate()), list(x509certificate()), integer(), integer(), integer(), boolean(), integer()) -> x509pathres().
x509_validate_path_loop(Cert, Intermediates, Roots, Now, CaBelow, Depth, ClientAuth, Budget) ->
    case ((Depth > 16) orelse (Budget =< 0)) of
        true ->
            make_x509pathres(
                nil,
                case (Budget =< 0) of
                    true -> 0;
                    false -> Budget
                end
            );
        false ->
            R = x509_try_roots(Cert, Roots, Now, CaBelow, ClientAuth, Budget),
            case al_truthy(x509pathres_ok(R)) of
                true -> R;
                false ->
                    x509_try_intermediates(
                        Cert,
                        Intermediates,
                        Intermediates,
                        Roots,
                        Now,
                        CaBelow,
                        Depth,
                        ClientAuth,
                        x509pathres_budget(R)
                    )
            end
    end.

%% Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
%% spending at most x509-max-sig-checks signature verifications on the whole search.
% local
% -spec x509_validate_chain(list(x509certificate()), list(x509certificate()), string(), integer()) -> boolean().
x509_validate_chain(Chain, Roots, Hostname, Now) ->
    case (not (Chain =:= nil orelse Chain =:= [])) of
        true ->
            case (not (Roots =:= nil orelse Roots =:= [])) of
                true ->
                    case (Now >= 0) of
                        true ->
                            case (al_len(Chain) =< tls_max_peer_chain()) of
                                true ->
                                    begin
                                        Leaf = al_car(Chain),
                                        case al_truthy(x509_time_valid(Leaf, Now)) of
                                            true ->
                                                case al_truthy(x509_leaf_usage_ok(Leaf, nil)) of
                                                    true ->
                                                        case al_truthy(x509_endpoint_match(
                                                            Hostname,
                                                            x509certificate_san_dns_names(Leaf),
                                                            x509certificate_san_ip_names(Leaf),
                                                            x509certificate_common_name(Leaf),
                                                            x509certificate_san_present(Leaf)
                                                        )) of
                                                            true ->
                                                                x509pathres_ok(x509_validate_path_loop(Leaf, al_cdr(Chain), Roots, Now, 0, 0, nil, x509_max_sig_checks()));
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
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
%% and a path to one client trust anchor whose intermediates also permit clientAuth.
% local
% -spec x509_validate_client_chain(list(x509certificate()), list(x509certificate()), integer()) -> boolean().
x509_validate_client_chain(Chain, Roots, Now) ->
    case (not (Chain =:= nil orelse Chain =:= [])) of
        true ->
            case (not (Roots =:= nil orelse Roots =:= [])) of
                true ->
                    case (Now >= 0) of
                        true ->
                            case (al_len(Chain) =< tls_max_peer_chain()) of
                                true ->
                                    begin
                                        Leaf = al_car(Chain),
                                        case al_truthy(x509_time_valid(Leaf, Now)) of
                                            true ->
                                                case al_truthy(x509_leaf_usage_ok(Leaf, true)) of
                                                    true ->
                                                        x509pathres_ok(x509_validate_path_loop(Leaf, al_cdr(Chain), Roots, Now, 0, 0, true, x509_max_sig_checks()));
                                                    false -> nil
                                                end;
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
    end.

%% Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
%% context when client is true (mTLS) and the server context otherwise.
% local
% -spec tls_verify_cv(string(), x509publickey(), string(), boolean()) -> boolean().
tls_verify_cv(Msg, CertPub, Transcript, Client) ->
    case (al_len(Msg) < 8) of
        true -> nil;
        false ->
            Scheme = u16_be_at(Msg, 4),
            SigLen = u16_be_at(Msg, 6),
            case (not (al_len(Msg) =:= al_wrap((8 + SigLen)))) of
                true -> nil;
                false ->
                    Sig = al_sub(Msg, 8, al_wrap((8 + SigLen))),
                    Ctx = tls_cv_context(sha256(Transcript), Client),
                    case ((Scheme =:= 2055) andalso (x509publickey_kind(CertPub) =:= ed25519) andalso (SigLen =:= 64)) of
                        true -> ed25519_verify(x509publickey_key(CertPub), Ctx, Sig);
                        false -> case ((Scheme =:= 1027) andalso (x509publickey_kind(CertPub) =:= p256)) of
                            true -> ecdsa_p256_verify(x509publickey_key(CertPub), Ctx, Sig);
                            false -> case ((Scheme =:= 2052) andalso (x509publickey_kind(CertPub) =:= rsa)) of
                                true -> rsa_pss_sha256_verify(x509publickey_key(CertPub), x509publickey_exponent(CertPub), Ctx, Sig);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
%% in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
%% Each complete message is hashed once, regardless of where records split or coalesce it.
%% Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
%% alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
%% and peer the server leaf DER.
% local
% !caps: (!io !fs-ro)
% -spec tls_client_flight(integer(), #{atom() => string()}, string(), tlsclientcfg(), integer(), integer(), word64(), string(), x509publickey(), integer(), string(), string(), string()) -> tlsconnection() | nil.
tls_client_flight(Fd, Hk, Tr, Cfg, Deadline, Expected, Seq, Buf, Pub, Cipher, Alpn, Creq, Peer) ->
    AllowCcs = ((Expected =:= 8) andalso
        (word64_hi(Seq) =:= 0) andalso
        (word64_lo(Seq) =:= 0) andalso
        (Buf =:= "")),
    Part = tls_read_hs(
        Fd,
        Deadline,
        maps:get('s-key', Hk, nil),
        maps:get('s-iv', Hk, nil),
        Seq,
        Buf,
        Expected,
        AllowCcs
    ),
    case (Part =:= nil orelse Part =:= []) of
        true -> tls_abort(Fd);
        false ->
            Msg = al_at(Part, 0),
            Rest = al_at(Part, 1),
            Next = al_at(Part, 2),
            case (Expected =:= 8) of
                true -> Ext = tls_ext_at(Msg, 4),
                Sel = case (Ext =:= nil orelse Ext =:= []) of
                    true -> nil;
                    false -> tls_ee_alpn(Ext, tlsclientcfg_alpn(Cfg))
                end,
                case (Sel =:= nil orelse Sel =:= []) of
                    true -> tls_abort(Fd);
                    false ->
                        tls_client_flight(
                            Fd,
                            Hk,
                            (Tr ++ Msg),
                            Cfg,
                            Deadline,
                            1311,
                            Next,
                            Rest,
                            Pub,
                            Cipher,
                            Sel,
                            Creq,
                            Peer
                        )
                end;
                false -> case (al_at(Msg, 0) =:= 13) of
                    true -> Algs = tls_parse_cert_request(Msg),
                    case (Algs =:= nil orelse Algs =:= []) of
                        true -> tls_abort(Fd);
                        false -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Cfg, Deadline, 11, Next, Rest, Pub, Cipher, Alpn, Algs, Peer)
                    end;
                    false -> case (al_at(Msg, 0) =:= 11) of
                        true -> RequireCa = tlsclientcfg_require_ca(Cfg),
                        Pin = tlsclientcfg_pin(Cfg),
                        Ders0 = tls_extract_cert_chain(Msg),
                        Ders = case ((Ders0 =:= nil orelse Ders0 =:= []) orelse (al_len(Ders0) > tls_max_peer_chain())) of
                            true -> nil;
                            false -> Ders0
                        end,
                        EdKey = case (Ders =:= nil orelse Ders =:= []) of
                            true -> nil;
                            false -> tls_extract_cert_ed25519_pub(al_car(Ders))
                        end,
                        FastKey = case (EdKey =:= nil orelse EdKey =:= []) of
                            true -> nil;
                            false -> make_x509publickey(ed25519, EdKey, 0)
                        end,
                        Chain = case (al_truthy(RequireCa) orelse (FastKey =:= nil orelse FastKey =:= [])) of
                            true ->
                                case (Ders =:= nil orelse Ders =:= []) of
                                    true -> nil;
                                    false -> x509_parse_list(Ders, nil)
                                end;
                            false -> nil
                        end,
                        Leaf = case (Chain =:= nil orelse Chain =:= []) of
                            true -> nil;
                            false -> al_car(Chain)
                        end,
                        Key = case (FastKey =:= nil orelse FastKey =:= []) of
                            true ->
                                case (Leaf =:= nil orelse Leaf =:= []) of
                                    true -> nil;
                                    false -> x509certificate_public_key(Leaf)
                                end;
                            false -> FastKey
                        end,
                        Roots = case (not al_truthy(RequireCa)) of
                            true -> nil;
                            false -> x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(Cfg)), nil)
                        end,
                        Trusted = case (not al_truthy(RequireCa)) of
                            true -> true;
                            false ->
                                case (not (Roots =:= nil orelse Roots =:= [])) of
                                    true ->
                                        x509_validate_chain(Chain, Roots, tlsclientcfg_sni(Cfg), x509_now_seconds());
                                    false -> nil
                                end
                        end,
                        Pinned = case (Pin =:= "") of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                case (not (Key =:= nil orelse Key =:= [])) of
                                    true ->
                                        case (x509publickey_kind(Key) =:= ed25519) of
                                            true ->
                                                bytes_ct_eq(x509publickey_key(Key), Pin);
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                        end,
                        case ((Key =:= nil orelse Key =:= []) orelse (not al_truthy(Trusted)) orelse (not al_truthy(Pinned))) of
                            true -> tls_abort(Fd);
                            false ->
                                tls_client_flight(
                                    Fd,
                                    Hk,
                                    (Tr ++ Msg),
                                    Cfg,
                                    Deadline,
                                    15,
                                    Next,
                                    Rest,
                                    Key,
                                    Cipher,
                                    Alpn,
                                    Creq,
                                    al_car(Ders)
                                )
                        end;
                        false -> case (Expected =:= 15) of
                            true -> case al_truthy(tls_verify_cv(Msg, Pub, Tr, nil)) of
                                true -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Cfg, Deadline, 20, Next, Rest, Pub, Cipher, Alpn, Creq, Peer);
                                false -> tls_abort(Fd)
                            end;
                            false -> case (Expected =:= 20) of
                                true -> case ((Rest =:= "") andalso al_truthy(tls_finished_ok(Msg, maps:get('s-hs', Hk, nil), sha256(Tr)))) of
                                    true -> tls_client_send_finished(Fd, Hk, Cfg, (Tr ++ Msg), Cipher, Alpn, Creq, Peer);
                                    false -> tls_abort(Fd)
                                end;
                                false -> tls_abort(Fd)
                            end
                        end
                    end
                end
            end
    end.

%% Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
% local
% !caps: (!io !fs-ro)
% -spec tls_client_process_hs(integer(), #{atom() => string()}, string(), tlsclientcfg(), integer(), integer()) -> tlsconnection() | nil.
tls_client_process_hs(Fd, Hk, Tr, Cfg, Deadline, Cipher) ->
    tls_client_flight(
        Fd,
        Hk,
        Tr,
        Cfg,
        Deadline,
        8,
        tls_seq_zero(),
        "",
        make_x509publickey(none, "", 0),
        Cipher,
        "",
        "",
        ""
    ).

%% Install application traffic keys and secrets only after the expected Finished is verified.
% local
% -spec tls_app_connection(integer(), #{atom() => string()}, boolean(), integer(), string(), string()) -> tlsconnection().
tls_app_connection(Fd, Ak, Client, Cipher, Alpn, Peer) ->
    make_tlsconnection(
        Fd,
        Client,
        maps:get('c-key', Ak, nil),
        maps:get('c-iv', Ak, nil),
        maps:get('s-key', Ak, nil),
        maps:get('s-iv', Ak, nil),
        tls_seq_zero(),
        tls_seq_zero(),
        maps:get('c-ap', Ak, nil),
        maps:get('s-ap', Ak, nil),
        make_tlsconnmeta(nil, Cipher, Alpn, Peer, "", 0)
    ).

%% Send the client's second flight, then install application keys derived from the transcript through
%% server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
%% configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
% local
% !caps: !io
% -spec tls_client_send_finished(integer(), #{atom() => string()}, tlsclientcfg(), string(), integer(), string(), string(), string()) -> tlsconnection() | nil.
tls_client_send_finished(Fd, Hk, Cfg, Tr, Cipher, Alpn, Creq, Peer) ->
    Kind = tlsclientcfg_key_kind(Cfg),
    Asked = (not (Creq =:= "")),
    UseCert = case al_truthy(Asked) of
        true ->
            case (not al_null(tlsclientcfg_cert_chain(Cfg))) of
                true ->
                    tls_id_offered(Creq, 2, tls_key_scheme(Kind));
                false -> nil
            end;
        false -> nil
    end,
    CertMsg = case (not al_truthy(Asked)) of
        true -> "";
        false -> case al_truthy(UseCert) of
            true -> tls_build_cert(tlsclientcfg_cert_chain(Cfg));
            false -> tls_build_cert(nil)
        end
    end,
    Tr2 = (Tr ++ CertMsg),
    Cv = case al_truthy(UseCert) of
        true -> tls_build_cv(tlsclientcfg_key(Cfg), Kind, sha256(Tr2), true);
        false -> ""
    end,
    case (Cv =:= nil orelse Cv =:= []) of
        true -> tls_abort(Fd);
        false ->
            Ck = maps:get('c-key', Hk, nil),
            Civ = maps:get('c-iv', Hk, nil),
            Fin = tls_build_finished(maps:get('c-hs', Hk, nil), sha256((Tr2 ++ Cv))),
            S1 = tls_write_hs(Fd, Ck, Civ, tls_seq_zero(), CertMsg, 0),
            S2 = case (S1 =:= nil orelse S1 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Ck, Civ, S1, Cv, 0)
            end,
            S3 = case (S2 =:= nil orelse S2 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Ck, Civ, S2, Fin, 0)
            end,
            case (S3 =:= nil orelse S3 =:= []) of
                true -> tls_abort(Fd);
                false ->
                    tls_app_connection(
                        Fd,
                        tls13_derive_app_secrets(maps:get('hs-secret', Hk, nil), sha256(Tr), tls_cipher_key_len(Cipher)),
                        true,
                        Cipher,
                        Alpn,
                        Peer
                    )
            end
    end.

%% Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
% local
% -spec tls_server_cfg(string(), string()) -> tlsservercfg().
tls_server_cfg(CertDer, Seed) ->
    make_tlsservercfg([CertDer], Seed, ed25519, nil, nil, nil, 0).

%% Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
%% timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
% !caps: (!io !fs-ro)
% -spec acr_tls_accept(integer(), string(), string(), integer()) -> tlsconnection() | nil.
acr_tls_accept(Lfd, CertDer, PrivSeed, TimeoutMs) ->
    Fd = acr_tcp_accept(Lfd, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false -> tls_server_hs(Fd, tls_server_cfg(CertDer, PrivSeed), tls_deadline(TimeoutMs))
    end.

%% Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
%% 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
%% ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
%% CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
%% clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept_opts(integer(), string(), string(), #{atom() => string()}) -> tlsconnection() | nil.
acr_tls_accept_opts(Lfd, CertDer, Key, Opts) ->
    Cfg = acr_tls_server_cfg_opts(CertDer, Key, Opts),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 10000),
    case ((Cfg =:= nil orelse Cfg =:= []) orelse (Timeout < 0)) of
        true -> nil;
        false ->
            Fd = acr_tcp_accept(Lfd, Timeout),
            case (Fd =:= nil orelse Fd =:= []) of
                true -> nil;
                false -> tls_server_hs(Fd, Cfg, tls_deadline(Timeout))
            end
    end.

%% Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
%% client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
%% acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
% !caps: (!io !fs-ro)
% -spec acr_tls_server_cfg_opts(string(), string(), #{atom() => string()}) -> tlsservercfg() | nil.
acr_tls_server_cfg_opts(CertDer, Key, Opts) ->
    KindS = al_map_get_or(Opts, 'key-kind', "ed25519"),
    Kind = case (KindS =:= "p256") of
        true -> p256;
        false -> case (KindS =:= "ed25519") of
            true -> ed25519;
            false -> none
        end
    end,
    AlpnS = al_map_get_or(Opts, alpn, ""),
    CaArg = al_map_get_or(Opts, 'client-ca-pem', ""),
    Roots = case (CaArg =:= "") of
        true -> nil;
        false -> x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(CaArg)), nil)
    end,
    Required = tls_opt_flag(Opts, 'require-client-cert'),
    Pref = tls_server_suite(al_map_get_or(Opts, 'cipher-pref', "")),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 10000),
    case ((Kind =:= none) orelse
        (not (al_len(Key) =:= 32)) orelse
        ((Kind =:= p256) andalso (not al_truthy(p256_scalar_ok(Key)))) orelse
        (CertDer =:= "") orelse
        (not al_truthy(tls_alpn_csv_ok(AlpnS, 0))) orelse
        (Pref < 0) orelse
        (Timeout < 0) orelse
        ((not (CaArg =:= "")) andalso (Roots =:= nil orelse Roots =:= [])) orelse
        (al_truthy(Required) andalso (Roots =:= nil orelse Roots =:= []))) of
        true -> nil;
        false ->
            make_tlsservercfg(
                [CertDer],
                case (Kind =:= ed25519) of
                    true -> (Key ++ ed25519_pubkey(Key));
                    false -> Key
                end,
                Kind,
                tls_alpn_csv(AlpnS, 0, nil),
                Roots,
                Required,
                Pref
            )
    end.

%% A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
%% acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
% local
% -spec tls_server_key_ok(tlsservercfg()) -> boolean().
tls_server_key_ok(Cfg) ->
    N = al_len(tlsservercfg_key(Cfg)),
    ((N =:= 32) orelse ((N =:= 64) andalso (tlsservercfg_key_kind(Cfg) =:= ed25519))).

%% Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
%% accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
%% timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept_fd_opts(integer(), tlsservercfg(), integer()) -> tlsconnection() | nil.
acr_tls_accept_fd_opts(Fd, Cfg, TimeoutMs) ->
    tls_server_hs(Fd, Cfg, tls_deadline(TimeoutMs)).

%% Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
%% configured one if offered), provided it offers this key's signature scheme and, when both sides list
%% ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
% local
% -spec tls_server_pick(tlshello(), tlsservercfg()) -> integer().
tls_server_pick(Hello, Cfg) ->
    Suites = al_at(Hello, 2),
    Pref = tlsservercfg_cipher_pref(Cfg),
    Cipher = case (Pref =:= 0) of
        true -> al_car(Suites);
        false -> case al_truthy(i64_member(Pref, Suites)) of
            true -> Pref;
            false -> 0
        end
    end,
    Salpn = tlsservercfg_alpn(Cfg),
    Calpn = al_at(Hello, 3),
    case ((Cipher =:= 0) orelse
        (not al_truthy(tls_id_offered(al_at(Hello, 4), 2, tls_key_scheme(tlsservercfg_key_kind(Cfg)))))) of
        true -> 0;
        false -> case ((not (Salpn =:= nil orelse Salpn =:= [])) andalso
            (not (Calpn =:= nil orelse Calpn =:= [])) andalso
            (tls_alpn_select(Salpn, Calpn) =:= "")) of
            true -> 0;
            false -> Cipher
        end
    end.

%% Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
%% so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
%% the socket is closed and nil returned.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept_fd(integer(), string(), string(), integer()) -> tlsconnection() | nil.
acr_tls_accept_fd(Fd, CertDer, PrivSeed, TimeoutMs) ->
    tls_server_hs(Fd, tls_server_cfg(CertDer, PrivSeed), tls_deadline(TimeoutMs)).

%% Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
%% supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hs(integer(), tlsservercfg(), integer()) -> tlsconnection() | nil.
tls_server_hs(Fd, Cfg, Deadline) ->
    Rec = tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 1, nil),
    case ((Rec =:= nil orelse Rec =:= []) orelse
        (not (al_at(Rec, 1) =:= "")) orelse
        (al_len(tls_build_cert(tlsservercfg_chain(Cfg))) > 262144) orelse
        (not al_truthy(tls_server_key_ok(Cfg)))) of
        true -> tls_abort(Fd);
        false ->
            Ch = al_at(Rec, 0),
            Hello = tls_parse_client_hello(Ch),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false ->
                    Cipher = tls_server_pick(Hello, Cfg),
                    case (Cipher =:= 0) of
                        true -> tls_abort(Fd);
                        false -> case (al_at(Hello, 0) =:= "") of
                            true -> tls_server_retry(Fd, Cfg, Deadline, Ch, Hello, Cipher);
                            false -> tls_server_hello(Fd, Cfg, Deadline, Ch, Hello, Cipher, nil)
                        end
                    end
            end
    end.

%% Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
%% X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
% local
% !caps: (!io !fs-ro)
% -spec tls_server_retry(integer(), tlsservercfg(), integer(), string(), tlshello(), integer()) -> tlsconnection() | nil.
tls_server_retry(Fd, Cfg, Deadline, Ch1, Hello1, Cipher) ->
    Sid = al_at(Hello1, 1),
    Hrr = tls_build_hrr(Sid, Cipher),
    Sent = ((not al_null(tls_write_record(Fd, 22, Hrr))) andalso
        ((Sid =:= "") orelse (not al_null(tls_write_record(Fd, 20, bytes_byte(1)))))),
    Rec = case al_truthy(Sent) of
        true -> tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 1, true);
        false -> nil
    end,
    case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
        true -> tls_abort(Fd);
        false ->
            Ch2 = al_at(Rec, 0),
            Hello = tls_parse_client_hello(Ch2),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false -> case ((al_at(Hello, 0) =:= "") orelse
                    (not (al_at(Hello, 1) =:= Sid)) orelse
                    (tls_server_pick(Hello, Cfg) =:= 0) orelse
                    (not al_truthy(i64_member(Cipher, al_at(Hello, 2))))) of
                    true -> tls_abort(Fd);
                    false -> tls_server_hello(
                        Fd,
                        Cfg,
                        Deadline,
                        (bytes_byte(254) ++ bytes_u24_be(32) ++ sha256(Ch1) ++ Hrr ++ Ch2),
                        Hello,
                        Cipher,
                        true
                    )
                end
            end
    end.

%% Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
%% retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hello(integer(), tlsservercfg(), integer(), string(), tlshello(), integer(), boolean()) -> tlsconnection() | nil.
tls_server_hello(Fd, Cfg, Deadline, Prefix, Hello, Cipher, CcsSent) ->
    Rnd = random32_pair(),
    Priv = al_car(Rnd),
    Shared = tls_shared_secret(Priv, al_at(Hello, 0)),
    Sid = al_at(Hello, 1),
    case (Shared =:= nil orelse Shared =:= []) of
        true -> tls_abort(Fd);
        false ->
            Sh = tls_build_server_hello(al_cdr(Rnd), x25519_base(Priv), Sid, Cipher),
            Tr = (Prefix ++ Sh),
            Hk = tls13_derive_hs_secrets(Shared, sha256(Tr), tls_cipher_key_len(Cipher)),
            case (al_null(tls_write_record(Fd, 22, Sh)) orelse
                ((not al_truthy(CcsSent)) andalso
                    (not (Sid =:= "")) andalso
                    al_null(tls_write_record(Fd, 20, bytes_byte(1))))) of
                true -> tls_abort(Fd);
                false ->
                    tls_server_send_flight(
                        Fd,
                        Cfg,
                        Hk,
                        Tr,
                        Deadline,
                        Cipher,
                        tls_alpn_select(tlsservercfg_alpn(Cfg), al_at(Hello, 3))
                    )
            end
    end.

%% Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
%% CertificateVerify and Finished, splitting large messages without resetting their sequence number.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_send_flight(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), integer(), string()) -> tlsconnection() | nil.
tls_server_send_flight(Fd, Cfg, Hk, Tr, Deadline, Cipher, Alpn) ->
    Sk = maps:get('s-key', Hk, nil),
    Iv = maps:get('s-iv', Hk, nil),
    Ee = tls_build_ee(Alpn),
    Cr = case al_null(tlsservercfg_client_roots(Cfg)) of
        true -> "";
        false -> tls_build_cert_request()
    end,
    Cert = tls_build_cert(tlsservercfg_chain(Cfg)),
    Tr_1 = (Tr ++ Ee ++ Cr ++ Cert),
    Cv = tls_build_cv(tlsservercfg_key(Cfg), tlsservercfg_key_kind(Cfg), sha256(Tr_1), nil),
    case (Cv =:= nil orelse Cv =:= []) of
        true -> tls_abort(Fd);
        false ->
            Tr_2 = (Tr_1 ++ Cv),
            Fin = tls_build_finished(maps:get('s-hs', Hk, nil), sha256(Tr_2)),
            Seq = tls_write_hs(Fd, Sk, Iv, tls_seq_zero(), Ee, 0),
            Seq_1 = case (Seq =:= nil orelse Seq =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq, Cr, 0)
            end,
            Seq_2 = case (Seq_1 =:= nil orelse Seq_1 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq_1, Cert, 0)
            end,
            Seq_3 = case (Seq_2 =:= nil orelse Seq_2 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq_2, Cv, 0)
            end,
            Seq_4 = case (Seq_3 =:= nil orelse Seq_3 =:= []) of
                true -> nil;
                false -> tls_write_hs(Fd, Sk, Iv, Seq_3, Fin, 0)
            end,
            case (Seq_4 =:= nil orelse Seq_4 =:= []) of
                true -> tls_abort(Fd);
                false -> tls_server_read_fin(Fd, Cfg, Hk, (Tr_2 ++ Fin), Deadline, Cipher, Alpn)
            end
    end.

%% Read the client's second flight. Without client authentication only Finished is expected; otherwise
%% Certificate comes first, and an empty one is accepted only when a client certificate is optional.
%% tr runs through server Finished and keys the application secrets.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_read_fin(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), integer(), string()) -> tlsconnection() | nil.
tls_server_read_fin(Fd, Cfg, Hk, Tr, Deadline, Cipher, Alpn) ->
    case al_null(tlsservercfg_client_roots(Cfg)) of
        true -> tls_server_client_fin(Fd, Hk, Tr, Tr, Deadline, tls_seq_zero(), "", true, Cipher, Alpn, "");
        false ->
            Cm = tls_read_hs(
                Fd,
                Deadline,
                maps:get('c-key', Hk, nil),
                maps:get('c-iv', Hk, nil),
                tls_seq_zero(),
                "",
                11,
                true
            ),
            case (Cm =:= nil orelse Cm =:= []) of
                true -> tls_abort(Fd);
                false -> case al_truthy(tls_empty_cert_msg(al_at(Cm, 0))) of
                    true -> case al_truthy(tlsservercfg_require_client(Cfg)) of
                        true -> tls_abort(Fd);
                        false ->
                            tls_server_client_fin(
                                Fd,
                                Hk,
                                Tr,
                                (Tr ++ al_at(Cm, 0)),
                                Deadline,
                                al_at(Cm, 2),
                                al_at(Cm, 1),
                                nil,
                                Cipher,
                                Alpn,
                                ""
                            )
                    end;
                    false -> tls_server_client_cert(Fd, Cfg, Hk, Tr, Deadline, Cm, Cipher, Alpn)
                end
            end
    end.

%% Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
%% CertificateVerify must sign the transcript through that Certificate with the client context.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_client_cert(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), tlshandshake(), integer(), string()) -> tlsconnection() | nil.
tls_server_client_cert(Fd, Cfg, Hk, Tr, Deadline, Cm, Cipher, Alpn) ->
    Msg = al_at(Cm, 0),
    Ders = tls_extract_cert_chain(Msg),
    Chain = case ((Ders =:= nil orelse Ders =:= []) orelse (al_len(Ders) > tls_max_client_chain())) of
        true -> nil;
        false -> x509_parse_list(Ders, nil)
    end,
    Trusted = case (not (Chain =:= nil orelse Chain =:= [])) of
        true ->
            x509_validate_client_chain(Chain, tlsservercfg_client_roots(Cfg), x509_now_seconds());
        false -> nil
    end,
    case (not al_truthy(Trusted)) of
        true -> tls_abort(Fd);
        false ->
            Tr2 = (Tr ++ Msg),
            Cv = tls_read_hs(
                Fd,
                Deadline,
                maps:get('c-key', Hk, nil),
                maps:get('c-iv', Hk, nil),
                al_at(Cm, 2),
                al_at(Cm, 1),
                15,
                nil
            ),
            case ((Cv =:= nil orelse Cv =:= []) orelse
                (not al_truthy(tls_verify_cv(al_at(Cv, 0), x509certificate_public_key(al_car(Chain)), Tr2, true)))) of
                true -> tls_abort(Fd);
                false ->
                    tls_server_client_fin(
                        Fd,
                        Hk,
                        Tr,
                        (Tr2 ++ al_at(Cv, 0)),
                        Deadline,
                        al_at(Cv, 2),
                        al_at(Cv, 1),
                        nil,
                        Cipher,
                        Alpn,
                        al_car(Ders)
                    )
            end
    end.

%% Verify the reassembled client Finished over ftr (the transcript through the client's last message),
%% then derive application keys from tr (through server Finished).
% local
% !caps: !io
% -spec tls_server_client_fin(integer(), #{atom() => string()}, string(), string(), integer(), word64(), string(), boolean(), integer(), string(), string()) -> tlsconnection() | nil.
tls_server_client_fin(Fd, Hk, Tr, Ftr, Deadline, Seq, Buf, AllowCcs, Cipher, Alpn, Peer) ->
    Fin = tls_read_hs(
        Fd,
        Deadline,
        maps:get('c-key', Hk, nil),
        maps:get('c-iv', Hk, nil),
        Seq,
        Buf,
        20,
        AllowCcs
    ),
    case ((not (Fin =:= nil orelse Fin =:= [])) andalso
        (al_at(Fin, 1) =:= "") andalso
        al_truthy(tls_finished_ok(al_at(Fin, 0), maps:get('c-hs', Hk, nil), sha256(Ftr)))) of
        true ->
            tls_app_connection(
                Fd,
                tls13_derive_app_secrets(maps:get('hs-secret', Hk, nil), sha256(Tr), tls_cipher_key_len(Cipher)),
                nil,
                Cipher,
                Alpn,
                Peer
            );
        false -> tls_abort(Fd)
    end.

%% Whether this side still owes the peer its own KeyUpdate.
% local
% -spec tls_update_owed(tlsconnection()) -> boolean().
tls_update_owed(C) ->
    tlsconnmeta_update_owed(tlsconnection_meta(C)).

%% Copy the state with one direction's traffic secret, key, IV and sequence replaced.
% local
% -spec tls_set_dir(tlsconnection(), boolean(), string(), string(), string(), word64(), boolean()) -> tlsconnection().
tls_set_dir(C, ClientDir, Secret, Key, Iv, Seq, Owed) ->
    make_tlsconnection(
        tlsconnection_fd(C),
        tlsconnection_client(C),
        case al_truthy(ClientDir) of
            true -> Key;
            false -> tlsconnection_c_key(C)
        end,
        case al_truthy(ClientDir) of
            true -> Iv;
            false -> tlsconnection_c_iv(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_key(C);
            false -> Key
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_iv(C);
            false -> Iv
        end,
        case al_truthy(ClientDir) of
            true -> Seq;
            false -> tlsconnection_c_seq(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_seq(C);
            false -> Seq
        end,
        case al_truthy(ClientDir) of
            true -> Secret;
            false -> tlsconnection_c_secret(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_s_secret(C);
            false -> Secret
        end,
        tlsconnmeta_with_update_owed(tlsconnection_meta(C), Owed)
    ).

%% Copy the state with one current direction's record sequence advanced.
% local
% -spec tls_update_seq(tlsconnection(), boolean(), word64()) -> tlsconnection().
tls_update_seq(C, ClientDir, Seq) ->
    tls_set_dir(
        C,
        ClientDir,
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_secret(C);
            false -> tlsconnection_s_secret(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_key(C);
            false -> tlsconnection_s_key(C)
        end,
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_iv(C);
            false -> tlsconnection_s_iv(C)
        end,
        Seq,
        tls_update_owed(C)
    ).

%% RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
%% sequence at zero, and record whether this side now owes the peer a KeyUpdate.
% local
% -spec tls_rotate(tlsconnection(), boolean(), boolean()) -> tlsconnection().
tls_rotate(C, ClientDir, Owed) ->
    Next = hkdf_expand_label(
        case al_truthy(ClientDir) of
            true -> tlsconnection_c_secret(C);
            false -> tlsconnection_s_secret(C)
        end,
        "traffic upd",
        "",
        32
    ),
    tls_set_dir(
        C,
        ClientDir,
        Next,
        hkdf_expand_label(Next, "key", "", tls_cipher_key_len(acr_tls_cipher(C))),
        hkdf_expand_label(Next, "iv", "", 12),
        tls_seq_zero(),
        Owed
    ).

%% This endpoint's write sequence (the client direction for a client).
% local
% -spec tls_write_seq(tlsconnection()) -> word64().
tls_write_seq(C) ->
    case al_truthy(tlsconnection_client(C)) of
        true -> tlsconnection_c_seq(C);
        false -> tlsconnection_s_seq(C)
    end.

%% Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
% local
% !caps: !io
% -spec tls_send_key_update(tlsconnection(), boolean()) -> tlsconnection() | nil.
tls_send_key_update(C, Request) ->
    Client = tlsconnection_client(C),
    Seq = tls_write_seq(C),
    case ((not al_truthy(tls_seq_ok(Seq))) orelse
        al_null(tls_write_enc(
            tlsconnection_fd(C),
            case al_truthy(Client) of
                true -> tlsconnection_c_key(C);
                false -> tlsconnection_s_key(C)
            end,
            case al_truthy(Client) of
                true -> tlsconnection_c_iv(C);
                false -> tlsconnection_s_iv(C)
            end,
            Seq,
            22,
            (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(
                case al_truthy(Request) of
                    true -> 1;
                    false -> 0
                end
            ))
        ))) of
        true -> nil;
        false -> tls_rotate(C, Client, nil)
    end.

%% Write application records without wrapping or resetting the current key's sequence.
% local
% !caps: !io
% -spec tls_write_loop(tlsconnection(), string(), string(), string(), integer(), word64()) -> tlsconnection() | nil.
tls_write_loop(Conn, Key, Iv, Data, Off, Seq) ->
    case (Off >= al_len(Data)) of
        true -> tls_update_seq(Conn, tlsconnection_client(Conn), Seq);
        false ->
            Fd = tlsconnection_fd(Conn),
            End = tls_chunk_end(Data, Off),
            Wr = tls_write_enc(Fd, Key, Iv, Seq, 23, al_sub(Data, Off, End)),
            case (Wr =:= nil orelse Wr =:= []) of
                true -> tls_abort(Fd);
                false -> tls_write_loop(Conn, Key, Iv, Data, End, tls_seq_next(Seq))
            end
    end.

%% Write application data, first sending any KeyUpdate the peer requested.
%% Use only the returned state; nil is terminal and already closes the socket.
% !caps: !io
% -spec acr_tls_write(tlsconnection(), string()) -> tlsconnection() | nil.
acr_tls_write(Conn, Data) ->
    C = case al_truthy(tls_update_owed(Conn)) of
        true -> tls_send_key_update(Conn, nil);
        false -> Conn
    end,
    case ((C =:= nil orelse C =:= []) orelse (not al_truthy(tls_seq_ok(tls_write_seq(C))))) of
        true -> tls_abort(tlsconnection_fd(Conn));
        false ->
            Client = tlsconnection_client(C),
            tls_write_loop(
                C,
                case al_truthy(Client) of
                    true -> tlsconnection_c_key(C);
                    false -> tlsconnection_s_key(C)
                end,
                case al_truthy(Client) of
                    true -> tlsconnection_c_iv(C);
                    false -> tlsconnection_s_iv(C)
                end,
                Data,
                0,
                tls_write_seq(C)
            )
    end.

%% Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
%% Use only the returned state; nil is terminal and already closes the socket.
% !caps: !io
% -spec acr_tls_key_update(tlsconnection(), boolean()) -> tlsconnection() | nil.
acr_tls_key_update(Conn, RequestPeer) ->
    C = tls_send_key_update(Conn, RequestPeer),
    case (C =:= nil orelse C =:= []) of
        true -> tls_abort(tlsconnection_fd(Conn));
        false -> C
    end.

%% Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
%% with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
%% this side owe its own KeyUpdate before its next application data.
% local
% -spec tls_ph_apply(tlsconnection(), list(string()), boolean()) -> tlsconnection() | nil.
tls_ph_apply(C, Msgs, Aligned) ->
    case (Msgs =:= nil orelse Msgs =:= []) of
        true -> C;
        false ->
            M = al_car(Msgs),
            case (al_at(M, 0) =:= 4) of
                true -> case al_truthy(tls_ticket_ok(M)) of
                    true -> tls_ph_apply(C, al_cdr(Msgs), Aligned);
                    false -> nil
                end;
                false -> case ((al_at(M, 0) =:= 24) andalso
                    al_truthy(Aligned) andalso
                    al_null(al_cdr(Msgs)) andalso
                    (al_at(M, 4) =< 1)) of
                    true -> tls_rotate(
                        C,
                        (not al_truthy(tlsconnection_client(C))),
                        case tls_update_owed(C) of
                            AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                            _ ->
                                (al_at(M, 4) =:= 1)
                        end
                    );
                    false -> nil
                end
            end
    end.

%% Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
%% reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
%% budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
% local
% !caps: !io
% -spec tls_read_loop(tlsconnection(), integer(), list(string()), integer(), integer(), integer()) -> {tlsconnection(), R} | nil.
tls_read_loop(Conn, Deadline, Pend, Have, Want, Budget) ->
    Client = tlsconnection_client(Conn),
    Seq = case al_truthy(Client) of
        true -> tlsconnection_s_seq(Conn);
        false -> tlsconnection_c_seq(Conn)
    end,
    case ((Budget =< 0) orelse (not al_truthy(tls_seq_ok(Seq)))) of
        true -> nil;
        false ->
            M = tlsconnection_meta(Conn),
            Rr = tls_buf_record(tlsconnection_fd(Conn), tlsconnmeta_rbuf(M), tlsconnmeta_roff(M), Deadline),
            Rec = case (Rr =:= nil orelse Rr =:= []) of
                true -> nil;
                false -> al_at(Rr, 0)
            end,
            Dec = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false ->
                    tls_decrypt_record(
                        Rec,
                        case al_truthy(Client) of
                            true -> tlsconnection_s_key(Conn);
                            false -> tlsconnection_c_key(Conn)
                        end,
                        case al_truthy(Client) of
                            true -> tlsconnection_s_iv(Conn);
                            false -> tlsconnection_c_iv(Conn)
                        end,
                        Seq
                    )
            end,
            case (Dec =:= nil orelse Dec =:= []) of
                true -> nil;
                false ->
                    Ct = al_car(Dec),
                    Body = al_cdr(Dec),
                    C1 = tls_update_seq(Conn, (not al_truthy(Client)), tls_seq_next(Seq)),
                    M1 = tlsconnmeta_with_rbuf(
                        tlsconnection_meta(C1),
                        case (Rr =:= nil orelse Rr =:= []) of
                            true -> "";
                            false -> al_at(Rr, 1)
                        end
                    ),
                    Next = tlsconnection_with_meta(
                        C1,
                        tlsconnmeta_with_roff(
                            M1,
                            case (Rr =:= nil orelse Rr =:= []) of
                                true -> 0;
                                false -> al_at(Rr, 2)
                            end
                        )
                    ),
                    case (Ct =:= 22) of
                        true -> Sp = tls_ph_split(Body, 0, Pend, Have, Want, nil, Client),
                        case (Sp =:= nil orelse Sp =:= []) of
                            true -> nil;
                            false ->
                                C2 = tls_ph_apply(Next, al_at(Sp, 0), (al_at(Sp, 2) =:= 0)),
                                case (C2 =:= nil orelse C2 =:= []) of
                                    true -> nil;
                                    false -> tls_read_loop(C2, Deadline, al_at(Sp, 1), al_at(Sp, 2), al_at(Sp, 3), al_wrap((Budget - 1)))
                                end
                        end;
                        false -> case (not (Have =:= 0)) of
                            true -> nil;
                            false -> case ((Ct =:= 23) orelse
                                ((Ct =:= 21) andalso
                                    (al_len(Body) =:= 2) andalso
                                    (al_at(Body, 0) =:= 1) andalso
                                    (al_at(Body, 1) =:= 0))) of
                                true -> al_cons(Next, case (Ct =:= 23) of
    true -> Body;
    false -> eof
end);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
%% timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
%% A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
% local
% !caps: !io
% -spec tls_fill_loop(integer(), integer(), integer(), integer(), list(string())) -> string() | nil.
tls_fill_loop(Fd, Have, Need, Deadline, Acc) ->
    case (Have >= Need) of
        true ->
            case al_null(al_cdr(Acc)) of
                true -> al_car(Acc);
                false -> bytes_concat(lists:reverse(Acc))
            end;
        false ->
            Miss = al_wrap((Need - Have)),
            C = acr_tcp_read_opt(
                Fd,
                case (Miss > 4096) of
                    true -> al_wrap((Miss + 4096));
                    false -> 4096
                end,
                tls_ms_left(Deadline)
            ),
            case ((C =:= nil orelse C =:= []) orelse (al_len(C) =:= 0)) of
                true -> nil;
                false -> tls_fill_loop(Fd, al_wrap((Have + al_len(C))), Need, Deadline, al_cons(C, Acc))
            end
    end.

%% Read-ahead buffer buf extended to at least need bytes.
% local
% !caps: !io
% -spec tls_fill(integer(), string(), integer(), integer()) -> string() | nil.
tls_fill(Fd, Buf, Need, Deadline) ->
    case (al_len(Buf) >= Need) of
        true -> Buf;
        false -> case (al_len(Buf) =:= 0) of
            true -> tls_fill_loop(Fd, 0, Need, Deadline, nil);
            false -> tls_fill_loop(Fd, al_len(Buf), Need, Deadline, [Buf])
        end
    end.

%% The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
% local
% !caps: !io
% -spec tls_fill_at(integer(), string(), integer(), integer(), integer()) -> string() | nil.
tls_fill_at(Fd, Buf, Off, Need, Deadline) ->
    tls_fill(
        Fd,
        case (Off =:= 0) of
            true -> Buf;
            false -> al_sub(Buf, Off, al_len(Buf))
        end,
        Need,
        Deadline
    ).

%% Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
%% the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
%% two per record, and slicing never copies the unread tail.
% local
% !caps: !io
% -spec tls_buf_record(integer(), string(), integer(), integer()) -> a__p().
tls_buf_record(Fd, Buf, Off, Deadline) ->
    Result_1 = begin
        Ok5 = (al_wrap((al_len(Buf) - Off)) >= 5),
        B0 = case al_truthy(Ok5) of
            true -> Buf;
            false -> tls_fill_at(Fd, Buf, Off, 5, Deadline)
        end,
        B = case (B0 =:= nil orelse B0 =:= []) of
            true -> "";
            false -> B0
        end,
        O = case al_truthy(Ok5) of
            true -> Off;
            false -> 0
        end,
        Hdr = case (B0 =:= nil orelse B0 =:= []) of
            true -> "";
            false -> al_sub(B, O, al_wrap((O + 5)))
        end,
        case (not al_truthy(tls_record_header_ok(Hdr))) of
            true -> nil;
            false ->
                N = al_wrap((5 + u16_be_at(Hdr, 3))),
                Okb = (al_wrap((al_len(B) - O)) >= N),
                All = case al_truthy(Okb) of
                    true -> B;
                    false -> tls_fill_at(Fd, B, O, N, Deadline)
                end,
                O2 = case al_truthy(Okb) of
                    true -> O;
                    false -> 0
                end,
                End = al_wrap((O2 + N)),
                case (All =:= nil orelse All =:= []) of
                    true -> nil;
                    false -> case (End =:= al_len(All)) of
                        true -> al_vec([al_vec([al_at(Hdr, 0), Hdr, al_sub(All, al_wrap((O2 + 5)), End)]), "", 0]);
                        false -> al_vec([al_vec([al_at(Hdr, 0), Hdr, al_sub(All, al_wrap((O2 + 5)), End)]), All, End])
                    end
                end
        end
    end,
    al_assert(al_truthy(tuple(tlsrecord, str, i64)), "ensures"),
    Result_1.

%% Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
%% its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
% local
% -spec tls_post_hs_self_check() -> boolean().
tls_post_hs_self_check() ->
    Sec = zero_bytes(32),
    Iv = zero_bytes(12),
    Conn = make_tlsconnection(
        -1,
        true,
        Sec,
        Iv,
        Sec,
        Iv,
        tls_seq_zero(),
        make_word64(0, 7),
        Sec,
        Sec,
        make_tlsconnmeta(nil, 4867, "", "", "", 0)
    ),
    Ku = (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(1)),
    Nst = (bytes_byte(4) ++ bytes_u24_be(15) ++ bytes_u32_be(3600) ++ bytes_u32_be(0) ++ bytes_byte(1) ++ "a" ++ bytes_u16_be(1) ++ "b" ++ bytes_u16_be(0)),
    Both = tls_ph_split((Nst ++ Ku), 0, nil, 0, -1, nil, true),
    Rot = case (Both =:= nil orelse Both =:= []) of
        true -> nil;
        false -> tls_ph_apply(Conn, al_at(Both, 0), (al_at(Both, 2) =:= 0))
    end,
    Half = tls_ph_split(al_sub(Ku, 0, 2), 0, nil, 0, -1, nil, true),
    Rest = case (Half =:= nil orelse Half =:= []) of
        true -> nil;
        false -> tls_ph_split(al_sub(Ku, 2, 5), 0, al_at(Half, 1), al_at(Half, 2), al_at(Half, 3), nil, true)
    end,
    Late = tls_ph_split((Ku ++ Nst), 0, nil, 0, -1, nil, true),
    case (not (Rot =:= nil orelse Rot =:= [])) of
        true ->
            case al_truthy(tls_update_owed(Rot)) of
                true ->
                    ((tlsconnection_s_secret(Rot) =:= hkdf_expand_label(Sec, "traffic upd", "", 32)) andalso
                        (word64_be(tlsconnection_s_seq(Rot)) =:= word64_be(tls_seq_zero())) andalso
                        (tlsconnection_c_secret(Rot) =:= Sec) andalso
                        (not (Half =:= nil orelse Half =:= [])) andalso
                        al_null(al_at(Half, 0)) andalso
                        (al_at(Half, 2) =:= 2) andalso
                        (not (Rest =:= nil orelse Rest =:= [])) andalso
                        (al_len(al_at(Rest, 0)) =:= 1) andalso
                        (al_at(Rest, 2) =:= 0) andalso
                        (not (Late =:= nil orelse Late =:= [])) andalso
                        al_null(tls_ph_apply(Conn, al_at(Late, 0), true)) andalso
                        al_null(tls_ph_apply(Conn, [(bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(2))], true)) andalso
                        al_null(tls_ph_split(Nst, 0, nil, 0, -1, nil, nil)) andalso
                        al_null(tls_ph_split((bytes_byte(13) ++ bytes_u24_be(1) ++ bytes_byte(0)), 0, nil, 0, -1, nil, true)) andalso
                        al_null(tls_ph_split((bytes_byte(24) ++ bytes_u24_be(2) ++ bytes_u16_be(0)), 0, nil, 0, -1, nil, true)));
                false -> nil
            end;
        false -> nil
    end.

%% Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
%% timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
% !caps: !io
% -spec acr_tls_read(tlsconnection(), integer()) -> {tlsconnection(), R} | nil.
acr_tls_read(Conn, TimeoutMs) ->
    tls_read_loop(Conn, tls_deadline(TimeoutMs), nil, 0, -1, 32).

%% Send close_notify when the write sequence is still usable but keep the socket open, so a server can drain
%% pipelined input before closing (RFC 9112 9.6). Returns whether the alert was written; conn is spent either way.
% !caps: !io
% -spec acr_tls_close_notify(tlsconnection()) -> boolean().
acr_tls_close_notify(Conn) ->
    Client = tlsconnection_client(Conn),
    (not al_null(tls_write_enc(
    tlsconnection_fd(Conn),
    case al_truthy(Client) of
        true -> tlsconnection_c_key(Conn);
        false -> tlsconnection_s_key(Conn)
    end,
    case al_truthy(Client) of
        true -> tlsconnection_c_iv(Conn);
        false -> tlsconnection_s_iv(Conn)
    end,
    tls_write_seq(Conn),
    21,
    bytes_u16_be(256)
))).

%% Send close_notify when the write sequence is still usable, then release the socket once.
% !caps: !io
% -spec acr_tls_close(tlsconnection()) -> boolean().
acr_tls_close(Conn) ->
    Fd = tlsconnection_fd(Conn),
    acr_tls_close_notify(Conn),
    acr_tcp_close(Fd).

%% Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
% -spec acr_tls_cipher(tlsconnection()) -> integer().
acr_tls_cipher(Conn) ->
    tlsconnmeta_cipher(tlsconnection_meta(Conn)).

%% Negotiated ALPN protocol, or "" when none was agreed.
% -spec acr_tls_alpn(tlsconnection()) -> string().
acr_tls_alpn(Conn) ->
    tlsconnmeta_alpn(tlsconnection_meta(Conn)).

%% Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
% -spec acr_tls_update_owed(tlsconnection()) -> boolean().
acr_tls_update_owed(Conn) ->
    tls_update_owed(Conn).

%% DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
%% verified client certificate on an mTLS server connection, or "" when the peer sent none.
% -spec acr_tls_peer_cert(tlsconnection()) -> string().
acr_tls_peer_cert(Conn) ->
    tlsconnmeta_peer_cert(tlsconnection_meta(Conn)).

%% Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_conn_actor(integer(), string(), string(), fun((#{atom() => string()}) -> #{atom() => R}), pid()) -> boolean().
https_conn_actor(Fd, CertDer, PrivSeed, Handler, Reaper) ->
    acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler),
    begin
        Me = self(),
        (Reaper ! [closed | [Me]])
    end,
    true.

%% Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
%% killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
%% After 'stop it exits once every worker has finished.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec https_reaper(string(), string(), fun((#{atom() => string()}) -> #{atom() => R}), #{pid() => integer()}, boolean()) -> boolean().
https_reaper(CertDer, PrivSeed, Handler, Active, Stopping) ->
    case (al_truthy(Stopping) andalso (al_len(Active) =:= 0)) of
        true -> true;
        false ->
            Msg = receive AlMsg_1 -> AlMsg_1 end,
            case ((is_list(Msg) andalso Msg =/= []) andalso (al_car(Msg) =:= accept)) of
                true -> Fd = al_nth(1, Msg),
                Me = self(),
                W = spawn(fun() -> al_apply(fun() -> https_conn_actor(Fd, CertDer, PrivSeed, Handler, Me) end, nil) end),
                erlang:monitor(process, W),
                https_reaper(CertDer, PrivSeed, Handler, al_put(Active, W, Fd), Stopping);
                false -> case ((is_list(Msg) andalso Msg =/= []) andalso
                    ((al_car(Msg) =:= closed) orelse (al_car(Msg) =:= down)) andalso
                    maps:is_key(al_nth(1, Msg), Active)) of
                    true -> case (al_car(Msg) =:= down) of
                        true -> acr_tcp_close(maps:get(al_nth(1, Msg), Active, nil));
                        false -> nil
                    end,
                    https_reaper(CertDer, PrivSeed, Handler, maps:remove(al_nth(1, Msg), Active), Stopping);
                    false -> case (Msg =:= stop) of
                        true -> https_reaper(CertDer, PrivSeed, Handler, Active, true);
                        false -> https_reaper(CertDer, PrivSeed, Handler, Active, Stopping)
                    end
                end
            end
    end.

%% Start HTTPS with a handler receiving :method, :path, :query and :body strings.
%% The returned listener handle supplies the bound port and supports stop.
% !caps: (!io !fs-ro !actors !e)
% -spec acr_https_start(integer(), fun((#{atom() => string()}) -> #{atom() => R}), string(), string()) -> #{atom() => integer()}.
acr_https_start(Port, Handler, CertDer, PrivSeed) ->
    Lr = acr_tcp_listen(Port),
    case (Lr =:= nil orelse Lr =:= []) of
        true -> error("acr-https-start: cannot listen");
        false ->
            Lfd = al_car(Lr),
            ActualPort = al_cdr(Lr),
            Parent = self(),
            Reaper = spawn(fun() -> al_apply(fun() -> https_reaper(CertDer, PrivSeed, Handler, #{}, nil) end, nil) end),
            SrvPid = spawn(fun() -> al_apply(fun() -> (Parent ! [ready, ActualPort]),
    acr_https_accept_loop(Lfd, Reaper) end, nil) end),
            receive
                [ready, P] -> #{lfd => Lfd, port => P}
            after 5000 ->
                error("acr-https-start timeout")
            end
    end.

%% Get HTTPS server port.
% -spec acr_https_port(#{atom() => integer()}) -> integer().
acr_https_port(Handle) ->
    maps:get(port, Handle, nil).

%% Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
% !caps: (!io !actors)
% -spec acr_https_stop(#{atom() => integer()}) -> boolean().
acr_https_stop(Handle) ->
    acr_tcp_close(maps:get(lfd, Handle, nil)),
    true.

%% Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
%% Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
%% Application Data records are tolerated, so an empty-record peer fails fast.
% local
% !caps: !io
% -spec acr_https_read_req_loop(tlsconnection(), integer(), httpacc(), integer(), integer()) -> {tlsconnection(), string()} | nil.
acr_https_read_req_loop(Conn, Deadline, Acc, MaxLen, RemEmpty) ->
    case (httpacc_want(Acc) =:= -2) of
        true -> al_cons(Conn, http_acc_bytes(Acc));
        false -> case ((httpacc_want(Acc) >= 0) andalso (httpacc_total(Acc) >= httpacc_want(Acc))) of
            true -> al_cons(Conn, al_sub(http_acc_bytes(Acc), 0, httpacc_want(Acc)));
            false -> Rd = acr_tls_read(Conn, tls_ms_left(Deadline)),
            case ((Rd =:= nil orelse Rd =:= []) orelse (al_cdr(Rd) =:= eof)) of
                true -> nil;
                false -> case (al_len(al_cdr(Rd)) =:= 0) of
                    true -> case (RemEmpty =< 0) of
                        true -> nil;
                        false -> acr_https_read_req_loop(al_car(Rd), Deadline, Acc, MaxLen, al_wrap((RemEmpty - 1)))
                    end;
                    false -> Next = http_acc_push(Acc, al_cdr(Rd), MaxLen),
                    case (Next =:= nil orelse Next =:= []) of
                        true -> nil;
                        false -> acr_https_read_req_loop(al_car(Rd), Deadline, Next, MaxLen, 16)
                    end
                end
            end
        end
    end.

%% Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
% local
% !caps: (!io !fs-ro !actors !e)
% -spec acr_https_handle_conn(integer(), string(), string(), fun((#{atom() => string()}) -> #{atom() => R})) -> boolean().
acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler) ->
    Conn = tls_server_hs(Fd, tls_server_cfg(CertDer, PrivSeed), tls_deadline(10000)),
    case (Conn =:= nil orelse Conn =:= []) of
        true -> nil;
        false ->
            Rd = acr_https_read_req_loop(Conn, tls_deadline(30000), http_acc_new(), 4194304, 16),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> acr_tcp_close(tlsconnection_fd(Conn));
                false ->
                    Conn2 = al_car(Rd),
                    RespWire = build_http_resp(call_http_handler(Handler, al_cdr(Rd))),
                    Conn3 = acr_tls_write(Conn2, RespWire),
                    case (Conn3 =:= nil orelse Conn3 =:= []) of
                        true -> nil;
                        false -> acr_tls_close(Conn3)
                    end
            end
    end.

%% Make HTTPS GET request (unpinned).
% !caps: (!io !fs-ro)
% -spec acr_https_get(string(), integer(), string()) -> string() | nil.
acr_https_get(Host, Port, Path) ->
    acr_https_request(Host, Port, "GET", Path, "", 10000).

%% Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
% !caps: (!io !fs-ro)
% -spec acr_https_get_pinned(string(), integer(), string(), string()) -> string() | nil.
acr_https_get_pinned(Host, Port, Path, ExpectedPub) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_https_request_impl(Host, Port, "GET", Path, "", ExpectedPub, 10000)
    end.

%% Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
% !caps: (!io !fs-ro)
% -spec acr_https_get_ca(string(), integer(), string(), string()) -> string() | nil.
acr_https_get_ca(Host, Port, Path, CaPemOrPath) ->
    acr_https_request_ca(Host, Port, Host, "GET", Path, "", CaPemOrPath, 10000).

%% Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
%% linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
% local
% !caps: !io
% -spec acr_https_read_loop(tlsconnection(), integer(), httpacc(), integer(), integer()) -> {tlsconnection(), string()} | nil.
acr_https_read_loop(Conn, Deadline, Acc, MaxLen, RemEmpty) ->
    case ((httpacc_want(Acc) >= 0) andalso (httpacc_total(Acc) >= httpacc_want(Acc))) of
        true -> al_cons(Conn, http_acc_bytes(Acc));
        false ->
            Rd = acr_tls_read(Conn, tls_ms_left(Deadline)),
            case (Rd =:= nil orelse Rd =:= []) of
                true -> nil;
                false -> case (al_cdr(Rd) =:= eof) of
                    true -> al_cons(al_car(Rd), http_acc_bytes(Acc));
                    false -> case (al_len(al_cdr(Rd)) =:= 0) of
                        true -> case (RemEmpty =< 0) of
                            true -> nil;
                            false -> acr_https_read_loop(al_car(Rd), Deadline, Acc, MaxLen, al_wrap((RemEmpty - 1)))
                        end;
                        false -> Next = http_acc_push(Acc, al_cdr(Rd), MaxLen),
                        case (Next =:= nil orelse Next =:= []) of
                            true -> nil;
                            false -> acr_https_read_loop(al_car(Rd), Deadline, Next, MaxLen, 16)
                        end
                    end
                end
            end
    end.

%% Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
%% whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
% local
% !caps: (!io !fs-ro)
% -spec acr_https_request_impl(string(), integer(), string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_impl(Host, Port, Method, Path, Body, PinPub, TimeoutMs) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(https_wire_atom_p(Host)) andalso
        al_truthy(https_wire_atom_p(Method)) andalso
        al_truthy(https_wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Conn = case (al_len(PinPub) > 0) of
                true -> acr_tls_connect_pinned(Host, Port, PinPub, TimeoutMs);
                false -> acr_tls_connect(Host, Port, TimeoutMs)
            end,
            acr_https_request_connection(Conn, Host, Method, ReqPath, Body, Deadline)
    end.

%% Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
% local
% !caps: !io
% -spec acr_https_request_connection(tlsconnection() | nil, string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_connection(Conn, Host, Method, Path, Body, Deadline) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case ((Conn =:= nil orelse Conn =:= []) orelse
        (not (al_truthy(https_wire_atom_p(Host)) andalso
            al_truthy(https_wire_atom_p(Method)) andalso
            al_truthy(https_wire_atom_p(ReqPath))))) of
        true ->
            case (Conn =:= nil orelse Conn =:= []) of
                true -> nil;
                false ->
                    _ = acr_tcp_close(tlsconnection_fd(Conn)),
                    nil
            end;
        false ->
            Req = (Method ++ " " ++ ReqPath ++ " HTTP/1.1\r\n" ++ "Host: " ++ Host ++ "\r\n" ++ "Content-Length: " ++ number_to_string(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body),
            Conn2 = acr_tls_write(Conn, Req),
            case (Conn2 =:= nil orelse Conn2 =:= []) of
                true -> nil;
                false ->
                    RdResult = acr_https_read_loop(Conn2, Deadline, http_acc_new(), 4194304, 16),
                    case (RdResult =:= nil orelse RdResult =:= []) of
                        true ->
                            _ = acr_tcp_close(tlsconnection_fd(Conn2)),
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
% -spec acr_https_request(string(), integer(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request(Host, Port, Method, Path, Body, TimeoutMs) ->
    acr_https_request_impl(Host, Port, Method, Path, Body, "", TimeoutMs).

%% Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
% !caps: (!io !fs-ro)
% -spec acr_https_request_pinned(string(), integer(), string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_pinned(Host, Port, Method, Path, Body, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> acr_https_request_impl(Host, Port, Method, Path, Body, ExpectedPub, TimeoutMs)
    end.

%% Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
%% Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
% !caps: (!io !fs-ro)
% -spec acr_https_request_ca(string(), integer(), string(), string(), string(), string(), string(), integer()) -> string() | nil.
acr_https_request_ca(Host, Port, Sni, Method, Path, Body, CaPemOrPath, TimeoutMs) ->
    ReqPath = case (al_len(Path) > 0) of
        true -> Path;
        false -> "/"
    end,
    case (not (al_truthy(https_wire_atom_p(Host)) andalso
        al_truthy(https_wire_atom_p(Sni)) andalso
        al_truthy(https_wire_atom_p(Method)) andalso
        al_truthy(https_wire_atom_p(ReqPath)))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Pem = x509_load_ca_argument(CaPemOrPath),
            acr_https_request_connection(
                tls_connect_impl(Host, Port, tls_client_cfg(Sni, "", Pem, true), TimeoutMs),
                https_host_header(Sni),
                Method,
                ReqPath,
                Body,
                Deadline
            )
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_assert(Cond, Kind) ->
    case al_truthy(Cond) of
        true -> ok;
        false -> erlang:error({contract_failed, Kind})
    end.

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

al_sym(S) when is_list(S) -> list_to_atom(S);
al_sym(A) when is_atom(A) -> A.

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

