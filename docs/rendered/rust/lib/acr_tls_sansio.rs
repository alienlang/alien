// [Alien pure view (rust) | 16 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

pub mod acr_tls_sansio {
    // export: acr-tls-sansio-port-v2, acr-tls-sansio-port-v2-mtls, acr-tls-sansio-port-v2-with-fixture, acr-tls-sansio-port-v2-with-fixture-mtls, acr-tls-sansio-make-client-cred, acr-tls-sansio-self-test-p, acr-tls-sansio-pubkey-pin, acr-tls-sansio-build-server-flight

    use result as res;

    use os_net_abi as abi;

    use os_net_tls_native as tls;

    use acr_tls_sansio_core as core;

    use x509_ext as xext;

    /// Minimum of two fixnums.
    // local
    fn min2(a: i64, b: i64) -> i64 {
        if (a < b) {
            a
        } else {
            b
        }
    }

    /// Project TlsSansIoConfig into core SansIoCfg.
    // local
    fn to_core_cfg(cfg: tls::Tlssansioconfig) -> core::Sansiocfg {
        core::make_sansiocfg(
            tls::tlssansioconfig_tls_mode(cfg),
            tls::tlssansioconfig_kex_policy(cfg),
            tls::tlssansioconfig_sni(cfg),
            tls::tlssansioconfig_alpn(cfg),
            tls::tlssansioconfig_ca_ders(cfg),
            tls::tlssansioconfig_pins(cfg),
            tls::tlssansioconfig_tx_record_limit(cfg)
        )
    }

    /// Project TlsCryptoCtx into core SansIoCoreCtx.
    // local
    fn to_core_ctx(ctx: tls::Tlscryptoctx) -> core::Sansiocorectx {
        core::make_sansiocorectx(
            tls::tlscryptoctx_ctx_id(ctx),
            tls::tlscryptoctx_epoch(ctx),
            tls::tlscryptoctx_tx_seq(ctx),
            tls::tlscryptoctx_rx_seq(ctx),
            tls::tlscryptoctx_aead_limit(ctx),
            tls::tlscryptoctx_cipher_suite_id(ctx),
            tls::tlscryptoctx_wiped(ctx),
            tls::tlscryptoctx_slot_handle(ctx),
            tls::tlscryptoctx_hs_state(ctx),
            tls::tlscryptoctx_hs_frag_pieces(ctx),
            tls::tlscryptoctx_hs_frag_len(ctx)
        )
    }

    /// Project core SansIoCoreCtx back into TlsCryptoCtx.
    // local
    fn from_core_ctx(c: core::Sansiocorectx) -> tls::Tlscryptoctx {
        tls::make_tlscryptoctx(
            core::sansiocorectx_ctx_id(c),
            core::sansiocorectx_epoch(c),
            core::sansiocorectx_tx_seq(c),
            core::sansiocorectx_rx_seq(c),
            core::sansiocorectx_aead_limit(c),
            core::sansiocorectx_suite_id(c),
            core::sansiocorectx_wiped(c),
            core::sansiocorectx_slot_handle(c),
            core::sansiocorectx_hs_state(c),
            core::sansiocorectx_hs_frag_pieces(c),
            core::sansiocorectx_hs_frag_len(c)
        )
    }

    /// Project core SansIoPeerInfo into os_net_tls_native TlsPeerFacts.
    // local
    fn from_core_peer(p: core::Sansiopeerinfo) -> tls::Tlspeerfacts {
        tls::make_tlspeerfacts(
            13,
            core::sansiopeerinfo_leaf_pubkey(p),
            core::sansiopeerinfo_cert_verify_pubkey(p),
            core::sansiopeerinfo_san_dns(p),
            core::sansiopeerinfo_san_ip(p),
            core::sansiopeerinfo_san_ok(p),
            core::sansiopeerinfo_chain_ok(p),
            core::sansiopeerinfo_pin_ok(p),
            core::sansiopeerinfo_kex_hybrid(p),
            core::sansiopeerinfo_alpn(p),
            None,
            core::sansiopeerinfo_not_before_ms(p),
            core::sansiopeerinfo_not_after_ms(p),
            core::sansiopeerinfo_cert_count(p),
            core::sansiopeerinfo_cert_chain_bytes(p),
            None,
            0,
            core::sansiopeerinfo_aead_limit(p),
            core::sansiopeerinfo_cert_bounds(p)
        )
    }

    /// Map core SansIoAppEv into os_net_tls_native TlsAppEvent.
    // local
    fn from_core_ev(ev: core::Sansioappev) -> tls::Tlsappevent {
        let __xar_m = ev;
        if false {
            tls::tlsappnone()
        } else if false {
            tls::tlsappplaintext(d.len())
        } else if false {
            tls::tlsappauthclosenotify()
        } else if false {
            tls::tlsapppeerkeyupdate(req)
        } else if false {
            tls::tlsappfatalalert(desc)
        } else {
            None
        }
    }

    /// Effective non-negative output capacity bounded by both out-cap and out-span.cap.
    // local
    fn eff_out_cap(out_sp: tls::Tlsbytespan, out_cap: i64) -> i64 {
        let c = min2(out_cap, tls::tlsbytespan_cap(out_sp));
        if (c > 0) {
            c
        } else {
            0
        }
    }

    /// Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome.
    // local
    fn map_step_outcome(step: core::Sansiostep, orig_ctx: tls::Tlscryptoctx, consumed: i64, ok_status: i64, out_sp: tls::Tlsbytespan) -> tls::Tlsportoutcome {
        let __xar_m = step;
        if false {
            tls::tlsretryable(orig_ctx, code)
        } else if false {
            let _w = core::sansio_wipe_ctx_slots_bang(to_core_ctx(orig_ctx));
            let sh = tls::tlscryptoctx_slot_handle(orig_ctx);
            let confirmed = ((sh <= 0) || (!al_truthy(&(secret_slot_live_p(sh)))));
            tls::tlsfatal(tls::make_tlswipedproof(cid, confirmed), tls::tls_span_scrub(out_sp), code)
        } else if false {
            let w = cfin.len();
            let sp1 = (if (w > 0) { tls::tls_span_write(out_sp, cfin, w) } else { tls::tls_span_scrub(out_sp) });
            tls::tlsprogress(
                tls::make_tlsprogressres(
                    from_core_ctx(ctx_rdy),
                    tls::tls_feed_handshake_done(),
                    consumed,
                    w,
                    sp1,
                    res::some(from_core_peer(peer)),
                    tls::tlsappnone()
                )
            )
        } else if false {
            let w = out_bytes.len();
            let sp1 = (if (w > 0) { tls::tls_span_write(out_sp, out_bytes, w) } else { tls::tls_span_scrub(out_sp) });
            let st1 = {
                let __xar_m_2 = ev;
                if false {
                    tls::tls_feed_auth_eof()
                } else {
                    ok_status
                }
            };
            tls::tlsprogress(tls::make_tlsprogressres(from_core_ctx(ctx1), st1, consumed, w, sp1, res::none(), from_core_ev(ev)))
        } else {
            None
        }
    }

    /// Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2.
    pub fn acr_tls_sansio_make_client_cred(cert_der: String, ed25519_seed32: String) -> core::Sansioclientcred {
        core::make_sansioclientcred(cert_der, ed25519_seed32)
    }

    /// Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred.
    pub fn acr_tls_sansio_port_v2_with_fixture_mtls(hs_rec: String, pin: String, cred: Option<core::Sansioclientcred>) -> tls::Tlssansioportv2 {
        let init_fn = (|cfg: tls::Tlssansioconfig, seed32: String, out_sp: tls::Tlsbytespan, out_cap: i64| -> res::Result<tls::Tlsinitres, String> {
            let cap = eff_out_cap(out_sp, out_cap);
            let __xar_m = core::sansio_init_ch(to_core_cfg(cfg), seed32, cap);
            if false {
                res::err(e)
            } else if false {
                let c0 = head(pr);
                let ch_rec = tail(pr);
                let w = ch_rec.len();
                res::ok(tls::make_tlsinitres(from_core_ctx(c0), tls::tls_span_write(out_sp, ch_rec, w), w))
            } else {
                None
            }
        });
        let hs_fn = (|ctx: tls::Tlscryptoctx, cfg: tls::Tlssansioconfig, rec: String, iv: abi::Nettimeinterval, out_sp: tls::Tlsbytespan, out_cap: i64| -> tls::Tlsportoutcome {
            let cap = eff_out_cap(out_sp, out_cap);
            map_step_outcome(core::sansio_on_hs_record_mtls(
                to_core_ctx(ctx),
                to_core_cfg(cfg),
                cred,
                rec,
                abi::nettimeinterval_quality(iv),
                abi::nettimeinterval_lo_ms(iv),
                abi::nettimeinterval_hi_ms(iv),
                cap
            ), ctx, rec.len(), tls::tls_feed_ok(), out_sp)
        });
        let open_fn = (|ctx: tls::Tlscryptoctx, rec: String, out_sp: tls::Tlsbytespan, out_cap: i64| -> tls::Tlsportoutcome {
            let cap = eff_out_cap(out_sp, out_cap);
            map_step_outcome(core::sansio_open_app(to_core_ctx(ctx), rec, cap), ctx, rec.len(), tls::tls_feed_ok(), out_sp)
        });
        let seal_app_fn = (|ctx: tls::Tlscryptoctx, pt: String, out_sp: tls::Tlsbytespan, out_cap: i64| -> tls::Tlsportoutcome {
            let cap = eff_out_cap(out_sp, out_cap);
            map_step_outcome(core::sansio_seal_app(to_core_ctx(ctx), pt, cap), ctx, pt.len(), tls::tls_write_ok(), out_sp)
        });
        let seal_ku_fn = (|ctx: tls::Tlscryptoctx, req: bool, out_sp: tls::Tlsbytespan, out_cap: i64| -> tls::Tlsportoutcome {
            let cap = eff_out_cap(out_sp, out_cap);
            map_step_outcome(core::sansio_seal_key_update(to_core_ctx(ctx), req, cap), ctx, 0, tls::tls_write_ok(), out_sp)
        });
        let seal_cn_fn = (|ctx: tls::Tlscryptoctx, out_sp: tls::Tlsbytespan, out_cap: i64| -> tls::Tlsportoutcome {
            let cap = eff_out_cap(out_sp, out_cap);
            map_step_outcome(core::sansio_seal_close_notify(to_core_ctx(ctx), cap), ctx, 0, tls::tls_write_ok(), out_sp)
        });
        let scrub_fn = (|ctx: tls::Tlscryptoctx| -> (tls::Tlscryptoctx, tls::Tlswipedproof) {
            let cw = from_core_ctx(core::sansio_scrub_ctx_bang(to_core_ctx(ctx)));
            cons(cw, tls::make_tlswipedproof(tls::tlscryptoctx_ctx_id(ctx), true))
        });
        tls::make_tlssansioportv2(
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
    }

    /// Construct a live affine TlsSansIoPortV2 provider backed by explicit self-test flight & pin fixtures.
    pub fn acr_tls_sansio_port_v2_with_fixture(hs_rec: String, pin: String) -> tls::Tlssansioportv2 {
        acr_tls_sansio_port_v2_with_fixture_mtls(hs_rec, pin, None)
    }

    /// Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth.
    pub fn acr_tls_sansio_port_v2_mtls(cred: Option<core::Sansioclientcred>) -> tls::Tlssansioportv2 {
        let fx = core::sansio_self_test_fixture();
        acr_tls_sansio_port_v2_with_fixture_mtls(tail(fx), head(fx), cred)
    }

    /// Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
    /// deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
    pub fn acr_tls_sansio_port_v2() -> tls::Tlssansioportv2 {
        acr_tls_sansio_port_v2_mtls(None)
    }

    /// Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2.
    pub fn acr_tls_sansio_self_test_p() -> bool {
        tls::tls_sans_io_port_self_test_p(acr_tls_sansio_port_v2())
    }

    /// Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey.
    pub fn acr_tls_sansio_pubkey_pin(pub_: xext::X509publickey) -> res::Result<String, String> {
        core::sansio_x509_pubkey_pin(pub_)
    }

    /// Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec.
    pub fn acr_tls_sansio_build_server_flight(ch_rec: String, cipher: i64, alpn: String, cert_ders: Vec<String>, ed25519_seed32: String, srv_seed32: String) -> res::Result<(String, (String, String)), String> {
        core::sansio_build_server_flight(ch_rec, cipher, alpn, cert_ders, ed25519_seed32, srv_seed32)
    }

}

