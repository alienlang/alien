% [Alien pure view (erlang) | 70 fns, 2 structs | 0 effectful]
-module(acr_tls_crypto).
-export([bytes_ct_eq/2, ascii_lower_byte/1, bytes_xor/2, bytes_u16_be/1, bytes_u24_be/1, bytes_u32_be/1, word64_be/1, u16_be_at/2, u24_be_at/2, decimal_to_le32/1, le32_decimal/1, u32/1, zero_bytes/1, tls_cipher_key_len/1, tls_cipher_hash_len/1, tls_hash/2, tls_th/2, tls_hmac/3, tls_traffic_key/2, tls_traffic_iv/2, tls_key_cipher/1, hkdf_extract_h/3, hkdf_extract_impl/2, hkdf_expand_impl/3, hkdf_expand_label_h/5, hkdf_expand_label_impl/4, derive_secret_h/4, derive_secret_impl/3, zero_key/0, tls13_derive_hs_secrets/3, tls13_derive_app_secrets/3, tls13_finished_verify/2, word64_add/2, sha512_impl/1, sha384_impl/1, hmac_sha384_impl/2, ed_expand_secret/1, ed_hash_to_scalar/1, p256_decode_public/1, ecdsa_p256_verify_impl/3, p256_scalar_ok/1, ecdsa_p256_public_key_impl/1, ecdsa_p256_sign_impl/2, mgf1_h/3, mgf1_sha256/2, rsa_pss_sha256_verify_impl/4, rsa_pkcs1_sha256_verify_impl/4, der_wrap/2, der_seq/1, der_bitstring/1, ed25519_oid/0]).

%% Represent an unsigned 64-bit word as two independent fixnum lanes.
-record(word64, {hi, lo}).

%% Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
%% it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
-record(p256point, {x, y, z}).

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

%% XOR equal-length byte strings into sb without secret-indexed table lookups.
% local
% !unique: Sb: !strbuf
% -spec bytes_xor_loop(string(), string(), integer(), integer(), strbuf()) -> string().
bytes_xor_loop(A, B, I, N, Sb) ->
    case (I >= N) of
        true -> strbuf_to_str(Sb);
        false -> bytes_xor_loop(A, B, al_wrap((I + 1)), N, strbuf_push_byte_bang(Sb, (al_at(A, I) bxor al_at(B, I))))
    end.

%% XOR equal-length byte strings for the per-record nonce.
% -spec bytes_xor(string(), string()) -> string().
bytes_xor(A, B) ->
    N = al_len(A),
    bytes_xor_loop(A, B, 0, N, strbuf_new(N)).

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
    bytes_u16be_at(S, I).

%% Read 24-bit big-endian from string.
% -spec u24_be_at(string(), integer()) -> integer().
u24_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 8)) bor al_at(S, al_wrap((I + 2))))).

%% Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
%% (strict typing has no BigInt type; secret Ed25519 scalars use crypto_scalar25519 instead).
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

%% Fill n zero bytes into an exact-sized affine strbuf (CT-clean, zero bytes-u64 or sub calls).
% local
% !unique: Sb: !strbuf
% -spec zero_bytes_loop(integer(), strbuf()) -> string().
zero_bytes_loop(N, Sb) ->
    case (N =< 0) of
        true -> strbuf_to_str(Sb);
        false -> case (N >= 4) of
            true -> zero_bytes_loop(al_wrap((N - 4)), strbuf_push_u32_bang(Sb, 0));
            false -> zero_bytes_loop(al_wrap((N - 1)), strbuf_push_byte_bang(Sb, 0))
        end
    end.

%% Build the zero padding bytes needed by HKDF, SHA-512 and AEAD.
% -spec zero_bytes(integer()) -> string().
zero_bytes(N) ->
    case (N =< 0) of
        true -> "";
        false -> zero_bytes_loop(N, strbuf_new(N))
    end.

%% AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
%% (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
% -spec tls_cipher_key_len(integer()) -> integer().
tls_cipher_key_len(Cipher) ->
    case (Cipher =:= 4865) of
        true -> 16;
        false -> 32
    end.

%% Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32.
% -spec tls_cipher_hash_len(integer()) -> integer().
tls_cipher_hash_len(Cipher) ->
    case (Cipher =:= 4866) of
        true -> 48;
        false -> 32
    end.

%% Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise.
% -spec tls_hash(integer(), string()) -> string().
tls_hash(Hl, Msg) ->
    case (Hl =:= 48) of
        true -> sha384_impl(Msg);
        false -> sha256(Msg)
    end.

%% Transcript-Hash(msgs) under the negotiated suite's hash.
% -spec tls_th(integer(), string()) -> string().
tls_th(Cipher, Msgs) ->
    tls_hash(tls_cipher_hash_len(Cipher), Msgs).

%% HMAC with SHA-384 when hl is 48 and SHA-256 otherwise.
% -spec tls_hmac(integer(), string(), string()) -> string().
tls_hmac(Hl, Key, Msg) ->
    case (Hl =:= 48) of
        true -> hmac_sha384_impl(Key, Msg);
        false -> hmac_sha256(Key, Msg)
    end.

%% Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
%% (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
%% 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
% -spec tls_traffic_key(integer(), string()) -> string().
tls_traffic_key(Cipher, Secret) ->
    K = hkdf_expand_label_h(tls_cipher_hash_len(Cipher), Secret, "key", "", tls_cipher_key_len(Cipher)),
    case (Cipher =:= 4866) of
        true -> (K ++ bytes_byte(2));
        false -> K
    end.

%% Record protection IV (12 bytes) from a traffic secret under the suite's hash.
% -spec tls_traffic_iv(integer(), string()) -> string().
tls_traffic_iv(Cipher, Secret) ->
    hkdf_expand_label_h(tls_cipher_hash_len(Cipher), Secret, "iv", "", 12).

%% Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303.
% -spec tls_key_cipher(string()) -> integer().
tls_key_cipher(Key) ->
    case (al_len(Key) =:= 16) of
        true -> 4865;
        false -> case (al_len(Key) =:= 33) of
            true -> 4866;
            false -> 4867
        end
    end.

%% HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash.
% -spec hkdf_extract_h(integer(), string(), string()) -> string().
hkdf_extract_h(Hl, Salt, Ikm) ->
    tls_hmac(Hl, Salt, Ikm).

%% HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
% -spec hkdf_extract_impl(string(), string()) -> string().
hkdf_extract_impl(Salt, Ikm) ->
    hmac_sha256(Salt, Ikm).

%% Derive HKDF blocks with a one-byte counter into an exact-sized affine strbuf (zero 1-byte sub interning).
% local
% !unique: Sb: !strbuf
% -spec hkdf_expand_loop(integer(), integer(), string(), string(), integer(), integer(), integer(), string(), strbuf()) -> string().
hkdf_expand_loop(Hl, Bsz, Prk, Info, N, Done, I, Prev, Sb) ->
    case (Done >= N) of
        true -> strbuf_to_str(Sb);
        false ->
            Mb = strbuf_new(al_wrap((al_wrap((al_len(Prev) + al_len(Info))) + 1))),
            Mb_1 = strbuf_push_str_bang(Mb, Prev),
            Mb_2 = strbuf_push_str_bang(Mb_1, Info),
            Mb_3 = strbuf_push_byte_bang(Mb_2, I),
            Block = tls_hmac(Hl, Prk, strbuf_to_str(Mb_3)),
            Rem = al_wrap((N - Done)),
            case (Rem >= Bsz) of
                true ->
                    Sb1 = strbuf_push_str_bang(Sb, Block),
                    hkdf_expand_loop(Hl, Bsz, Prk, Info, N, al_wrap((Done + Bsz)), al_wrap((I + 1)), Block, Sb1);
                false ->
                    Sb1_1 = strbuf_push_slice_bang(Sb, Block, 0, Rem),
                    strbuf_to_str(Sb1_1)
            end
    end.

%% Expand up to 255 hash blocks as required by RFC 5869 (stack-only native path for SHA-256, CT strbuf for SHA-384).
% local
% -spec hkdf_expand_h(integer(), string(), string(), integer()) -> string().
hkdf_expand_h(Hl, Prk, Info, Length) ->
    case (not ((Hl =:= 32) orelse (Hl =:= 48))) of
        true -> error("Invalid HKDF hash length");
        false -> case ((Length < 0) orelse (Length > al_wrap((255 * Hl)))) of
            true -> error("Invalid HKDF output length");
            false -> case (Hl =:= 32) of
                true -> bytes_hkdf_sha256_expand(Prk, Info, Length);
                false -> hkdf_expand_loop(Hl, Hl, Prk, Info, Length, 0, 1, "", strbuf_new(Length))
            end
        end
    end.

%% Expand up to 255 SHA-256 blocks as required by RFC 5869 (stack-only native kernel).
% -spec hkdf_expand_impl(string(), string(), integer()) -> string().
hkdf_expand_impl(Prk, Info, Length) ->
    case ((Length < 0) orelse (Length > 8160)) of
        true -> error("Invalid HKDF output length");
        false -> bytes_hkdf_sha256_expand(Prk, Info, Length)
    end.

%% Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash.
% -spec hkdf_expand_label_h(integer(), string(), string(), string(), integer()) -> string().
hkdf_expand_label_h(Hl, Secret, Label, Context, Length) ->
    case (not ((Hl =:= 32) orelse (Hl =:= 48))) of
        true -> error("Invalid HKDF hash length");
        false -> case ((Label =:= "") orelse
            (al_len(Label) > 249) orelse
            (al_len(Context) > 255) orelse
            (Length < 0) orelse
            (Length > al_wrap((255 * Hl)))) of
            true -> error("Invalid TLS HKDF label or length");
            false -> case (Hl =:= 32) of
                true -> bytes_hkdf_sha256_expand_label(Secret, Label, Context, Length);
                false -> TlsLabel = ("tls13 " ++ Label),
                Ib = strbuf_new(al_wrap((4 + al_wrap((al_len(TlsLabel) + al_len(Context)))))),
                Ib_1 = strbuf_push_byte_bang(Ib, ((Length bsr 8) band 255)),
                Ib_2 = strbuf_push_byte_bang(Ib_1, (Length band 255)),
                Ib_3 = strbuf_push_byte_bang(Ib_2, al_len(TlsLabel)),
                Ib_4 = strbuf_push_str_bang(Ib_3, TlsLabel),
                Ib_5 = strbuf_push_byte_bang(Ib_4, al_len(Context)),
                Ib_6 = strbuf_push_str_bang(Ib_5, Context),
                hkdf_expand_h(Hl, Secret, strbuf_to_str(Ib_6), Length)
            end
        end
    end.

%% Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256, zero intermediate allocs).
% -spec hkdf_expand_label_impl(string(), string(), string(), integer()) -> string().
hkdf_expand_label_impl(Secret, Label, Context, Length) ->
    case ((Label =:= "") orelse
        (al_len(Label) > 249) orelse
        (al_len(Context) > 255) orelse
        (Length < 0) orelse
        (Length > 8160)) of
        true -> error("Invalid TLS HKDF label or length");
        false -> bytes_hkdf_sha256_expand_label(Secret, Label, Context, Length)
    end.

%% Derive-Secret(secret, label, messages) for the hl-byte hash.
% -spec derive_secret_h(integer(), string(), string(), string()) -> string().
derive_secret_h(Hl, Secret, Label, Messages) ->
    hkdf_expand_label_h(Hl, Secret, Label, tls_hash(Hl, Messages), Hl).

%% Derive-Secret for TLS 1.3 key schedule.
% -spec derive_secret_impl(string(), string(), string()) -> string().
derive_secret_impl(Secret, Label, Messages) ->
    derive_secret_h(32, Secret, Label, Messages).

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

%% Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished.
% -spec tls13_derive_app_secrets(string(), string(), integer()) -> #{atom() => string()}.
tls13_derive_app_secrets(HsSecret, FullHash, Cipher) ->
    Hl = tls_cipher_hash_len(Cipher),
    Derived = derive_secret_h(Hl, HsSecret, "derived", ""),
    Master = hkdf_extract_h(Hl, Derived, zero_bytes(Hl)),
    CAp = hkdf_expand_label_h(Hl, Master, "c ap traffic", FullHash, Hl),
    SAp = hkdf_expand_label_h(Hl, Master, "s ap traffic", FullHash, Hl),
    #{'c-key' => tls_traffic_key(Cipher, CAp), 'c-iv' => tls_traffic_iv(Cipher, CAp), 's-key' => tls_traffic_key(Cipher, SAp), 's-iv' => tls_traffic_iv(Cipher, SAp), 'c-ap' => CAp, 's-ap' => SAp}.

%% Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one.
% -spec tls13_finished_verify(string(), string()) -> string().
tls13_finished_verify(BaseKey, Th) ->
    Hl = case (al_len(BaseKey) =:= 48) of
        true -> 48;
        false -> 32
    end,
    Fk = hkdf_expand_label_h(Hl, BaseKey, "finished", "", Hl),
    tls_hmac(Hl, Fk, Th).

%% Add two SHA-512 words, propagating the low-lane carry before truncating.
% -spec word64_add(word64(), word64()) -> word64().
word64_add(A, B) ->
    Lo = al_wrap((word64_lo(A) + word64_lo(B))),
    make_word64(u32(al_wrap((al_wrap((word64_hi(A) + word64_hi(B))) + (Lo bsr 32)))), u32(Lo)).

%% Compute the raw, 64-byte SHA-512 digest (`bytes-sha512` runtime builtin).
% -spec sha512_impl(string()) -> string().
sha512_impl(Msg) ->
    bytes_sha512(Msg).

%% Compute the raw, 48-byte SHA-384 digest (`bytes-sha384` runtime builtin).
% -spec sha384_impl(string()) -> string().
sha384_impl(Msg) ->
    bytes_sha384(Msg).

%% XOR every byte of s[0..n) with the constant c without secret-indexed table lookups.
% local
% !unique: Sb: !strbuf
% -spec xor_const_bytes(string(), integer(), integer(), integer(), strbuf()) -> string().
xor_const_bytes(S, C, I, N, Sb) ->
    case (I >= N) of
        true -> strbuf_to_str(Sb);
        false -> xor_const_bytes(S, C, al_wrap((I + 1)), N, strbuf_push_byte_bang(Sb, (al_at(S, I) bxor C)))
    end.

%% RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first).
% -spec hmac_sha384_impl(string(), string()) -> string().
hmac_sha384_impl(Key, Msg) ->
    K = case (al_len(Key) > 128) of
        true -> sha384_impl(Key);
        false -> Key
    end,
    Kb = (K ++ zero_bytes(al_wrap((128 - al_len(K))))),
    sha384_impl((xor_const_bytes(Kb, 92, 0, 128, strbuf_new(128)) ++ sha384_impl((xor_const_bytes(Kb, 54, 0, 128, strbuf_new(128)) ++ Msg)))).

%% Expand Ed25519 secret: returns (cons scalar prefix).
% -spec ed_expand_secret(string()) -> {string(), string()}.
ed_expand_secret(Seed) ->
    H = sha512_impl(Seed),
    ABytes = al_sub(H, 0, 32),
    B0 = (al_at(ABytes, 0) band 248),
    B31 = ((al_at(ABytes, 31) band 63) bor 64),
    A = (bytes_byte(B0) ++ al_sub(ABytes, 1, 31) ++ bytes_byte(B31)),
    al_cons(A, al_sub(H, 32, 64)).

%% Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
%% crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
% -spec ed_hash_to_scalar(string()) -> string().
ed_hash_to_scalar(H) ->
    ed_reduce64_ct(H).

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
    Zi = x509_crypto:mod_pow(al_mod(al_int(p256point_z(P)), Pp), (Pp - 2), Pp),
    Zi2 = al_mod((Zi * Zi), Pp),
    al_str(al_mod((al_int(p256point_x(P)) * Zi2), Pp)).

%% Validate and decode an uncompressed SEC1 P-256 public point.
% -spec p256_decode_public(string()) -> p256point() | nil.
p256_decode_public(Wire) ->
    case ((not (al_len(Wire) =:= 65)) orelse (not (al_at(Wire, 0) =:= 4))) of
        true -> nil;
        false ->
            Pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951,
            X = x509_crypto:bytes_to_uint(al_sub(Wire, 1, 33)),
            Y = x509_crypto:bytes_to_uint(al_sub(Wire, 33, 65)),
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
                false -> al_cons(al_str(x509_crypto:bytes_to_uint(al_sub(S, Start, Next))), Next)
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
                    W = x509_crypto:mod_pow(al_mod(S, Pn), (Pn - 2), Pn),
                    Z = x509_crypto:bytes_to_uint(sha256(Msg)),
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

%% A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
%% radix-2^52 limbs by x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
% -spec p256_scalar_ok(string()) -> boolean().
p256_scalar_ok(D) ->
    x509_crypto:p256_scalar_ok_p(D).

%% Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
%% with the constant-time fixed-window Montgomery ladder of x509_crypto.
% -spec ecdsa_p256_public_key_impl(string()) -> string() | nil.
ecdsa_p256_public_key_impl(PrivateKey) ->
    case x509_crypto:p256_public_key(PrivateKey) of
        _ -> pub;
        _ -> nil;
        _ -> nil
    end.

%% Minimal positive DER INTEGER for a 32-byte unsigned big-endian public value (zero bytes stripped from i).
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

%% Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
%% 1 <= d < n. The secret scalars d, k, k^-1 and s stay in x509_crypto fixed-limb Montgomery arithmetic.
% -spec ecdsa_p256_sign_impl(string(), string()) -> string() | nil.
ecdsa_p256_sign_impl(PrivateKey, Msg) ->
    case x509_crypto:p256_sign(PrivateKey, Msg) of
        _ -> der_seq((der_uint32_bytes(al_car(rs), 0) ++ der_uint32_bytes(al_cdr(rs), 0)));
        _ -> nil;
        _ -> nil
    end.

%% Expand RFC 8017 MGF1 blocks (hl=32 SHA-256 or hl=48 SHA-384) into an exact-sized affine strbuf (zero sub interning).
% local
% !unique: Sb: !strbuf
% -spec mgf1_loop(integer(), string(), integer(), integer(), integer(), strbuf()) -> string().
mgf1_loop(Hl, Seed, MaskLen, Done, Counter, Sb) ->
    case (Done >= MaskLen) of
        true -> strbuf_to_str(Sb);
        false ->
            Mb = strbuf_new(al_wrap((al_len(Seed) + 4))),
            Mb_1 = strbuf_push_str_bang(Mb, Seed),
            Mb_2 = strbuf_push_byte_bang(Mb_1, ((Counter bsr 24) band 255)),
            Mb_3 = strbuf_push_byte_bang(Mb_2, ((Counter bsr 16) band 255)),
            Mb_4 = strbuf_push_byte_bang(Mb_3, ((Counter bsr 8) band 255)),
            Mb_5 = strbuf_push_byte_bang(Mb_4, (Counter band 255)),
            Block = tls_hash(Hl, strbuf_to_str(Mb_5)),
            Rem = al_wrap((MaskLen - Done)),
            case (Rem >= Hl) of
                true ->
                    Sb1 = strbuf_push_str_bang(Sb, Block),
                    mgf1_loop(Hl, Seed, MaskLen, al_wrap((Done + Hl)), al_wrap((Counter + 1)), Sb1);
                false ->
                    Sb1_1 = strbuf_push_slice_bang(Sb, Block, 0, Rem),
                    strbuf_to_str(Sb1_1)
            end
    end.

%% RFC 8017 MGF1 using SHA-256 (hl=32) or SHA-384 (hl=48) with exact pre-sized strbuf output.
% -spec mgf1_h(integer(), string(), integer()) -> string().
mgf1_h(Hl, Seed, MaskLen) ->
    case (not ((Hl =:= 32) orelse (Hl =:= 48))) of
        true -> error("Invalid MGF1 hash length");
        false -> case ((MaskLen < 0) orelse (MaskLen > al_wrap((4294967296 * Hl)))) of
            true -> error("Invalid MGF1 mask length");
            false -> case (MaskLen =:= 0) of
                true -> "";
                false -> mgf1_loop(Hl, Seed, MaskLen, 0, 0, strbuf_new(MaskLen))
            end
        end
    end.

%% MGF1 with SHA-256.
% -spec mgf1_sha256(string(), integer()) -> string().
mgf1_sha256(Seed, MaskLen) ->
    mgf1_h(32, Seed, MaskLen).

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

%% Recover a fixed-width RSA encoded message using binary BigInt arithmetic after checking lengths up front.
% local
% -spec rsa_recover(string(), integer(), string()) -> string() | nil.
rsa_recover(Modulus, Exponent, Signature) ->
    K = al_len(Modulus),
    case ((K < 256) orelse
        (K > 512) orelse
        (not (al_len(Signature) =:= K)) orelse
        (Exponent =< 1) orelse
        ((Exponent band 1) =:= 0) orelse
        (not ((al_at(Modulus, 0) band 128) =:= 128)) orelse
        ((al_at(Modulus, al_wrap((K - 1))) band 1) =:= 0)) of
        true -> nil;
        false ->
            N = x509_crypto:bytes_to_uint(Modulus),
            S = x509_crypto:bytes_to_uint(Signature),
            case ((S >= N) orelse (N == 0)) of
                true -> nil;
                false ->
                    case x509_crypto:uint_to_bytes_be(x509_crypto:mod_pow(S, Exponent, N), K) of
                        _ -> b;
                        _ -> nil;
                        _ -> nil
                    end
            end
    end.

%% Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
% -spec rsa_pss_sha256_verify_impl(string(), integer(), string(), string()) -> boolean().
rsa_pss_sha256_verify_impl(Modulus, Exponent, Msg, Signature) ->
    Em = rsa_recover(Modulus, Exponent, Signature),
    case (Em =:= nil orelse Em =:= []) of
        true -> nil;
        false ->
            EmLen = al_len(Em),
            EmBits = al_wrap((al_wrap((EmLen * 8)) - 1)),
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

