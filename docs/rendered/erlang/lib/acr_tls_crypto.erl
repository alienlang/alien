% [Alien pure view (erlang) | 114 fns, 2 structs | 3 effectful]
-module(acr_tls_crypto).
-export([bytes_ct_eq/2, ascii_lower_byte/1, random32/0, random32_pair/0, bytes_xor/2, bytes_u16_be/1, bytes_u24_be/1, bytes_u32_be/1, word64_be/1, u16_be_at/2, u24_be_at/2, decimal_to_le32/1, le32_decimal/1, u32/1, zero_bytes/1, fp_small/1, fp_load/1, fp_to_bytes/1, fp_eq/2, fp_select_limb/4, scalar_bit/2, x25519_clamp_scalar/1, tls_cipher_key_len/1, hkdf_extract_impl/2, hkdf_expand_impl/3, hkdf_expand_label_impl/4, derive_secret_impl/3, zero_key/0, tls13_derive_hs_secrets/3, tls13_derive_app_secrets/3, tls13_finished_verify/2, word64_add/2, sha512_impl/1, ed_d2/0, ed_d/0, ed_by/0, ed_sqrt_minus_one/0, ed_bx/0, ed_identity/0, ed_table_store/4, ed_table_entry/3, ed_comb_digits/1, ed_comb_entry/2, ed_expand_secret/1, ed_hash_to_scalar/1, p256_decode_public/1, ecdsa_p256_verify_impl/3, p256_scalar_ok/1, ecdsa_p256_public_key_impl/1, ecdsa_p256_sign_impl/2, rsa_pss_sha256_verify_impl/4, rsa_pkcs1_sha256_verify_impl/4, der_wrap/2, der_seq/1, der_bitstring/1, ed25519_oid/0]).
-export_type([field/0]).

%% Represent an unsigned 64-bit word as two independent fixnum lanes.
-record(word64, {hi, lo}).

%% Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
%% it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
-record(p256point, {x, y, z}).

%% Ten limbs in radix 2^25.5 (26 bits for even limbs, 25 for odd) span exactly 255 bits; 2^255 folds to 19
%% modulo p. Limbs are kept nonnegative.
-type field() :: list(integer()).

% module acr_tls_crypto

%% Accumulate differences in four lanes where possible; the trip count depends only on length.
% local
% -spec bytes_ct_eq_loop(string(), string(), integer(), integer(), integer()) -> boolean().
bytes_ct_eq_loop(A, B, I, N, Diff) ->
    case (I >= N) of
        true -> (Diff =:= 0);
        false -> case (al_wrap((I + 4)) =< N) of
            true -> bytes_ct_eq_loop(A, B, al_wrap((I + 4)), N, (Diff bor (bytes_u32_at(A, I) bxor bytes_u32_at(B, I))));
            false -> bytes_ct_eq_loop(A, B, al_wrap((I + 1)), N, (Diff bor (al_at(A, I) bxor al_at(B, I))))
        end
    end.

%% Constant-time byte-string equality comparison for MAC/Finished verification.
% -spec bytes_ct_eq(string(), string()) -> boolean().
bytes_ct_eq(A, B) ->
    Na = al_len(A),
    Nb = al_len(B),
    case (not (Na =:= Nb)) of
        true -> nil;
        false -> bytes_ct_eq_loop(A, B, 0, Na, 0)
    end.

%% Lowercase one ASCII byte while leaving nonletters unchanged.
% -spec ascii_lower_byte(integer()) -> integer().
ascii_lower_byte(C) ->
    case ((C >= 65) andalso (C =< 90)) of
        true -> al_wrap((C + 32));
        false -> C
    end.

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
% !caps: !fs-ro
% -spec random32() -> string().
random32() ->
    sha256((random_uuid() ++ random_uuid() ++ random_uuid())).

%% Two independent 32-byte secrets (an ephemeral X25519 key and a hello random) expanded with HKDF from one
%% random32 seed, so a handshake reads the kernel UUID source three times instead of six.
% !caps: !fs-ro
% -spec random32_pair() -> {string(), string()}.
random32_pair() ->
    Seed = random32(),
    al_cons(hkdf_expand_label_impl(Seed, "alien key share", "", 32), hkdf_expand_label_impl(Seed, "alien hello random", "", 32)).

%% XOR equal-length byte strings from end to front to produce a forward byte list.
% local
% -spec bytes_xor_loop(string(), string(), integer(), list(string())) -> string().
bytes_xor_loop(A, B, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false -> bytes_xor_loop(A, B, al_wrap((I - 1)), al_cons(bytes_byte((al_at(A, I) bxor al_at(B, I))), Acc))
    end.

%% XOR equal-length byte strings for the per-record nonce.
% -spec bytes_xor(string(), string()) -> string().
bytes_xor(A, B) ->
    bytes_xor_loop(A, B, al_wrap((al_len(A) - 1)), nil).

%% Encode 16-bit big-endian.
% -spec bytes_u16_be(integer()) -> string().
bytes_u16_be(V) ->
    (bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Encode 24-bit big-endian.
% -spec bytes_u24_be(integer()) -> string().
bytes_u24_be(V) ->
    (bytes_byte(((V bsr 16) band 255)) ++ bytes_byte(((V bsr 8) band 255)) ++ bytes_byte((V band 255))).

%% Serialize an unsigned 32-bit word without shifting BigInts.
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
% -spec word64_be(word64()) -> string().
word64_be(V) ->
    (bytes_u32_be(word64_hi(V)) ++ bytes_u32_be(word64_lo(V))).

%% Read 16-bit big-endian from string.
% -spec u16_be_at(string(), integer()) -> integer().
u16_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 8)) bor al_at(S, al_wrap((I + 1)))).

%% Read 24-bit big-endian from string.
% -spec u24_be_at(string(), integer()) -> integer().
u24_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor al_at(S, al_wrap((I + 2))))).

%% Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
%% local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
% -spec decimal_to_le32(string()) -> string().
decimal_to_le32(Dec) ->
    Number = al_int(Dec),
    Radix = 18446744073709551616,
    Hi = al_div(Number, Radix),
    Hi2 = al_div(Hi, Radix),
    (bytes_u64(al_mod(Number, Radix)) ++ bytes_u64(al_mod(Hi, Radix)) ++ bytes_u64(al_mod(Hi2, Radix)) ++ bytes_u64(al_div(Hi2, Radix))).

%% Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
% -spec le32_decimal(string()) -> string().
le32_decimal(Input) ->
    Radix = 18446744073709551616,
    al_str((bytes_u64_at(Input, 0) + (Radix * (bytes_u64_at(Input, 8) + (Radix * (bytes_u64_at(Input, 16) + (Radix * bytes_u64_at(Input, 24)))))))).

%% Mask a fixnum to the low 32 bits.
% -spec u32(integer()) -> integer().
u32(X) ->
    (X band 4294967295).

%% Build n zero bytes eight at a time; private so its recursion skips the exported entry checks.
% local
% -spec zero_bytes_run(integer()) -> string().
zero_bytes_run(N) ->
    case (N =< 8) of
        true -> al_sub(bytes_u64(0), 0, N);
        false -> (bytes_u64(0) ++ zero_bytes_run(al_wrap((N - 8))))
    end.

%% Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
% -spec zero_bytes(integer()) -> string().
zero_bytes(N) ->
    zero_bytes_run(N).

%% Build the public field constants smaller than one limb.
% -spec fp_small(integer()) -> field().
fp_small(X) ->
    al_put(al_vec(lists:duplicate(10, 0)), 0, X).

%% Bit width of limb i.
% local
% -spec fp_width(integer()) -> integer().
fp_width(I) ->
    case ((I band 1) =:= 0) of
        true -> 26;
        false -> 25
    end.

%% Load little-endian bytes into limbs i.. through a bit accumulator (always under 34 bits), ignoring bit 255.
% local
% -spec fp_load_bits(string(), integer(), integer(), integer(), integer(), list(integer())) -> field().
fp_load_bits(S, B, Acc, Nbits, I, V) ->
    case (I =:= 10) of
        true -> V;
        false -> case (Nbits >= fp_width(I)) of
            true -> V_1 = al_put(V, I, (Acc band al_wrap((al_wrap((1 bsl (fp_width(I) band 63))) - 1)))),
            fp_load_bits(
                S,
                B,
                (Acc bsr (fp_width(I) band 63)),
                al_wrap((Nbits - fp_width(I))),
                al_wrap((I + 1)),
                V_1
            );
            false -> fp_load_bits(
                S,
                al_wrap((B + 1)),
                (Acc bor al_wrap((al_at(S, B) bsl (Nbits band 63)))),
                al_wrap((Nbits + 8)),
                I,
                V
            )
        end
    end.

%% Load a 32-byte little-endian field element, ignoring bit 255.
% -spec fp_load(string()) -> field().
fp_load(S) ->
    fp_load_bits(S, 0, 0, 0, 0, al_vec(lists:duplicate(10, 0))).

%% Copy limbs i.. of a into the unique vector v.
% local
% -spec fp_copy(field(), list(integer()), integer()) -> list(integer()).
fp_copy(A, V, I) ->
    case (I =:= 10) of
        true -> V;
        false ->
            V_1 = al_put(V, I, al_at(A, I)),
            fp_copy(A, V_1, al_wrap((I + 1)))
    end.

%% One carry pass from limb i with incoming carry c, masking each limb to its width; the carry out of limb 9 is
%% added back to limb 0 times fold (19, or 0 to drop bit 255).
% local
% -spec fp_norm_pass(list(integer()), integer(), integer(), integer()) -> list(integer()).
fp_norm_pass(V, I, C, Fold) ->
    case (I =:= 10) of
        true ->
            X = al_wrap((al_at(V, 0) + al_wrap((C * Fold)))),
            V_1 = al_put(V, 0, X),
            V_1;
        false ->
            X_1 = al_wrap((al_at(V, I) + C)),
            V_2 = al_put(V, I, (X_1 band al_wrap((al_wrap((1 bsl (fp_width(I) band 63))) - 1)))),
            fp_norm_pass(V_2, al_wrap((I + 1)), (X_1 bsr (fp_width(I) band 63)), Fold)
    end.

%% Two carry passes bring a reduced element (every limb within its width except limb 1, below 2^25 + 2^13) into
%% [0, 2^255) with every limb within its width.
% local
% -spec fp_normalize(field()) -> field().
fp_normalize(A) ->
    V = fp_norm_pass(fp_copy(A, al_vec(lists:duplicate(10, 0)), 0), 0, 0, 19),
    fp_norm_pass(V, 0, 0, 19).

%% Carry out of limb 9 when 19 is added to normalized limbs: 1 exactly when the value is at least p.
% local
% -spec fp_ge_p(field(), integer(), integer()) -> integer().
fp_ge_p(V, I, C) ->
    case (I =:= 10) of
        true -> C;
        false -> fp_ge_p(V, al_wrap((I + 1)), (al_wrap((al_at(V, I) + C)) bsr (fp_width(I) band 63)))
    end.

%% Pack normalized limbs i.. into little-endian bytes through a bit accumulator (always under 34 bits).
% local
% -spec fp_pack(field(), integer(), integer(), integer(), list(string())) -> string().
fp_pack(V, I, Acc, Nbits, Out) ->
    case (Nbits >= 8) of
        true -> fp_pack(V, I, (Acc bsr 8), al_wrap((Nbits - 8)), al_cons(bytes_byte((Acc band 255)), Out));
        false -> case (I =:= 10) of
            true -> bytes_concat(lists:reverse(al_cons(bytes_byte(Acc), Out)));
            false -> fp_pack(
                V,
                al_wrap((I + 1)),
                (Acc bor al_wrap((al_at(V, I) bsl (Nbits band 63)))),
                al_wrap((Nbits + fp_width(I))),
                Out
            )
        end
    end.

%% Canonical 32-byte encoding without data-dependent branches: after normalizing into [0, 2^255), p is subtracted
%% (add 19, drop bit 255) exactly when the value is at least p.
% -spec fp_to_bytes(field()) -> string().
fp_to_bytes(A) ->
    N = fp_normalize(A),
    X0 = al_wrap((al_at(N, 0) + al_wrap((19 * fp_ge_p(N, 0, 19))))),
    V = fp_copy(N, al_vec(lists:duplicate(10, 0)), 0),
    V_1 = al_put(V, 0, X0),
    fp_pack(fp_norm_pass(V_1, 0, 0, 0), 0, 0, 0, nil).

%% Public curve-point validation compares canonical field encodings.
% -spec fp_eq(field(), field()) -> boolean().
fp_eq(A, B) ->
    (fp_to_bytes(A) =:= fp_to_bytes(B)).

%% One limb of a masked coordinate selection.
% -spec fp_select_limb(field(), field(), integer(), integer()) -> integer().
fp_select_limb(A, B, Mask, I) ->
    X = al_at(A, I),
    (X bxor (Mask band (X bxor al_at(B, I)))).

%% Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
% -spec scalar_bit(string(), integer()) -> integer().
scalar_bit(S, I) ->
    ((al_at(S, (I bsr 3)) bsr ((I band 7) band 63)) band 1).

%% Clear the low three bits and top bit, then set bit 254 (RFC 7748).
% -spec x25519_clamp_scalar(string()) -> string().
x25519_clamp_scalar(K) ->
    (bytes_byte((al_at(K, 0) band 248)) ++ al_sub(K, 1, 31) ++ bytes_byte(((al_at(K, 31) band 127) bor 64))).

%% AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
% -spec tls_cipher_key_len(integer()) -> integer().
tls_cipher_key_len(Cipher) ->
    case (Cipher =:= 4865) of
        true -> 16;
        false -> 32
    end.

%% HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
% -spec hkdf_extract_impl(string(), string()) -> string().
hkdf_extract_impl(Salt, Ikm) ->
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
% -spec hkdf_expand_impl(string(), string(), integer()) -> string().
hkdf_expand_impl(Prk, Info, Length) ->
    case ((Length < 0) orelse (Length > 8160)) of
        true -> error("Invalid HKDF output length");
        false -> hkdf_expand_loop(Prk, Info, Length, 1, "", "")
    end.

%% Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
% -spec hkdf_expand_label_impl(string(), string(), string(), integer()) -> string().
hkdf_expand_label_impl(Secret, Label, Context, Length) ->
    TlsLabel = ("tls13 " ++ Label),
    case ((Label =:= "") orelse
        (al_len(TlsLabel) > 255) orelse
        (al_len(Context) > 255) orelse
        (Length < 0) orelse
        (Length > 8160)) of
        true -> error("Invalid TLS HKDF label or length");
        false ->
            hkdf_expand_impl(
                Secret,
                (bytes_u16_be(Length) ++ bytes_byte(al_len(TlsLabel)) ++ TlsLabel ++ bytes_byte(al_len(Context)) ++ Context),
                Length
            )
    end.

%% Derive-Secret for TLS 1.3 key schedule.
% -spec derive_secret_impl(string(), string(), string()) -> string().
derive_secret_impl(Secret, Label, Messages) ->
    hkdf_expand_label_impl(Secret, Label, sha256(Messages), 32).

%% 32 zero bytes for HKDF inputs.
% -spec zero_key() -> string().
zero_key() ->
    zero_bytes(32).

%% Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
% -spec tls13_derive_hs_secrets(string(), string(), integer()) -> #{atom() => string()}.
tls13_derive_hs_secrets(SharedSecret, HelloHash, KeyLen) ->
    EarlySecret = hkdf_extract_impl(zero_key(), zero_key()),
    Derived = derive_secret_impl(EarlySecret, "derived", ""),
    HsSecret = hkdf_extract_impl(Derived, SharedSecret),
    CHs = hkdf_expand_label_impl(HsSecret, "c hs traffic", HelloHash, 32),
    SHs = hkdf_expand_label_impl(HsSecret, "s hs traffic", HelloHash, 32),
    CKey = hkdf_expand_label_impl(CHs, "key", "", KeyLen),
    CIv = hkdf_expand_label_impl(CHs, "iv", "", 12),
    SKey = hkdf_expand_label_impl(SHs, "key", "", KeyLen),
    SIv = hkdf_expand_label_impl(SHs, "iv", "", 12),
    #{'hs-secret' => HsSecret, 'c-hs' => CHs, 's-hs' => SHs, 'c-key' => CKey, 'c-iv' => CIv, 's-key' => SKey, 's-iv' => SIv}.

%% Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
% -spec tls13_derive_app_secrets(string(), string(), integer()) -> #{atom() => string()}.
tls13_derive_app_secrets(HsSecret, FullHash, KeyLen) ->
    Derived = derive_secret_impl(HsSecret, "derived", ""),
    Master = hkdf_extract_impl(Derived, zero_key()),
    CAp = hkdf_expand_label_impl(Master, "c ap traffic", FullHash, 32),
    SAp = hkdf_expand_label_impl(Master, "s ap traffic", FullHash, 32),
    CKey = hkdf_expand_label_impl(CAp, "key", "", KeyLen),
    CIv = hkdf_expand_label_impl(CAp, "iv", "", 12),
    SKey = hkdf_expand_label_impl(SAp, "key", "", KeyLen),
    SIv = hkdf_expand_label_impl(SAp, "iv", "", 12),
    #{'c-key' => CKey, 'c-iv' => CIv, 's-key' => SKey, 's-iv' => SIv, 'c-ap' => CAp, 's-ap' => SAp}.

%% Compute finished verify data.
% -spec tls13_finished_verify(string(), string()) -> string().
tls13_finished_verify(BaseKey, Th) ->
    Fk = hkdf_expand_label_impl(BaseKey, "finished", "", 32),
    hmac_sha256(Fk, Th).

%% Add two SHA-512 words, propagating the low-lane carry before truncating.
% -spec word64_add(word64(), word64()) -> word64().
word64_add(A, B) ->
    Lo = al_wrap((word64_lo(A) + word64_lo(B))),
    make_word64(u32(al_wrap((al_wrap((word64_hi(A) + word64_hi(B))) + (Lo bsr 32)))), u32(Lo)).

%% Select y or z bitwise with x as the per-lane mask.
% local
% -spec choose32(integer(), integer(), integer()) -> integer().
choose32(X, Y, Z) ->
    (Z bxor (X band (Y bxor Z))).

%% Take the majority of three bits in parallel across a lane.
% local
% -spec majority32(integer(), integer(), integer()) -> integer().
majority32(X, Y, Z) ->
    ((X band Y) bor ((X bor Y) band Z)).

%% Read a 32-bit word in SHA-512's big-endian wire order.
% local
% -spec u32_be_at(string(), integer()) -> integer().
u32_be_at(S, I) ->
    (al_wrap((u16_be_at(S, I) bsl 16)) bor u16_be_at(S, al_wrap((I + 2)))).

%% Emit one 32-bit lane (half 0 high, 1 low) of the 64-bit word hi:lo rotated right by n (shift when shr is true).
%% Bits shifted past bit 31 are masked off, so the fixnum's own upper bits never matter.
% @macro
w64_rot(Hi, Lo, N, Half, Shr) ->
    Swap = (N >= 32),
    K = case al_truthy(Swap) of
        true -> (N - 32);
        false -> N
    end,
    A = case al_truthy(Swap) of
        true -> Lo;
        false -> Hi
    end,
    B = case al_truthy(Swap) of
        true -> Hi;
        false -> Lo
    end,
    case (al_truthy(Shr) andalso (Half == 0)) of
        true -> [fxshr, Hi, N];
        false -> case al_truthy(Shr) of
            true -> [fxand, [fxor, [fxshr, Lo, N], [fxshl, Hi, (32 - N)]], 4294967295];
            false -> case (Half == 0) of
                true -> [fxand, [fxor, [fxshr, A, K], [fxshl, B, (32 - K)]], 4294967295];
                false -> [fxand, [fxor, [fxshr, B, K], [fxshl, A, (32 - K)]], 4294967295]
            end
        end
    end.

%% Emit one lane of a SHA-512 sigma: the XOR of rotations r1 and r2 and a rotation (or, for the message schedule's
%% lowercase sigmas, a shift) r3.
% @macro
w64_sigma(Hi, Lo, R1, R2, R3, Half, Shr) ->
    [
        fxxor,
        [fxxor, ['w64-rot', Hi, Lo, R1, Half, nil], ['w64-rot', Hi, Lo, R2, Half, nil]],
        ['w64-rot', Hi, Lo, R3, Half, Shr]
    ].

%% Emit a static byte string of 32-bit words, four little-endian bytes each, for indexed bytes-u32-at reads.
% @macro
u32_table_lit(Words) ->
    Go = fun(Self, Ws, Acc) -> case (Ws =:= nil orelse Ws =:= []) of
            true -> bytes_concat(lists:reverse(Acc));
            false ->
                W = al_car(Ws),
                Self(Self, al_cdr(Ws), al_cons((bytes_byte(al_mod(W, 256)) ++ bytes_byte(al_mod(al_div(W, 256), 256)) ++ bytes_byte(al_mod(al_div(W, 65536), 256)) ++ bytes_byte(al_div(W, 16777216))), Acc))
        end end,
    Go(Go, Words, nil).

%% SHA-512 round constants as (high, low) 32-bit word pairs.
% local
% -spec sha512_k() -> string().
sha512_k() ->
    u32_table_lit([1116352408, 3609767458, 1899447441, 602891725, 3049323471, 3964484399, 3921009573, 2173295548, 961987163, 4081628472, 1508970993, 3053834265, 2453635748, 2937671579, 2870763221, 3664609560, 3624381080, 2734883394, 310598401, 1164996542, 607225278, 1323610764, 1426881987, 3590304994, 1925078388, 4068182383, 2162078206, 991336113, 2614888103, 633803317, 3248222580, 3479774868, 3835390401, 2666613458, 4022224774, 944711139, 264347078, 2341262773, 604807628, 2007800933, 770255983, 1495990901, 1249150122, 1856431235, 1555081692, 3175218132, 1996064986, 2198950837, 2554220882, 3999719339, 2821834349, 766784016, 2952996808, 2566594879, 3210313671, 3203337956, 3336571891, 1034457026, 3584528711, 2466948901, 113926993, 3758326383, 338241895, 168717936, 666307205, 1188179964, 773529912, 1546045734, 1294757372, 1522805485, 1396182291, 2643833823, 1695183700, 2343527390, 1986661051, 1014477480, 2177026350, 1206759142, 2456956037, 344077627, 2730485921, 1290863460, 2820302411, 3158454273, 3259730800, 3505952657, 3345764771, 106217008, 3516065817, 3606008344, 3600352804, 1432725776, 4094571909, 1467031594, 275423344, 851169720, 430227734, 3100823752, 506948616, 1363258195, 659060556, 3750685593, 883997877, 3785050280, 958139571, 3318307427, 1322822218, 3812723403, 1537002063, 2003034995, 1747873779, 3602036899, 1955562222, 1575990012, 2024104815, 1125592928, 2227730452, 2716904306, 2361852424, 442776044, 2428436474, 593698344, 2756734187, 3733110249, 3204031479, 2999351573, 3329325298, 3815920427, 3391569614, 3928383900, 3515267271, 566280711, 3940187606, 3454069534, 4118630271, 4000239992, 116418474, 1914138554, 174292421, 2731055270, 289380356, 3203993006, 460393269, 320620315, 685471733, 587496836, 852142971, 1086792851, 1017036298, 365543100, 1126000580, 2618297676, 1288033470, 3409855158, 1501505948, 4234509866, 1607167915, 987167468, 1816402316, 1246189591]).

%% SHA-512 initial hash values as (high, low) 32-bit word pairs.
% local
% -spec sha512_h0() -> string().
sha512_h0() ->
    u32_table_lit([1779033703, 4089235720, 3144134277, 2227873595, 1013904242, 4271175723, 2773480762, 1595750129, 1359893119, 2917565137, 2600822924, 725511199, 528734635, 4215389547, 1541459225, 327033209]).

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

%% Fill the 80-word schedule in place as (high, low) lanes, the first 16 words loaded big-endian from the block.
% local
% -spec sha512_schedule(string(), integer(), integer(), list(integer())) -> list(integer()).
sha512_schedule(Msg, Off, I, W) ->
    case (I =:= 80) of
        true -> W;
        false -> case (I < 16) of
            true -> P = al_wrap((Off + al_wrap((I * 8)))),
            W_1 = al_put(W, al_wrap((I * 2)), u32_be_at(Msg, P)),
            W_2 = al_put(W_1, al_wrap((al_wrap((I * 2)) + 1)), u32_be_at(Msg, al_wrap((P + 4)))),
            sha512_schedule(Msg, Off, al_wrap((I + 1)), W_2);
            false -> J = al_wrap((I * 2)),
            Ah = al_at(W, al_wrap((J - 4))),
            Al = al_at(W, al_wrap((J - 3))),
            Bh = al_at(W, al_wrap((J - 30))),
            Bl = al_at(W, al_wrap((J - 29))),
            Lo = al_wrap((al_wrap((w64_sigma(Ah, Al, 19, 61, 6, 1, true) + al_at(W, al_wrap((J - 13))))) + al_wrap((w64_sigma(Bh, Bl, 1, 8, 7, 1, true) + al_at(W, al_wrap((J - 31))))))),
            Hi = al_wrap((al_wrap((w64_sigma(Ah, Al, 19, 61, 6, 0, true) + al_at(W, al_wrap((J - 14))))) + al_wrap((al_wrap((w64_sigma(Bh, Bl, 1, 8, 7, 0, true) + al_at(W, al_wrap((J - 32))))) + (Lo bsr 32))))),
            W_3 = al_put(W, J, u32(Hi)),
            W_4 = al_put(W_3, al_wrap((J + 1)), u32(Lo)),
            sha512_schedule(Msg, Off, al_wrap((I + 1)), W_4)
        end
    end.

%% Run rounds i..79 on the working variables a..h held as (high, low) 32-bit lanes in locals, so a round allocates
%% nothing; returns the final working variables.
% local
% -spec sha512_rounds(string(), list(integer()), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> list(integer()).
sha512_rounds(K, W, I, Ah, Al, Bh, Bl, Ch, Cl, Dh, Dl, Eh, El, Fh, Fl, Gh, Gl, Hh, Hl) ->
    case (I =:= 80) of
        true -> al_vec([Ah, Al, Bh, Bl, Ch, Cl, Dh, Dl, Eh, El, Fh, Fl, Gh, Gl, Hh, Hl]);
        false ->
            T1l = al_wrap((al_wrap((al_wrap((Hl + w64_sigma(Eh, El, 14, 18, 41, 1, nil))) + choose32(El, Fl, Gl))) + al_wrap((bytes_u32_at(K, al_wrap((al_wrap((I * 8)) + 4))) + al_at(W, al_wrap((al_wrap((I * 2)) + 1))))))),
            T1h = al_wrap((al_wrap((al_wrap((Hh + w64_sigma(Eh, El, 14, 18, 41, 0, nil))) + choose32(Eh, Fh, Gh))) + al_wrap((al_wrap((bytes_u32_at(K, al_wrap((I * 8))) + al_at(W, al_wrap((I * 2))))) + (T1l bsr 32))))),
            T2l = al_wrap((w64_sigma(Ah, Al, 28, 34, 39, 1, nil) + majority32(Al, Bl, Cl))),
            T2h = al_wrap((al_wrap((w64_sigma(Ah, Al, 28, 34, 39, 0, nil) + majority32(Ah, Bh, Ch))) + (T2l bsr 32))),
            Nel = al_wrap((Dl + u32(T1l))),
            Nal = al_wrap((u32(T1l) + u32(T2l))),
            sha512_rounds(
                K,
                W,
                al_wrap((I + 1)),
                u32(al_wrap((al_wrap((T1h + T2h)) + (Nal bsr 32)))),
                u32(Nal),
                Ah,
                Al,
                Bh,
                Bl,
                Ch,
                Cl,
                u32(al_wrap((al_wrap((Dh + T1h)) + (Nel bsr 32)))),
                u32(Nel),
                Eh,
                El,
                Fh,
                Fl,
                Gh,
                Gl
            )
    end.

%% Add the working variables to the chaining state lane pair by lane pair, modulo 2^64.
% local
% -spec sha512_add(list(integer()), list(integer()), integer(), list(integer())) -> list(integer()).
sha512_add(H, V, I, Out) ->
    case (I =:= 16) of
        true -> Out;
        false ->
            Lo = al_wrap((al_at(H, al_wrap((I + 1))) + al_at(V, al_wrap((I + 1))))),
            Out_1 = al_put(Out, I, u32(al_wrap((al_wrap((al_at(H, I) + al_at(V, I))) + (Lo bsr 32))))),
            Out_2 = al_put(Out_1, al_wrap((I + 1)), u32(Lo)),
            sha512_add(H, V, al_wrap((I + 2)), Out_2)
    end.

%% Serialize the sixteen state lanes big-endian.
% local
% -spec sha512_out(list(integer()), integer(), list(string())) -> string().
sha512_out(H, I, Acc) ->
    case (I < 0) of
        true -> bytes_concat(Acc);
        false -> sha512_out(H, al_wrap((I - 1)), al_cons(bytes_u32_be(al_at(H, I)), Acc))
    end.

%% Compress each 128-byte block of the padded message into the state h.
% local
% -spec sha512_loop(string(), integer(), string(), list(integer())) -> string().
sha512_loop(Msg, Off, K, H) ->
    case (Off >= al_len(Msg)) of
        true -> sha512_out(H, 15, nil);
        false ->
            W = sha512_schedule(Msg, Off, 0, al_vec(lists:duplicate(160, 0))),
            sha512_loop(
                Msg,
                al_wrap((Off + 128)),
                K,
                sha512_add(
                    H,
                    sha512_rounds(
                        K,
                        W,
                        0,
                        al_at(H, 0),
                        al_at(H, 1),
                        al_at(H, 2),
                        al_at(H, 3),
                        al_at(H, 4),
                        al_at(H, 5),
                        al_at(H, 6),
                        al_at(H, 7),
                        al_at(H, 8),
                        al_at(H, 9),
                        al_at(H, 10),
                        al_at(H, 11),
                        al_at(H, 12),
                        al_at(H, 13),
                        al_at(H, 14),
                        al_at(H, 15)
                    ),
                    0,
                    al_vec(lists:duplicate(16, 0))
                )
            )
    end.

%% Initial state lanes read from the static table.
% local
% -spec sha512_init(string(), integer(), list(integer())) -> list(integer()).
sha512_init(T0, I, V) ->
    case (I =:= 16) of
        true -> V;
        false ->
            V_1 = al_put(V, I, bytes_u32_at(T0, al_wrap((I * 4)))),
            sha512_init(T0, al_wrap((I + 1)), V_1)
    end.

%% Compute the raw, 64-byte SHA-512 digest.
% -spec sha512_impl(string()) -> string().
sha512_impl(Msg) ->
    sha512_loop(
        sha512_pad(Msg),
        0,
        sha512_k(),
        sha512_init(sha512_h0(), 0, al_vec(lists:duplicate(16, 0)))
    ).

%% Twice the Edwards constant, used in the extended-coordinate addition formula.
% -spec ed_d2() -> field().
ed_d2() ->
    al_vec([45281625, 27714825, 36363642, 13898781, 229458, 15978800, 54557047, 27058993, 29715967, 9444199]).

%% Ed25519 curve constant d = -121665 / 121666 mod p.
% -spec ed_d() -> field().
ed_d() ->
    al_vec([56195235, 13857412, 51736253, 6949390, 114729, 24766616, 60832955, 30306712, 48412415, 21499315]).

%% Ed25519 base point y coordinate (4/5 mod p).
% -spec ed_by() -> field().
ed_by() ->
    al_vec([40265304, 26843545, 13421772, 20132659, 26843545, 6710886, 53687091, 13421772, 40265318, 26843545]).

%% RFC 8032 square root of -1, used when the first root candidate has the opposite square.
% -spec ed_sqrt_minus_one() -> field().
ed_sqrt_minus_one() ->
    al_vec([34513072, 25610706, 9377949, 3500415, 12389472, 33281959, 41962654, 31548777, 326685, 11406482]).

%% Ed25519 base point x coordinate.
% -spec ed_bx() -> field().
ed_bx() ->
    al_vec([52811034, 25909283, 16144682, 17082669, 27570973, 30858332, 40966398, 8378388, 20764389, 8758491]).

%% Ed25519 identity point.
% -spec ed_identity() -> list(field()).
ed_identity() ->
    [fp_small(0), fp_small(1), fp_small(1), fp_small(0)].

%% Copy the four 10-limb coordinates of one point into its 40-limb slot of a flat table.
% -spec ed_table_store(list(integer()), list(field()), integer(), integer()) -> list(integer()).
ed_table_store(Tbl, Pt, Base, I) ->
    case (I =:= 40) of
        true -> Tbl;
        false ->
            Tbl_1 = al_put(Tbl, al_wrap((Base + I)), al_at(al_nth(al_wrap(al_div(I, 10)), Pt), al_mod(I, 10))),
            ed_table_store(Tbl_1, Pt, Base, al_wrap((I + 1)))
    end.

%% Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
% local
% -spec ed_digit_masks(integer(), list(integer()), integer()) -> list(integer()).
ed_digit_masks(Digit, M, J) ->
    case (J =:= 16) of
        true -> M;
        false ->
            M_1 = al_put(M, J, al_wrap((0 - ((al_wrap(((J bxor Digit) - 1)) bsr 8) band 1)))),
            ed_digit_masks(Digit, M_1, al_wrap((J + 1)))
    end.

%% OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
% local
% -spec ed_table_limb(list(integer()), list(integer()), integer(), integer(), integer()) -> integer().
ed_table_limb(Tbl, Masks, Off, J, Acc) ->
    case (J =:= 16) of
        true -> Acc;
        false ->
            ed_table_limb(
                Tbl,
                Masks,
                al_wrap((Off + 40)),
                al_wrap((J + 1)),
                (Acc bor (al_at(Masks, J) band al_at(Tbl, Off)))
            )
    end.

%% Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
% local
% -spec ed_table_coord(list(integer()), list(integer()) | nil, integer(), integer(), list(integer()), integer()) -> field().
ed_table_coord(Tbl, Masks, Digit, C, V, I) ->
    case (I =:= 10) of
        true -> V;
        false ->
            Off = al_wrap((al_wrap((C * 10)) + I)),
            X = case (Masks =:= nil orelse Masks =:= []) of
                true -> al_at(Tbl, al_wrap((al_wrap((Digit * 40)) + Off)));
                false -> ed_table_limb(Tbl, Masks, Off, 0, 0)
            end,
            V_1 = al_put(V, I, X),
            ed_table_coord(Tbl, Masks, Digit, C, V_1, al_wrap((I + 1)))
    end.

%% Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
% -spec ed_table_entry(list(integer()), integer(), boolean()) -> list(field()).
ed_table_entry(Tbl, Digit, Secret) ->
    Masks = case al_truthy(Secret) of
        true -> ed_digit_masks(Digit, al_vec(lists:duplicate(16, 0)), 0);
        false -> nil
    end,
    [
        ed_table_coord(Tbl, Masks, Digit, 0, al_vec(lists:duplicate(10, 0)), 0),
        ed_table_coord(Tbl, Masks, Digit, 1, al_vec(lists:duplicate(10, 0)), 0),
        ed_table_coord(Tbl, Masks, Digit, 2, al_vec(lists:duplicate(10, 0)), 0),
        ed_table_coord(Tbl, Masks, Digit, 3, al_vec(lists:duplicate(10, 0)), 0)
    ].

%% Emit, at compile time with exact integers, the radix-16 comb table for the Ed25519 base point B as one byte
%% string: for j = 0..31 and k = 1..8 the affine Niels form (y+x, y-x, 2dxy) of [k * 256^j]B, each coordinate as
%% ten radix-2^25.5 limbs of four little-endian bytes (120 bytes per entry, 30,720 bytes in all).
% @macro
ed_comb_table_lit() ->
    P = 57896044618658097711785492504343953926634992332820282019728792003956564819949,
    Pow = fun(Self, B, E, Acc) -> case (E == 0) of
            true -> Acc;
            false ->
                Self(Self, al_mod((B * B), P), al_div(E, 2), case (al_mod(E, 2) == 1) of
    true -> al_mod((Acc * B), P);
    false -> Acc
end)
        end end,
    Inv = fun(X) -> Pow(Pow, al_mod(X, P), (P - 2), 1) end,
    D = al_mod((-121665 * Inv(121666)), P),
    Add = fun(A, B_1) -> X1 = al_car(A),
        Y1 = al_cdr(A),
        X2 = al_car(B_1),
        Y2 = al_cdr(B_1),
        K = al_mod(((((D * X1) * X2) * Y1) * Y2), P),
        Q = Inv(((1 + K) * (1 - K))),
        al_cons(al_mod(((((X1 * Y2) + (Y1 * X2)) * (1 - K)) * Q), P), al_mod(((((Y1 * Y2) + (X1 * X2)) * (1 + K)) * Q), P)) end,
    Limbs = fun(Self_1, V, I, Acc_1) -> case (I == 10) of
            true -> Acc_1;
            false ->
                W = case (al_mod(I, 2) == 0) of
                    true -> 67108864;
                    false -> 33554432
                end,
                L = al_mod(V, W),
                Self_1(Self_1, al_div(V, W), (I + 1), [bytes_byte(al_div(L, 16777216)) | [bytes_byte(al_mod(al_div(L, 65536), 256)) | [bytes_byte(al_mod(al_div(L, 256), 256)) | al_cons(bytes_byte(al_mod(L, 256)), Acc_1)]]])
        end end,
    Niels = fun(Pt, Acc_2) -> X_1 = al_car(Pt),
        Y = al_cdr(Pt),
        Limbs(Limbs, al_mod((((2 * D) * X_1) * Y), P), 0, Limbs(Limbs, al_mod((Y - X_1), P), 0, Limbs(Limbs, al_mod((Y + X_1), P), 0, Acc_2))) end,
    Dbl = fun(Self_2, Pt_1, N) -> case (N == 0) of
            true -> Pt_1;
            false -> Self_2(Self_2, Add(Pt_1, Pt_1), (N - 1))
        end end,
    Entries = fun(Self_3, Base, Cur, K_1, Acc_3) -> Acc_4 = Niels(Cur, Acc_3),
        case (K_1 == 8) of
            true -> al_cons(Dbl(Dbl, Cur, 5), Acc_4);
            false -> Self_3(Self_3, Base, Add(Cur, Base), (K_1 + 1), Acc_4)
        end end,
    Tables = fun(Self_4, Base_1, J, Acc_5) -> case (J == 32) of
            true -> Acc_5;
            false ->
                R = Entries(Entries, Base_1, Base_1, 1, Acc_5),
                Self_4(Self_4, al_car(R), (J + 1), al_cdr(R))
        end end,
    B_2 = al_cons(15112221349535400772501151409588531511454012693041857206046113283949847762202, 46316835694926478169428394003475163141307993866256225615783033603165251855960),
    bytes_concat(lists:reverse(Tables(Tables, B_2, 0, nil))).

%% The comb table above as a static constant string.
% local
% -spec ed_comb_table() -> string().
ed_comb_table() ->
    ed_comb_table_lit().

%% Recode a scalar below 2^255 into 64 signed radix-16 digits in [-8, 8) (the top digit in [0, 8]) with
%% arithmetic carries only, so no step branches on a secret nibble.
% local
% -spec ed_comb_recode(string(), integer(), integer(), list(integer())) -> list(integer()).
ed_comb_recode(S, I, Carry, E) ->
    case (I =:= 64) of
        true -> E;
        false ->
            V = al_wrap((((al_at(S, (I bsr 1)) bsr (al_wrap(((I band 1) bsl 2)) band 63)) band 15) + Carry)),
            C = case (I =:= 63) of
                true -> 0;
                false -> (al_wrap((V + 8)) bsr 4)
            end,
            E_1 = al_put(E, I, al_wrap((V - al_wrap((C bsl 4))))),
            ed_comb_recode(S, al_wrap((I + 1)), C, E_1)
    end.

%% Signed radix-16 digits of a 32-byte little-endian scalar below 2^255; every caller passes a clamped or reduced
%% scalar, so the range check never depends on secret data.
% -spec ed_comb_digits(string()) -> list(integer()).
ed_comb_digits(S) ->
    case ((not (al_len(S) =:= 32)) orelse (al_at(S, 31) >= 128)) of
        true -> error("Ed25519 comb scalar must be below 2^255");
        false -> ed_comb_recode(S, 0, 0, al_vec(lists:duplicate(64, 0)))
    end.

%% All-ones when a equals b (both in 0..15), else zero, without a branch.
% local
% -spec ct_eq_mask(integer(), integer()) -> integer().
ct_eq_mask(A, B) ->
    al_wrap((0 - ((al_wrap(((A bxor B) - 1)) bsr 8) band 1))).

%% One limb at byte offset off of every entry of a comb row, each under its mask; all eight are always read.
% local
% -spec ed_comb_limb(string(), integer(), list(integer())) -> integer().
ed_comb_limb(Tbl, Off, M) ->
    ((((al_at(M, 1) band bytes_u32_at(Tbl, Off)) bor (al_at(M, 2) band bytes_u32_at(Tbl, al_wrap((Off + 120))))) bor ((al_at(M, 3) band bytes_u32_at(Tbl, al_wrap((Off + 240)))) bor (al_at(M, 4) band bytes_u32_at(Tbl, al_wrap((Off + 360)))))) bor (((al_at(M, 5) band bytes_u32_at(Tbl, al_wrap((Off + 480)))) bor (al_at(M, 6) band bytes_u32_at(Tbl, al_wrap((Off + 600))))) bor ((al_at(M, 7) band bytes_u32_at(Tbl, al_wrap((Off + 720)))) bor (al_at(M, 8) band bytes_u32_at(Tbl, al_wrap((Off + 840))))))).

%% Coordinate limbs i.. read from byte offset off; the identity's (1, 1, 0) is or-ed in under mask m[0].
% local
% -spec ed_comb_coord(string(), integer(), list(integer()), integer(), list(integer()), integer()) -> field().
ed_comb_coord(Tbl, Off, M, One, V, I) ->
    case (I =:= 10) of
        true -> V;
        false ->
            V_1 = al_put(V, I, (ed_comb_limb(Tbl, al_wrap((Off + al_wrap((I * 4)))), M) bor case (I =:= 0) of
    true -> (One band al_at(M, 0));
    false -> 0
end)),
            ed_comb_coord(Tbl, Off, M, One, V_1, al_wrap((I + 1)))
    end.

%% Masks selecting entry |digit| (0 meaning the identity) of a comb row.
% local
% -spec ed_comb_masks(integer(), list(integer()), integer()) -> list(integer()).
ed_comb_masks(A, M, J) ->
    case (J =:= 9) of
        true -> M;
        false ->
            M_1 = al_put(M, J, ct_eq_mask(A, J)),
            ed_comb_masks(A, M_1, al_wrap((J + 1)))
    end.

%% Niels coordinates (y+x, y-x, 2dxy) of [|digit| * 256^row]B and the digit's sign bit (1 when negative), read
%% with a full masked scan of the row; the caller applies the sign with masked selection.
% -spec ed_comb_entry(integer(), integer()) -> {list(field()), integer()}.
ed_comb_entry(Row, Digit) ->
    Neg = ((al_wrap((Digit + 16)) bsr 4) bxor 1),
    A = al_wrap((Digit - al_wrap((al_wrap((2 * Neg)) * Digit)))),
    M = ed_comb_masks(A, al_vec(lists:duplicate(9, 0)), 0),
    Tbl = ed_comb_table(),
    Base = al_wrap((Row * 960)),
    al_cons([
    ed_comb_coord(Tbl, Base, M, 1, al_vec(lists:duplicate(10, 0)), 0),
    ed_comb_coord(Tbl, al_wrap((Base + 40)), M, 1, al_vec(lists:duplicate(10, 0)), 0),
    ed_comb_coord(Tbl, al_wrap((Base + 80)), M, 0, al_vec(lists:duplicate(10, 0)), 0)
], Neg).

%% Expand Ed25519 secret: returns (cons scalar prefix).
% -spec ed_expand_secret(string()) -> {string(), string()}.
ed_expand_secret(Seed) ->
    H = sha512_impl(Seed),
    ABytes = al_sub(H, 0, 32),
    B0 = (al_at(ABytes, 0) band 248),
    B31 = ((al_at(ABytes, 31) band 63) bor 64),
    A = (bytes_byte(B0) ++ al_sub(ABytes, 1, 31) ++ bytes_byte(B31)),
    al_cons(A, al_sub(H, 32, 64)).

%% Reduce the 64-byte little-endian hash modulo the group order.
% -spec ed_hash_to_scalar(string()) -> string().
ed_hash_to_scalar(H) ->
    decimal_to_le32(al_str(al_mod((al_int(le32_decimal(al_sub(H, 0, 32))) + (115792089237316195423570985008687907853269984665640564039457584007913129639936 * al_int(le32_decimal(al_sub(H, 32, 64))))), 7237005577332262213973186563042994240857116359379907606001950938285454250989))).

%% Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
% local
% -spec decimal_mul_byte_loop(string(), integer(), integer(), string()) -> string().
decimal_mul_byte_loop(S, I, Carry, Acc) ->
    case (I < 0) of
        true ->
            case (Carry =:= 0) of
                true -> Acc;
                false -> (al_str(Carry) ++ Acc)
            end;
        false ->
            V = al_wrap((al_wrap((al_wrap((al_at(S, I) - 48)) * 256)) + Carry)),
            Digit = al_mod(V, 10),
            decimal_mul_byte_loop(
                S,
                al_wrap((I - 1)),
                al_wrap(al_div(V, 10)),
                (bytes_byte(al_wrap((48 + Digit))) ++ Acc)
            )
    end.

%% Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
% local
% -spec be_to_decimal_loop(string(), integer(), string()) -> string().
be_to_decimal_loop(S, I, V) ->
    case (I >= al_len(S)) of
        true -> V;
        false ->
            be_to_decimal_loop(
                S,
                al_wrap((I + 1)),
                decimal_mul_byte_loop(V, al_wrap((al_len(V) - 1)), al_at(S, I), "")
            )
    end.

%% Emit fixed-width bytes while carrying the exact value as a decimal string.
% local
% -spec int_string_to_be_loop(string(), integer(), list(string())) -> string().
int_string_to_be_loop(V, N, Acc) ->
    case (N =:= 0) of
        true -> bytes_concat(Acc);
        false ->
            Number = al_int(V),
            int_string_to_be_loop(
                al_str(al_div(Number, 256)),
                al_wrap((N - 1)),
                al_cons(bytes_byte(al_int(al_mod(Number, 256))), Acc)
            )
    end.

%% Count significant bits while carrying the exact value as decimal text.
% local
% -spec int_bit_length(string(), integer()) -> integer().
int_bit_length(V, N) ->
    Number = al_int(V),
    case (Number == 0) of
        true -> N;
        false -> int_bit_length(al_str(al_div(Number, 2)), al_wrap((N + 1)))
    end.

%% Binary modular exponentiation with exact state serialized across recursive calls.
% local
% -spec mod_pow_loop(string(), string(), string(), string()) -> string().
mod_pow_loop(BaseStr, ExpStr, MStr, AccStr) ->
    Base = al_int(BaseStr),
    Exp = al_int(ExpStr),
    M = al_int(MStr),
    Acc = al_int(AccStr),
    case (Exp == 0) of
        true -> AccStr;
        false ->
            mod_pow_loop(
                al_str(al_mod((Base * Base), M)),
                al_str(al_div(Exp, 2)),
                MStr,
                al_str(case (al_mod(Exp, 2) == 1) of
                    true -> al_mod((Acc * Base), M);
                    false -> Acc
                end)
            )
    end.

make_p256point(X, Y, Z) -> #p256point{x = X, y = Y, z = Z}.
p256point_p(X) -> is_record(X, p256point).
p256point_x(#p256point{x = Val}) -> Val.
p256point_with_x(Rec, Val) -> Rec#p256point{x = Val}.
p256point_y(#p256point{y = Val}) -> Val.
p256point_with_y(Rec, Val) -> Rec#p256point{y = Val}.
p256point_z(#p256point{z = Val}) -> Val.
p256point_with_z(Rec, Val) -> Rec#p256point{z = Val}.

%% Return the P-256 identity point.
% local
% -spec p256_infinity() -> p256point().
p256_infinity() ->
    make_p256point("0", "1", "0").

%% Double a Jacobian point using the a=-3 formulas from SEC 1.
% local
% -spec p256_double(p256point()) -> p256point().
p256_double(P) ->
    Y = al_int(p256point_y(P)),
    Z = al_int(p256point_z(P)),
    case ((Z == 0) orelse (Y == 0)) of
        true -> p256_infinity();
        false ->
            Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            X = al_int(p256point_x(P)),
            Yy = al_mod((Y * Y), Pp),
            Yyyy = al_mod((Yy * Yy), Pp),
            Zz = al_mod((Z * Z), Pp),
            S = al_mod((4 * (X * Yy)), Pp),
            M = al_mod((3 * (al_mod((X - Zz), Pp) * al_mod((X + Zz), Pp))), Pp),
            Nx = al_mod(((M * M) - (2 * S)), Pp),
            Ny = al_mod(((M * al_mod((S - Nx), Pp)) - (8 * Yyyy)), Pp),
            Nz = al_mod((2 * (Y * Z)), Pp),
            make_p256point(al_str(Nx), al_str(Ny), al_str(Nz))
    end.

%% Add two Jacobian points, handling identity, equality and opposite points explicitly.
% local
% -spec p256_add(p256point(), p256point()) -> p256point().
p256_add(P, Q) ->
    Pz = al_int(p256point_z(P)),
    Qz = al_int(p256point_z(Q)),
    case (Pz == 0) of
        true -> Q;
        false -> case (Qz == 0) of
            true -> P;
            false -> Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            Z1z1 = al_mod((Pz * Pz), Pp),
            Z2z2 = al_mod((Qz * Qz), Pp),
            U1 = al_mod((al_int(p256point_x(P)) * Z2z2), Pp),
            U2 = al_mod((al_int(p256point_x(Q)) * Z1z1), Pp),
            S1 = al_mod((al_int(p256point_y(P)) * (Qz * Z2z2)), Pp),
            S2 = al_mod((al_int(p256point_y(Q)) * (Pz * Z1z1)), Pp),
            case (U1 == U2) of
                true ->
                    case (S1 == S2) of
                        true -> p256_double(P);
                        false -> p256_infinity()
                    end;
                false ->
                    H = al_mod((U2 - U1), Pp),
                    R = al_mod((S2 - S1), Pp),
                    Hh = al_mod((H * H), Pp),
                    Hhh = al_mod((H * Hh), Pp),
                    V = al_mod((U1 * Hh), Pp),
                    Nx = al_mod((((R * R) - Hhh) - (2 * V)), Pp),
                    Ny = al_mod(((R * al_mod((V - Nx), Pp)) - (S1 * Hhh)), Pp),
                    Nz = al_mod((H * (Pz * Qz)), Pp),
                    make_p256point(al_str(Nx), al_str(Ny), al_str(Nz))
            end
        end
    end.

%% Multiply a public P-256 point with double-and-add using a serialized scalar.
% local
% -spec p256_mul_loop(string(), p256point(), p256point()) -> p256point().
p256_mul_loop(KStr, P, Acc) ->
    K = al_int(KStr),
    case (K == 0) of
        true -> Acc;
        false ->
            p256_mul_loop(
                al_str(al_div(K, 2)),
                p256_double(P),
                case (al_mod(K, 2) == 1) of
                    true -> p256_add(Acc, P);
                    false -> Acc
                end
            )
    end.

%% Convert a non-infinity Jacobian x coordinate to serialized affine form.
% local
% -spec p256_affine_x(p256point()) -> string().
p256_affine_x(P) ->
    Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
    Zi = al_int(mod_pow_loop(al_str(al_mod(al_int(p256point_z(P)), Pp)), al_str((Pp - 2)), al_str(Pp), "1")),
    Zi2 = al_mod((Zi * Zi), Pp),
    al_str(al_mod((al_int(p256point_x(P)) * Zi2), Pp)).

%% Validate and decode an uncompressed SEC1 P-256 public point.
% -spec p256_decode_public(string()) -> p256point() | nil.
p256_decode_public(Wire) ->
    case ((not (al_len(Wire) =:= 65)) orelse (not (al_at(Wire, 0) =:= 4))) of
        true -> nil;
        false ->
            Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            X = al_int(be_to_decimal_loop(al_sub(Wire, 1, 33), 0, "0")),
            Y = al_int(be_to_decimal_loop(al_sub(Wire, 33, 65), 0, "0")),
            case ((X >= Pp) orelse
                (Y >= Pp) orelse
                (not (al_mod((Y * Y), Pp) == al_mod(((((X * X) * X) - (3 * X)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291), Pp)))) of
                true -> nil;
                false -> make_p256point(al_str(X), al_str(Y), "1")
            end
    end.

%% Parse one canonical positive DER INTEGER and return its value and next offset.
% local
% -spec der_positive_integer(string(), integer(), integer()) -> {string(), integer()} | nil.
der_positive_integer(S, Off, End) ->
    case ((al_wrap((Off + 2)) > End) orelse (not (al_at(S, Off) =:= 2))) of
        true -> nil;
        false ->
            N = al_at(S, al_wrap((Off + 1))),
            Start = al_wrap((Off + 2)),
            Next = al_wrap((Start + N)),
            case ((N =:= 0) orelse
                (N >= 128) orelse
                (Next > End) orelse
                (not ((al_at(S, Start) band 128) =:= 0)) orelse
                ((N > 1) andalso
                    (al_at(S, Start) =:= 0) andalso
                    ((al_at(S, al_wrap((Start + 1))) band 128) =:= 0))) of
                true -> nil;
                false -> al_cons(al_str(al_int(be_to_decimal_loop(al_sub(S, Start, Next), 0, "0"))), Next)
            end
    end.

%% Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
% local
% -spec ecdsa_der_rs(string()) -> {string(), string()} | nil.
ecdsa_der_rs(Sig) ->
    case ((al_len(Sig) < 6) orelse
        (not (al_at(Sig, 0) =:= 48)) orelse
        (not (al_at(Sig, 1) =:= al_wrap((al_len(Sig) - 2)))) orelse
        (al_len(Sig) >= 128)) of
        true -> nil;
        false ->
            R = der_positive_integer(Sig, 2, al_len(Sig)),
            case (R =:= nil orelse R =:= []) of
                true -> nil;
                false ->
                    S = der_positive_integer(Sig, al_cdr(R), al_len(Sig)),
                    case ((S =:= nil orelse S =:= []) orelse (not (al_cdr(S) =:= al_len(Sig)))) of
                        true -> nil;
                        false -> al_cons(al_car(R), al_car(S))
                    end
            end
    end.

%% Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
% -spec ecdsa_p256_verify_impl(string(), string(), string()) -> boolean().
ecdsa_p256_verify_impl(PublicKey, Msg, Signature) ->
    Q = p256_decode_public(PublicKey),
    Rs = ecdsa_der_rs(Signature),
    case ((Q =:= nil orelse Q =:= []) orelse (Rs =:= nil orelse Rs =:= [])) of
        true -> nil;
        false ->
            Pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369,
            R = al_int(al_car(Rs)),
            S = al_int(al_cdr(Rs)),
            case ((R =< 0) orelse (R >= Pn) orelse (S =< 0) orelse (S >= Pn)) of
                true -> nil;
                false ->
                    W = al_int(mod_pow_loop(al_str(al_mod(S, Pn)), al_str((Pn - 2)), al_str(Pn), "1")),
                    Z = al_int(be_to_decimal_loop(sha256(Msg), 0, "0")),
                    U1 = al_mod((Z * W), Pn),
                    U2 = al_mod((R * W), Pn),
                    G = make_p256point(
                        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                        "1"
                    ),
                    Rpoint = p256_add(
                        p256_mul_loop(al_str(U1), G, p256_infinity()),
                        p256_mul_loop(al_str(U2), Q, p256_infinity())
                    ),
                    ((not (al_int(p256point_z(Rpoint)) == 0)) andalso
                        (al_mod(al_int(p256_affine_x(Rpoint)), Pn) == R))
            end
    end.

%% The NIST P-256 base point G in Jacobian form.
% local
% -spec p256_generator() -> p256point().
p256_generator() ->
    make_p256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
    ).

%% Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
%% Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
% local
% -spec p256_ladder(string(), integer(), p256point(), p256point()) -> p256point().
p256_ladder(Kb, I, R0, R1) ->
    case (I < 0) of
        true -> R0;
        false ->
            Bit = ((al_at(Kb, al_wrap((32 - (I bsr 3)))) bsr ((I band 7) band 63)) band 1),
            Sum = p256_add(R0, R1),
            Dbl = p256_double(
                case (Bit =:= 1) of
                    true -> R1;
                    false -> R0
                end
            ),
            case (Bit =:= 1) of
                true -> p256_ladder(Kb, al_wrap((I - 1)), Sum, Dbl);
                false -> p256_ladder(Kb, al_wrap((I - 1)), Dbl, Sum)
            end
    end.

%% Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
%% congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
% local
% -spec p256_mul_base_secret(string()) -> p256point().
p256_mul_base_secret(Kb) ->
    Pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369,
    K1 = (al_int(be_to_decimal_loop(Kb, 0, "0")) + Pn),
    K2 = case (K1 < 115792089237316195423570985008687907853269984665640564039457584007913129639936) of
        true -> (K1 + Pn);
        false -> K1
    end,
    p256_ladder(
        int_string_to_be_loop(al_str(K2), 33, nil),
        255,
        p256_generator(),
        p256_double(p256_generator())
    ).

%% Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
% local
% -spec p256_encode_affine(p256point()) -> string().
p256_encode_affine(P) ->
    Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
    Zi = al_int(mod_pow_loop(al_str(al_mod(al_int(p256point_z(P)), Pp)), al_str((Pp - 2)), al_str(Pp), "1")),
    Zi2 = al_mod((Zi * Zi), Pp),
    Zi3 = al_mod((Zi2 * Zi), Pp),
    (bytes_byte(4) ++ int_string_to_be_loop(al_str(al_mod((al_int(p256point_x(P)) * Zi2), Pp)), 32, nil) ++ int_string_to_be_loop(al_str(al_mod((al_int(p256point_y(P)) * Zi3), Pp)), 32, nil)).

%% A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
% -spec p256_scalar_ok(string()) -> boolean().
p256_scalar_ok(D) ->
    case (al_len(D) =:= 32) of
        true ->
            begin
                V = al_int(be_to_decimal_loop(D, 0, "0")),
                ((V > 0) andalso
                    (V < 115792089210356248762697446949407573529996955224135760342422259061068512044369))
            end;
        false -> nil
    end.

%% Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
% -spec ecdsa_p256_public_key_impl(string()) -> string() | nil.
ecdsa_p256_public_key_impl(PrivateKey) ->
    case (not al_truthy(p256_scalar_ok(PrivateKey))) of
        true -> nil;
        false -> p256_encode_affine(p256_mul_base_secret(PrivateKey))
    end.

%% Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
% local
% -spec der_uint32_bytes(string(), integer()) -> string().
der_uint32_bytes(V, I) ->
    case ((I < 31) andalso (al_at(V, I) =:= 0)) of
        true -> der_uint32_bytes(V, al_wrap((I + 1)));
        false -> case (al_at(V, I) >= 128) of
            true -> der_wrap(2, (bytes_byte(0) ++ al_sub(V, I, 32)));
            false -> der_wrap(2, al_sub(V, I, 32))
        end
    end.

%% One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
% local
% -spec ecdsa_p256_sign_with(string(), string(), string()) -> string() | nil.
ecdsa_p256_sign_with(DBytes, ZBytes, Kb) ->
    Pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369,
    D = al_int(be_to_decimal_loop(DBytes, 0, "0")),
    Z = al_int(be_to_decimal_loop(ZBytes, 0, "0")),
    K = al_int(be_to_decimal_loop(Kb, 0, "0")),
    R = al_mod(al_int(p256_affine_x(p256_mul_base_secret(Kb))), Pn),
    S = al_mod((al_int(mod_pow_loop(al_str(al_mod(K, Pn)), al_str((Pn - 2)), al_str(Pn), "1")) * (Z + (R * D))), Pn),
    case ((R == 0) orelse (S == 0)) of
        true -> nil;
        false -> der_seq((der_uint32_bytes(int_string_to_be_loop(al_str(R), 32, nil), 0) ++ der_uint32_bytes(int_string_to_be_loop(al_str(S), 32, nil), 0)))
    end.

%% RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
%% nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
% local
% -spec ecdsa_rfc6979_loop(string(), string(), string(), string(), integer()) -> string() | nil.
ecdsa_rfc6979_loop(D, Z, Kk, V0, Tries) ->
    case (Tries =< 0) of
        true -> nil;
        false ->
            V = hmac_sha256(Kk, V0),
            Sig = case al_truthy(p256_scalar_ok(V)) of
                true -> ecdsa_p256_sign_with(D, Z, V);
                false -> nil
            end,
            case (not (Sig =:= nil orelse Sig =:= [])) of
                true -> Sig;
                false ->
                    Kk2 = hmac_sha256(Kk, (V ++ bytes_byte(0))),
                    ecdsa_rfc6979_loop(D, Z, Kk2, hmac_sha256(Kk2, V), al_wrap((Tries - 1)))
            end
    end.

%% Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
%% outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
% -spec ecdsa_p256_sign_impl(string(), string()) -> string() | nil.
ecdsa_p256_sign_impl(PrivateKey, Msg) ->
    case (not al_truthy(p256_scalar_ok(PrivateKey))) of
        true -> nil;
        false ->
            H1 = int_string_to_be_loop(
                al_str(al_mod(al_int(be_to_decimal_loop(sha256(Msg), 0, "0")), 115792089210356248762697446949407573529996955224135760342422259061068512044369)),
                32,
                nil
            ),
            One = bytes_u64(72340172838076673),
            V0 = (One ++ One ++ One ++ One),
            K1 = hmac_sha256(zero_bytes(32), (V0 ++ bytes_byte(0) ++ PrivateKey ++ H1)),
            V1 = hmac_sha256(K1, V0),
            K2 = hmac_sha256(K1, (V1 ++ bytes_byte(1) ++ PrivateKey ++ H1)),
            ecdsa_rfc6979_loop(PrivateKey, H1, K2, hmac_sha256(K2, V1), 64)
    end.

%% Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
% local
% -spec mgf1_loop(string(), integer(), integer(), string()) -> string().
mgf1_loop(Seed, MaskLen, Counter, Acc) ->
    case (al_len(Acc) >= MaskLen) of
        true -> al_sub(Acc, 0, MaskLen);
        false -> mgf1_loop(Seed, MaskLen, al_wrap((Counter + 1)), (Acc ++ sha256((Seed ++ bytes_u32_be(Counter)))))
    end.

%% MGF1 with SHA-256.
% local
% -spec mgf1_sha256(string(), integer()) -> string().
mgf1_sha256(Seed, MaskLen) ->
    mgf1_loop(Seed, MaskLen, 0, "").

%% Require a run of zero bytes followed by the PSS 0x01 delimiter.
% local
% -spec pss_db_prefix_ok(string(), integer(), integer()) -> boolean().
pss_db_prefix_ok(Db, I, One) ->
    case (I =:= One) of
        true -> (al_at(Db, I) =:= 1);
        false -> case (not (al_at(Db, I) =:= 0)) of
            true -> nil;
            false -> pss_db_prefix_ok(Db, al_wrap((I + 1)), One)
        end
    end.

%% Recover a fixed-width RSA encoded message after checking signature range.
% local
% -spec rsa_recover(string(), integer(), string()) -> string() | nil.
rsa_recover(Modulus, Exponent, Signature) ->
    N = al_int(be_to_decimal_loop(Modulus, 0, "0")),
    S = al_int(be_to_decimal_loop(Signature, 0, "0")),
    K = al_len(Modulus),
    case ((K < 256) orelse
        (K > 512) orelse
        (not (al_len(Signature) =:= K)) orelse
        (Exponent =< 1) orelse
        ((Exponent band 1) =:= 0) orelse
        (S >= N) orelse
        (N == 0) orelse
        (al_mod(N, 2) == 0) orelse
        (not ((al_at(Modulus, 0) band 128) =:= 128))) of
        true -> nil;
        false -> int_string_to_be_loop(mod_pow_loop(al_str(al_mod(S, N)), al_str(Exponent), al_str(N), "1"), K, nil)
    end.

%% Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
% -spec rsa_pss_sha256_verify_impl(string(), integer(), string(), string()) -> boolean().
rsa_pss_sha256_verify_impl(Modulus, Exponent, Msg, Signature) ->
    Em = rsa_recover(Modulus, Exponent, Signature),
    case (Em =:= nil orelse Em =:= []) of
        true -> nil;
        false ->
            EmLen = al_len(Em),
            EmBits = al_wrap((int_bit_length(be_to_decimal_loop(Modulus, 0, "0"), 0) - 1)),
            Unused = al_wrap((al_wrap((EmLen * 8)) - EmBits)),
            DbLen = al_wrap((EmLen - 33)),
            case ((DbLen =< 32) orelse
                (Unused < 1) orelse
                (Unused > 8) orelse
                (not (al_at(Em, al_wrap((EmLen - 1))) =:= 188))) of
                true -> nil;
                false ->
                    Masked = al_sub(Em, 0, DbLen),
                    H = al_sub(Em, DbLen, al_wrap((EmLen - 1))),
                    Mask = mgf1_sha256(H, DbLen),
                    Db0 = bytes_xor(Masked, Mask),
                    TopMask = (255 bsr (Unused band 63)),
                    Db = (bytes_byte((al_at(Db0, 0) band TopMask)) ++ al_sub(Db0, 1, DbLen)),
                    One = al_wrap((DbLen - 33)),
                    Salt = al_sub(Db, al_wrap((DbLen - 32)), DbLen),
                    Hp = sha256((zero_bytes(8) ++ sha256(Msg) ++ Salt)),
                    case ((al_at(Masked, 0) band (TopMask bxor 255)) =:= 0) of
                        true ->
                            case al_truthy(pss_db_prefix_ok(Db, 0, One)) of true -> bytes_ct_eq(H, Hp); false -> nil end;
                        false -> nil
                    end
            end
    end.

%% Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
% -spec rsa_pkcs1_sha256_verify_impl(string(), integer(), string(), string()) -> boolean().
rsa_pkcs1_sha256_verify_impl(Modulus, Exponent, Msg, Signature) ->
    Em = rsa_recover(Modulus, Exponent, Signature),
    Prefix = (bytes_byte(48) ++ bytes_byte(49) ++ bytes_byte(48) ++ bytes_byte(13) ++ bytes_byte(6) ++ bytes_byte(9) ++ bytes_byte(96) ++ bytes_byte(134) ++ bytes_byte(72) ++ bytes_byte(1) ++ bytes_byte(101) ++ bytes_byte(3) ++ bytes_byte(4) ++ bytes_byte(2) ++ bytes_byte(1) ++ bytes_byte(5) ++ bytes_byte(0) ++ bytes_byte(4) ++ bytes_byte(32)),
    case (Em =:= nil orelse Em =:= []) of
        true -> nil;
        false ->
            Tail = (Prefix ++ sha256(Msg)),
            Sep = al_wrap((al_len(Em) - al_len(Tail))),
            PsEnd = al_wrap((Sep - 1)),
            case (PsEnd >= 10) of
                true ->
                    case (al_at(Em, 0) =:= 0) of
                        true ->
                            case (al_at(Em, 1) =:= 1) of
                                true ->
                                    case al_truthy(rsa_pkcs_padding_ok(Em, 2, PsEnd)) of
                                        true ->
                                            case (al_at(Em, PsEnd) =:= 0) of
                                                true ->
                                                    bytes_ct_eq(al_sub(Em, Sep, al_len(Em)), Tail);
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end
    end.

%% Check every PKCS1 v1.5 padding byte is 0xff.
% local
% -spec rsa_pkcs_padding_ok(string(), integer(), integer()) -> boolean().
rsa_pkcs_padding_ok(Em, I, End) ->
    case (I >= End) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            case (al_at(Em, I) =:= 255) of
                true ->
                    rsa_pkcs_padding_ok(Em, al_wrap((I + 1)), End);
                false -> nil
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
% -spec der_wrap(integer(), string()) -> string().
der_wrap(Tag, Content) ->
    (bytes_byte(Tag) ++ der_length(al_len(Content)) ++ Content).

%% DER SEQUENCE.
% -spec der_seq(string()) -> string().
der_seq(Content) ->
    der_wrap(48, Content).

%% DER BIT STRING with 0 unused bits.
% -spec der_bitstring(string()) -> string().
der_bitstring(Content) ->
    der_wrap(3, (bytes_byte(0) ++ Content)).

%% Ed25519 OID: 1.3.101.112.
% -spec ed25519_oid() -> string().
ed25519_oid() ->
    (bytes_byte(6) ++ bytes_byte(3) ++ bytes_byte(43) ++ bytes_byte(101) ++ bytes_byte(112)).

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

