// [Alien pure view (js) | 16 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

// module acr_tls_sansio

// export: acr-tls-sansio-port-v2, acr-tls-sansio-port-v2-mtls, acr-tls-sansio-port-v2-with-fixture, acr-tls-sansio-port-v2-with-fixture-mtls, acr-tls-sansio-make-client-cred, acr-tls-sansio-self-test-p, acr-tls-sansio-pubkey-pin, acr-tls-sansio-build-server-flight

// import result as res

// import os_net_abi as abi

// import os_net_tls_native as tls

// import acr_tls_sansio_core as core

// import x509_ext as xext

/** Minimum of two fixnums. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_tls_sansio__min2(a, b) {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Project TlsSansIoConfig into core SansIoCfg. */
// local
/** @param {tls.Tlssansioconfig} cfg @returns {core.Sansiocfg} */
function acr_tls_sansio__toCoreCfg(cfg) {
  return core.makeSansiocfg(
    tls.tlssansioconfigTlsMode(cfg),
    tls.tlssansioconfigKexPolicy(cfg),
    tls.tlssansioconfigSni(cfg),
    tls.tlssansioconfigAlpn(cfg),
    tls.tlssansioconfigCaDers(cfg),
    tls.tlssansioconfigPins(cfg),
    tls.tlssansioconfigTxRecordLimit(cfg)
  );
}

/** Project TlsCryptoCtx into core SansIoCoreCtx. */
// local
/** @param {tls.Tlscryptoctx} ctx @returns {core.Sansiocorectx} */
function acr_tls_sansio__toCoreCtx(ctx) {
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
    tls.tlscryptoctxHsFragLen(ctx)
  );
}

/** Project core SansIoCoreCtx back into TlsCryptoCtx. */
// local
/** @param {core.Sansiocorectx} c @returns {tls.Tlscryptoctx} */
function acr_tls_sansio__fromCoreCtx(c) {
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
    core.sansiocorectxHsFragLen(c)
  );
}

/** Project core SansIoPeerInfo into os_net_tls_native TlsPeerFacts. */
// local
/** @param {core.Sansiopeerinfo} p @returns {tls.Tlspeerfacts} */
function acr_tls_sansio__fromCorePeer(p) {
  return tls.makeTlspeerfacts(
    13n,
    core.sansiopeerinfoLeafPubkey(p),
    core.sansiopeerinfoCertVerifyPubkey(p),
    core.sansiopeerinfoSanDns(p),
    core.sansiopeerinfoSanIp(p),
    core.sansiopeerinfoSanOk(p),
    core.sansiopeerinfoChainOk(p),
    core.sansiopeerinfoPinOk(p),
    core.sansiopeerinfoKexHybrid(p),
    core.sansiopeerinfoAlpn(p),
    null,
    core.sansiopeerinfoNotBeforeMs(p),
    core.sansiopeerinfoNotAfterMs(p),
    core.sansiopeerinfoCertCount(p),
    core.sansiopeerinfoCertChainBytes(p),
    null,
    0n,
    core.sansiopeerinfoAeadLimit(p),
    core.sansiopeerinfoCertBounds(p)
  );
}

/** Map core SansIoAppEv into os_net_tls_native TlsAppEvent. */
// local
/** @param {core.Sansioappev} ev @returns {tls.Tlsappevent} */
function acr_tls_sansio__fromCoreEv(ev) {
  const __xar_m = ev;
  if (false) {
    return tls.tlsappnone();
  }
  if (false) {
    return tls.tlsappplaintext(al_len(d));
  }
  if (false) {
    return tls.tlsappauthclosenotify();
  }
  if (false) {
    return tls.tlsapppeerkeyupdate(req);
  }
  if (false) {
    return tls.tlsappfatalalert(desc);
  }
  return null;
}

/** Effective non-negative output capacity bounded by both out-cap and out-span.cap. */
// local
/** @param {tls.Tlsbytespan} outSp @param {bigint} outCap @returns {bigint} */
function acr_tls_sansio__effOutCap(outSp, outCap) {
  const c = acr_tls_sansio__min2(outCap, tls.tlsbytespanCap(outSp));
  if ((c > 0n)) {
    return c;
  } else {
    return 0n;
  }
}

/** Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome. */
// local
/** @param {core.Sansiostep} step @param {tls.Tlscryptoctx} origCtx @param {bigint} consumed @param {bigint} okStatus @param {tls.Tlsbytespan} outSp @returns {tls.Tlsportoutcome} */
function acr_tls_sansio__mapStepOutcome(step, origCtx, consumed, okStatus, outSp) {
  const __xar_m = step;
  if (false) {
    return tls.tlsretryable(origCtx, code);
  }
  if (false) {
    const _w = core.sansioWipeCtxSlotsBang(acr_tls_sansio__toCoreCtx(origCtx));
    const sh = tls.tlscryptoctxSlotHandle(origCtx);
    const confirmed = (al_bool((sh <= 0n)) || al_bool((!al_truthy(secretSlotLiveP(sh)))));
    return tls.tlsfatal(tls.makeTlswipedproof(cid, confirmed), tls.tlsSpanScrub(outSp), code);
  }
  if (false) {
    const w = al_len(cfin);
    const sp1 = ((w > 0n) ? tls.tlsSpanWrite(outSp, cfin, w) : tls.tlsSpanScrub(outSp));
    return tls.tlsprogress(
      tls.makeTlsprogressres(
        acr_tls_sansio__fromCoreCtx(ctxRdy),
        tls.tlsFeedHandshakeDone(),
        consumed,
        w,
        sp1,
        res.some(acr_tls_sansio__fromCorePeer(peer)),
        tls.tlsappnone()
      )
    );
  }
  if (false) {
    const w = al_len(outBytes);
    const sp1 = ((w > 0n) ? tls.tlsSpanWrite(outSp, outBytes, w) : tls.tlsSpanScrub(outSp));
    const st1 = (() => {
      const __xar_m_2 = ev;
      if (false) {
        return tls.tlsFeedAuthEof();
      }
      return okStatus;
    })();
    return tls.tlsprogress(
      tls.makeTlsprogressres(
        acr_tls_sansio__fromCoreCtx(ctx1),
        st1,
        consumed,
        w,
        sp1,
        res.none(),
        acr_tls_sansio__fromCoreEv(ev)
      )
    );
  }
  return null;
}

/** Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2. */
/** @param {string} certDer @param {string} ed25519Seed32 @returns {core.Sansioclientcred} */
function acr_tls_sansio__acrTlsSansioMakeClientCred(certDer, ed25519Seed32) {
  return core.makeSansioclientcred(certDer, ed25519Seed32);
}

/** Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred. */
/** @param {string} hsRec @param {string} pin @param {(core.Sansioclientcred | null)} cred @returns {tls.Tlssansioportv2} */
function acr_tls_sansio__acrTlsSansioPortV2WithFixtureMtls(hsRec, pin, cred) {
  const initFn = ((cfg, seed32, outSp, outCap) => {
    const cap = acr_tls_sansio__effOutCap(outSp, outCap);
    const __xar_m = core.sansioInitCh(acr_tls_sansio__toCoreCfg(cfg), seed32, cap);
    if (false) {
      return res.err(e);
    }
    if (false) {
      const c0 = head(pr);
      const chRec = tail(pr);
      const w = al_len(chRec);
      return res.ok(tls.makeTlsinitres(acr_tls_sansio__fromCoreCtx(c0), tls.tlsSpanWrite(outSp, chRec, w), w));
    }
    return null;
  });
  const hsFn = ((ctx, cfg, rec, iv, outSp, outCap) => {
    const cap = acr_tls_sansio__effOutCap(outSp, outCap);
    return acr_tls_sansio__mapStepOutcome(core.sansioOnHsRecordMtls(
      acr_tls_sansio__toCoreCtx(ctx),
      acr_tls_sansio__toCoreCfg(cfg),
      cred,
      rec,
      abi.nettimeintervalQuality(iv),
      abi.nettimeintervalLoMs(iv),
      abi.nettimeintervalHiMs(iv),
      cap
    ), ctx, al_len(rec), tls.tlsFeedOk(), outSp);
  });
  const openFn = ((ctx, rec, outSp, outCap) => {
    const cap = acr_tls_sansio__effOutCap(outSp, outCap);
    return acr_tls_sansio__mapStepOutcome(core.sansioOpenApp(acr_tls_sansio__toCoreCtx(ctx), rec, cap), ctx, al_len(rec), tls.tlsFeedOk(), outSp);
  });
  const sealAppFn = ((ctx, pt, outSp, outCap) => {
    const cap = acr_tls_sansio__effOutCap(outSp, outCap);
    return acr_tls_sansio__mapStepOutcome(core.sansioSealApp(acr_tls_sansio__toCoreCtx(ctx), pt, cap), ctx, al_len(pt), tls.tlsWriteOk(), outSp);
  });
  const sealKuFn = ((ctx, req, outSp, outCap) => {
    const cap = acr_tls_sansio__effOutCap(outSp, outCap);
    return acr_tls_sansio__mapStepOutcome(core.sansioSealKeyUpdate(acr_tls_sansio__toCoreCtx(ctx), req, cap), ctx, 0n, tls.tlsWriteOk(), outSp);
  });
  const sealCnFn = ((ctx, outSp, outCap) => {
    const cap = acr_tls_sansio__effOutCap(outSp, outCap);
    return acr_tls_sansio__mapStepOutcome(core.sansioSealCloseNotify(acr_tls_sansio__toCoreCtx(ctx), cap), ctx, 0n, tls.tlsWriteOk(), outSp);
  });
  const scrubFn = ((ctx) => {
    const cw = acr_tls_sansio__fromCoreCtx(core.sansioScrubCtxBang(acr_tls_sansio__toCoreCtx(ctx)));
    return cons(cw, tls.makeTlswipedproof(tls.tlscryptoctxCtxId(ctx), true));
  });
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
    pin
  );
}

/** Construct a live affine TlsSansIoPortV2 provider backed by explicit self-test flight & pin fixtures. */
/** @param {string} hsRec @param {string} pin @returns {tls.Tlssansioportv2} */
function acr_tls_sansio__acrTlsSansioPortV2WithFixture(hsRec, pin) {
  return acr_tls_sansio__acrTlsSansioPortV2WithFixtureMtls(hsRec, pin, null);
}

/** Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth. */
/** @param {(core.Sansioclientcred | null)} cred @returns {tls.Tlssansioportv2} */
function acr_tls_sansio__acrTlsSansioPortV2Mtls(cred) {
  const fx = core.sansioSelfTestFixture();
  return acr_tls_sansio__acrTlsSansioPortV2WithFixtureMtls(tail(fx), head(fx), cred);
}

/**
 * Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
 * deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
 */
/** @returns {tls.Tlssansioportv2} */
function acr_tls_sansio__acrTlsSansioPortV2() {
  return acr_tls_sansio__acrTlsSansioPortV2Mtls(null);
}

/** Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2. */
/** @returns {boolean} */
function acr_tls_sansio__acrTlsSansioSelfTestP() {
  return tls.tlsSansIoPortSelfTestP(acr_tls_sansio__acrTlsSansioPortV2());
}

/** Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey. */
/** @param {xext.X509publickey} pub @returns {res.Result<string, string>} */
function acr_tls_sansio__acrTlsSansioPubkeyPin(pub) {
  return core.sansioX509PubkeyPin(pub);
}

/** Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec. */
/** @param {string} chRec @param {bigint} cipher @param {string} alpn @param {readonly string[]} certDers @param {string} ed25519Seed32 @param {string} srvSeed32 @returns {res.Result<[string, [string, string]], string>} */
function acr_tls_sansio__acrTlsSansioBuildServerFlight(chRec, cipher, alpn, certDers, ed25519Seed32, srvSeed32) {
  return core.sansioBuildServerFlight(chRec, cipher, alpn, certDers, ed25519Seed32, srvSeed32);
}

