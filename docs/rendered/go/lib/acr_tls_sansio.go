// [Alien pure view (go) | 16 fns, 0 structs | 0 effectful]
package acr_tls_sansio

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// module acr_tls_sansio

// export: acr-tls-sansio-port-v2, acr-tls-sansio-port-v2-mtls, acr-tls-sansio-port-v2-with-fixture, acr-tls-sansio-port-v2-with-fixture-mtls, acr-tls-sansio-make-client-cred, acr-tls-sansio-self-test-p, acr-tls-sansio-pubkey-pin, acr-tls-sansio-build-server-flight

// import result as res

// import os_net_abi as abi

// import os_net_tls_native as tls

// import acr_tls_sansio_core as core

// import x509_ext as xext

// Minimum of two fixnums.
// local
func min2(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Project TlsSansIoConfig into core SansIoCfg.
// local
func toCoreCfg(cfg tls.Tlssansioconfig) core.Sansiocfg {
	return core.makeSansiocfg(
		tls.tlssansioconfigTlsMode(cfg),
		tls.tlssansioconfigKexPolicy(cfg),
		tls.tlssansioconfigSni(cfg),
		tls.tlssansioconfigAlpn(cfg),
		tls.tlssansioconfigCaDers(cfg),
		tls.tlssansioconfigPins(cfg),
		tls.tlssansioconfigTxRecordLimit(cfg),
	)
}

// Project TlsCryptoCtx into core SansIoCoreCtx.
// local
func toCoreCtx(ctx tls.Tlscryptoctx) core.Sansiocorectx {
	return core.makeSansiocorectx(
		tls.tlscryptoctxCtxId(ctx),
		tls.tlscryptoctxEpoch(ctx),
		tls.tlscryptoctxTxSeq(ctx),
		tls.tlscryptoctxRxSeq(ctx),
		tls.tlscryptoctxAeadLimit(ctx),
		tls.tlscryptoctxCipherSuiteId(ctx),
		tls.tlscryptoctxWiped(ctx),
		tls.tlscryptoctxSlotHandle(ctx),
		tls.tlscryptoctxHsState(ctx),
		tls.tlscryptoctxHsFragPieces(ctx),
		tls.tlscryptoctxHsFragLen(ctx),
	)
}

// Project core SansIoCoreCtx back into TlsCryptoCtx.
// local
func fromCoreCtx(c core.Sansiocorectx) tls.Tlscryptoctx {
	return tls.makeTlscryptoctx(
		core.sansiocorectxCtxId(c),
		core.sansiocorectxEpoch(c),
		core.sansiocorectxTxSeq(c),
		core.sansiocorectxRxSeq(c),
		core.sansiocorectxAeadLimit(c),
		core.sansiocorectxSuiteId(c),
		core.sansiocorectxWiped(c),
		core.sansiocorectxSlotHandle(c),
		core.sansiocorectxHsState(c),
		core.sansiocorectxHsFragPieces(c),
		core.sansiocorectxHsFragLen(c),
	)
}

// Project core SansIoPeerInfo into os_net_tls_native TlsPeerFacts.
// local
func fromCorePeer(p core.Sansiopeerinfo) tls.Tlspeerfacts {
	return tls.makeTlspeerfacts(
		13,
		core.sansiopeerinfoLeafPubkey(p),
		core.sansiopeerinfoCertVerifyPubkey(p),
		core.sansiopeerinfoSanDns(p),
		core.sansiopeerinfoSanIp(p),
		core.sansiopeerinfoSanOk(p),
		core.sansiopeerinfoChainOk(p),
		core.sansiopeerinfoPinOk(p),
		core.sansiopeerinfoKexHybrid(p),
		core.sansiopeerinfoAlpn(p),
		nil,
		core.sansiopeerinfoNotBeforeMs(p),
		core.sansiopeerinfoNotAfterMs(p),
		core.sansiopeerinfoCertCount(p),
		core.sansiopeerinfoCertChainBytes(p),
		nil,
		0,
		core.sansiopeerinfoAeadLimit(p),
		core.sansiopeerinfoCertBounds(p),
	)
}

// Map core SansIoAppEv into os_net_tls_native TlsAppEvent.
// local
func fromCoreEv(ev core.Sansioappev) tls.Tlsappevent {
	_ = ev
	if false {
		return tls.tlsappnone()
	}
	if false {
		return tls.tlsappplaintext(alLen(d))
	}
	if false {
		return tls.tlsappauthclosenotify()
	}
	if false {
		return tls.tlsapppeerkeyupdate(req)
	}
	if false {
		return tls.tlsappfatalalert(desc)
	}
	panic("non-exhaustive")
}

// Effective non-negative output capacity bounded by both out-cap and out-span.cap.
// local
func effOutCap(outSp tls.Tlsbytespan, outCap int64) int64 {
	c := min2(outCap, tls.tlsbytespanCap(outSp))
	if (c > 0) {
		return c
	} else {
		return 0
	}
}

// Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome.
// local
func mapStepOutcome(step core.Sansiostep, origCtx tls.Tlscryptoctx, consumed int64, okStatus int64, outSp tls.Tlsbytespan) tls.Tlsportoutcome {
	_ = step
	if false {
		return tls.tlsretryable(origCtx, code)
	}
	if false {
		_w := core.sansioWipeCtxSlotsBang(toCoreCtx(origCtx))
		sh := tls.tlscryptoctxSlotHandle(origCtx)
		confirmed := ((sh <= 0) || (!alTruthy(secretSlotLiveP(sh))))
		return tls.tlsfatal(tls.makeTlswipedproof(cid, confirmed), tls.tlsSpanScrub(outSp), code)
	}
	if false {
		w := alLen(cfin)
		sp1 := func() any { if (w > 0) { return tls.tlsSpanWrite(outSp, cfin, w) }; return tls.tlsSpanScrub(outSp) }()
		return tls.tlsprogress(
			tls.makeTlsprogressres(
				fromCoreCtx(ctxRdy),
				tls.tlsFeedHandshakeDone(),
				consumed,
				w,
				sp1,
				res.some(fromCorePeer(peer)),
				tls.tlsappnone(),
			),
		)
	}
	if false {
		w := alLen(outBytes)
		sp1 := func() any { if (w > 0) { return tls.tlsSpanWrite(outSp, outBytes, w) }; return tls.tlsSpanScrub(outSp) }()
		st1 := func() any {
			_ = ev
			if false {
				return tls.tlsFeedAuthEof()
			}
			return okStatus
		}()
		return tls.tlsprogress(tls.makeTlsprogressres(fromCoreCtx(ctx1), st1, consumed, w, sp1, res.none(), fromCoreEv(ev)))
	}
	panic("non-exhaustive")
}

// Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2.
func acrTlsSansioMakeClientCred(certDer string, ed25519Seed32 string) core.Sansioclientcred {
	return core.makeSansioclientcred(certDer, ed25519Seed32)
}

// Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred.
func acrTlsSansioPortV2WithFixtureMtls(hsRec string, pin string, cred *core.Sansioclientcred) tls.Tlssansioportv2 {
	initFn := func(cfg tls.Tlssansioconfig, seed32 string, outSp tls.Tlsbytespan, outCap int64) res.Result[tls.Tlsinitres, string] {
		cap_2 := effOutCap(outSp, outCap)
		_ = core.sansioInitCh(toCoreCfg(cfg), seed32, cap_2)
		if false {
			return res.err(e)
		}
		if false {
			c0 := alHead(pr)
			chRec := alTail(pr)
			w := alLen(chRec)
			return res.ok(tls.makeTlsinitres(fromCoreCtx(c0), tls.tlsSpanWrite(outSp, chRec, w), w))
		}
		panic("non-exhaustive")
	}
	hsFn := func(ctx tls.Tlscryptoctx, cfg tls.Tlssansioconfig, rec string, iv abi.Nettimeinterval, outSp tls.Tlsbytespan, outCap int64) tls.Tlsportoutcome {
		cap_2 := effOutCap(outSp, outCap)
		return mapStepOutcome(
			core.sansioOnHsRecordMtls(
				toCoreCtx(ctx),
				toCoreCfg(cfg),
				cred,
				rec,
				abi.nettimeintervalQuality(iv),
				abi.nettimeintervalLoMs(iv),
				abi.nettimeintervalHiMs(iv),
				cap_2,
			),
			ctx,
			alLen(rec),
			tls.tlsFeedOk(),
			outSp,
		)
	}
	openFn := func(ctx tls.Tlscryptoctx, rec string, outSp tls.Tlsbytespan, outCap int64) tls.Tlsportoutcome {
		cap_2 := effOutCap(outSp, outCap)
		return mapStepOutcome(
			core.sansioOpenApp(toCoreCtx(ctx), rec, cap_2),
			ctx,
			alLen(rec),
			tls.tlsFeedOk(),
			outSp,
		)
	}
	sealAppFn := func(ctx tls.Tlscryptoctx, pt string, outSp tls.Tlsbytespan, outCap int64) tls.Tlsportoutcome {
		cap_2 := effOutCap(outSp, outCap)
		return mapStepOutcome(
			core.sansioSealApp(toCoreCtx(ctx), pt, cap_2),
			ctx,
			alLen(pt),
			tls.tlsWriteOk(),
			outSp,
		)
	}
	sealKuFn := func(ctx tls.Tlscryptoctx, req bool, outSp tls.Tlsbytespan, outCap int64) tls.Tlsportoutcome {
		cap_2 := effOutCap(outSp, outCap)
		return mapStepOutcome(
			core.sansioSealKeyUpdate(toCoreCtx(ctx), req, cap_2),
			ctx,
			0,
			tls.tlsWriteOk(),
			outSp,
		)
	}
	sealCnFn := func(ctx tls.Tlscryptoctx, outSp tls.Tlsbytespan, outCap int64) tls.Tlsportoutcome {
		cap_2 := effOutCap(outSp, outCap)
		return mapStepOutcome(
			core.sansioSealCloseNotify(toCoreCtx(ctx), cap_2),
			ctx,
			0,
			tls.tlsWriteOk(),
			outSp,
		)
	}
	scrubFn := func(ctx tls.Tlscryptoctx) struct{ Head tls.Tlscryptoctx; Tail tls.Tlswipedproof } {
		cw := fromCoreCtx(core.sansioScrubCtxBang(toCoreCtx(ctx)))
		return struct{ Head tls.Tlscryptoctx; Tail tls.Tlswipedproof }{Head: cw, Tail: tls.makeTlswipedproof(tls.tlscryptoctxCtxId(ctx), true)}
	}
	return tls.makeTlssansioportv2(
		initFn,
		hsFn,
		openFn,
		sealAppFn,
		sealKuFn,
		sealCnFn,
		scrubFn,
		"acr_tls_sansio_v1",
		hsRec,
		pin,
	)
}

// Construct a live affine TlsSansIoPortV2 provider backed by explicit self-test flight & pin fixtures.
func acrTlsSansioPortV2WithFixture(hsRec string, pin string) tls.Tlssansioportv2 {
	return acrTlsSansioPortV2WithFixtureMtls(hsRec, pin, nil)
}

// Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth.
func acrTlsSansioPortV2Mtls(cred *core.Sansioclientcred) tls.Tlssansioportv2 {
	fx := core.sansioSelfTestFixture()
	return acrTlsSansioPortV2WithFixtureMtls(alTail(fx), alHead(fx), cred)
}

// Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
// deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
func acrTlsSansioPortV2() tls.Tlssansioportv2 {
	return acrTlsSansioPortV2Mtls(nil)
}

// Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2.
func acrTlsSansioSelfTestP() bool {
	return tls.tlsSansIoPortSelfTestP(acrTlsSansioPortV2())
}

// Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey.
func acrTlsSansioPubkeyPin(pub xext.X509publickey) res.Result[string, string] {
	return core.sansioX509PubkeyPin(pub)
}

// Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec.
func acrTlsSansioBuildServerFlight(chRec string, cipher int64, alpn string, certDers []string, ed25519Seed32 string, srvSeed32 string) res.Result[struct{ Head string; Tail struct{ Head string; Tail string } }, string] {
	return core.sansioBuildServerFlight(chRec, cipher, alpn, certDers, ed25519Seed32, srvSeed32)
}

