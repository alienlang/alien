% [Alien pure view (erlang) | 178 fns, 3 structs | 74 effectful]
% effects: spawn=3
-module(acr_tls).
-export([acr_tls_hostname_match/4, acr_tls_parse_pem/1, acr_tls_load_system_ca/0, x25519_scalarmult/2, x25519_base/1, chacha20_block/3, chacha20_encrypt/4, poly1305_mac/2, aead_encrypt/4, aead_decrypt/4, aes128_ecb_block/2, aes128_gcm_encrypt/4, aes128_gcm_decrypt/4, aes128_gcm_slot_seal/4, aes128_gcm_slot_open/4, aes256_gcm_slot_seal/4, aes256_gcm_slot_open/4, hkdf_extract/2, hkdf_expand/3, hkdf_expand_label/4, derive_secret/3, sha512/1, ed25519_sign/2, ed25519_verify/3, ecdsa_p256_verify/3, ecdsa_p256_public_key/1, ecdsa_p256_sign/2, acr_tls_parse_ec_key/1, rsa_pss_sha256_verify/4, rsa_pkcs1_sha256_verify/4, acr_tls_self_signed_cert/0, acr_tls_self_check/0, acr_tls_connect_pinned/4, acr_tls_connect/3, acr_tls_connect_insecure/3, acr_tls_connect_ca/4, acr_tls_connect_opts/4, acr_tls_cert_pubkey/1, acr_tls_accept/4, acr_tls_accept_opts/4, acr_tls_server_cfg_opts/3, acr_tls_accept_fd_opts/3, acr_tls_accept_fd/4, acr_tls_write/2, acr_tls_write_deadline/3, acr_tls_key_update/2, acr_tls_handoff/1, acr_tls_handoff_duplex/1, acr_tls_read_ahead/1, acr_tls_record_limit/2, acr_tls_read/2, acr_tls_read_duplex/3, acr_tls_dir_slots/1, acr_tls_write_and_close_notify/2, acr_tls_close_notify/1, acr_tls_close/1, acr_tls_scrub/1, acr_tls_session_secrets/1, acr_tls_close_scrub/1, acr_tls_cipher/1, acr_tls_alpn/1, acr_tls_update_owed/1, acr_tls_peer_cert/1, acr_tls_resumed/1, acr_tls_take_ticket/1, acr_https_start/4, acr_https_port/1, acr_https_stop/1, acr_https_get/3, acr_https_get_pinned/4, acr_https_get_ca/4, acr_https_request/6, acr_https_request_pinned/7, acr_https_request_ca/8]).

%% Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
%% single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
%% scope, and anchored wall-clock second + monotonic nanosecond base).
-record(tlsconnmeta, {update_owed, cipher, alpn, peer_cert, rbuf, roff, epoch, lane, resumed, res_secret, ticket, ticket_scope, ticket_epoch, ticket_base_ns, c_key_slot, s_key_slot, c_sec_slot, s_sec_slot}).

%% Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
%% both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
%% interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
%% The handshake reads through the same 4 KiB read-ahead buffer as acr-tls-read and carries any unread ciphertext
%% into the connection metadata (rbuf, roff). lib/acr_grpc_tls.aln splits a connection only through the one-shot
%% acr-tls-handoff and carries acr-tls-read-ahead into its reader.
-record(tlsconnection, {fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq, c_secret, s_secret, meta}).

%% Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
%% server preference order, client trust anchors (non-empty requests a client certificate), whether a
%% client certificate is mandatory, optional single permitted suite, enabled key exchange groups
%% (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
%% The private constructor pre-encodes the Certificate (the only stored chain representation)
%% and ALPN messages. Callers cannot install or mutate individual cache entries.
-record(tlsservercfg, {cert_msg, key, key_kind, alpn, client_roots, require_client, cipher_pref, groups, ticket_key, ticket_lifetime, cert_request_msg, ee_cache}).

%% Reassembled handshake message with trailing handshake fragment, next sequence, and buffered socket read-ahead.
%% -type tlsbufhs() :: {string(), string(), word64(), string(), integer()}.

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

%% 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
%% with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
% local
% !caps: !fs-ro
% -spec random32() -> string().
random32() ->
    R = sys_random_bytes(32),
    case (al_len(R) =:= 32) of
        true -> R;
        false -> error("acr_tls: OS CSPRNG returned short output")
    end.

%% Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
%% 32-byte single-use acr_tls_vault seed): key share, hello random, and 64-byte ML-KEM seed only when hybrid is used.
% local
% !caps: !fs-ro
% -spec tls_rand_set(string(), boolean()) -> {string(), string(), string()}.
tls_rand_set(Eseed, NeedKem) ->
    Seed = case (al_len(Eseed) =:= 32) of
        true -> Eseed;
        false -> random32()
    end,
    al_vec([
        hkdf_expand_label_impl(Seed, "alien key share", "", 32),
        hkdf_expand_label_impl(Seed, "alien hello random", "", 32),
        case al_truthy(NeedKem) of
            true -> hkdf_expand_label_impl(Seed, "alien mlkem seed", "", 64);
            false -> ""
        end
    ]).

%% Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
% -spec x25519_scalarmult(string(), string()) -> string().
x25519_scalarmult(K, U) ->
    case ((not (al_len(K) =:= 32)) orelse (not (al_len(U) =:= 32))) of
        true -> error("X25519 requires 32-byte inputs");
        false -> x25519_raw(K, U)
    end.

%% X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the flat-limb
%% fixed-base comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
% -spec x25519_base(string()) -> string().
x25519_base(K) ->
    case (not (al_len(K) =:= 32)) of
        true -> error("X25519 requires 32-byte inputs");
        false -> x25519_base_raw(K)
    end.

%% Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
% local
% -spec chacha20_inputs_ok(string(), integer(), string(), integer()) -> boolean().
chacha20_inputs_ok(Key, Ctr, Nonce, N) ->
    ((al_len(Key) =:= 32) andalso
        (al_len(Nonce) =:= 12) andalso
        (Ctr >= 0) andalso
        (Ctr =< 4294967295) andalso
        (N =< ((4294967296 - Ctr) * 64))).

%% Produce one 64-byte ChaCha20 block (`bytes-chacha20-block` SIMD fast path); reject invalid inputs before dispatch.
% -spec chacha20_block(string(), integer(), string()) -> string().
chacha20_block(Key, Counter, Nonce) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, 64)) of
        true -> bytes_chacha20_block(Key, Counter, Nonce);
        false -> error("Invalid ChaCha20 key, nonce or counter")
    end.

%% Encrypt/decrypt a stream without ever reusing block counter zero on overflow (`bytes-chacha20-xor` SIMD fast path).
% -spec chacha20_encrypt(string(), integer(), string(), string()) -> string().
chacha20_encrypt(Key, Counter, Nonce, Plaintext) ->
    case al_truthy(chacha20_inputs_ok(Key, Counter, Nonce, al_len(Plaintext))) of
        true -> bytes_chacha20_xor(Key, Counter, Nonce, Plaintext);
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

%% AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305).
% -spec aead_encrypt(string(), string(), string(), string()) -> string().
aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    case (not al_truthy(chacha20_inputs_ok(Key, 1, Nonce, al_len(Plaintext)))) of
        true -> error("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce");
        false -> bytes_chacha20_poly1305_seal(Key, Nonce, Aad, Plaintext)
    end.

%% AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch.
% -spec aead_decrypt(string(), string(), string(), string()) -> string() | nil.
aead_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(chacha20_inputs_ok(Key, 1, Nonce, al_wrap((Total - 16)))))) of
        true -> nil;
        false -> bytes_chacha20_poly1305_open(Key, Nonce, Aad, CiphertextTag)
    end.

%% Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
% local
% -spec aes_gcm_inputs_ok(string(), string(), integer()) -> boolean().
aes_gcm_inputs_ok(Key, Nonce, N) ->
    ((al_len(Key) =:= 16) andalso
        (al_len(Nonce) =:= 12) andalso
        (N >= 0) andalso
        (N =< 68719476704)).

%% FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection).
% -spec aes128_ecb_block(string(), string()) -> string().
aes128_ecb_block(Key, Block) ->
    case ((not (al_len(Key) =:= 16)) orelse (not (al_len(Block) =:= 16))) of
        true -> error("AES-128-ECB requires 16-byte key and block");
        false -> bytes_aes128_ecb_block(Key, Block)
    end.

%% AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available).
% -spec aes128_gcm_encrypt(string(), string(), string(), string()) -> string().
aes128_gcm_encrypt(Key, Nonce, Aad, Plaintext) ->
    case (not al_truthy(aes_gcm_inputs_ok(Key, Nonce, al_len(Plaintext)))) of
        true -> error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
        false -> bytes_aes128_gcm_seal(Key, Nonce, Aad, Plaintext)
    end.

%% AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch.
% -spec aes128_gcm_decrypt(string(), string(), string(), string()) -> string() | nil.
aes128_gcm_decrypt(Key, Nonce, Aad, CiphertextTag) ->
    Total = al_len(CiphertextTag),
    case ((Total < 16) orelse (not al_truthy(aes_gcm_inputs_ok(Key, Nonce, al_wrap((Total - 16)))))) of
        true -> nil;
        false -> bytes_aes128_gcm_open(Key, Nonce, Aad, CiphertextTag)
    end.

%% Pre-expanded SecretSlot AES-128-GCM seal returning `ct || tag(16)` with zero GC key copy.
% -spec aes128_gcm_slot_seal(integer(), string(), string(), string()) -> string().
aes128_gcm_slot_seal(KeySlot, Nonce, Aad, Plaintext) ->
    secret_slot_aead_seal(1, KeySlot, Nonce, Aad, Plaintext).

%% Pre-expanded SecretSlot AES-128-GCM open returning plaintext or nil on auth failure.
% -spec aes128_gcm_slot_open(integer(), string(), string(), string()) -> string() | nil.
aes128_gcm_slot_open(KeySlot, Nonce, Aad, CtTag) ->
    secret_slot_aead_open(1, KeySlot, Nonce, Aad, CtTag).

%% Pre-expanded SecretSlot AES-256-GCM seal returning `ct || tag(16)` with zero GC key copy.
% -spec aes256_gcm_slot_seal(integer(), string(), string(), string()) -> string().
aes256_gcm_slot_seal(KeySlot, Nonce, Aad, Plaintext) ->
    secret_slot_aead_seal(2, KeySlot, Nonce, Aad, Plaintext).

%% Pre-expanded SecretSlot AES-256-GCM open returning plaintext or nil on auth failure.
% -spec aes256_gcm_slot_open(integer(), string(), string(), string()) -> string() | nil.
aes256_gcm_slot_open(KeySlot, Nonce, Aad, CtTag) ->
    secret_slot_aead_open(2, KeySlot, Nonce, Aad, CtTag).

%% Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
%% 33-byte (suite-tagged) keys AES-256-GCM.
% local
% -spec tls_aead_encrypt(string(), string(), string(), string()) -> string().
tls_aead_encrypt(Key, Nonce, Aad, Plaintext) ->
    tls_record_seal(Key, Nonce, Aad, Plaintext).

%% Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
% local
% -spec tls_aead_decrypt(string(), string(), string(), string()) -> string() | nil.
tls_aead_decrypt(Key, Nonce, Aad, Ct) ->
    tls_record_open(Key, Nonce, Aad, Ct).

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

%% The fixed-base comb and flat-limb Straus verifier must agree, including [L]B = identity and non-zero k.
% local
% -spec ed_window_self_check() -> boolean().
ed_window_self_check() ->
    K = (bytes_u64(-1) ++ bytes_u64(81985529216486895) ++ zero_bytes(15) ++ bytes_byte(15)),
    Lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989"),
    IdEnc = (bytes_byte(1) ++ zero_bytes(31)),
    One = (bytes_byte(1) ++ zero_bytes(31)),
    BEnc = ed_base_encode5(One),
    KbEnc = ed_base_encode5(K),
    BPt = ed_decode_valid5(BEnc),
    KbPt = ed_decode_valid5(KbEnc),
    case (not (BPt =:= nil orelse BPt =:= [])) of
        true ->
            case (not (KbPt =:= nil orelse KbPt =:= [])) of
                true ->
                    case (ed_base_encode5(Lb) =:= IdEnc) of
                        true ->
                            case al_truthy(ed_verify_flat5(KbPt, BPt, K, zero_bytes(32))) of
                                true ->
                                    ed_verify_flat5(BPt, KbPt, (bytes_byte(1) ++ zero_bytes(31)), zero_bytes(32));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end.

%% ed-point-status5 accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
%% y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
%% or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
% local
% -spec ed_decode_self_check() -> boolean().
ed_decode_self_check() ->
    ((not (ed_point_status5((bytes_byte(3) ++ zero_bytes(31))) =:= invalid)) andalso
        (ed_point_status5(decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")) =:= invalid)).

%% Compute Ed25519 public key from seed with the constant-time flat-limb base-point multiplication.
% local
% -spec ed25519_pubkey(string()) -> string().
ed25519_pubkey(Seed) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    ed_base_encode5(A).

%% Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
% -spec ed25519_sign(string(), string()) -> string().
ed25519_sign(Seed, Msg) ->
    case (not (al_len(Seed) =:= 32)) of
        true -> error("Ed25519 requires a 32-byte seed");
        false -> ed_sign_core(Seed, nil, Msg)
    end.

%% Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
%% (pub given), which saves one of the two secret scalar multiplications per signature. Both use the flat-limb
%% masked radix-16 comb, so no table read depends on a key bit; S = r + k*a mod L uses the
%% constant-time fixed-limb crypto_scalar25519 arithmetic (no BigInt, no secret branches).
% local
% -spec ed_sign_core(string(), string() | nil, string()) -> string().
ed_sign_core(Seed, Pub, Msg) ->
    Expanded = ed_expand_secret(Seed),
    A = al_car(Expanded),
    Prefix = al_cdr(Expanded),
    Pub_1 = case (Pub =:= nil orelse Pub =:= []) of
        true -> ed_base_encode5(A);
        false -> Pub
    end,
    RHash = sha512((Prefix ++ Msg)),
    RSc = ed_hash_to_scalar(RHash),
    REnc = ed_base_encode5(RSc),
    KHash = sha512((REnc ++ Pub_1 ++ Msg)),
    K = ed_hash_to_scalar(KHash),
    Sv = ed_scalar_muladd_ct(RSc, K, A),
    (REnc ++ Sv).

%% Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
% -spec ed25519_verify(string(), string(), string()) -> boolean().
ed25519_verify(Pub, Msg, Sig) ->
    case ((not (al_len(Pub) =:= 32)) orelse (not (al_len(Sig) =:= 64))) of
        true -> nil;
        false ->
            Sv = al_sub(Sig, 32, 64),
            case (not al_truthy(ed_scalar_lt_l_ct(Sv))) of
                true -> nil;
                false ->
                    RBytes = al_sub(Sig, 0, 32),
                    R = ed_decode_valid5(RBytes),
                    A = ed_decode_valid5(Pub),
                    case ((R =:= nil orelse R =:= []) orelse (A =:= nil orelse A =:= [])) of
                        true -> nil;
                        false ->
                            K = ed_hash_to_scalar(sha512((RBytes ++ Pub ++ Msg))),
                            ed_verify_flat5(R, A, Sv, K)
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

make_tlsconnmeta(UpdateOwed, Cipher, Alpn, PeerCert, Rbuf, Roff, Epoch, Lane, Resumed, ResSecret, Ticket, TicketScope, TicketEpoch, TicketBaseNs, CKeySlot, SKeySlot, CSecSlot, SSecSlot) -> #tlsconnmeta{update_owed = UpdateOwed, cipher = Cipher, alpn = Alpn, peer_cert = PeerCert, rbuf = Rbuf, roff = Roff, epoch = Epoch, lane = Lane, resumed = Resumed, res_secret = ResSecret, ticket = Ticket, ticket_scope = TicketScope, ticket_epoch = TicketEpoch, ticket_base_ns = TicketBaseNs, c_key_slot = CKeySlot, s_key_slot = SKeySlot, c_sec_slot = CSecSlot, s_sec_slot = SSecSlot}.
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
tlsconnmeta_epoch(#tlsconnmeta{epoch = Val}) -> Val.
tlsconnmeta_with_epoch(Rec, Val) -> Rec#tlsconnmeta{epoch = Val}.
tlsconnmeta_lane(#tlsconnmeta{lane = Val}) -> Val.
tlsconnmeta_with_lane(Rec, Val) -> Rec#tlsconnmeta{lane = Val}.
tlsconnmeta_resumed(#tlsconnmeta{resumed = Val}) -> Val.
tlsconnmeta_with_resumed(Rec, Val) -> Rec#tlsconnmeta{resumed = Val}.
tlsconnmeta_res_secret(#tlsconnmeta{res_secret = Val}) -> Val.
tlsconnmeta_with_res_secret(Rec, Val) -> Rec#tlsconnmeta{res_secret = Val}.
tlsconnmeta_ticket(#tlsconnmeta{ticket = Val}) -> Val.
tlsconnmeta_with_ticket(Rec, Val) -> Rec#tlsconnmeta{ticket = Val}.
tlsconnmeta_ticket_scope(#tlsconnmeta{ticket_scope = Val}) -> Val.
tlsconnmeta_with_ticket_scope(Rec, Val) -> Rec#tlsconnmeta{ticket_scope = Val}.
tlsconnmeta_ticket_epoch(#tlsconnmeta{ticket_epoch = Val}) -> Val.
tlsconnmeta_with_ticket_epoch(Rec, Val) -> Rec#tlsconnmeta{ticket_epoch = Val}.
tlsconnmeta_ticket_base_ns(#tlsconnmeta{ticket_base_ns = Val}) -> Val.
tlsconnmeta_with_ticket_base_ns(Rec, Val) -> Rec#tlsconnmeta{ticket_base_ns = Val}.
tlsconnmeta_c_key_slot(#tlsconnmeta{c_key_slot = Val}) -> Val.
tlsconnmeta_with_c_key_slot(Rec, Val) -> Rec#tlsconnmeta{c_key_slot = Val}.
tlsconnmeta_s_key_slot(#tlsconnmeta{s_key_slot = Val}) -> Val.
tlsconnmeta_with_s_key_slot(Rec, Val) -> Rec#tlsconnmeta{s_key_slot = Val}.
tlsconnmeta_c_sec_slot(#tlsconnmeta{c_sec_slot = Val}) -> Val.
tlsconnmeta_with_c_sec_slot(Rec, Val) -> Rec#tlsconnmeta{c_sec_slot = Val}.
tlsconnmeta_s_sec_slot(#tlsconnmeta{s_sec_slot = Val}) -> Val.
tlsconnmeta_with_s_sec_slot(Rec, Val) -> Rec#tlsconnmeta{s_sec_slot = Val}.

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

make_tlsservercfg(CertMsg, Key, KeyKind, Alpn, ClientRoots, RequireClient, CipherPref, Groups, TicketKey, TicketLifetime, CertRequestMsg, EeCache) -> #tlsservercfg{cert_msg = CertMsg, key = Key, key_kind = KeyKind, alpn = Alpn, client_roots = ClientRoots, require_client = RequireClient, cipher_pref = CipherPref, groups = Groups, ticket_key = TicketKey, ticket_lifetime = TicketLifetime, cert_request_msg = CertRequestMsg, ee_cache = EeCache}.
tlsservercfg_p(X) -> is_record(X, tlsservercfg).
tlsservercfg_cert_msg(#tlsservercfg{cert_msg = Val}) -> Val.
tlsservercfg_with_cert_msg(Rec, Val) -> Rec#tlsservercfg{cert_msg = Val}.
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
tlsservercfg_groups(#tlsservercfg{groups = Val}) -> Val.
tlsservercfg_with_groups(Rec, Val) -> Rec#tlsservercfg{groups = Val}.
tlsservercfg_ticket_key(#tlsservercfg{ticket_key = Val}) -> Val.
tlsservercfg_with_ticket_key(Rec, Val) -> Rec#tlsservercfg{ticket_key = Val}.
tlsservercfg_ticket_lifetime(#tlsservercfg{ticket_lifetime = Val}) -> Val.
tlsservercfg_with_ticket_lifetime(Rec, Val) -> Rec#tlsservercfg{ticket_lifetime = Val}.
tlsservercfg_cert_request_msg(#tlsservercfg{cert_request_msg = Val}) -> Val.
tlsservercfg_with_cert_request_msg(Rec, Val) -> Rec#tlsservercfg{cert_request_msg = Val}.
tlsservercfg_ee_cache(#tlsservercfg{ee_cache = Val}) -> Val.
tlsservercfg_with_ee_cache(Rec, Val) -> Rec#tlsservercfg{ee_cache = Val}.

%% Seal one bounded TLSInnerPlaintext using a non-moving SecretSlot (zero GC-heap key copy).
% local
% -spec tls_seal_slot(integer(), integer(), string(), word64(), integer(), string()) -> string() | nil.
tls_seal_slot(Cipher, Slot, Iv, Seq, Ct, Body) ->
    case ((not al_truthy(tls_seq_ok(Seq))) orelse (al_len(Body) > 16384)) of
        true -> nil;
        false ->
            Inner = (Body ++ bytes_byte(Ct)),
            Aad = tls_header(23, al_wrap((al_len(Inner) + 16))),
            (Aad ++ tls_slot_seal(Cipher, Slot, tls_nonce(Iv, Seq), Aad, Inner))
    end.

%% Authenticate and decode one encrypted record using a non-moving SecretSlot (zero GC-heap key copy).
% local
% -spec tls_decrypt_record_slot(tlsrecord(), integer(), integer(), string(), word64()) -> {integer(), string()} | nil.
tls_decrypt_record_slot(Rec, Cipher, Slot, Iv, Seq) ->
    case ((not (al_at(Rec, 0) =:= 23)) orelse (not al_truthy(tls_seq_ok(Seq)))) of
        true -> nil;
        false ->
            Inner = tls_slot_open(Cipher, Slot, tls_nonce(Iv, Seq), al_at(Rec, 1), al_at(Rec, 2)),
            case ((Inner =:= nil orelse Inner =:= []) orelse (al_len(Inner) > 16624)) of
                true -> nil;
                false -> tls_strip_inner(Inner, al_wrap((al_len(Inner) - 1)))
            end
    end.

%% Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
%% is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
% local
% -spec tls_seal(string(), string(), word64(), integer(), string()) -> string() | nil.
tls_seal(Key, Iv, Seq, Ct, Body) ->
    case ((not al_truthy(tls_seq_ok(Seq))) orelse (al_len(Body) > 16384)) of
        true -> nil;
        false ->
            Inner = (Body ++ bytes_byte(Ct)),
            Aad = tls_header(23, al_wrap((al_len(Inner) + 16))),
            (Aad ++ tls_aead_encrypt(Key, tls_nonce(Iv, Seq), Aad, Inner))
    end.

%% Seal and write one handshake-epoch record.
% local
% !caps: !io
% -spec tls_write_enc(integer(), string(), string(), word64(), integer(), string()) -> integer() | nil.
tls_write_enc(Fd, Key, Iv, Seq, Ct, Body) ->
    Rec = tls_seal(Key, Iv, Seq, Ct, Body),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> acr_tcp_write(Fd, Rec, 10000)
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

%% Read one handshake fragment through the 4 KiB read-ahead buffer under the current traffic keys (empty key means
%% plaintext). When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
% local
% !caps: !io
% -spec tls_read_hs_fragment(integer(), integer(), string(), string(), word64(), boolean(), string(), integer()) -> a__p().
tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, AllowCcs, Rbuf, Roff) ->
    Result_1 = begin
        Rr = tls_buf_record(Fd, Rbuf, Roff, Deadline),
        case (Rr =:= nil orelse Rr =:= []) of
            true -> nil;
            false ->
                Rec = al_at(Rr, 0),
                Nb = al_at(Rr, 1),
                No = al_at(Rr, 2),
                case (al_truthy(AllowCcs) andalso al_truthy(tls_dummy_ccs(Rec))) of
                    true -> tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, nil, Nb, No);
                    false -> case (Key =:= "") of
                        true -> case (al_at(Rec, 0) =:= 22) of
                            true -> al_vec([Seq, al_at(Rec, 2), Nb, No]);
                            false -> nil
                        end;
                        false -> Dec = tls_decrypt_record(Rec, Key, Iv, Seq),
                        case ((not (Dec =:= nil orelse Dec =:= [])) andalso (al_car(Dec) =:= 22)) of
                            true -> al_vec([tls_seq_next(Seq), al_cdr(Dec), Nb, No]);
                            false -> nil
                        end
                    end
                end
        end
    end,
    al_assert(al_truthy(tuple(word64, str, str, i64)), "ensures"),
    Result_1.

%% Gather a known-length handshake body, copying all fragments only once at completion (no interleaved CCS).
% local
% !caps: !io
% -spec tls_gather_hs(integer(), integer(), string(), string(), word64(), integer(), list(string()), string(), integer()) -> tlsbufhs() | nil.
tls_gather_hs(Fd, Deadline, Key, Iv, Seq, Want, Acc, Rbuf, Roff) ->
    Part = tls_read_hs_fragment(Fd, Deadline, Key, Iv, Seq, nil, Rbuf, Roff),
    case (Part =:= nil orelse Part =:= []) of
        true -> nil;
        false ->
            Seq_1 = al_at(Part, 0),
            Body = al_at(Part, 1),
            Nb = al_at(Part, 2),
            No = al_at(Part, 3),
            N = al_len(Body),
            case (N < Want) of
                true -> tls_gather_hs(Fd, Deadline, Key, Iv, Seq_1, al_wrap((Want - N)), al_cons(Body, Acc), Nb, No);
                false ->
                    al_vec([
                        bytes_concat(lists:reverse(al_cons(al_sub(Body, 0, Want), Acc))),
                        al_sub(Body, Want, N),
                        Seq_1,
                        Nb,
                        No
                    ])
            end
    end.

%% Reassemble one expected message across record boundaries before deadline (256 KiB cap; optional leading CCS).
% local
% !caps: !io
% -spec tls_read_hs(integer(), integer(), string(), string(), word64(), string(), integer(), boolean(), string(), integer()) -> tlsbufhs() | nil.
tls_read_hs(Fd, Deadline, Key, Iv, Seq, Buf, ExpectedType, AllowCcs, Rbuf, Roff) ->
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
                case al_truthy(AllowCcs) of true -> (N =:= 0); false -> nil end,
                Rbuf,
                Roff
            ),
            case (Part =:= nil orelse Part =:= []) of
                true -> nil;
                false ->
                    tls_read_hs(
                        Fd,
                        Deadline,
                        Key,
                        Iv,
                        al_at(Part, 0),
                        (Buf ++ al_at(Part, 1)),
                        ExpectedType,
                        nil,
                        al_at(Part, 2),
                        al_at(Part, 3)
                    )
            end;
            false -> End = al_wrap((4 + u24_be_at(Buf, 1))),
            case (End > 262144) of
                true -> nil;
                false -> case (N >= End) of
                    true -> al_vec([al_sub(Buf, 0, End), al_sub(Buf, End, N), Seq, Rbuf, Roff]);
                    false -> tls_gather_hs(Fd, Deadline, Key, Iv, Seq, al_wrap((End - N)), [Buf], Rbuf, Roff)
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

%% Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
%% Start before transcript end so nil means sealing failed, never an empty flight.
% local
% -spec tls_seal_hs_chunks(string(), string(), word64(), string(), integer(), list(string())) -> list(string()).
tls_seal_hs_chunks(Key, Iv, Seq, Tr, Off, Acc) ->
    End = tls_chunk_end(Tr, Off),
    Rec = tls_seal(Key, Iv, Seq, 22, al_sub(Tr, Off, End)),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> case (End =:= al_len(Tr)) of
            true -> al_cons(Rec, Acc);
            false -> tls_seal_hs_chunks(Key, Iv, tls_seq_next(Seq), Tr, End, al_cons(Rec, Acc))
        end
    end.

%% RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
%% Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
%% Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
% local
% -spec tls_seal_server_flight(#{atom() => string()}, string(), integer()) -> string() | nil.
tls_seal_server_flight(Hk, Tr, Start) ->
    case (Start >= al_len(Tr)) of
        true -> nil;
        false ->
            Rev = tls_seal_hs_chunks(
                maps:get('s-key', Hk, nil),
                maps:get('s-iv', Hk, nil),
                tls_seq_zero(),
                Tr,
                Start,
                nil
            ),
            case (Rev =:= nil orelse Rev =:= []) of
                true -> nil;
                false -> case al_null(al_cdr(Rev)) of
                    true -> al_car(Rev);
                    false -> bytes_concat(lists:reverse(Rev))
                end
            end
    end.

%% Send preframed handshake bytes within the remaining deadline (10 s if none is set).
%% A short write must abort; resending an already transmitted prefix corrupts the stream.
% local
% !caps: !io
% -spec tls_write_server_flight(integer(), integer(), string()) -> boolean().
tls_write_server_flight(Fd, Deadline, Wire) ->
    Left = tls_ms_left(Deadline),
    ((not (Left =:= 0)) andalso
        (acr_tcp_write_opt(
            Fd,
            Wire,
            case (Left < 0) of
                true -> 10000;
                false -> Left
            end
        ) =:= al_len(Wire))).

%% Build a checked ServerHello or HelloRetryRequest record with the optional compatibility CCS.
% local
% -spec tls_frame_server_plain(string(), boolean()) -> string() | nil.
tls_frame_server_plain(Hello, SendCcs) ->
    Sh = tls_plain_record(22, Hello),
    case (Sh =:= nil orelse Sh =:= []) of
        true -> nil;
        false -> case al_truthy(SendCcs) of
            true -> (Sh ++ tls_header(20, 1) ++ bytes_byte(1));
            false -> Sh
        end
    end.

%% Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write.
% local
% !caps: !io
% -spec tls_write_server_plain(integer(), integer(), string(), boolean()) -> boolean().
tls_write_server_plain(Fd, Deadline, Hello, SendCcs) ->
    Wire = tls_frame_server_plain(Hello, SendCcs),
    case (not (Wire =:= nil orelse Wire =:= [])) of
        true ->
            tls_write_server_flight(Fd, Deadline, Wire);
        false -> nil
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

%% Check coalescing across a record boundary: exclude the prefix and use consecutive nonces.
% local
% -spec tls_server_flight_self_check() -> boolean().
tls_server_flight_self_check() ->
    Key = zero_key(),
    Iv = zero_bytes(12),
    Hk = #{'s-key' => Key, 's-iv' => Iv},
    First = zero_bytes(16384),
    Tr = ("prefix" ++ First ++ "end"),
    Wire = tls_seal_server_flight(Hk, Tr, 6),
    Split = 16406,
    Seq = tls_seq_zero(),
    (al_null(tls_plain_record(22, "")) andalso
        al_null(tls_plain_record(22, (First ++ "x"))) andalso
        (tls_plain_record(22, First) =:= (tls_header(22, 16384) ++ First)) andalso
        al_null(tls_seal_server_flight(Hk, Tr, al_len(Tr))) andalso
        (not (Wire =:= nil orelse Wire =:= [])) andalso
        (al_len(Wire) =:= al_wrap((Split + 25))) andalso
        (tls_decrypt_record(al_vec([23, al_sub(Wire, 0, 5), al_sub(Wire, 5, Split)]), Key, Iv, Seq) =:= al_cons(22, First)) andalso
        (tls_decrypt_record(
            al_vec([
                23,
                al_sub(Wire, Split, al_wrap((Split + 5))),
                al_sub(Wire, al_wrap((Split + 5)), al_len(Wire))
            ]),
            Key,
            Iv,
            tls_seq_next(Seq)
        ) =:= al_cons(22, "end"))).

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
                                                                                                                                                                                                            case al_truthy(tls_aes_alpn_self_check()) of
                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                    case al_truthy(x509_self_check()) of
                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                            case al_truthy(tls_kex_self_check()) of
                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                    case (sha256_empty() =:= sha256("")) of
                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                            case (tls_groups_sha256([29]) =:= sha256("(29)")) of
                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                    case (tls_groups_sha256([4588, 29]) =:= sha256("(4588 29)")) of
                                                                                                                                                                                                                                                        true ->
                                                                                                                                                                                                                                                            case al_truthy(tls_limit_self_check()) of
                                                                                                                                                                                                                                                                true ->
                                                                                                                                                                                                                                                                    case al_truthy(tls_server_flight_self_check()) of true -> tls_pqc_self_check(); false -> nil end;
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

%% Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
%% or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
% local
% -spec tls_build_cv(string(), atom(), string(), boolean(), string()) -> string() | nil.
tls_build_cv(Key, Kind, Th, Client, Rnd) ->
    Ctx = tls_cv_context(Th, Client),
    Sig = case (Kind =:= p256) of
        true -> ecdsa_p256_sign(Key, Ctx);
        false -> case (tls_mldsa_level(Kind) > 0) of
            true -> tls_mldsa_sign(Kind, Key, Ctx, Rnd);
            false -> case (al_len(Key) =:= 32) of
                true -> ed25519_sign(Key, Ctx);
                false -> case (al_len(Key) =:= 64) of
                    true -> ed_sign_core(al_sub(Key, 0, 32), al_sub(Key, 32, 64), Ctx);
                    false -> nil
                end
            end
        end
    end,
    case (Sig =:= nil orelse Sig =:= []) of
        true -> nil;
        false ->
            Body = (bytes_u16_be(tls_key_scheme(Kind)) ++ bytes_u16_be(al_len(Sig)) ++ Sig),
            (bytes_byte(15) ++ bytes_u24_be(al_len(Body)) ++ Body)
    end.

%% Precomputed SHA-256 of "" (avoiding redundant empty-field hashes in tls-client-ticket-scope).
% local
% -spec sha256_empty() -> string().
sha256_empty() ->
    (be_words(3820012610, 2566659092, 2600203464, 2574235940) ++ be_words(665731556, 1687917388, 2761267483, 2018687061)).

%% Hash s with SHA-256, returning the precomputed digest directly when s is empty.
% local
% -spec sha256_opt(string()) -> string().
sha256_opt(S) ->
    case (al_len(S) =:= 0) of
        true -> sha256_empty();
        false -> sha256(S)
    end.

%% Precomputed SHA-256 for common group lists, empty Certificate, and http/1.1 ALPN wire bytes.
% local
% -spec tls_groups_sha256(list(integer())) -> string().
tls_groups_sha256(Gs) ->
    case ((not (Gs =:= nil orelse Gs =:= [])) andalso (al_car(Gs) =:= 29) andalso al_null(al_cdr(Gs))) of
        true -> (be_words(2820446952, 3338239987, 3334830544, 3058523977) ++ be_words(3266737940, 30045977, 3633815009, 607328057));
        false -> case ((not (Gs =:= nil orelse Gs =:= [])) andalso
            (al_car(Gs) =:= 4588) andalso
            (not al_null(al_cdr(Gs))) andalso
            (al_car(al_cdr(Gs)) =:= 29) andalso
            al_null(al_cdr(al_cdr(Gs)))) of
            true -> (be_words(446172575, 3322722340, 3649674263, 1771018011) ++ be_words(3706215358, 4264442888, 3269774010, 330700410));
            false -> sha256(format_sexp(Gs))
        end
    end.

%% Bind cached tickets to the endpoint, reference identity, groups, and credentials.
% local
% -spec tls_client_ticket_scope(string(), integer(), tlsclientcfg()) -> string().
tls_client_ticket_scope(Host, Port, Cfg) ->
    Sni = tlsclientcfg_sni(Cfg),
    HHost = sha256_opt(Host),
    Alpn = tlsclientcfg_alpn(Cfg),
    HAlpn = case (Alpn =:= nil orelse Alpn =:= []) of
        true -> sha256_empty();
        false -> case ((al_car(Alpn) =:= "http/1.1") andalso al_null(al_cdr(Alpn))) of
            true -> (be_words(495643369, 3992681254, 3858476197, 406955127) ++ be_words(2039264337, 2467217574, 1943359659, 21589699));
            false -> sha256(tls_alpn_wire(Alpn, nil))
        end
    end,
    HCert = case al_null(tlsclientcfg_cert_chain(Cfg)) of
        true -> (be_words(3760840687, 254815751, 1291246213, 710397459) ++ be_words(2317027767, 4183239369, 393377298, 816458675));
        false -> sha256(tls_build_cert(tlsclientcfg_cert_chain(Cfg)))
    end,
    HInsec = case al_truthy(tlsclientcfg_insecure(Cfg)) of
        true -> (be_words(1803989619, 4281662689, 2641068110, 4284104535) ++ be_words(1202562282, 2720996681, 3223212765, 3079101259));
        false -> (be_words(1609362278, 4291325752, 3646060652, 1835625593) ++ be_words(3269182009, 3712913844, 1730795322, 670783465))
    end,
    sha256(
        ("alien-tls13-client-scope-v1" ++ HHost ++ sha256(al_str(Port)) ++ case (Sni =:= Host) of
            true -> HHost;
            false -> sha256_opt(Sni)
        end ++ sha256_opt(tlsclientcfg_pin(Cfg)) ++ sha256_opt(tlsclientcfg_ca_pem(Cfg)) ++ sha256_opt(tlsclientcfg_key(Cfg)) ++ HAlpn ++ HCert ++ HInsec ++ tls_groups_sha256(tlsclientcfg_groups(Cfg)))
    ).

%% Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
%% floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
% local
% -spec tls_anchored_now_sec(integer(), integer(), integer()) -> integer().
tls_anchored_now_sec(BaseSec, BaseNs, NowNs) ->
    case (BaseSec =< 0) of
        true -> 0;
        false ->
            Dt = al_wrap((NowNs - BaseNs)),
            al_wrap((BaseSec + case (Dt < 0) of
    true -> 0;
    false -> al_wrap(al_div(Dt, 1000000000))
end))
    end.

%% Install the wall-clock anchor once, leaving application reads in the !io capability.
% local
% -spec tls_client_install_ticket_context(tlsconnection(), string(), integer(), integer()) -> tlsconnection().
tls_client_install_ticket_context(C, Scope, BaseSec, BaseNs) ->
    M1 = tlsconnmeta_with_ticket_scope(tlsconnection_meta(C), Scope),
    M2 = tlsconnmeta_with_ticket_epoch(M1, BaseSec),
    tlsconnection_with_meta(C, tlsconnmeta_with_ticket_base_ns(M2, BaseNs)).

%% One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails.
% local
% -spec tls_client_shares(list(integer()), string(), string(), list({integer(), string()})) -> list({integer(), string()}) | nil.
tls_client_shares(Groups, Priv, Kseed, Acc) ->
    case (Groups =:= nil orelse Groups =:= []) of
        true -> lists:reverse(Acc);
        false ->
            Share = case (al_car(Groups) =:= tls_group_hybrid()) of
                true -> tls_kem_client_share(Kseed, Priv);
                false -> x25519_base(Priv)
            end,
            case (Share =:= nil orelse Share =:= []) of
                true -> nil;
                false -> tls_client_shares(al_cdr(Groups), Priv, Kseed, al_cons(al_cons(al_car(Groups), Share), Acc))
            end
    end.

%% Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct).
% local
% -spec tls_client_shared(integer(), string(), string(), string()) -> string() | nil.
tls_client_shared(Group, Priv, Kseed, Share) ->
    case (Group =:= tls_group_hybrid()) of
        true -> tls_kem_client_decaps(Kseed, Priv, Share);
        false -> tls_shared_secret(Priv, Share)
    end.

%% Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
%% Fails closed before connecting unless tls-client-trust-ok holds.
% local
% !caps: (!io !fs-ro)
% -spec tls_connect_psk_impl(string(), integer(), tlsclientcfg(), integer(), tlsclientticket() | nil, string(), integer(), integer(), string()) -> tlsconnection() | nil.
tls_connect_psk_impl(Host, Port, Cfg, TimeoutMs, Tkt, Scope, BaseSec, BaseNs, Eseed) ->
    case (not al_truthy(tls_client_trust_ok(Cfg))) of
        true -> nil;
        false ->
            Deadline = tls_deadline(TimeoutMs),
            Fd = acr_tcp_connect(Host, Port, TimeoutMs),
            case (Fd =:= nil orelse Fd =:= []) of
                true -> nil;
                false ->
                    Groups = tlsclientcfg_groups(Cfg),
                    Rnd = tls_rand_set(Eseed, i64_member(tls_group_hybrid(), Groups)),
                    Priv = al_at(Rnd, 0),
                    Kseed = al_at(Rnd, 2),
                    Shares = tls_client_shares(Groups, Priv, Kseed, nil),
                    Ch0 = case (Shares =:= nil orelse Shares =:= []) of
                        true -> "";
                        false ->
                            tls_build_client_hello(
                                al_at(Rnd, 1),
                                Shares,
                                tlsclientcfg_sni(Cfg),
                                tlsclientcfg_ciphers(Cfg),
                                tlsclientcfg_alpn(Cfg)
                            )
                    end,
                    Now = tls_anchored_now_sec(BaseSec, BaseNs, sys_time_ns()),
                    Ch = case ((not (Shares =:= nil orelse Shares =:= [])) andalso
                        (not (Tkt =:= nil orelse Tkt =:= [])) andalso
                        (Now > 0) andalso
                        al_truthy(tls_psk_client_fresh_p(Tkt, Now)) andalso
                        al_truthy(i64_member(tlsclientticket_cipher(Tkt), tlsclientcfg_ciphers(Cfg)))) of
                        true -> tls_psk_append_ch_ext(Ch0, Tkt, Now, "");
                        false -> Ch0
                    end,
                    UseTkt = (al_len(Ch) > al_len(Ch0)),
                    Wr = case (Shares =:= nil orelse Shares =:= []) of
                        true -> nil;
                        false -> tls_write_record(Fd, 22, Ch)
                    end,
                    Rec = case (Wr =:= nil orelse Wr =:= []) of
                        true -> nil;
                        false -> tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 2, nil, "", 0)
                    end,
                    case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
                        true -> tls_abort(Fd);
                        false ->
                            Sh = al_at(Rec, 0),
                            Parsed = tls_parse_server_hello_psk(Sh, tlsclientcfg_ciphers(Cfg), Groups, UseTkt),
                            Shared = case (Parsed =:= nil orelse Parsed =:= []) of
                                true -> nil;
                                false -> tls_client_shared(al_at(Parsed, 1), Priv, Kseed, al_at(Parsed, 2))
                            end,
                            case ((Parsed =:= nil orelse Parsed =:= []) orelse (Shared =:= nil orelse Shared =:= [])) of
                                true -> tls_abort(Fd);
                                false ->
                                    Cipher = al_at(Parsed, 0),
                                    Resumed = case al_truthy(al_at(Parsed, 3)) of
                                        true ->
                                            (not (Tkt =:= nil orelse Tkt =:= []));
                                        false -> nil
                                    end,
                                    TktCipher = case (Tkt =:= nil orelse Tkt =:= []) of
                                        true -> 0;
                                        false -> tlsclientticket_cipher(Tkt)
                                    end,
                                    TktPsk = case (Tkt =:= nil orelse Tkt =:= []) of
                                        true -> "";
                                        false -> tlsclientticket_psk(Tkt)
                                    end,
                                    TktPeer = case (Tkt =:= nil orelse Tkt =:= []) of
                                        true -> "";
                                        false -> tlsclientticket_peer_cert(Tkt)
                                    end,
                                    TktAlpn = case (Tkt =:= nil orelse Tkt =:= []) of
                                        true -> "";
                                        false -> tlsclientticket_alpn(Tkt)
                                    end,
                                    case (al_truthy(Resumed) andalso (not (Cipher =:= TktCipher))) of
                                        true -> tls_abort(Fd);
                                        false ->
                                            Tr = (Ch ++ Sh),
                                            Psk = case al_truthy(Resumed) of
                                                true -> TktPsk;
                                                false -> ""
                                            end,
                                            Hk = tls_psk_derive_hs_secrets(Psk, Shared, tls_th(Cipher, Tr), Cipher),
                                            Peer0 = case al_truthy(Resumed) of
                                                true -> TktPeer;
                                                false -> ""
                                            end,
                                            Conn = tls_client_process_hs(
                                                Fd,
                                                Hk,
                                                Tr,
                                                Cfg,
                                                Deadline,
                                                Cipher,
                                                Resumed,
                                                Peer0,
                                                TktAlpn,
                                                al_at(Rec, 3),
                                                al_at(Rec, 4)
                                            ),
                                            case (Conn =:= nil orelse Conn =:= []) of
                                                true -> nil;
                                                false -> tls_client_install_ticket_context(Conn, Scope, BaseSec, BaseNs)
                                            end
                                    end
                            end
                    end
            end
    end.

%% Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
% local
% !caps: (!io !fs-ro)
% -spec tls_connect_impl(string(), integer(), tlsclientcfg(), integer()) -> tlsconnection() | nil.
tls_connect_impl(Host, Port, Cfg, TimeoutMs) ->
    tls_connect_psk_impl(Host, Port, Cfg, TimeoutMs, nil, "", 0, 0, "").

%% Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
%% Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_pinned(string(), integer(), string(), integer()) -> tlsconnection() | nil.
acr_tls_connect_pinned(Host, Port, ExpectedPub, TimeoutMs) ->
    case (not (al_len(ExpectedPub) =:= 32)) of
        true -> nil;
        false -> tls_connect_impl(Host, Port, tls_client_cfg(Host, ExpectedPub, "", nil), TimeoutMs)
    end.

%% Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
%% identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect(string(), integer(), integer()) -> tlsconnection() | nil.
acr_tls_connect(Host, Port, TimeoutMs) ->
    case (not al_truthy(https_wire_atom_p(Host))) of
        true -> nil;
        false -> tls_connect_impl(Host, Port, tls_client_cfg(Host, "", tls_system_ca_pem(), true), TimeoutMs)
    end.

%% Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
%% presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_insecure(string(), integer(), integer()) -> tlsconnection() | nil.
acr_tls_connect_insecure(Host, Port, TimeoutMs) ->
    tls_connect_impl(
        Host,
        Port,
        tlsclientcfg_with_insecure(tls_client_cfg(Host, "", "", nil), true),
        TimeoutMs
    ).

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

%% Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
%% and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
%% ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
%% default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
%% 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
%% 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
%% Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
% !caps: (!io !fs-ro)
% -spec acr_tls_connect_opts(string(), integer(), string(), #{atom() => string()}) -> tlsconnection() | nil.
acr_tls_connect_opts(Host, Port, Sni, Opts) ->
    CaArg = al_map_get_or(Opts, 'ca-pem', ""),
    Pin = al_map_get_or(Opts, pin, ""),
    AlpnS = al_map_get_or(Opts, alpn, ""),
    Suites = tls_client_suites(al_map_get_or(Opts, 'cipher-pref', "")),
    Groups = tls_groups_opt(al_map_get_or(Opts, groups, ""), tls_client_groups_default()),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 15000),
    VerifyOpt = al_map_get_or(Opts, 'insecure-skip-verify', "false"),
    Insecure = (VerifyOpt =:= "true"),
    Ident = tls_client_identity(Opts),
    IdName = case (not (Sni =:= "")) of
        true -> Sni;
        false -> case al_truthy(https_wire_atom_p(Host)) of
            true -> Host;
            false -> ""
        end
    end,
    case ((Suites =:= nil orelse Suites =:= []) orelse
        (Groups =:= nil orelse Groups =:= []) orelse
        (Ident =:= nil orelse Ident =:= []) orelse
        (Timeout < 0) orelse
        (not al_truthy(tls_alpn_csv_ok(AlpnS, 0))) orelse
        (not ((Pin =:= "") orelse (al_len(Pin) =:= 32))) orelse
        (not al_truthy(member(al_len(al_map_get_or(Opts, 'ephemeral-seed', "")), [0, 32]))) orelse
        (not (al_truthy(Insecure) orelse (VerifyOpt =:= "false"))) orelse
        ((CaArg =:= "") andalso (Pin =:= "") andalso (not al_truthy(Insecure))) orelse
        ((not (CaArg =:= "")) andalso (not al_truthy(https_wire_atom_p(IdName))))) of
        true -> nil;
        false ->
            Pem = case (CaArg =:= "") of
                true -> "";
                false -> x509_load_ca_argument(CaArg)
            end,
            HasId = (not (al_car(al_car(Ident)) =:= none)),
            TktRaw = al_map_get_or(Opts, 'session-ticket', ""),
            Cfg = make_tlsclientcfg(
                IdName,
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
                end,
                Groups,
                Insecure
            ),
            Scope = tls_client_ticket_scope(Host, Port, Cfg),
            Now = x509_now_seconds(),
            BaseNs = sys_time_ns(),
            BaseSec = case (Now > 0) of
                true -> Now;
                false -> 0
            end,
            Tkt = case ((BaseSec > 0) andalso
                (al_len(TktRaw) > 32) andalso
                al_truthy(bytes_ct_eq(al_sub(TktRaw, 0, 32), Scope))) of
                true -> tls_psk_decode_client_ticket(al_sub(TktRaw, 32, al_len(TktRaw)), BaseSec);
                false -> nil
            end,
            tls_connect_psk_impl(
                Host,
                Port,
                Cfg,
                Timeout,
                Tkt,
                Scope,
                BaseSec,
                BaseNs,
                al_map_get_or(Opts, 'ephemeral-seed', "")
            )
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
                    false -> case ((tls_mldsa_level(Kind) > 0) andalso (x509publickey_kind(Key) =:= Kind)) of
                        true -> tls_mldsa_verify(Kind, x509publickey_key(Key), Msg, Sig);
                        false -> nil
                    end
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
                                                        case al_truthy(x509certificate_san_present(Leaf)) of
                                                            true ->
                                                                case al_truthy(x509_endpoint_match(
                                                                    Hostname,
                                                                    x509certificate_san_dns_names(Leaf),
                                                                    x509certificate_san_ip_names(Leaf),
                                                                    "",
                                                                    true
                                                                )) of
                                                                    true ->
                                                                        x509pathres_ok(x509_validate_path_loop(Leaf, al_cdr(Chain), Roots, Now, 0, 0, nil, x509_max_sig_checks()));
                                                                    false -> nil
                                                                end;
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

%% Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
%% the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
%% the certificate's parameter set exactly.
% local
% -spec tls_verify_cv(string(), x509publickey(), string(), boolean(), integer()) -> boolean().
tls_verify_cv(Msg, CertPub, Transcript, Client, Cipher) ->
    case (al_len(Msg) < 8) of
        true -> nil;
        false ->
            Scheme = u16_be_at(Msg, 4),
            SigLen = u16_be_at(Msg, 6),
            case (not (al_len(Msg) =:= al_wrap((8 + SigLen)))) of
                true -> nil;
                false ->
                    Sig = al_sub(Msg, 8, al_wrap((8 + SigLen))),
                    Ctx = tls_cv_context(tls_th(Cipher, Transcript), Client),
                    Mk = tls_mldsa_scheme_kind(Scheme),
                    case (not (Mk =:= none)) of
                        true -> case (x509publickey_kind(CertPub) =:= Mk) of
                            true ->
                                tls_mldsa_verify(Mk, x509publickey_key(CertPub), Ctx, Sig);
                            false -> nil
                        end;
                        false -> case ((Scheme =:= 2055) andalso (x509publickey_kind(CertPub) =:= ed25519) andalso (SigLen =:= 64)) of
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
% -spec tls_client_flight(integer(), #{atom() => string()}, string(), tlsclientcfg(), integer(), integer(), word64(), string(), x509publickey(), integer(), string(), string(), string(), boolean(), string(), integer()) -> tlsconnection() | nil.
tls_client_flight(Fd, Hk, Tr, Cfg, Deadline, Expected, Seq, Buf, Pub, Cipher, Alpn, Creq, Peer, Resumed, Rbuf, Roff) ->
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
        AllowCcs,
        Rbuf,
        Roff
    ),
    case (Part =:= nil orelse Part =:= []) of
        true -> tls_abort(Fd);
        false ->
            Msg = al_at(Part, 0),
            Rest = al_at(Part, 1),
            Next = al_at(Part, 2),
            Nb = al_at(Part, 3),
            No = al_at(Part, 4),
            case (Expected =:= 8) of
                true -> Ext = tls_ext_at(Msg, 4),
                Sel = case (Ext =:= nil orelse Ext =:= []) of
                    true -> nil;
                    false -> tls_ee_alpn(Ext, tlsclientcfg_alpn(Cfg))
                end,
                case ((Sel =:= nil orelse Sel =:= []) orelse (al_truthy(Resumed) andalso (not (Sel =:= Alpn)))) of
                    true -> tls_abort(Fd);
                    false ->
                        tls_client_flight(
                            Fd,
                            Hk,
                            (Tr ++ Msg),
                            Cfg,
                            Deadline,
                            case al_truthy(Resumed) of
                                true -> 20;
                                false -> 1311
                            end,
                            Next,
                            Rest,
                            Pub,
                            Cipher,
                            Sel,
                            Creq,
                            Peer,
                            Resumed,
                            Nb,
                            No
                        )
                end;
                false -> case (al_at(Msg, 0) =:= 13) of
                    true -> Algs = tls_parse_cert_request(Msg),
                    case (Algs =:= nil orelse Algs =:= []) of
                        true -> tls_abort(Fd);
                        false ->
                            tls_client_flight(
                                Fd,
                                Hk,
                                (Tr ++ Msg),
                                Cfg,
                                Deadline,
                                11,
                                Next,
                                Rest,
                                Pub,
                                Cipher,
                                Alpn,
                                Algs,
                                Peer,
                                Resumed,
                                Nb,
                                No
                            )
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
                                    al_car(Ders),
                                    Resumed,
                                    Nb,
                                    No
                                )
                        end;
                        false -> case (Expected =:= 15) of
                            true -> case al_truthy(tls_verify_cv(Msg, Pub, Tr, nil, Cipher)) of
                                true ->
                                    tls_client_flight(
                                        Fd,
                                        Hk,
                                        (Tr ++ Msg),
                                        Cfg,
                                        Deadline,
                                        20,
                                        Next,
                                        Rest,
                                        Pub,
                                        Cipher,
                                        Alpn,
                                        Creq,
                                        Peer,
                                        Resumed,
                                        Nb,
                                        No
                                    );
                                false -> tls_abort(Fd)
                            end;
                            false -> case (Expected =:= 20) of
                                true -> case ((Rest =:= "") andalso
                                    al_truthy(tls_finished_ok(Msg, maps:get('s-hs', Hk, nil), tls_th(Cipher, Tr)))) of
                                    true -> tls_client_send_finished(Fd, Hk, Cfg, (Tr ++ Msg), Cipher, Alpn, Creq, Peer, Resumed, Nb, No);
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
% -spec tls_client_process_hs(integer(), #{atom() => string()}, string(), tlsclientcfg(), integer(), integer(), boolean(), string(), string(), string(), integer()) -> tlsconnection() | nil.
tls_client_process_hs(Fd, Hk, Tr, Cfg, Deadline, Cipher, Resumed, Peer, TicketAlpn, Rbuf, Roff) ->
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
        TicketAlpn,
        "",
        Peer,
        Resumed,
        Rbuf,
        Roff
    ).

%% Install application traffic keys and secrets in non-moving SecretSlots only after expected Finished is verified.
%% Live traffic keys (c-key, s-key) are cleared to "" on TLSConnection so zero GC copies of active AEAD keys persist.
% local
% -spec tls_app_connection(integer(), #{atom() => string()}, boolean(), integer(), string(), string(), boolean(), string(), string(), integer()) -> tlsconnection().
tls_app_connection(Fd, Ak, Client, Cipher, Alpn, Peer, Resumed, ResSecret, Rbuf, Roff) ->
    Cks = tls_slot_from_key(maps:get('c-key', Ak, nil)),
    Sks = tls_slot_from_key(maps:get('s-key', Ak, nil)),
    Css = secret_slot_from_bytes(maps:get('c-ap', Ak, nil)),
    Sss = secret_slot_from_bytes(maps:get('s-ap', Ak, nil)),
    make_tlsconnection(
        Fd,
        Client,
        "",
        maps:get('c-iv', Ak, nil),
        "",
        maps:get('s-iv', Ak, nil),
        tls_seq_zero(),
        tls_seq_zero(),
        maps:get('c-ap', Ak, nil),
        maps:get('s-ap', Ak, nil),
        make_tlsconnmeta(
            nil,
            Cipher,
            Alpn,
            Peer,
            Rbuf,
            Roff,
            0,
            0,
            Resumed,
            ResSecret,
            "",
            "",
            0,
            0,
            Cks,
            Sks,
            Css,
            Sss
        )
    ).

%% Send the client's second flight, then install application keys derived from the transcript through
%% server Finished (tr) and resumption_master_secret through client Finished.
% local
% !caps: (!io !fs-ro)
% -spec tls_client_send_finished(integer(), #{atom() => string()}, tlsclientcfg(), string(), integer(), string(), string(), string(), boolean(), string(), integer()) -> tlsconnection() | nil.
tls_client_send_finished(Fd, Hk, Cfg, Tr, Cipher, Alpn, Creq, Peer, Resumed, Rbuf, Roff) ->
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
    Tr2 = case al_truthy(Asked) of
        true -> (Tr ++ CertMsg);
        false -> Tr
    end,
    TrHash = tls_th(Cipher, Tr),
    Cv = case al_truthy(UseCert) of
        true -> tls_build_cv(tlsclientcfg_key(Cfg), Kind, tls_th(Cipher, Tr2), true, sys_random_bytes(32));
        false -> ""
    end,
    case (Cv =:= nil orelse Cv =:= []) of
        true -> tls_abort(Fd);
        false ->
            Ck = maps:get('c-key', Hk, nil),
            Civ = maps:get('c-iv', Hk, nil),
            FinTr = case al_truthy(UseCert) of
                true -> (Tr2 ++ Cv);
                false -> Tr2
            end,
            FinHash = case al_truthy(Asked) of
                true -> tls_th(Cipher, FinTr);
                false -> TrHash
            end,
            Fin = tls_build_finished(maps:get('c-hs', Hk, nil), FinHash),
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
                    Hs = maps:get('hs-secret', Hk, nil),
                    Ak = tls13_derive_app_secrets(Hs, TrHash, Cipher),
                    Rms = tls_psk_resumption_master(Hs, tls_th(Cipher, (FinTr ++ Fin))),
                    tls_app_connection(Fd, Ak, true, Cipher, Alpn, Peer, Resumed, Rms, Rbuf, Roff)
            end
    end.

%% Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
% local
% -spec tls_server_cfg(string(), string()) -> tlsservercfg().
tls_server_cfg(CertDer, Seed) ->
    make_tlsservercfg(
        tls_build_cert([CertDer]),
        Seed,
        ed25519,
        nil,
        nil,
        nil,
        0,
        tls_server_groups_default(),
        "",
        0,
        "",
        tls_ee_cache(nil)
    ).

%% Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519.
% local
% -spec tls_server_groups_default() -> list(integer()).
tls_server_groups_default() ->
    [tls_group_hybrid(), tls_group_x25519()].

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

%% Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
%% scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
%% 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
%% only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
%% CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
%% clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
%% order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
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
%% client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
%% for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
% !caps: (!io !fs-ro)
% -spec acr_tls_server_cfg_opts(string(), string(), #{atom() => string()}) -> tlsservercfg() | nil.
acr_tls_server_cfg_opts(CertDer, Key, Opts) ->
    Kind = tls_key_kind_opt(al_map_get_or(Opts, 'key-kind', "ed25519")),
    AlpnS = al_map_get_or(Opts, alpn, ""),
    CaArg = al_map_get_or(Opts, 'client-ca-pem', ""),
    Roots = case (CaArg =:= "") of
        true -> nil;
        false -> x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(CaArg)), nil)
    end,
    Required = tls_opt_flag(Opts, 'require-client-cert'),
    Pref = tls_server_suite(al_map_get_or(Opts, 'cipher-pref', "")),
    Groups = tls_groups_opt(al_map_get_or(Opts, groups, ""), tls_server_groups_default()),
    Timeout = tls_opt_ms(Opts, 'timeout-ms', 10000),
    TkRaw = al_map_get_or(Opts, 'ticket-key', ""),
    TkOn = case (not (TkRaw =:= "")) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            tls_opt_flag(Opts, 'session-tickets')
    end,
    Tlife = tls_opt_ms(Opts, 'ticket-lifetime', 3600),
    case ((Kind =:= none) orelse
        (not (al_len(Key) =:= 32)) orelse
        ((Kind =:= p256) andalso (not al_truthy(p256_scalar_ok(Key)))) orelse
        (CertDer =:= "") orelse
        (not al_truthy(tls_alpn_csv_ok(AlpnS, 0))) orelse
        (Pref < 0) orelse
        (Timeout < 0) orelse
        (Groups =:= nil orelse Groups =:= []) orelse
        ((not (CaArg =:= "")) andalso (Roots =:= nil orelse Roots =:= [])) orelse
        (al_truthy(Required) andalso (Roots =:= nil orelse Roots =:= [])) orelse
        (al_truthy(TkOn) andalso ((Tlife =< 0) orelse (Tlife > 604800)))) of
        true -> nil;
        false ->
            Tkey = case ((not al_truthy(TkOn)) orelse (not (Roots =:= nil orelse Roots =:= []))) of
                true -> "";
                false -> case (not (TkRaw =:= "")) of
                    true -> hmac_sha256(
                        tls_psk_ticket_key_32(TkRaw),
                        ("alien-tls13-server-scope-v2" ++ bytes_u32_be(Tlife) ++ CertDer)
                    );
                    false -> sys_random_bytes(32)
                end
            end,
            AlpnList = tls_alpn_csv(AlpnS, 0, nil),
            make_tlsservercfg(
                tls_build_cert([CertDer]),
                case (Kind =:= ed25519) of
                    true -> (Key ++ ed25519_pubkey(Key));
                    false -> Key
                end,
                Kind,
                AlpnList,
                Roots,
                Required,
                Pref,
                Groups,
                Tkey,
                Tlife,
                case (Roots =:= nil orelse Roots =:= []) of
                    true -> "";
                    false -> tls_build_cert_request()
                end,
                tls_ee_cache(AlpnList)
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
%% A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
%% With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
%% On failure the socket is closed and nil returned.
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

%% Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
%% enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hs(integer(), tlsservercfg(), integer()) -> tlsconnection() | nil.
tls_server_hs(Fd, Cfg, Deadline) ->
    Rec = tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 1, nil, "", 0),
    case ((Rec =:= nil orelse Rec =:= []) orelse
        (not (al_at(Rec, 1) =:= "")) orelse
        (al_len(tlsservercfg_cert_msg(Cfg)) > 262144) orelse
        (not al_truthy(tls_server_key_ok(Cfg)))) of
        true -> tls_abort(Fd);
        false ->
            Ch = al_at(Rec, 0),
            Nb = al_at(Rec, 3),
            No = al_at(Rec, 4),
            Hello = tls_parse_client_hello(Ch),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false ->
                    Cipher = tls_server_pick(Hello, Cfg),
                    Kx = tls_group_with_share(Hello, tlsservercfg_groups(Cfg)),
                    Retry = case (Kx =:= nil orelse Kx =:= []) of
                        true -> tls_group_supported(Hello, tlsservercfg_groups(Cfg));
                        false -> nil
                    end,
                    Rgroup = case (Retry =:= nil orelse Retry =:= []) of
                        true -> 0;
                        false -> al_car(Retry)
                    end,
                    case ((Cipher =:= 0) orelse ((Kx =:= nil orelse Kx =:= []) andalso (Rgroup =:= 0))) of
                        true -> tls_abort(Fd);
                        false -> case (Kx =:= nil orelse Kx =:= []) of
                            true -> tls_server_retry(Fd, Cfg, Deadline, Ch, Hello, Cipher, Rgroup, Nb, No);
                            false -> tls_server_hello(Fd, Cfg, Deadline, "", Ch, Hello, Cipher, nil, Kx, Nb, No)
                        end
                    end
            end
    end.

%% Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_retry(integer(), tlsservercfg(), integer(), string(), tlshello(), integer(), integer(), string(), integer()) -> tlsconnection() | nil.
tls_server_retry(Fd, Cfg, Deadline, Ch1, Hello1, Cipher, Group, Rbuf, Roff) ->
    Sid = al_at(Hello1, 1),
    Hrr = tls_build_hrr(Sid, Cipher, Group),
    Sent = tls_write_server_plain(Fd, Deadline, Hrr, (not (Sid =:= ""))),
    Rec = case al_truthy(Sent) of
        true -> tls_read_hs(Fd, Deadline, "", "", tls_seq_zero(), "", 1, true, Rbuf, Roff);
        false -> nil
    end,
    case ((Rec =:= nil orelse Rec =:= []) orelse (not (al_at(Rec, 1) =:= ""))) of
        true -> tls_abort(Fd);
        false ->
            Ch2 = al_at(Rec, 0),
            Hello = tls_parse_client_hello(Ch2),
            case (Hello =:= nil orelse Hello =:= []) of
                true -> tls_abort(Fd);
                false -> case ((tls_hello_share(Hello, Group) =:= "") orelse
                    (not (al_at(Hello, 1) =:= Sid)) orelse
                    (tls_server_pick(Hello, Cfg) =:= 0) orelse
                    (not al_truthy(i64_member(Cipher, al_at(Hello, 2))))) of
                    true -> tls_abort(Fd);
                    false -> tls_server_hello(
                        Fd,
                        Cfg,
                        Deadline,
                        (bytes_byte(254) ++ bytes_u24_be(tls_cipher_hash_len(Cipher)) ++ tls_th(Cipher, Ch1) ++ Hrr),
                        Ch2,
                        Hello,
                        Cipher,
                        true,
                        al_cons(Group, tls_hello_share(Hello, Group)),
                        al_at(Rec, 3),
                        al_at(Rec, 4)
                    )
                end
            end
    end.

%% Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share.
% local
% -spec tls_server_kex({integer(), string()}, string(), string()) -> {string(), string()} | nil.
tls_server_kex(Kx, Priv, KemRnd) ->
    case (al_car(Kx) =:= tls_group_hybrid()) of
        true -> tls_kem_server_encaps(al_cdr(Kx), al_sub(KemRnd, 0, 32), Priv);
        false ->
            Shared = tls_shared_secret(Priv, al_cdr(Kx)),
            case (Shared =:= nil orelse Shared =:= []) of
                true -> nil;
                false -> al_cons(x25519_base(Priv), Shared)
            end
    end.

%% Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder.
% local
% !caps: !io
% -spec tls_server_try_psk(tlsservercfg(), string(), string(), integer(), string()) -> a__p().
tls_server_try_psk(Cfg, HrrPfx, Ch, Cipher, Alpn) ->
    Result_1 = begin
        Tkey = tlsservercfg_ticket_key(Cfg),
        case (Tkey =:= "") of
            true -> nil;
            false ->
                Info = tls_ch_psk_info(Ch),
                case ((not al_truthy(al_car(Info))) orelse (al_cdr(Info) =:= "")) of
                    true -> nil;
                    false ->
                        ChPsk = tls_psk_parse_ch_ext(Ch, al_cdr(Info)),
                        case (ChPsk =:= nil orelse ChPsk =:= []) of
                            true -> nil;
                            false ->
                                tls_psk_select_identity(
                                    ChPsk,
                                    Ch,
                                    HrrPfx,
                                    Tkey,
                                    Cipher,
                                    Alpn,
                                    tlsservercfg_require_client(Cfg),
                                    x509_now_seconds()
                                )
                        end
                end
        end
    end,
    al_assert(al_truthy(pair(i64, tlsserverticket)), "ensures"),
    Result_1.

%% Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
%% Certificate and other static messages are cached in the profile. Nil when signing fails.
% local
% !caps: !fs-ro
% -spec tls_server_auth_transcript(tlsservercfg(), string(), integer(), string(), boolean()) -> string() | nil.
tls_server_auth_transcript(Cfg, Tr, Cipher, Alpn, Resumed) ->
    Ee = tls_ee_cache_get(tlsservercfg_ee_cache(Cfg), Alpn),
    case al_truthy(Resumed) of
        true -> (Tr ++ Ee);
        false ->
            Tr1 = (Tr ++ Ee ++ tlsservercfg_cert_request_msg(Cfg) ++ tlsservercfg_cert_msg(Cfg)),
            Cv = tls_build_cv(
                tlsservercfg_key(Cfg),
                tlsservercfg_key_kind(Cfg),
                tls_th(Cipher, Tr1),
                nil,
                sys_random_bytes(32)
            ),
            case (Cv =:= nil orelse Cv =:= []) of
                true -> nil;
                false -> (Tr1 ++ Cv)
            end
    end.

%% Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
%% On full handshakes, write ServerHello before signing so client key exchange overlaps server signing;
%% on PSK resumptions (no signing), coalesce ServerHello + EncryptedExtensions + Finished into one socket write.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_hello(integer(), tlsservercfg(), integer(), string(), string(), tlshello(), integer(), boolean(), {integer(), string()}, string(), integer()) -> tlsconnection() | nil.
tls_server_hello(Fd, Cfg, Deadline, HrrPfx, Ch, Hello, Cipher, CcsSent, Kx, Rbuf, Roff) ->
    Rnd = tls_rand_set("", (al_car(Kx) =:= tls_group_hybrid())),
    Ks = tls_server_kex(Kx, al_at(Rnd, 0), al_at(Rnd, 2)),
    Sid = al_at(Hello, 1),
    case (Ks =:= nil orelse Ks =:= []) of
        true -> tls_abort(Fd);
        false ->
            Alpn = tls_alpn_select(tlsservercfg_alpn(Cfg), al_at(Hello, 3)),
            PskSel = tls_server_try_psk(Cfg, HrrPfx, Ch, Cipher, Alpn),
            PskIdx = case (PskSel =:= nil orelse PskSel =:= []) of
                true -> -1;
                false -> al_car(PskSel)
            end,
            case ((not (PskSel =:= nil orelse PskSel =:= [])) andalso (PskIdx < 0)) of
                true -> tls_abort(Fd);
                false ->
                    Sh = tls_build_server_hello_psk(al_at(Rnd, 1), al_car(Kx), al_car(Ks), Sid, Cipher, PskIdx),
                    ShWire = tls_frame_server_plain(Sh, ((not al_truthy(CcsSent)) andalso (not (Sid =:= "")))),
                    case (ShWire =:= nil orelse ShWire =:= []) of
                        true -> tls_abort(Fd);
                        false -> case (not (PskSel =:= nil orelse PskSel =:= [])) of
                            true -> tls_server_encrypted_flight(
                                Fd,
                                Cfg,
                                Deadline,
                                (HrrPfx ++ Ch ++ Sh),
                                al_cdr(Ks),
                                Cipher,
                                Alpn,
                                PskSel,
                                ShWire,
                                Rbuf,
                                Roff
                            );
                            false -> case (not al_truthy(tls_write_server_flight(Fd, Deadline, ShWire))) of
                                true -> tls_abort(Fd);
                                false -> tls_server_encrypted_flight(
                                    Fd,
                                    Cfg,
                                    Deadline,
                                    (HrrPfx ++ Ch ++ Sh),
                                    al_cdr(Ks),
                                    Cipher,
                                    Alpn,
                                    nil,
                                    "",
                                    Rbuf,
                                    Roff
                                )
                            end
                        end
                    end
            end
    end.

%% Seal the full or resumed flight before writing (coalescing sh-pfx on PSK resumption), then read the peer's flight.
%% Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_encrypted_flight(integer(), tlsservercfg(), integer(), string(), string(), integer(), string(), {integer(), tlsserverticket()} | nil, string(), string(), integer()) -> tlsconnection() | nil.
tls_server_encrypted_flight(Fd, Cfg, Deadline, Tr, Shared, Cipher, Alpn, PskSel, ShPfx, Rbuf, Roff) ->
    Psk = case (PskSel =:= nil orelse PskSel =:= []) of
        true -> "";
        false -> tlsserverticket_psk(al_cdr(PskSel))
    end,
    Hk = tls_psk_derive_hs_secrets(Psk, Shared, tls_th(Cipher, Tr), Cipher),
    Auth = tls_server_auth_transcript(Cfg, Tr, Cipher, Alpn, (not (PskSel =:= nil orelse PskSel =:= []))),
    case (Auth =:= nil orelse Auth =:= []) of
        true -> tls_abort(Fd);
        false ->
            TrFin = (Auth ++ tls_build_finished(maps:get('s-hs', Hk, nil), tls_th(Cipher, Auth))),
            Wire0 = tls_seal_server_flight(Hk, TrFin, al_len(Tr)),
            Wire = case (Wire0 =:= nil orelse Wire0 =:= []) of
                true -> nil;
                false -> case (al_len(ShPfx) =:= 0) of
                    true -> Wire0;
                    false -> (ShPfx ++ Wire0)
                end
            end,
            case ((Wire =:= nil orelse Wire =:= []) orelse
                (not al_truthy(tls_write_server_flight(Fd, Deadline, Wire)))) of
                true -> tls_abort(Fd);
                false -> case (PskSel =:= nil orelse PskSel =:= []) of
                    true -> tls_server_read_fin(Fd, Cfg, Hk, TrFin, Deadline, Cipher, Alpn, Rbuf, Roff);
                    false -> tls_server_client_fin(
                        Fd,
                        Cfg,
                        Hk,
                        TrFin,
                        TrFin,
                        Deadline,
                        tls_seq_zero(),
                        "",
                        true,
                        Cipher,
                        Alpn,
                        tlsserverticket_peer_cert(al_cdr(PskSel)),
                        true,
                        Rbuf,
                        Roff
                    )
                end
            end
    end.

%% Read the client's second flight. Without client authentication only Finished is expected; otherwise
%% Certificate comes first, and an empty one is accepted only when a client certificate is optional.
%% tr runs through server Finished and keys the application secrets.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_read_fin(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), integer(), string(), string(), integer()) -> tlsconnection() | nil.
tls_server_read_fin(Fd, Cfg, Hk, Tr, Deadline, Cipher, Alpn, Rbuf, Roff) ->
    case al_null(tlsservercfg_client_roots(Cfg)) of
        true ->
            tls_server_client_fin(
                Fd,
                Cfg,
                Hk,
                Tr,
                Tr,
                Deadline,
                tls_seq_zero(),
                "",
                true,
                Cipher,
                Alpn,
                "",
                nil,
                Rbuf,
                Roff
            );
        false ->
            Cm = tls_read_hs(
                Fd,
                Deadline,
                maps:get('c-key', Hk, nil),
                maps:get('c-iv', Hk, nil),
                tls_seq_zero(),
                "",
                11,
                true,
                Rbuf,
                Roff
            ),
            case (Cm =:= nil orelse Cm =:= []) of
                true -> tls_abort(Fd);
                false -> case al_truthy(tls_empty_cert_msg(al_at(Cm, 0))) of
                    true -> case al_truthy(tlsservercfg_require_client(Cfg)) of
                        true -> tls_abort(Fd);
                        false ->
                            tls_server_client_fin(
                                Fd,
                                Cfg,
                                Hk,
                                Tr,
                                (Tr ++ al_at(Cm, 0)),
                                Deadline,
                                al_at(Cm, 2),
                                al_at(Cm, 1),
                                nil,
                                Cipher,
                                Alpn,
                                "",
                                nil,
                                al_at(Cm, 3),
                                al_at(Cm, 4)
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
% -spec tls_server_client_cert(integer(), tlsservercfg(), #{atom() => string()}, string(), integer(), tlsbufhs(), integer(), string()) -> tlsconnection() | nil.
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
                nil,
                al_at(Cm, 3),
                al_at(Cm, 4)
            ),
            case ((Cv =:= nil orelse Cv =:= []) orelse
                (not al_truthy(tls_verify_cv(al_at(Cv, 0), x509certificate_public_key(al_car(Chain)), Tr2, true, Cipher)))) of
                true -> tls_abort(Fd);
                false ->
                    tls_server_client_fin(
                        Fd,
                        Cfg,
                        Hk,
                        Tr,
                        (Tr2 ++ al_at(Cv, 0)),
                        Deadline,
                        al_at(Cv, 2),
                        al_at(Cv, 1),
                        nil,
                        Cipher,
                        Alpn,
                        al_car(Ders),
                        nil,
                        al_at(Cv, 3),
                        al_at(Cv, 4)
                    )
            end
    end.

%% Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_emit_ticket(tlsconnection(), tlsservercfg(), string(), integer(), string(), string()) -> tlsconnection() | nil.
tls_server_emit_ticket(Conn, Cfg, Rms, Cipher, Alpn, Peer) ->
    Tkey = tlsservercfg_ticket_key(Cfg),
    case (Tkey =:= "") of
        true -> Conn;
        false ->
            Rnd = sys_random_bytes(24),
            Tnonce = al_sub(Rnd, 0, 8),
            AgeAdd = bytes_u32be_at(Rnd, 8),
            Nonce12 = al_sub(Rnd, 12, 24),
            Life = tlsservercfg_ticket_lifetime(Cfg),
            Psk = tls_psk_from_nonce(Rms, Tnonce),
            Stkt = make_tlsserverticket(Cipher, x509_now_seconds(), Life, AgeAdd, Psk, Alpn, Peer),
            Blob = tls_psk_seal_server_ticket(Tkey, Nonce12, Stkt),
            Nst = tls_psk_build_nst(Life, AgeAdd, Tnonce, Blob),
            Rec = tls_seal_tx(Conn, 22, Nst),
            Ok = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> acr_tcp_write(tlsconnection_fd(Conn), Rec, 10000)
            end,
            case (Ok =:= nil orelse Ok =:= []) of
                true -> tls_abort_conn_bang(Conn);
                false -> tls_update_seq(Conn, nil, tls_seq_next(tlsconnection_s_seq(Conn)))
            end
    end.

%% Verify the reassembled client Finished over ftr (the transcript through the client's last message),
%% then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
% local
% !caps: (!io !fs-ro)
% -spec tls_server_client_fin(integer(), tlsservercfg(), #{atom() => string()}, string(), string(), integer(), word64(), string(), boolean(), integer(), string(), string(), boolean(), string(), integer()) -> tlsconnection() | nil.
tls_server_client_fin(Fd, Cfg, Hk, Tr, Ftr, Deadline, Seq, Buf, AllowCcs, Cipher, Alpn, Peer, Resumed, Rbuf, Roff) ->
    Fin = tls_read_hs(
        Fd,
        Deadline,
        maps:get('c-key', Hk, nil),
        maps:get('c-iv', Hk, nil),
        Seq,
        Buf,
        20,
        AllowCcs,
        Rbuf,
        Roff
    ),
    case ((Fin =:= nil orelse Fin =:= []) orelse (not (al_at(Fin, 1) =:= ""))) of
        true -> tls_abort(Fd);
        false ->
            FinHash = tls_th(Cipher, Ftr),
            case (not al_truthy(tls_finished_ok(al_at(Fin, 0), maps:get('c-hs', Hk, nil), FinHash))) of
                true -> tls_abort(Fd);
                false ->
                    Hs = maps:get('hs-secret', Hk, nil),
                    AppHash = case (Tr =:= Ftr) of
                        true -> FinHash;
                        false -> tls_th(Cipher, Tr)
                    end,
                    Ak = tls13_derive_app_secrets(Hs, AppHash, Cipher),
                    Rms = tls_psk_resumption_master(Hs, tls_th(Cipher, (Ftr ++ al_at(Fin, 0)))),
                    Conn = tls_app_connection(Fd, Ak, nil, Cipher, Alpn, Peer, Resumed, Rms, al_at(Fin, 3), al_at(Fin, 4)),
                    tls_server_emit_ticket(Conn, Cfg, Rms, Cipher, Alpn, Peer)
            end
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

%% RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
%% restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
%% When live SecretSlots are installed, derives next secret/key/IV SecretSlot -> SecretSlot and wipes old slots.
% local
% -spec tls_rotate(tlsconnection(), boolean(), boolean()) -> tlsconnection().
tls_rotate(C, ClientDir, Owed) ->
    M = tlsconnection_meta(C),
    Ks = case al_truthy(ClientDir) of
        true -> tlsconnmeta_c_key_slot(M);
        false -> tlsconnmeta_s_key_slot(M)
    end,
    Ss = case al_truthy(ClientDir) of
        true -> tlsconnmeta_c_sec_slot(M);
        false -> tlsconnmeta_s_sec_slot(M)
    end,
    case (Ss > 0) of
        true ->
            Nx = tls_slot_next_traffic(tlsconnmeta_cipher(M), Ss, Ks),
            M1 = tlsconnmeta_with_update_owed(M, Owed),
            M2 = case al_truthy(ClientDir) of
                true -> tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(M1, al_at(Nx, 1)), al_at(Nx, 0));
                false -> tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(M1, al_at(Nx, 1)), al_at(Nx, 0))
            end,
            make_tlsconnection(
                tlsconnection_fd(C),
                tlsconnection_client(C),
                case al_truthy(ClientDir) of
                    true -> "";
                    false -> tlsconnection_c_key(C)
                end,
                case al_truthy(ClientDir) of
                    true -> al_at(Nx, 2);
                    false -> tlsconnection_c_iv(C)
                end,
                case al_truthy(ClientDir) of
                    true -> tlsconnection_s_key(C);
                    false -> ""
                end,
                case al_truthy(ClientDir) of
                    true -> tlsconnection_s_iv(C);
                    false -> al_at(Nx, 2)
                end,
                case al_truthy(ClientDir) of
                    true -> tls_seq_zero();
                    false -> tlsconnection_c_seq(C)
                end,
                case al_truthy(ClientDir) of
                    true -> tlsconnection_s_seq(C);
                    false -> tls_seq_zero()
                end,
                case al_truthy(ClientDir) of
                    true -> "";
                    false -> tlsconnection_c_secret(C)
                end,
                case al_truthy(ClientDir) of
                    true -> tlsconnection_s_secret(C);
                    false -> ""
                end,
                M2
            );
        false ->
            Nx_1 = tls_next_traffic(
                case al_truthy(ClientDir) of
                    true -> tlsconnection_c_secret(C);
                    false -> tlsconnection_s_secret(C)
                end,
                case al_truthy(ClientDir) of
                    true -> tlsconnection_c_key(C);
                    false -> tlsconnection_s_key(C)
                end
            ),
            tls_set_dir(C, ClientDir, al_at(Nx_1, 0), al_at(Nx_1, 1), al_at(Nx_1, 2), tls_seq_zero(), Owed)
    end.

%% This endpoint's write sequence (the client direction for a client).
% local
% -spec tls_write_seq(tlsconnection()) -> word64().
tls_write_seq(C) ->
    case al_truthy(tlsconnection_client(C)) of
        true -> tlsconnection_c_seq(C);
        false -> tlsconnection_s_seq(C)
    end.

%% Spend the complete original state before any key use, or the matching direction after duplex handoff.
%% No consumed epoch is rolled back, even if the operation does not return to its caller.
% local
% !caps: !io
% -spec tls_claim(tlsconnection(), integer(), boolean()) -> tlsconnection() | nil.
tls_claim(C, Dir, Retire) ->
    M = tlsconnection_meta(C),
    E = tlsconnmeta_epoch(M),
    Lane = tlsconnmeta_lane(M),
    Next = case (al_truthy(Retire) orelse (E =:= 1152921504606846975) orelse (E =:= -1152921504606846976)) of
        true -> -1;
        false -> case (Lane =:= 1) of
            true -> al_wrap((E - 1));
            false -> al_wrap((E + 1))
        end
    end,
    case (((not (Lane =:= 0)) andalso (not (Lane =:= Dir))) orelse
        (not al_truthy(acr_tcp_owner_cas(tlsconnection_fd(C), Lane, E, Next)))) of
        true -> nil;
        false -> case ((not al_truthy(Retire)) andalso (Next =:= -1)) of
            true -> tls_abort_conn_bang(C);
            false -> tlsconnection_with_meta(C, tlsconnmeta_with_epoch(M, Next))
        end
    end.

%% Effective key-length tag for record budget checks (16 AES-128, 33 AES-256, 32 ChaCha20).
% local
% -spec tls_dir_klen(tlsconnection(), boolean()) -> integer().
tls_dir_klen(C, ClientDir) ->
    M = tlsconnection_meta(C),
    Sl = case al_truthy(ClientDir) of
        true -> tlsconnmeta_c_key_slot(M);
        false -> tlsconnmeta_s_key_slot(M)
    end,
    case (Sl > 0) of
        true -> tls_slot_klen_tag(tlsconnmeta_cipher(M));
        false ->
            al_len(case al_truthy(ClientDir) of
    true -> tlsconnection_c_key(C);
    false -> tlsconnection_s_key(C)
end)
    end.

%% Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted).
% local
% -spec tls_seal_tx(tlsconnection(), integer(), string()) -> string() | nil.
tls_seal_tx(C, Ct, Body) ->
    Client = tlsconnection_client(C),
    M = tlsconnection_meta(C),
    Sl = case al_truthy(Client) of
        true -> tlsconnmeta_c_key_slot(M);
        false -> tlsconnmeta_s_key_slot(M)
    end,
    Seq = tls_write_seq(C),
    Iv = case al_truthy(Client) of
        true -> tlsconnection_c_iv(C);
        false -> tlsconnection_s_iv(C)
    end,
    case (tls_seq_count(Seq) >= tls_record_limit(tls_dir_klen(C, Client), nil)) of
        true -> nil;
        false -> case (Sl > 0) of
            true -> tls_seal_slot(tlsconnmeta_cipher(M), Sl, Iv, Seq, Ct, Body);
            false -> tls_seal(
                case al_truthy(Client) of
                    true -> tlsconnection_c_key(C);
                    false -> tlsconnection_s_key(C)
                end,
                Iv,
                Seq,
                Ct,
                Body
            )
        end
    end.

%% True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget.
% local
% -spec tls_tx_at_limit(tlsconnection()) -> boolean().
tls_tx_at_limit(C) ->
    (tls_seq_count(tls_write_seq(C)) >= al_wrap((tls_record_limit(tls_dir_klen(C, tlsconnection_client(C)), nil) - 1))).

%% Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
%% returning (next state . sealed record); sending it settles any owed update.
% local
% -spec tls_seal_ku(tlsconnection(), boolean()) -> {tlsconnection(), string()} | nil.
tls_seal_ku(C, Request) ->
    Rec = tls_seal_tx(
        C,
        22,
        (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(
            case al_truthy(Request) of
                true -> 1;
                false -> 0
            end
        ))
    ),
    case (Rec =:= nil orelse Rec =:= []) of
        true -> nil;
        false -> al_cons(tls_rotate(C, tlsconnection_client(C), nil), Rec)
    end.

%% Flush the already sealed pending batch before deadline (absolute monotonic ns, or < 0 for the default
%% 10 s per-batch budget). ACR resumes short sends from the exact offset in this string; nil means the
%% offset is no longer available to TLS and this batch must never be retried.
% local
% !caps: !io
% -spec tls_flush(tlsconnection(), list(string()), integer()) -> boolean().
tls_flush(C, Acc, Deadline) ->
    case (Acc =:= nil orelse Acc =:= []) of
        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
        _ ->
            begin
                Left = tls_ms_left(Deadline),
                case (not (Left =:= 0)) of
                    true ->
                        begin
                            Pending = case al_null(al_cdr(Acc)) of
                                true -> al_car(Acc);
                                false -> bytes_concat(lists:reverse(Acc))
                            end,
                            (acr_tcp_write_opt(
    tlsconnection_fd(C),
    Pending,
    case (Left < 0) of
        true -> 10000;
        false -> Left
    end
) =:= al_len(Pending))
                        end;
                    false -> nil
                end
            end
    end.

%% Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
%% most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
%% exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
% local
% -spec tls_seal_batch(tlsconnection(), string(), integer(), list(string()), integer()) -> {tlsconnection(), integer(), list(string())} | nil.
tls_seal_batch(C, Data, Off, Acc, N) ->
    case (N >= 4) of
        true -> al_vec([C, Off, Acc]);
        false -> case (al_truthy(tls_update_owed(C)) orelse
            ((Off < al_len(Data)) andalso al_truthy(tls_tx_at_limit(C)))) of
            true -> Ku = tls_seal_ku(C, nil),
            case (Ku =:= nil orelse Ku =:= []) of
                true -> nil;
                false -> tls_seal_batch(al_car(Ku), Data, Off, al_cons(al_cdr(Ku), Acc), al_wrap((N + 1)))
            end;
            false -> case (Off < al_len(Data)) of
                true -> End = tls_chunk_end(Data, Off),
                Rec = tls_seal_tx(C, 23, al_sub(Data, Off, End)),
                case (Rec =:= nil orelse Rec =:= []) of
                    true -> nil;
                    false ->
                        tls_seal_batch(
                            tls_update_seq(C, tlsconnection_client(C), tls_seq_next(tls_write_seq(C))),
                            Data,
                            End,
                            al_cons(Rec, Acc),
                            al_wrap((N + 1))
                        )
                end;
                false -> al_vec([C, Off, Acc])
            end
        end
    end.

%% Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
%% these sequence numbers; a failed write is terminal (wiping all slots on c and any rotated successor before closing).
% local
% !caps: !io
% -spec tls_write_loop(tlsconnection(), string(), integer(), integer()) -> tlsconnection() | nil.
tls_write_loop(C, Data, Off, Deadline) ->
    B = tls_seal_batch(C, Data, Off, nil, 0),
    case (B =:= nil orelse B =:= []) of
        true -> tls_abort_conn_bang(C);
        false -> case (not al_truthy(tls_flush(C, al_at(B, 2), Deadline))) of
            true -> tls_wipe_conn_slots_bang(al_at(B, 0)),
            tls_abort_conn_bang(C);
            false -> case (al_at(B, 1) >= al_len(Data)) of
                true -> al_at(B, 0);
                false -> tls_write_loop(al_at(B, 0), Data, al_at(B, 1), Deadline)
            end
        end
    end.

%% Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
%% record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
%% handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
% !caps: !io
% -spec acr_tls_write(tlsconnection(), string()) -> tlsconnection() | nil.
acr_tls_write(Conn, Data) ->
    C = tls_claim(Conn, 1, nil),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false -> tls_write_loop(C, Data, 0, -1)
    end.

%% Write application data bounded by one absolute monotonic deadline (sys-time-ns / acr-monotonic-ns); a
%% deadline <= 0 or already reached fails closed instead of waiting indefinitely. Use only the returned state:
%% nil for a stale or handed-off state leaves the socket alone, otherwise nil is terminal and closes the socket.
% !caps: !io
% -spec acr_tls_write_deadline(tlsconnection(), string(), integer()) -> tlsconnection() | nil.
acr_tls_write_deadline(Conn, Data, DeadlineNs) ->
    C = tls_claim(Conn, 1, nil),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false -> case ((DeadlineNs =< 0) orelse (tls_ms_left(DeadlineNs) =:= 0)) of
            true -> tls_abort_conn_bang(C);
            false -> tls_write_loop(C, Data, 0, DeadlineNs)
        end
    end.

%% Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
%% Use only the returned state; nil as for acr-tls-write.
% !caps: !io
% -spec acr_tls_key_update(tlsconnection(), boolean()) -> tlsconnection() | nil.
acr_tls_key_update(Conn, RequestPeer) ->
    C = tls_claim(Conn, 1, nil),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            Ku = tls_seal_ku(C, RequestPeer),
            case (Ku =:= nil orelse Ku =:= []) of
                true -> tls_abort_conn_bang(C);
                false -> case al_truthy(tls_flush(C, [al_cdr(Ku)], -1)) of
                    true -> al_car(Ku);
                    false -> tls_wipe_conn_slots_bang(al_car(Ku)),
                    tls_abort_conn_bang(C)
                end
            end
    end.

%% Atomically retire both directions of the original socket owner. A stale handoff has no side effects.
% !caps: !io
% -spec acr_tls_handoff(tlsconnection()) -> tlsconnection() | nil.
acr_tls_handoff(Conn) ->
    tls_claim(Conn, 0, true).

%% Consume the original state and create write-only and read-only owners for the WSS actor pair.
%% One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
%% Each lane receives strictly its own direction's SecretSlots (zeroing the peer lane's slots) so wipes never race.
% !caps: !io
% -spec acr_tls_handoff_duplex(tlsconnection()) -> {tlsconnection(), tlsconnection()} | nil.
acr_tls_handoff_duplex(Conn) ->
    M = tlsconnection_meta(Conn),
    case ((tlsconnmeta_lane(M) =:= 0) andalso
        al_truthy(acr_tcp_owner_cas(tlsconnection_fd(Conn), 0, tlsconnmeta_epoch(M), -2))) of
        true ->
            Cli = tlsconnection_client(Conn),
            MTx0 = case al_truthy(Cli) of
                true -> tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(M, 0), 0);
                false -> tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(M, 0), 0)
            end,
            MRx0 = case al_truthy(Cli) of
                true -> tlsconnmeta_with_c_sec_slot(tlsconnmeta_with_c_key_slot(M, 0), 0);
                false -> tlsconnmeta_with_s_sec_slot(tlsconnmeta_with_s_key_slot(M, 0), 0)
            end,
            al_cons(tlsconnection_with_meta(Conn, tlsconnmeta_with_epoch(tlsconnmeta_with_lane(MTx0, 1), -2)), tlsconnection_with_meta(
    Conn,
    tlsconnmeta_with_update_owed(tlsconnmeta_with_epoch(tlsconnmeta_with_lane(MRx0, 2), 0), nil)
));
        false -> nil
    end.

%% Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget).
% local
% -spec tls_rx_budget_ok(word64(), string()) -> boolean().
tls_rx_budget_ok(Seq, Rkey) ->
    case al_truthy(tls_seq_ok(Seq)) of
        true ->
            (tls_seq_count(Seq) < tls_record_limit(al_len(Rkey), true));
        false -> nil
    end.

%% One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
%% data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
%% and a receive sequence at its budget is refused.
% local
% -spec tls_limit_self_check() -> boolean().
tls_limit_self_check() ->
    K = zero_bytes(16),
    Iv = zero_bytes(12),
    Sec = zero_bytes(32),
    Lim = tls_record_limit(16, nil),
    Seq = make_word64(0, al_wrap((Lim - 1))),
    Conn = make_tlsconnection(
        -1,
        true,
        K,
        Iv,
        K,
        Iv,
        Seq,
        tls_seq_zero(),
        Sec,
        Sec,
        make_tlsconnmeta(nil, 4865, "", "", "", 0, 0, 0, nil, "", "", "", 0, 0, 0, 0, 0, 0)
    ),
    B = tls_seal_batch(Conn, "hi", 0, nil, 0),
    Recs = case (B =:= nil orelse B =:= []) of
        true -> nil;
        false -> lists:reverse(al_at(B, 2))
    end,
    Ku = case (Recs =:= nil orelse Recs =:= []) of
        true -> nil;
        false ->
            tls_aead_decrypt(
                K,
                tls_nonce(Iv, Seq),
                al_sub(al_car(Recs), 0, 5),
                al_sub(al_car(Recs), 5, al_len(al_car(Recs)))
            )
    end,
    B2 = tls_seal_batch(tls_update_seq(Conn, true, make_word64(0, al_wrap((Lim - 2)))), "hi", 0, nil, 0),
    Ck = zero_bytes(32),
    Cc = make_tlsconnection(
        -1,
        true,
        Ck,
        Iv,
        Ck,
        Iv,
        make_word64(15, 4294967294),
        tls_seq_zero(),
        Sec,
        Sec,
        make_tlsconnmeta(nil, 4867, "", "", "", 0, 0, 0, nil, "", "", "", 0, 0, 0, 0, 0, 0)
    ),
    case (not (B =:= nil orelse B =:= [])) of
        true ->
            case (al_len(Recs) =:= 2) of
                true ->
                    case (Ku =:= (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(0) ++ bytes_byte(22))) of
                        true ->
                            case (tlsconnection_c_secret(al_at(B, 0)) =:= hkdf_expand_label(Sec, "traffic upd", "", 32)) of
                                true ->
                                    case (word64_be(tlsconnection_c_seq(al_at(B, 0))) =:= word64_be(make_word64(0, 1))) of
                                        true ->
                                            case (not (B2 =:= nil orelse B2 =:= [])) of
                                                true ->
                                                    case (al_len(al_at(B2, 2)) =:= 1) of
                                                        true ->
                                                            case al_truthy(tls_scrubbed_p(acr_tls_scrub(Conn))) of
                                                                true ->
                                                                    case (not al_truthy(tls_tx_at_limit(Cc))) of
                                                                        true ->
                                                                            case al_truthy(tls_tx_at_limit(tls_update_seq(Cc, true, make_word64(15, 4294967295)))) of
                                                                                true ->
                                                                                    case al_truthy(tls_rx_budget_ok(make_word64(0, al_wrap((tls_record_limit(16, true) - 1))), K)) of
                                                                                        true ->
                                                                                            ((not al_truthy(tls_rx_budget_ok(make_word64(0, tls_record_limit(16, true)), K))) andalso
                                                                                                (not al_truthy(tls_rx_budget_ok(make_word64(16, 0), Ck))));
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

%% Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff).
% -spec acr_tls_read_ahead(tlsconnection()) -> string().
acr_tls_read_ahead(Conn) ->
    M = tlsconnection_meta(Conn),
    B = tlsconnmeta_rbuf(M),
    al_sub(B, tlsconnmeta_roff(M), al_len(B)).

%% RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
%% receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
% -spec acr_tls_record_limit(integer(), boolean()) -> integer().
acr_tls_record_limit(KeyLen, Rx) ->
    tls_record_limit(KeyLen, Rx).

%% Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800).
% local
% -spec tls_ph_capture_ticket(tlsconnection(), string(), integer()) -> tlsconnection() | nil.
tls_ph_capture_ticket(C, M, NowNs) ->
    case (not al_truthy(tls_ticket_ok(M))) of
        true -> nil;
        false ->
            Life = bytes_u32be_at(M, 4),
            case (Life > tls_psk_max_lifetime()) of
                true -> nil;
                false ->
                    Meta = tlsconnection_meta(C),
                    Rms = tlsconnmeta_res_secret(Meta),
                    RecvSec = tls_anchored_now_sec(tlsconnmeta_ticket_epoch(Meta), tlsconnmeta_ticket_base_ns(Meta), NowNs),
                    case ((Rms =:= "") orelse (RecvSec =< 0)) of
                        true -> C;
                        false ->
                            Tkt = tls_psk_parse_nst(
                                M,
                                Rms,
                                tlsconnmeta_cipher(Meta),
                                tlsconnmeta_alpn(Meta),
                                tlsconnmeta_peer_cert(Meta),
                                RecvSec
                            ),
                            case (Tkt =:= nil orelse Tkt =:= []) of
                                true -> C;
                                false ->
                                    tlsconnection_with_meta(
                                        C,
                                        tlsconnmeta_with_ticket(Meta, (tlsconnmeta_ticket_scope(Meta) ++ tls_psk_encode_client_ticket(Tkt)))
                                    )
                            end
                    end
            end
    end.

%% Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
%% with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
% local
% -spec tls_ph_apply(tlsconnection(), list(string()), boolean(), integer()) -> tlsconnection() | nil.
tls_ph_apply(C, Msgs, Aligned, NowNs) ->
    case (Msgs =:= nil orelse Msgs =:= []) of
        true -> C;
        false ->
            M = al_car(Msgs),
            case (al_at(M, 0) =:= 4) of
                true -> C1 = tls_ph_capture_ticket(C, M, NowNs),
                case (C1 =:= nil orelse C1 =:= []) of
                    true -> nil;
                    false -> tls_ph_apply(C1, al_cdr(Msgs), Aligned, NowNs)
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
% !caps: (!io !e)
% -spec tls_read_loop(tlsconnection(), integer(), list(string()), integer(), integer(), integer(), fun(() -> boolean())) -> {tlsconnection(), R} | nil.
tls_read_loop(Conn, Deadline, Pend, Have, Want, Budget, Notify) ->
    Client = tlsconnection_client(Conn),
    M = tlsconnection_meta(Conn),
    Seq = case al_truthy(Client) of
        true -> tlsconnection_s_seq(Conn);
        false -> tlsconnection_c_seq(Conn)
    end,
    Rslot = case al_truthy(Client) of
        true -> tlsconnmeta_s_key_slot(M);
        false -> tlsconnmeta_c_key_slot(M)
    end,
    Rkey = case al_truthy(Client) of
        true -> tlsconnection_s_key(Conn);
        false -> tlsconnection_c_key(Conn)
    end,
    Rklen = tls_dir_klen(Conn, (not al_truthy(Client))),
    case ((Budget =< 0) orelse
        (not (al_truthy(tls_seq_ok(Seq)) andalso (tls_seq_count(Seq) < tls_record_limit(Rklen, true))))) of
        true -> nil;
        false ->
            Rr = tls_buf_record(tlsconnection_fd(Conn), tlsconnmeta_rbuf(M), tlsconnmeta_roff(M), Deadline),
            Rec = case (Rr =:= nil orelse Rr =:= []) of
                true -> nil;
                false -> al_at(Rr, 0)
            end,
            Riv = case al_truthy(Client) of
                true -> tlsconnection_s_iv(Conn);
                false -> tlsconnection_c_iv(Conn)
            end,
            Dec = case (Rec =:= nil orelse Rec =:= []) of
                true -> nil;
                false -> case (Rslot > 0) of
                    true -> tls_decrypt_record_slot(Rec, tlsconnmeta_cipher(M), Rslot, Riv, Seq);
                    false -> tls_decrypt_record(Rec, Rkey, Riv, Seq)
                end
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
                                C2 = tls_ph_apply(Next, al_at(Sp, 0), (al_at(Sp, 2) =:= 0), sys_time_ns()),
                                case (C2 =:= nil orelse C2 =:= []) of
                                    true -> nil;
                                    false ->
                                        M2 = tlsconnection_meta(C2),
                                        Signal = case (tlsconnmeta_lane(M2) =:= 2) of true -> tlsconnmeta_update_owed(M2); false -> nil end,
                                        Ready = case al_truthy(Signal) of
                                            true -> tlsconnection_with_meta(C2, tlsconnmeta_with_update_owed(M2, nil));
                                            false -> C2
                                        end,
                                        case (al_truthy(Signal) andalso (not al_truthy(Notify()))) of
                                            true ->
                                                tls_wipe_conn_slots_bang(Ready),
                                                nil;
                                            false ->
                                                Res = tls_read_loop(
                                                    Ready,
                                                    Deadline,
                                                    al_at(Sp, 1),
                                                    al_at(Sp, 2),
                                                    al_at(Sp, 3),
                                                    al_wrap((Budget - 1)),
                                                    Notify
                                                ),
                                                case (Res =:= nil orelse Res =:= []) of
                                                    true ->
                                                        tls_wipe_conn_slots_bang(Ready),
                                                        nil;
                                                    false -> Res
                                                end
                                        end
                                end
                        end;
                        false -> case (not (Have =:= 0)) of
                            true -> nil;
                            false -> case ((Ct =:= 23) orelse
                                ((Ct =:= 21) andalso
                                    (al_len(Body) =:= 2) andalso
                                    (al_at(Body, 0) =:= 1) andalso
                                    (al_at(Body, 1) =:= 0))) of
                                true -> case ((not (Ct =:= 23)) andalso (tlsconnmeta_lane(tlsconnection_meta(Next)) =:= 2)) of
                                    true -> tls_wipe_conn_slots_bang(Next);
                                    false -> nil
                                end,
                                al_cons(Next, case (Ct =:= 23) of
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
        make_tlsconnmeta(nil, 4867, "", "", "", 0, 0, 0, nil, "", "", "", 0, 0, 0, 0, 0, 0)
    ),
    Ku = (bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(1)),
    Nst = (bytes_byte(4) ++ bytes_u24_be(15) ++ bytes_u32_be(3600) ++ bytes_u32_be(0) ++ bytes_byte(1) ++ "a" ++ bytes_u16_be(1) ++ "b" ++ bytes_u16_be(0)),
    Both = tls_ph_split((Nst ++ Ku), 0, nil, 0, -1, nil, true),
    Rot = case (Both =:= nil orelse Both =:= []) of
        true -> nil;
        false -> tls_ph_apply(Conn, al_at(Both, 0), (al_at(Both, 2) =:= 0), 0)
    end,
    Half = tls_ph_split(al_sub(Ku, 0, 2), 0, nil, 0, -1, nil, true),
    Rest = case (Half =:= nil orelse Half =:= []) of
        true -> nil;
        false -> tls_ph_split(al_sub(Ku, 2, 5), 0, al_at(Half, 1), al_at(Half, 2), al_at(Half, 3), nil, true)
    end,
    Late = tls_ph_split((Ku ++ Nst), 0, nil, 0, -1, nil, true),
    Anc = tls_client_install_ticket_context(
        make_tlsconnection(
            -1,
            true,
            Sec,
            Iv,
            Sec,
            Iv,
            tls_seq_zero(),
            tls_seq_zero(),
            Sec,
            Sec,
            make_tlsconnmeta(nil, 4867, "", "", "", 0, 0, 0, nil, Sec, "", "", 0, 0, 0, 0, 0, 0)
        ),
        Sec,
        1796577727,
        27842997000000
    ),
    Cap0 = tls_ph_apply(Anc, [Nst], true, 27843017000000),
    Tkt0 = case (Cap0 =:= nil orelse Cap0 =:= []) of
        true -> "";
        false -> acr_tls_take_ticket(Cap0)
    end,
    Cap1 = tls_ph_apply(Anc, [Nst], true, 27844017000000),
    Tkt1 = case (Cap1 =:= nil orelse Cap1 =:= []) of
        true -> "";
        false -> acr_tls_take_ticket(Cap1)
    end,
    case (not (Rot =:= nil orelse Rot =:= [])) of
        true ->
            case al_truthy(tls_update_owed(Rot)) of
                true ->
                    ((tlsconnection_s_secret(Rot) =:= hkdf_expand_label(Sec, "traffic upd", "", 32)) andalso
                        (word64_be(tlsconnection_s_seq(Rot)) =:= word64_be(tls_seq_zero())) andalso
                        (tlsconnection_c_secret(Rot) =:= Sec) andalso
                        (al_len(Tkt0) > 32) andalso
                        (not al_null(tls_psk_decode_client_ticket(al_sub(Tkt0, 32, al_len(Tkt0)), 1796577727))) andalso
                        (al_len(Tkt1) > 32) andalso
                        al_null(tls_psk_decode_client_ticket(al_sub(Tkt1, 32, al_len(Tkt1)), 1796577727)) andalso
                        (not al_null(tls_psk_decode_client_ticket(al_sub(Tkt1, 32, al_len(Tkt1)), 1796577728))) andalso
                        (not (Half =:= nil orelse Half =:= [])) andalso
                        al_null(al_at(Half, 0)) andalso
                        (al_at(Half, 2) =:= 2) andalso
                        (not (Rest =:= nil orelse Rest =:= [])) andalso
                        (al_len(al_at(Rest, 0)) =:= 1) andalso
                        (al_at(Rest, 2) =:= 0) andalso
                        (not (Late =:= nil orelse Late =:= [])) andalso
                        al_null(tls_ph_apply(Conn, al_at(Late, 0), true, 0)) andalso
                        al_null(tls_ph_apply(Conn, [(bytes_byte(24) ++ bytes_u24_be(1) ++ bytes_byte(2))], true, 0)) andalso
                        al_null(tls_ph_split(Nst, 0, nil, 0, -1, nil, nil)) andalso
                        al_null(tls_ph_split((bytes_byte(13) ++ bytes_u24_be(1) ++ bytes_byte(0)), 0, nil, 0, -1, nil, true)) andalso
                        al_null(tls_ph_split((bytes_byte(24) ++ bytes_u24_be(2) ++ bytes_u16_be(0)), 0, nil, 0, -1, nil, true)));
                false -> nil
            end;
        false -> nil
    end.

%% Spend the RX state before opening records. Failed claimed reads wipe slots & close; rejected claims leave socket alone.
% local
% !caps: (!io !e)
% -spec tls_read_owned(tlsconnection(), integer(), fun(() -> boolean())) -> {tlsconnection(), R} | nil.
tls_read_owned(Conn, TimeoutMs, Notify) ->
    C = tls_claim(Conn, 2, nil),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            Result = tls_read_loop(C, tls_deadline(TimeoutMs), nil, 0, -1, 32, Notify),
            case (Result =:= nil orelse Result =:= []) of
                true -> tls_abort_conn_bang(C);
                false -> Result
            end
    end.

%% Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
%% Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
% !caps: !io
% -spec acr_tls_read(tlsconnection(), integer()) -> {tlsconnection(), R} | nil.
acr_tls_read(Conn, TimeoutMs) ->
    case (tlsconnmeta_lane(tlsconnection_meta(Conn)) =:= 0) of
        true -> tls_read_owned(Conn, TimeoutMs, fun() -> true end);
        false -> nil
    end.

%% Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested.
% !caps: (!io !e)
% -spec acr_tls_read_duplex(tlsconnection(), integer(), fun(() -> boolean())) -> {tlsconnection(), R} | nil.
acr_tls_read_duplex(Conn, TimeoutMs, Notify) ->
    case (tlsconnmeta_lane(tlsconnection_meta(Conn)) =:= 2) of
        true -> tls_read_owned(Conn, TimeoutMs, Notify);
        false -> nil
    end.

%% Seal and flush the terminal alert from a state whose epoch has already been retired.
% local
% !caps: !io
% -spec tls_send_close(tlsconnection()) -> boolean().
tls_send_close(C) ->
    Rec = tls_seal_tx(C, 21, bytes_u16_be(256)),
    case (not (Rec =:= nil orelse Rec =:= [])) of true -> tls_flush(C, [Rec], -1); false -> nil end.

%% Wipe all live SecretSlots on conn (idempotent no-op for already-wiped or 0 slots).
% local
% -spec tls_wipe_conn_slots_bang(tlsconnection()) -> boolean().
tls_wipe_conn_slots_bang(C) ->
    M = tlsconnection_meta(C),
    tls_slot_wipe_all_bang(
        tlsconnmeta_c_key_slot(M),
        tlsconnmeta_s_key_slot(M),
        tlsconnmeta_c_sec_slot(M),
        tlsconnmeta_s_sec_slot(M)
    ).

%% Wipe all live SecretSlots on conn and abort the underlying socket, returning nil.
% local
% !caps: !io
% -spec tls_abort_conn_bang(tlsconnection()) -> A | nil.
tls_abort_conn_bang(C) ->
    tls_wipe_conn_slots_bang(C),
    tls_abort(tlsconnection_fd(C)).

%% Export cipher and live SecretSlot handles #(cipher c-key-slot s-key-slot c-sec-slot s-sec-slot) for acr_grpc_tls.
% -spec acr_tls_dir_slots(tlsconnection()) -> {integer(), integer(), integer(), integer(), integer()}.
acr_tls_dir_slots(Conn) ->
    M = tlsconnection_meta(Conn),
    al_vec([
        tlsconnmeta_cipher(M),
        tlsconnmeta_c_key_slot(M),
        tlsconnmeta_s_key_slot(M),
        tlsconnmeta_c_sec_slot(M),
        tlsconnmeta_s_sec_slot(M)
    ]).

%% Wipe all live SecretSlots on c1 only when a rotation allocated distinct slot handles from c0.
% local
% -spec tls_wipe_if_rotated_bang(tlsconnection(), tlsconnection()) -> boolean().
tls_wipe_if_rotated_bang(C1, C0) ->
    M1 = tlsconnection_meta(C1),
    M0 = tlsconnection_meta(C0),
    case ((tlsconnmeta_c_key_slot(M1) =:= tlsconnmeta_c_key_slot(M0)) andalso
        (tlsconnmeta_s_key_slot(M1) =:= tlsconnmeta_s_key_slot(M0)) andalso
        (tlsconnmeta_c_sec_slot(M1) =:= tlsconnmeta_c_sec_slot(M0)) andalso
        (tlsconnmeta_s_sec_slot(M1) =:= tlsconnmeta_s_sec_slot(M0))) of
        true -> true;
        false -> tls_wipe_conn_slots_bang(C1)
    end.

%% Seal and write data batches, coalescing close_notify into the final socket write, then wipe all live SecretSlots.
% local
% !caps: !io
% -spec tls_write_close_loop(tlsconnection(), string(), integer()) -> boolean().
tls_write_close_loop(C, Data, Off) ->
    B = tls_seal_batch(C, Data, Off, nil, 0),
    case (B =:= nil orelse B =:= []) of
        true ->
            tls_abort_conn_bang(C),
            nil;
        false ->
            C1 = al_at(B, 0),
            NextOff = al_at(B, 1),
            Recs = al_at(B, 2),
            case (NextOff < al_len(Data)) of
                true ->
                    case al_truthy(tls_flush(C, Recs, -1)) of
                        true -> tls_write_close_loop(C1, Data, NextOff);
                        false ->
                            tls_wipe_if_rotated_bang(C1, C),
                            tls_abort_conn_bang(C),
                            nil
                    end;
                false ->
                    Rot = tls_tx_at_limit(C1),
                    Ku = case al_truthy(Rot) of
                        true -> tls_seal_ku(C1, nil);
                        false -> nil
                    end,
                    C3 = case al_truthy(Rot) of
                        true ->
                            case (Ku =:= nil orelse Ku =:= []) of
                                true -> nil;
                                false -> al_car(Ku)
                            end;
                        false -> C1
                    end,
                    Recs1 = case al_truthy(Rot) of
                        true ->
                            case (Ku =:= nil orelse Ku =:= []) of
                                true -> nil;
                                false -> al_cons(al_cdr(Ku), Recs)
                            end;
                        false -> Recs
                    end,
                    Cn = case (C3 =:= nil orelse C3 =:= []) of
                        true -> nil;
                        false -> tls_seal_tx(C3, 21, bytes_u16_be(256))
                    end,
                    Ok = case (not (Cn =:= nil orelse Cn =:= [])) of
                        true ->
                            tls_flush(C, al_cons(Cn, Recs1), -1);
                        false -> nil
                    end,
                    tls_wipe_conn_slots_bang(C),
                    tls_wipe_if_rotated_bang(C1, C),
                    case (al_truthy(Rot) andalso (not (C3 =:= nil orelse C3 =:= []))) of
                        true -> tls_wipe_if_rotated_bang(C3, C1);
                        false -> nil
                    end,
                    case al_truthy(Ok) of
                        true -> true;
                        false ->
                            tls_abort(tlsconnection_fd(C)),
                            nil
                    end
            end
    end.

%% Atomically retire TLS state, write data and close_notify in one flush, and deterministically wipe all SecretSlots.
%% Returns nil without touching the socket if conn was already spent by a stream or handoff.
% !caps: !io
% -spec acr_tls_write_and_close_notify(tlsconnection(), string()) -> boolean().
acr_tls_write_and_close_notify(Conn, Data) ->
    C = tls_claim(Conn, 1, true),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false -> tls_write_close_loop(C, Data, 0)
    end.

%% Consume TLS state, send close_notify, and deterministically wipe all live SecretSlots.
% !caps: !io
% -spec acr_tls_close_notify(tlsconnection()) -> boolean().
acr_tls_close_notify(Conn) ->
    C = tls_claim(Conn, 1, true),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            Ok = tls_send_close(C),
            tls_wipe_conn_slots_bang(C),
            case al_truthy(Ok) of
                true -> true;
                false ->
                    tls_abort(tlsconnection_fd(C)),
                    nil
            end
    end.

%% Consume the live state, send close_notify when possible, wipe all live SecretSlots, and release the socket once.
% !caps: !io
% -spec acr_tls_close(tlsconnection()) -> boolean().
acr_tls_close(Conn) ->
    C = tls_claim(Conn, 1, true),
    case (C =:= nil orelse C =:= []) of
        true -> nil;
        false ->
            tls_send_close(C),
            tls_wipe_conn_slots_bang(C),
            acr_tcp_close(tlsconnection_fd(C))
    end.

%% Deterministically wipe all SecretSlots and return a scrubbed handle with empty strings and retired fd/epoch.
% -spec acr_tls_scrub(tlsconnection()) -> tlsconnection().
acr_tls_scrub(Conn) ->
    _W = tls_wipe_conn_slots_bang(Conn),
    M = tlsconnection_meta(Conn),
    make_tlsconnection(
        -1,
        tlsconnection_client(Conn),
        "",
        "",
        "",
        "",
        tls_seq_zero(),
        tls_seq_zero(),
        "",
        "",
        make_tlsconnmeta(
            nil,
            tlsconnmeta_cipher(M),
            tlsconnmeta_alpn(M),
            tlsconnmeta_peer_cert(M),
            "",
            0,
            -1,
            0,
            tlsconnmeta_resumed(M),
            "",
            "",
            "",
            0,
            0,
            0,
            0,
            0,
            0
        )
    ).

%% True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch.
% local
% -spec tls_scrubbed_p(tlsconnection()) -> boolean().
tls_scrubbed_p(C) ->
    M = tlsconnection_meta(C),
    ((tlsconnection_fd(C) =:= -1) andalso
        (tlsconnmeta_epoch(M) =:= -1) andalso
        ((tlsconnection_c_key(C) ++ tlsconnection_c_iv(C) ++ tlsconnection_s_key(C) ++ tlsconnection_s_iv(C) ++ tlsconnection_c_secret(C) ++ tlsconnection_s_secret(C) ++ tlsconnmeta_res_secret(M) ++ tlsconnmeta_ticket(M) ++ tlsconnmeta_rbuf(M)) =:= "")).

%% Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults).
% -spec acr_tls_session_secrets(tlsconnection()) -> string().
acr_tls_session_secrets(Conn) ->
    (tlsconnection_c_secret(Conn) ++ tlsconnection_s_secret(Conn) ++ tlsconnmeta_res_secret(tlsconnection_meta(Conn))).

%% acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept).
% !caps: !io
% -spec acr_tls_close_scrub(tlsconnection()) -> tlsconnection().
acr_tls_close_scrub(Conn) ->
    _C = acr_tls_close(Conn),
    acr_tls_scrub(Conn).

%% Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
%% 4867 (TLS_CHACHA20_POLY1305_SHA256).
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

%% Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke).
% -spec acr_tls_resumed(tlsconnection()) -> boolean().
acr_tls_resumed(Conn) ->
    tlsconnmeta_resumed(tlsconnection_meta(Conn)).

%% Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
%% Keep it in trusted confidential storage and reuse only via 'session-ticket.
% -spec acr_tls_take_ticket(tlsconnection()) -> string().
acr_tls_take_ticket(Conn) ->
    tlsconnmeta_ticket(tlsconnection_meta(Conn)).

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

%% Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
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

%% Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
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
            Req = (Method ++ " " ++ ReqPath ++ " HTTP/1.1\r\n" ++ "Host: " ++ Host ++ "\r\n" ++ "Content-Length: " ++ al_str(al_len(Body)) ++ "\r\n" ++ "Connection: close\r\n\r\n" ++ Body),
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

%% Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
%% Returns the verified response body or nil.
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

al_div(A, B) when is_integer(A), is_integer(B), B =/= 0 ->
    Q = A div B,
    case (A rem B =/= 0) andalso ((A < 0) =/= (B < 0)) of
        true -> Q - 1;
        false -> Q
    end;
al_div(A, B) when is_float(A), is_float(B) ->
    A / B.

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

al_apply(F, Args) when is_function(F) -> erlang:apply(F, Args).

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

