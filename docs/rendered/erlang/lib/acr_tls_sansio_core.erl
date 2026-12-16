% [Alien pure view (erlang) | 146 fns, 10 structs | 0 effectful]
-module(acr_tls_sansio_core).
-export([sansio_cs_aes128_gcm/0, sansio_cs_aes256_gcm/0, sansio_cs_chacha20/0, sansio_suite_gcm/0, sansio_suite_chacha/0, sansio_limit_gcm/0, sansio_limit_chacha/0, sansio_stage_ch_sent/0, sansio_stage_sh_done/0, sansio_stage_ee_done/0, sansio_stage_cert_done/0, sansio_stage_cv_done/0, sansio_stage_ready/0, sansio_stage_hrr_sent/0, sansio_stage_cr_done/0, sansio_hrr_stage_ok_p/1, sansio_record_len_ok_p/2, sansio_wipe_ctx_slots_bang/1, sansio_ctx_slots_live_p/1, sansio_build_record/3, sansio_hkdf_label/3, sansio_tls_nonce/2, sansio_strip_inner_ct/1, sansio_x509_pubkey_pin/1, sansio_init_ch/3, sansio_on_hs_record_mtls/8, sansio_on_hs_record/7, sansio_open_app/3, sansio_seal_app/3, sansio_seal_key_update/3, sansio_seal_close_notify/2, sansio_scrub_ctx_bang/1, sansio_build_server_flight/6, sansio_self_test_fixture/0]).

%% Opt-in mTLS client identity (leaf X.509 DER certificate and 32-byte Ed25519 private seed).
-record(sansioclientcred, {cert_der, ed25519_seed}).

%% Client configuration projected from TlsSansIoConfig.
-record(sansiocfg, {tls_mode, kex_policy, sni, alpn, ca_ders, pins, tx_record_limit}).

%% Authenticated server certificate and session facts produced on HANDSHAKE_DONE.
-record(sansiopeerinfo, {leaf_pubkey, cert_verify_pubkey, san_dns, san_ip, san_ok, chain_ok, pin_ok, kex_hybrid, alpn, not_before_ms, not_after_ms, cert_count, cert_chain_bytes, cert_bounds, aead_limit}).

%% Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state + structured HS fragments.
-record(sansiocorectx, {ctx_id, epoch, tx_seq, rx_seq, aead_limit, suite_id, wiped, slot_handle, hs_state, hs_frag_pieces, hs_frag_len}).

%% Internal unpacked handshake progress blob (zero plaintext secret keys; cr-ctx is "" or "1"||req-ctx).
%% Pending encrypted HS fragments are stored as a reversed piece stack (newest first) + exact byte length.
-record(hsstate, {stage, kex_hybrid, hs_rx_seq, wrapped_sec, transcript, frag_pieces, frag_len, alpn, cert_ders, cv_pubkey, cr_ctx}).

%% Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes).
-record(slotbag, {ctag, s0, s1, s2, s3}).

%% Parsed HelloRetryRequest fields (cipher, optional selected-group or 0, optional cookie or "").
-record(parsedhrr, {cipher, group, cookie}).

%% Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes).
-record(parsedsh, {cipher, group, share}).

%% Decrypted post-handshake application/control event emitted ONLY post-AEAD.
%% -type sansioappev() :: {sansevnone} | {sansevplaintext, string()} | {sansevclosenotify} | {sansevkeyupdate, boolean()} | {sansevfatalalert, integer()}.

%% Disjoint affine outcome for every core operation.
%% -type sansiostep() :: {sansstepok, sansiocorectx(), string(), sansioappev()} | {sansstepdone, sansiocorectx(), string(), sansiopeerinfo()} | {sansstepretry, sansiocorectx(), string()} | {sansstepfatal, integer(), string()}.

% module acr_tls_sansio_core

%% IANA TLS 1.3 cipher suite identifiers.
% -spec sansio_cs_aes128_gcm() -> integer().
sansio_cs_aes128_gcm() ->
    4865.

%% IANA TLS_AES_256_GCM_SHA384 (0x1302).
% -spec sansio_cs_aes256_gcm() -> integer().
sansio_cs_aes256_gcm() ->
    4866.

%% IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303).
% -spec sansio_cs_chacha20() -> integer().
sansio_cs_chacha20() ->
    4867.

%% OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305).
% -spec sansio_suite_gcm() -> integer().
sansio_suite_gcm() ->
    1.

%% OsNet cipher-suite-id for ChaCha20-Poly1305.
% -spec sansio_suite_chacha() -> integer().
sansio_suite_chacha() ->
    2.

%% Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20).
% -spec sansio_limit_gcm() -> integer().
sansio_limit_gcm() ->
    8388608.

%% Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1).
% -spec sansio_limit_chacha() -> integer().
sansio_limit_chacha() ->
    281474976710655.

%% Handshake progression stages encoded in hs-state.
% -spec sansio_stage_ch_sent() -> integer().
sansio_stage_ch_sent() ->
    1.

%% ServerHello verified; handshake secrets installed in SecretSlots.
% -spec sansio_stage_sh_done() -> integer().
sansio_stage_sh_done() ->
    2.

%% EncryptedExtensions verified.
% -spec sansio_stage_ee_done() -> integer().
sansio_stage_ee_done() ->
    3.

%% Server Certificate message parsed.
% -spec sansio_stage_cert_done() -> integer().
sansio_stage_cert_done() ->
    4.

%% Server CertificateVerify signature verified against leaf key.
% -spec sansio_stage_cv_done() -> integer().
sansio_stage_cv_done() ->
    5.

%% Handshake complete; application SecretSlots installed.
% -spec sansio_stage_ready() -> integer().
sansio_stage_ready() ->
    6.

%% HelloRetryRequest processed and ClientHello2 emitted (forbids any second HRR per RFC 8446 Section 4.1.4).
% -spec sansio_stage_hrr_sent() -> integer().
sansio_stage_hrr_sent() ->
    7.

%% Server CertificateRequest (mTLS, type 13) received after EncryptedExtensions.
% -spec sansio_stage_cr_done() -> integer().
sansio_stage_cr_done() ->
    8.

%% Pure guard (Lean-extracted): HelloRetryRequest is permitted ONLY in stage CH_SENT (single-HRR invariant).
% -spec sansio_hrr_stage_ok_p(integer()) -> boolean().
sansio_hrr_stage_ok_p(Stage) ->
    (Stage =:= sansio_stage_ch_sent()).

%% Pure guard (Lean-extracted): TLS 1.3 outer record length rlen and u16 header length wlen lie within RFC 8446 bounds.
% -spec sansio_record_len_ok_p(integer(), integer()) -> boolean().
sansio_record_len_ok_p(Rlen, Wlen) ->
    ((Rlen >= 22) andalso
        (Rlen =< 16645) andalso
        (al_wrap((5 + Wlen)) =:= Rlen) andalso
        (Wlen =< max_ciphertext())).

make_sansioclientcred(CertDer, Ed25519Seed) -> #sansioclientcred{cert_der = CertDer, ed25519_seed = Ed25519Seed}.
sansioclientcred_p(X) -> is_record(X, sansioclientcred).
sansioclientcred_cert_der(#sansioclientcred{cert_der = Val}) -> Val.
sansioclientcred_with_cert_der(Rec, Val) -> Rec#sansioclientcred{cert_der = Val}.
sansioclientcred_ed25519_seed(#sansioclientcred{ed25519_seed = Val}) -> Val.
sansioclientcred_with_ed25519_seed(Rec, Val) -> Rec#sansioclientcred{ed25519_seed = Val}.

%% Hard resource caps aligned with RFC 8446 and os_net_tls_native.
% local
% -spec max_plaintext() -> integer().
max_plaintext() ->
    16384.

% local
% -spec max_ciphertext() -> integer().
max_ciphertext() ->
    16640.

% local
% -spec max_transcript() -> integer().
max_transcript() ->
    24576.

% local
% -spec max_hs_frag() -> integer().
max_hs_frag() ->
    16384.

% local
% -spec max_cert_chain_bytes() -> integer().
max_cert_chain_bytes() ->
    12288.

% local
% -spec max_classical_certs() -> integer().
max_classical_certs() ->
    4.

% local
% -spec max_pqc_certs() -> integer().
max_pqc_certs() ->
    2.

%% TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem).
% local
% -spec grp_x25519() -> integer().
grp_x25519() ->
    29.

% local
% -spec grp_x25519_mlkem768() -> integer().
grp_x25519_mlkem768() ->
    4588.

make_sansiocfg(TlsMode, KexPolicy, Sni, Alpn, CaDers, Pins, TxRecordLimit) -> #sansiocfg{tls_mode = TlsMode, kex_policy = KexPolicy, sni = Sni, alpn = Alpn, ca_ders = CaDers, pins = Pins, tx_record_limit = TxRecordLimit}.
sansiocfg_p(X) -> is_record(X, sansiocfg).
sansiocfg_tls_mode(#sansiocfg{tls_mode = Val}) -> Val.
sansiocfg_with_tls_mode(Rec, Val) -> Rec#sansiocfg{tls_mode = Val}.
sansiocfg_kex_policy(#sansiocfg{kex_policy = Val}) -> Val.
sansiocfg_with_kex_policy(Rec, Val) -> Rec#sansiocfg{kex_policy = Val}.
sansiocfg_sni(#sansiocfg{sni = Val}) -> Val.
sansiocfg_with_sni(Rec, Val) -> Rec#sansiocfg{sni = Val}.
sansiocfg_alpn(#sansiocfg{alpn = Val}) -> Val.
sansiocfg_with_alpn(Rec, Val) -> Rec#sansiocfg{alpn = Val}.
sansiocfg_ca_ders(#sansiocfg{ca_ders = Val}) -> Val.
sansiocfg_with_ca_ders(Rec, Val) -> Rec#sansiocfg{ca_ders = Val}.
sansiocfg_pins(#sansiocfg{pins = Val}) -> Val.
sansiocfg_with_pins(Rec, Val) -> Rec#sansiocfg{pins = Val}.
sansiocfg_tx_record_limit(#sansiocfg{tx_record_limit = Val}) -> Val.
sansiocfg_with_tx_record_limit(Rec, Val) -> Rec#sansiocfg{tx_record_limit = Val}.

make_sansiopeerinfo(LeafPubkey, CertVerifyPubkey, SanDns, SanIp, SanOk, ChainOk, PinOk, KexHybrid, Alpn, NotBeforeMs, NotAfterMs, CertCount, CertChainBytes, CertBounds, AeadLimit) -> #sansiopeerinfo{leaf_pubkey = LeafPubkey, cert_verify_pubkey = CertVerifyPubkey, san_dns = SanDns, san_ip = SanIp, san_ok = SanOk, chain_ok = ChainOk, pin_ok = PinOk, kex_hybrid = KexHybrid, alpn = Alpn, not_before_ms = NotBeforeMs, not_after_ms = NotAfterMs, cert_count = CertCount, cert_chain_bytes = CertChainBytes, cert_bounds = CertBounds, aead_limit = AeadLimit}.
sansiopeerinfo_p(X) -> is_record(X, sansiopeerinfo).
sansiopeerinfo_leaf_pubkey(#sansiopeerinfo{leaf_pubkey = Val}) -> Val.
sansiopeerinfo_with_leaf_pubkey(Rec, Val) -> Rec#sansiopeerinfo{leaf_pubkey = Val}.
sansiopeerinfo_cert_verify_pubkey(#sansiopeerinfo{cert_verify_pubkey = Val}) -> Val.
sansiopeerinfo_with_cert_verify_pubkey(Rec, Val) -> Rec#sansiopeerinfo{cert_verify_pubkey = Val}.
sansiopeerinfo_san_dns(#sansiopeerinfo{san_dns = Val}) -> Val.
sansiopeerinfo_with_san_dns(Rec, Val) -> Rec#sansiopeerinfo{san_dns = Val}.
sansiopeerinfo_san_ip(#sansiopeerinfo{san_ip = Val}) -> Val.
sansiopeerinfo_with_san_ip(Rec, Val) -> Rec#sansiopeerinfo{san_ip = Val}.
sansiopeerinfo_san_ok(#sansiopeerinfo{san_ok = Val}) -> Val.
sansiopeerinfo_with_san_ok(Rec, Val) -> Rec#sansiopeerinfo{san_ok = Val}.
sansiopeerinfo_chain_ok(#sansiopeerinfo{chain_ok = Val}) -> Val.
sansiopeerinfo_with_chain_ok(Rec, Val) -> Rec#sansiopeerinfo{chain_ok = Val}.
sansiopeerinfo_pin_ok(#sansiopeerinfo{pin_ok = Val}) -> Val.
sansiopeerinfo_with_pin_ok(Rec, Val) -> Rec#sansiopeerinfo{pin_ok = Val}.
sansiopeerinfo_kex_hybrid(#sansiopeerinfo{kex_hybrid = Val}) -> Val.
sansiopeerinfo_with_kex_hybrid(Rec, Val) -> Rec#sansiopeerinfo{kex_hybrid = Val}.
sansiopeerinfo_alpn(#sansiopeerinfo{alpn = Val}) -> Val.
sansiopeerinfo_with_alpn(Rec, Val) -> Rec#sansiopeerinfo{alpn = Val}.
sansiopeerinfo_not_before_ms(#sansiopeerinfo{not_before_ms = Val}) -> Val.
sansiopeerinfo_with_not_before_ms(Rec, Val) -> Rec#sansiopeerinfo{not_before_ms = Val}.
sansiopeerinfo_not_after_ms(#sansiopeerinfo{not_after_ms = Val}) -> Val.
sansiopeerinfo_with_not_after_ms(Rec, Val) -> Rec#sansiopeerinfo{not_after_ms = Val}.
sansiopeerinfo_cert_count(#sansiopeerinfo{cert_count = Val}) -> Val.
sansiopeerinfo_with_cert_count(Rec, Val) -> Rec#sansiopeerinfo{cert_count = Val}.
sansiopeerinfo_cert_chain_bytes(#sansiopeerinfo{cert_chain_bytes = Val}) -> Val.
sansiopeerinfo_with_cert_chain_bytes(Rec, Val) -> Rec#sansiopeerinfo{cert_chain_bytes = Val}.
sansiopeerinfo_cert_bounds(#sansiopeerinfo{cert_bounds = Val}) -> Val.
sansiopeerinfo_with_cert_bounds(Rec, Val) -> Rec#sansiopeerinfo{cert_bounds = Val}.
sansiopeerinfo_aead_limit(#sansiopeerinfo{aead_limit = Val}) -> Val.
sansiopeerinfo_with_aead_limit(Rec, Val) -> Rec#sansiopeerinfo{aead_limit = Val}.

make_sansiocorectx(CtxId, Epoch, TxSeq, RxSeq, AeadLimit, SuiteId, Wiped, SlotHandle, HsState, HsFragPieces, HsFragLen) -> #sansiocorectx{ctx_id = CtxId, epoch = Epoch, tx_seq = TxSeq, rx_seq = RxSeq, aead_limit = AeadLimit, suite_id = SuiteId, wiped = Wiped, slot_handle = SlotHandle, hs_state = HsState, hs_frag_pieces = HsFragPieces, hs_frag_len = HsFragLen}.
sansiocorectx_p(X) -> is_record(X, sansiocorectx).
sansiocorectx_ctx_id(#sansiocorectx{ctx_id = Val}) -> Val.
sansiocorectx_with_ctx_id(Rec, Val) -> Rec#sansiocorectx{ctx_id = Val}.
sansiocorectx_epoch(#sansiocorectx{epoch = Val}) -> Val.
sansiocorectx_with_epoch(Rec, Val) -> Rec#sansiocorectx{epoch = Val}.
sansiocorectx_tx_seq(#sansiocorectx{tx_seq = Val}) -> Val.
sansiocorectx_with_tx_seq(Rec, Val) -> Rec#sansiocorectx{tx_seq = Val}.
sansiocorectx_rx_seq(#sansiocorectx{rx_seq = Val}) -> Val.
sansiocorectx_with_rx_seq(Rec, Val) -> Rec#sansiocorectx{rx_seq = Val}.
sansiocorectx_aead_limit(#sansiocorectx{aead_limit = Val}) -> Val.
sansiocorectx_with_aead_limit(Rec, Val) -> Rec#sansiocorectx{aead_limit = Val}.
sansiocorectx_suite_id(#sansiocorectx{suite_id = Val}) -> Val.
sansiocorectx_with_suite_id(Rec, Val) -> Rec#sansiocorectx{suite_id = Val}.
sansiocorectx_wiped(#sansiocorectx{wiped = Val}) -> Val.
sansiocorectx_with_wiped(Rec, Val) -> Rec#sansiocorectx{wiped = Val}.
sansiocorectx_slot_handle(#sansiocorectx{slot_handle = Val}) -> Val.
sansiocorectx_with_slot_handle(Rec, Val) -> Rec#sansiocorectx{slot_handle = Val}.
sansiocorectx_hs_state(#sansiocorectx{hs_state = Val}) -> Val.
sansiocorectx_with_hs_state(Rec, Val) -> Rec#sansiocorectx{hs_state = Val}.
sansiocorectx_hs_frag_pieces(#sansiocorectx{hs_frag_pieces = Val}) -> Val.
sansiocorectx_with_hs_frag_pieces(Rec, Val) -> Rec#sansiocorectx{hs_frag_pieces = Val}.
sansiocorectx_hs_frag_len(#sansiocorectx{hs_frag_len = Val}) -> Val.
sansiocorectx_with_hs_frag_len(Rec, Val) -> Rec#sansiocorectx{hs_frag_len = Val}.

make_hsstate(Stage, KexHybrid, HsRxSeq, WrappedSec, Transcript, FragPieces, FragLen, Alpn, CertDers, CvPubkey, CrCtx) -> #hsstate{stage = Stage, kex_hybrid = KexHybrid, hs_rx_seq = HsRxSeq, wrapped_sec = WrappedSec, transcript = Transcript, frag_pieces = FragPieces, frag_len = FragLen, alpn = Alpn, cert_ders = CertDers, cv_pubkey = CvPubkey, cr_ctx = CrCtx}.
hsstate_p(X) -> is_record(X, hsstate).
hsstate_stage(#hsstate{stage = Val}) -> Val.
hsstate_with_stage(Rec, Val) -> Rec#hsstate{stage = Val}.
hsstate_kex_hybrid(#hsstate{kex_hybrid = Val}) -> Val.
hsstate_with_kex_hybrid(Rec, Val) -> Rec#hsstate{kex_hybrid = Val}.
hsstate_hs_rx_seq(#hsstate{hs_rx_seq = Val}) -> Val.
hsstate_with_hs_rx_seq(Rec, Val) -> Rec#hsstate{hs_rx_seq = Val}.
hsstate_wrapped_sec(#hsstate{wrapped_sec = Val}) -> Val.
hsstate_with_wrapped_sec(Rec, Val) -> Rec#hsstate{wrapped_sec = Val}.
hsstate_transcript(#hsstate{transcript = Val}) -> Val.
hsstate_with_transcript(Rec, Val) -> Rec#hsstate{transcript = Val}.
hsstate_frag_pieces(#hsstate{frag_pieces = Val}) -> Val.
hsstate_with_frag_pieces(Rec, Val) -> Rec#hsstate{frag_pieces = Val}.
hsstate_frag_len(#hsstate{frag_len = Val}) -> Val.
hsstate_with_frag_len(Rec, Val) -> Rec#hsstate{frag_len = Val}.
hsstate_alpn(#hsstate{alpn = Val}) -> Val.
hsstate_with_alpn(Rec, Val) -> Rec#hsstate{alpn = Val}.
hsstate_cert_ders(#hsstate{cert_ders = Val}) -> Val.
hsstate_with_cert_ders(Rec, Val) -> Rec#hsstate{cert_ders = Val}.
hsstate_cv_pubkey(#hsstate{cv_pubkey = Val}) -> Val.
hsstate_with_cv_pubkey(Rec, Val) -> Rec#hsstate{cv_pubkey = Val}.
hsstate_cr_ctx(#hsstate{cr_ctx = Val}) -> Val.
hsstate_with_cr_ctx(Rec, Val) -> Rec#hsstate{cr_ctx = Val}.

make_slotbag(Ctag, S0, S1, S2, S3) -> #slotbag{ctag = Ctag, s0 = S0, s1 = S1, s2 = S2, s3 = S3}.
slotbag_p(X) -> is_record(X, slotbag).
slotbag_ctag(#slotbag{ctag = Val}) -> Val.
slotbag_with_ctag(Rec, Val) -> Rec#slotbag{ctag = Val}.
slotbag_s0(#slotbag{s0 = Val}) -> Val.
slotbag_with_s0(Rec, Val) -> Rec#slotbag{s0 = Val}.
slotbag_s1(#slotbag{s1 = Val}) -> Val.
slotbag_with_s1(Rec, Val) -> Rec#slotbag{s1 = Val}.
slotbag_s2(#slotbag{s2 = Val}) -> Val.
slotbag_with_s2(Rec, Val) -> Rec#slotbag{s2 = Val}.
slotbag_s3(#slotbag{s3 = Val}) -> Val.
slotbag_with_s3(Rec, Val) -> Rec#slotbag{s3 = Val}.

%% Append a 16-bit big-endian unsigned integer to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_u16_be(strbuf(), integer()) -> strbuf().
push_u16_be(Sb, V) ->
    S1 = strbuf_push_byte_bang(Sb, ((V bsr 8) band 255)),
    strbuf_push_byte_bang(S1, (V band 255)).

%% Append a 24-bit big-endian unsigned integer to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_u24_be(strbuf(), integer()) -> strbuf().
push_u24_be(Sb, V) ->
    S1 = strbuf_push_byte_bang(Sb, ((V bsr 16) band 255)),
    S2 = strbuf_push_byte_bang(S1, ((V bsr 8) band 255)),
    strbuf_push_byte_bang(S2, (V band 255)).

%% Append a 32-bit big-endian unsigned integer to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_u32_be(strbuf(), integer()) -> strbuf().
push_u32_be(Sb, V) ->
    S1 = strbuf_push_byte_bang(Sb, ((V bsr 24) band 255)),
    S2 = strbuf_push_byte_bang(S1, ((V bsr 16) band 255)),
    S3 = strbuf_push_byte_bang(S2, ((V bsr 8) band 255)),
    strbuf_push_byte_bang(S3, (V band 255)).

%% Append a 16-bit little-endian unsigned integer to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_u16_le(strbuf(), integer()) -> strbuf().
push_u16_le(Sb, V) ->
    S1 = strbuf_push_byte_bang(Sb, (V band 255)),
    strbuf_push_byte_bang(S1, ((V bsr 8) band 255)).

%% Append a 64-bit little-endian unsigned integer to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_u64_le(strbuf(), integer()) -> strbuf().
push_u64_le(Sb, V) ->
    S1 = strbuf_push_byte_bang(Sb, (V band 255)),
    S2 = strbuf_push_byte_bang(S1, ((V bsr 8) band 255)),
    S3 = strbuf_push_byte_bang(S2, ((V bsr 16) band 255)),
    S4 = strbuf_push_byte_bang(S3, ((V bsr 24) band 255)),
    S5 = strbuf_push_byte_bang(S4, ((V bsr 32) band 255)),
    S6 = strbuf_push_byte_bang(S5, ((V bsr 40) band 255)),
    S7 = strbuf_push_byte_bang(S6, ((V bsr 48) band 255)),
    strbuf_push_byte_bang(S7, ((V bsr 56) band 255)).

%% Decode an unsigned 32-bit big-endian integer from s at offset i.
% local
% -spec u32_be_at(string(), integer()) -> integer().
u32_be_at(S, I) ->
    (al_wrap((al_at(S, I) bsl 24)) bor (al_wrap((al_at(S, al_wrap((I + 1))) bsl 16)) bor (al_wrap((al_at(S, al_wrap((I + 2))) bsl 8)) bor al_at(S, al_wrap((I + 3)))))).

%% Append a 32-bit length-prefixed byte string to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_lv32(strbuf(), string()) -> strbuf().
push_lv32(Sb, S) ->
    S1 = push_u32_be(Sb, al_len(S)),
    strbuf_push_str_bang(S1, S).

%% Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off).
% local
% -spec read_lv32(string(), integer()) -> {string(), integer()} | nil.
read_lv32(Blob, Off) ->
    N = al_len(Blob),
    case (al_wrap((Off + 4)) > N) of
        true -> nil;
        false ->
            L = u32_be_at(Blob, Off),
            St = al_wrap((Off + 4)),
            En = al_wrap((St + L)),
            case ((L < 0) orelse (En > N)) of
                true -> nil;
                false -> al_cons(al_sub(Blob, St, En), En)
            end
    end.

%% Append a 64-bit big-endian integer (56-bit SecretSlot handle) to an affine strbuf.
% local
% !unique: Sb: !strbuf, -> !strbuf
% -spec push_u64_be(strbuf(), integer()) -> strbuf().
push_u64_be(Sb, V) ->
    push_u32_be(push_u32_be(Sb, (V bsr 32)), V).

%% Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i.
% local
% -spec u64_be_at(string(), integer()) -> integer().
u64_be_at(S, I) ->
    Hi = u32_be_at(S, I),
    Lo = u32_be_at(S, al_wrap((I + 4))),
    (al_wrap((Hi bsl 32)) bor Lo).

%% Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles).
% local
% -spec encode_slot_bag(integer(), slotbag()) -> string().
encode_slot_bag(TagByte, B) ->
    Sb = strbuf_new(34),
    Sb_1 = strbuf_push_byte_bang(Sb, TagByte),
    Sb_2 = strbuf_push_byte_bang(Sb_1, (slotbag_ctag(B) band 3)),
    Sb_3 = push_u64_be(Sb_2, slotbag_s0(B)),
    Sb_4 = push_u64_be(Sb_3, slotbag_s1(B)),
    Sb_5 = push_u64_be(Sb_4, slotbag_s2(B)),
    Sb_6 = push_u64_be(Sb_5, slotbag_s3(B)),
    strbuf_to_str(Sb_6).

%% Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H').
% local
% -spec decode_slot_bag(string(), integer()) -> slotbag() | nil.
decode_slot_bag(S, WantTag) ->
    case (al_len(S) < 34) of
        true -> nil;
        false ->
            Tb = al_at(S, 0),
            Ct = al_at(S, 1),
            case ((Ct > 3) orelse
                ((WantTag =:= 0) andalso (not ((Tb =:= 82) orelse (Tb =:= 72)))) orelse
                ((WantTag > 0) andalso (not (Tb =:= WantTag)))) of
                true -> nil;
                false -> make_slotbag(Ct, u64_be_at(S, 2), u64_be_at(S, 10), u64_be_at(S, 18), u64_be_at(S, 26))
            end
    end.

%% Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0.
% local
% -spec ctag_to_cipher(integer()) -> integer().
ctag_to_cipher(Ctag) ->
    case (Ctag =:= 1) of
        true -> sansio_cs_aes128_gcm();
        false -> case (Ctag =:= 2) of
            true -> sansio_cs_aes256_gcm();
            false -> case (Ctag =:= 3) of
                true -> sansio_cs_chacha20();
                false -> 0
            end
        end
    end.

%% Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0.
% local
% -spec cipher_to_ctag(integer()) -> integer().
cipher_to_ctag(Cipher) ->
    case (Cipher =:= sansio_cs_aes128_gcm()) of
        true -> 1;
        false -> case (Cipher =:= sansio_cs_aes256_gcm()) of
            true -> 2;
            false -> case (Cipher =:= sansio_cs_chacha20()) of
                true -> 3;
                false -> 0
            end
        end
    end.

%% Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384).
% local
% -spec cipher_to_halg(integer()) -> integer().
cipher_to_halg(Cipher) ->
    case (Cipher =:= sansio_cs_aes256_gcm()) of
        true -> 2;
        false -> 1
    end.

%% Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20).
% local
% -spec cipher_to_suite_id(integer()) -> integer().
cipher_to_suite_id(Cipher) ->
    case (Cipher =:= sansio_cs_chacha20()) of
        true -> sansio_suite_chacha();
        false -> sansio_suite_gcm()
    end.

%% Map IANA cipher suite ID to its per-key AEAD sequence ceiling.
% local
% -spec cipher_to_aead_limit(integer()) -> integer().
cipher_to_aead_limit(Cipher) ->
    case (Cipher =:= sansio_cs_chacha20()) of
        true -> sansio_limit_chacha();
        false -> sansio_limit_gcm()
    end.

%% Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped).
% local
% -spec wipe_slot_bag_bang(slotbag()) -> boolean().
wipe_slot_bag_bang(B) ->
    acr_tls_pqc:tls_slot_wipe_all_bang(slotbag_s0(B), slotbag_s1(B), slotbag_s2(B), slotbag_s3(B)).

%% Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle).
% -spec sansio_wipe_ctx_slots_bang(sansiocorectx()) -> boolean().
sansio_wipe_ctx_slots_bang(Ctx) ->
    Sh = sansiocorectx_slot_handle(Ctx),
    Bag = decode_slot_bag(sansiocorectx_hs_state(Ctx), 0),
    _W1 = case (not (Bag =:= nil orelse Bag =:= [])) of
        true -> wipe_slot_bag_bang(Bag);
        false -> true
    end,
    _W2 = case (Sh > 0) of
        true -> secret_slot_wipe_bang(Sh);
        false -> nil
    end,
    true.

%% Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid).
% local
% -spec ready_slot_cipher(integer(), integer()) -> integer().
ready_slot_cipher(SuiteId, PairLen) ->
    case ((SuiteId =:= sansio_suite_gcm()) andalso (PairLen =:= 64)) of
        true -> sansio_cs_aes128_gcm();
        false -> case ((SuiteId =:= sansio_suite_gcm()) andalso (PairLen =:= 96)) of
            true -> sansio_cs_aes256_gcm();
            false -> case ((SuiteId =:= sansio_suite_chacha()) andalso (PairLen =:= 64)) of
                true -> sansio_cs_chacha20();
                false -> 0
            end
        end
    end.

%% Resolve cipher tag (1=AES-128-GCM, 2=AES-256-GCM, 3=ChaCha20) for a live post-Ready ctx, else 0.
% local
% -spec ready_slot_stag(sansiocorectx()) -> integer().
ready_slot_stag(Ctx) ->
    Sh = sansiocorectx_slot_handle(Ctx),
    case (al_truthy(sansiocorectx_wiped(Ctx)) orelse
        (sansiocorectx_epoch(Ctx) < 1) orelse
        (not (sansiocorectx_hs_state(Ctx) =:= "")) orelse
        (not al_null(sansiocorectx_hs_frag_pieces(Ctx))) orelse
        (not (sansiocorectx_hs_frag_len(Ctx) =:= 0)) orelse
        (Sh =< 0) orelse
        (not al_truthy(secret_slot_live_p(Sh)))) of
        true -> 0;
        false -> cipher_to_ctag(ready_slot_cipher(sansiocorectx_suite_id(Ctx), secret_slot_len(Sh)))
    end.

%% True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live.
% -spec sansio_ctx_slots_live_p(sansiocorectx()) -> boolean().
sansio_ctx_slots_live_p(Ctx) ->
    (ready_slot_stag(Ctx) > 0).

%% Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH).
% -spec sansio_build_record(integer(), integer(), string()) -> string().
sansio_build_record(RecType, VerLo, Payload) ->
    Plen = al_len(Payload),
    Sb = strbuf_new(al_wrap((5 + Plen))),
    Sb_1 = strbuf_push_byte_bang(Sb, (RecType band 255)),
    Sb_2 = strbuf_push_byte_bang(Sb_1, 3),
    Sb_3 = strbuf_push_byte_bang(Sb_2, (VerLo band 255)),
    Sb_4 = push_u16_be(Sb_3, Plen),
    Sb_5 = strbuf_push_str_bang(Sb_4, Payload),
    strbuf_to_str(Sb_5).

%% Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12.
% -spec sansio_hkdf_label(integer(), string(), string()) -> string().
sansio_hkdf_label(OutLen, Label, Context) ->
    Full = ("tls13 " ++ Label),
    Sb = strbuf_new(al_wrap((4 + al_wrap((al_len(Full) + al_len(Context)))))),
    Sb_1 = push_u16_be(Sb, OutLen),
    Sb_2 = strbuf_push_byte_bang(Sb_1, al_len(Full)),
    Sb_3 = strbuf_push_str_bang(Sb_2, Full),
    Sb_4 = strbuf_push_byte_bang(Sb_3, al_len(Context)),
    Sb_5 = strbuf_push_str_bang(Sb_4, Context),
    strbuf_to_str(Sb_5).

%% Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)).
% -spec sansio_tls_nonce(string(), integer()) -> string().
sansio_tls_nonce(Iv, Seq) ->
    Sb = strbuf_new(12),
    Sb_1 = strbuf_push_byte_bang(Sb, al_at(Iv, 0)),
    Sb_2 = strbuf_push_byte_bang(Sb_1, al_at(Iv, 1)),
    Sb_3 = strbuf_push_byte_bang(Sb_2, al_at(Iv, 2)),
    Sb_4 = strbuf_push_byte_bang(Sb_3, al_at(Iv, 3)),
    Sb_5 = strbuf_push_byte_bang(Sb_4, (al_at(Iv, 4) bxor ((Seq bsr 56) band 255))),
    Sb_6 = strbuf_push_byte_bang(Sb_5, (al_at(Iv, 5) bxor ((Seq bsr 48) band 255))),
    Sb_7 = strbuf_push_byte_bang(Sb_6, (al_at(Iv, 6) bxor ((Seq bsr 40) band 255))),
    Sb_8 = strbuf_push_byte_bang(Sb_7, (al_at(Iv, 7) bxor ((Seq bsr 32) band 255))),
    Sb_9 = strbuf_push_byte_bang(Sb_8, (al_at(Iv, 8) bxor ((Seq bsr 24) band 255))),
    Sb_10 = strbuf_push_byte_bang(Sb_9, (al_at(Iv, 9) bxor ((Seq bsr 16) band 255))),
    Sb_11 = strbuf_push_byte_bang(Sb_10, (al_at(Iv, 10) bxor ((Seq bsr 8) band 255))),
    Sb_12 = strbuf_push_byte_bang(Sb_11, (al_at(Iv, 11) bxor (Seq band 255))),
    strbuf_to_str(Sb_12).

%% Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
%% Branchless constant-time scan over inner[0..i] tracking the rightmost non-zero byte (ict) and its index (pos).
% local
% -spec strip_inner_ct_loop(string(), integer(), integer(), integer(), integer()) -> {integer(), integer()}.
strip_inner_ct_loop(Inner, I, Found, Ict, Pos) ->
    case (I < 0) of
        true -> al_cons(Ict, Pos);
        false ->
            B = al_at(Inner, I),
            NzM = ((B bor al_wrap((0 - B))) bsr 60),
            Take = ((Found bxor -1) band NzM),
            Nfound = (Found bor Take),
            Nict = ((Take band B) bor ((Take bxor -1) band Ict)),
            Npos = ((Take band I) bor ((Take bxor -1) band Pos)),
            strip_inner_ct_loop(Inner, al_wrap((I - 1)), Nfound, Nict, Npos)
    end.

%% Strictly constant-time RFC 8446 Section 5.4 trailing-zero strip returning (ict . body-len),
%% or (0 . 0) for empty/all-zero inner plaintext (zero secret-dependent branches; CT-taint audited).
% -spec sansio_strip_inner_ct(string()) -> {integer(), integer()}.
sansio_strip_inner_ct(Inner) ->
    N = al_len(Inner),
    case (N =< 0) of
        true -> al_cons(0, 0);
        false -> strip_inner_ct_loop(Inner, al_wrap((N - 1)), 0, 0, 0)
    end.

%% Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero.
% local
% -spec strip_inner(string()) -> {integer(), string()} | nil.
strip_inner(Inner) ->
    P = sansio_strip_inner_ct(Inner),
    case (al_car(P) =:= 0) of
        true -> nil;
        false -> al_cons(al_car(P), al_sub(Inner, 0, al_cdr(P)))
    end.

%% Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure).
% local
% -spec seed_to_ctx_id(string()) -> integer().
seed_to_ctx_id(Seed32) ->
    D = sha256(("AOS-TLS13-CTXID-V1" ++ Seed32)),
    Lo = u32_be_at(D, 0),
    Hi = (u32_be_at(D, 4) band 1048575),
    V = (al_wrap((Hi bsl 32)) bor Lo),
    case (V =< 0) of
        true -> 1;
        false -> V
    end.

%% Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ...
% local
% !unique: Sb: !strbuf
% -spec encode_der_list_loop(list(string()), strbuf()) -> string().
encode_der_list_loop(Ders, Sb) ->
    case (Ders =:= nil orelse Ders =:= []) of
        true -> strbuf_to_str(Sb);
        false -> encode_der_list_loop(al_cdr(Ders), push_lv32(Sb, al_car(Ders)))
    end.

%% Serialize list of certificate DER blobs into one length-prefixed binary blob.
% local
% -spec encode_der_list(list(string())) -> string().
encode_der_list(Ders) ->
    encode_der_list_loop(Ders, push_u16_be(strbuf_new(64), al_len(Ders))).

%% Decode count length-prefixed DER blobs from blob starting at off.
% local
% -spec decode_der_list_loop(string(), integer(), integer(), list(string())) -> result:result(list(string()), string()).
decode_der_list_loop(Blob, Off, Rem, Acc) ->
    case (Rem =< 0) of
        true ->
            case (Off =:= al_len(Blob)) of
                true -> result:ok(lists:reverse(Acc));
                false -> result:err("ERR_STATE")
            end;
        false ->
            Pr = read_lv32(Blob, Off),
            case (Pr =:= nil orelse Pr =:= []) of
                true -> result:err("ERR_STATE");
                false -> decode_der_list_loop(Blob, al_cdr(Pr), al_wrap((Rem - 1)), al_cons(al_car(Pr), Acc))
            end
    end.

%% Decode an encoded DER certificate list blob.
% local
% -spec decode_der_list(string()) -> result:result(list(string()), string()).
decode_der_list(Blob) ->
    case (al_len(Blob) < 2) of
        true -> result:err("ERR_STATE");
        false -> decode_der_list_loop(Blob, 2, acr_tls_crypto:u16_be_at(Blob, 0), nil)
    end.

%% Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake;
%% live pending fragments stay structured on SansIoCoreCtx.hs-frag-pieces (embedded frag-buf stays empty).
% local
% -spec encode_hs_state(hsstate()) -> string().
encode_hs_state(Hs) ->
    CdBlob = encode_der_list(hsstate_cert_ders(Hs)),
    Sb = strbuf_new(256),
    Sb_1 = strbuf_push_byte_bang(Sb, hsstate_stage(Hs)),
    Sb_2 = strbuf_push_byte_bang(
        Sb_1,
        case al_truthy(hsstate_kex_hybrid(Hs)) of
            true -> 1;
            false -> 0
        end
    ),
    Sb_3 = push_u32_be(Sb_2, hsstate_hs_rx_seq(Hs)),
    Sb_4 = push_lv32(Sb_3, hsstate_wrapped_sec(Hs)),
    Sb_5 = push_lv32(Sb_4, hsstate_transcript(Hs)),
    Sb_6 = push_u32_be(Sb_5, 0),
    Sb_7 = push_lv32(Sb_6, hsstate_alpn(Hs)),
    Sb_8 = push_lv32(Sb_7, CdBlob),
    Sb_9 = push_lv32(Sb_8, hsstate_cv_pubkey(Hs)),
    Sb_10 = push_lv32(Sb_9, hsstate_cr_ctx(Hs)),
    strbuf_to_str(Sb_10).

%% Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string.
% local
% -spec encode_hs_blob(slotbag(), hsstate()) -> string().
encode_hs_blob(Bag, Hs) ->
    (encode_slot_bag(72, Bag) ++ encode_hs_state(Hs)).

%% Decode opaque binary HsState string; returns nil on any truncation or framing error.
% local
% -spec decode_hs_state(string()) -> hsstate() | nil.
decode_hs_state(S) ->
    case (al_len(S) < 6) of
        true -> nil;
        false ->
            Stage = al_at(S, 0),
            Hyb = (al_at(S, 1) =:= 1),
            RxSeq = u32_be_at(S, 2),
            P1 = read_lv32(S, 6),
            P2 = case (P1 =:= nil orelse P1 =:= []) of
                true -> nil;
                false -> read_lv32(S, al_cdr(P1))
            end,
            P3 = case (P2 =:= nil orelse P2 =:= []) of
                true -> nil;
                false -> read_lv32(S, al_cdr(P2))
            end,
            P4 = case (P3 =:= nil orelse P3 =:= []) of
                true -> nil;
                false -> read_lv32(S, al_cdr(P3))
            end,
            P5 = case (P4 =:= nil orelse P4 =:= []) of
                true -> nil;
                false -> read_lv32(S, al_cdr(P4))
            end,
            P6 = case (P5 =:= nil orelse P5 =:= []) of
                true -> nil;
                false -> read_lv32(S, al_cdr(P5))
            end,
            P7 = case (P6 =:= nil orelse P6 =:= []) of
                true -> nil;
                false -> read_lv32(S, al_cdr(P6))
            end,
            case ((P1 =:= nil orelse P1 =:= []) orelse
                (P2 =:= nil orelse P2 =:= []) orelse
                (P3 =:= nil orelse P3 =:= []) orelse
                (P4 =:= nil orelse P4 =:= []) orelse
                (P5 =:= nil orelse P5 =:= []) orelse
                (P6 =:= nil orelse P6 =:= []) orelse
                (P7 =:= nil orelse P7 =:= []) orelse
                (not (al_cdr(P7) =:= al_len(S)))) of
                true -> nil;
                false ->
                    case decode_der_list(al_car(P5)) of
                        _ -> nil;
                        _ -> Fl = al_len(al_car(P3)),
                        make_hsstate(
                            Stage,
                            Hyb,
                            RxSeq,
                            al_car(P1),
                            al_car(P2),
                            case (Fl =:= 0) of
                                true -> nil;
                                false -> [al_car(P3)]
                            end,
                            Fl,
                            al_car(P4),
                            ders,
                            al_car(P6),
                            al_car(P7)
                        );
                        _ -> nil
                    end
            end
    end.

%% Decode 34-byte 'H' SlotBag + HsState from ctx.hs-state; returns nil on any error.
% local
% -spec decode_hs_blob(string()) -> {slotbag(), hsstate()} | nil.
decode_hs_blob(S) ->
    Bag = decode_slot_bag(S, 72),
    case (Bag =:= nil orelse Bag =:= []) of
        true -> nil;
        false ->
            Hs = decode_hs_state(al_sub(S, 34, al_len(S))),
            case (Hs =:= nil orelse Hs =:= []) of
                true -> nil;
                false -> al_cons(Bag, Hs)
            end
    end.

%% Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body.
% local
% -spec hs_msg(integer(), string()) -> string().
hs_msg(Typ, Body) ->
    Sb = strbuf_new(al_wrap((4 + al_len(Body)))),
    Sb_1 = strbuf_push_byte_bang(Sb, (Typ band 255)),
    Sb_2 = push_u24_be(Sb_1, al_len(Body)),
    Sb_3 = strbuf_push_str_bang(Sb_2, Body),
    strbuf_to_str(Sb_3).

%% Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body).
% local
% -spec tls_ext(integer(), string()) -> string().
tls_ext(Typ, Body) ->
    Sb = strbuf_new(al_wrap((4 + al_len(Body)))),
    Sb_1 = push_u16_be(Sb, Typ),
    Sb_2 = push_u16_be(Sb_1, al_len(Body)),
    Sb_3 = strbuf_push_str_bang(Sb_2, Body),
    strbuf_to_str(Sb_3).

%% True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3).
% local
% -spec sni_is_dns_p(string()) -> boolean().
sni_is_dns_p(Sni) ->
    case (al_len(Sni) =:= 0) of
        true -> nil;
        false ->
            case x509_ext:x509_parse_ip_bytes(Sni) of
                _ -> nil;
                _ -> true;
                _ -> nil
            end
    end.

%% Build server_name (0x0000) extension for DNS hostname sni, or "" for empty/IP literal.
% local
% -spec build_sni_ext(string()) -> string().
build_sni_ext(Sni) ->
    case (not al_truthy(sni_is_dns_p(Sni))) of
        true -> "";
        false ->
            Hl = al_len(Sni),
            Sb = strbuf_new(al_wrap((5 + Hl))),
            Sb_1 = push_u16_be(Sb, al_wrap((3 + Hl))),
            Sb_2 = strbuf_push_byte_bang(Sb_1, 0),
            Sb_3 = push_u16_be(Sb_2, Hl),
            Sb_4 = strbuf_push_str_bang(Sb_3, Sni),
            tls_ext(0, strbuf_to_str(Sb_4))
    end.

%% Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty.
% local
% -spec build_alpn_ext(string()) -> string().
build_alpn_ext(Alpn) ->
    Al = al_len(Alpn),
    case ((Al =< 0) orelse (Al > 255)) of
        true -> "";
        false ->
            Sb = strbuf_new(al_wrap((3 + Al))),
            Sb_1 = push_u16_be(Sb, al_wrap((1 + Al))),
            Sb_2 = strbuf_push_byte_bang(Sb_1, Al),
            Sb_3 = strbuf_push_str_bang(Sb_2, Alpn),
            tls_ext(16, strbuf_to_str(Sb_3))
    end.

%% Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA.
% local
% -spec build_sigalgs_ext() -> string().
build_sigalgs_ext() ->
    Sb = strbuf_new(22),
    Sb_1 = push_u16_be(Sb, 20),
    Sb_2 = push_u16_be(Sb_1, 2055),
    Sb_3 = push_u16_be(Sb_2, 1027),
    Sb_4 = push_u16_be(Sb_3, 1283),
    Sb_5 = push_u16_be(Sb_4, 1539),
    Sb_6 = push_u16_be(Sb_5, 2052),
    Sb_7 = push_u16_be(Sb_6, 2053),
    Sb_8 = push_u16_be(Sb_7, 2054),
    Sb_9 = push_u16_be(Sb_8, 2308),
    Sb_10 = push_u16_be(Sb_9, 2309),
    Sb_11 = push_u16_be(Sb_10, 2310),
    tls_ext(13, strbuf_to_str(Sb_11)).

%% Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange).
% local
% -spec encode_key_share_entry(integer(), string()) -> string().
encode_key_share_entry(Grp, Share) ->
    Sb = strbuf_new(al_wrap((4 + al_len(Share)))),
    Sb_1 = push_u16_be(Sb, Grp),
    Sb_2 = push_u16_be(Sb_1, al_len(Share)),
    Sb_3 = strbuf_push_str_bang(Sb_2, Share),
    strbuf_to_str(Sb_3).

%% Build RFC 8446 ClientHello (CH1 when sel-grp == 0; HRR CH2 with sel-grp key share & optional cookie).
%% kex-policy: 0 = hybrid-preferred (X25519MLKEM768 + X25519), 1 = hybrid-only, 2 = classic X25519-only.
% local
% -spec build_client_hello_opts(string(), string(), string(), integer(), string(), string(), integer(), string()) -> string().
build_client_hello_opts(ChRand, HybShare, XShare, KexPolicy, Sni, Alpn, SelGrp, Cookie) ->
    GroupsBody = case (KexPolicy =:= 1) of
        true -> (acr_tls_crypto:bytes_u16_be(2) ++ acr_tls_crypto:bytes_u16_be(grp_x25519_mlkem768()));
        false -> case (KexPolicy =:= 2) of
            true -> (acr_tls_crypto:bytes_u16_be(2) ++ acr_tls_crypto:bytes_u16_be(grp_x25519()));
            false -> (acr_tls_crypto:bytes_u16_be(4) ++ (acr_tls_crypto:bytes_u16_be(grp_x25519_mlkem768()) ++ acr_tls_crypto:bytes_u16_be(grp_x25519())))
        end
    end,
    KsEntries = case ((SelGrp =:= grp_x25519()) orelse (KexPolicy =:= 2)) of
        true -> encode_key_share_entry(grp_x25519(), XShare);
        false -> case ((SelGrp =:= grp_x25519_mlkem768()) orelse (KexPolicy =:= 1)) of
            true -> encode_key_share_entry(grp_x25519_mlkem768(), HybShare);
            false -> (encode_key_share_entry(grp_x25519_mlkem768(), HybShare) ++ encode_key_share_entry(grp_x25519(), XShare))
        end
    end,
    KsBody = (acr_tls_crypto:bytes_u16_be(al_len(KsEntries)) ++ KsEntries),
    CkExt = case (al_len(Cookie) =:= 0) of
        true -> "";
        false -> tls_ext(44, (acr_tls_crypto:bytes_u16_be(al_len(Cookie)) ++ Cookie))
    end,
    SvBody = (bytes_byte(2) ++ (bytes_byte(3) ++ bytes_byte(4))),
    Exts = (build_sni_ext(Sni) ++ (tls_ext(43, SvBody) ++ (tls_ext(10, GroupsBody) ++ (tls_ext(51, KsBody) ++ (CkExt ++ (build_sigalgs_ext() ++ build_alpn_ext(Alpn))))))),
    Sb = strbuf_new(al_wrap((64 + al_len(Exts)))),
    Sb_1 = strbuf_push_byte_bang(Sb, 3),
    Sb_2 = strbuf_push_byte_bang(Sb_1, 3),
    Sb_3 = strbuf_push_str_bang(Sb_2, ChRand),
    Sb_4 = strbuf_push_byte_bang(Sb_3, 0),
    Sb_5 = push_u16_be(Sb_4, 6),
    Sb_6 = push_u16_be(Sb_5, sansio_cs_aes128_gcm()),
    Sb_7 = push_u16_be(Sb_6, sansio_cs_aes256_gcm()),
    Sb_8 = push_u16_be(Sb_7, sansio_cs_chacha20()),
    Sb_9 = strbuf_push_byte_bang(Sb_8, 1),
    Sb_10 = strbuf_push_byte_bang(Sb_9, 0),
    Sb_11 = push_u16_be(Sb_10, al_len(Exts)),
    Sb_12 = strbuf_push_str_bang(Sb_11, Exts),
    hs_msg(1, strbuf_to_str(Sb_12)).

%% Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed).
% local
% -spec build_client_hello(string(), string(), string(), integer(), string(), string()) -> string().
build_client_hello(ChRand, HybShare, XShare, KexPolicy, Sni, Alpn) ->
    build_client_hello_opts(ChRand, HybShare, XShare, KexPolicy, Sni, Alpn, 0, "").

%% Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation).
% local
% -spec parse_exts_loop(string(), integer(), integer(), #{integer() => string()}) -> #{integer() => string()} | nil.
parse_exts_loop(S, Pos, End, Acc) ->
    case (Pos =:= End) of
        true -> Acc;
        false -> case (al_wrap((Pos + 4)) > End) of
            true -> nil;
            false -> Et = acr_tls_crypto:u16_be_at(S, Pos),
            El = acr_tls_crypto:u16_be_at(S, al_wrap((Pos + 2))),
            Vs = al_wrap((Pos + 4)),
            Ve = al_wrap((Vs + El)),
            case ((Ve > End) orelse maps:is_key(Et, Acc)) of
                true -> nil;
                false -> parse_exts_loop(S, Ve, End, al_put(Acc, Et, al_sub(S, Vs, Ve)))
            end
        end
    end.

%% Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s).
% local
% -spec parse_exts_exact(string(), integer()) -> #{integer() => string()} | nil.
parse_exts_exact(S, Off) ->
    N = al_len(S),
    case (al_wrap((Off + 2)) > N) of
        true -> nil;
        false ->
            El = acr_tls_crypto:u16_be_at(S, Off),
            St = al_wrap((Off + 2)),
            En = al_wrap((St + El)),
            case (not (En =:= N)) of
                true -> nil;
                false -> parse_exts_loop(S, St, En, #{})
            end
    end.

%% RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel = SHA-256("HelloRetryRequest").
% local
% -spec hrr_magic_random() -> string().
hrr_magic_random() ->
    acr_tls_crypto:tls_hash(32, "HelloRetryRequest").

%% True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel.
% local
% -spec server_random_bad_p(string()) -> boolean().
server_random_bad_p(Rnd) ->
    ((not (al_len(Rnd) =:= 32)) orelse
        (Rnd =:= hrr_magic_random()) orelse
        ((al_sub(Rnd, 24, 31) =:= "DOWNGRD") andalso
            ((al_at(Rnd, 31) =:= 0) orelse (al_at(Rnd, 31) =:= 1)))).

make_parsedhrr(Cipher, Group, Cookie) -> #parsedhrr{cipher = Cipher, group = Group, cookie = Cookie}.
parsedhrr_p(X) -> is_record(X, parsedhrr).
parsedhrr_cipher(#parsedhrr{cipher = Val}) -> Val.
parsedhrr_with_cipher(Rec, Val) -> Rec#parsedhrr{cipher = Val}.
parsedhrr_group(#parsedhrr{group = Val}) -> Val.
parsedhrr_with_group(Rec, Val) -> Rec#parsedhrr{group = Val}.
parsedhrr_cookie(#parsedhrr{cookie = Val}) -> Val.
parsedhrr_with_cookie(Rec, Val) -> Rec#parsedhrr{cookie = Val}.

%% Parse and validate an RFC 8446 Section 4.1.4 HelloRetryRequest against kex-policy, or nil.
% local
% -spec parse_hrr(string(), integer()) -> parsedhrr() | nil.
parse_hrr(Msg, KexPolicy) ->
    N = al_len(Msg),
    case ((N < 42) orelse
        (not (al_at(Msg, 0) =:= 2)) orelse
        (not (al_wrap((4 + acr_tls_crypto:u24_be_at(Msg, 1))) =:= N)) orelse
        (not (al_at(Msg, 4) =:= 3)) orelse
        (not (al_at(Msg, 5) =:= 3))) of
        true -> nil;
        false ->
            Rnd = al_sub(Msg, 6, 38),
            SidLen = al_at(Msg, 38),
            CsOff = al_wrap((39 + SidLen)),
            case ((not (Rnd =:= hrr_magic_random())) orelse
                (not (SidLen =:= 0)) orelse
                (al_wrap((CsOff + 3)) > N)) of
                true -> nil;
                false ->
                    Cipher = acr_tls_crypto:u16_be_at(Msg, CsOff),
                    Comp = al_at(Msg, al_wrap((CsOff + 2))),
                    Exts = parse_exts_exact(Msg, al_wrap((CsOff + 3))),
                    case ((not (Comp =:= 0)) orelse
                        (cipher_to_ctag(Cipher) =:= 0) orelse
                        (Exts =:= nil orelse Exts =:= []) orelse
                        (not maps:is_key(43, Exts))) of
                        true -> nil;
                        false ->
                            Sv = maps:get(43, Exts, nil),
                            HasKs = maps:is_key(51, Exts),
                            HasCk = maps:is_key(44, Exts),
                            ExpN = al_wrap((1 + al_wrap((case al_truthy(HasKs) of
    true -> 1;
    false -> 0
end + case al_truthy(HasCk) of
    true -> 1;
    false -> 0
end)))),
                            SvOk = ((al_len(Sv) =:= 2) andalso (al_at(Sv, 0) =:= 3) andalso (al_at(Sv, 1) =:= 4)),
                            Grp = case al_truthy(HasKs) of
                                true ->
                                    Ks = maps:get(51, Exts, nil),
                                    case (al_len(Ks) =:= 2) of
                                        true -> acr_tls_crypto:u16_be_at(Ks, 0);
                                        false -> -1
                                    end;
                                false -> 0
                            end,
                            GrpOk = ((Grp =:= 0) orelse
                                ((not (KexPolicy =:= 2)) andalso (Grp =:= grp_x25519_mlkem768())) orelse
                                ((not (KexPolicy =:= 1)) andalso (Grp =:= grp_x25519()))),
                            Ck = case al_truthy(HasCk) of
                                true ->
                                    Cb = maps:get(44, Exts, nil),
                                    case ((al_len(Cb) >= 3) andalso (al_wrap((2 + acr_tls_crypto:u16_be_at(Cb, 0))) =:= al_len(Cb))) of
                                        true -> al_sub(Cb, 2, al_len(Cb));
                                        false -> nil
                                    end;
                                false -> ""
                            end,
                            case ((not al_truthy(SvOk)) orelse
                                (not al_truthy(GrpOk)) orelse
                                (Ck =:= nil orelse Ck =:= []) orelse
                                (not (al_len(Exts) =:= ExpN)) orelse
                                ((not al_truthy(HasKs)) andalso (not al_truthy(HasCk)))) of
                                true -> nil;
                                false -> make_parsedhrr(Cipher, Grp, Ck)
                            end
                    end
            end
    end.

%% Parse RFC 8446 Section 4.3.2 CertificateRequest (msg_type = 13), returning (ctx . offers-ed25519) or nil.
% local
% -spec parse_cert_req(string()) -> {string(), boolean()} | nil.
parse_cert_req(Msg) ->
    N = al_len(Msg),
    case ((N < 7) orelse
        (not (al_at(Msg, 0) =:= 13)) orelse
        (not (al_wrap((4 + acr_tls_crypto:u24_be_at(Msg, 1))) =:= N))) of
        true -> nil;
        false ->
            Clen = al_at(Msg, 4),
            Eoff = al_wrap((5 + Clen)),
            case (al_wrap((Eoff + 2)) > N) of
                true -> nil;
                false ->
                    Exts = parse_exts_exact(Msg, Eoff),
                    case ((Exts =:= nil orelse Exts =:= []) orelse (not maps:is_key(13, Exts))) of
                        true -> nil;
                        false ->
                            Sa = maps:get(13, Exts, nil),
                            Sal = al_len(Sa),
                            case ((Sal < 4) orelse
                                (not (al_wrap((2 + acr_tls_crypto:u16_be_at(Sa, 0))) =:= Sal)) orelse
                                (not ((Sal band 1) =:= 0))) of
                                true -> nil;
                                false -> al_cons(al_sub(Msg, 5, Eoff), u16_list_has_p(Sa, 2, Sal, 2055))
                            end
                    end
            end
    end.

%% True iff big-endian u16 array s[i..end) contains target.
% local
% -spec u16_list_has_p(string(), integer(), integer(), integer()) -> boolean().
u16_list_has_p(S, I, End, Target) ->
    case (I >= End) of
        true -> nil;
        false -> case (acr_tls_crypto:u16_be_at(S, I) =:= Target) of
            true -> true;
            false -> u16_list_has_p(S, al_wrap((I + 2)), End, Target)
        end
    end.

make_parsedsh(Cipher, Group, Share) -> #parsedsh{cipher = Cipher, group = Group, share = Share}.
parsedsh_p(X) -> is_record(X, parsedsh).
parsedsh_cipher(#parsedsh{cipher = Val}) -> Val.
parsedsh_with_cipher(Rec, Val) -> Rec#parsedsh{cipher = Val}.
parsedsh_group(#parsedsh{group = Val}) -> Val.
parsedsh_with_group(Rec, Val) -> Rec#parsedsh{group = Val}.
parsedsh_share(#parsedsh{share = Val}) -> Val.
parsedsh_with_share(Rec, Val) -> Rec#parsedsh{share = Val}.

%% Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy.
% local
% -spec parse_server_hello(string(), integer()) -> parsedsh() | nil.
parse_server_hello(Msg, KexPolicy) ->
    N = al_len(Msg),
    case ((N < 42) orelse
        (not (al_at(Msg, 0) =:= 2)) orelse
        (not (al_wrap((4 + acr_tls_crypto:u24_be_at(Msg, 1))) =:= N)) orelse
        (not (al_at(Msg, 4) =:= 3)) orelse
        (not (al_at(Msg, 5) =:= 3))) of
        true -> nil;
        false ->
            Rnd = al_sub(Msg, 6, 38),
            SidLen = al_at(Msg, 38),
            CsOff = al_wrap((39 + SidLen)),
            case (al_truthy(server_random_bad_p(Rnd)) orelse
                (not (SidLen =:= 0)) orelse
                (al_wrap((CsOff + 3)) > N)) of
                true -> nil;
                false ->
                    Cipher = acr_tls_crypto:u16_be_at(Msg, CsOff),
                    Comp = al_at(Msg, al_wrap((CsOff + 2))),
                    Exts = parse_exts_exact(Msg, al_wrap((CsOff + 3))),
                    case ((not (Comp =:= 0)) orelse
                        (cipher_to_ctag(Cipher) =:= 0) orelse
                        (Exts =:= nil orelse Exts =:= []) orelse
                        (not (al_len(Exts) =:= 2)) orelse
                        (not maps:is_key(43, Exts)) orelse
                        (not maps:is_key(51, Exts))) of
                        true -> nil;
                        false ->
                            Sv = maps:get(43, Exts, nil),
                            Ks = maps:get(51, Exts, nil),
                            case ((not (al_len(Sv) =:= 2)) orelse
                                (not (al_at(Sv, 0) =:= 3)) orelse
                                (not (al_at(Sv, 1) =:= 4)) orelse
                                (al_len(Ks) < 4)) of
                                true -> nil;
                                false ->
                                    Grp = acr_tls_crypto:u16_be_at(Ks, 0),
                                    Klen = acr_tls_crypto:u16_be_at(Ks, 2),
                                    Share = case (al_wrap((4 + Klen)) =:= al_len(Ks)) of
                                        true -> al_sub(Ks, 4, al_len(Ks));
                                        false -> ""
                                    end,
                                    case ((not (KexPolicy =:= 2)) andalso
                                        (Grp =:= grp_x25519_mlkem768()) andalso
                                        (Klen =:= 1120) andalso
                                        (al_len(Share) =:= 1120)) of
                                        true -> make_parsedsh(Cipher, Grp, Share);
                                        false -> case ((not (KexPolicy =:= 1)) andalso
                                            (Grp =:= grp_x25519()) andalso
                                            (Klen =:= 32) andalso
                                            (al_len(Share) =:= 32)) of
                                            true -> make_parsedsh(Cipher, Grp, Share);
                                            false -> nil
                                        end
                                    end
                            end
                    end
            end
    end.

%% Parse EncryptedExtensions (msg_type = 8), returning selected ALPN ("" when absent) or nil on violation.
% local
% -spec parse_encrypted_exts(string(), string()) -> string() | nil.
parse_encrypted_exts(Msg, OfferedAlpn) ->
    N = al_len(Msg),
    case ((N < 6) orelse
        (not (al_at(Msg, 0) =:= 8)) orelse
        (not (al_wrap((4 + acr_tls_crypto:u24_be_at(Msg, 1))) =:= N))) of
        true -> nil;
        false ->
            Exts = parse_exts_exact(Msg, 4),
            case (Exts =:= nil orelse Exts =:= []) of
                true -> nil;
                false ->
                    HasSni = maps:is_key(0, Exts),
                    HasGrp = maps:is_key(10, Exts),
                    HasAlpn = maps:is_key(16, Exts),
                    ExpectedN = al_wrap((case al_truthy(HasSni) of
    true -> 1;
    false -> 0
end + al_wrap((case al_truthy(HasGrp) of
    true -> 1;
    false -> 0
end + case al_truthy(HasAlpn) of
    true -> 1;
    false -> 0
end)))),
                    SniOk = ((not al_truthy(HasSni)) orelse (maps:get(0, Exts, nil) =:= "")),
                    GrpOk = case (not al_truthy(HasGrp)) of
                        AlOr_1 when AlOr_1 =/= nil, AlOr_1 =/= false -> AlOr_1;
                        _ ->
                            begin
                                G = maps:get(10, Exts, nil),
                                Gl = al_len(G),
                                ((Gl >= 4) andalso
                                    ((Gl band 1) =:= 0) andalso
                                    (acr_tls_crypto:u16_be_at(G, 0) =:= al_wrap((Gl - 2))))
                            end
                    end,
                    case ((not (al_len(Exts) =:= ExpectedN)) orelse (not al_truthy(SniOk)) orelse (not al_truthy(GrpOk))) of
                        true -> nil;
                        false -> case (not al_truthy(HasAlpn)) of
                            true -> "";
                            false -> Ab = maps:get(16, Exts, nil),
                            An = al_len(Ab),
                            case ((An < 4) orelse (not (acr_tls_crypto:u16_be_at(Ab, 0) =:= al_wrap((An - 2))))) of
                                true -> nil;
                                false ->
                                    Nl = al_at(Ab, 2),
                                    case ((Nl =< 0) orelse (not (al_wrap((3 + Nl)) =:= An))) of
                                        true -> nil;
                                        false ->
                                            Sel = al_sub(Ab, 3, An),
                                            case ((al_len(OfferedAlpn) > 0) andalso (Sel =:= OfferedAlpn)) of
                                                true -> Sel;
                                                false -> nil
                                            end
                                    end
                            end
                        end
                    end
            end
    end.

%% Parse RFC 8446 Section 4.4.2 certificate_list entries, enforcing count, byte cap, and empty cert exts.
% local
% -spec parse_cert_entries(string(), integer(), integer(), integer(), integer(), list(string())) -> list(string()) | nil.
parse_cert_entries(S, Pos, End, Cnt, Tot, Acc) ->
    case (Pos =:= End) of
        true -> case (Acc =:= nil orelse Acc =:= []) of
            true -> nil;
            false -> lists:reverse(Acc)
        end;
        false -> case ((Cnt >= max_classical_certs()) orelse (al_wrap((Pos + 3)) > End)) of
            true -> nil;
            false -> Clen = acr_tls_crypto:u24_be_at(S, Pos),
            Cs = al_wrap((Pos + 3)),
            Ce = al_wrap((Cs + Clen)),
            case ((Clen =< 0) orelse
                (al_wrap((Ce + 2)) > End) orelse
                (al_wrap((Tot + Clen)) > max_cert_chain_bytes())) of
                true -> nil;
                false ->
                    ExtLen = acr_tls_crypto:u16_be_at(S, Ce),
                    case (not (ExtLen =:= 0)) of
                        true -> nil;
                        false ->
                            parse_cert_entries(
                                S,
                                al_wrap((Ce + 2)),
                                End,
                                al_wrap((Cnt + 1)),
                                al_wrap((Tot + Clen)),
                                al_cons(al_sub(S, Cs, Ce), Acc)
                            )
                    end
            end
        end
    end.

%% Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil.
% local
% -spec parse_cert_msg(string()) -> list(string()) | nil.
parse_cert_msg(Msg) ->
    N = al_len(Msg),
    case ((N < 8) orelse
        (not (al_at(Msg, 0) =:= 11)) orelse
        (not (al_wrap((4 + acr_tls_crypto:u24_be_at(Msg, 1))) =:= N)) orelse
        (not (al_at(Msg, 4) =:= 0))) of
        true -> nil;
        false ->
            ListLen = acr_tls_crypto:u24_be_at(Msg, 5),
            case ((ListLen =< 0) orelse (not (al_wrap((8 + ListLen)) =:= N))) of
                true -> nil;
                false -> parse_cert_entries(Msg, 8, N, 0, 0, nil)
            end
    end.

%% Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil.
% local
% -spec parse_cert_verify_msg(string()) -> {integer(), string()} | nil.
parse_cert_verify_msg(Msg) ->
    N = al_len(Msg),
    case ((N < 8) orelse
        (not (al_at(Msg, 0) =:= 15)) orelse
        (not (al_wrap((4 + acr_tls_crypto:u24_be_at(Msg, 1))) =:= N))) of
        true -> nil;
        false ->
            Scheme = acr_tls_crypto:u16_be_at(Msg, 4),
            Slen = acr_tls_crypto:u16_be_at(Msg, 6),
            case ((Slen =< 0) orelse (not (al_wrap((8 + Slen)) =:= N))) of
                true -> nil;
                false -> al_cons(Scheme, al_sub(Msg, 8, N))
            end
    end.

%% Convert a positive BigInt RSA modulus to canonical big-endian bytes of exact width ceil(bits/8).
% local
% -spec rsa_modulus_bytes(integer(), integer()) -> string() | nil.
rsa_modulus_bytes(N, Bits) ->
    W = (al_wrap((Bits + 7)) bsr 3),
    case (W =< 0) of
        true -> nil;
        false ->
            case x509_crypto:uint_to_bytes_be(N, W) of
                _ -> b;
                _ -> nil;
                _ -> nil
            end
    end.

%% Extract canonical AOSN1-PK-V1 (kind-str, raw-key-bytes, exponent) from an X509PublicKey.
% local
% -spec spki_pin_tuple(x509_ext:x509publickey()) -> {string(), string(), integer()} | nil.
spki_pin_tuple(Pub) ->
    case Pub of
        _ -> case (al_len(k) =:= 32) of
            true -> al_vec(["ed25519", k, 0]);
            false -> nil
        end;
        _ -> case ((curve =:= p256) andalso (al_len(pt) =:= 65)) of
            true -> al_vec(["p256", pt, 0]);
            false -> nil
        end;
        _ -> case ((e < 3) orelse (e > 4294967295)) of
            true -> nil;
            false ->
                Ei = trunc(al_f64(e)),
                Nb = rsa_modulus_bytes(n, bits),
                case ((Nb =:= nil orelse Nb =:= []) orelse ((Ei band 1) =:= 0)) of
                    true -> nil;
                    false -> al_vec(["rsa", Nb, Ei])
                end
        end;
        _ -> case ((e < 3) orelse (e > 4294967295)) of
            true -> nil;
            false ->
                Ei_1 = trunc(al_f64(e)),
                Nb_1 = rsa_modulus_bytes(n, bits),
                case ((Nb_1 =:= nil orelse Nb_1 =:= []) orelse ((Ei_1 band 1) =:= 0)) of
                    true -> nil;
                    false -> al_vec(["rsa", Nb_1, Ei_1])
                end
        end;
        _ -> Ks = case (lvl =:= 44) of
            true -> "mldsa44";
            false -> case (lvl =:= 65) of
                true -> "mldsa65";
                false -> case (lvl =:= 87) of
                    true -> "mldsa87";
                    false -> ""
                end
            end
        end,
        case ((al_len(Ks) > 0) andalso (al_len(k) =:= x509_pqc:mldsa_pk_len(lvl))) of
            true -> al_vec([Ks, k, 0]);
            false -> nil
        end;
        _ -> nil;
        _ -> nil
    end.

%% Compute exact AOSN1-PK-V1 32-byte key pin matching os_net_tls_host:
%% SHA-256("AOSN1-PK-V1" || u16_le(len(kind)) || kind || u16_le(len(key)) || key || u64_le(exp)).
% -spec sansio_x509_pubkey_pin(x509_ext:x509publickey()) -> result:result(string(), string()).
sansio_x509_pubkey_pin(Pub) ->
    Tup = spki_pin_tuple(Pub),
    case (Tup =:= nil orelse Tup =:= []) of
        true -> result:err("ERR_ARG");
        false ->
            Ks = al_at(Tup, 0),
            Kb = al_at(Tup, 1),
            Exp = al_at(Tup, 2),
            Sb = strbuf_new(al_wrap((23 + al_wrap((al_len(Ks) + al_len(Kb)))))),
            Sb_1 = strbuf_push_str_bang(Sb, "AOSN1-PK-V1"),
            Sb_2 = push_u16_le(Sb_1, al_len(Ks)),
            Sb_3 = strbuf_push_str_bang(Sb_2, Ks),
            Sb_4 = push_u16_le(Sb_3, al_len(Kb)),
            Sb_5 = strbuf_push_str_bang(Sb_4, Kb),
            Sb_6 = push_u64_le(Sb_5, Exp),
            result:ok(sha256(strbuf_to_str(Sb_6)))
    end.

%% Return non-empty canonical leaf public key bytes for K15 consistency checks.
% local
% -spec spki_canonical_bytes(x509_ext:x509publickey()) -> string().
spki_canonical_bytes(Pub) ->
    case Pub of
        _ -> k;
        _ -> pt;
        _ -> Nb = rsa_modulus_bytes(n, bits),
        case (Nb =:= nil orelse Nb =:= []) of
            true -> "";
            false -> Nb
        end;
        _ -> Nb_1 = rsa_modulus_bytes(n, bits),
        case (Nb_1 =:= nil orelse Nb_1 =:= []) of
            true -> "";
            false -> Nb_1
        end;
        _ -> k;
        _ -> "";
        _ -> nil
    end.

%% Check whether 32-byte pin matches any 32-byte entry in pins using constant-time equality.
% local
% -spec pin_matches_any_p(string(), list(string())) -> boolean().
pin_matches_any_p(Pin, Pins) ->
    case (Pins =:= nil orelse Pins =:= []) of
        true -> nil;
        false -> case ((al_len(Pin) =:= 32) andalso
            (al_len(al_car(Pins)) =:= 32) andalso
            al_truthy(acr_tls_crypto:bytes_ct_eq(Pin, al_car(Pins)))) of
            true -> true;
            false -> pin_matches_any_p(Pin, al_cdr(Pins))
        end
    end.

%% Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding.
% local
% -spec verify_server_cv(integer(), string(), x509_ext:x509publickey(), string()) -> boolean().
verify_server_cv(Scheme, Sig, Pub, ThCert) ->
    CvMsg = ("                                                                " ++ ("TLS 1.3, server CertificateVerify" ++ (bytes_byte(0) ++ ThCert))),
    Salg = case (Scheme =:= 2055) of
        true -> x509_ext:make_sigalg("", ed25519, nil);
        false -> case (Scheme =:= 1027) of
            true -> x509_ext:make_sigalg("", 'ecdsa-sha256', nil);
            false -> case (Scheme =:= 1283) of
                true -> x509_ext:make_sigalg("", 'ecdsa-sha384', nil);
                false -> case (Scheme =:= 1539) of
                    true -> x509_ext:make_sigalg("", 'ecdsa-sha512', nil);
                    false -> case (Scheme =:= 2052) of
                        true -> x509_ext:make_sigalg("", 'rsa-pss', x509_ext:make_pssparams(sha256, sha256, 32));
                        false -> case (Scheme =:= 2053) of
                            true -> x509_ext:make_sigalg("", 'rsa-pss', x509_ext:make_pssparams(sha384, sha384, 48));
                            false -> case (Scheme =:= 2054) of
                                true -> x509_ext:make_sigalg("", 'rsa-pss', x509_ext:make_pssparams(sha512, sha512, 64));
                                false -> case (Scheme =:= 2308) of
                                    true -> x509_ext:make_sigalg("", mldsa44, nil);
                                    false -> case (Scheme =:= 2309) of
                                        true -> x509_ext:make_sigalg("", mldsa65, nil);
                                        false -> case (Scheme =:= 2310) of
                                            true -> x509_ext:make_sigalg("", mldsa87, nil);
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
    end,
    CurveOk = case Pub of
        _ -> case (Scheme =:= 1027) of
            true -> (curve =:= p256);
            false -> case (Scheme =:= 1283) of
                true -> (curve =:= p384);
                false -> case (Scheme =:= 1539) of
                    true -> (curve =:= p521);
                    false -> nil
                end
            end
        end;
        _ -> true
    end,
    case ((Salg =:= nil orelse Salg =:= []) orelse (not al_truthy(CurveOk))) of
        true -> nil;
        false ->
            case x509_verify:x509_verify_signature(CvMsg, Salg, Sig, Pub, 2048, nil) of
                _ -> ok;
                _ -> nil;
                _ -> nil
            end
    end.

%% Parse a list of raw DER certificates strictly via lib/x509.aln, capping Unix timestamps at RFC 5280 year 9999.
% local
% -spec parse_der_certs_loop(list(string()), list(x509_ext:x509cert())) -> a__p().
parse_der_certs_loop(Ders, Acc) ->
    Result_1 = case (Ders =:= nil orelse Ders =:= []) of
        true -> lists:reverse(Acc);
        false ->
            case x509:x509_parse_der(al_car(Ders)) of
                _ -> nil;
                _ -> Nb = x509_ext:x509cert_not_before_unix(cert),
                Na = x509_ext:x509cert_not_after_unix(cert),
                case ((Nb < 0) orelse
                    (Na < 0) orelse
                    (Nb > Na) orelse
                    (Nb > 253402300799) orelse
                    (Na > 253402300799)) of
                    true -> nil;
                    false -> parse_der_certs_loop(al_cdr(Ders), al_cons(cert, Acc))
                end;
                _ -> nil
            end
    end,
    al_assert(al_truthy(['xext/x509cert']), "ensures"),
    Result_1.

%% True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap).
% local
% -spec any_mldsa_cert_p(list(x509_ext:x509cert())) -> boolean().
any_mldsa_cert_p(Cs) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> nil;
        false ->
            IsPq = case x509_ext:x509cert_spki(al_car(Cs)) of
                _ -> true;
                _ -> nil
            end,
            case al_truthy(IsPq) of
                true -> true;
                false -> any_mldsa_cert_p(al_cdr(Cs))
            end
    end.

%% Sum raw DER byte lengths across a list of DER strings.
% local
% -spec sum_der_bytes(list(string()), integer()) -> integer().
sum_der_bytes(Ders, Acc) ->
    case (Ders =:= nil orelse Ders =:= []) of
        true -> Acc;
        false -> sum_der_bytes(al_cdr(Ders), al_wrap((Acc + al_len(al_car(Ders)))))
    end.

%% Project (not-before-ms . not-after-ms) bounds for every certificate in a list.
% local
% -spec certs_to_bounds_ms(list(x509_ext:x509cert()), list({integer(), integer()})) -> list({integer(), integer()}).
certs_to_bounds_ms(Cs, Acc) ->
    case (Cs =:= nil orelse Cs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            C0 = al_car(Cs),
            Nb = al_wrap((x509_ext:x509cert_not_before_unix(C0) * 1000)),
            Na = al_wrap((x509_ext:x509cert_not_after_unix(C0) * 1000)),
            certs_to_bounds_ms(al_cdr(Cs), al_cons(al_cons(Nb, Na), Acc))
    end.

%% Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds.
% local
% -spec bounds_cover_interval_p(list({integer(), integer()}), integer(), integer()) -> boolean().
bounds_cover_interval_p(Bounds, LoMs, HiMs) ->
    case (Bounds =:= nil orelse Bounds =:= []) of
        true -> true;
        false -> case ((LoMs < al_car(al_car(Bounds))) orelse (HiMs > al_cdr(al_car(Bounds)))) of
            true -> nil;
            false -> bounds_cover_interval_p(al_cdr(Bounds), LoMs, HiMs)
        end
    end.

%% Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification.
% local
% -spec evaluate_peer_info(sansiocfg(), hsstate(), integer(), integer(), integer(), integer()) -> result:result(sansiopeerinfo(), string()).
evaluate_peer_info(Cfg, Hs, Cipher, Tq, LoMs, HiMs) ->
    Ders = hsstate_cert_ders(Hs),
    Certs = parse_der_certs_loop(Ders, nil),
    case ((Certs =:= nil orelse Certs =:= []) orelse
        (al_truthy(any_mldsa_cert_p(Certs)) andalso (al_len(Certs) > max_pqc_certs()))) of
        true -> result:err("ERR_NET_PROTO");
        false ->
            Leaf = al_car(Certs),
            Inters = al_cdr(Certs),
            Pub = x509_ext:x509cert_spki(Leaf),
            LeafPk = spki_canonical_bytes(Pub),
            CvPk = hsstate_cv_pubkey(Hs),
            San = x509_ext:x509extensions_san(x509_ext:x509cert_extensions(Leaf)),
            Sni = sansiocfg_sni(Cfg),
            SanOk = case (al_len(Sni) > 0) of
                true ->
                    case x509_ext:x509_verify_host(Leaf, Sni, true) of
                        _ -> b;
                        _ -> nil;
                        _ -> nil
                    end;
                false -> nil
            end,
            PinOk = case sansio_x509_pubkey_pin(Pub) of
                _ -> pin_matches_any_p(lpin, sansiocfg_pins(Cfg));
                _ -> nil;
                _ -> nil
            end,
            Mode = sansiocfg_tls_mode(Cfg),
            TotBytes = sum_der_bytes(Ders, 0),
            AeadLim = cipher_to_aead_limit(Cipher),
            case ((al_len(LeafPk) =:= 0) orelse (not (LeafPk =:= CvPk))) of
                true -> result:err("ERR_NET_PROTO");
                false -> case (Mode =:= 3) of
                    true -> case (not al_truthy(PinOk)) of
                        true -> result:err("ERR_NET_PROTO");
                        false ->
                            Cbounds = certs_to_bounds_ms(Certs, nil),
                            result:ok(
                                make_sansiopeerinfo(
                                    LeafPk,
                                    CvPk,
                                    x509_ext:subjectaltname_dns_names(San),
                                    x509_ext:subjectaltname_ip_strings(San),
                                    SanOk,
                                    nil,
                                    true,
                                    hsstate_kex_hybrid(Hs),
                                    hsstate_alpn(Hs),
                                    al_wrap((x509_ext:x509cert_not_before_unix(Leaf) * 1000)),
                                    al_wrap((x509_ext:x509cert_not_after_unix(Leaf) * 1000)),
                                    al_len(Certs),
                                    TotBytes,
                                    Cbounds,
                                    AeadLim
                                )
                            )
                    end;
                    false -> case ((Mode =:= 1) orelse (Mode =:= 2)) of
                        true -> case ((not (Tq =:= 3)) orelse (LoMs < 0) orelse (LoMs > HiMs)) of
                            true -> result:err("ERR_STATE");
                            false ->
                                Roots = parse_der_certs_loop(sansiocfg_ca_ders(Cfg), nil),
                                case (Roots =:= nil orelse Roots =:= []) of
                                    true -> result:err("ERR_ARG");
                                    false ->
                                        LoS = al_wrap(al_div(LoMs, 1000)),
                                        HOpt = case (al_len(Sni) > 0) of
                                            true -> Sni;
                                            false -> nil
                                        end,
                                        OptsLo = x509_verify:verifyopts_with_min_rsa_bits(
                                            x509_verify:verifyopts_with_strict_san(
                                                x509_verify:verifyopts_with_eku(
                                                    x509_verify:verifyopts_with_hostname(x509_verify:x509_verify_opts(LoS), HOpt),
                                                    x509_ext:oid_eku_server_auth()
                                                ),
                                                true
                                            ),
                                            2048
                                        ),
                                        RLo = x509_verify:x509_verify_chain(Leaf, Inters, Roots, OptsLo),
                                        case RLo of
                                            _ -> result:err("ERR_NET_PROTO");
                                            _ -> Vchain = x509_verify:verifyresult_chain('vr-lo'),
                                            Vbounds = certs_to_bounds_ms(Vchain, nil),
                                            case (not al_truthy(bounds_cover_interval_p(Vbounds, LoMs, HiMs))) of
                                                true -> result:err("ERR_STATE");
                                                false -> case ((Mode =:= 2) andalso (not al_truthy(PinOk))) of
                                                    true -> result:err("ERR_NET_PROTO");
                                                    false -> case (not al_truthy(SanOk)) of
                                                        true -> result:err("ERR_NET_PROTO");
                                                        false -> result:ok(
                                                            make_sansiopeerinfo(
                                                                LeafPk,
                                                                CvPk,
                                                                x509_ext:subjectaltname_dns_names(San),
                                                                x509_ext:subjectaltname_ip_strings(San),
                                                                true,
                                                                true,
                                                                PinOk,
                                                                hsstate_kex_hybrid(Hs),
                                                                hsstate_alpn(Hs),
                                                                al_wrap((x509_ext:x509cert_not_before_unix(Leaf) * 1000)),
                                                                al_wrap((x509_ext:x509cert_not_after_unix(Leaf) * 1000)),
                                                                al_len(Vchain),
                                                                TotBytes,
                                                                Vbounds,
                                                                AeadLim
                                                            )
                                                        )
                                                    end
                                                end
                                            end;
                                            _ -> nil
                                        end
                                end
                        end;
                        false -> result:err("ERR_ARG")
                    end
                end
            end
    end.

%% Constant domain-separated 12-byte nonce for single-use ephemeral seed wrapping in SecretSlot.
% local
% -spec eph_wrap_nonce() -> string().
eph_wrap_nonce() ->
    "AOS-EPH-N12!".

%% Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot.
% local
% -spec eph_wrap_aad() -> string().
eph_wrap_aad() ->
    "AOS-TLS13-EPH-SEED-V1".

%% Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot.
% local
% -spec cf_wrap_nonce() -> string().
cf_wrap_nonce() ->
    "AOS-CFW-N12!".

%% Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot.
% local
% -spec cf_wrap_aad() -> string().
cf_wrap_aad() ->
    "AOS-TLS13-CF-WRAP-V1".

%% Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32.
% local
% -spec derive_eph_materials(string()) -> {string(), string(), string()}.
derive_eph_materials(Seed32) ->
    al_vec([
        acr_tls_crypto:hkdf_expand_label_h(32, Seed32, "alien x25519 sk", "", 32),
        acr_tls_crypto:hkdf_expand_label_h(32, Seed32, "alien mlkem seed", "", 64),
        acr_tls_crypto:hkdf_expand_label_h(32, Seed32, "alien ch random", "", 32)
    ]).

%% Initialize a new sans-I/O client context from cfg and 32 B seed32, returning (ctx . ch-wire-record).
%% Wraps seed32 under a fresh locked SecretSlot key so zero plaintext secrets reside in hs-state.
% -spec sansio_init_ch(sansiocfg(), string(), integer()) -> result:result({sansiocorectx(), string()}, string()).
sansio_init_ch(Cfg, Seed32, OutCap) ->
    case (not (al_len(Seed32) =:= 32)) of
        true -> result:err("ERR_ENTROPY");
        false ->
            Mats = begin
                % with-arena
                derive_eph_materials(Seed32)
            end,
            XSk = al_at(Mats, 0),
            MlSeed = al_at(Mats, 1),
            ChRand = al_at(Mats, 2),
            KexPol = sansiocfg_kex_policy(Cfg),
            SharesR = case (KexPol =:= 2) of
                true ->
                    case begin
    % with-arena
    crypto:x25519_base(XSk)
end of
                        _ -> result:err("ERR_STATE");
                        _ -> result:ok(al_cons("", xp));
                        _ -> nil
                    end;
                false ->
                    case begin
    % with-arena
    crypto_mlkem:x25519_mlkem768_client_share(MlSeed, XSk)
end of
                        _ -> result:err("ERR_STATE");
                        _ -> result:ok(al_cons(hs, al_sub(hs, 1184, 1216)));
                        _ -> nil
                    end
            end,
            case SharesR of
                _ -> result:err("ERR_STATE");
                _ -> ChMsg = build_client_hello(ChRand, al_car(sp), al_cdr(sp), KexPol, sansiocfg_sni(Cfg), sansiocfg_alpn(Cfg)),
                ChRec = sansio_build_record(22, 1, ChMsg),
                case (OutCap < al_len(ChRec)) of
                    true -> result:err("ERR_SIZE");
                    false ->
                        WrapKey = sha256(("AOS-TLS13-SANSIO-EPH-WRAP-V1" ++ Seed32)),
                        EphSlot = secret_slot_from_bytes(WrapKey),
                        Wrapped = case (EphSlot > 0) of
                            true -> secret_slot_aead_seal(3, EphSlot, eph_wrap_nonce(), eph_wrap_aad(), Seed32);
                            false -> ""
                        end,
                        case ((EphSlot =< 0) orelse (not (al_len(Wrapped) =:= 48))) of
                            true ->
                                case (EphSlot > 0) of
                                    true -> secret_slot_wipe_bang(EphSlot);
                                    false -> nil
                                end,
                                result:err("ERR_STATE");
                            false ->
                                Cid = seed_to_ctx_id(Seed32),
                                Bag0 = make_slotbag(0, EphSlot, 0, 0, 0),
                                Hs0 = make_hsstate(sansio_stage_ch_sent(), nil, 0, Wrapped, ChMsg, nil, 0, "", nil, "", ""),
                                Ctx0 = make_sansiocorectx(
                                    Cid,
                                    0,
                                    0,
                                    0,
                                    sansio_limit_gcm(),
                                    sansio_suite_gcm(),
                                    nil,
                                    EphSlot,
                                    encode_hs_blob(Bag0, Hs0),
                                    nil,
                                    0
                                ),
                                result:ok(al_cons(Ctx0, ChRec))
                        end
                end;
                _ -> nil
            end
    end.

%% Compute KEX shared secret (X25519MLKEM768 or X25519) from unwrapped seed32 and ServerHello share.
% local
% -spec compute_kex_shared(string(), integer(), string()) -> result:result(string(), string()).
compute_kex_shared(Seed32, Grp, PeerShare) ->
    % with-arena
    Mats = derive_eph_materials(Seed32),
    XSk = al_at(Mats, 0),
    MlSeed = al_at(Mats, 1),
    case (Grp =:= grp_x25519_mlkem768()) of
        true -> crypto_mlkem:x25519_mlkem768_client_decaps(MlSeed, XSk, PeerShare);
        false -> crypto:x25519(XSk, PeerShare)
    end.

%% Process an RFC 8446 Section 4.1.4 HelloRetryRequest in stage CH_SENT (rejects second HRR fail-closed),
%% emitting ClientHello2 with message_hash transcript replacement while keeping eph-slot live for SH2.
% local
% -spec step_hrr(sansiocorectx(), sansiocfg(), slotbag(), hsstate(), string(), integer()) -> sansiostep().
step_hrr(Ctx, Cfg, Bag0, Hs, ShMsg, OutCap) ->
    Cid = sansiocorectx_ctx_id(Ctx),
    EphSlot = slotbag_s0(Bag0),
    Ph = case al_truthy(sansio_hrr_stage_ok_p(hsstate_stage(Hs))) of
        true -> parse_hrr(ShMsg, sansiocfg_kex_policy(Cfg));
        false -> nil
    end,
    case (Ph =:= nil orelse Ph =:= []) of
        true ->
            wipe_slot_bag_bang(Bag0),
            {sansstepfatal, Cid, "ERR_NET_PROTO"};
        false ->
            SeedOpt = secret_slot_aead_open(3, EphSlot, eph_wrap_nonce(), eph_wrap_aad(), hsstate_wrapped_sec(Hs)),
            case ((SeedOpt =:= nil orelse SeedOpt =:= []) orelse (not (al_len(SeedOpt) =:= 32))) of
                true ->
                    wipe_slot_bag_bang(Bag0),
                    {sansstepfatal, Cid, "ERR_STATE"};
                false ->
                    Mats = begin
                        % with-arena
                        derive_eph_materials(SeedOpt)
                    end,
                    XSk = al_at(Mats, 0),
                    MlSeed = al_at(Mats, 1),
                    ChRand = al_at(Mats, 2),
                    Cipher = parsedhrr_cipher(Ph),
                    Grp = parsedhrr_group(Ph),
                    SharesR = case ((Grp =:= grp_x25519()) orelse (sansiocfg_kex_policy(Cfg) =:= 2)) of
                        true ->
                            case begin
    % with-arena
    crypto:x25519_base(XSk)
end of
                                _ -> result:err("ERR_STATE");
                                _ -> result:ok(al_cons("", xp));
                                _ -> nil
                            end;
                        false ->
                            case begin
    % with-arena
    crypto_mlkem:x25519_mlkem768_client_share(MlSeed, XSk)
end of
                                _ -> result:err("ERR_STATE");
                                _ -> result:ok(al_cons(Hs, al_sub(Hs, 1184, 1216)));
                                _ -> nil
                            end
                    end,
                    case SharesR of
                        _ -> wipe_slot_bag_bang(Bag0),
                        {sansstepfatal, Cid, "ERR_STATE"};
                        _ -> Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
                        Ch2Msg = build_client_hello_opts(
                            ChRand,
                            al_car(sp),
                            al_cdr(sp),
                            sansiocfg_kex_policy(Cfg),
                            sansiocfg_sni(Cfg),
                            sansiocfg_alpn(Cfg),
                            Grp,
                            parsedhrr_cookie(Ph)
                        ),
                        Ch2Rec = sansio_build_record(22, 3, Ch2Msg),
                        case (OutCap < al_len(Ch2Rec)) of
                            true -> {sansstepretry, Ctx, "ERR_SIZE"};
                            false ->
                                MhMsg = hs_msg(254, acr_tls_crypto:tls_hash(Hl, hsstate_transcript(Hs))),
                                TrHrr = (MhMsg ++ (ShMsg ++ Ch2Msg)),
                                HrrPin = (al_wrap((Cipher bsl 16)) bor Grp),
                                Hs1 = make_hsstate(
                                    sansio_stage_hrr_sent(),
                                    nil,
                                    HrrPin,
                                    hsstate_wrapped_sec(Hs),
                                    TrHrr,
                                    nil,
                                    0,
                                    "",
                                    nil,
                                    "",
                                    ""
                                ),
                                Ctx1 = make_sansiocorectx(
                                    Cid,
                                    0,
                                    0,
                                    0,
                                    cipher_to_aead_limit(Cipher),
                                    cipher_to_suite_id(Cipher),
                                    nil,
                                    EphSlot,
                                    encode_hs_blob(Bag0, Hs1),
                                    nil,
                                    0
                                ),
                                {sansstepok, Ctx1, Ch2Rec, {sansevnone}}
                        end;
                        _ -> nil
                    end
            end
    end.

%% Process a plaintext ServerHello (or HelloRetryRequest) record (type 22) in stage CH_SENT or HRR_SENT.
% local
% -spec step_server_hello(sansiocorectx(), sansiocfg(), slotbag(), hsstate(), string(), integer()) -> sansiostep().
step_server_hello(Ctx, Cfg, Bag0, Hs, Rec, OutCap) ->
    Cid = sansiocorectx_ctx_id(Ctx),
    EphSlot = slotbag_s0(Bag0),
    FailBang = fun(Code) -> wipe_slot_bag_bang(Bag0),
        {sansstepfatal, Cid, Code} end,
    case ((al_len(Rec) < 5) orelse
        (not (al_at(Rec, 0) =:= 22)) orelse
        (not (al_at(Rec, 1) =:= 3)) orelse
        (not (al_at(Rec, 2) =:= 3)) orelse
        (not (al_wrap((5 + acr_tls_crypto:u16_be_at(Rec, 3))) =:= al_len(Rec))) orelse
        (EphSlot =< 0) orelse
        (not al_truthy(secret_slot_live_p(EphSlot))) orelse
        (not (al_len(hsstate_wrapped_sec(Hs)) =:= 48))) of
        true -> FailBang("ERR_NET_PROTO");
        false ->
            ShMsg = al_sub(Rec, 5, al_len(Rec)),
            case ((al_len(ShMsg) >= 38) andalso (al_sub(ShMsg, 6, 38) =:= hrr_magic_random())) of
                true -> step_hrr(Ctx, Cfg, Bag0, Hs, ShMsg, OutCap);
                false ->
                    Psh = parse_server_hello(ShMsg, sansiocfg_kex_policy(Cfg)),
                    case ((Psh =:= nil orelse Psh =:= []) orelse
                        ((hsstate_stage(Hs) =:= sansio_stage_hrr_sent()) andalso
                            al_truthy(begin
                                Hc = (hsstate_hs_rx_seq(Hs) bsr 16),
                                Hg = (hsstate_hs_rx_seq(Hs) band 65535),
                                ((not (parsedsh_cipher(Psh) =:= Hc)) orelse
                                    ((Hg > 0) andalso (not (parsedsh_group(Psh) =:= Hg))))
                            end))) of
                        true -> FailBang("ERR_NET_PROTO");
                        false ->
                            SeedOpt = secret_slot_aead_open(3, EphSlot, eph_wrap_nonce(), eph_wrap_aad(), hsstate_wrapped_sec(Hs)),
                            secret_slot_wipe_bang(EphSlot),
                            case ((SeedOpt =:= nil orelse SeedOpt =:= []) orelse (not (al_len(SeedOpt) =:= 32))) of
                                true -> {sansstepfatal, Cid, "ERR_STATE"};
                                false ->
                                    case compute_kex_shared(SeedOpt, parsedsh_group(Psh), parsedsh_share(Psh)) of
                                        _ -> {sansstepfatal, Cid, "ERR_NET_PROTO"};
                                        _ -> Cipher = parsedsh_cipher(Psh),
                                        Ctag = cipher_to_ctag(Cipher),
                                        Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
                                        Halg = cipher_to_halg(Cipher),
                                        Kl = case (Cipher =:= sansio_cs_aes128_gcm()) of
                                            true -> 16;
                                            false -> 32
                                        end,
                                        Tr1 = (hsstate_transcript(Hs) ++ ShMsg),
                                        SlotsAndWrap = begin
                                            % with-arena
                                            ThSh = acr_tls_crypto:tls_hash(Hl, Tr1),
                                            EmptyH = acr_tls_crypto:tls_hash(Hl, ""),
                                            Z = acr_tls_crypto:zero_bytes(Hl),
                                            Early = acr_tls_crypto:hkdf_extract_h(Hl, Z, Z),
                                            DEarly = acr_tls_crypto:hkdf_expand_label_h(Hl, Early, "derived", EmptyH, Hl),
                                            HsSec = acr_tls_crypto:hkdf_extract_h(Hl, DEarly, shared),
                                            CHs = acr_tls_crypto:hkdf_expand_label_h(Hl, HsSec, "c hs traffic", ThSh, Hl),
                                            SHs = acr_tls_crypto:hkdf_expand_label_h(Hl, HsSec, "s hs traffic", ThSh, Hl),
                                            DHs = acr_tls_crypto:hkdf_expand_label_h(Hl, HsSec, "derived", EmptyH, Hl),
                                            Master = acr_tls_crypto:hkdf_extract_h(Hl, DHs, Z),
                                            CfWrapK = acr_tls_crypto:hkdf_expand_label_h(Hl, CHs, "alien cf wrap", "", 32),
                                            SMaster = secret_slot_from_bytes(Master),
                                            SCfw = secret_slot_from_bytes(CfWrapK),
                                            SShs = secret_slot_from_bytes(SHs),
                                            SShk = case (SShs > 0) of
                                                true -> secret_slot_hkdf_expand(Halg, SShs, sansio_hkdf_label(Kl, "key", ""), Kl);
                                                false -> 0
                                            end,
                                            Wchs = case (SCfw > 0) of
                                                true -> secret_slot_aead_seal(3, SCfw, cf_wrap_nonce(), cf_wrap_aad(), CHs);
                                                false -> ""
                                            end,
                                            al_cons(make_slotbag(Ctag, SMaster, SCfw, SShs, SShk), Wchs)
                                        end,
                                        Bag1 = al_car(SlotsAndWrap),
                                        WrappedChs = al_cdr(SlotsAndWrap),
                                        case ((slotbag_s0(Bag1) =< 0) orelse
                                            (slotbag_s1(Bag1) =< 0) orelse
                                            (slotbag_s2(Bag1) =< 0) orelse
                                            (slotbag_s3(Bag1) =< 0) orelse
                                            (not (al_len(WrappedChs) =:= al_wrap((Hl + 16))))) of
                                            true ->
                                                wipe_slot_bag_bang(Bag1),
                                                {sansstepfatal, Cid, "ERR_STATE"};
                                            false ->
                                                Hs1 = make_hsstate(
                                                    sansio_stage_sh_done(),
                                                    (parsedsh_group(Psh) =:= grp_x25519_mlkem768()),
                                                    0,
                                                    WrappedChs,
                                                    Tr1,
                                                    nil,
                                                    0,
                                                    "",
                                                    nil,
                                                    "",
                                                    ""
                                                ),
                                                Ctx1 = make_sansiocorectx(
                                                    Cid,
                                                    0,
                                                    0,
                                                    0,
                                                    cipher_to_aead_limit(Cipher),
                                                    cipher_to_suite_id(Cipher),
                                                    nil,
                                                    slotbag_s3(Bag1),
                                                    encode_hs_blob(Bag1, Hs1),
                                                    nil,
                                                    0
                                                ),
                                                {sansstepok, Ctx1, "", {sansevnone}}
                                        end;
                                        _ -> nil
                                    end
                            end
                    end
            end
    end.

%% Verify server Finished verify_data in constant time directly inside SecretSlots.
% local
% -spec verify_server_finished_slot(integer(), integer(), string(), string()) -> boolean().
verify_server_finished_slot(Cipher, SShs, ThCv, VerifyData) ->
    Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
    Halg = cipher_to_halg(Cipher),
    case ((not (al_len(VerifyData) =:= Hl)) orelse
        (SShs =< 0) orelse
        (not al_truthy(secret_slot_live_p(SShs)))) of
        true -> nil;
        false ->
            FkSl = secret_slot_hkdf_expand(Halg, SShs, sansio_hkdf_label(Hl, "finished", ""), Hl),
            MacSl = case (FkSl > 0) of
                true -> secret_slot_hmac_into(Halg, FkSl, ThCv);
                false -> 0
            end,
            GotSl = case (MacSl > 0) of
                true -> secret_slot_from_bytes(VerifyData);
                false -> 0
            end,
            Ok = case (GotSl > 0) of
                true -> secret_slot_ct_eq(MacSl, GotSl);
                false -> nil
            end,
            _W = acr_tls_pqc:tls_slot_wipe_all_bang(FkSl, MacSl, GotSl, 0),
            Ok
    end.

%% Build encrypted Client flight record (optional mTLS Certificate + CertificateVerify, plus Client Finished).
% local
% -spec build_client_flight_rec(integer(), string(), string(), string(), sansioclientcred() | nil) -> string() | nil.
build_client_flight_rec(Cipher, CHs, TrSf, CrCtx, Cred) ->
    case ((not (Cred =:= nil orelse Cred =:= [])) andalso
        ((al_len(sansioclientcred_cert_der(Cred)) =< 0) orelse
            (not (al_len(sansioclientcred_ed25519_seed(Cred)) =:= 32)))) of
        true -> nil;
        false ->
            Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
            MtlsP = (al_len(CrCtx) > 0),
            RawCtx = case al_truthy(MtlsP) of
                true -> al_sub(CrCtx, 1, al_len(CrCtx));
                false -> ""
            end,
            CcMsg = case (not al_truthy(MtlsP)) of
                true -> "";
                false ->
                    Entries = case (Cred =:= nil orelse Cred =:= []) of
                        true -> "";
                        false ->
                            D = sansioclientcred_cert_der(Cred),
                            Sb = strbuf_new(al_wrap((5 + al_len(D)))),
                            Sb_1 = push_u24_be(Sb, al_len(D)),
                            Sb_2 = strbuf_push_str_bang(Sb_1, D),
                            Sb_3 = push_u16_be(Sb_2, 0),
                            strbuf_to_str(Sb_3)
                    end,
                    Sb_4 = strbuf_new(al_wrap((4 + al_wrap((al_len(RawCtx) + al_len(Entries)))))),
                    Sb_5 = strbuf_push_byte_bang(Sb_4, al_len(RawCtx)),
                    Sb_6 = strbuf_push_str_bang(Sb_5, RawCtx),
                    Sb_7 = push_u24_be(Sb_6, al_len(Entries)),
                    Sb_8 = strbuf_push_str_bang(Sb_7, Entries),
                    hs_msg(11, strbuf_to_str(Sb_8))
            end,
            TrCc = (TrSf ++ CcMsg),
            CcvMsg = case ((not al_truthy(MtlsP)) orelse (Cred =:= nil orelse Cred =:= [])) of
                true -> "";
                false ->
                    CvIn = ("                                                                " ++ "TLS 1.3, client CertificateVerify" ++ bytes_byte(0) ++ acr_tls_crypto:tls_hash(Hl, TrCc)),
                    case crypto:ed25519_sign(sansioclientcred_ed25519_seed(Cred), CvIn) of
                        _ -> "ERR";
                        _ -> Sb_9 = strbuf_new(al_wrap((4 + al_len(sig)))),
                        Sb_10 = push_u16_be(Sb_9, 2055),
                        Sb_11 = push_u16_be(Sb_10, al_len(sig)),
                        Sb_12 = strbuf_push_str_bang(Sb_11, sig),
                        hs_msg(15, strbuf_to_str(Sb_12));
                        _ -> nil
                    end
            end,
            case (CcvMsg =:= "ERR") of
                true -> nil;
                false ->
                    TrFin = (TrCc ++ CcvMsg),
                    Fk = acr_tls_crypto:hkdf_expand_label_h(Hl, CHs, "finished", "", Hl),
                    Vd = acr_tls_crypto:tls_hmac(Hl, Fk, acr_tls_crypto:tls_hash(Hl, TrFin)),
                    Flight = (CcMsg ++ (CcvMsg ++ hs_msg(20, Vd))),
                    Inner = (Flight ++ bytes_byte(22)),
                    CkeySl = acr_tls_pqc:tls_slot_from_key(acr_tls_crypto:tls_traffic_key(Cipher, CHs)),
                    Civ = acr_tls_crypto:tls_traffic_iv(Cipher, CHs),
                    Hdr = sansio_build_record(23, 3, acr_tls_crypto:zero_bytes(0)),
                    Aad = (al_sub(Hdr, 0, 3) ++ acr_tls_crypto:bytes_u16_be(al_wrap((al_len(Inner) + 16)))),
                    case ((CkeySl =< 0) orelse (not (al_len(Civ) =:= 12)) orelse (al_len(Flight) > max_plaintext())) of
                        true ->
                            case (CkeySl > 0) of
                                true -> secret_slot_wipe_bang(CkeySl);
                                false -> nil
                            end,
                            nil;
                        false ->
                            Ct = acr_tls_pqc:tls_slot_seal(Cipher, CkeySl, sansio_tls_nonce(Civ, 0), Aad, Inner),
                            _W = secret_slot_wipe_bang(CkeySl),
                            case (not (al_len(Ct) =:= al_wrap((al_len(Inner) + 16)))) of
                                true -> nil;
                                false -> (Aad ++ Ct)
                            end
                    end
            end
    end.

%% Complete handshake at Server Finished: verify MAC & identity, derive app SecretSlots, build Client flight.
% local
% -spec finish_handshake(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, slotbag(), hsstate(), string(), integer(), integer(), integer(), integer()) -> sansiostep().
finish_handshake(Ctx, Cfg, Cred, Bag0, Hs, FinMsg, Tq, LoMs, HiMs, OutCap) ->
    Cid = sansiocorectx_ctx_id(Ctx),
    SMaster = slotbag_s0(Bag0),
    SCfw = slotbag_s1(Bag0),
    SShs = slotbag_s2(Bag0),
    Ctag = slotbag_ctag(Bag0),
    Cipher = ctag_to_cipher(Ctag),
    Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
    Halg = cipher_to_halg(Cipher),
    FailBang = fun(Code) -> wipe_slot_bag_bang(Bag0),
        {sansstepfatal, Cid, Code} end,
    case ((not (al_len(FinMsg) =:= al_wrap((4 + Hl)))) orelse
        (not (al_at(FinMsg, 0) =:= 20)) orelse
        (not (acr_tls_crypto:u24_be_at(FinMsg, 1) =:= Hl))) of
        true -> FailBang("ERR_NET_PROTO");
        false ->
            ThCv = acr_tls_crypto:tls_hash(Hl, hsstate_transcript(Hs)),
            Vd = al_sub(FinMsg, 4, al_wrap((4 + Hl))),
            case (not al_truthy(verify_server_finished_slot(Cipher, SShs, ThCv, Vd))) of
                true -> FailBang("ERR_TLS_BAD_RECORD_MAC");
                false ->
                    case evaluate_peer_info(Cfg, Hs, Cipher, Tq, LoMs, HiMs) of
                        _ -> FailBang(e);
                        _ -> CrCtx = hsstate_cr_ctx(Hs),
                        Extra = case (al_len(CrCtx) =:= 0) of
                            true -> 0;
                            false ->
                                al_wrap((16 + al_wrap((al_len(CrCtx) + case (Cred =:= nil orelse Cred =:= []) of
    true -> 0;
    false -> al_wrap((76 + al_len(sansioclientcred_cert_der(Cred))))
end))))
                        end,
                        NeedOut = al_wrap((al_wrap((26 + Hl)) + Extra)),
                        case (OutCap < NeedOut) of
                            true -> {sansstepretry, Ctx, "ERR_SIZE"};
                            false ->
                                TrSf = (hsstate_transcript(Hs) ++ FinMsg),
                                ThSf = acr_tls_crypto:tls_hash(Hl, TrSf),
                                ChsOpt = secret_slot_aead_open(3, SCfw, cf_wrap_nonce(), cf_wrap_aad(), hsstate_wrapped_sec(Hs)),
                                CfinRec = case ((not (ChsOpt =:= nil orelse ChsOpt =:= [])) andalso (al_len(ChsOpt) =:= Hl)) of
                                    true ->
                                        % with-arena
                                        build_client_flight_rec(Cipher, ChsOpt, TrSf, CrCtx, Cred);
                                    false -> nil
                                end,
                                case (CfinRec =:= nil orelse CfinRec =:= []) of
                                    true -> FailBang("ERR_STATE");
                                    false ->
                                        CApSec = secret_slot_hkdf_expand(Halg, SMaster, sansio_hkdf_label(Hl, "c ap traffic", ThSf), Hl),
                                        SApSec = case (CApSec > 0) of
                                            true -> secret_slot_hkdf_expand(Halg, SMaster, sansio_hkdf_label(Hl, "s ap traffic", ThSf), Hl);
                                            false -> 0
                                        end,
                                        PairSl = case ((CApSec > 0) andalso (SApSec > 0)) of
                                            true -> secret_slot_concat(CApSec, SApSec);
                                            false -> 0
                                        end,
                                        _Wt = acr_tls_pqc:tls_slot_wipe_all_bang(CApSec, SApSec, 0, 0),
                                        wipe_slot_bag_bang(Bag0),
                                        case (PairSl =< 0) of
                                            true -> {sansstepfatal, Cid, "ERR_STATE"};
                                            false ->
                                                CtxRdy = make_sansiocorectx(
                                                    Cid,
                                                    1,
                                                    0,
                                                    0,
                                                    cipher_to_aead_limit(Cipher),
                                                    cipher_to_suite_id(Cipher),
                                                    nil,
                                                    PairSl,
                                                    "",
                                                    nil,
                                                    0
                                                ),
                                                {sansstepdone, CtxRdy, CfinRec, pinfo}
                                        end
                                end
                        end;
                        _ -> nil
                    end
            end
    end.

%% Push fragment s onto reversed piece stack (newest first), keeping O(log N) pieces and O(N log N) copies.
% local
% -spec frag_piece_push(list(string()), string()) -> list(string()).
frag_piece_push(Pieces, S) ->
    case ((not (Pieces =:= nil orelse Pieces =:= [])) andalso
        (al_len(al_car(Pieces)) < al_wrap((2 * al_len(S))))) of
        true -> frag_piece_push(al_cdr(Pieces), (al_car(Pieces) ++ S));
        false -> al_cons(S, Pieces)
    end.

%% Sum byte lengths across piece stack (O(log N) <= 14 pieces) to validate hs-frag-len integrity.
% local
% -spec frag_pieces_sum(list(string()), integer()) -> integer().
frag_pieces_sum(Ps, Acc) ->
    case (Ps =:= nil orelse Ps =:= []) of
        true -> Acc;
        false -> frag_pieces_sum(al_cdr(Ps), al_wrap((Acc + al_len(al_car(Ps)))))
    end.

%% Collect the first need (<= 4) bytes from oldest-first piece list into sb without flattening large fragments.
% local
% !unique: Sb: !strbuf
% -spec frag_head4(list(string()), integer(), strbuf()) -> string().
frag_head4(Ps, Need, Sb) ->
    case ((Need =< 0) orelse (Ps =:= nil orelse Ps =:= [])) of
        true -> strbuf_to_str(Sb);
        false ->
            P = al_car(Ps),
            Pl = al_len(P),
            K = case (Pl < Need) of
                true -> Pl;
                false -> Need
            end,
            frag_head4(
                al_cdr(Ps),
                al_wrap((Need - K)),
                strbuf_push_str_bang(
                    Sb,
                    case (K =:= Pl) of
                        true -> P;
                        false -> al_sub(P, 0, K)
                    end
                )
            )
    end.

%% Read 4 + u24_be(frag[1..4]) from reversed piece stack (requires frag-len >= 4) without joining the full buffer.
% local
% -spec frag_peek_mlen(list(string())) -> integer().
frag_peek_mlen(Pieces) ->
    Rev = lists:reverse(Pieces),
    H = case (al_len(al_car(Rev)) >= 4) of
        true -> al_car(Rev);
        false -> frag_head4(Rev, 4, strbuf_new(4))
    end,
    al_wrap((4 + acr_tls_crypto:u24_be_at(H, 1))).

%% Flatten reversed piece stack into one contiguous string (O(1) for 0/1 pieces, single bytes-concat otherwise).
% local
% -spec frag_join(list(string())) -> string().
frag_join(Pieces) ->
    case (Pieces =:= nil orelse Pieces =:= []) of
        true -> "";
        false -> case al_null(al_cdr(Pieces)) of
            true -> al_car(Pieces);
            false -> bytes_concat(lists:reverse(Pieces))
        end
    end.

%% True iff stage is one of the post-ServerHello encrypted handshake stages.
% local
% -spec enc_hs_stage_p(integer()) -> boolean().
enc_hs_stage_p(St) ->
    ((St =:= sansio_stage_sh_done()) orelse
        (St =:= sansio_stage_ee_done()) orelse
        (St =:= sansio_stage_cert_done()) orelse
        (St =:= sansio_stage_cv_done()) orelse
        (St =:= sansio_stage_cr_done())).

%% Advance past one u32-be length-prefixed field in s[off..lim), returning next offset or -1 on error.
% local
% -spec skip_lv32(string(), integer(), integer()) -> integer().
skip_lv32(S, Off, Lim) ->
    case ((Off < 0) orelse (al_wrap((Off + 4)) > Lim)) of
        true -> -1;
        false ->
            L = u32_be_at(S, Off),
            Nxt = al_wrap((al_wrap((Off + 4)) + L)),
            case ((L < 0) orelse (Nxt > Lim)) of
                true -> -1;
                false -> Nxt
            end
    end.

%% Zero-alloc structural validation of an encoded DER certificate list inside s[off..lim).
% local
% -spec der_list_valid_loop(string(), integer(), integer(), integer()) -> boolean().
der_list_valid_loop(S, Off, Lim, Rem) ->
    case (Rem =< 0) of
        true -> (Off =:= Lim);
        false ->
            Nxt = skip_lv32(S, Off, Lim),
            case (Nxt < 0) of
                true -> nil;
                false -> der_list_valid_loop(S, Nxt, Lim, al_wrap((Rem - 1)))
            end
    end.

%% True iff ctx's structured hs-frag-pieces/hs-frag-len invariants hold (checked before CCS and HS fast paths).
% local
% -spec ctx_frags_valid_p(sansiocorectx()) -> boolean().
ctx_frags_valid_p(Ctx) ->
    Ps = sansiocorectx_hs_frag_pieces(Ctx),
    Fl = sansiocorectx_hs_frag_len(Ctx),
    ((Fl >= 0) andalso (Fl =< max_hs_frag()) andalso (frag_pieces_sum(Ps, 0) =:= Fl)).

%% O(1) zero-alloc probe: validate full HsState framing (p1..p7 + DER list + exact end) in an encrypted HS stage
%% with empty embedded frag-buf; return blob rx-seq, or -1 if malformed/non-fast.
% local
% -spec enc_hs_fast_seq(string()) -> integer().
enc_hs_fast_seq(S) ->
    N = al_len(S),
    case ((N < 44) orelse (not al_truthy(enc_hs_stage_p(al_at(S, 34))))) of
        true -> -1;
        false ->
            O1 = skip_lv32(S, 40, N),
            O2 = case (O1 < 0) of
                true -> -1;
                false -> skip_lv32(S, O1, N)
            end,
            O3 = case ((O2 >= 0) andalso (al_wrap((O2 + 4)) =< N) andalso (u32_be_at(S, O2) =:= 0)) of
                true -> al_wrap((O2 + 4));
                false -> -1
            end,
            O4 = case (O3 < 0) of
                true -> -1;
                false -> skip_lv32(S, O3, N)
            end,
            O5 = case (O4 < 0) of
                true -> -1;
                false -> skip_lv32(S, O4, N)
            end,
            O6 = case (O5 < 0) of
                true -> -1;
                false -> skip_lv32(S, O5, N)
            end,
            O7 = case (O6 < 0) of
                true -> -1;
                false -> skip_lv32(S, O6, N)
            end,
            D5s = al_wrap((O4 + 4)),
            case ((O7 =:= N) andalso
                (al_wrap((O5 - D5s)) >= 2) andalso
                al_truthy(der_list_valid_loop(S, al_wrap((D5s + 2)), O5, acr_tls_crypto:u16_be_at(S, D5s)))) of
                true -> u32_be_at(S, 36);
                false -> -1
            end
    end.

%% Decode (bag . hs) from ctx, merging live structured hs-frag-pieces/rx-seq or honoring an embedded frag-buf.
% local
% -spec decode_ctx_hs(sansiocorectx()) -> {slotbag(), hsstate()} | nil.
decode_ctx_hs(Ctx) ->
    Cur = decode_hs_blob(sansiocorectx_hs_state(Ctx)),
    case (Cur =:= nil orelse Cur =:= []) of
        true -> nil;
        false ->
            Bag = al_car(Cur),
            Hs = al_cdr(Cur),
            St = hsstate_stage(Hs),
            Cseq = sansiocorectx_rx_seq(Ctx),
            Bseq = hsstate_hs_rx_seq(Hs),
            Cps = sansiocorectx_hs_frag_pieces(Ctx),
            Cfl = sansiocorectx_hs_frag_len(Ctx),
            HasLive = ((not (Cps =:= nil orelse Cps =:= [])) orelse (not (Cfl =:= 0))),
            case ((Cseq < 0) orelse (Cfl < 0) orelse (Cfl > max_hs_frag())) of
                true -> nil;
                false -> case (not al_truthy(enc_hs_stage_p(St))) of
                    true -> case al_truthy(HasLive) of
                        true -> nil;
                        false -> Cur
                    end;
                    false -> case ((al_truthy(HasLive) orelse (Cseq > 0)) andalso (Cseq < Bseq)) of
                        true -> nil;
                        false -> case (al_truthy(HasLive) andalso
                            ((hsstate_frag_len(Hs) > 0) orelse (not (frag_pieces_sum(Cps, 0) =:= Cfl)))) of
                            true -> nil;
                            false -> al_cons(Bag, make_hsstate(
    St,
    hsstate_kex_hybrid(Hs),
    case (Cseq > Bseq) of
        true -> Cseq;
        false -> Bseq
    end,
    hsstate_wrapped_sec(Hs),
    hsstate_transcript(Hs),
    case al_truthy(HasLive) of
        true -> Cps;
        false -> hsstate_frag_pieces(Hs)
    end,
    case al_truthy(HasLive) of
        true -> Cfl;
        false -> hsstate_frag_len(Hs)
    end,
    hsstate_alpn(Hs),
    hsstate_cert_ders(Hs),
    hsstate_cv_pubkey(Hs),
    hsstate_cr_ctx(Hs)
))
                        end
                    end
                end
            end
    end.

%% Return ctx updated with serialized (bag, hs) metadata (empty embedded frag-buf) + structured hs-frag-pieces.
% local
% -spec ctx_with_hs(sansiocorectx(), slotbag(), hsstate()) -> sansiocorectx().
ctx_with_hs(Ctx, Bag, Hs) ->
    make_sansiocorectx(
        sansiocorectx_ctx_id(Ctx),
        0,
        0,
        hsstate_hs_rx_seq(Hs),
        sansiocorectx_aead_limit(Ctx),
        sansiocorectx_suite_id(Ctx),
        nil,
        sansiocorectx_slot_handle(Ctx),
        encode_hs_blob(Bag, Hs),
        hsstate_frag_pieces(Hs),
        hsstate_frag_len(Hs)
    ).

%% Advance only rx-seq + structured hs-frag-pieces/hs-frag-len on partial HS records, reusing hs-state by pointer.
% local
% -spec ctx_with_frags(sansiocorectx(), integer(), list(string()), integer()) -> sansiocorectx().
ctx_with_frags(Ctx, RxSeq, Ps, Fl) ->
    make_sansiocorectx(
        sansiocorectx_ctx_id(Ctx),
        0,
        0,
        RxSeq,
        sansiocorectx_aead_limit(Ctx),
        sansiocorectx_suite_id(Ctx),
        nil,
        sansiocorectx_slot_handle(Ctx),
        sansiocorectx_hs_state(Ctx),
        Ps,
        Fl
    ).

%% Wipe all live SecretSlots on ctx and return a terminal SansStepFatal with zero hot-path closure allocation.
% local
% -spec fail_step(sansiocorectx(), string()) -> sansiostep().
fail_step(Ctx, Code) ->
    sansio_wipe_ctx_slots_bang(Ctx),
    {sansstepfatal, sansiocorectx_ctx_id(Ctx), Code}.

%% Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order (incl. optional CR).
% local
% -spec apply_enc_hs_msg(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, slotbag(), hsstate(), string(), list(string()), integer(), integer(), integer(), integer(), integer()) -> result:result({hsstate(), result:option(sansiostep())}, string()).
apply_enc_hs_msg(Ctx, Cfg, Cred, Bag0, Hs, Msg, RestPs, RestLen, Tq, LoMs, HiMs, OutCap) ->
    Stage = hsstate_stage(Hs),
    Typ = al_at(Msg, 0),
    Tr0 = hsstate_transcript(Hs),
    Tr1 = (Tr0 ++ Msg),
    case (al_len(Tr1) > max_transcript()) of
        true -> result:err("ERR_SIZE");
        false -> case ((Stage =:= sansio_stage_sh_done()) andalso (Typ =:= 8)) of
            true -> Alpn = parse_encrypted_exts(Msg, sansiocfg_alpn(Cfg)),
            case (Alpn =:= nil orelse Alpn =:= []) of
                true -> result:err("ERR_NET_PROTO");
                false ->
                    result:ok(
                        al_cons(make_hsstate(
                            sansio_stage_ee_done(),
                            hsstate_kex_hybrid(Hs),
                            hsstate_hs_rx_seq(Hs),
                            hsstate_wrapped_sec(Hs),
                            Tr1,
                            RestPs,
                            RestLen,
                            Alpn,
                            nil,
                            "",
                            ""
                        ), result:none())
                    )
            end;
            false -> case ((Stage =:= sansio_stage_ee_done()) andalso (Typ =:= 13)) of
                true -> Cr = parse_cert_req(Msg),
                case ((Cr =:= nil orelse Cr =:= []) orelse
                    ((not (Cred =:= nil orelse Cred =:= [])) andalso (not al_truthy(al_cdr(Cr))))) of
                    true -> result:err("ERR_NET_PROTO");
                    false ->
                        result:ok(
                            al_cons(make_hsstate(
                                sansio_stage_cr_done(),
                                hsstate_kex_hybrid(Hs),
                                hsstate_hs_rx_seq(Hs),
                                hsstate_wrapped_sec(Hs),
                                Tr1,
                                RestPs,
                                RestLen,
                                hsstate_alpn(Hs),
                                nil,
                                "",
                                ("1" ++ al_car(Cr))
                            ), result:none())
                        )
                end;
                false -> case (((Stage =:= sansio_stage_ee_done()) orelse (Stage =:= sansio_stage_cr_done())) andalso
                    (Typ =:= 11)) of
                    true -> Ders = parse_cert_msg(Msg),
                    case (Ders =:= nil orelse Ders =:= []) of
                        true -> result:err("ERR_NET_PROTO");
                        false ->
                            result:ok(
                                al_cons(make_hsstate(
                                    sansio_stage_cert_done(),
                                    hsstate_kex_hybrid(Hs),
                                    hsstate_hs_rx_seq(Hs),
                                    hsstate_wrapped_sec(Hs),
                                    Tr1,
                                    RestPs,
                                    RestLen,
                                    hsstate_alpn(Hs),
                                    Ders,
                                    "",
                                    hsstate_cr_ctx(Hs)
                                ), result:none())
                            )
                    end;
                    false -> case ((Stage =:= sansio_stage_cert_done()) andalso (Typ =:= 15)) of
                        true -> Cv = parse_cert_verify_msg(Msg),
                        Ders_1 = hsstate_cert_ders(Hs),
                        Hl = acr_tls_crypto:tls_cipher_hash_len(ctag_to_cipher(slotbag_ctag(Bag0))),
                        case ((Cv =:= nil orelse Cv =:= []) orelse (Ders_1 =:= nil orelse Ders_1 =:= [])) of
                            true -> result:err("ERR_NET_PROTO");
                            false ->
                                case x509:x509_parse_der(al_car(Ders_1)) of
                                    _ -> result:err("ERR_NET_PROTO");
                                    _ -> Pub = x509_ext:x509cert_spki(leaf),
                                    ThCert = acr_tls_crypto:tls_hash(Hl, Tr0),
                                    case (not al_truthy(verify_server_cv(al_car(Cv), al_cdr(Cv), Pub, ThCert))) of
                                        true -> result:err("ERR_NET_PROTO");
                                        false ->
                                            result:ok(
                                                al_cons(make_hsstate(
                                                    sansio_stage_cv_done(),
                                                    hsstate_kex_hybrid(Hs),
                                                    hsstate_hs_rx_seq(Hs),
                                                    hsstate_wrapped_sec(Hs),
                                                    Tr1,
                                                    RestPs,
                                                    RestLen,
                                                    hsstate_alpn(Hs),
                                                    Ders_1,
                                                    spki_canonical_bytes(Pub),
                                                    hsstate_cr_ctx(Hs)
                                                ), result:none())
                                            )
                                    end;
                                    _ -> nil
                                end
                        end;
                        false -> case ((Stage =:= sansio_stage_cv_done()) andalso (Typ =:= 20)) of
                            true -> case (RestLen > 0) of
                                true -> result:err("ERR_NET_PROTO");
                                false -> result:ok(al_cons(Hs, result:some(finish_handshake(Ctx, Cfg, Cred, Bag0, Hs, Msg, Tq, LoMs, HiMs, OutCap))))
                            end;
                            false -> result:err("ERR_NET_PROTO")
                        end
                    end
                end
            end
        end
    end.

%% Drain all complete 4-byte-framed handshake messages buffered in hs.frag-pieces, joining only once ready.
% local
% -spec drain_enc_hs_msgs(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, slotbag(), hsstate(), integer(), integer(), integer(), integer()) -> result:result({hsstate(), result:option(sansiostep())}, string()).
drain_enc_hs_msgs(Ctx, Cfg, Cred, Bag0, Hs, Tq, LoMs, HiMs, OutCap) ->
    Fl = hsstate_frag_len(Hs),
    case (Fl < 4) of
        true -> result:ok(al_cons(Hs, result:none()));
        false ->
            Mlen = frag_peek_mlen(hsstate_frag_pieces(Hs)),
            case (Mlen > max_hs_frag()) of
                true -> result:err("ERR_SIZE");
                false -> case (Fl < Mlen) of
                    true -> result:ok(al_cons(Hs, result:none()));
                    false -> Fb = frag_join(hsstate_frag_pieces(Hs)),
                    Msg = al_sub(Fb, 0, Mlen),
                    Rem = al_wrap((Fl - Mlen)),
                    RestPs = case (Rem =:= 0) of
                        true -> nil;
                        false -> [al_sub(Fb, Mlen, Fl)]
                    end,
                    case apply_enc_hs_msg(Ctx, Cfg, Cred, Bag0, Hs, Msg, RestPs, Rem, Tq, LoMs, HiMs, OutCap) of
                        _ -> result:err(e);
                        _ -> case al_cdr(pr) of
                            _ -> result:ok(pr);
                            _ -> drain_enc_hs_msgs(Ctx, Cfg, Cred, Bag0, al_car(pr), Tq, LoMs, HiMs, OutCap);
                            _ -> nil
                        end;
                        _ -> nil
                    end
                end
            end
    end.

%% Decrypt and validate one encrypted server handshake record (type 23), returning its non-empty HS fragment.
% local
% -spec decrypt_hs_frag(slotbag(), integer(), integer(), string()) -> result:result(string(), string()).
decrypt_hs_frag(Bag0, Seq, Fl, Rec) ->
    Cipher = ctag_to_cipher(slotbag_ctag(Bag0)),
    Halg = cipher_to_halg(Cipher),
    SShs = slotbag_s2(Bag0),
    SShk = slotbag_s3(Bag0),
    case ((al_len(Rec) < 22) orelse
        (not (al_at(Rec, 0) =:= 23)) orelse
        (not (al_at(Rec, 1) =:= 3)) orelse
        (not (al_at(Rec, 2) =:= 3)) orelse
        (not (al_wrap((5 + acr_tls_crypto:u16_be_at(Rec, 3))) =:= al_len(Rec))) orelse
        (acr_tls_crypto:u16_be_at(Rec, 3) > max_ciphertext()) orelse
        (Cipher =< 0) orelse
        (SShs =< 0) orelse
        (SShk =< 0) orelse
        (not al_truthy(secret_slot_live_p(SShs))) orelse
        (not al_truthy(secret_slot_live_p(SShk)))) of
        true -> result:err("ERR_NET_PROTO");
        false -> case (Seq >= 64) of
            true -> result:err("ERR_LIMIT");
            false -> Hdr = al_sub(Rec, 0, 5),
            Ct = al_sub(Rec, 5, al_len(Rec)),
            Iv = secret_slot_hkdf_iv12(Halg, SShs, sansio_hkdf_label(12, "iv", "")),
            Inner = case (al_len(Iv) =:= 12) of
                true -> acr_tls_pqc:tls_slot_open(Cipher, SShk, sansio_tls_nonce(Iv, Seq), Hdr, Ct);
                false -> nil
            end,
            case (Inner =:= nil orelse Inner =:= []) of
                true -> result:err("ERR_TLS_BAD_RECORD_MAC");
                false ->
                    Sp = strip_inner(Inner),
                    case ((Sp =:= nil orelse Sp =:= []) orelse (not (al_car(Sp) =:= 22))) of
                        true -> result:err("ERR_NET_PROTO");
                        false -> case ((al_len(al_cdr(Sp)) =:= 0) orelse (al_len(al_cdr(Sp)) > max_plaintext())) of
                            true -> result:err("ERR_NET_PROTO");
                            false -> case (al_wrap((Fl + al_len(al_cdr(Sp)))) > max_hs_frag()) of
                                true -> result:err("ERR_SIZE");
                                false -> result:ok(al_cdr(Sp))
                            end
                        end
                    end
            end
        end
    end.

%% Decrypt one encrypted server handshake record (type 23) and push its inner HS fragment onto the piece stack.
% local
% -spec step_enc_hs_record(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, slotbag(), hsstate(), string(), integer(), integer(), integer(), integer()) -> result:result({hsstate(), result:option(sansiostep())}, string()).
step_enc_hs_record(Ctx, Cfg, Cred, Bag0, Hs, Rec, Tq, LoMs, HiMs, OutCap) ->
    Seq = hsstate_hs_rx_seq(Hs),
    Fl = hsstate_frag_len(Hs),
    case decrypt_hs_frag(Bag0, Seq, Fl, Rec) of
        _ -> result:err(e);
        _ -> drain_enc_hs_msgs(
            Ctx,
            Cfg,
            Cred,
            Bag0,
            make_hsstate(
                hsstate_stage(Hs),
                hsstate_kex_hybrid(Hs),
                al_wrap((Seq + 1)),
                hsstate_wrapped_sec(Hs),
                hsstate_transcript(Hs),
                frag_piece_push(hsstate_frag_pieces(Hs), frag),
                al_wrap((Fl + al_len(frag))),
                hsstate_alpn(Hs),
                hsstate_cert_ders(Hs),
                hsstate_cv_pubkey(Hs),
                hsstate_cr_ctx(Hs)
            ),
            Tq,
            LoMs,
            HiMs,
            OutCap
        );
        _ -> nil
    end.

%% Zero-reencode fast path for encrypted HS records when dec is nil and hs-state has empty embedded frag-buf:
%% partial fragments update only ctx.(rx-seq, hs-frag-pieces, hs-frag-len) in O(log N); decodes hs-state only once ready.
% local
% -spec step_enc_hs_fast(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, slotbag(), integer(), list(string()), integer(), string(), integer(), integer(), integer(), integer()) -> result:result({sansiocorectx(), result:option({hsstate(), result:option(sansiostep())})}, string()).
step_enc_hs_fast(Ctx, Cfg, Cred, Bag0, Cseq, Ps0, Fl0, Rec, Tq, LoMs, HiMs, OutCap) ->
    case (not al_truthy(ctx_frags_valid_p(Ctx))) of
        true -> result:err("ERR_STATE");
        false ->
            case decrypt_hs_frag(Bag0, Cseq, Fl0, Rec) of
                _ -> result:err(e);
                _ -> Ps1 = frag_piece_push(Ps0, frag),
                Fl1 = al_wrap((Fl0 + al_len(frag))),
                Nseq = al_wrap((Cseq + 1)),
                case (Fl1 < 4) of
                    true -> result:ok(al_cons(ctx_with_frags(Ctx, Nseq, Ps1, Fl1), result:none()));
                    false ->
                        Mlen = frag_peek_mlen(Ps1),
                        case (Mlen > max_hs_frag()) of
                            true -> result:err("ERR_SIZE");
                            false -> case (Fl1 < Mlen) of
                                true -> result:ok(al_cons(ctx_with_frags(Ctx, Nseq, Ps1, Fl1), result:none()));
                                false -> Blob = sansiocorectx_hs_state(Ctx),
                                Hs0 = decode_hs_state(al_sub(Blob, 34, al_len(Blob))),
                                case (Hs0 =:= nil orelse Hs0 =:= []) of
                                    true -> result:err("ERR_STATE");
                                    false ->
                                        case drain_enc_hs_msgs(
    Ctx,
    Cfg,
    Cred,
    Bag0,
    make_hsstate(
        hsstate_stage(Hs0),
        hsstate_kex_hybrid(Hs0),
        Nseq,
        hsstate_wrapped_sec(Hs0),
        hsstate_transcript(Hs0),
        Ps1,
        Fl1,
        hsstate_alpn(Hs0),
        hsstate_cert_ders(Hs0),
        hsstate_cv_pubkey(Hs0),
        hsstate_cr_ctx(Hs0)
    ),
    Tq,
    LoMs,
    HiMs,
    OutCap
) of
                                            _ -> result:err(e);
                                            _ -> result:ok(al_cons(Ctx, result:some(pr)));
                                            _ -> nil
                                        end
                                end
                            end
                        end
                end;
                _ -> nil
            end
    end.

%% True iff rec is the 6-byte RFC 8446 Section D.4 middlebox ChangeCipherSpec dummy record.
% local
% -spec ccs_record_p(string()) -> boolean().
ccs_record_p(Rec) ->
    ((al_len(Rec) =:= 6) andalso
        (al_at(Rec, 0) =:= 20) andalso
        (al_at(Rec, 1) =:= 3) andalso
        (al_at(Rec, 2) =:= 3) andalso
        (al_at(Rec, 3) =:= 0) andalso
        (al_at(Rec, 4) =:= 1) andalso
        (al_at(Rec, 5) =:= 1)).

%% Finalize a terminal SansIoStep returned by drain-enc-hs-msgs, rejecting trailing bytes on Done/Ok fail-closed.
% local
% -spec finish_enc_step(sansiostep(), sansiocorectx(), {slotbag(), hsstate()} | nil, slotbag(), hsstate() | nil, integer(), integer(), integer(), string()) -> sansiostep().
finish_enc_step(Step, Ctx, Dec, Bag0, Hs0, Cid, End, N, OutAcc) ->
    case Step of
        {sansstepdone, CtxRdy, Cfin, Pinfo} -> case ((End =:= N) andalso (al_len(OutAcc) =:= 0)) of
            true -> {sansstepdone, CtxRdy, Cfin, Pinfo};
            false -> fail_step(CtxRdy, "ERR_NET_PROTO")
        end;
        {sansstepretry, _, Code} -> {sansstepretry, case ((Dec =:= nil orelse Dec =:= []) orelse (Hs0 =:= nil orelse Hs0 =:= [])) of
    true -> Ctx;
    false -> ctx_with_hs(Ctx, Bag0, Hs0)
end, Code};
        {sansstepfatal, _, Code_1} -> fail_step(Ctx, Code_1);
        {sansstepok, Ctx1, Out1, _} -> case (End =:= N) of
            true -> {sansstepok, Ctx1, Out1, {sansevnone}};
            false -> fail_step(Ctx1, "ERR_NET_PROTO")
        end;
        _ -> nil
    end.

%% Loop over one or more concatenated 5-byte-framed handshake records, retaining structured fragments across
%% both batched records and single-record provider calls with zero per-record closure or hs-state re-encoding.
% local
% -spec on_hs_records_loop(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, string(), integer(), string(), {slotbag(), hsstate()} | nil, integer(), integer(), integer(), integer()) -> sansiostep().
on_hs_records_loop(Ctx, Cfg, Cred, Buf, Off, OutAcc, Dec, Tq, LoMs, HiMs, OutCap) ->
    N = al_len(Buf),
    Cid = sansiocorectx_ctx_id(Ctx),
    case (Off =:= N) of
        true -> {sansstepok, case (Dec =:= nil orelse Dec =:= []) of
    true -> Ctx;
    false -> ctx_with_hs(Ctx, al_car(Dec), al_cdr(Dec))
end, OutAcc, {sansevnone}};
        false -> case (al_wrap((Off + 5)) > N) of
            true -> fail_step(Ctx, "ERR_NET_PROTO");
            false -> Plen = acr_tls_crypto:u16_be_at(Buf, al_wrap((Off + 3))),
            End = al_wrap((al_wrap((Off + 5)) + Plen)),
            case ((Plen > max_ciphertext()) orelse (End > N)) of
                true -> fail_step(Ctx, "ERR_NET_PROTO");
                false -> case (al_truthy(sansiocorectx_wiped(Ctx)) orelse
                    (sansiocorectx_epoch(Ctx) > 0) orelse
                    (sansiocorectx_slot_handle(Ctx) =< 0)) of
                    true -> fail_step(Ctx, "ERR_STATE");
                    false -> Rec = al_sub(Buf, Off, End),
                    case ((al_len(OutAcc) > 0) andalso (not al_truthy(ccs_record_p(Rec)))) of
                        true -> fail_step(Ctx, "ERR_NET_PROTO");
                        false -> case al_truthy(ccs_record_p(Rec)) of
                            true -> case ((Dec =:= nil orelse Dec =:= []) andalso (not al_truthy(ctx_frags_valid_p(Ctx)))) of
                                true -> fail_step(Ctx, "ERR_STATE");
                                false -> on_hs_records_loop(Ctx, Cfg, Cred, Buf, End, OutAcc, Dec, Tq, LoMs, HiMs, OutCap)
                            end;
                            false -> HsBlob = sansiocorectx_hs_state(Ctx),
                            BagF = case (Dec =:= nil orelse Dec =:= []) of
                                true -> decode_slot_bag(HsBlob, 72);
                                false -> nil
                            end,
                            Bseq = case (BagF =:= nil orelse BagF =:= []) of
                                true -> -1;
                                false -> enc_hs_fast_seq(HsBlob)
                            end,
                            Cseq = sansiocorectx_rx_seq(Ctx),
                            case ((Dec =:= nil orelse Dec =:= []) andalso
                                (not (BagF =:= nil orelse BagF =:= [])) andalso
                                (Bseq >= 0) andalso
                                (Cseq >= Bseq)) of
                                true ->
                                    case step_enc_hs_fast(
    Ctx,
    Cfg,
    Cred,
    BagF,
    Cseq,
    sansiocorectx_hs_frag_pieces(Ctx),
    sansiocorectx_hs_frag_len(Ctx),
    Rec,
    Tq,
    LoMs,
    HiMs,
    OutCap
) of
                                        _ -> wipe_slot_bag_bang(BagF),
                                        fail_step(Ctx, e);
                                        _ -> case al_cdr(fr) of
                                            _ -> on_hs_records_loop(al_car(fr), Cfg, Cred, Buf, End, OutAcc, nil, Tq, LoMs, HiMs, OutCap);
                                            _ -> case al_cdr(pr) of
                                                _ -> on_hs_records_loop(
                                                    Ctx,
                                                    Cfg,
                                                    Cred,
                                                    Buf,
                                                    End,
                                                    OutAcc,
                                                    al_cons(BagF, al_car(pr)),
                                                    Tq,
                                                    LoMs,
                                                    HiMs,
                                                    OutCap
                                                );
                                                _ -> finish_enc_step(step, Ctx, nil, BagF, nil, Cid, End, N, OutAcc);
                                                _ -> nil
                                            end;
                                            _ -> nil
                                        end;
                                        _ -> nil
                                    end;
                                false ->
                                    Cur = case (Dec =:= nil orelse Dec =:= []) of
                                        true -> decode_ctx_hs(Ctx);
                                        false -> Dec
                                    end,
                                    case (Cur =:= nil orelse Cur =:= []) of
                                        true -> fail_step(Ctx, "ERR_STATE");
                                        false ->
                                            Bag0 = al_car(Cur),
                                            Hs = al_cdr(Cur),
                                            case ((hsstate_stage(Hs) =:= sansio_stage_ch_sent()) orelse
                                                (hsstate_stage(Hs) =:= sansio_stage_hrr_sent())) of
                                                true ->
                                                    case step_server_hello(Ctx, Cfg, Bag0, Hs, Rec, OutCap) of
                                                        {sansstepok, Ctx1, Out1, _} -> on_hs_records_loop(
                                                            Ctx1,
                                                            Cfg,
                                                            Cred,
                                                            Buf,
                                                            End,
                                                            case (al_len(Out1) =:= 0) of
                                                                true -> OutAcc;
                                                                false -> (OutAcc ++ Out1)
                                                            end,
                                                            nil,
                                                            Tq,
                                                            LoMs,
                                                            HiMs,
                                                            OutCap
                                                        );
                                                        {sansstepdone, CtxRdy, _, _} -> fail_step(CtxRdy, "ERR_NET_PROTO");
                                                        {sansstepretry, CtxR, Code} -> {sansstepretry, CtxR, Code};
                                                        {sansstepfatal, Fid, Code_1} -> {sansstepfatal, Fid, Code_1};
                                                        _ -> nil
                                                    end;
                                                false ->
                                                    case step_enc_hs_record(Ctx, Cfg, Cred, Bag0, Hs, Rec, Tq, LoMs, HiMs, OutCap) of
                                                        _ -> wipe_slot_bag_bang(Bag0),
                                                        fail_step(Ctx, e);
                                                        _ -> case al_cdr(pr) of
                                                            _ -> on_hs_records_loop(
                                                                Ctx,
                                                                Cfg,
                                                                Cred,
                                                                Buf,
                                                                End,
                                                                OutAcc,
                                                                al_cons(Bag0, al_car(pr)),
                                                                Tq,
                                                                LoMs,
                                                                HiMs,
                                                                OutCap
                                                            );
                                                            _ -> finish_enc_step(step, Ctx, Dec, Bag0, Hs, Cid, End, N, OutAcc);
                                                            _ -> nil
                                                        end;
                                                        _ -> nil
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

%% Advance the sans-I/O TLS 1.3 handshake with optional mTLS client credential (handles HRR and CertificateRequest).
% -spec sansio_on_hs_record_mtls(sansiocorectx(), sansiocfg(), sansioclientcred() | nil, string(), integer(), integer(), integer(), integer()) -> sansiostep().
sansio_on_hs_record_mtls(Ctx, Cfg, Cred, RecBytes, Tq, LoMs, HiMs, OutCap) ->
    case (al_len(RecBytes) =< 0) of
        true ->
            sansio_wipe_ctx_slots_bang(Ctx),
            {sansstepfatal, sansiocorectx_ctx_id(Ctx), "ERR_NET_PROTO"};
        false ->
            Multi = ((al_len(RecBytes) >= 5) andalso
                (al_wrap((5 + acr_tls_crypto:u16_be_at(RecBytes, 3))) < al_len(RecBytes))),
            MinCap = case (Cred =:= nil orelse Cred =:= []) of
                true -> 352;
                false -> al_wrap((432 + al_len(sansioclientcred_cert_der(Cred))))
            end,
            case (al_truthy(Multi) andalso (OutCap < MinCap)) of
                true -> {sansstepretry, Ctx, "ERR_SIZE"};
                false -> on_hs_records_loop(Ctx, Cfg, Cred, RecBytes, 0, "", nil, Tq, LoMs, HiMs, OutCap)
            end
    end.

%% Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight).
% -spec sansio_on_hs_record(sansiocorectx(), sansiocfg(), string(), integer(), integer(), integer(), integer()) -> sansiostep().
sansio_on_hs_record(Ctx, Cfg, RecBytes, Tq, LoMs, HiMs, OutCap) ->
    sansio_on_hs_record_mtls(Ctx, Cfg, nil, RecBytes, Tq, LoMs, HiMs, OutCap).

%% Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body.
% local
% -spec valid_nst_loop(string(), integer(), integer(), integer()) -> boolean().
valid_nst_loop(Body, Off, N, Cnt) ->
    case (Off =:= N) of
        true -> (Cnt > 0);
        false -> case ((Cnt >= 8) orelse (al_wrap((Off + 17)) > N) orelse (not (al_at(Body, Off) =:= 4))) of
            true -> nil;
            false -> Mlen = al_wrap((4 + acr_tls_crypto:u24_be_at(Body, al_wrap((Off + 1))))),
            End = al_wrap((Off + Mlen)),
            case ((Mlen < 17) orelse (End > N)) of
                true -> nil;
                false ->
                    Msg = al_sub(Body, Off, End),
                    TOff = al_wrap((13 + al_at(Msg, 12))),
                    case (al_wrap((TOff + 2)) > Mlen) of
                        true -> nil;
                        false ->
                            Tlen = acr_tls_crypto:u16_be_at(Msg, TOff),
                            case ((Tlen =< 0) orelse al_null(parse_exts_exact(Msg, al_wrap((al_wrap((TOff + 2)) + Tlen))))) of
                                true -> nil;
                                false -> valid_nst_loop(Body, End, N, al_wrap((Cnt + 1)))
                            end
                    end
            end
        end
    end.

%% True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly).
% local
% -spec valid_nst_p(string()) -> boolean().
valid_nst_p(Body) ->
    valid_nst_loop(Body, 0, al_len(Body), 0).

%% Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
%% Uses cached epoch RX key/IV/AES-GCM schedule with zero-copy in-place RFC 8446 §5.4 padding strip inside
%% secret-slot-tls13-open; advances rx-seq (or rotates RX half on KeyUpdate); wipes on fatal error/alert.
% -spec sansio_open_app(sansiocorectx(), string(), integer()) -> sansiostep().
sansio_open_app(Ctx, RecBytes, OutCap) ->
    Cid = sansiocorectx_ctx_id(Ctx),
    PairSl = sansiocorectx_slot_handle(Ctx),
    Stag = ready_slot_stag(Ctx),
    case (Stag =< 0) of
        true -> fail_step(Ctx, "ERR_STATE");
        false -> case ((sansiocorectx_rx_seq(Ctx) < 0) orelse
            (sansiocorectx_rx_seq(Ctx) >= sansiocorectx_aead_limit(Ctx))) of
            true -> fail_step(Ctx, "ERR_LIMIT");
            false -> case ((al_len(RecBytes) < 22) orelse
                (not (al_at(RecBytes, 0) =:= 23)) orelse
                (not (al_at(RecBytes, 1) =:= 3)) orelse
                (not (al_at(RecBytes, 2) =:= 3)) orelse
                (not (al_wrap((5 + acr_tls_crypto:u16_be_at(RecBytes, 3))) =:= al_len(RecBytes))) orelse
                (acr_tls_crypto:u16_be_at(RecBytes, 3) > max_ciphertext())) of
                true -> fail_step(Ctx, "ERR_NET_PROTO");
                false -> Sp = secret_slot_tls13_open(Stag, PairSl, sansiocorectx_rx_seq(Ctx), RecBytes),
                case (Sp =:= nil orelse Sp =:= []) of
                    true -> fail_step(Ctx, "ERR_TLS_BAD_RECORD_MAC");
                    false ->
                        Ict = al_car(Sp),
                        Body = al_cdr(Sp),
                        case (Ict =:= 0) of
                            true -> fail_step(Ctx, "ERR_NET_PROTO");
                            false ->
                                CtxNext = make_sansiocorectx(
                                    Cid,
                                    sansiocorectx_epoch(Ctx),
                                    sansiocorectx_tx_seq(Ctx),
                                    al_wrap((sansiocorectx_rx_seq(Ctx) + 1)),
                                    sansiocorectx_aead_limit(Ctx),
                                    sansiocorectx_suite_id(Ctx),
                                    nil,
                                    PairSl,
                                    "",
                                    nil,
                                    0
                                ),
                                case (Ict =:= 23) of
                                    true -> case (al_len(Body) > max_plaintext()) of
                                        true -> fail_step(Ctx, "ERR_NET_PROTO");
                                        false -> case (al_len(Body) > OutCap) of
                                            true -> {sansstepretry, Ctx, "ERR_SIZE"};
                                            false -> {sansstepok, CtxNext, Body, {sansevplaintext, Body}}
                                        end
                                    end;
                                    false -> case (Ict =:= 21) of
                                        true -> case (not (al_len(Body) =:= 2)) of
                                            true -> fail_step(Ctx, "ERR_NET_PROTO");
                                            false ->
                                                Lvl = al_at(Body, 0),
                                                Desc = al_at(Body, 1),
                                                case (not ((Lvl =:= 1) orelse (Lvl =:= 2))) of
                                                    true -> fail_step(Ctx, "ERR_NET_PROTO");
                                                    false -> case (Desc =:= 0) of
                                                        true -> {sansstepok, CtxNext, "", {sansevclosenotify}};
                                                        false -> case ((Lvl =:= 1) andalso (Desc =:= 90)) of
                                                            true -> {sansstepok, CtxNext, "", {sansevnone}};
                                                            false -> CtxW = sansio_scrub_ctx_bang(CtxNext),
                                                            {sansstepok, CtxW, "", {sansevfatalalert, Desc}}
                                                        end
                                                    end
                                                end
                                        end;
                                        false -> case (Ict =:= 22) of
                                            true -> case ((al_len(Body) =:= 5) andalso
                                                (al_at(Body, 0) =:= 24) andalso
                                                (acr_tls_crypto:u24_be_at(Body, 1) =:= 1) andalso
                                                (al_at(Body, 4) =< 1)) of
                                                true -> Req = (al_at(Body, 4) =:= 1),
                                                Cipher = ctag_to_cipher(Stag),
                                                Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
                                                Halg = cipher_to_halg(Cipher),
                                                TxSec = secret_slot_slice(PairSl, 0, Hl),
                                                RxSec = secret_slot_slice(PairSl, Hl, Hl),
                                                NrxSec = case (RxSec > 0) of
                                                    true -> secret_slot_hkdf_expand(Halg, RxSec, sansio_hkdf_label(Hl, "traffic upd", ""), Hl);
                                                    false -> 0
                                                end,
                                                NewPair = case ((TxSec > 0) andalso (NrxSec > 0)) of
                                                    true -> secret_slot_concat(TxSec, NrxSec);
                                                    false -> 0
                                                end,
                                                _W = acr_tls_pqc:tls_slot_wipe_all_bang(TxSec, RxSec, NrxSec, 0),
                                                case (NewPair =< 0) of
                                                    true -> fail_step(Ctx, "ERR_STATE");
                                                    false ->
                                                        secret_slot_wipe_bang(PairSl),
                                                        CtxKu = make_sansiocorectx(
                                                            Cid,
                                                            al_wrap((sansiocorectx_epoch(Ctx) + 1)),
                                                            sansiocorectx_tx_seq(Ctx),
                                                            0,
                                                            sansiocorectx_aead_limit(Ctx),
                                                            sansiocorectx_suite_id(Ctx),
                                                            nil,
                                                            NewPair,
                                                            "",
                                                            nil,
                                                            0
                                                        ),
                                                        {sansstepok, CtxKu, "", {sansevkeyupdate, Req}}
                                                end;
                                                false -> case al_truthy(valid_nst_p(Body)) of
                                                    true -> {sansstepok, CtxNext, "", {sansevnone}};
                                                    false -> fail_step(Ctx, "ERR_NET_PROTO")
                                                end
                                            end;
                                            false -> fail_step(Ctx, "ERR_NET_PROTO")
                                        end
                                    end
                                end
                        end
                end
            end
        end
    end.

%% Seal an inner plaintext with content type ict using cached TX key/IV/AES-GCM schedule for pair-slot at tx-seq.
% local
% -spec seal_inner_record(sansiocorectx(), integer(), string(), integer()) -> sansiostep().
seal_inner_record(Ctx, Ict, Body, OutCap) ->
    Cid = sansiocorectx_ctx_id(Ctx),
    PairSl = sansiocorectx_slot_handle(Ctx),
    Need = al_wrap((22 + al_len(Body))),
    case (al_truthy(sansiocorectx_wiped(Ctx)) orelse (PairSl =< 0)) of
        true -> fail_step(Ctx, "ERR_STATE");
        false -> case (sansiocorectx_epoch(Ctx) < 1) of
            true -> {sansstepretry, Ctx, "ERR_STATE"};
            false -> Stag = ready_slot_stag(Ctx),
            case (Stag =< 0) of
                true -> fail_step(Ctx, "ERR_STATE");
                false -> case ((sansiocorectx_tx_seq(Ctx) < 0) orelse
                    (sansiocorectx_tx_seq(Ctx) >= sansiocorectx_aead_limit(Ctx))) of
                    true -> fail_step(Ctx, "ERR_LIMIT");
                    false -> case (al_len(Body) > max_plaintext()) of
                        true -> fail_step(Ctx, "ERR_SIZE");
                        false -> case (OutCap < Need) of
                            true -> {sansstepretry, Ctx, "ERR_SIZE"};
                            false -> Wire = secret_slot_tls13_seal(Stag, PairSl, sansiocorectx_tx_seq(Ctx), Ict, Body),
                            case (not (al_len(Wire) =:= Need)) of
                                true -> fail_step(Ctx, "ERR_STATE");
                                false ->
                                    {sansstepok, make_sansiocorectx(
    Cid,
    sansiocorectx_epoch(Ctx),
    al_wrap((sansiocorectx_tx_seq(Ctx) + 1)),
    sansiocorectx_rx_seq(Ctx),
    sansiocorectx_aead_limit(Ctx),
    sansiocorectx_suite_id(Ctx),
    nil,
    PairSl,
    "",
    nil,
    0
), Wire, {sansevnone}}
                            end
                        end
                    end
                end
            end
        end
    end.

%% Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap.
% -spec sansio_seal_app(sansiocorectx(), string(), integer()) -> sansiostep().
sansio_seal_app(Ctx, Pt, OutCap) ->
    seal_inner_record(Ctx, 23, Pt, OutCap).

%% Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing.
% -spec sansio_seal_key_update(sansiocorectx(), boolean(), integer()) -> sansiostep().
sansio_seal_key_update(Ctx, UpdateReq, OutCap) ->
    Cid = sansiocorectx_ctx_id(Ctx),
    PairSl = sansiocorectx_slot_handle(Ctx),
    KuBody = hs_msg(
        24,
        bytes_byte(
            case al_truthy(UpdateReq) of
                true -> 1;
                false -> 0
            end
        )
    ),
    case (not al_truthy(sansio_ctx_slots_live_p(Ctx))) of
        true -> fail_step(Ctx, "ERR_STATE");
        false -> case (OutCap < 27) of
            true -> {sansstepretry, Ctx, "ERR_SIZE"};
            false -> case seal_inner_record(Ctx, 22, KuBody, OutCap) of
                {sansstepok, _, Wire, _} -> Cipher = ready_slot_cipher(sansiocorectx_suite_id(Ctx), secret_slot_len(PairSl)),
                Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
                Halg = cipher_to_halg(Cipher),
                TxSec = secret_slot_slice(PairSl, 0, Hl),
                RxSec = secret_slot_slice(PairSl, Hl, Hl),
                NtxSec = case (TxSec > 0) of
                    true -> secret_slot_hkdf_expand(Halg, TxSec, sansio_hkdf_label(Hl, "traffic upd", ""), Hl);
                    false -> 0
                end,
                NewPair = case ((NtxSec > 0) andalso (RxSec > 0)) of
                    true -> secret_slot_concat(NtxSec, RxSec);
                    false -> 0
                end,
                _W = acr_tls_pqc:tls_slot_wipe_all_bang(TxSec, RxSec, NtxSec, 0),
                case (NewPair =< 0) of
                    true -> fail_step(Ctx, "ERR_STATE");
                    false ->
                        secret_slot_wipe_bang(PairSl),
                        {sansstepok, make_sansiocorectx(
    Cid,
    al_wrap((sansiocorectx_epoch(Ctx) + 1)),
    0,
    sansiocorectx_rx_seq(Ctx),
    sansiocorectx_aead_limit(Ctx),
    sansiocorectx_suite_id(Ctx),
    nil,
    NewPair,
    "",
    nil,
    0
), Wire, {sansevnone}}
                end;
                {sansstepretry, CtxR, Code} -> {sansstepretry, CtxR, Code};
                {sansstepfatal, Fid, Code_1} -> {sansstepfatal, Fid, Code_1};
                {sansstepdone, _, _, _} -> fail_step(Ctx, "ERR_STATE");
                _ -> nil
            end
        end
    end.

%% Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key.
% -spec sansio_seal_close_notify(sansiocorectx(), integer()) -> sansiostep().
sansio_seal_close_notify(Ctx, OutCap) ->
    case (not al_truthy(sansio_ctx_slots_live_p(Ctx))) of
        true -> fail_step(Ctx, "ERR_STATE");
        false -> seal_inner_record(Ctx, 21, (bytes_byte(1) ++ bytes_byte(0)), OutCap)
    end.

%% Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx.
% -spec sansio_scrub_ctx_bang(sansiocorectx()) -> sansiocorectx().
sansio_scrub_ctx_bang(Ctx) ->
    _W = sansio_wipe_ctx_slots_bang(Ctx),
    make_sansiocorectx(
        sansiocorectx_ctx_id(Ctx),
        sansiocorectx_epoch(Ctx),
        sansiocorectx_tx_seq(Ctx),
        sansiocorectx_rx_seq(Ctx),
        sansiocorectx_aead_limit(Ctx),
        sansiocorectx_suite_id(Ctx),
        true,
        0,
        "",
        nil,
        0
    ).

%% Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share).
% local
% -spec build_server_hello_msg(string(), integer(), integer(), string()) -> string().
build_server_hello_msg(ShRand, Cipher, Grp, Share) ->
    Exts = (tls_ext(43, (bytes_byte(3) ++ bytes_byte(4))) ++ tls_ext(51, encode_key_share_entry(Grp, Share))),
    Sb = strbuf_new(al_wrap((48 + al_len(Exts)))),
    Sb_1 = strbuf_push_byte_bang(strbuf_push_byte_bang(Sb, 3), 3),
    Sb_2 = strbuf_push_byte_bang(strbuf_push_str_bang(Sb_1, ShRand), 0),
    Sb_3 = strbuf_push_byte_bang(push_u16_be(Sb_2, Cipher), 0),
    Sb_4 = strbuf_push_str_bang(push_u16_be(Sb_3, al_len(Exts)), Exts),
    hs_msg(2, strbuf_to_str(Sb_4)).

%% Build an RFC 8446 Certificate handshake message from DER cert list.
% local
% !unique: Sb: !strbuf
% -spec build_cert_entries_loop(list(string()), strbuf()) -> string().
build_cert_entries_loop(Ders, Sb) ->
    case (Ders =:= nil orelse Ders =:= []) of
        true -> strbuf_to_str(Sb);
        false ->
            D = al_car(Ders),
            S1 = push_u16_be(strbuf_push_str_bang(push_u24_be(Sb, al_len(D)), D), 0),
            build_cert_entries_loop(al_cdr(Ders), S1)
    end.

%% Encode an RFC 8446 Certificate handshake message with empty context.
% local
% -spec build_cert_msg(list(string())) -> string().
build_cert_msg(Ders) ->
    Entries = build_cert_entries_loop(Ders, strbuf_new(256)),
    Sb = strbuf_push_str_bang(
        push_u24_be(strbuf_push_byte_bang(strbuf_new(al_wrap((4 + al_len(Entries)))), 0), al_len(Entries)),
        Entries
    ),
    hs_msg(11, strbuf_to_str(Sb)).

%% Parse ClientHello record header & first key_share entry with full bounds checks.
% local
% -spec extract_ch_first_kex(string()) -> result:result({string(), integer(), string()}, string()).
extract_ch_first_kex(ChRec) ->
    case ((al_len(ChRec) < 50) orelse
        (not (al_at(ChRec, 0) =:= 22)) orelse
        (not (al_wrap((5 + acr_tls_crypto:u16_be_at(ChRec, 3))) =:= al_len(ChRec)))) of
        true -> result:err("ERR_NET_PROTO");
        false ->
            ChMsg = al_sub(ChRec, 5, al_len(ChRec)),
            Clen = al_len(ChMsg),
            case ((Clen < 42) orelse
                (not (al_at(ChMsg, 0) =:= 1)) orelse
                (not (al_wrap((4 + acr_tls_crypto:u24_be_at(ChMsg, 1))) =:= Clen))) of
                true -> result:err("ERR_NET_PROTO");
                false ->
                    CsOff = al_wrap((39 + al_at(ChMsg, 38))),
                    case (al_wrap((CsOff + 2)) > Clen) of
                        true -> result:err("ERR_NET_PROTO");
                        false ->
                            CompOff = al_wrap((al_wrap((CsOff + 2)) + acr_tls_crypto:u16_be_at(ChMsg, CsOff))),
                            case (al_wrap((CompOff + 1)) > Clen) of
                                true -> result:err("ERR_NET_PROTO");
                                false ->
                                    ExtOff = al_wrap((al_wrap((CompOff + 1)) + al_at(ChMsg, CompOff))),
                                    case (ExtOff > Clen) of
                                        true -> result:err("ERR_NET_PROTO");
                                        false ->
                                            Exts = parse_exts_exact(ChMsg, ExtOff),
                                            case ((Exts =:= nil orelse Exts =:= []) orelse (not maps:is_key(51, Exts))) of
                                                true -> result:err("ERR_NET_PROTO");
                                                false ->
                                                    Ks = maps:get(51, Exts, nil),
                                                    case (al_len(Ks) < 6) of
                                                        true -> result:err("ERR_NET_PROTO");
                                                        false ->
                                                            Grp = acr_tls_crypto:u16_be_at(Ks, 2),
                                                            Klen = acr_tls_crypto:u16_be_at(Ks, 4),
                                                            case ((Klen =< 0) orelse (al_wrap((6 + Klen)) > al_len(Ks))) of
                                                                true -> result:err("ERR_NET_PROTO");
                                                                false -> result:ok(al_vec([ChMsg, Grp, al_sub(Ks, 6, al_wrap((6 + Klen)))]))
                                                            end
                                                    end
                                            end
                                    end
                            end
                    end
            end
    end.

%% Build a complete RFC 8446 + X25519MLKEM768 server flight (ServerHello rec || Encrypted EE+Cert+CV+Fin rec)
%% answering a ClientHello record, returning (flight-wire . (s-ap-sec . c-ap-sec)) for self-tests and peer tests.
% -spec sansio_build_server_flight(string(), integer(), string(), list(string()), string(), string()) -> result:result({string(), {string(), string()}}, string()).
sansio_build_server_flight(ChRec, Cipher, Alpn, CertDers, Ed25519Seed32, SrvSeed32) ->
    case ((not (al_len(Ed25519Seed32) =:= 32)) orelse
        (not (al_len(SrvSeed32) =:= 32)) orelse
        (CertDers =:= nil orelse CertDers =:= [])) of
        true -> result:err("ERR_ARG");
        false ->
            case extract_ch_first_kex(ChRec) of
                _ -> result:err(e);
                _ -> ChMsg = al_at(parsed, 0),
                Grp = al_at(parsed, 1),
                CShare = al_at(parsed, 2),
                ShRand = acr_tls_crypto:hkdf_expand_label_h(32, SrvSeed32, "srv sh rand", "", 32),
                SxSk = acr_tls_crypto:hkdf_expand_label_h(32, SrvSeed32, "srv x25519 sk", "", 32),
                MlM = acr_tls_crypto:hkdf_expand_label_h(32, SrvSeed32, "srv mlkem m", "", 32),
                KexR = case (Grp =:= grp_x25519_mlkem768()) of
                    true ->
                        case crypto_mlkem:x25519_mlkem768_server_encaps(CShare, MlM, SxSk) of
                            _ -> result:err(e);
                            _ -> result:ok(al_cons(crypto_mlkem:kemenc_ct(enc), crypto_mlkem:kemenc_ss(enc)));
                            _ -> nil
                        end;
                    false ->
                        case crypto:x25519_base(SxSk) of
                            _ -> result:err(e);
                            _ -> case crypto:x25519(SxSk, CShare) of
                                _ -> result:err(e);
                                _ -> result:ok(al_cons(spub, sh));
                                _ -> nil
                            end;
                            _ -> nil
                        end
                end,
                case KexR of
                    _ -> result:err("ERR_STATE");
                    _ -> SShare = al_car(kpr),
                    Shared = al_cdr(kpr),
                    ShMsg = build_server_hello_msg(ShRand, Cipher, Grp, SShare),
                    Hl = acr_tls_crypto:tls_cipher_hash_len(Cipher),
                    Z = acr_tls_crypto:zero_bytes(Hl),
                    EmptyH = acr_tls_crypto:tls_hash(Hl, ""),
                    Early = acr_tls_crypto:hkdf_extract_h(Hl, Z, Z),
                    DEarly = acr_tls_crypto:hkdf_expand_label_h(Hl, Early, "derived", EmptyH, Hl),
                    HsSec = acr_tls_crypto:hkdf_extract_h(Hl, DEarly, Shared),
                    TrSh = (ChMsg ++ ShMsg),
                    ThSh = acr_tls_crypto:tls_hash(Hl, TrSh),
                    SHs = acr_tls_crypto:hkdf_expand_label_h(Hl, HsSec, "s hs traffic", ThSh, Hl),
                    Master = acr_tls_crypto:hkdf_extract_h(
                        Hl,
                        acr_tls_crypto:hkdf_expand_label_h(Hl, HsSec, "derived", EmptyH, Hl),
                        Z
                    ),
                    EeExts = build_alpn_ext(Alpn),
                    EeMsg = hs_msg(8, (acr_tls_crypto:bytes_u16_be(al_len(EeExts)) ++ EeExts)),
                    CertMsg = build_cert_msg(CertDers),
                    TrCert = (TrSh ++ (EeMsg ++ CertMsg)),
                    ThCert = acr_tls_crypto:tls_hash(Hl, TrCert),
                    CvInput = ("                                                                " ++ ("TLS 1.3, server CertificateVerify" ++ (bytes_byte(0) ++ ThCert))),
                    case crypto:ed25519_sign(Ed25519Seed32, CvInput) of
                        _ -> result:err("ERR_STATE");
                        _ -> CvMsg = hs_msg(
                            15,
                            (acr_tls_crypto:bytes_u16_be(2055) ++ (acr_tls_crypto:bytes_u16_be(al_len('cv-sig')) ++ 'cv-sig'))
                        ),
                        TrCv = (TrCert ++ CvMsg),
                        ThCv = acr_tls_crypto:tls_hash(Hl, TrCv),
                        Sfk = acr_tls_crypto:hkdf_expand_label_h(Hl, SHs, "finished", "", Hl),
                        SfinMsg = hs_msg(20, acr_tls_crypto:tls_hmac(Hl, Sfk, ThCv)),
                        ThSf = acr_tls_crypto:tls_hash(Hl, (TrCv ++ SfinMsg)),
                        SAp = acr_tls_crypto:hkdf_expand_label_h(Hl, Master, "s ap traffic", ThSf, Hl),
                        CAp = acr_tls_crypto:hkdf_expand_label_h(Hl, Master, "c ap traffic", ThSf, Hl),
                        Inner = (EeMsg ++ (CertMsg ++ (CvMsg ++ (SfinMsg ++ bytes_byte(22))))),
                        SkeySl = acr_tls_pqc:tls_slot_from_key(acr_tls_crypto:tls_traffic_key(Cipher, SHs)),
                        Siv = acr_tls_crypto:tls_traffic_iv(Cipher, SHs),
                        Aad = (bytes_byte(23) ++ (bytes_byte(3) ++ (bytes_byte(3) ++ acr_tls_crypto:bytes_u16_be(al_wrap((al_len(Inner) + 16)))))),
                        case ((SkeySl =< 0) orelse (not (al_len(Siv) =:= 12))) of
                            true ->
                                case (SkeySl > 0) of
                                    true -> secret_slot_wipe_bang(SkeySl);
                                    false -> nil
                                end,
                                result:err("ERR_STATE");
                            false ->
                                Ct = acr_tls_pqc:tls_slot_seal(Cipher, SkeySl, sansio_tls_nonce(Siv, 0), Aad, Inner),
                                _W = secret_slot_wipe_bang(SkeySl),
                                case (not (al_len(Ct) =:= al_wrap((al_len(Inner) + 16)))) of
                                    true -> result:err("ERR_STATE");
                                    false -> result:ok([(sansio_build_record(22, 3, ShMsg) ++ (Aad ++ Ct)) | al_cons(SAp, CAp)])
                                end
                        end;
                        _ -> nil
                    end;
                    _ -> nil
                end;
                _ -> nil
            end
    end.

%% Build the deterministic RFC 8446 + X25519MLKEM768 boot self-test fixture matching
%% os_net_tls_native/tls-sans-io-port-self-test-p (sni="selftest.lan", alpn="http/1.1", seed32).
%% Returns (self-test-pin32 . self-test-flight-wire).
% -spec sansio_self_test_fixture() -> {string(), string()}.
sansio_self_test_fixture() ->
    SrvEdSeed = ("SelftestEd25519K" ++ "eySeed0123456789"),
    SrvKexSeed = ("SelftestKexSeed!" ++ "9876543210fedcba"),
    CliSeed32 = ("0123456789abcdef" ++ "fedcba9876543210"),
    EdPub = case crypto:ed25519_public_key(SrvEdSeed) of
        _ -> p;
        _ -> "";
        _ -> nil
    end,
    Spec = x509:make_certbuildspec(
        1,
        [al_cons("CN", "selftest.lan")],
        [al_cons("CN", "selftest.lan")],
        1700000000,
        1700000500,
        nil,
        nil,
        0,
        x509_ext:ku_digital_signature(),
        [x509_ext:oid_eku_server_auth()],
        ["selftest.lan"],
        nil,
        nil,
        nil,
        nil,
        nil,
        nil,
        nil
    ),
    CertDer = case x509:x509_build_self_signed(Spec, x509:prived25519(SrvEdSeed, EdPub)) of
        _ -> d;
        _ -> "";
        _ -> nil
    end,
    Pin32 = case sansio_x509_pubkey_pin(x509_ext:pked25519(EdPub)) of
        _ -> p;
        _ -> "";
        _ -> nil
    end,
    Cfg = make_sansiocfg(3, 1, "selftest.lan", "http/1.1", nil, [Pin32], 100),
    case sansio_init_ch(Cfg, CliSeed32, 4096) of
        _ -> al_cons("", "");
        _ -> _W = sansio_scrub_ctx_bang(al_car('init-pr')),
        case sansio_build_server_flight(
    al_cdr('init-pr'),
    sansio_cs_aes128_gcm(),
    "http/1.1",
    [CertDer],
    SrvEdSeed,
    SrvKexSeed
) of
            _ -> al_cons("", "");
            _ -> al_cons(Pin32, al_car(tup));
            _ -> nil
        end;
        _ -> nil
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

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_int(X) when is_integer(X) -> X;
al_int(X) when is_float(X) -> trunc(X);
al_int(S) when is_list(S) ->
    case string:to_integer(string:trim(S, leading)) of
        {N, _} when is_integer(N) -> N;
        _ -> 0
    end.

al_f64(X) when is_float(X) -> X;
al_f64(X) when is_integer(X) ->
    try float(X)
    catch
        error:badarg -> case X < 0 of true -> al_neg_inf; false -> al_inf end;
        error:badarith -> case X < 0 of true -> al_neg_inf; false -> al_inf end
    end;
al_f64(S) when is_list(S) ->
    case string:to_float(S) of
        {F, _} when is_float(F) -> F;
        _ -> al_f64(al_int(S))
    end.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

