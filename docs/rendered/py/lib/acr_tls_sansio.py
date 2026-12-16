# [Alien pure view (python) | 16 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))

# module acr_tls_sansio

# export: acr-tls-sansio-port-v2, acr-tls-sansio-port-v2-mtls, acr-tls-sansio-port-v2-with-fixture, acr-tls-sansio-port-v2-with-fixture-mtls, acr-tls-sansio-make-client-cred, acr-tls-sansio-self-test-p, acr-tls-sansio-pubkey-pin, acr-tls-sansio-build-server-flight

import result as res

import os_net_abi as abi

import os_net_tls_native as tls

import acr_tls_sansio_core as core

import x509_ext as xext

# Minimum of two fixnums.
# local
def acr_tls_sansio__min2(a: int, b: int) -> int:
    if (a < b):
        return a
    else:
        return b

# Project TlsSansIoConfig into core SansIoCfg.
# local
def acr_tls_sansio__to_core_cfg(cfg: tls.Tlssansioconfig) -> core.Sansiocfg:
    return core.make_sansiocfg(
        tls.tlssansioconfig_tls_mode(cfg),
        tls.tlssansioconfig_kex_policy(cfg),
        tls.tlssansioconfig_sni(cfg),
        tls.tlssansioconfig_alpn(cfg),
        tls.tlssansioconfig_ca_ders(cfg),
        tls.tlssansioconfig_pins(cfg),
        tls.tlssansioconfig_tx_record_limit(cfg)
    )

# Project TlsCryptoCtx into core SansIoCoreCtx.
# local
def acr_tls_sansio__to_core_ctx(ctx: tls.Tlscryptoctx) -> core.Sansiocorectx:
    return core.make_sansiocorectx(
        tls.tlscryptoctx_ctx_id(ctx),
        tls.tlscryptoctx_epoch(ctx),
        tls.tlscryptoctx_tx_seq(ctx),
        tls.tlscryptoctx_rx_seq(ctx),
        tls.tlscryptoctx_aead_limit(ctx),
        tls.tlscryptoctx_cipher_suite_id(ctx),
        tls.tlscryptoctx_wiped(ctx),
        tls.tlscryptoctx_slot_handle(ctx),
        tls.tlscryptoctx_hs_state(ctx),
        tls.tlscryptoctx_hs_frag_pieces(ctx),
        tls.tlscryptoctx_hs_frag_len(ctx)
    )

# Project core SansIoCoreCtx back into TlsCryptoCtx.
# local
def acr_tls_sansio__from_core_ctx(c: core.Sansiocorectx) -> tls.Tlscryptoctx:
    return tls.make_tlscryptoctx(
        core.sansiocorectx_ctx_id(c),
        core.sansiocorectx_epoch(c),
        core.sansiocorectx_tx_seq(c),
        core.sansiocorectx_rx_seq(c),
        core.sansiocorectx_aead_limit(c),
        core.sansiocorectx_suite_id(c),
        core.sansiocorectx_wiped(c),
        core.sansiocorectx_slot_handle(c),
        core.sansiocorectx_hs_state(c),
        core.sansiocorectx_hs_frag_pieces(c),
        core.sansiocorectx_hs_frag_len(c)
    )

# Project core SansIoPeerInfo into os_net_tls_native TlsPeerFacts.
# local
def acr_tls_sansio__from_core_peer(p: core.Sansiopeerinfo) -> tls.Tlspeerfacts:
    return tls.make_tlspeerfacts(
        13,
        core.sansiopeerinfo_leaf_pubkey(p),
        core.sansiopeerinfo_cert_verify_pubkey(p),
        core.sansiopeerinfo_san_dns(p),
        core.sansiopeerinfo_san_ip(p),
        core.sansiopeerinfo_san_ok(p),
        core.sansiopeerinfo_chain_ok(p),
        core.sansiopeerinfo_pin_ok(p),
        core.sansiopeerinfo_kex_hybrid(p),
        core.sansiopeerinfo_alpn(p),
        None,
        core.sansiopeerinfo_not_before_ms(p),
        core.sansiopeerinfo_not_after_ms(p),
        core.sansiopeerinfo_cert_count(p),
        core.sansiopeerinfo_cert_chain_bytes(p),
        None,
        0,
        core.sansiopeerinfo_aead_limit(p),
        core.sansiopeerinfo_cert_bounds(p)
    )

# Map core SansIoAppEv into os_net_tls_native TlsAppEvent.
# local
def acr_tls_sansio__from_core_ev(ev: core.Sansioappev) -> tls.Tlsappevent:
    __xar_m = ev
    if False:
        return tls.tlsappnone()
    elif False:
        return tls.tlsappplaintext(al_len(d))
    elif False:
        return tls.tlsappauthclosenotify()
    elif False:
        return tls.tlsapppeerkeyupdate(req)
    elif False:
        return tls.tlsappfatalalert(desc)
    else:
        return None

# Effective non-negative output capacity bounded by both out-cap and out-span.cap.
# local
def acr_tls_sansio__eff_out_cap(out_sp: tls.Tlsbytespan, out_cap: int) -> int:
    c = acr_tls_sansio__min2(out_cap, tls.tlsbytespan_cap(out_sp))
    if (c > 0):
        return c
    else:
        return 0

# Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome.
# local
def acr_tls_sansio__map_step_outcome(step: core.Sansiostep, orig_ctx: tls.Tlscryptoctx, consumed: int, ok_status: int, out_sp: tls.Tlsbytespan) -> tls.Tlsportoutcome:
    __xar_m = step
    if False:
        return tls.tlsretryable(orig_ctx, code)
    elif False:
        _w = core.sansio_wipe_ctx_slots_bang(acr_tls_sansio__to_core_ctx(orig_ctx))
        sh = tls.tlscryptoctx_slot_handle(orig_ctx)
        confirmed = (al_bool((sh <= 0)) or al_bool((not al_truthy(secret_slot_live_p(sh)))))
        return tls.tlsfatal(tls.make_tlswipedproof(cid, confirmed), tls.tls_span_scrub(out_sp), code)
    elif False:
        w = al_len(cfin)
        sp1 = (tls.tls_span_write(out_sp, cfin, w) if (w > 0) else tls.tls_span_scrub(out_sp))
        return tls.tlsprogress(
            tls.make_tlsprogressres(
                acr_tls_sansio__from_core_ctx(ctx_rdy),
                tls.tls_feed_handshake_done(),
                consumed,
                w,
                sp1,
                res.some(acr_tls_sansio__from_core_peer(peer)),
                tls.tlsappnone()
            )
        )
    elif False:
        w = al_len(out_bytes)
        sp1 = (tls.tls_span_write(out_sp, out_bytes, w) if (w > 0) else tls.tls_span_scrub(out_sp))
        st1 = (lambda __xar_m_2: (tls.tls_feed_auth_eof() if False else ok_status))(ev)
        return tls.tlsprogress(
            tls.make_tlsprogressres(
                acr_tls_sansio__from_core_ctx(ctx1),
                st1,
                consumed,
                w,
                sp1,
                res.none(),
                acr_tls_sansio__from_core_ev(ev)
            )
        )
    else:
        return None

# Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2.
def acr_tls_sansio__acr_tls_sansio_make_client_cred(cert_der: str, ed25519_seed32: str) -> core.Sansioclientcred:
    return core.make_sansioclientcred(cert_der, ed25519_seed32)

# Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred.
def acr_tls_sansio__acr_tls_sansio_port_v2_with_fixture_mtls(hs_rec: str, pin: str, cred: core.Sansioclientcred | None) -> tls.Tlssansioportv2:
    init_fn = (lambda cfg, seed32, out_sp, out_cap: (
        lambda cap:
            (lambda __xar_m: (
                res.err(e)
                if False
                else (
                    (
                        lambda c0:
                            (
                                lambda ch_rec:
                                    (
                                        lambda w:
                                            res.ok(tls.make_tlsinitres(acr_tls_sansio__from_core_ctx(c0), tls.tls_span_write(out_sp, ch_rec, w), w))
                                    )(al_len(ch_rec))
                            )(tail(pr))
                    )(head(pr))
                    if False
                    else None
                )
            ))(core.sansio_init_ch(acr_tls_sansio__to_core_cfg(cfg), seed32, cap))
    )(acr_tls_sansio__eff_out_cap(out_sp, out_cap)))
    hs_fn = (lambda ctx, cfg, rec, iv, out_sp, out_cap: (
        lambda cap:
            acr_tls_sansio__map_step_outcome(core.sansio_on_hs_record_mtls(
                acr_tls_sansio__to_core_ctx(ctx),
                acr_tls_sansio__to_core_cfg(cfg),
                cred,
                rec,
                abi.nettimeinterval_quality(iv),
                abi.nettimeinterval_lo_ms(iv),
                abi.nettimeinterval_hi_ms(iv),
                cap
            ), ctx, al_len(rec), tls.tls_feed_ok(), out_sp)
    )(acr_tls_sansio__eff_out_cap(out_sp, out_cap)))
    open_fn = (lambda ctx, rec, out_sp, out_cap: (
        lambda cap:
            acr_tls_sansio__map_step_outcome(core.sansio_open_app(acr_tls_sansio__to_core_ctx(ctx), rec, cap), ctx, al_len(rec), tls.tls_feed_ok(), out_sp)
    )(acr_tls_sansio__eff_out_cap(out_sp, out_cap)))
    seal_app_fn = (lambda ctx, pt, out_sp, out_cap: (
        lambda cap:
            acr_tls_sansio__map_step_outcome(core.sansio_seal_app(acr_tls_sansio__to_core_ctx(ctx), pt, cap), ctx, al_len(pt), tls.tls_write_ok(), out_sp)
    )(acr_tls_sansio__eff_out_cap(out_sp, out_cap)))
    seal_ku_fn = (lambda ctx, req, out_sp, out_cap: (
        lambda cap:
            acr_tls_sansio__map_step_outcome(core.sansio_seal_key_update(acr_tls_sansio__to_core_ctx(ctx), req, cap), ctx, 0, tls.tls_write_ok(), out_sp)
    )(acr_tls_sansio__eff_out_cap(out_sp, out_cap)))
    seal_cn_fn = (lambda ctx, out_sp, out_cap: (
        lambda cap:
            acr_tls_sansio__map_step_outcome(core.sansio_seal_close_notify(acr_tls_sansio__to_core_ctx(ctx), cap), ctx, 0, tls.tls_write_ok(), out_sp)
    )(acr_tls_sansio__eff_out_cap(out_sp, out_cap)))
    scrub_fn = (lambda ctx: (
        lambda cw:
            cons(cw, tls.make_tlswipedproof(tls.tlscryptoctx_ctx_id(ctx), True))
    )(acr_tls_sansio__from_core_ctx(core.sansio_scrub_ctx_bang(acr_tls_sansio__to_core_ctx(ctx)))))
    return tls.make_tlssansioportv2(
        init_fn,
        hs_fn,
        open_fn,
        seal_app_fn,
        seal_ku_fn,
        seal_cn_fn,
        scrub_fn,
        "acr_tls_sansio_v1",
        hs_rec,
        pin
    )

# Construct a live affine TlsSansIoPortV2 provider backed by explicit self-test flight & pin fixtures.
def acr_tls_sansio__acr_tls_sansio_port_v2_with_fixture(hs_rec: str, pin: str) -> tls.Tlssansioportv2:
    return acr_tls_sansio__acr_tls_sansio_port_v2_with_fixture_mtls(hs_rec, pin, None)

# Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth.
def acr_tls_sansio__acr_tls_sansio_port_v2_mtls(cred: core.Sansioclientcred | None) -> tls.Tlssansioportv2:
    fx = core.sansio_self_test_fixture()
    return acr_tls_sansio__acr_tls_sansio_port_v2_with_fixture_mtls(tail(fx), head(fx), cred)

# Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
# deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
def acr_tls_sansio__acr_tls_sansio_port_v2() -> tls.Tlssansioportv2:
    return acr_tls_sansio__acr_tls_sansio_port_v2_mtls(None)

# Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2.
def acr_tls_sansio__acr_tls_sansio_self_test_p() -> bool:
    return tls.tls_sans_io_port_self_test_p(acr_tls_sansio__acr_tls_sansio_port_v2())

# Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey.
def acr_tls_sansio__acr_tls_sansio_pubkey_pin(pub: xext.X509publickey) -> res.Result[str, str]:
    return core.sansio_x509_pubkey_pin(pub)

# Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec.
def acr_tls_sansio__acr_tls_sansio_build_server_flight(ch_rec: str, cipher: int, alpn: str, cert_ders: list[str], ed25519_seed32: str, srv_seed32: str) -> res.Result[tuple[str, tuple[str, str]], str]:
    return core.sansio_build_server_flight(ch_rec, cipher, alpn, cert_ders, ed25519_seed32, srv_seed32)

