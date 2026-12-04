% [Alien pure view (erlang) | 195 fns, 2 structs | 39 effectful]
% effects: spawn=2
-module(acr_tls).
-export([x25519_scalarmult/2, x25519_base/1, chacha20_block/3, chacha20_encrypt/4, poly1305_mac/2, aead_encrypt/4, aead_decrypt/4, hkdf_extract/2, hkdf_expand/3, hkdf_expand_label/4, derive_secret/3, sha512/1, ed25519_sign/2, ed25519_verify/3, acr_tls_self_signed_cert/0, acr_tls_self_check/0, acr_tls_connect_pinned/4, acr_tls_connect/3, acr_tls_cert_pubkey/1, acr_tls_accept/4, acr_tls_write/2, acr_tls_read/2, acr_tls_close/1, acr_https_start/4, acr_https_port/1, acr_https_stop/1, acr_https_get/3, acr_https_get_pinned/4, acr_https_request/6, acr_https_request_pinned/7]).
-export_type([field/0, tlsrecord/0]).

%% Represent an unsigned 64-bit word as two independent fixnum lanes.
-record(word64, {hi, lo}).

%% Opaque application traffic state; use only the latest returned state for each socket.
-record(tlsconnection, {fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq}).

%% Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p.
-type field() :: list(integer()).

%% Record tuple preserves the exact transmitted header for AEAD additional data.
-type tlsrecord() :: {integer(), string(), string()}.

%% One reassembled handshake message, unconsumed data, and the next record sequence number.
%% -type tlshandshake() :: {string(), string(), word64()}.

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

%% Format a decimal length or HTTP status on the wire.
% local
% -spec number_to_string(integer()) -> string().
number_to_string(N) ->
    al_str(N).

%% Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
% local
% !caps: !fs-ro
% -spec random_uuid() -> string().
random_uuid() ->
    U = read_file("/proc/sys/kernel/random/uuid"),
    case (al_len(U) =:= 37) of
        true -> U;
        false -> error("Could not read kernel random UUID")
    end.

%% Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
% local
% !caps: !fs-ro
% -spec random32() -> string().
random32() ->
    sha256((random_uuid() ++ random_uuid() ++ random_uuid())).

%% XOR equal-length byte strings from end to front to produce a forward byte list.
% local
% -spec bytes_xor_loop(string(), string(), integer(), list(string())) -> string().
bytes_xor_loop(A, B, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false -> bytes_xor_loop(A, B, al_wrap((I - 1)), al_cons(bytes_byte((al_at(A, I) bxor al_at(B, I))), Acc))
    end.

%% XOR equal-length byte strings for the per-record nonce.
% local
% -spec bytes_xor(string(), string()) -> string().
bytes_xor(A, B) ->
    bytes_xor_loop(A, B, al_wrap((al_len(A) - 1)), nil).

%% Encode 16-bit big-endian.
% local
% -spec bytes_u16_be(integer()) -> string().
bytes_u16_be(V) ->
    (bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode 24-bit big-endian.
% local
% -spec bytes_u24_be(integer()) -> string().
bytes_u24_be(V) ->
    (bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Serialize an unsigned 32-bit word without shifting BigInts.
% local
% -spec bytes_u32_be(integer()) -> string().
bytes_u32_be(V) ->
    (bytes_byte((V bsr 24)) ++ bytes_byte((V bsr 16)) ++ bytes_byte((V bsr 8)) ++ bytes_byte(V)).

make_word64(Hi, Lo) -> #word64{hi = Hi, lo = Lo}.
word64_p(X) -> is_record(X, word64).
word64_hi(#word64{hi = Val}) -> Val.
word64_with_hi(Rec, Val) -> Rec#word64{hi = Val}.
word64_lo(#word64{lo = Val}) -> Val.
word64_with_lo(Rec, Val) -> Rec#word64{lo = Val}.

%% Serialize the two lanes most-significant first, including values beyond the fixnum range.
% local
% -spec word64_be(word64()) -> string().
word64_be(V) ->
    (bytes_u32_be(word64_hi(V)) ++ bytes_u32_be(word64_lo(V))).

%% Read 16-bit big-endian from string.
% local
% -spec u16_be_at(string(), integer()) -> integer().
u16_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Read 24-bit big-endian from string.
% local
% -spec u24_be_at(string(), integer()) -> integer().
u24_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor al_at(S, al_wrap((I + 2))))).

%% Ed25519 scalar reduction uses exact local arithmetic and crosses function boundaries as bytes.
%% Each macro evaluates its input once; field arithmetic itself uses bounded fixnums.
% @macro
exact_to_bytes32(Value) ->
    ['let*', [['number#', Value], ['radix#', 18446744073709551616], ['hi#', ['/', 'number#', 'radix#']], ['hi2#', ['/', 'hi#', 'radix#']]], [cat, ['bytes-u64', [mod, 'number#', 'radix#']], ['bytes-u64', [mod, 'hi#', 'radix#']], ['bytes-u64', [mod, 'hi2#', 'radix#']], ['bytes-u64', ['/', 'hi2#', 'radix#']]]].

%% Load four exact little-endian words, without introducing a fixnum guard on the result.
% @macro
bytes32_to_exact(Value) ->
    ['let', [['input#', Value], ['radix#', 18446744073709551616]], ['+', ['bytes-u64-at', 'input#', 0], ['*', 'radix#', ['+', ['bytes-u64-at', 'input#', 8], ['*', 'radix#', ['+', ['bytes-u64-at', 'input#', 16], ['*', 'radix#', ['bytes-u64-at', 'input#', 24]]]]]]]].

%% Mask a fixnum to the low 32 bits.
% local
% -spec u32(integer()) -> integer().
u32(X) ->
    (X band 4294967295).

%% Add words modulo 2^32 while staying in the fixnum range.
% local
% -spec u32_plus_(integer(), integer()) -> integer().
u32_plus_(A, B) ->
    u32(al_wrap((A + B))).

%% Rotate the 32-bit ChaCha word within the fixnum range.
% local
% -spec u32_rotl(integer(), integer()) -> integer().
u32_rotl(V, N) ->
    u32((al_wrap((V bsl (N band 63))) bor (V bsr (al_wrap((32 - N)) band 63)))).

%% Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
% local
% -spec zero_bytes(integer()) -> string().
zero_bytes(N) ->
    case (N =< 8) of
        true -> al_sub(bytes_u64(0), 0, N);
        false -> (bytes_u64(0) ++ zero_bytes(al_wrap((N - 8))))
    end.

%% Carry base-2^17 digits toward the high limb, wrapping the final carry at coefficient 19.
% local
% !unique: V: !i64-vec, -> !i64-vec
% -spec fp_carry(list(integer()), integer(), integer()) -> list(integer()).
fp_carry(V, I, C) ->
    case (I =:= 15) of
        true -> al_put(V, 0, al_wrap((al_at(V, 0) + al_wrap((C * 19)))));
        false ->
            X = al_wrap((al_at(V, I) + C)),
            V_1 = al_put(V, I, (X band 131071)),
            fp_carry(V_1, al_wrap((I + 1)), (X bsr 17))
    end.

%% Normalize a convolution without any secret-dependent carry termination.
% local
% !unique: V: !i64-vec
% -spec fp_normalize(list(integer())) -> list(integer()).
fp_normalize(V) ->
    V_1 = fp_carry(V, 0, 0),
    V_2 = fp_carry(V_1, 0, 0),
    fp_carry(V_2, 0, 0).

%% Add or subtract limbs, keeping the intermediate within the fixed carry-pass bounds.
% local
% !unique: V: !i64-vec
% -spec fp_addsub(field(), field(), integer(), list(integer()), integer()) -> field().
fp_addsub(A, B, Sign, V, I) ->
    case (I =:= 15) of
        true -> fp_normalize(V);
        false ->
            X = al_wrap((al_at(A, I) + al_wrap((Sign * al_at(B, I))))),
            V_1 = al_put(V, I, X),
            fp_addsub(A, B, Sign, V_1, al_wrap((I + 1)))
    end.

%% Add two field elements modulo p.
% local
% -spec fp_add(field(), field()) -> field().
fp_add(A, B) ->
    fp_addsub(A, B, 1, al_vec(lists:duplicate(15, 0)), 0).

%% Subtract two field elements modulo p.
% local
% -spec fp_sub(field(), field()) -> field().
fp_sub(A, B) ->
    fp_addsub(A, B, -1, al_vec(lists:duplicate(15, 0)), 0).

%% Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
%% Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
% local
% -spec fp_mul(field(), field()) -> field().
fp_mul(A, B) ->
    A0 = al_at(A, 0),
    A1 = al_at(A, 1),
    A2 = al_at(A, 2),
    A3 = al_at(A, 3),
    A4 = al_at(A, 4),
    A5 = al_at(A, 5),
    A6 = al_at(A, 6),
    A7 = al_at(A, 7),
    A8 = al_at(A, 8),
    A9 = al_at(A, 9),
    A10 = al_at(A, 10),
    A11 = al_at(A, 11),
    A12 = al_at(A, 12),
    A13 = al_at(A, 13),
    A14 = al_at(A, 14),
    B0 = al_at(B, 0),
    B1 = al_at(B, 1),
    B2 = al_at(B, 2),
    B3 = al_at(B, 3),
    B4 = al_at(B, 4),
    B5 = al_at(B, 5),
    B6 = al_at(B, 6),
    B7 = al_at(B, 7),
    B8 = al_at(B, 8),
    B9 = al_at(B, 9),
    B10 = al_at(B, 10),
    B11 = al_at(B, 11),
    B12 = al_at(B, 12),
    B13 = al_at(B, 13),
    B14 = al_at(B, 14),
    V = al_vec([
    al_wrap((al_wrap((A0 * B0)) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A1 * B14)) + al_wrap((al_wrap((A2 * B13)) + al_wrap((A3 * B12)))))) + al_wrap((al_wrap((al_wrap((A4 * B11)) + al_wrap((A5 * B10)))) + al_wrap((al_wrap((A6 * B9)) + al_wrap((A7 * B8)))))))) + al_wrap((al_wrap((al_wrap((A8 * B7)) + al_wrap((al_wrap((A9 * B6)) + al_wrap((A10 * B5)))))) + al_wrap((al_wrap((al_wrap((A11 * B4)) + al_wrap((A12 * B3)))) + al_wrap((al_wrap((A13 * B2)) + al_wrap((A14 * B1)))))))))))))),
    al_wrap((al_wrap((al_wrap((A0 * B1)) + al_wrap((A1 * B0)))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A2 * B14)) + al_wrap((al_wrap((A3 * B13)) + al_wrap((A4 * B12)))))) + al_wrap((al_wrap((A5 * B11)) + al_wrap((al_wrap((A6 * B10)) + al_wrap((A7 * B9)))))))) + al_wrap((al_wrap((al_wrap((A8 * B8)) + al_wrap((al_wrap((A9 * B7)) + al_wrap((A10 * B6)))))) + al_wrap((al_wrap((al_wrap((A11 * B5)) + al_wrap((A12 * B4)))) + al_wrap((al_wrap((A13 * B3)) + al_wrap((A14 * B2)))))))))))))),
    al_wrap((al_wrap((al_wrap((A0 * B2)) + al_wrap((al_wrap((A1 * B1)) + al_wrap((A2 * B0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A3 * B14)) + al_wrap((al_wrap((A4 * B13)) + al_wrap((A5 * B12)))))) + al_wrap((al_wrap((A6 * B11)) + al_wrap((al_wrap((A7 * B10)) + al_wrap((A8 * B9)))))))) + al_wrap((al_wrap((al_wrap((A9 * B8)) + al_wrap((al_wrap((A10 * B7)) + al_wrap((A11 * B6)))))) + al_wrap((al_wrap((A12 * B5)) + al_wrap((al_wrap((A13 * B4)) + al_wrap((A14 * B3)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B3)) + al_wrap((A1 * B2)))) + al_wrap((al_wrap((A2 * B1)) + al_wrap((A3 * B0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A4 * B14)) + al_wrap((A5 * B13)))) + al_wrap((al_wrap((A6 * B12)) + al_wrap((al_wrap((A7 * B11)) + al_wrap((A8 * B10)))))))) + al_wrap((al_wrap((al_wrap((A9 * B9)) + al_wrap((al_wrap((A10 * B8)) + al_wrap((A11 * B7)))))) + al_wrap((al_wrap((A12 * B6)) + al_wrap((al_wrap((A13 * B5)) + al_wrap((A14 * B4)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B4)) + al_wrap((A1 * B3)))) + al_wrap((al_wrap((A2 * B2)) + al_wrap((al_wrap((A3 * B1)) + al_wrap((A4 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A5 * B14)) + al_wrap((A6 * B13)))) + al_wrap((al_wrap((A7 * B12)) + al_wrap((al_wrap((A8 * B11)) + al_wrap((A9 * B10)))))))) + al_wrap((al_wrap((al_wrap((A10 * B9)) + al_wrap((A11 * B8)))) + al_wrap((al_wrap((A12 * B7)) + al_wrap((al_wrap((A13 * B6)) + al_wrap((A14 * B5)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B5)) + al_wrap((al_wrap((A1 * B4)) + al_wrap((A2 * B3)))))) + al_wrap((al_wrap((A3 * B2)) + al_wrap((al_wrap((A4 * B1)) + al_wrap((A5 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A6 * B14)) + al_wrap((A7 * B13)))) + al_wrap((al_wrap((A8 * B12)) + al_wrap((A9 * B11)))))) + al_wrap((al_wrap((al_wrap((A10 * B10)) + al_wrap((A11 * B9)))) + al_wrap((al_wrap((A12 * B8)) + al_wrap((al_wrap((A13 * B7)) + al_wrap((A14 * B6)))))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B6)) + al_wrap((al_wrap((A1 * B5)) + al_wrap((A2 * B4)))))) + al_wrap((al_wrap((al_wrap((A3 * B3)) + al_wrap((A4 * B2)))) + al_wrap((al_wrap((A5 * B1)) + al_wrap((A6 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((A7 * B14)) + al_wrap((A8 * B13)))) + al_wrap((al_wrap((A9 * B12)) + al_wrap((A10 * B11)))))) + al_wrap((al_wrap((al_wrap((A11 * B10)) + al_wrap((A12 * B9)))) + al_wrap((al_wrap((A13 * B8)) + al_wrap((A14 * B7)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B7)) + al_wrap((A1 * B6)))) + al_wrap((al_wrap((A2 * B5)) + al_wrap((A3 * B4)))))) + al_wrap((al_wrap((al_wrap((A4 * B3)) + al_wrap((A5 * B2)))) + al_wrap((al_wrap((A6 * B1)) + al_wrap((A7 * B0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A8 * B14)) + al_wrap((al_wrap((A9 * B13)) + al_wrap((A10 * B12)))))) + al_wrap((al_wrap((al_wrap((A11 * B11)) + al_wrap((A12 * B10)))) + al_wrap((al_wrap((A13 * B9)) + al_wrap((A14 * B8)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B8)) + al_wrap((A1 * B7)))) + al_wrap((al_wrap((A2 * B6)) + al_wrap((A3 * B5)))))) + al_wrap((al_wrap((al_wrap((A4 * B4)) + al_wrap((A5 * B3)))) + al_wrap((al_wrap((A6 * B2)) + al_wrap((al_wrap((A7 * B1)) + al_wrap((A8 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A9 * B14)) + al_wrap((al_wrap((A10 * B13)) + al_wrap((A11 * B12)))))) + al_wrap((al_wrap((A12 * B11)) + al_wrap((al_wrap((A13 * B10)) + al_wrap((A14 * B9)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B9)) + al_wrap((A1 * B8)))) + al_wrap((al_wrap((A2 * B7)) + al_wrap((al_wrap((A3 * B6)) + al_wrap((A4 * B5)))))))) + al_wrap((al_wrap((al_wrap((A5 * B4)) + al_wrap((A6 * B3)))) + al_wrap((al_wrap((A7 * B2)) + al_wrap((al_wrap((A8 * B1)) + al_wrap((A9 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A10 * B14)) + al_wrap((A11 * B13)))) + al_wrap((al_wrap((A12 * B12)) + al_wrap((al_wrap((A13 * B11)) + al_wrap((A14 * B10)))))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B10)) + al_wrap((A1 * B9)))) + al_wrap((al_wrap((A2 * B8)) + al_wrap((al_wrap((A3 * B7)) + al_wrap((A4 * B6)))))))) + al_wrap((al_wrap((al_wrap((A5 * B5)) + al_wrap((al_wrap((A6 * B4)) + al_wrap((A7 * B3)))))) + al_wrap((al_wrap((A8 * B2)) + al_wrap((al_wrap((A9 * B1)) + al_wrap((A10 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((A11 * B14)) + al_wrap((A12 * B13)))) + al_wrap((al_wrap((A13 * B12)) + al_wrap((A14 * B11)))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B11)) + al_wrap((al_wrap((A1 * B10)) + al_wrap((A2 * B9)))))) + al_wrap((al_wrap((A3 * B8)) + al_wrap((al_wrap((A4 * B7)) + al_wrap((A5 * B6)))))))) + al_wrap((al_wrap((al_wrap((A6 * B5)) + al_wrap((al_wrap((A7 * B4)) + al_wrap((A8 * B3)))))) + al_wrap((al_wrap((A9 * B2)) + al_wrap((al_wrap((A10 * B1)) + al_wrap((A11 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((A12 * B14)) + al_wrap((al_wrap((A13 * B13)) + al_wrap((A14 * B12)))))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B12)) + al_wrap((al_wrap((A1 * B11)) + al_wrap((A2 * B10)))))) + al_wrap((al_wrap((A3 * B9)) + al_wrap((al_wrap((A4 * B8)) + al_wrap((A5 * B7)))))))) + al_wrap((al_wrap((al_wrap((A6 * B6)) + al_wrap((al_wrap((A7 * B5)) + al_wrap((A8 * B4)))))) + al_wrap((al_wrap((al_wrap((A9 * B3)) + al_wrap((A10 * B2)))) + al_wrap((al_wrap((A11 * B1)) + al_wrap((A12 * B0)))))))))) + al_wrap((19 * al_wrap((al_wrap((A13 * B14)) + al_wrap((A14 * B13)))))))),
    al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((A0 * B13)) + al_wrap((al_wrap((A1 * B12)) + al_wrap((A2 * B11)))))) + al_wrap((al_wrap((al_wrap((A3 * B10)) + al_wrap((A4 * B9)))) + al_wrap((al_wrap((A5 * B8)) + al_wrap((A6 * B7)))))))) + al_wrap((al_wrap((al_wrap((A7 * B6)) + al_wrap((al_wrap((A8 * B5)) + al_wrap((A9 * B4)))))) + al_wrap((al_wrap((al_wrap((A10 * B3)) + al_wrap((A11 * B2)))) + al_wrap((al_wrap((A12 * B1)) + al_wrap((A13 * B0)))))))))) + al_wrap((19 * al_wrap((A14 * B14)))))),
    al_wrap((al_wrap((al_wrap((al_wrap((A0 * B14)) + al_wrap((al_wrap((A1 * B13)) + al_wrap((A2 * B12)))))) + al_wrap((al_wrap((al_wrap((A3 * B11)) + al_wrap((A4 * B10)))) + al_wrap((al_wrap((A5 * B9)) + al_wrap((A6 * B8)))))))) + al_wrap((al_wrap((al_wrap((al_wrap((A7 * B7)) + al_wrap((A8 * B6)))) + al_wrap((al_wrap((A9 * B5)) + al_wrap((A10 * B4)))))) + al_wrap((al_wrap((al_wrap((A11 * B3)) + al_wrap((A12 * B2)))) + al_wrap((al_wrap((A13 * B1)) + al_wrap((A14 * B0))))))))))
]),
    fp_normalize(V).

%% Multiply by the public Montgomery coefficient without a full convolution.
% local
% !unique: V: !i64-vec
% -spec fp_scale_loop(field(), integer(), list(integer()), integer()) -> field().
fp_scale_loop(A, K, V, I) ->
    case (I =:= 15) of
        true -> fp_normalize(V);
        false ->
            V_1 = al_put(V, I, al_wrap((K * al_at(A, I)))),
            fp_scale_loop(A, K, V_1, al_wrap((I + 1)))
    end.

%% Build the public field constants smaller than one limb.
% local
% -spec fp_small(integer()) -> field().
fp_small(X) ->
    al_put(al_vec(lists:duplicate(15, 0)), 0, X).

%% Load successive 17-bit little-endian digits, ignoring bit 255.
% local
% !unique: V: !i64-vec
% -spec fp_load(string(), integer(), list(integer())) -> field().
fp_load(S, I, V) ->
    case (I =:= 15) of
        true -> V;
        false ->
            Bit = al_wrap((I * 17)),
            Off = (Bit bsr 3),
            X = (al_at(S, Off) bor (al_wrap((al_at(S, al_wrap((Off + 1))) bsl 8)) bor al_wrap((al_at(S, al_wrap((Off + 2))) bsl 16)))),
            V_1 = al_put(V, I, ((X bsr ((Bit band 7) band 63)) band 131071)),
            fp_load(S, al_wrap((I + 1)), V_1)
    end.

%% Evaluate whether every limb above limb zero is all ones, without early exits.
% local
% -spec fp_high_difference(field(), integer(), integer()) -> integer().
fp_high_difference(V, I, D) ->
    case (I =:= 15) of
        true -> D;
        false -> fp_high_difference(V, al_wrap((I + 1)), (D bor (al_at(V, I) bxor 131071)))
    end.

%% Serialize the field value one byte at a time; the subtraction mask selects v or v-p.
% local
% -spec fp_store(field(), integer(), integer(), integer(), list(string())) -> string().
fp_store(V, Low, HighMask, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false ->
            Bit = al_wrap((I * 8)),
            J = al_wrap(al_div(Bit, 17)),
            Shift = al_mod(Bit, 17),
            A = case (J =:= 0) of
                true -> Low;
                false -> (HighMask band al_at(V, J))
            end,
            B = case (J =:= 14) of
                true -> 0;
                false -> (HighMask band al_at(V, al_wrap((J + 1))))
            end,
            X = (A bor al_wrap((B bsl 17))),
            fp_store(V, Low, HighMask, al_wrap((I - 1)), al_cons(bytes_byte((X bsr (Shift band 63))), Acc))
    end.

%% Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17.
% local
% -spec fp_to_bytes(field()) -> string().
fp_to_bytes(V) ->
    Lo = al_at(V, 0),
    SubMask = ((al_wrap((fp_high_difference(V, 1, 0) - 1)) bsr 17) band al_wrap((-(al_wrap((Lo + 19)) bsr 17)))),
    Low = al_wrap((Lo - (SubMask band 131053))),
    fp_store(V, Low, (SubMask bxor -1), 31, nil).

%% Public curve-point validation compares canonical field encodings.
% local
% -spec fp_eq(field(), field()) -> boolean().
fp_eq(A, B) ->
    (fp_to_bytes(A) =:= fp_to_bytes(B)).

%% Select complete field coordinates with a mask, not a branch on an X25519 scalar bit.
% local
% !unique: V: !i64-vec
% -spec fp_select_loop(field(), field(), integer(), list(integer()), integer()) -> field().
fp_select_loop(A, B, Mask, V, I) ->
    case (I =:= 15) of
        true -> V;
        false ->
            X = al_at(A, I),
            Y = al_at(B, I),
            V_1 = al_put(V, I, (X bxor (Mask band (X bxor Y)))),
            fp_select_loop(A, B, Mask, V_1, al_wrap((I + 1)))
    end.

%% Keep the first coordinate for bit zero or the second for bit one.
% local
% -spec fp_select(field(), field(), integer()) -> field().
fp_select(A, B, Bit) ->
    fp_select_loop(A, B, al_wrap((-Bit)), al_vec(lists:duplicate(15, 0)), 0).

%% Repeated squares over a fixed field exponent or addition-chain segment.
% local
% -spec fp_squares(field(), integer()) -> field().
fp_squares(A, Count) ->
    case (Count =:= 0) of
        true -> A;
        false -> fp_squares(fp_mul(A, A), al_wrap((Count - 1)))
    end.

%% Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
% local
% -spec fp_chain250(field()) -> {field(), field()}.
fp_chain250(Z) ->
    Z2 = fp_mul(Z, Z),
    Z8 = fp_squares(Z2, 2),
    Z9 = fp_mul(Z, Z8),
    Z11 = fp_mul(Z2, Z9),
    P5 = fp_mul(fp_mul(Z11, Z11), Z9),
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

%% Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
% local
% -spec scalar_bit(string(), integer()) -> integer().
scalar_bit(S, I) ->
    ((al_at(S, (I bsr 3)) bsr ((I band 7) band 63)) band 1).

%% Clear the low three bits and top bit, then set bit 254 (RFC 7748).
% local
% -spec x25519_clamp_scalar(string()) -> string().
x25519_clamp_scalar(K) ->
    (bytes_byte((al_at(K, 0) band 248)) ++ al_sub(K, 1, 31) ++ bytes_byte(((al_at(K, 31) band 127) bor 64))).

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
            Aa = fp_mul(A, A),
            B = fp_sub(Nx2, Nz2),
            Bb = fp_mul(B, B),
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
                fp_mul(E, fp_add(Aa, fp_scale_loop(E, 121665, al_vec(lists:duplicate(15, 0)), 0))),
                fp_mul(Sum, Sum),
                fp_mul(U, fp_mul(Diff, Diff)),
                Bit
            )
    end.

%% Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
% -spec x25519_scalarmult(string(), string()) -> string().
x25519_scalarmult(K, U) ->
    case ((not (al_len(K) =:= 32)) orelse (not (al_len(U) =:= 32))) of
        true -> error("X25519 requires 32-byte inputs");
        false ->
            Coord = fp_load(U, 0, al_vec(lists:duplicate(15, 0))),
            x25519_ladder(x25519_clamp_scalar(K), Coord, 254, fp_small(1), fp_small(0), Coord, fp_small(1), 0)
    end.

%% X25519 base-point multiplication (u = 9).
% -spec x25519_base(string()) -> string().
x25519_base(K) ->
    Base9 = (bytes_byte(9) ++ zero_bytes(31)),
    x25519_scalarmult(K, Base9).

%% Update one ChaCha20 quarter-round in a uniquely owned, packed state.
% local
% !unique: S: !i64-vec, -> !i64-vec
% -spec qr_state(list(integer()), integer(), integer(), integer(), integer()) -> list(integer()).
qr_state(S, A, B, C, D) ->
    X = al_at(S, A),
    Y = al_at(S, B),
    Z = al_at(S, C),
    W = al_at(S, D),
    X_1 = u32_plus_(X, Y),
    W_1 = u32_rotl((W bxor X_1), 16),
    Z_1 = u32_plus_(Z, W_1),
    Y_1 = u32_rotl((Y bxor Z_1), 12),
    X_2 = u32_plus_(X_1, Y_1),
    W_2 = u32_rotl((W_1 bxor X_2), 8),
    Z_2 = u32_plus_(Z_1, W_2),
    Y_2 = u32_rotl((Y_1 bxor Z_2), 7),
    i64_vec_set(i64_vec_set(i64_vec_set(i64_vec_set(S, A, X_2), B, Y_2), C, Z_2), D, W_2).

%% Pack constants, key, counter and nonce into the RFC 8439 layout.
% local
% !unique: -> !i64-vec
% -spec chacha20_init_state(string(), integer(), string()) -> list(integer()).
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

%% Apply ten column/diagonal double rounds without allocating intermediate states.
% local
% !unique: S: !i64-vec, -> !i64-vec
% -spec chacha20_rounds(integer(), list(integer())) -> list(integer()).
chacha20_rounds(R, S) ->
    case (R =:= 10) of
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
            chacha20_rounds(al_wrap((R + 1)), S_8)
    end.

%% Add the initial state back into the mixed state and serialize little-endian.
% local
% -spec chacha20_serialize(list(integer()), list(integer()), integer(), list(string())) -> string().
chacha20_serialize(Init, Mixed, I, Acc) ->
    case (I =:= 16) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            chacha20_serialize(
                Init,
                Mixed,
                al_wrap((I + 1)),
                al_cons(bytes_u32(u32_plus_(al_at(Init, I), al_at(Mixed, I))), Acc)
            )
    end.

%% Produce a block after the caller has checked key, nonce and counter bounds.
% local
% -spec chacha20_block_core(string(), integer(), string()) -> string().
chacha20_block_core(Key, Counter, Nonce) ->
    chacha20_serialize(
        chacha20_init_state(Key, Counter, Nonce),
        chacha20_rounds(0, chacha20_init_state(Key, Counter, Nonce)),
        0,
        nil
    ).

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

%% XOR four stream bytes at a time, using byte-sized work only for the final short word.
% local
% -spec chacha20_xor_block(string(), string(), integer(), integer(), integer(), list(string())) -> list(string()).
chacha20_xor_block(Data, Block, Off, I, N, Acc) ->
    case (I >= N) of
        true -> Acc;
        false -> case (al_wrap((I + 4)) =< N) of
            true -> chacha20_xor_block(
                Data,
                Block,
                al_wrap((Off + 4)),
                al_wrap((I + 4)),
                N,
                al_cons(bytes_u32((bytes_u32_at(Data, Off) bxor bytes_u32_at(Block, I))), Acc)
            );
            false -> chacha20_xor_block(
                Data,
                Block,
                al_wrap((Off + 1)),
                al_wrap((I + 1)),
                N,
                al_cons(bytes_byte((al_at(Data, Off) bxor al_at(Block, I))), Acc)
            )
        end
    end.

%% Encrypt/decrypt without slicing or copying each input block.
% local
% -spec chacha20_stream(string(), integer(), string(), string(), integer(), list(string())) -> string().
chacha20_stream(Key, Ctr, Nonce, Data, Off, Acc) ->
    Rem = al_wrap((al_len(Data) - Off)),
    case (Rem =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            chacha20_stream(
                Key,
                al_wrap((Ctr + 1)),
                Nonce,
                Data,
                al_wrap((Off + 64)),
                chacha20_xor_block(
                    Data,
                    chacha20_block_core(Key, Ctr, Nonce),
                    Off,
                    0,
                    case (Rem < 64) of
                        true -> Rem;
                        false -> 64
                    end,
                    Acc
                )
            )
    end.

%% Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
% -spec chacha20_encrypt(string(), integer(), string(), string()) -> string().
chacha20_encrypt(Key, Counter, Nonce, Plaintext) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, al_len(Plaintext))) of
        true -> chacha20_stream(Key, Counter, Nonce, Plaintext, 0, nil);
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

%% Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58.
% local
% -spec poly1305_loop(string(), string(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
poly1305_loop(Key, Msg, I, R0, R1, R2, R3, R4, H0, H1, H2, H3, H4) ->
    Remaining = al_wrap((al_len(Msg) - I)),
    case (Remaining =< 0) of
        true -> poly1305_finish(Key, H0, H1, H2, H3, H4);
        false ->
            Mask = 67108863,
            Full = (Remaining >= 16),
            Block = case al_truthy(Full) of
                true -> Msg;
                false -> (al_sub(Msg, I, al_len(Msg)) ++ bytes_u64(1) ++ bytes_u64(0))
            end,
            Off = case al_truthy(Full) of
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
            )
    end.

%% Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
% -spec poly1305_mac(string(), string()) -> string().
poly1305_mac(Key, Msg) ->
    case (not (al_len(Key) =:= 32)) of
        true -> error("Poly1305 requires a 32-byte key");
        false ->
            poly1305_loop(
                Key,
                Msg,
                0,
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
            )
    end.

%% Pad to 16-byte boundary.
% local
% -spec aead_pad16(string()) -> string().
aead_pad16(Data) ->
    Rem = al_mod(al_len(Data), 16),
    case (Rem == 0) of
        true -> "";
        false -> zero_bytes(al_wrap((16 - al_int(Rem))))
    end.

%% Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
% local
% -spec aead_construct(string(), string()) -> string().
aead_construct(Aad, Ct) ->
    (Aad ++ aead_pad16(Aad) ++ Ct ++ aead_pad16(Ct) ++ bytes_u64(al_len(Aad)) ++ bytes_u64(al_len(Ct))).

%% AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
% -spec aead_encrypt(string(), string(), string(), string()) -> string().
aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    PolyKey = al_sub(chacha20_block(Key, 0, Nonce), 0, 32),
    Ct = chacha20_encrypt(Key, 1, Nonce, Plaintext),
    _Th1 = Ct,
    _Th2 = aead_construct(Aad, _Th1),
    _Th3 = poly1305_mac(PolyKey, _Th2),
    (Ct ++ _Th3).

%% AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
% -spec aead_decrypt(string(), string(), string(), string()) -> string() | nil.
aead_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(chacha20_inputs_ok(Key, 1, Nonce, al_wrap((Total - 16)))))) of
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
% -spec hkdf_extract(string(), string()) -> string().
hkdf_extract(Salt, Ikm) ->
    hmac_sha256(Salt, Ikm).

%% Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
% local
% -spec hkdf_expand_loop(string(), string(), integer(), integer(), string(), string()) -> string().
hkdf_expand_loop(Prk, Info, N, I, Prev, Acc) ->
    case (al_len(Acc) >= N) of
        true -> al_sub(Acc, 0, N);
        false ->
            Block = hmac_sha256(Prk, (Prev ++ Info ++ bytes_byte(I))),
            hkdf_expand_loop(Prk, Info, N, al_wrap((I + 1)), Block, (Acc ++ Block))
    end.

%% Expand up to 255 SHA-256 blocks as required by RFC 5869.
% -spec hkdf_expand(string(), string(), integer()) -> string().
hkdf_expand(Prk, Info, Length) ->
    case ((Length < 0) orelse (Length > 8160)) of
        true -> error("Invalid HKDF output length");
        false -> hkdf_expand_loop(Prk, Info, Length, 1, "", "")
    end.

%% Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
% -spec hkdf_expand_label(string(), string(), string(), integer()) -> string().
hkdf_expand_label(Secret, Label, Context, Length) ->
    TlsLabel = ("tls13 " ++ Label),
    case ((Label =:= "") orelse
        (al_len(TlsLabel) > 255) orelse
        (al_len(Context) > 255) orelse
        (Length < 0) orelse
        (Length > 8160)) of
        true -> error("Invalid TLS HKDF label or length");
        false ->
            hkdf_expand(
                Secret,
                (bytes_u16_be(Length) ++ bytes_byte(al_len(TlsLabel)) ++ TlsLabel ++ bytes_byte(al_len(Context)) ++ Context),
                Length
            )
    end.

%% Derive-Secret for TLS 1.3 key schedule.
% -spec derive_secret(string(), string(), string()) -> string().
derive_secret(Secret, Label, Messages) ->
    hkdf_expand_label(Secret, Label, sha256(Messages), 32).

%% 32 zero bytes for HKDF inputs.
% local
% -spec zero_key() -> string().
zero_key() ->
    zero_bytes(32).

%% Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash.
% local
% -spec tls13_derive_hs_secrets(string(), string()) -> #{atom() => string()}.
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
% -spec tls13_derive_app_secrets(string(), string()) -> #{atom() => string()}.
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
% -spec tls13_finished_verify(string(), string()) -> string().
tls13_finished_verify(BaseKey, Th) ->
    Fk = hkdf_expand_label(BaseKey, "finished", "", 32),
    hmac_sha256(Fk, Th).

%% Add two SHA-512 words, propagating the low-lane carry before truncating.
% local
% -spec word64_add(word64(), word64()) -> word64().
word64_add(A, B) ->
    Lo = al_wrap((word64_lo(A) + word64_lo(B))),
    make_word64(u32(al_wrap((al_wrap((word64_hi(A) + word64_hi(B))) + (Lo bsr 32)))), u32(Lo)).

%% Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
% local
% -spec word64_rotr(word64(), integer()) -> word64().
word64_rotr(V, N) ->
    Lo = word64_lo(V),
    Hi = word64_hi(V),
    A = case (N < 32) of
        true -> Hi;
        false -> Lo
    end,
    B = case (N < 32) of
        true -> Lo;
        false -> Hi
    end,
    K = (N band 31),
    make_word64(
        u32(((A bsr (K band 63)) bor al_wrap((B bsl (al_wrap((32 - K)) band 63))))),
        u32(((B bsr (K band 63)) bor al_wrap((A bsl (al_wrap((32 - K)) band 63)))))
    ).

%% Shift by the public schedule count, which is always strictly between zero and 32.
% local
% -spec word64_shr(word64(), integer()) -> word64().
word64_shr(V, N) ->
    make_word64(
        (word64_hi(V) bsr (N band 63)),
        u32(((word64_lo(V) bsr (N band 63)) bor al_wrap((word64_hi(V) bsl (al_wrap((32 - N)) band 63)))))
    ).

%% XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
% local
% -spec word64_xor3(word64(), word64(), word64()) -> word64().
word64_xor3(A, B, C) ->
    make_word64(
        ((word64_hi(A) bxor word64_hi(B)) bxor word64_hi(C)),
        ((word64_lo(A) bxor word64_lo(B)) bxor word64_lo(C))
    ).

%% Select y or z bitwise with x as the per-lane mask.
% local
% -spec choose32(integer(), integer(), integer()) -> integer().
choose32(X, Y, Z) ->
    (Z bxor (X band (Y bxor Z))).

%% Apply SHA-512's choose operation independently to the two lanes.
% local
% -spec sha512_ch(word64(), word64(), word64()) -> word64().
sha512_ch(X, Y, Z) ->
    make_word64(
        choose32(word64_hi(X), word64_hi(Y), word64_hi(Z)),
        choose32(word64_lo(X), word64_lo(Y), word64_lo(Z))
    ).

%% Take the majority of three bits in parallel across a lane.
% local
% -spec majority32(integer(), integer(), integer()) -> integer().
majority32(X, Y, Z) ->
    ((X band Y) bor ((X bor Y) band Z)).

%% Apply SHA-512's majority operation independently to the two lanes.
% local
% -spec sha512_maj(word64(), word64(), word64()) -> word64().
sha512_maj(X, Y, Z) ->
    make_word64(
        majority32(word64_hi(X), word64_hi(Y), word64_hi(Z)),
        majority32(word64_lo(X), word64_lo(Y), word64_lo(Z))
    ).

%% SHA-512 lowercase sigma0 combines shifts used by the message schedule.
% local
% -spec sha512_s0(word64()) -> word64().
sha512_s0(X) ->
    word64_xor3(word64_rotr(X, 1), word64_rotr(X, 8), word64_shr(X, 7)).

%% SHA-512 lowercase sigma1 combines shifts used by the message schedule.
% local
% -spec sha512_s1(word64()) -> word64().
sha512_s1(X) ->
    word64_xor3(word64_rotr(X, 19), word64_rotr(X, 61), word64_shr(X, 6)).

%% SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
% local
% -spec sha512_cap_s0(word64()) -> word64().
sha512_cap_s0(X) ->
    word64_xor3(word64_rotr(X, 28), word64_rotr(X, 34), word64_rotr(X, 39)).

%% SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
% local
% -spec sha512_cap_s1(word64()) -> word64().
sha512_cap_s1(X) ->
    word64_xor3(word64_rotr(X, 14), word64_rotr(X, 18), word64_rotr(X, 41)).

%% Read a 32-bit word in SHA-512's big-endian wire order.
% local
% -spec u32_be_at(string(), integer()) -> integer().
u32_be_at(S, I) ->
    (al_wrap((u16_be_at(S, I) bsl 16)) bor u16_be_at(S, al_wrap((I + 2)))).

%% Read a full packed word without needing an unsigned integer type.
% local
% -spec get_u64_be(string(), integer()) -> word64().
get_u64_be(S, I) ->
    make_word64(u32_be_at(S, I), u32_be_at(S, al_wrap((I + 4)))).

%% SHA-512 round constants.
% local
% -spec sha512_k() -> list(word64()).
sha512_k() ->
    al_vec([
        make_word64(1116352408, 3609767458),
        make_word64(1899447441, 602891725),
        make_word64(3049323471, 3964484399),
        make_word64(3921009573, 2173295548),
        make_word64(961987163, 4081628472),
        make_word64(1508970993, 3053834265),
        make_word64(2453635748, 2937671579),
        make_word64(2870763221, 3664609560),
        make_word64(3624381080, 2734883394),
        make_word64(310598401, 1164996542),
        make_word64(607225278, 1323610764),
        make_word64(1426881987, 3590304994),
        make_word64(1925078388, 4068182383),
        make_word64(2162078206, 991336113),
        make_word64(2614888103, 633803317),
        make_word64(3248222580, 3479774868),
        make_word64(3835390401, 2666613458),
        make_word64(4022224774, 944711139),
        make_word64(264347078, 2341262773),
        make_word64(604807628, 2007800933),
        make_word64(770255983, 1495990901),
        make_word64(1249150122, 1856431235),
        make_word64(1555081692, 3175218132),
        make_word64(1996064986, 2198950837),
        make_word64(2554220882, 3999719339),
        make_word64(2821834349, 766784016),
        make_word64(2952996808, 2566594879),
        make_word64(3210313671, 3203337956),
        make_word64(3336571891, 1034457026),
        make_word64(3584528711, 2466948901),
        make_word64(113926993, 3758326383),
        make_word64(338241895, 168717936),
        make_word64(666307205, 1188179964),
        make_word64(773529912, 1546045734),
        make_word64(1294757372, 1522805485),
        make_word64(1396182291, 2643833823),
        make_word64(1695183700, 2343527390),
        make_word64(1986661051, 1014477480),
        make_word64(2177026350, 1206759142),
        make_word64(2456956037, 344077627),
        make_word64(2730485921, 1290863460),
        make_word64(2820302411, 3158454273),
        make_word64(3259730800, 3505952657),
        make_word64(3345764771, 106217008),
        make_word64(3516065817, 3606008344),
        make_word64(3600352804, 1432725776),
        make_word64(4094571909, 1467031594),
        make_word64(275423344, 851169720),
        make_word64(430227734, 3100823752),
        make_word64(506948616, 1363258195),
        make_word64(659060556, 3750685593),
        make_word64(883997877, 3785050280),
        make_word64(958139571, 3318307427),
        make_word64(1322822218, 3812723403),
        make_word64(1537002063, 2003034995),
        make_word64(1747873779, 3602036899),
        make_word64(1955562222, 1575990012),
        make_word64(2024104815, 1125592928),
        make_word64(2227730452, 2716904306),
        make_word64(2361852424, 442776044),
        make_word64(2428436474, 593698344),
        make_word64(2756734187, 3733110249),
        make_word64(3204031479, 2999351573),
        make_word64(3329325298, 3815920427),
        make_word64(3391569614, 3928383900),
        make_word64(3515267271, 566280711),
        make_word64(3940187606, 3454069534),
        make_word64(4118630271, 4000239992),
        make_word64(116418474, 1914138554),
        make_word64(174292421, 2731055270),
        make_word64(289380356, 3203993006),
        make_word64(460393269, 320620315),
        make_word64(685471733, 587496836),
        make_word64(852142971, 1086792851),
        make_word64(1017036298, 365543100),
        make_word64(1126000580, 2618297676),
        make_word64(1288033470, 3409855158),
        make_word64(1501505948, 4234509866),
        make_word64(1607167915, 987167468),
        make_word64(1816402316, 1246189591)
    ]).

%% SHA-512 initial hash values.
% local
% -spec sha512_h0() -> list(word64()).
sha512_h0() ->
    al_vec([
        make_word64(1779033703, 4089235720),
        make_word64(3144134277, 2227873595),
        make_word64(1013904242, 4271175723),
        make_word64(2773480762, 1595750129),
        make_word64(1359893119, 2917565137),
        make_word64(2600822924, 725511199),
        make_word64(528734635, 4215389547),
        make_word64(1541459225, 327033209)
    ]).

%% Pad message for SHA-512.
% local
% -spec sha512_pad(string()) -> string().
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
    Padded_2 = (Padded_1 ++ bytes_u64(0) ++ bytes_u32_be(al_div(MlBits, 4294967296)) ++ bytes_u32_be(al_mod(MlBits, 4294967296))),
    Padded_2.

%% Fill the 80-word message schedule, with the first 16 words loaded from the block.
% local
% -spec sha512_schedule(string(), integer(), integer(), list(word64())) -> list(word64()).
sha512_schedule(Msg, Off, I, W) ->
    case (I =:= 80) of
        true -> W;
        false ->
            X = case (I < 16) of
                true -> get_u64_be(Msg, al_wrap((Off + al_wrap((I * 8)))));
                false ->
                    word64_add(
                        word64_add(sha512_s1(al_at(W, al_wrap((I - 2)))), al_at(W, al_wrap((I - 7)))),
                        word64_add(sha512_s0(al_at(W, al_wrap((I - 15)))), al_at(W, al_wrap((I - 16))))
                    )
            end,
            sha512_schedule(Msg, Off, al_wrap((I + 1)), al_put(W, I, X))
    end.

%% Compress 80 rounds, then add the chaining state modulo 2^64.
% local
% -spec sha512_rounds(list(word64()), list(word64()), list(word64()), integer(), word64(), word64(), word64(), word64(), word64(), word64(), word64(), word64()) -> list(word64()).
sha512_rounds(K, W, H, I, A, B, C, D, E, F, G, Hh) ->
    case (I =:= 80) of
        true ->
            al_vec([
                word64_add(al_at(H, 0), A),
                word64_add(al_at(H, 1), B),
                word64_add(al_at(H, 2), C),
                word64_add(al_at(H, 3), D),
                word64_add(al_at(H, 4), E),
                word64_add(al_at(H, 5), F),
                word64_add(al_at(H, 6), G),
                word64_add(al_at(H, 7), Hh)
            ]);
        false ->
            T1 = word64_add(
                word64_add(word64_add(Hh, sha512_cap_s1(E)), sha512_ch(E, F, G)),
                word64_add(al_at(K, I), al_at(W, I))
            ),
            T2 = word64_add(sha512_cap_s0(A), sha512_maj(A, B, C)),
            sha512_rounds(K, W, H, al_wrap((I + 1)), word64_add(T1, T2), A, B, C, word64_add(D, T1), E, F, G)
    end.

%% Walk SHA-512 blocks without copying a block or rebuilding round constants.
% local
% -spec sha512_loop(string(), integer(), list(word64()), list(word64())) -> string().
sha512_loop(Msg, Off, K, H) ->
    case (Off >= al_len(Msg)) of
        true -> (word64_be(al_at(H, 0)) ++ word64_be(al_at(H, 1)) ++ word64_be(al_at(H, 2)) ++ word64_be(al_at(H, 3)) ++ word64_be(al_at(H, 4)) ++ word64_be(al_at(H, 5)) ++ word64_be(al_at(H, 6)) ++ word64_be(al_at(H, 7)));
        false ->
            Z = make_word64(0, 0),
            W = sha512_schedule(
                Msg,
                Off,
                0,
                al_vec([
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z,
                    Z
                ])
            ),
            sha512_loop(
                Msg,
                al_wrap((Off + 128)),
                K,
                sha512_rounds(
                    K,
                    W,
                    H,
                    0,
                    al_at(H, 0),
                    al_at(H, 1),
                    al_at(H, 2),
                    al_at(H, 3),
                    al_at(H, 4),
                    al_at(H, 5),
                    al_at(H, 6),
                    al_at(H, 7)
                )
            )
    end.

%% Compute the raw, 64-byte SHA-512 digest.
% -spec sha512(string()) -> string().
sha512(Msg) ->
    sha512_loop(sha512_pad(Msg), 0, sha512_k(), sha512_h0()).

%% Twice the Edwards constant, used in the extended-coordinate addition formula.
% local
% -spec ed_d2() -> field().
ed_d2() ->
    al_vec([
    61785,
    4953,
    108261,
    56698,
    15125,
    54292,
    98386,
    24577,
    62417,
    31095,
    25504,
    105699,
    93695,
    52962,
    36891
]).

%% Ed25519 curve constant d = -121665 / 121666 mod p.
% local
% -spec ed_d() -> field().
ed_d() ->
    al_vec([
    96419,
    68012,
    54130,
    93885,
    7562,
    27146,
    114729,
    77824,
    96744,
    15547,
    78288,
    118385,
    46847,
    92017,
    83981
]).

%% Ed25519 group order L.
% @macro
ed_l() ->
    7237005577332262213973186563042994240857116359379907606001950938285454250989.

%% Ed25519 base point y coordinate (4/5 mod p).
% local
% -spec ed_by() -> field().
ed_by() ->
    al_vec([
    26200,
    78643,
    104857,
    52428,
    26214,
    78643,
    104857,
    52428,
    26214,
    78643,
    104857,
    52428,
    26214,
    78643,
    104857
]).

%% RFC 8032 square root of -1, used when the first root candidate has the opposite square.
% local
% -spec ed_sqrt_minus_one() -> field().
ed_sqrt_minus_one() ->
    al_vec([
    41136,
    107783,
    100041,
    71837,
    65095,
    13673,
    68704,
    85598,
    130007,
    19614,
    54080,
    123237,
    64541,
    74754,
    44556
]).

%% Compute v^((p-5)/8) using 251 squares and 11 general products.
% local
% -spec ed_pow22523(field()) -> field().
ed_pow22523(V) ->
    fp_mul(fp_squares(al_car(fp_chain250(V)), 2), V).

%% Ed25519 base point x coordinate.
% local
% -spec ed_bx() -> field().
ed_bx() ->
    al_vec([
    120090,
    18322,
    101208,
    22826,
    23163,
    66729,
    45853,
    47314,
    120540,
    71934,
    10552,
    32728,
    55013,
    112286,
    34212
]).

%% Ed25519 base point in extended coordinates (x, y, z, t).
% local
% -spec ed_b() -> list(field()).
ed_b() ->
    [ed_bx(), ed_by(), fp_small(1), fp_mul(ed_bx(), ed_by())].

%% Ed25519 identity point.
% local
% -spec ed_identity() -> list(field()).
ed_identity() ->
    [fp_small(0), fp_small(1), fp_small(1), fp_small(0)].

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

%% Double and add using direct byte indexing; secret scalars are still variable-time.
% local
% -spec ed_scalarmult_loop(string(), list(field()), integer(), list(field())) -> list(field()).
ed_scalarmult_loop(Scalar, Point, I, Acc) ->
    case (I < 0) of
        true -> Acc;
        false ->
            Acc2 = ed_point_add(Acc, Acc),
            Next = case (scalar_bit(Scalar, I) =:= 1) of
                true -> ed_point_add(Acc2, Point);
                false -> Acc2
            end,
            ed_scalarmult_loop(Scalar, Point, al_wrap((I - 1)), Next)
    end.

%% Multiply an extended point by an exact scalar without per-bit BigInt division.
% local
% -spec ed_scalarmult(string(), list(field())) -> list(field()).
ed_scalarmult(Scalar, Point) ->
    ed_scalarmult_loop(Scalar, Point, 255, ed_identity()).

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
% -spec ed_decode_point(string()) -> list(field()) | nil.
ed_decode_point(S) ->
    RawY = (al_sub(S, 0, 31) ++ bytes_byte((al_at(S, 31) band 127))),
    Y = fp_load(RawY, 0, al_vec(lists:duplicate(15, 0))),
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
    end.

%% Expand Ed25519 secret: returns (cons scalar prefix).
% local
% -spec ed_expand_secret(string()) -> {string(), string()}.
ed_expand_secret(Seed) ->
    H = sha512(Seed),
    ABytes = al_sub(H, 0, 32),
    B0 = (al_at(ABytes, 0) band 248),
    B31 = ((al_at(ABytes, 31) band 63) bor 64),
    A = (bytes_byte(B0) ++ al_sub(ABytes, 1, 31) ++ bytes_byte(B31)),
    al_cons(A, al_sub(H, 32, 64)).

%% Compute Ed25519 public key from seed.
% local
% -spec ed25519_pubkey(string()) -> string().
ed25519_pubkey(Seed) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    ed_encode_point(ed_scalarmult(A, ed_b())).

%% Reduce the 64-byte little-endian hash modulo the group order.
% local
% -spec ed_hash_to_scalar(string()) -> string().
ed_hash_to_scalar(H) ->
    exact_to_bytes32(al_mod((bytes32_to_exact(al_sub(H, 0, 32)) + (115792089237316195423570985008687907853269984665640564039457584007913129639936 * bytes32_to_exact(al_sub(H, 32, 64)))), ed_l())).

%% Sign a message with Ed25519 (returns 64-byte signature).
% -spec ed25519_sign(string(), string()) -> string().
ed25519_sign(Seed, Msg) ->
    case (not (al_len(Seed) =:= 32)) of
        true -> error("Ed25519 requires a 32-byte seed");
        false ->
            Expanded = ed_expand_secret(Seed),
            A = al_car(Expanded),
            Prefix = al_cdr(Expanded),
            Pub = ed_encode_point(ed_scalarmult(A, ed_b())),
            RHash = sha512((Prefix ++ Msg)),
            RSc = ed_hash_to_scalar(RHash),
            REnc = ed_encode_point(ed_scalarmult(RSc, ed_b())),
            KHash = sha512((REnc ++ Pub ++ Msg)),
            K = ed_hash_to_scalar(KHash),
            Sv = exact_to_bytes32(al_mod((bytes32_to_exact(RSc) + (bytes32_to_exact(K) * bytes32_to_exact(A))), ed_l())),
            (REnc ++ Sv)
    end.

%% Three doublings detect pure torsion without a 256-step multiplication or affine encoding.
% local
% -spec ed_small_order(list(field())) -> boolean().
ed_small_order(P) ->
    Q = ed_point_add(P, P),
    Q_1 = ed_point_add(Q, Q),
    Q_2 = ed_point_add(Q_1, Q_1),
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
            case (bytes32_to_exact(Sv) >= ed_l()) of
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
                            Sb = ed_scalarmult(Sv, ed_b()),
                            Ka = ed_scalarmult(K, A),
                            ed_point_eq(Sb, ed_point_add(R, Ka))
                    end
            end
    end.

%% DER encode length.
% local
% -spec der_length(integer()) -> string().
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
% -spec der_wrap(integer(), string()) -> string().
der_wrap(Tag, Content) ->
    (bytes_byte(Tag) ++ der_length(al_len(Content)) ++ Content).

%% DER SEQUENCE.
% local
% -spec der_seq(string()) -> string().
der_seq(Content) ->
    der_wrap(48, Content).

%% DER BIT STRING with 0 unused bits.
% local
% -spec der_bitstring(string()) -> string().
der_bitstring(Content) ->
    der_wrap(3, (bytes_byte(0) ++ Content)).

%% Ed25519 OID: 1.3.101.112.
% local
% -spec ed25519_oid() -> string().
ed25519_oid() ->
    (bytes_byte(6) ++ bytes_byte(3) ++ bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112)).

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

make_tlsconnection(Fd, Client, CKey, CIv, SKey, SIv, CSeq, SSeq) -> #tlsconnection{fd = Fd, client = Client, c_key = CKey, c_iv = CIv, s_key = SKey, s_iv = SIv, c_seq = CSeq, s_seq = SSeq}.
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

%% Build one record header, shared by framing and AEAD.
% local
% -spec tls_header(integer(), integer()) -> string().
tls_header(Ct, N) ->
    (bytes_byte(Ct) ++ bytes_byte(3) ++ bytes_byte(3) ++ bytes_u16_be(N)).

%% Write a bounded nonempty TLSPlaintext record.
% local
% !caps: !io
% -spec tls_write_record(integer(), integer(), string()) -> integer() | nil.
tls_write_record(Fd, Ct, Body) ->
    case ((al_len(Body) =:= 0) orelse (al_len(Body) > 16384)) of
        true -> nil;
        false -> acr_tcp_write(Fd, (tls_header(Ct, al_len(Body)) ++ Body), 10000)
    end.

%% Leave the final sequence number unused; this implementation does not negotiate a key update.
% local
% -spec tls_seq_ok(word64()) -> boolean().
tls_seq_ok(Seq) ->
    (not ((word64_hi(Seq) =:= 4294967295) andalso (word64_lo(Seq) =:= 4294967295))).

%% Advance one record after checking the sequence is not exhausted.
% local
% -spec tls_seq_next(word64()) -> word64().
tls_seq_next(Seq) ->
    word64_add(Seq, make_word64(0, 1)).

%% The first record at each encryption level uses the all-zero sequence number.
% local
% -spec tls_seq_zero() -> word64().
tls_seq_zero() ->
    make_word64(0, 0).

%% XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
% local
% -spec tls_nonce(string(), word64()) -> string().
tls_nonce(Iv, Seq) ->
    bytes_xor(Iv, (bytes_u32(0) ++ word64_be(Seq))).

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
            Encrypted = aead_encrypt(Key, tls_nonce(Iv, Seq), Aad, Inner),
            acr_tcp_write(Fd, (Aad ++ Encrypted), 10000)
    end.

%% Collect exact bytes without repeatedly copying partial reads.
% local
% !caps: !io
% -spec tcp_read_exact_loop(integer(), integer(), integer(), list(string())) -> string() | nil.
tcp_read_exact_loop(Fd, Remaining, TimeoutMs, Acc) ->
    case (Remaining =< 0) of
        true -> bytes_concat(lists:reverse(Acc));
        false ->
            Chunk = acr_tcp_read(Fd, Remaining, TimeoutMs),
            case ((Chunk =:= nil orelse Chunk =:= []) orelse (Chunk =:= "")) of
                true -> nil;
                false -> tcp_read_exact_loop(Fd, al_wrap((Remaining - al_len(Chunk))), TimeoutMs, al_cons(Chunk, Acc))
            end
    end.

%% Check the framing bounds before allocating or reading an untrusted record body.
% local
% -spec tls_record_header_ok(string()) -> boolean().
tls_record_header_ok(Hdr) ->
    case (not (al_len(Hdr) =:= 5)) of
        true -> nil;
        false ->
            Ct = al_at(Hdr, 0),
            N = u16_be_at(Hdr, 3),
            case (Ct =:= 20) of
                true -> (N =:= 1);
                false -> case (Ct =:= 21) of
                    true -> (N =:= 2);
                    false -> case (Ct =:= 22) of
                        true -> ((N > 0) andalso (N =< 16384));
                        false -> case (Ct =:= 23) of
                            true -> ((u16_be_at(Hdr, 1) =:= 771) andalso (N >= 17) andalso (N =< 16640));
                            false -> nil
                        end
                    end
                end
            end
    end.

%% Read exactly one bounded record, retaining the original five header bytes.
% local
% !caps: !io
% -spec tls_read_record(integer(), integer()) -> tlsrecord() | nil.
tls_read_record(Fd, TimeoutMs) ->
    Hdr = tcp_read_exact_loop(Fd, 5, TimeoutMs, nil),
    case ((Hdr =:= nil orelse Hdr =:= []) orelse (not al_truthy(tls_record_header_ok(Hdr)))) of
        true -> nil;
        false ->
            Body = tcp_read_exact_loop(Fd, u16_be_at(Hdr, 3), TimeoutMs, nil),
            case (Body =:= nil orelse Body =:= []) of
                true -> nil;
                false -> al_vec([al_at(Hdr, 0), Hdr, Body])
            end
    end.

%% Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
% local
% -spec tls_strip_inner(string(), integer()) -> {integer(), string()} | nil.
tls_strip_inner(Inner, I) ->
    case (I < 0) of
        true -> nil;
        false ->
            Ct = al_at(Inner, I),
            case (Ct =:= 0) of
                true -> tls_strip_inner(Inner, al_wrap((I - 1)));
                false -> case ((I > 16384) orelse ((not (Ct =:= 23)) andalso (I =:= 0))) of
                    true -> nil;
                    false -> case ((Ct =:= 21) orelse (Ct =:= 22) orelse (Ct =:= 23)) of
                        true -> al_cons(Ct, al_sub(Inner, 0, I));
                        false -> nil
                    end
                end
            end
    end.

%% Authenticate and decode one encrypted record, including its exact wire header.
% local
% -spec tls_decrypt_record(tlsrecord(), string(), string(), word64()) -> {integer(), string()} | nil.
tls_decrypt_record(Rec, Key, Iv, Seq) ->
    case ((not (al_at(Rec, 0) =:= 23)) orelse (not al_truthy(tls_seq_ok(Seq)))) of
        true -> nil;
        false ->
            Inner = aead_decrypt(Key, tls_nonce(Iv, Seq), al_at(Rec, 1), al_at(Rec, 2)),
            case ((Inner =:= nil orelse Inner =:= []) orelse (al_len(Inner) > 16385)) of
                true -> nil;
                false -> tls_strip_inner(Inner, al_wrap((al_len(Inner) - 1)))
            end
    end.

%% Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
% local
% -spec tls_dummy_ccs(tlsrecord()) -> boolean().
tls_dummy_ccs(Rec) ->
    ((al_at(Rec, 0) =:= 20) andalso (al_at(al_at(Rec, 2), 0) =:= 1)).

%% Read one handshake fragment under the current traffic keys (empty key means plaintext).
% local
% !caps: !io
% -spec tls_read_hs_fragment(integer(), integer(), string(), string(), word64(), boolean()) -> {word64(), string()} | nil.
tls_read_hs_fragment(Fd, TimeoutMs, Key, Iv, Seq, AllowCcs) ->
    Rec = tls_read_record(Fd, TimeoutMs),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> case (al_truthy(AllowCcs) andalso al_truthy(tls_dummy_ccs(Rec))) of
            true -> tls_read_hs_fragment(Fd, TimeoutMs, Key, Iv, Seq, AllowCcs);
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
    end.

%% Gather a known-length handshake body, copying all fragments only once at completion.
% local
% !caps: !io
% -spec tls_gather_hs(integer(), integer(), string(), string(), word64(), integer(), list(string()), boolean()) -> tlshandshake() | nil.
tls_gather_hs(Fd, TimeoutMs, Key, Iv, Seq, Want, Acc, AllowCcs) ->
    Part = tls_read_hs_fragment(Fd, TimeoutMs, Key, Iv, Seq, AllowCcs),
    case (Part =:= nil orelse Part =:= []) of
        true -> nil;
        false ->
            Seq_1 = al_car(Part),
            Body = al_cdr(Part),
            N = al_len(Body),
            case (N < Want) of
                true -> tls_gather_hs(Fd, TimeoutMs, Key, Iv, Seq_1, al_wrap((Want - N)), al_cons(Body, Acc), AllowCcs);
                false ->
                    al_vec([
                        bytes_concat(lists:reverse(al_cons(al_sub(Body, 0, Want), Acc))),
                        al_sub(Body, Want, N),
                        Seq_1
                    ])
            end
    end.

%% Reassemble one expected message across record boundaries, with a 256 KiB message cap.
% local
% !caps: !io
% -spec tls_read_hs(integer(), integer(), string(), string(), word64(), string(), integer(), boolean()) -> tlshandshake() | nil.
tls_read_hs(Fd, TimeoutMs, Key, Iv, Seq, Buf, ExpectedType, AllowCcs) ->
    N = al_len(Buf),
    case ((N > 0) andalso (not (al_at(Buf, 0) =:= ExpectedType))) of
        true -> nil;
        false -> case (N < 4) of
            true -> Part = tls_read_hs_fragment(Fd, TimeoutMs, Key, Iv, Seq, AllowCcs),
            case (Part =:= nil orelse Part =:= []) of
                true -> nil;
                false -> tls_read_hs(Fd, TimeoutMs, Key, Iv, al_car(Part), (Buf ++ al_cdr(Part)), ExpectedType, AllowCcs)
            end;
            false -> End = al_wrap((4 + u24_be_at(Buf, 1))),
            case (End > 262144) of
                true -> nil;
                false -> case (N >= End) of
                    true -> al_vec([al_sub(Buf, 0, End), al_sub(Buf, End, N), Seq]);
                    false -> tls_gather_hs(Fd, TimeoutMs, Key, Iv, Seq, al_wrap((End - N)), [Buf], AllowCcs)
                end
            end
        end
    end.

%% Bound an outgoing record to at most 16 KiB of source bytes.
% local
% -spec tls_chunk_end(string(), integer()) -> integer().
tls_chunk_end(Data, Off) ->
    End = al_wrap((Off + 16384)),
    case (End < al_len(Data)) of
        true -> End;
        false -> al_len(Data)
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

%% Close an unsuccessful handshake exactly once and return failure to its owner.
% local
% !caps: !io
% -spec tls_abort(integer()) -> R | nil.
tls_abort(Fd) ->
    acr_tcp_close(Fd),
    nil.

%% Build ClientHello handshake message.
% local
% -spec tls_build_client_hello(string(), string()) -> string().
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
% -spec tls_build_server_hello(string(), string(), string()) -> string().
tls_build_server_hello(Random, PubKey, SessionId) ->
    ExtVer = (bytes_u16_be(43) ++ bytes_u16_be(2) ++ bytes_byte(3) ++ bytes_byte(4)),
    ExtKs = (bytes_u16_be(51) ++ bytes_u16_be(36) ++ bytes_u16_be(29) ++ bytes_u16_be(32) ++ PubKey),
    Exts = (ExtVer ++ ExtKs),
    ShBody = (bytes_byte(3) ++ bytes_byte(3) ++ Random ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ bytes_byte(19) ++ bytes_byte(3) ++ bytes_byte(0) ++ bytes_u16_be(al_len(Exts)) ++ Exts),
    (bytes_byte(2) ++ bytes_u24_be(al_len(ShBody)) ++ ShBody).

%% Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
% local
% -spec tls_extensions(string(), integer(), integer(), #{integer() => string()}) -> #{integer() => string()} | nil.
tls_extensions(S, Off, End, Out) ->
    case (Off =:= End) of
        true -> Out;
        false -> case (al_wrap((Off + 4)) > End) of
            true -> nil;
            false -> Tag = u16_be_at(S, Off),
            Start = al_wrap((Off + 4)),
            Next = al_wrap((Start + u16_be_at(S, al_wrap((Off + 2))))),
            case ((Next > End) orelse maps:is_key(Tag, Out)) of
                true -> nil;
                false -> tls_extensions(S, Next, End, al_put(Out, Tag, al_sub(S, Start, Next)))
            end
        end
    end.

%% Read the extension vector only when it consumes the remainder of the enclosing message.
% local
% -spec tls_ext_at(string(), integer()) -> #{integer() => string()} | nil.
tls_ext_at(S, Off) ->
    Start = al_wrap((Off + 2)),
    case ((Start > al_len(S)) orelse (not (u16_be_at(S, Off) =:= al_wrap((al_len(S) - Start))))) of
        true -> nil;
        false -> tls_extensions(S, Start, al_len(S), #{})
    end.

%% Scan aligned big-endian identifiers in a vector that has already been bounds checked.
% local
% -spec tls_u16_member(string(), integer(), integer(), integer()) -> boolean().
tls_u16_member(S, Off, End, Code) ->
    case (Off < End) of
        true ->
            case (u16_be_at(S, Off) =:= Code) of
                AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                _ ->
                    tls_u16_member(S, al_wrap((Off + 2)), End, Code)
            end;
        false -> nil
    end.

%% Validate a one- or two-byte length prefixed vector of identifiers and check membership.
% local
% -spec tls_id_offered(string(), integer(), integer()) -> boolean().
tls_id_offered(Wire, Prefix, Id) ->
    N = al_len(Wire),
    case (N >= al_wrap((Prefix + 2))) of
        true ->
            case ((al_wrap((N - Prefix)) band 1) =:= 0) of
                true ->
                    case (case (Prefix =:= 1) of
                        true -> al_at(Wire, 0);
                        false -> u16_be_at(Wire, 0)
                    end =:= al_wrap((N - Prefix))) of
                        true ->
                            tls_u16_member(Wire, Prefix, N, Id);
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Select a correctly sized X25519 share only after validating the entire key_share vector.
% local
% -spec tls_ch_share(string(), integer(), string(), #{integer() => boolean()}) -> string() | nil.
tls_ch_share(S, Off, Pub, Seen) ->
    End = al_len(S),
    Start = al_wrap((Off + 4)),
    case (Off =:= End) of
        true -> case (Pub =:= "") of
            true -> nil;
            false -> Pub
        end;
        false -> case (Start > End) of
            true -> nil;
            false -> Group = u16_be_at(S, Off),
            N = u16_be_at(S, al_wrap((Off + 2))),
            Next = al_wrap((Start + N)),
            case ((Next > End) orelse
                (N =:= 0) orelse
                maps:is_key(Group, Seen) orelse
                ((Group =:= 29) andalso (not (N =:= 32)))) of
                true -> nil;
                false ->
                    tls_ch_share(
                        S,
                        Next,
                        case (Group =:= 29) of
                            true -> al_sub(S, Start, Next);
                            false -> Pub
                        end,
                        al_put(Seen, Group, true)
                    )
            end
        end
    end.

%% Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
% local
% -spec tls_parse_client_hello(string()) -> {string(), string()} | nil.
tls_parse_client_hello(Ch) ->
    case ((al_len(Ch) < 45) orelse (not (u16_be_at(Ch, 4) =:= 771))) of
        true -> nil;
        false ->
            SidLen = al_at(Ch, 38),
            Off = al_wrap((39 + SidLen)),
            CsStart = al_wrap((Off + 2)),
            case ((SidLen > 32) orelse (CsStart > al_len(Ch))) of
                true -> nil;
                false ->
                    CsLen = u16_be_at(Ch, Off),
                    Cm = al_wrap((CsStart + CsLen)),
                    case ((CsLen < 2) orelse
                        ((CsLen band 1) =:= 1) orelse
                        (al_wrap((Cm + 4)) > al_len(Ch)) orelse
                        (not al_truthy(tls_u16_member(Ch, CsStart, Cm, 4867))) orelse
                        (not (u16_be_at(Ch, Cm) =:= 256))) of
                        true -> nil;
                        false ->
                            Ext = tls_ext_at(Ch, al_wrap((Cm + 2))),
                            case ((Ext =:= nil orelse Ext =:= []) orelse
                                (not al_truthy(tls_id_offered(al_map_get_or(Ext, 43, ""), 1, 772))) orelse
                                (not al_truthy(tls_id_offered(al_map_get_or(Ext, 10, ""), 2, 29))) orelse
                                (not al_truthy(tls_id_offered(al_map_get_or(Ext, 13, ""), 2, 2055)))) of
                                true -> nil;
                                false ->
                                    Shares = al_map_get_or(Ext, 51, ""),
                                    Pub = case ((al_len(Shares) >= 2) andalso (u16_be_at(Shares, 0) =:= al_wrap((al_len(Shares) - 2)))) of
                                        true -> tls_ch_share(Shares, 2, "", #{});
                                        false -> nil
                                    end,
                                    case (Pub =:= nil orelse Pub =:= []) of
                                        true -> nil;
                                        false -> al_cons(Pub, al_sub(Ch, 39, Off))
                                    end
                            end
                    end
            end
    end.

%% Require the offered TLS version, cipher and group; this client sent an empty legacy session ID.
% local
% -spec tls_parse_server_hello(string()) -> string() | nil.
tls_parse_server_hello(Sh) ->
    case ((al_len(Sh) < 44) orelse
        (not (u16_be_at(Sh, 4) =:= 771)) orelse
        (not (al_at(Sh, 38) =:= 0)) orelse
        (not (u16_be_at(Sh, 39) =:= 4867)) orelse
        (not (al_at(Sh, 41) =:= 0))) of
        true -> nil;
        false ->
            Ext = tls_ext_at(Sh, 42),
            case ((Ext =:= nil orelse Ext =:= []) orelse
                (not (al_len(Ext) =:= 2)) orelse
                (not (al_map_get_or(Ext, 43, "") =:= bytes_u16_be(772)))) of
                true -> nil;
                false ->
                    Share = al_map_get_or(Ext, 51, ""),
                    case ((al_len(Share) =:= 36) andalso
                        (u16_be_at(Share, 0) =:= 29) andalso
                        (u16_be_at(Share, 2) =:= 32)) of
                        true -> al_sub(Share, 4, 36);
                        false -> nil
                    end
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
% -spec acr_tls_self_check() -> boolean().
acr_tls_self_check() ->
    Last = make_word64(4294967295, 4294967294),
    Spent = tls_seq_next(Last),
    Carry = tls_seq_next(make_word64(0, 4294967295)),
    Pad = (bytes_byte(0) ++ "abc" ++ bytes_byte(23) ++ zero_bytes(5)),
    Inner = tls_strip_inner(Pad, al_wrap((al_len(Pad) - 1))),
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
                                                    ((not al_truthy(tls_seq_ok(Spent))) andalso
                                                        (word64_be(Carry) =:= (bytes_u32_be(1) ++ bytes_u32_be(0))) andalso
                                                        (not (Inner =:= nil orelse Inner =:= [])) andalso
                                                        (al_car(Inner) =:= 23) andalso
                                                        (al_cdr(Inner) =:= (bytes_byte(0) ++ "abc")) andalso
                                                        al_null(tls_strip_inner(zero_bytes(16), 15)) andalso
                                                        al_null(tls_strip_inner(bytes_byte(20), 0)) andalso
                                                        al_null(tls_shared_secret(Priv, zero_key())) andalso
                                                        al_null(tls_shared_secret(Priv, (bytes_byte(1) ++ zero_bytes(31)))));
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

%% Build EncryptedExtensions (empty).
% local
% -spec tls_build_ee() -> string().
tls_build_ee() ->
    Body = bytes_u16_be(0),
    (bytes_byte(8) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Build Certificate message.
% local
% -spec tls_build_cert(string()) -> string().
tls_build_cert(CertDer) ->
    Entry = (bytes_u24_be(al_len(CertDer)) ++ CertDer ++ bytes_u16_be(0)),
    Clist = (bytes_byte(0) ++ bytes_u24_be(al_len(Entry)) ++ Entry),
    (bytes_byte(11) ++ bytes_u24_be(al_len(Clist)) ++ Clist).

%% Build CertificateVerify message.
% local
% -spec tls_build_cv(string(), string()) -> string().
tls_build_cv(Seed, Th) ->
    Ctx = tls_cv_context(Th),
    Sig = ed25519_sign(Seed, Ctx),
    Body = (bytes_byte(8) ++ bytes_byte(7) ++ bytes_u16_be(al_len(Sig)) ++ Sig),
    (bytes_byte(15) ++ bytes_u24_be(al_len(Body)) ++ Body).

%% Build Finished message.
% local
% -spec tls_build_finished(string(), string()) -> string().
tls_build_finished(BaseKey, Th) ->
    Verify = tls13_finished_verify(BaseKey, Th),
    (bytes_byte(20) ++ bytes_u24_be(al_len(Verify)) ++ Verify).

%% Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
% local
% !caps: (!io !fs-ro)
% -spec tls_connect_impl(string(), integer(), string(), integer()) -> tlsconnection() | nil.
tls_connect_impl(Host, Port, PinPub, TimeoutMs) ->
    Fd = acr_tcp_connect(Host, Port, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false ->
            Priv = random32(),
            Pub = x25519_base(Priv),
            Ch = tls_build_client_hello(random32(), Pub),
            Wr = tls_write_record(Fd, 22, Ch),
            Rec = case (Wr =:= nil orelse Wr =:= []) of
                true -> nil;
                false -> tls_read_hs(Fd, TimeoutMs, "", "", tls_seq_zero(), "", 2, true)
            end,
            case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
                true -> tls_abort(Fd);
                false ->
                    Sh = al_at(Rec, 0),
                    Spub = tls_parse_server_hello(Sh),
                    Shared = case (Spub =:= nil orelse Spub =:= []) of
                        true -> nil;
                        false -> tls_shared_secret(Priv, Spub)
                    end,
                    case (Shared =:= nil orelse Shared =:= []) of
                        true -> tls_abort(Fd);
                        false ->
                            Tr = (Ch ++ Sh),
                            Hk = tls13_derive_hs_secrets(Shared, sha256(Tr)),
                            tls_client_process_hs(Fd, Hk, Tr, PinPub, TimeoutMs)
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
        false -> tls_connect_impl(Host, Port, ExpectedPub, TimeoutMs)
    end.

%% Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
%% Use acr-tls-connect-pinned when authenticating a specific server identity.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect(string(), integer(), integer()) -> tlsconnection() | nil.
acr_tls_connect(Host, Port, TimeoutMs) ->
    tls_connect_impl(Host, Port, "", TimeoutMs).

%% Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
% local
% -spec der_read_tlv(string(), integer(), integer()) -> list(integer()) | nil.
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
% -spec tls_extract_cert_ed25519_pub(string()) -> string() | nil.
tls_extract_cert_ed25519_pub(CertDer) ->
    N = al_len(CertDer),
    CTlv = der_read_tlv(CertDer, 0, N),
    case ((CTlv =:= nil orelse CTlv =:= []) orelse
        (not (al_nth(0, CTlv) =:= 48)) orelse
        (not (al_nth(3, CTlv) =:= N))) of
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
                                                        (not (al_nth(3, OidTlv) =:= al_nth(2, Alg))) orelse
                                                        (not (al_nth(3, Bs) =:= al_nth(2, Spki))) orelse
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
% -spec acr_tls_cert_pubkey(string()) -> string() | nil.
acr_tls_cert_pubkey(CertDer) ->
    tls_extract_cert_ed25519_pub(CertDer).

%% Check each CertificateEntry length and extension vector without treating the chain as PKI trust.
% local
% -spec tls_cert_entries_ok(string(), integer(), integer()) -> boolean().
tls_cert_entries_ok(Msg, I, End) ->
    case (I =:= End) of
        true -> true;
        false -> case (al_wrap((I + 5)) > End) of
            true -> nil;
            false -> N = u24_be_at(Msg, I),
            Ext = al_wrap((al_wrap((I + 3)) + N)),
            Off = al_wrap((Ext + 2)),
            case (N > 0) of
                true ->
                    case (Off =< End) of
                        true ->
                            begin
                                Next = al_wrap((Off + u16_be_at(Msg, Ext))),
                                case (Next =< End) of
                                    true ->
                                        case (not al_null(tls_extensions(Msg, Off, Next, #{}))) of
                                            true ->
                                                tls_cert_entries_ok(Msg, Next, End);
                                            false -> nil
                                        end;
                                    false -> nil
                                end
                            end;
                        false -> nil
                    end;
                false -> nil
            end
        end
    end.

%% Extract leaf DER only from a well-framed server Certificate with an empty request context.
% local
% -spec tls_extract_leaf_cert(string()) -> string() | nil.
tls_extract_leaf_cert(Msg) ->
    N = al_len(Msg),
    case ((N >= 14) andalso
        (al_at(Msg, 4) =:= 0) andalso
        (u24_be_at(Msg, 5) =:= al_wrap((N - 8))) andalso
        al_truthy(tls_cert_entries_ok(Msg, 8, N))) of
        true -> al_sub(Msg, 11, al_wrap((11 + u24_be_at(Msg, 8))));
        false -> nil
    end.

%% Bind the Ed25519 signature to the RFC 8446 server context and handshake hash.
% local
% -spec tls_cv_context(string()) -> string().
tls_cv_context(ThHash) ->
    ("                                                                " ++ "TLS 1.3, server CertificateVerify" ++ bytes_byte(0) ++ ThHash).

%% Parse and verify CertificateVerify message; returns t if valid, nil otherwise.
% local
% -spec tls_verify_cv(string(), string(), string()) -> boolean().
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
                    false -> case (not (al_len(Msg) =:= al_wrap((8 + SigLen)))) of
                        true -> nil;
                        false -> Sig = al_sub(Msg, 8, al_wrap((8 + SigLen))),
                        Ctx = tls_cv_context(sha256(Transcript)),
                        ed25519_verify(CertPub, Ctx, Sig)
                    end
                end
            end
    end.

%% Read EncryptedExtensions, Certificate, CertificateVerify and Finished in exactly that order.
%% Each complete message is hashed once, regardless of where records split or coalesce it.
% local
% !caps: !io
% -spec tls_client_flight(integer(), #{atom() => string()}, string(), string(), integer(), integer(), word64(), string(), string()) -> tlsconnection() | nil.
tls_client_flight(Fd, Hk, Tr, Pin, TimeoutMs, Expected, Seq, Buf, Pub) ->
    Part = tls_read_hs(
        Fd,
        TimeoutMs,
        maps:get('s-key', Hk, nil),
        maps:get('s-iv', Hk, nil),
        Seq,
        Buf,
        Expected,
        true
    ),
    case (Part =:= nil orelse Part =:= []) of
        true -> tls_abort(Fd);
        false ->
            Msg = al_at(Part, 0),
            Rest = al_at(Part, 1),
            Next = al_at(Part, 2),
            case (Expected =:= 8) of
                true -> Ext = tls_ext_at(Msg, 4),
                case ((Ext =:= nil orelse Ext =:= []) orelse (not al_truthy(tls_ee_valid(Ext)))) of
                    true -> tls_abort(Fd);
                    false -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Pin, TimeoutMs, 11, Next, Rest, "")
                end;
                false -> case (Expected =:= 11) of
                    true -> Der = tls_extract_leaf_cert(Msg),
                    Key = case (Der =:= nil orelse Der =:= []) of
                        true -> nil;
                        false -> tls_extract_cert_ed25519_pub(Der)
                    end,
                    case ((Key =:= nil orelse Key =:= []) orelse
                        ((not (Pin =:= "")) andalso (not al_truthy(bytes_ct_eq(Key, Pin))))) of
                        true -> tls_abort(Fd);
                        false -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Pin, TimeoutMs, 15, Next, Rest, Key)
                    end;
                    false -> case (Expected =:= 15) of
                        true -> case al_truthy(tls_verify_cv(Msg, Pub, Tr)) of
                            true -> tls_client_flight(Fd, Hk, (Tr ++ Msg), Pin, TimeoutMs, 20, Next, Rest, Pub);
                            false -> tls_abort(Fd)
                        end;
                        false -> case (Expected =:= 20) of
                            true -> case ((Rest =:= "") andalso al_truthy(tls_finished_ok(Msg, maps:get('s-hs', Hk, nil), sha256(Tr)))) of
                                true -> tls_client_send_finished(Fd, Hk, sha256((Tr ++ Msg)));
                                false -> tls_abort(Fd)
                            end;
                            false -> tls_abort(Fd)
                        end
                    end
                end
            end
    end.

%% This ClientHello requests only the optional SNI acknowledgement or supported group hint in EE.
% local
% -spec tls_ee_valid(#{integer() => string()}) -> boolean().
tls_ee_valid(Ext) ->
    Sni = maps:is_key(0, Ext),
    Groups = maps:is_key(10, Ext),
    case (al_len(Ext) =:= al_wrap((case al_truthy(Sni) of
        true -> 1;
        false -> 0
    end + case al_truthy(Groups) of
        true -> 1;
        false -> 0
    end))) of
        true ->
            case ((not al_truthy(Sni)) orelse (maps:get(0, Ext, nil) =:= "")) of
                true ->
                    case (not al_truthy(Groups)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            begin
                                Ids = maps:get(10, Ext, nil),
                                N = al_len(Ids),
                                ((N >= 4) andalso ((N band 1) =:= 0) andalso (u16_be_at(Ids, 0) =:= al_wrap((N - 2))))
                            end
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes.
% local
% -spec tls_finished_ok(string(), string(), string()) -> boolean().
tls_finished_ok(Msg, Key, Th) ->
    case (al_len(Msg) =:= 36) of
        true ->
            bytes_ct_eq(al_sub(Msg, 4, 36), tls13_finished_verify(Key, Th));
        false -> nil
    end.

%% Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
% local
% !caps: !io
% -spec tls_client_process_hs(integer(), #{atom() => string()}, string(), string(), integer()) -> tlsconnection() | nil.
tls_client_process_hs(Fd, Hk, Tr, Pin, TimeoutMs) ->
    tls_client_flight(Fd, Hk, Tr, Pin, TimeoutMs, 8, tls_seq_zero(), "", "").

%% Install application traffic keys only after the expected Finished is verified.
% local
% -spec tls_app_connection(integer(), #{atom() => string()}, boolean()) -> tlsconnection().
tls_app_connection(Fd, Ak, Client) ->
    make_tlsconnection(
        Fd,
        Client,
        maps:get('c-key', Ak, nil),
        maps:get('c-iv', Ak, nil),
        maps:get('s-key', Ak, nil),
        maps:get('s-iv', Ak, nil),
        tls_seq_zero(),
        tls_seq_zero()
    ).

%% Send the client Finished before installing application keys.
% local
% !caps: !io
% -spec tls_client_send_finished(integer(), #{atom() => string()}, string()) -> tlsconnection() | nil.
tls_client_send_finished(Fd, Hk, Fh) ->
    Msg = tls_build_finished(maps:get('c-hs', Hk, nil), Fh),
    case al_null(tls_write_enc(Fd, maps:get('c-key', Hk, nil), maps:get('c-iv', Hk, nil), tls_seq_zero(), 22, Msg)) of
        true -> tls_abort(Fd);
        false -> tls_app_connection(Fd, tls13_derive_app_secrets(maps:get('hs-secret', Hk, nil), Fh), true)
    end.

%% Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
% !caps: (!io !fs-ro)
% -spec acr_tls_accept(integer(), string(), string(), integer()) -> tlsconnection() | nil.
acr_tls_accept(Lfd, CertDer, PrivSeed, TimeoutMs) ->
    Fd = acr_tcp_accept(Lfd, TimeoutMs),
    case (Fd =:= nil orelse Fd =:= []) of
        true -> nil;
        false -> tls_server_hs(Fd, CertDer, PrivSeed, TimeoutMs)
    end.

%% Reassemble and validate ClientHello before deriving keys or writing the server flight.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hs(integer(), string(), string(), integer()) -> tlsconnection() | nil.
tls_server_hs(Fd, CertDer, Seed, TimeoutMs) ->
    Rec = tls_read_hs(Fd, TimeoutMs, "", "", tls_seq_zero(), "", 1, nil),
    case ((Rec =:= nil orelse Rec =:= []) orelse
        (not (al_at(Rec, 1) =:= "")) orelse
        (al_len(CertDer) > 262131) orelse
        (not (al_len(Seed) =:= 32))) of
        true -> tls_abort(Fd);
        false ->
            Ch = al_at(Rec, 0),
            Hello = tls_parse_client_hello(Ch),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false ->
                    Priv = random32(),
                    Shared = tls_shared_secret(Priv, al_car(Hello)),
                    case (Shared =:= nil orelse Shared =:= []) of
                        true -> tls_abort(Fd);
                        false ->
                            Sh = tls_build_server_hello(random32(), x25519_base(Priv), al_cdr(Hello)),
                            Tr = (Ch ++ Sh),
                            Hk = tls13_derive_hs_secrets(Shared, sha256(Tr)),
                            case (al_null(tls_write_record(Fd, 22, Sh)) orelse
                                ((not (al_cdr(Hello) =:= "")) andalso al_null(tls_write_record(Fd, 20, bytes_byte(1))))) of
                                true -> tls_abort(Fd);
                                false -> tls_server_send_flight(Fd, Hk, Tr, CertDer, Seed, TimeoutMs)
                            end
                    end
            end
    end.

%% Write server flight messages, splitting large messages without resetting their sequence number.
% local
% !caps: !io
% -spec tls_server_send_flight(integer(), #{atom() => string()}, string(), string(), string(), integer()) -> tlsconnection() | nil.
tls_server_send_flight(Fd, Hk, Tr, Der, Seed, TimeoutMs) ->
    Sk = maps:get('s-key', Hk, nil),
    Iv = maps:get('s-iv', Hk, nil),
    Ee = tls_build_ee(),
    Cert = tls_build_cert(Der),
    Tr_1 = (Tr ++ Ee ++ Cert),
    Cv = tls_build_cv(Seed, sha256(Tr_1)),
    Tr_2 = (Tr_1 ++ Cv),
    Fin = tls_build_finished(maps:get('s-hs', Hk, nil), sha256(Tr_2)),
    Seq = tls_write_hs(Fd, Sk, Iv, tls_seq_zero(), Ee, 0),
    Seq_1 = case (Seq =:= nil orelse Seq =:= []) of
        true -> nil;
        false -> tls_write_hs(Fd, Sk, Iv, Seq, Cert, 0)
    end,
    Seq_2 = case (Seq_1 =:= nil orelse Seq_1 =:= []) of
        true -> nil;
        false -> tls_write_hs(Fd, Sk, Iv, Seq_1, Cv, 0)
    end,
    Seq_3 = case (Seq_2 =:= nil orelse Seq_2 =:= []) of
        true -> nil;
        false -> tls_write_hs(Fd, Sk, Iv, Seq_2, Fin, 0)
    end,
    case (Seq_3 =:= nil orelse Seq_3 =:= []) of
        true -> tls_abort(Fd);
        false -> tls_server_read_fin(Fd, Hk, sha256((Tr_2 ++ Fin)), TimeoutMs)
    end.

%% Verify the reassembled client Finished, then derive application keys up to server Finished.
% local
% !caps: !io
% -spec tls_server_read_fin(integer(), #{atom() => string()}, string(), integer()) -> tlsconnection() | nil.
tls_server_read_fin(Fd, Hk, Fh, TimeoutMs) ->
    Fin = tls_read_hs(
        Fd,
        TimeoutMs,
        maps:get('c-key', Hk, nil),
        maps:get('c-iv', Hk, nil),
        tls_seq_zero(),
        "",
        20,
        true
    ),
    case ((not (Fin =:= nil orelse Fin =:= [])) andalso
        (al_at(Fin, 1) =:= "") andalso
        al_truthy(tls_finished_ok(al_at(Fin, 0), maps:get('c-hs', Hk, nil), Fh))) of
        true -> tls_app_connection(Fd, tls13_derive_app_secrets(maps:get('hs-secret', Hk, nil), Fh), nil);
        false -> tls_abort(Fd)
    end.

%% Copy the state with one current direction's record sequence advanced.
% local
% -spec tls_update_seq(tlsconnection(), boolean(), word64()) -> tlsconnection().
tls_update_seq(Conn, ClientDirection, Seq) ->
    make_tlsconnection(
        tlsconnection_fd(Conn),
        tlsconnection_client(Conn),
        tlsconnection_c_key(Conn),
        tlsconnection_c_iv(Conn),
        tlsconnection_s_key(Conn),
        tlsconnection_s_iv(Conn),
        case al_truthy(ClientDirection) of
            true -> Seq;
            false -> tlsconnection_c_seq(Conn)
        end,
        case al_truthy(ClientDirection) of
            true -> tlsconnection_s_seq(Conn);
            false -> Seq
        end
    ).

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

%% Write application data. Use only the returned state; nil is terminal and already closes the socket.
% !caps: !io
% -spec acr_tls_write(tlsconnection(), string()) -> tlsconnection() | nil.
acr_tls_write(Conn, Data) ->
    Client = tlsconnection_client(Conn),
    Seq = case al_truthy(Client) of
        true -> tlsconnection_c_seq(Conn);
        false -> tlsconnection_s_seq(Conn)
    end,
    case (not al_truthy(tls_seq_ok(Seq))) of
        true -> tls_abort(tlsconnection_fd(Conn));
        false ->
            tls_write_loop(
                Conn,
                case al_truthy(Client) of
                    true -> tlsconnection_c_key(Conn);
                    false -> tlsconnection_s_key(Conn)
                end,
                case al_truthy(Client) of
                    true -> tlsconnection_c_iv(Conn);
                    false -> tlsconnection_s_iv(Conn)
                end,
                Data,
                0,
                Seq
            )
    end.

%% Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
% local
% -spec tls_ticket_ok(string()) -> boolean().
tls_ticket_ok(Msg) ->
    N = al_len(Msg),
    case (N >= 17) of
        true ->
            begin
                Ticket = al_wrap((13 + al_at(Msg, 12))),
                case (al_wrap((Ticket + 2)) =< N) of
                    true ->
                        begin
                            Size = u16_be_at(Msg, Ticket),
                            ((Size > 0) andalso (not al_null(tls_ext_at(Msg, al_wrap((al_wrap((Ticket + 2)) + Size))))))
                        end;
                    false -> nil
                end
            end;
        false -> nil
    end.

%% Consume complete tickets and retain at most one partial ticket for the next record.
% local
% -spec tls_consume_tickets(string(), integer()) -> string() | nil.
tls_consume_tickets(Buf, Off) ->
    N = al_len(Buf),
    case (Off =:= N) of
        true -> "";
        false -> case (not (al_at(Buf, Off) =:= 4)) of
            true -> nil;
            false -> case (al_wrap((Off + 4)) > N) of
                true -> al_sub(Buf, Off, N);
                false -> End = al_wrap((al_wrap((Off + 4)) + u24_be_at(Buf, al_wrap((Off + 1))))),
                case (al_wrap((End - Off)) > 131850) of
                    true -> nil;
                    false -> case (End > N) of
                        true -> al_sub(Buf, Off, N);
                        false -> case (not al_truthy(tls_ticket_ok(al_sub(Buf, Off, End)))) of
                            true -> nil;
                            false -> tls_consume_tickets(Buf, End)
                        end
                    end
                end
            end
        end
    end.

%% Consume application records or authenticated close_notify; reject other alerts and key transitions.
% local
% !caps: !io
% -spec tls_read_loop(tlsconnection(), string(), string(), integer(), word64(), string()) -> {tlsconnection(), R} | nil.
tls_read_loop(Conn, Key, Iv, TimeoutMs, Seq, Pending) ->
    case (not al_truthy(tls_seq_ok(Seq))) of
        true -> nil;
        false ->
            Rec = tls_read_record(tlsconnection_fd(Conn), TimeoutMs),
            Dec = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> tls_decrypt_record(Rec, Key, Iv, Seq)
            end,
            case (Dec =:= nil orelse Dec =:= []) of
                true -> nil;
                false ->
                    Ct = al_car(Dec),
                    Body = al_cdr(Dec),
                    Next = tls_seq_next(Seq),
                    Client = tlsconnection_client(Conn),
                    case ((Ct =:= 22) andalso al_truthy(Client)) of
                        true -> Rest = tls_consume_tickets((Pending ++ Body), 0),
                        case (Rest =:= nil orelse Rest =:= []) of
                            true -> nil;
                            false -> tls_read_loop(Conn, Key, Iv, TimeoutMs, Next, Rest)
                        end;
                        false -> case (not (Pending =:= "")) of
                            true -> nil;
                            false -> case ((Ct =:= 23) orelse ((Ct =:= 21) andalso (al_len(Body) =:= 2) andalso (al_at(Body, 1) =:= 0))) of
                                true -> al_cons(tls_update_seq(Conn, (not al_truthy(Client)), Next), case (Ct =:= 23) of
    true -> Body;
    false -> eof
end);
                                false -> nil
                            end
                        end
                    end
            end
    end.

%% Read application data or authenticated close_notify ('eof).
%% nil is terminal, including timeout. The caller still owns and must close the socket.
% !caps: !io
% -spec acr_tls_read(tlsconnection(), integer()) -> {tlsconnection(), R} | nil.
acr_tls_read(Conn, TimeoutMs) ->
    Client = tlsconnection_client(Conn),
    tls_read_loop(
        Conn,
        case al_truthy(Client) of
            true -> tlsconnection_s_key(Conn);
            false -> tlsconnection_c_key(Conn)
        end,
        case al_truthy(Client) of
            true -> tlsconnection_s_iv(Conn);
            false -> tlsconnection_c_iv(Conn)
        end,
        TimeoutMs,
        case al_truthy(Client) of
            true -> tlsconnection_s_seq(Conn);
            false -> tlsconnection_c_seq(Conn)
        end,
        ""
    ).

%% Send close_notify when the write sequence is still usable, then release the socket once.
% !caps: !io
% -spec acr_tls_close(tlsconnection()) -> boolean().
acr_tls_close(Conn) ->
    Fd = tlsconnection_fd(Conn),
    Client = tlsconnection_client(Conn),
    tls_write_enc(
        Fd,
        case al_truthy(Client) of
            true -> tlsconnection_c_key(Conn);
            false -> tlsconnection_s_key(Conn)
        end,
        case al_truthy(Client) of
            true -> tlsconnection_c_iv(Conn);
            false -> tlsconnection_s_iv(Conn)
        end,
        case al_truthy(Client) of
            true -> tlsconnection_c_seq(Conn);
            false -> tlsconnection_s_seq(Conn)
        end,
        21,
        bytes_u16_be(256)
    ),
    acr_tcp_close(Fd).

%% Tail-recursive HTTPS accept loop.
% local
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_accept_loop(integer(), string(), string(), fun((#{atom() => string()}) -> #{atom() => R})) -> boolean().
acr_https_accept_loop(Lfd, CertDer, PrivSeed, Handler) ->
    Fd = acr_tcp_accept(Lfd, 60000),
    case (not (Fd =:= nil orelse Fd =:= [])) of
        true ->
            spawn(fun() -> al_apply(fun() -> acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler) end, nil) end),
            acr_https_accept_loop(Lfd, CertDer, PrivSeed, Handler);
        false -> nil
    end.

%% Start HTTPS with a handler receiving :method, :path, :query and :body strings.
%% The returned listener handle supplies the bound port and supports stop.
% !caps: (!io !fs-ro !actors !dyn)
% -spec acr_https_start(integer(), fun((#{atom() => string()}) -> #{atom() => R}), string(), string()) -> #{atom() => integer()}.
acr_https_start(Port, Handler, CertDer, PrivSeed) ->
    Lr = acr_tcp_listen(Port),
    Lfd = al_car(Lr),
    ActualPort = al_cdr(Lr),
    Parent = self(),
    SrvPid = spawn(fun() -> al_apply(fun() -> (Parent ! [ready, ActualPort]),
    acr_https_accept_loop(Lfd, CertDer, PrivSeed, Handler) end, nil) end),
    receive
        [ready, P] -> #{lfd => Lfd, port => P}
    after 5000 ->
        error("acr-https-start timeout")
    end.

%% Get HTTPS server port.
% -spec acr_https_port(#{atom() => integer()}) -> integer().
acr_https_port(Handle) ->
    maps:get(port, Handle, nil).

%% Stop HTTPS server.
% !caps: (!io !actors)
% -spec acr_https_stop(#{atom() => integer()}) -> boolean().
acr_https_stop(Handle) ->
    acr_tcp_close(maps:get(lfd, Handle, nil)),
    true.

%% Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch.
% local
% !caps: !io
% -spec acr_https_read_req_loop(tlsconnection(), integer(), string(), integer()) -> {tlsconnection(), string()} | nil.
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
% -spec acr_https_handle_conn(integer(), string(), string(), fun((#{atom() => string()}) -> #{atom() => R})) -> boolean().
acr_https_handle_conn(Fd, CertDer, PrivSeed, Handler) ->
    Conn = tls_server_hs(Fd, CertDer, PrivSeed, 10000),
    case (Conn =:= nil orelse Conn =:= []) of
        true -> nil;
        false ->
            Rd = acr_https_read_req_loop(Conn, 10000, "", 4194304),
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

%% Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile.
% local
% !caps: !dyn
% -spec call_http_handler(fun((#{atom() => string()}) -> #{atom() => R}), string()) -> #{atom() => R}.
call_http_handler(Handler, Data) ->
    Nl = string_find(Data, "\r\n", 0),
    Line = case (Nl < 0) of
        true -> "";
        false -> al_sub(Data, 0, Nl)
    end,
    Sp1 = bytes_find_byte(Line, 0, 32),
    Sp2 = case (Sp1 < 0) of
        true -> -1;
        false -> bytes_find_byte(Line, al_wrap((Sp1 + 1)), 32)
    end,
    Method = case (Sp1 < 0) of
        true -> "";
        false -> al_sub(Line, 0, Sp1)
    end,
    Fpath = case (Sp2 < 0) of
        true -> "";
        false -> al_sub(Line, al_wrap((Sp1 + 1)), Sp2)
    end,
    Qpos = bytes_find_byte(Fpath, 0, 63),
    Path = case (Qpos < 0) of
        true -> Fpath;
        false -> al_sub(Fpath, 0, Qpos)
    end,
    Query = case (Qpos < 0) of
        true -> "";
        false -> al_sub(Fpath, al_wrap((Qpos + 1)), al_len(Fpath))
    end,
    Start = find_http_body_start(Data, 0),
    Body = case (Start < 0) of
        true -> "";
        false -> al_sub(Data, Start, al_len(Data))
    end,
    Handler(#{':method' => Method, ':path' => Path, ':query' => Query, ':body' => Body}).

%% Build simple HTTP response.
% local
% -spec build_http_resp(#{atom() => V}) -> string().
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
    ("HTTP/1.1 " ++ al_str(Status) ++ " OK\r\n" ++ "Content-Type: " ++ Ct ++ "\r\n" ++ "Content-Length: " ++ number_to_string(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body).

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

%% Find the offset after the HTTP header terminator, or -1 when incomplete.
% local
% -spec find_http_body_start(string(), integer()) -> integer().
find_http_body_start(Resp, I) ->
    End = string_find(Resp, "\r\n\r\n", I),
    case (End < 0) of
        true -> -1;
        false -> al_wrap((End + 4))
    end.

%% Accept only trailing spaces/tabs after the decimal header value.
% local
% -spec http_ows_only(string(), integer(), integer()) -> boolean().
http_ows_only(S, I, End) ->
    case (I =:= End) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                C = al_at(S, I),
                case ((C =:= 32) orelse (C =:= 9)) of
                    true ->
                        http_ows_only(S, al_wrap((I + 1)), End);
                    false -> nil
                end
            end
    end.

%% Parse a bounded decimal Content-Length with optional whitespace on either side.
% local
% -spec parse_cl_digits(string(), integer(), integer(), integer(), boolean()) -> integer().
parse_cl_digits(S, I, End, Acc, Seen) ->
    case (I >= End) of
        true ->
            case al_truthy(Seen) of
                true -> Acc;
                false -> -1
            end;
        false ->
            C = al_at(S, I),
            case ((C >= 48) andalso (C =< 57)) of
                true -> case (Acc > 419430) of
                    true -> -1;
                    false ->
                        V = al_wrap((al_wrap((Acc * 10)) + al_wrap((C - 48)))),
                        case (V > 4194304) of
                            true -> -1;
                            false -> parse_cl_digits(S, al_wrap((I + 1)), End, V, true)
                        end
                end;
                false -> case ((C =:= 32) orelse (C =:= 9)) of
                    true -> case al_truthy(Seen) of
                        true ->
                            case al_truthy(http_ows_only(S, al_wrap((I + 1)), End)) of
                                true -> Acc;
                                false -> -1
                            end;
                        false -> parse_cl_digits(S, al_wrap((I + 1)), End, Acc, nil)
                    end;
                    false -> -1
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
                            V = case ((Nl0 < al_wrap((I + 16))) orelse (not (al_at(Hdrs, al_wrap((Nl0 - 1))) =:= 13))) of
                                true -> -1;
                                false -> parse_cl_digits(Hdrs, al_wrap((I + 15)), al_wrap((Nl0 - 1)), 0, nil)
                            end,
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
% -spec acr_https_read_loop(tlsconnection(), integer(), string(), integer()) -> {tlsconnection(), string()} | nil.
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
% -spec acr_https_request_impl(string(), integer(), string(), string(), string(), string(), integer()) -> string() | nil.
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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

