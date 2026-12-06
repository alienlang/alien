% [Alien pure view (erlang) | 50 fns, 1 structs | 0 effectful]
-module(acr_quic_crypto).
-export([cipher_aes_128_gcm/0, cipher_chacha20_poly1305/0, aes128_ecb_block/2, aes128_hp_mask/2, quic_hp_mask/2, quic_aead_encrypt/4, quic_aead_decrypt/4, protect_short_raw/7, protect_long_raw/10, unprotect_raw_any/8, unprotect_raw/8, quic_ed25519_cert/2, tls_build_ch/5, tls_parse_ch/3, tls_build_sh/4, tls_parse_sh/2, tls_build_ee/2, tls_parse_ee/1, tls_build_cert/1, tls_parse_cert/1, tls_build_cv/1, tls_parse_cv/1]).

%% Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
-record(tlschparsed, {session_id, cipher, peer_pub, alpn, tp, err}).

% module acr_quic_crypto

%% RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
% -spec cipher_aes_128_gcm() -> integer().
cipher_aes_128_gcm() ->
    4865.

%% RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
% -spec cipher_chacha20_poly1305() -> integer().
cipher_chacha20_poly1305() ->
    4867.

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

%% Build a 16-byte string from 16 byte values using two 64-bit little-endian words (2 chunks, not 16).
% local
% -spec b16(integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
b16(A0, A1, A2, A3, A4, A5, A6, A7, A8, A9, A10, A11, A12, A13, A14, A15) ->
    Lo = (A0 bor (al_wrap((A1 bsl 8)) bor (al_wrap((A2 bsl 16)) bor (al_wrap((A3 bsl 24)) bor (al_wrap((A4 bsl 32)) bor (al_wrap((A5 bsl 40)) bor al_wrap((A6 bsl 48)))))))),
    Hi = (A8 bor (al_wrap((A9 bsl 8)) bor (al_wrap((A10 bsl 16)) bor (al_wrap((A11 bsl 24)) bor (al_wrap((A12 bsl 32)) bor (al_wrap((A13 bsl 40)) bor al_wrap((A14 bsl 48)))))))),
    (al_sub(bytes_u64(Lo), 0, 7) ++ bytes_byte(A7) ++ al_sub(bytes_u64(Hi), 0, 7) ++ bytes_byte(A15)).

%% FIPS 197 AES forward S-box as a 256-byte string.
% local
% -spec aes_sbox() -> string().
aes_sbox() ->
    bytes_concat(
        [
            b16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
            b16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
            b16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
            b16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
            b16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
            b16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
            b16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
            b16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
            b16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
            b16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
            b16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
            b16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
            b16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
            b16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
            b16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
            b16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
        ]
    ).

%% AES round constant for rounds 1..10.
% local
% -spec aes_rcon(integer()) -> integer().
aes_rcon(R) ->
    case (R =:= 1) of
        true -> 1;
        false -> case (R =:= 2) of
            true -> 2;
            false -> case (R =:= 3) of
                true -> 4;
                false -> case (R =:= 4) of
                    true -> 8;
                    false -> case (R =:= 5) of
                        true -> 16;
                        false -> case (R =:= 6) of
                            true -> 32;
                            false -> case (R =:= 7) of
                                true -> 64;
                                false -> case (R =:= 8) of
                                    true -> 128;
                                    false -> case (R =:= 9) of
                                        true -> 27;
                                        false -> 54
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end.

%% Multiply byte b by 2 in GF(2^8) modulo x^8 + x^4 + x^3 + x + 1 (0x11b), branch-free.
% local
% -spec xtime(integer()) -> integer().
xtime(B) ->
    ((al_wrap((B bsl 1)) band 255) bxor (27 band al_wrap((0 - (B bsr 7))))).

%% Apply SubWord(RotWord(w)) XOR (rcon << 24) for one AES-128 key schedule step.
% local
% -spec aes_key_core(string(), integer(), integer()) -> integer().
aes_key_core(Sb, W, R) ->
    B0 = al_at(Sb, ((W bsr 16) band 255)),
    B1 = al_at(Sb, ((W bsr 8) band 255)),
    B2 = al_at(Sb, (W band 255)),
    B3 = al_at(Sb, ((W bsr 24) band 255)),
    (al_wrap(((B0 bxor aes_rcon(R)) bsl 24)) bor (al_wrap((B1 bsl 16)) bor (al_wrap((B2 bsl 8)) bor B3))).

%% SubBytes + ShiftRows + MixColumns for one 32-bit state column (rounds 1..9).
% local
% -spec aes_mix_col(string(), integer(), integer(), integer(), integer()) -> integer().
aes_mix_col(Sb, X0, X1, X2, X3) ->
    A0 = al_at(Sb, ((X0 bsr 24) band 255)),
    A1 = al_at(Sb, ((X1 bsr 16) band 255)),
    A2 = al_at(Sb, ((X2 bsr 8) band 255)),
    A3 = al_at(Sb, (X3 band 255)),
    T0 = ((A0 bxor A1) bxor (A2 bxor A3)),
    B0 = (A0 bxor (T0 bxor xtime((A0 bxor A1)))),
    B1 = (A1 bxor (T0 bxor xtime((A1 bxor A2)))),
    B2 = (A2 bxor (T0 bxor xtime((A2 bxor A3)))),
    B3 = (A3 bxor (T0 bxor xtime((A3 bxor A0)))),
    (al_wrap((B0 bsl 24)) bor (al_wrap((B1 bsl 16)) bor (al_wrap((B2 bsl 8)) bor B3))).

%% SubBytes + ShiftRows without MixColumns for one 32-bit column (final round 10).
% local
% -spec aes_fin_col(string(), integer(), integer(), integer(), integer()) -> integer().
aes_fin_col(Sb, X0, X1, X2, X3) ->
    A0 = al_at(Sb, ((X0 bsr 24) band 255)),
    A1 = al_at(Sb, ((X1 bsr 16) band 255)),
    A2 = al_at(Sb, ((X2 bsr 8) band 255)),
    A3 = al_at(Sb, (X3 band 255)),
    (al_wrap((A0 bsl 24)) bor (al_wrap((A1 bsl 16)) bor (al_wrap((A2 bsl 8)) bor A3))).

%% Tail-recursive 10-round AES-128 block encryption in register-sized 32-bit column words.
% local
% -spec aes_rounds(string(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer(), integer()) -> string().
aes_rounds(Sb, R, C0, C1, C2, C3, K0, K1, K2, K3) ->
    Nk0 = (K0 bxor aes_key_core(Sb, K3, R)),
    Nk1 = (K1 bxor Nk0),
    Nk2 = (K2 bxor Nk1),
    Nk3 = (K3 bxor Nk2),
    case (R =:= 10) of
        true -> (acr_quic_wire:be32((aes_fin_col(Sb, C0, C1, C2, C3) bxor Nk0)) ++ acr_quic_wire:be32((aes_fin_col(Sb, C1, C2, C3, C0) bxor Nk1)) ++ acr_quic_wire:be32((aes_fin_col(Sb, C2, C3, C0, C1) bxor Nk2)) ++ acr_quic_wire:be32((aes_fin_col(Sb, C3, C0, C1, C2) bxor Nk3)));
        false ->
            aes_rounds(
                Sb,
                al_wrap((R + 1)),
                (aes_mix_col(Sb, C0, C1, C2, C3) bxor Nk0),
                (aes_mix_col(Sb, C1, C2, C3, C0) bxor Nk1),
                (aes_mix_col(Sb, C2, C3, C0, C1) bxor Nk2),
                (aes_mix_col(Sb, C3, C0, C1, C2) bxor Nk3),
                Nk0,
                Nk1,
                Nk2,
                Nk3
            )
    end.

%% Encrypt one 16-byte block under a 16-byte key using FIPS 197 AES-128-ECB.
% -spec aes128_ecb_block(string(), string()) -> string().
aes128_ecb_block(Key, Block) ->
    case ((not (al_len(Key) =:= 16)) orelse (not (al_len(Block) =:= 16))) of
        true -> error("acr_quic_crypto: AES-128-ECB requires 16-byte key and block");
        false ->
            Sb = aes_sbox(),
            K0 = acr_quic_wire:rd32(Key, 0),
            K1 = acr_quic_wire:rd32(Key, 4),
            K2 = acr_quic_wire:rd32(Key, 8),
            K3 = acr_quic_wire:rd32(Key, 12),
            aes_rounds(
                Sb,
                1,
                (acr_quic_wire:rd32(Block, 0) bxor K0),
                (acr_quic_wire:rd32(Block, 4) bxor K1),
                (acr_quic_wire:rd32(Block, 8) bxor K2),
                (acr_quic_wire:rd32(Block, 12) bxor K3),
                K0,
                K1,
                K2,
                K3
            )
    end.

%% RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
% -spec aes128_hp_mask(string(), string()) -> string().
aes128_hp_mask(Hp, Sample) ->
    al_sub(aes128_ecb_block(Hp, Sample), 0, 5).

%% Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
% -spec quic_hp_mask(string(), string()) -> string().
quic_hp_mask(Hp, Sample) ->
    case (al_len(Hp) =:= 16) of
        true -> aes128_hp_mask(Hp, Sample);
        false -> acr_quic_wire:hp_mask(Hp, Sample)
    end.

%% Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
% -spec quic_aead_encrypt(string(), string(), string(), string()) -> string().
quic_aead_encrypt(Key, Nonce, Aad, Pt) ->
    case (al_len(Key) =:= 16) of
        true -> acr_tls:aes128_gcm_encrypt(Key, Nonce, Aad, Pt);
        false -> acr_tls:aead_encrypt(Key, Nonce, Aad, Pt)
    end.

%% Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
% -spec quic_aead_decrypt(string(), string(), string(), string()) -> string() | nil.
quic_aead_decrypt(Key, Nonce, Aad, Ct) ->
    case (al_len(Key) =:= 16) of
        true -> acr_tls:aes128_gcm_decrypt(Key, Nonce, Aad, Ct);
        false -> acr_tls:aead_decrypt(Key, Nonce, Aad, Ct)
    end.

%% Encrypt payload under hdr and apply RFC 9001 header protection.
% local
% -spec protect_raw(string(), integer(), integer(), integer(), string(), string(), string(), string(), boolean()) -> string().
protect_raw(Hdr, Pnoff, Pnlen, Pn, Payload, Key, Iv, Hp, Long) ->
    Ct = quic_aead_encrypt(Key, acr_quic_wire:pn_nonce(Iv, Pn), Hdr, Payload),
    Soff = al_wrap((4 - Pnlen)),
    Mask = quic_hp_mask(Hp, al_sub(Ct, Soff, al_wrap((Soff + 16)))),
    B0 = (al_at(Hdr, 0) bxor (al_at(Mask, 0) band case al_truthy(Long) of
    true -> 15;
    false -> 31
end)),
    Pnm = acr_quic_wire:xor_bytes(
        al_sub(Hdr, Pnoff, al_wrap((Pnoff + Pnlen))),
        al_sub(Mask, 1, al_wrap((1 + Pnlen)))
    ),
    (acr_quic_wire:b1(B0) ++ al_sub(Hdr, 1, Pnoff) ++ Pnm ++ Ct).

%% Build a protected 1-RTT short header packet.
% -spec protect_short_raw(string(), integer(), integer(), string(), string(), string(), string()) -> string().
protect_short_raw(Dcid, Pn, LargestAcked, Payload, Key, Iv, Hp) ->
    Pnlen = acr_quic_wire:pn_encode_len(Pn, LargestAcked),
    Hdr = (acr_quic_wire:b1((64 bor al_wrap((Pnlen - 1)))) ++ Dcid ++ acr_quic_wire:pn_bytes(Pn, Pnlen)),
    protect_raw(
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

%% Build a protected long header packet (ptype 0 Initial, 2 Handshake).
% -spec protect_long_raw(integer(), string(), string(), string(), integer(), integer(), string(), string(), string(), string()) -> string().
protect_long_raw(Ptype, Dcid, Scid, Token, Pn, LargestAcked, Payload, Key, Iv, Hp) ->
    Pnlen = acr_quic_wire:pn_encode_len(Pn, LargestAcked),
    Pl = acr_quic_wire:pad_min(Payload, al_wrap((4 - Pnlen))),
    H0 = (acr_quic_wire:b1((192 bor (al_wrap((Ptype bsl 4)) bor al_wrap((Pnlen - 1))))) ++ acr_quic_wire:be32(1) ++ acr_quic_wire:b1(al_len(Dcid)) ++ Dcid ++ acr_quic_wire:b1(al_len(Scid)) ++ Scid ++ case (Ptype =:= 0) of
    true -> (acr_quic_wire:vlq(al_len(Token)) ++ Token);
    false -> ""
end),
    Lenv = acr_quic_wire:vlq(al_wrap((Pnlen + al_wrap((al_len(Pl) + 16))))),
    Hdr = (H0 ++ Lenv ++ acr_quic_wire:pn_bytes(Pn, Pnlen)),
    protect_raw(Hdr, al_wrap((al_len(H0) + al_len(Lenv))), Pnlen, Pn, Pl, Key, Iv, Hp, true).

%% Remove header protection and authenticate pkt without rejecting reserved header bits (for
%% RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
% -spec unprotect_raw_any(string(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> {integer(), {string(), integer()}} | nil.
unprotect_raw_any(Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest) ->
    case (((not (al_len(Key) =:= 16)) andalso (not (al_len(Key) =:= 32))) orelse
        (al_wrap((Pnoff + 20)) > End) orelse
        (End > al_len(Pkt))) of
        true -> nil;
        false ->
            Mask = quic_hp_mask(Hp, al_sub(Pkt, al_wrap((Pnoff + 4)), al_wrap((Pnoff + 20)))),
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
            case ((not al_truthy(Long)) andalso ((B0 band 4) =:= 4)) of
                true -> nil;
                false ->
                    Hdr = (acr_quic_wire:b1(B0) ++ al_sub(Pkt, 1, Pnoff) ++ Pnraw),
                    Pt = quic_aead_decrypt(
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

%% Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
% -spec unprotect_raw(string(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> {integer(), {string(), integer()}} | nil.
unprotect_raw(Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest) ->
    R = unprotect_raw_any(Pkt, Pnoff, End, Long, Key, Iv, Hp, Largest),
    case (R =:= nil orelse R =:= []) of
        true -> nil;
        false ->
            B0 = al_cdr(al_cdr(R)),
            case (not ((B0 band 128) =:= 0)) of
                true -> case (not ((B0 band 12) =:= 0)) of
                    true -> nil;
                    false -> R
                end;
                false -> case (not ((B0 band 28) =:= 0)) of
                    true -> nil;
                    false -> R
                end
            end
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

%% Build a standard RFC 8446 TLS 1.3 ClientHello carrying ALPN and quic_transport_parameters (0x0039).
%% cipher-pref 0 offers AES-128-GCM then ChaCha20-Poly1305; 0x1301 or 0x1303 offers only that suite.
% -spec tls_build_ch(string(), string(), string(), string(), integer()) -> string().
tls_build_ch(Random, Pub, Alpn, Tp, CipherPref) ->
    Suites = case (CipherPref =:= cipher_aes_128_gcm()) of
        true -> u16be(cipher_aes_128_gcm());
        false -> case (CipherPref =:= cipher_chacha20_poly1305()) of
            true -> u16be(cipher_chacha20_poly1305());
            false -> (u16be(cipher_aes_128_gcm()) ++ u16be(cipher_chacha20_poly1305()))
        end
    end,
    EVer = tls_ext(43, (bytes_byte(2) ++ u16be(772))),
    EGrp = tls_ext(10, vec16(u16be(29))),
    ESig = tls_ext(13, vec16(u16be(2055))),
    EKs = tls_ext(51, vec16((u16be(29) ++ vec16(Pub)))),
    EAlpn = tls_ext(16, vec16(acr_quic_wire:alpn_bytes(Alpn))),
    ETp = tls_ext(57, Tp),
    Body = (u16be(771) ++ Random ++ bytes_byte(0) ++ vec16(Suites) ++ bytes_byte(1) ++ bytes_byte(0) ++ vec16((EVer ++ EGrp ++ ESig ++ EKs ++ EAlpn ++ ETp))),
    acr_quic_wire:hs_wrap(1, Body).

%% Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list.
% local
% -spec pick_cipher(string(), integer(), integer(), integer(), boolean(), boolean()) -> integer().
pick_cipher(S, P, End, Pref, HasAes, HasCc) ->
    case (P >= End) of
        true ->
            case (Pref =:= cipher_aes_128_gcm()) of
                true -> case al_truthy(HasAes) of
                    true -> cipher_aes_128_gcm();
                    false -> 0
                end;
                false -> case (Pref =:= cipher_chacha20_poly1305()) of
                    true -> case al_truthy(HasCc) of
                        true -> cipher_chacha20_poly1305();
                        false -> 0
                    end;
                    false -> case al_truthy(HasCc) of
                        true -> cipher_chacha20_poly1305();
                        false -> case al_truthy(HasAes) of
                            true -> cipher_aes_128_gcm();
                            false -> 0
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

%% Scan client key_share entries for X25519 (group 0x001d, 32-byte key), returning the key or "".
% local
% -spec find_x25519_share(string(), integer(), integer()) -> string().
find_x25519_share(S, P, End) ->
    case (al_wrap((P + 4)) > End) of
        true -> "";
        false ->
            Grp = rd16(S, P),
            Kl = rd16(S, al_wrap((P + 2))),
            Nxt = al_wrap((al_wrap((P + 4)) + Kl)),
            case (Nxt > End) of
                true -> "";
                false -> case ((Grp =:= 29) andalso (Kl =:= 32)) of
                    true -> al_sub(S, al_wrap((P + 4)), Nxt);
                    false -> find_x25519_share(S, Nxt, End)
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

%% Walk ClientHello extensions extracting supported_versions, X25519 key_share, ALPN, sig_algs and QUIC TP.
%% Rejects duplicate extension types (RFC 8446 Section 4.2), > 64 extensions (DoS cap), and missing Ed25519 sig_alg.
% local
% -spec scan_ch_exts(string(), integer(), integer(), string(), #{integer() => boolean()}, integer(), boolean(), string(), string(), string(), boolean()) -> list(string()).
scan_ch_exts(S, P, End, WantAlpn, Seen, Cnt, V13, Pub, Alpn, Tp, GotTp) ->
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
            end
        ];
        false -> case ((al_wrap((P + 4)) > End) orelse (Cnt >= 64)) of
            true -> ["E", "", "", "", "0"];
            false -> Et = rd16(S, P),
            El = rd16(S, al_wrap((P + 2))),
            B0 = al_wrap((P + 4)),
            Nxt = al_wrap((B0 + El)),
            case (Nxt > End) of
                true -> ["E", "", "", "", "0"];
                false -> case maps:is_key(Et, Seen) of
                    true -> ["I", "", "", "", "0"];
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
                            al_put(Seen, Et, true),
                            al_wrap((Cnt + 1)),
                            case V13 of AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1; _ -> Ok end,
                            Pub,
                            Alpn,
                            Tp,
                            GotTp
                        );
                        false -> case (Et =:= 13) of
                            true -> case ((El < 4) orelse (not ((El band 1) =:= 0)) orelse (not (al_wrap((2 + rd16(S, B0))) =:= El))) of
                                true -> ["E", "", "", "", "0"];
                                false -> case (not al_truthy(has_u16(S, al_wrap((B0 + 2)), Nxt, 2055))) of
                                    true -> ["S", "", "", "", "0"];
                                    false -> scan_ch_exts(
                                        S,
                                        Nxt,
                                        End,
                                        WantAlpn,
                                        al_put(Seen, Et, true),
                                        al_wrap((Cnt + 1)),
                                        V13,
                                        Pub,
                                        Alpn,
                                        Tp,
                                        GotTp
                                    )
                                end
                            end;
                            false -> case (Et =:= 51) of
                                true -> K = case ((El >= 2) andalso (al_wrap((2 + rd16(S, B0))) =:= El)) of
                                    true -> find_x25519_share(S, al_wrap((B0 + 2)), Nxt);
                                    false -> ""
                                end,
                                scan_ch_exts(
                                    S,
                                    Nxt,
                                    End,
                                    WantAlpn,
                                    al_put(Seen, Et, true),
                                    al_wrap((Cnt + 1)),
                                    V13,
                                    case (al_len(K) =:= 32) of
                                        true -> K;
                                        false -> Pub
                                    end,
                                    Alpn,
                                    Tp,
                                    GotTp
                                );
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
                                        al_put(Seen, Et, true),
                                        al_wrap((Cnt + 1)),
                                        V13,
                                        Pub,
                                        case (al_len(A) > 0) of
                                            true -> A;
                                            false -> Alpn
                                        end,
                                        Tp,
                                        GotTp
                                    );
                                    false -> case (Et =:= 57) of
                                        true -> scan_ch_exts(
                                            S,
                                            Nxt,
                                            End,
                                            WantAlpn,
                                            al_put(Seen, Et, true),
                                            al_wrap((Cnt + 1)),
                                            V13,
                                            Pub,
                                            Alpn,
                                            al_sub(S, B0, Nxt),
                                            true
                                        );
                                        false -> scan_ch_exts(
                                            S,
                                            Nxt,
                                            End,
                                            WantAlpn,
                                            al_put(Seen, Et, true),
                                            al_wrap((Cnt + 1)),
                                            V13,
                                            Pub,
                                            Alpn,
                                            Tp,
                                            GotTp
                                        )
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
                            Cipher = pick_cipher(Body, al_wrap((P1 + 2)), P2, CipherPref, nil, nil),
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
                                            Ex = scan_ch_exts(Body, E0, N, WantAlpn, #{}, 0, nil, "", "", "", nil),
                                            V13 = al_nth(0, Ex),
                                            Pub = al_nth(1, Ex),
                                            Alpn = al_nth(2, Ex),
                                            Tp = al_nth(3, Ex),
                                            GotTp = (al_nth(4, Ex) =:= "1"),
                                            case (V13 =:= "E") of
                                                true -> make_tlschparsed("", 0, "", "", "", 306);
                                                false -> case (V13 =:= "I") of
                                                    true -> make_tlschparsed("", 0, "", "", "", 303);
                                                    false -> case (V13 =:= "S") of
                                                        true -> make_tlschparsed("", 0, "", "", "", 296);
                                                        false -> case (not (V13 =:= "1")) of
                                                            true -> make_tlschparsed("", 0, "", "", "", 326);
                                                            false -> case (Cipher =:= 0) of
                                                                true -> make_tlschparsed("", 0, "", "", "", 296);
                                                                false -> case (not (al_len(Pub) =:= 32)) of
                                                                    true -> make_tlschparsed("", 0, "", "", "", 296);
                                                                    false -> case (not (Alpn =:= WantAlpn)) of
                                                                        true -> make_tlschparsed("", 0, "", "", "", 376);
                                                                        false -> case (not al_truthy(GotTp)) of
                                                                            true -> make_tlschparsed("", 0, "", "", "", 365);
                                                                            false -> make_tlschparsed(Sid, Cipher, Pub, Alpn, Tp, 0)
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

%% Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and X25519 key_share.
% -spec tls_build_sh(string(), string(), integer(), string()) -> string().
tls_build_sh(Random, SessionId, Cipher, Pub) ->
    EVer = tls_ext(43, u16be(772)),
    EKs = tls_ext(51, (u16be(29) ++ vec16(Pub))),
    Body = (u16be(771) ++ Random ++ bytes_byte(al_len(SessionId)) ++ SessionId ++ u16be(Cipher) ++ bytes_byte(0) ++ vec16((EVer ++ EKs))),
    acr_quic_wire:hs_wrap(2, Body).

%% Walk ServerHello extensions extracting supported_versions (0x0304) and X25519 key_share; rejects duplicates and > 64 extensions.
% local
% -spec scan_sh_exts(string(), integer(), integer(), #{integer() => boolean()}, integer(), boolean(), string()) -> string() | nil.
scan_sh_exts(S, P, End, Seen, Cnt, V13, Pub) ->
    case (P >= End) of
        true -> case (al_truthy(V13) andalso (al_len(Pub) =:= 32)) of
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
                        true -> scan_sh_exts(S, Nxt, End, al_put(Seen, Et, true), al_wrap((Cnt + 1)), true, Pub);
                        false -> nil
                    end;
                    false -> case (Et =:= 51) of
                        true -> case ((El =:= 36) andalso (rd16(S, B0) =:= 29) andalso (rd16(S, al_wrap((B0 + 2))) =:= 32)) of
                            true ->
                                scan_sh_exts(
                                    S,
                                    Nxt,
                                    End,
                                    al_put(Seen, Et, true),
                                    al_wrap((Cnt + 1)),
                                    V13,
                                    al_sub(S, al_wrap((B0 + 4)), Nxt)
                                );
                            false -> nil
                        end;
                        false -> scan_sh_exts(S, Nxt, End, al_put(Seen, Et, true), al_wrap((Cnt + 1)), V13, Pub)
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

%% Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-x25519-pub), or nil.
%% Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
% -spec tls_parse_sh(string(), integer()) -> {integer(), string()} | nil.
tls_parse_sh(Body, CipherPref) ->
    N = al_len(Body),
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
                    CsOk = (((Cs =:= cipher_aes_128_gcm()) orelse (Cs =:= cipher_chacha20_poly1305())) andalso
                        ((CipherPref =:= 0) orelse (Cs =:= CipherPref))),
                    case ((not al_truthy(CsOk)) orelse (not (Comp =:= 0)) orelse (not (al_wrap((E0 + Extl)) =:= N))) of
                        true -> nil;
                        false ->
                            Pub = scan_sh_exts(Body, E0, N, #{}, 0, nil, ""),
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
                                        false -> acr_tls:acr_tls_cert_pubkey(al_sub(Body, C0, C1))
                                    end
                            end
                    end
            end
    end.

%% Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
% -spec tls_build_cv(string()) -> string().
tls_build_cv(Sig) ->
    acr_quic_wire:hs_wrap(15, (u16be(2055) ++ vec16(Sig))).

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

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

