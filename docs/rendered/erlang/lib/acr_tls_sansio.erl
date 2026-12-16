% [Alien pure view (erlang) | 16 fns, 0 structs | 0 effectful]
-module(acr_tls_sansio).
-export([acr_tls_sansio_make_client_cred/2, acr_tls_sansio_port_v2_with_fixture_mtls/3, acr_tls_sansio_port_v2_with_fixture/2, acr_tls_sansio_port_v2_mtls/1, acr_tls_sansio_port_v2/0, acr_tls_sansio_self_test_p/0, acr_tls_sansio_pubkey_pin/1, acr_tls_sansio_build_server_flight/6]).

% module acr_tls_sansio

%% Minimum of two fixnums.
% local
% -spec min2(integer(), integer()) -> integer().
min2(A, B) ->
    case (A < B) of
        true -> A;
        false -> B
    end.

%% Project TlsSansIoConfig into core SansIoCfg.
% local
% -spec to_core_cfg(os_net_tls_native:tlssansioconfig()) -> acr_tls_sansio_core:sansiocfg().
to_core_cfg(Cfg) ->
    acr_tls_sansio_core:make_sansiocfg(
        os_net_tls_native:tlssansioconfig_tls_mode(Cfg),
        os_net_tls_native:tlssansioconfig_kex_policy(Cfg),
        os_net_tls_native:tlssansioconfig_sni(Cfg),
        os_net_tls_native:tlssansioconfig_alpn(Cfg),
        os_net_tls_native:tlssansioconfig_ca_ders(Cfg),
        os_net_tls_native:tlssansioconfig_pins(Cfg),
        os_net_tls_native:tlssansioconfig_tx_record_limit(Cfg)
    ).

%% Project TlsCryptoCtx into core SansIoCoreCtx.
% local
% -spec to_core_ctx(os_net_tls_native:tlscryptoctx()) -> acr_tls_sansio_core:sansiocorectx().
to_core_ctx(Ctx) ->
    acr_tls_sansio_core:make_sansiocorectx(
        os_net_tls_native:tlscryptoctx_ctx_id(Ctx),
        os_net_tls_native:tlscryptoctx_epoch(Ctx),
        os_net_tls_native:tlscryptoctx_tx_seq(Ctx),
        os_net_tls_native:tlscryptoctx_rx_seq(Ctx),
        os_net_tls_native:tlscryptoctx_aead_limit(Ctx),
        os_net_tls_native:tlscryptoctx_cipher_suite_id(Ctx),
        os_net_tls_native:tlscryptoctx_wiped(Ctx),
        os_net_tls_native:tlscryptoctx_slot_handle(Ctx),
        os_net_tls_native:tlscryptoctx_hs_state(Ctx),
        os_net_tls_native:tlscryptoctx_hs_frag_pieces(Ctx),
        os_net_tls_native:tlscryptoctx_hs_frag_len(Ctx)
    ).

%% Project core SansIoCoreCtx back into TlsCryptoCtx.
% local
% -spec from_core_ctx(acr_tls_sansio_core:sansiocorectx()) -> os_net_tls_native:tlscryptoctx().
from_core_ctx(C) ->
    os_net_tls_native:make_tlscryptoctx(
        acr_tls_sansio_core:sansiocorectx_ctx_id(C),
        acr_tls_sansio_core:sansiocorectx_epoch(C),
        acr_tls_sansio_core:sansiocorectx_tx_seq(C),
        acr_tls_sansio_core:sansiocorectx_rx_seq(C),
        acr_tls_sansio_core:sansiocorectx_aead_limit(C),
        acr_tls_sansio_core:sansiocorectx_suite_id(C),
        acr_tls_sansio_core:sansiocorectx_wiped(C),
        acr_tls_sansio_core:sansiocorectx_slot_handle(C),
        acr_tls_sansio_core:sansiocorectx_hs_state(C),
        acr_tls_sansio_core:sansiocorectx_hs_frag_pieces(C),
        acr_tls_sansio_core:sansiocorectx_hs_frag_len(C)
    ).

%% Project core SansIoPeerInfo into os_net_tls_native TlsPeerFacts.
% local
% -spec from_core_peer(acr_tls_sansio_core:sansiopeerinfo()) -> os_net_tls_native:tlspeerfacts().
from_core_peer(P) ->
    os_net_tls_native:make_tlspeerfacts(
        13,
        acr_tls_sansio_core:sansiopeerinfo_leaf_pubkey(P),
        acr_tls_sansio_core:sansiopeerinfo_cert_verify_pubkey(P),
        acr_tls_sansio_core:sansiopeerinfo_san_dns(P),
        acr_tls_sansio_core:sansiopeerinfo_san_ip(P),
        acr_tls_sansio_core:sansiopeerinfo_san_ok(P),
        acr_tls_sansio_core:sansiopeerinfo_chain_ok(P),
        acr_tls_sansio_core:sansiopeerinfo_pin_ok(P),
        acr_tls_sansio_core:sansiopeerinfo_kex_hybrid(P),
        acr_tls_sansio_core:sansiopeerinfo_alpn(P),
        nil,
        acr_tls_sansio_core:sansiopeerinfo_not_before_ms(P),
        acr_tls_sansio_core:sansiopeerinfo_not_after_ms(P),
        acr_tls_sansio_core:sansiopeerinfo_cert_count(P),
        acr_tls_sansio_core:sansiopeerinfo_cert_chain_bytes(P),
        nil,
        0,
        acr_tls_sansio_core:sansiopeerinfo_aead_limit(P),
        acr_tls_sansio_core:sansiopeerinfo_cert_bounds(P)
    ).

%% Map core SansIoAppEv into os_net_tls_native TlsAppEvent.
% local
% -spec from_core_ev(acr_tls_sansio_core:sansioappev()) -> os_net_tls_native:tlsappevent().
from_core_ev(Ev) ->
    case Ev of
        _ -> os_net_tls_native:tlsappnone();
        _ -> os_net_tls_native:tlsappplaintext(al_len(d));
        _ -> os_net_tls_native:tlsappauthclosenotify();
        _ -> os_net_tls_native:tlsapppeerkeyupdate(req);
        _ -> os_net_tls_native:tlsappfatalalert(desc);
        _ -> nil
    end.

%% Effective non-negative output capacity bounded by both out-cap and out-span.cap.
% local
% -spec eff_out_cap(os_net_tls_native:tlsbytespan(), integer()) -> integer().
eff_out_cap(OutSp, OutCap) ->
    C = min2(OutCap, os_net_tls_native:tlsbytespan_cap(OutSp)),
    case (C > 0) of
        true -> C;
        false -> 0
    end.

%% Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome.
% local
% -spec map_step_outcome(acr_tls_sansio_core:sansiostep(), os_net_tls_native:tlscryptoctx(), integer(), integer(), os_net_tls_native:tlsbytespan()) -> os_net_tls_native:tlsportoutcome().
map_step_outcome(Step, OrigCtx, Consumed, OkStatus, OutSp) ->
    case Step of
        _ -> os_net_tls_native:tlsretryable(OrigCtx, code);
        _ -> _W = acr_tls_sansio_core:sansio_wipe_ctx_slots_bang(to_core_ctx(OrigCtx)),
        Sh = os_net_tls_native:tlscryptoctx_slot_handle(OrigCtx),
        Confirmed = ((Sh =< 0) orelse (not al_truthy(secret_slot_live_p(Sh)))),
        os_net_tls_native:tlsfatal(
            os_net_tls_native:make_tlswipedproof(cid, Confirmed),
            os_net_tls_native:tls_span_scrub(OutSp),
            code
        );
        _ -> W = al_len(cfin),
        Sp1 = case (W > 0) of
            true -> os_net_tls_native:tls_span_write(OutSp, cfin, W);
            false -> os_net_tls_native:tls_span_scrub(OutSp)
        end,
        os_net_tls_native:tlsprogress(
            os_net_tls_native:make_tlsprogressres(
                from_core_ctx('ctx-rdy'),
                os_net_tls_native:tls_feed_handshake_done(),
                Consumed,
                W,
                Sp1,
                result:some(from_core_peer(peer)),
                os_net_tls_native:tlsappnone()
            )
        );
        _ -> W_1 = al_len('out-bytes'),
        Sp1_1 = case (W_1 > 0) of
            true -> os_net_tls_native:tls_span_write(OutSp, 'out-bytes', W_1);
            false -> os_net_tls_native:tls_span_scrub(OutSp)
        end,
        St1 = case ev of
            _ -> os_net_tls_native:tls_feed_auth_eof();
            _ -> OkStatus
        end,
        os_net_tls_native:tlsprogress(
            os_net_tls_native:make_tlsprogressres(
                from_core_ctx(ctx1),
                St1,
                Consumed,
                W_1,
                Sp1_1,
                result:none(),
                from_core_ev(ev)
            )
        );
        _ -> nil
    end.

%% Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2.
% -spec acr_tls_sansio_make_client_cred(string(), string()) -> acr_tls_sansio_core:sansioclientcred().
acr_tls_sansio_make_client_cred(CertDer, Ed25519Seed32) ->
    acr_tls_sansio_core:make_sansioclientcred(CertDer, Ed25519Seed32).

%% Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred.
% -spec acr_tls_sansio_port_v2_with_fixture_mtls(string(), string(), acr_tls_sansio_core:sansioclientcred() | nil) -> os_net_tls_native:tlssansioportv2().
acr_tls_sansio_port_v2_with_fixture_mtls(HsRec, Pin, Cred) ->
    InitFn = fun(Cfg, Seed32, OutSp, OutCap) -> Cap = eff_out_cap(OutSp, OutCap),
        case acr_tls_sansio_core:sansio_init_ch(to_core_cfg(Cfg), Seed32, Cap) of
            _ -> result:err(e);
            _ -> C0 = al_car(pr),
            ChRec = al_cdr(pr),
            W = al_len(ChRec),
            result:ok(
                os_net_tls_native:make_tlsinitres(
                    from_core_ctx(C0),
                    os_net_tls_native:tls_span_write(OutSp, ChRec, W),
                    W
                )
            );
            _ -> nil
        end end,
    HsFn = fun(Ctx, Cfg_1, Rec, Iv, OutSp_1, OutCap_1) -> Cap_1 = eff_out_cap(OutSp_1, OutCap_1),
        map_step_outcome(
            acr_tls_sansio_core:sansio_on_hs_record_mtls(
                to_core_ctx(Ctx),
                to_core_cfg(Cfg_1),
                Cred,
                Rec,
                os_net_abi:nettimeinterval_quality(Iv),
                os_net_abi:nettimeinterval_lo_ms(Iv),
                os_net_abi:nettimeinterval_hi_ms(Iv),
                Cap_1
            ),
            Ctx,
            al_len(Rec),
            os_net_tls_native:tls_feed_ok(),
            OutSp_1
        ) end,
    OpenFn = fun(Ctx_1, Rec_1, OutSp_2, OutCap_2) -> Cap_2 = eff_out_cap(OutSp_2, OutCap_2),
        map_step_outcome(
            acr_tls_sansio_core:sansio_open_app(to_core_ctx(Ctx_1), Rec_1, Cap_2),
            Ctx_1,
            al_len(Rec_1),
            os_net_tls_native:tls_feed_ok(),
            OutSp_2
        ) end,
    SealAppFn = fun(Ctx_2, Pt, OutSp_3, OutCap_3) -> Cap_3 = eff_out_cap(OutSp_3, OutCap_3),
        map_step_outcome(
            acr_tls_sansio_core:sansio_seal_app(to_core_ctx(Ctx_2), Pt, Cap_3),
            Ctx_2,
            al_len(Pt),
            os_net_tls_native:tls_write_ok(),
            OutSp_3
        ) end,
    SealKuFn = fun(Ctx_3, Req, OutSp_4, OutCap_4) -> Cap_4 = eff_out_cap(OutSp_4, OutCap_4),
        map_step_outcome(
            acr_tls_sansio_core:sansio_seal_key_update(to_core_ctx(Ctx_3), Req, Cap_4),
            Ctx_3,
            0,
            os_net_tls_native:tls_write_ok(),
            OutSp_4
        ) end,
    SealCnFn = fun(Ctx_4, OutSp_5, OutCap_5) -> Cap_5 = eff_out_cap(OutSp_5, OutCap_5),
        map_step_outcome(
            acr_tls_sansio_core:sansio_seal_close_notify(to_core_ctx(Ctx_4), Cap_5),
            Ctx_4,
            0,
            os_net_tls_native:tls_write_ok(),
            OutSp_5
        ) end,
    ScrubFn = fun(Ctx_5) -> Cw = from_core_ctx(acr_tls_sansio_core:sansio_scrub_ctx_bang(to_core_ctx(Ctx_5))),
        al_cons(Cw, os_net_tls_native:make_tlswipedproof(os_net_tls_native:tlscryptoctx_ctx_id(Ctx_5), true)) end,
    os_net_tls_native:make_tlssansioportv2(
        InitFn,
        HsFn,
        OpenFn,
        SealAppFn,
        SealKuFn,
        SealCnFn,
        ScrubFn,
        "acr_tls_sansio_v1",
        HsRec,
        Pin
    ).

%% Construct a live affine TlsSansIoPortV2 provider backed by explicit self-test flight & pin fixtures.
% -spec acr_tls_sansio_port_v2_with_fixture(string(), string()) -> os_net_tls_native:tlssansioportv2().
acr_tls_sansio_port_v2_with_fixture(HsRec, Pin) ->
    acr_tls_sansio_port_v2_with_fixture_mtls(HsRec, Pin, nil).

%% Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth.
% -spec acr_tls_sansio_port_v2_mtls(acr_tls_sansio_core:sansioclientcred() | nil) -> os_net_tls_native:tlssansioportv2().
acr_tls_sansio_port_v2_mtls(Cred) ->
    Fx = acr_tls_sansio_core:sansio_self_test_fixture(),
    acr_tls_sansio_port_v2_with_fixture_mtls(al_cdr(Fx), al_car(Fx), Cred).

%% Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
%% deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
% -spec acr_tls_sansio_port_v2() -> os_net_tls_native:tlssansioportv2().
acr_tls_sansio_port_v2() ->
    acr_tls_sansio_port_v2_mtls(nil).

%% Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2.
% -spec acr_tls_sansio_self_test_p() -> boolean().
acr_tls_sansio_self_test_p() ->
    os_net_tls_native:tls_sans_io_port_self_test_p(acr_tls_sansio_port_v2()).

%% Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey.
% -spec acr_tls_sansio_pubkey_pin(x509_ext:x509publickey()) -> result:result(string(), string()).
acr_tls_sansio_pubkey_pin(Pub) ->
    acr_tls_sansio_core:sansio_x509_pubkey_pin(Pub).

%% Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec.
% -spec acr_tls_sansio_build_server_flight(string(), integer(), string(), list(string()), string(), string()) -> result:result({string(), {string(), string()}}, string()).
acr_tls_sansio_build_server_flight(ChRec, Cipher, Alpn, CertDers, Ed25519Seed32, SrvSeed32) ->
    acr_tls_sansio_core:sansio_build_server_flight(
        ChRec,
        Cipher,
        Alpn,
        CertDers,
        Ed25519Seed32,
        SrvSeed32
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

