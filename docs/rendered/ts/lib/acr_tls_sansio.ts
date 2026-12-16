// [Alien pure view (ts) | 16 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}

import * as res from "./result";

import * as abi from "./os_net_abi";

import * as tls from "./os_net_tls_native";

import * as core from "./acr_tls_sansio_core";

import * as xext from "./x509_ext";

export namespace acr_tls_sansio {
  // export: acr-tls-sansio-port-v2, acr-tls-sansio-port-v2-mtls, acr-tls-sansio-port-v2-with-fixture, acr-tls-sansio-port-v2-with-fixture-mtls, acr-tls-sansio-make-client-cred, acr-tls-sansio-self-test-p, acr-tls-sansio-pubkey-pin, acr-tls-sansio-build-server-flight

  /** Minimum of two fixnums. */
  // local
  function min2(a: bigint, b: bigint): bigint {
    if ((a < b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Project TlsSansIoConfig into core SansIoCfg. */
  // local
  function toCoreCfg(cfg: tls.Tlssansioconfig): core.Sansiocfg {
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
  function toCoreCtx(ctx: tls.Tlscryptoctx): core.Sansiocorectx {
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
  function fromCoreCtx(c: core.Sansiocorectx): tls.Tlscryptoctx {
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
  function fromCorePeer(p: core.Sansiopeerinfo): tls.Tlspeerfacts {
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
  function fromCoreEv(ev: core.Sansioappev): tls.Tlsappevent {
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
  function effOutCap(outSp: tls.Tlsbytespan, outCap: bigint): bigint {
    const c = min2(outCap, tls.tlsbytespanCap(outSp));
    if ((c > 0n)) {
      return c;
    } else {
      return 0n;
    }
  }

  /** Translate a core SansIoStep into os_net_tls_native's 3-outcome affine TlsPortOutcome. */
  // local
  function mapStepOutcome(step: core.Sansiostep, origCtx: tls.Tlscryptoctx, consumed: bigint, okStatus: bigint, outSp: tls.Tlsbytespan): tls.Tlsportoutcome {
    const __xar_m = step;
    if (false) {
      return tls.tlsretryable(origCtx, code);
    }
    if (false) {
      const _w = core.sansioWipeCtxSlotsBang(toCoreCtx(origCtx));
      const sh = tls.tlscryptoctxSlotHandle(origCtx);
      const confirmed = (al_bool((sh <= 0n)) || al_bool((!al_truthy(secretSlotLiveP(sh)))));
      return tls.tlsfatal(tls.makeTlswipedproof(cid, confirmed), tls.tlsSpanScrub(outSp), code);
    }
    if (false) {
      const w = al_len(cfin);
      const sp1 = ((w > 0n) ? tls.tlsSpanWrite(outSp, cfin, w) : tls.tlsSpanScrub(outSp));
      return tls.tlsprogress(
        tls.makeTlsprogressres(
          fromCoreCtx(ctxRdy),
          tls.tlsFeedHandshakeDone(),
          consumed,
          w,
          sp1,
          res.some(fromCorePeer(peer)),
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
      return tls.tlsprogress(tls.makeTlsprogressres(fromCoreCtx(ctx1), st1, consumed, w, sp1, res.none(), fromCoreEv(ev)));
    }
    return null;
  }

  /** Construct an opt-in Ed25519 mTLS client credential (leaf DER + 32-byte seed) for TlsSansIoPortV2. */
  export function acrTlsSansioMakeClientCred(certDer: string, ed25519Seed32: string): core.Sansioclientcred {
    return core.makeSansioclientcred(certDer, ed25519Seed32);
  }

  /** Construct a live affine TlsSansIoPortV2 provider with explicit self-test fixtures and optional mTLS client cred. */
  export function acrTlsSansioPortV2WithFixtureMtls(hsRec: string, pin: string, cred: core.Sansioclientcred | null): tls.Tlssansioportv2 {
    const initFn = ((cfg: tls.Tlssansioconfig, seed32: string, outSp: tls.Tlsbytespan, outCap: bigint): res.Result<tls.Tlsinitres, string> => {
      const cap = effOutCap(outSp, outCap);
      const __xar_m = core.sansioInitCh(toCoreCfg(cfg), seed32, cap);
      if (false) {
        return res.err(e);
      }
      if (false) {
        const c0 = head(pr);
        const chRec = tail(pr);
        const w = al_len(chRec);
        return res.ok(tls.makeTlsinitres(fromCoreCtx(c0), tls.tlsSpanWrite(outSp, chRec, w), w));
      }
      return null;
    });
    const hsFn = ((ctx: tls.Tlscryptoctx, cfg: tls.Tlssansioconfig, rec: string, iv: abi.Nettimeinterval, outSp: tls.Tlsbytespan, outCap: bigint): tls.Tlsportoutcome => {
      const cap = effOutCap(outSp, outCap);
      return mapStepOutcome(core.sansioOnHsRecordMtls(
        toCoreCtx(ctx),
        toCoreCfg(cfg),
        cred,
        rec,
        abi.nettimeintervalQuality(iv),
        abi.nettimeintervalLoMs(iv),
        abi.nettimeintervalHiMs(iv),
        cap
      ), ctx, al_len(rec), tls.tlsFeedOk(), outSp);
    });
    const openFn = ((ctx: tls.Tlscryptoctx, rec: string, outSp: tls.Tlsbytespan, outCap: bigint): tls.Tlsportoutcome => {
      const cap = effOutCap(outSp, outCap);
      return mapStepOutcome(core.sansioOpenApp(toCoreCtx(ctx), rec, cap), ctx, al_len(rec), tls.tlsFeedOk(), outSp);
    });
    const sealAppFn = ((ctx: tls.Tlscryptoctx, pt: string, outSp: tls.Tlsbytespan, outCap: bigint): tls.Tlsportoutcome => {
      const cap = effOutCap(outSp, outCap);
      return mapStepOutcome(core.sansioSealApp(toCoreCtx(ctx), pt, cap), ctx, al_len(pt), tls.tlsWriteOk(), outSp);
    });
    const sealKuFn = ((ctx: tls.Tlscryptoctx, req: boolean, outSp: tls.Tlsbytespan, outCap: bigint): tls.Tlsportoutcome => {
      const cap = effOutCap(outSp, outCap);
      return mapStepOutcome(core.sansioSealKeyUpdate(toCoreCtx(ctx), req, cap), ctx, 0n, tls.tlsWriteOk(), outSp);
    });
    const sealCnFn = ((ctx: tls.Tlscryptoctx, outSp: tls.Tlsbytespan, outCap: bigint): tls.Tlsportoutcome => {
      const cap = effOutCap(outSp, outCap);
      return mapStepOutcome(core.sansioSealCloseNotify(toCoreCtx(ctx), cap), ctx, 0n, tls.tlsWriteOk(), outSp);
    });
    const scrubFn = ((ctx: tls.Tlscryptoctx): [tls.Tlscryptoctx, tls.Tlswipedproof] => {
      const cw = fromCoreCtx(core.sansioScrubCtxBang(toCoreCtx(ctx)));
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
  export function acrTlsSansioPortV2WithFixture(hsRec: string, pin: string): tls.Tlssansioportv2 {
    return acrTlsSansioPortV2WithFixtureMtls(hsRec, pin, null);
  }

  /** Construct the production live affine TlsSansIoPortV2 provider with opt-in Ed25519 mTLS client auth. */
  export function acrTlsSansioPortV2Mtls(cred: core.Sansioclientcred | null): tls.Tlssansioportv2 {
    const fx = core.sansioSelfTestFixture();
    return acrTlsSansioPortV2WithFixtureMtls(tail(fx), head(fx), cred);
  }

  /**
   * Construct the production crypto-owned live affine TlsSansIoPortV2 provider with its
   * deterministic RFC 8446 + X25519MLKEM768 boot self-test transcript and AOSN1-PK-V1 pin.
   */
  export function acrTlsSansioPortV2(): tls.Tlssansioportv2 {
    return acrTlsSansioPortV2Mtls(null);
  }

  /** Run os_net_tls_native's mandatory boot-time qualification gate against acr-tls-sansio-port-v2. */
  export function acrTlsSansioSelfTestP(): boolean {
    return tls.tlsSansIoPortSelfTestP(acrTlsSansioPortV2());
  }

  /** Compute exact AOSN1-PK-V1 32-byte key pin for an X509PublicKey. */
  export function acrTlsSansioPubkeyPin(pub: xext.X509publickey): res.Result<string, string> {
    return core.sansioX509PubkeyPin(pub);
  }

  /** Build a deterministic RFC 8446 + X25519MLKEM768 server flight answering ClientHello ch-rec. */
  export function acrTlsSansioBuildServerFlight(chRec: string, cipher: bigint, alpn: string, certDers: readonly string[], ed25519Seed32: string, srvSeed32: string): res.Result<[string, [string, string]], string> {
    return core.sansioBuildServerFlight(chRec, cipher, alpn, certDers, ed25519Seed32, srvSeed32);
  }

}

